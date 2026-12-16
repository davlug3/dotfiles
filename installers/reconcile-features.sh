#!/usr/bin/env bash
# Reconcile machine-owned packages and previously enabled IDE components.
set -Eeuo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo/handlers/package_handler.sh"
export PATH="$HOME/.local/bin:$PATH"
state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/features"
mkdir -p "$state"
desired="${DOTFILES_DESIRED:-none}"
desired="${desired%,}"
[[ -n "$desired" ]] || desired=none
previous="$(cat "$state/selection" 2>/dev/null || printf '%s' "${DOTFILES_PREVIOUS_SELECTION:-$desired}")"
previous="${previous%,}"
[[ -n "$previous" ]] || previous=none
export DOTFILES_RECONCILE_ROOT="$repo" DOTFILES_PREVIOUS_APPLIED="$previous" DOTFILES_DESIRED="$desired"
enabled() { [[ ",$desired," == *",$1,"* ]]; }
# Save prior state before work, so interruption leaves a retryable transition.
printf '%s\n' "$previous" > "$state/selection"
manager() {
    if is_termux && have pkg; then printf pkg
    elif have apt-get; then printf apt
    elif have dnf; then printf dnf
    elif have pacman; then printf pacman
    elif have brew; then printf brew
    else printf unknown; fi
}
present() {
    case "$1" in
        pkg|apt) dpkg-query -W -f='${Status}' "$2" 2>/dev/null | grep -q '^install ok installed$';;
        dnf) rpm -q "$2" >/dev/null 2>&1;;
        pacman) pacman -Q "$2" >/dev/null 2>&1;;
        brew) brew list --versions "$2" >/dev/null 2>&1;;
        npm) npm list -g --depth=0 "$2" >/dev/null 2>&1;;
        *) return 0;;  # Unknown ownership: never claim it.
    esac
}
native_remove() {
    local backend="$1" name="$2"
    if ! present "$backend" "$name"; then return 0; fi
    case "$backend" in
        pkg) pkg uninstall -y "$name";;
        apt) sudo apt-get remove -y "$name";;
        dnf) sudo dnf remove -y "$name";;
        pacman) sudo pacman -R --noconfirm "$name";;
        brew) brew uninstall "$name";;
        npm) npm uninstall -g "$name";;
        *) return 1;;
    esac
}
checksum() { cksum < "$1"; }
# Exact legacy wrapper signature created by package_handler.sh.
archive_root() {
    local wrapper="$HOME/.local/bin/nvim" version expected
    [[ -f "$wrapper" && ! -L "$wrapper" ]] || return 1
    version="$(sed -nE 's|^exec "\$\{HOME\}/\.local/opt/nvim-v([0-9]+\.[0-9]+\.[0-9]+)/bin/nvim" "\$@"$|\1|p' "$wrapper")"
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || return 1
    expected="$(printf '#!/usr/bin/env bash\nexec "%s/bin/nvim" "$@"\n' "\${HOME}/.local/opt/nvim-v$version")"
    [[ "$(cat "$wrapper")" == "$expected" ]] || return 1
    printf '%s' "$HOME/.local/opt/nvim-v$version"
}
install_owned() {
    local name="$1" binary="$2" native="$3" backend existed=false npm_existed=false
    backend="$(manager)"
    present "$backend" "$native" && existed=true
    if have npm && present npm tree-sitter-cli; then npm_existed=true; fi
    if have "$binary"; then
        echo "$name already available; retaining existing installation"
        return 0
    fi
    process_manifest "$repo/manifest/dependencies.yaml" "$name"
    hash -r
    if ! have "$binary"; then echo "Unable to install $name" >&2; return 1; fi
    if [[ "$name" == neovim ]] && archive_root >/dev/null; then
        printf 'archive\n' > "$state/$name"
    elif [[ "$name" == tree-sitter-cli && -f "$HOME/.local/bin/tree-sitter" && ! -L "$HOME/.local/bin/tree-sitter" ]]; then
        printf 'file %s\n' "$(checksum "$HOME/.local/bin/tree-sitter")" > "$state/$name"
    elif [[ "$existed" == false ]] && present "$backend" "$native"; then
        printf '%s %s\n' "$backend" "$native" > "$state/$name"
    elif [[ "$name" == tree-sitter-cli && "$npm_existed" == false ]] && have npm && present npm tree-sitter-cli; then
        printf 'npm tree-sitter-cli\n' > "$state/$name"
    fi
}
remove_owned() {
    local name="$1" backend arg root
    if [[ "$name" == neovim ]] && root="$(archive_root)"; then
        # This is the exact versioned installer wrapper, including legacy installs.
        [[ ! -L "$root" ]] || { echo "Refusing linked Neovim install directory: $root" >&2; return 1; }
        rm -f -- "$HOME/.local/bin/nvim"
        rm -rf -- "$root"
        echo "Removed managed Neovim archive"
    fi
    [[ -f "$state/$name" ]] || return 0
    read -r backend arg < "$state/$name"
    case "$backend" in
        archive) ;;
        file)
            [[ "$name" == tree-sitter-cli ]] || return 1
            if [[ -f "$HOME/.local/bin/tree-sitter" && ! -L "$HOME/.local/bin/tree-sitter" ]]; then
                if [[ "$(checksum "$HOME/.local/bin/tree-sitter")" == "$arg" ]]; then
                    rm -f -- "$HOME/.local/bin/tree-sitter"
                else
                    echo "Preserving changed tree-sitter executable"
                fi
            fi;;
        apt|dnf|pacman|brew|pkg|npm)
            # Restrict names to known feature packages, even if marker is malformed.
            case "$name:$arg" in neovim:neovim|lilypond:lilypond|tree-sitter-cli:tree-sitter|tree-sitter-cli:tree-sitter-cli) native_remove "$backend" "$arg";; *) return 1;; esac;;
        *) echo "Unknown ownership record for $name" >&2; return 1;;
    esac
    rm -f -- "$state/$name"
}
# Cleanup before uninstalling the editor and its tooling.
if [[ "$previous" != "$desired" && ",$previous," == *",install_nvim,"* ]]; then
    if have nvim; then
        nvim --headless -u NONE -i NONE -l "$repo/installers/reconcile-nvim.lua"
    elif [[ -d "${XDG_DATA_HOME:-$HOME/.local/share}/${NVIM_APPNAME:-nvim}" ]]; then
        echo "Neovim unavailable; cannot reconcile its plugins and parsers. Reinstall Neovim and retry." >&2
        exit 1
    fi
fi
printf '%s\n' "$desired" > "$state/selection.tmp"
mv -f "$state/selection.tmp" "$state/selection"
if enabled install_nvim; then
    install_owned neovim nvim neovim
    if is_termux; then install_owned tree-sitter-cli tree-sitter tree-sitter
    else install_owned tree-sitter-cli tree-sitter tree-sitter-cli; fi
else
    remove_owned tree-sitter-cli
    remove_owned neovim
fi
if enabled install_lilypond; then install_owned lilypond lilypond lilypond
else remove_owned lilypond; fi
echo "Feature reconciliation complete."
