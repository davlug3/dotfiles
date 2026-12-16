local M = {}
local features = require('config.features')

local packs = {
  flutter = { parsers = { 'dart', 'yaml' }, servers = {}, mason = {}, plugins = { 'flutter-tools.nvim' } },
  web = { parsers = { 'javascript', 'typescript', 'tsx', 'html', 'css', 'json', 'vue' },
          servers = { 'ts_ls', 'vue_ls', 'html', 'cssls', 'jsonls', 'tailwindcss' }, mason = { 'typescript-language-server', 'vue-language-server', 'html-lsp', 'css-lsp', 'json-lsp', 'tailwindcss-language-server' }, plugins = { 'emmet-vim' } },
  python = { parsers = { 'python' }, servers = { 'pyright' }, mason = { 'pyright' }, plugins = {} },
  php = { parsers = { 'php', 'php_only', 'blade' }, servers = { 'intelephense' }, mason = { 'intelephense' }, plugins = {} },
  go = { parsers = { 'go', 'gomod', 'gowork' }, servers = { 'gopls' }, mason = { 'gopls' }, plugins = {} },
  rust = { parsers = { 'rust', 'toml' }, servers = { 'rust_analyzer' }, mason = { 'rust-analyzer' }, plugins = {} },
  cpp = { parsers = { 'c', 'cpp' }, servers = { 'clangd' }, mason = { 'clangd' }, plugins = {} },
  devops = { parsers = { 'bash', 'yaml', 'json', 'dockerfile', 'hcl', 'terraform', 'toml' },
             servers = { 'bashls', 'yamlls', 'jsonls', 'dockerls', 'terraformls' }, mason = { 'bash-language-server', 'yaml-language-server', 'json-lsp', 'dockerfile-language-server', 'terraform-ls' }, plugins = { 'vim-terraform' } },
}
local function selected(kind, base, selection)
  selection = selection or features
  local result, seen = {}, {}
  local function add(values)
    for _, value in ipairs(values) do
      if not seen[value] then
        result[#result + 1] = value
        seen[value] = true
      end
    end
  end
  if not selection.nvim then return result end
  add(base or {})
  for name, pack in pairs(packs) do
    if selection[name] then add(pack[kind] or {}) end
  end
  table.sort(result)
  return result
end
function M.parsers(selection)
  return selected('parsers', { 'lua', 'vim', 'vimdoc', 'query', 'markdown', 'markdown_inline' }, selection)
end
function M.servers(selection)
  return selected('servers', {}, selection)
end
function M.mason(selection)
  return selected('mason', { 'stylua', 'shfmt', 'taplo' }, selection)
end
function M.plugins(selection, base)
  if not selection.nvim then return {} end
  local result = selected('plugins', base or {}, selection)
  if selection.lilypond then result[#result + 1] = 'nvim-lilypond-suite' end
  return result
end
return M
