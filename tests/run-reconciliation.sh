#!/usr/bin/env bash
# Simulate package manager operations; never install/remove software on the test host.
set -Eeuo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
export HOME="$temp/home" XDG_STATE_HOME="$temp/state"
export TEST_BIN="$temp/bin" TEST_PKGS="$temp/packages" TEST_LOG="$temp/log"
mkdir -p "$HOME/.local/bin" "$TEST_BIN" "$TEST_PKGS" "$temp/repo/installers" "$temp/repo/handlers" "$temp/repo/manifest"
cp "$repo/installers/reconcile-features.sh" "$temp/repo/installers/"
export PATH="$TEST_BIN:$PATH"
cat > "$temp/repo/handlers/package_handler.sh" <<'SH'
have() { command -v "$1" >/dev/null; }
is_termux() { return 1; }
process_manifest() {
    local name="$2" bin="$2"
    case "$name" in neovim) bin=nvim;; tree-sitter-cli) bin=tree-sitter;; esac
    printf 'install %s\n' "$name" >> "$TEST_LOG"
    touch "$TEST_PKGS/$name"
    printf '#!/bin/sh\nexit 0\n' > "$TEST_BIN/$bin"
    chmod +x "$TEST_BIN/$bin"
}
SH
cat > "$TEST_BIN/dpkg-query" <<'SH'
#!/usr/bin/env bash
[[ -f "$TEST_PKGS/${@: -1}" ]] && printf 'install ok installed'
SH
cat > "$TEST_BIN/sudo" <<'SH'
#!/usr/bin/env bash
[[ "$1 $2 $3" == "apt-get remove -y" ]] || exit 99
name="$4"; bin="$name"
case "$name" in neovim) bin=nvim;; tree-sitter-cli) bin=tree-sitter;; esac
printf 'remove %s\n' "$name" >> "$TEST_LOG"
rm -f "$TEST_PKGS/$name" "$TEST_BIN/$bin"
SH
chmod +x "$TEST_BIN/"*
# Avoid falling through to host-installed tools: use a minimal command path.
for cmd in bash sh cat mkdir cp chmod touch printf grep sed cksum mv rm dirname head; do
  path="$(command -v "$cmd")"; [[ "$path" == /* ]] && ln -sf "$path" "$TEST_BIN/$cmd" || true
done
printf '#!/bin/sh\nexit 99\n' > "$TEST_BIN/apt-get"; chmod +x "$TEST_BIN/apt-get"
export PATH="$TEST_BIN"
run() { DOTFILES_DESIRED="$1" bash "$temp/repo/installers/reconcile-features.sh"; }
run install_nvim,install_lilypond
run install_nvim,install_lilypond
[[ "$(grep -c '^install ' "$TEST_LOG")" == 3 ]]
run none
run none
[[ "$(grep -c '^remove ' "$TEST_LOG")" == 3 ]]
run install_nvim,install_lilypond
[[ "$(grep -c '^install ' "$TEST_LOG")" == 6 ]]
# Independently installed LilyPond must survive deselection.
rm -f "$XDG_STATE_HOME/dotfiles/features/lilypond"
run none
[[ -x "$TEST_BIN/lilypond" ]]
[[ ! -x "$TEST_BIN/nvim" ]]
# Recognize an exact legacy archive wrapper, but leave a custom one alone.
mkdir -p "$HOME/.local/opt/nvim-v0.12.6"
printf '#!/usr/bin/env bash\nexec "$HOME/custom/nvim" "$@"\n' > "$HOME/.local/bin/nvim"
chmod +x "$HOME/.local/bin/nvim"
run none
[[ -f "$HOME/.local/bin/nvim" ]]
printf '#!/usr/bin/env bash\nexec "${HOME}/.local/opt/nvim-v0.12.6/bin/nvim" "$@"\n' > "$HOME/.local/bin/nvim"
run none
[[ ! -e "$HOME/.local/bin/nvim" && ! -d "$HOME/.local/opt/nvim-v0.12.6" ]]
echo 'PASS: enable, repeat, disable, repeat, re-enable, preserve external installation, remove legacy archive'
