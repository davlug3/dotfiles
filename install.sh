#!/usr/bin/env bash

set -eo pipefail

have() { command -v "$1" >/dev/null 2>&1; }

# Installers depend on sibling handler and manifest files. Never pipe a child
# installer into bash: BASH_SOURCE is unset when bash reads standard input.
: "${DOTFILES_REF:=main}"
REPO_URL="https://github.com/davlug3/dotfiles.git"
REPO_DIR=""
BOOTSTRAP_DIR=""

resolve_local_repo() {
    local script="${BASH_SOURCE[0]:-}" candidate
    if [[ -n "$script" && -f "$script" ]]; then
        candidate="$(cd "$(dirname "$script")" && pwd)"
        if [[ -f "$candidate/handlers/package_handler.sh" && -f "$candidate/manifest/dependencies.yaml" && -d "$candidate/installers" ]]; then
            REPO_DIR="$candidate"
        fi
    fi
    return 0
}

prepare_installers() {
    [[ -n "$REPO_DIR" ]] && return 0
    BOOTSTRAP_DIR="$(mktemp -d)"
    trap 'rm -rf -- "$BOOTSTRAP_DIR"' EXIT
    echo ">>> fetching installer files (${DOTFILES_REF})..."
    git -C "$BOOTSTRAP_DIR" init -q
    git -C "$BOOTSTRAP_DIR" fetch -q --depth 1 "$REPO_URL" "$DOTFILES_REF"
    git -C "$BOOTSTRAP_DIR" checkout -q --detach FETCH_HEAD
    REPO_DIR="$BOOTSTRAP_DIR"
}

run_installer() {
    local name="$1"
    prepare_installers
    bash "$REPO_DIR/installers/${name}.sh"
}

# Install a system package using the first available package manager.
# Bootstrap-only helper (used for git); package installs live in installers/.
_pkg_install() {
    have "$1" && return 0
    if have pkg; then          pkg install -y "$1"
    elif have apt-get; then    sudo apt-get update && sudo apt-get install -y "$1"
    elif have dnf; then        sudo dnf install -y "$1"
    elif have pacman; then     sudo pacman -S --noconfirm --needed "$1"
    elif have brew; then       brew install "$1"
    else
        echo "error: no supported package manager to install $1" >&2
        echo "Please install $1 manually, then re-run." >&2
        return 1
    fi
}

install_starship() {
    if have starship; then
        echo ">>> starship already installed; skipping"
        return 0
    fi
    echo ">>> ensuring starship..."
    run_installer install-starship
    have starship || { echo "error: starship was not installed" >&2; return 1; }
}

# Ensure prerequisites for a brand-new machine are present:
#   * git      — required by chezmoi to initialize from the repo
#   * starship — referenced by .bashrc / .bashrc.termux (`starship init bash`)
# No-ops when the tools are already installed.
install_dependencies() {
    if ! have git; then
        echo ">>> git not found; installing..."
        _pkg_install git || exit 1
        have git || { echo "error: git was not installed" >&2; exit 1; }
    fi

    install_starship
}

print_banner() {
echo "    _____  _____  __ __  ____   __ __  _____  _____  "
echo "   |  _  \/  _  \/  |  \/  _/  /  |  \/   __\/  _  \ "
echo "   |  |  ||  _  |\  |  /|  |---|  |  ||  |_ |>-<_  < "
echo "   |_____/\__|__/ \___/ \_____/\_____/\_____/\_____/ "

echo "  installing dotfiles..."
echo ""
}

install_chezmoi() {
    if have chezmoi; then
        echo "chezmoi already installed"
        return
    fi

    if [[ -n "${TERMUX_VERSION:-}" || "${PREFIX:-}" == */com.termux/files/usr ]]; then
        pkg install -y chezmoi
    elif have curl; then
        sh -c "$(curl -fsSL https://get.chezmoi.io)" -- -b "$HOME/.local/bin"
    elif have wget; then
        sh -c "$(wget -qO- https://get.chezmoi.io)" -- -b "$HOME/.local/bin"
    else
        echo "error: need curl or wget to install chezmoi" >&2
        exit 1
    fi
}

main() {
    local local_repo=""
    resolve_local_repo
    local_repo="$REPO_DIR"

    print_banner

    # Ensure $HOME/.local/bin exists for both starship and chezmoi installers
    mkdir -p "$HOME/.local/bin"
    export PATH="$HOME/.local/bin:$PATH"

    install_dependencies
    install_chezmoi
    have chezmoi || { echo "error: chezmoi was not installed" >&2; exit 1; }

    SOURCE_DIR="${HOME}/.local/share/chezmoi"
    if [[ -n "$local_repo" ]]; then
        if [ ! -d "$SOURCE_DIR" ]; then
            chezmoi init --apply "$local_repo"
        elif git -C "$SOURCE_DIR" remote get-url origin 2>/dev/null | grep -q 'davlug3/dotfiles'; then
            if [[ "${DOTFILES_SETUP_FEATURES:-}" == 1 ]]; then
                chezmoi update --init
            else
                chezmoi update
            fi
        else
            if [[ "${DOTFILES_SETUP_FEATURES:-}" == 1 ]]; then
                echo "Existing chezmoi source is not davlug3/dotfiles." >&2
                exit 1
            fi
            chezmoi apply
        fi
    else
        if [ ! -d "$SOURCE_DIR" ]; then
            chezmoi init --apply davlug3/dotfiles
        elif git -C "$SOURCE_DIR" remote get-url origin 2>/dev/null | grep -q 'davlug3/dotfiles'; then
            if [[ "${DOTFILES_SETUP_FEATURES:-}" == 1 ]]; then
                chezmoi update --init
            else
                chezmoi update
            fi
        else
            if [[ "${DOTFILES_SETUP_FEATURES:-}" == 1 ]]; then
                echo "Existing chezmoi source is not davlug3/dotfiles." >&2
                exit 1
            fi
            chezmoi apply
        fi
    fi

    echo ""
    echo "done! dotfiles applied."
}

main "$@"
