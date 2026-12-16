local M = {}
local features = require('config.features')

local packs = {
  flutter = { parsers = { 'dart', 'yaml' }, servers = {} },
  web = { parsers = { 'javascript', 'typescript', 'tsx', 'html', 'css', 'json', 'vue' },
          servers = { 'ts_ls', 'vue_ls', 'html', 'cssls', 'jsonls', 'tailwindcss' } },
  python = { parsers = { 'python' }, servers = { 'pyright' } },
  php = { parsers = { 'php', 'php_only', 'blade' }, servers = { 'intelephense' } },
  go = { parsers = { 'go', 'gomod', 'gowork' }, servers = { 'gopls' } },
  rust = { parsers = { 'rust', 'toml' }, servers = { 'rust_analyzer' } },
  cpp = { parsers = { 'c', 'cpp' }, servers = { 'clangd' } },
  devops = { parsers = { 'bash', 'yaml', 'json', 'dockerfile', 'hcl', 'terraform', 'toml' },
             servers = { 'bashls', 'yamlls', 'jsonls', 'dockerls', 'terraformls' } },
}
local function selected(kind, base)
  local result, seen = {}, {}
  local function add(values)
    for _, value in ipairs(values) do
      if not seen[value] then
        result[#result + 1] = value
        seen[value] = true
      end
    end
  end
  add(base or {})
  for name, pack in pairs(packs) do
    if features[name] then add(pack[kind]) end
  end
  table.sort(result)
  return result
end
function M.parsers()
  return selected('parsers', { 'lua', 'vim', 'vimdoc', 'query', 'markdown', 'markdown_inline' })
end
function M.servers()
  return selected('servers', {})
end
return M
