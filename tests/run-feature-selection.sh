#!/usr/bin/env bash
# No actual installers or chezmoi apply; all generated data goes into a temp directory.
set -Eeuo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
temp="$(mktemp -d)"
trap 'rm -rf -- "$temp"' EXIT
mkdir -p "$temp/home" "$temp/lua/config"
chez() { chezmoi -S "$repo" -D "$temp/home" -c "$temp/chezmoi.toml" "$@"; }
chez init --no-tty --promptDefaults --promptString 'GitHub email=test@example.invalid,GitHub username=test' --promptChoice 'Machine type?=personal'
grep -q 'install_nvim = true' "$temp/chezmoi.toml"
grep -q 'ide_flutter = false' "$temp/chezmoi.toml"
DOTFILES_SETUP_FEATURES=1 chez init --no-tty --promptDefaults --promptBool 'Enable Neovim (base editor)?=true,Enable Flutter / Dart IDE?=true,Enable Python IDE?=true'
grep -q 'ide_flutter = true' "$temp/chezmoi.toml"
grep -q 'ide_python = true' "$temp/chezmoi.toml"
grep -q 'ide_web = false' "$temp/chezmoi.toml"
chez init --no-tty --promptDefaults
grep -q 'ide_flutter = true' "$temp/chezmoi.toml"
chez execute-template < "$repo/dot_config/nvim/lua/config/features.lua.tmpl" > "$temp/lua/config/features.lua"
cp "$repo/dot_config/nvim/lua/config/ide_packs.lua" "$temp/lua/config/"
if command -v nvim >/dev/null; then
  DOTFILES_TEST_DIR="$temp" DOTFILES_TEST_REPO="$repo" nvim --headless -u NONE -l "$repo/tests/test-feature-packs.lua"
fi
DOTFILES_SETUP_FEATURES=1 chez init --no-tty --promptDefaults --promptBool 'Enable Neovim (base editor)?=false,Enable LilyPond (music engraving)?=false'
grep -q 'install_nvim = false' "$temp/chezmoi.toml"
# Existing feature preferences are retained, but the disabled editor isn't installed.
test -z "$(chez execute-template < "$repo/run_once_install-neovim.sh.tmpl")"
test -z "$(chez execute-template < "$repo/run_once_install-tree-sitter-cli.sh.tmpl")"
chez execute-template < "$repo/dot_config/nvim/lua/config/features.lua.tmpl" > "$temp/lua/config/features.lua"
grep -q 'nvim = false' "$temp/lua/config/features.lua"
echo 'Feature selection tests passed.'
