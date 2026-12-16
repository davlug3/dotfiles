#!/usr/bin/env bash
set -Eeuo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
export XDG_DATA_HOME="$temp/data" XDG_CONFIG_HOME="$temp/config" XDG_STATE_HOME="$temp/state" XDG_CACHE_HOME="$temp/cache"
export NVIM_APPNAME=dotfiles-reconcile-test DOTFILES_RECONCILE_ROOT="$repo"
data="$XDG_DATA_HOME/$NVIM_APPNAME"
mkdir -p "$data/site/parser" "$data/site/queries/dart" "$data/site/queries/yaml" "$data/lazy/flutter-tools.nvim" "$data/lazy/emmet-vim" "$data/lazy/user-plugin" "$data/lazy/mason.nvim/lua" "$data/mason/packages/json-lsp" "$data/mason/packages/yaml-language-server" "$data/mason/packages/vue-language-server" "$data/mason/packages/user-package"
touch "$data/site/parser/"{dart,yaml,json,typescript,python,lua}.so
# Stub only Mason's asynchronous uninstall, exercising actual Lua selection,
# filesystem cleanup, and shared dependency preservation using Neovim.
cat > "$data/lazy/mason.nvim/lua/mason.lua" <<'LUA'
return { setup = function() end }
LUA
cat > "$data/lazy/mason.nvim/lua/mason-registry.lua" <<'LUA'
return { get_package = function(name)
  local path = vim.fn.stdpath('data') .. '/mason/packages/' .. name
  return {
    is_installed = function() return vim.fn.isdirectory(path) == 1 end,
    uninstall = function(_, _, callback)
      vim.fn.delete(path, 'rf')
      callback(true)
    end,
  }
end }
LUA
run() {
    DOTFILES_PREVIOUS_APPLIED="$1" DOTFILES_DESIRED="$2" nvim --headless -u NONE -i NONE -l "$repo/installers/reconcile-nvim.lua"
}
run install_nvim,ide_flutter,ide_web,ide_devops install_nvim,ide_devops
[[ ! -e "$data/site/parser/dart.so" && ! -e "$data/site/queries/dart" ]]
[[ ! -e "$data/site/parser/typescript.so" && ! -e "$data/lazy/flutter-tools.nvim" && ! -e "$data/lazy/emmet-vim" ]]
[[ ! -e "$data/mason/packages/vue-language-server" ]]
[[ -f "$data/site/parser/yaml.so" && -f "$data/site/parser/json.so" ]]
[[ -d "$data/mason/packages/json-lsp" && -d "$data/mason/packages/yaml-language-server" ]]
[[ -f "$data/site/parser/python.so" && -d "$data/lazy/user-plugin" && -d "$data/mason/packages/user-package" ]]
run install_nvim,ide_devops none
[[ ! -e "$data/site/parser/yaml.so" && ! -e "$data/site/parser/lua.so" ]]
[[ ! -e "$data/mason/packages/json-lsp" && ! -e "$data/lazy/mason.nvim" ]]
[[ -f "$data/site/parser/python.so" && -d "$data/lazy/user-plugin" && -d "$data/mason/packages/user-package" ]]
run install_nvim,ide_devops none
echo 'PASS: actual filesystem cleanup, shared parser/LSP preservation, unrelated files untouched, repeat cleanup'
