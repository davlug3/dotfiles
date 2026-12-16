-- Run under nvim -u NONE before removing an owned Neovim executable.
-- Only remove artifacts from the previous effective selection that are no longer needed.
local root = assert(vim.env.DOTFILES_RECONCILE_ROOT)
local function decode(value)
  local result = {}
  for key in (value or ''):gmatch('[^,]+') do
    key = key:gsub('^install_', ''):gsub('^ide_', '')
    result[key] = true
  end
  return result
end
local before = decode(vim.env.DOTFILES_PREVIOUS_APPLIED)
local after = decode(vim.env.DOTFILES_DESIRED)
vim.opt.rtp:prepend(root .. '/dot_config/nvim')
package.loaded['config.features'] = after
local packs = require('config.ide_packs')
local data = vim.fn.stdpath('data')
local uv = vim.uv or vim.loop
local function diff(old, new)
  local keep, result = {}, {}
  for _, value in ipairs(new) do keep[value] = true end
  for _, value in ipairs(old) do
    if not keep[value] then result[#result + 1] = value end
  end
  return result
end
local function remove(path)
  local stat = uv.fs_lstat(path)
  if not stat then return end
  -- Never follow a symbolic link into a system or third-party directory.
  if stat.type == 'link' then
    assert(uv.fs_unlink(path), 'Unable to unlink ' .. path)
  else
    assert(vim.fn.delete(path, stat.type == 'directory' and 'rf' or '') == 0, 'Unable to remove ' .. path)
  end
  print('Removed ' .. path)
end

-- Mason owns executable links and package receipts. Use its uninstaller rather
-- than deleting package directories and leaving broken links behind.
local mason_root = data .. '/mason'
local remove_mason = diff(packs.mason(before), packs.mason(after))
for _, name in ipairs(remove_mason) do
  if uv.fs_stat(mason_root .. '/packages/' .. name) then
    vim.opt.rtp:prepend(data .. '/lazy/mason.nvim')
    require('mason').setup({ install_root_dir = mason_root, PATH = 'skip' })
    local pkg = require('mason-registry').get_package(name)
    local done, success, err = false, false, nil
    if pkg:is_installed() then
      pkg:uninstall({}, function(ok, why) success, err, done = ok, why, true end)
      assert(vim.wait(120000, function() return done end, 50), 'Timed out uninstalling ' .. name)
      assert(success, 'Mason uninstall failed for ' .. name .. ': ' .. tostring(err))
      print('Removed Mason package ' .. name)
    end
  end
end
-- Tree-sitter's default install directory is stdpath('data')/site.
-- Remove only known parser files and their matching query directory.
for _, lang in ipairs(diff(packs.parsers(before), packs.parsers(after))) do
  for _, ext in ipairs({ 'so', 'dll', 'dylib' }) do
    remove(data .. '/site/parser/' .. lang .. '.' .. ext)
  end
  remove(data .. '/site/queries/' .. lang)
end

local optional = { ['flutter-tools.nvim'] = true, ['nvim-lilypond-suite'] = true,
                   ['emmet-vim'] = true, ['vim-terraform'] = true }
local lock = vim.json.decode(table.concat(vim.fn.readfile(root .. '/dot_config/nvim/lazy-lock.json'), '\n'))
local base = {}
for name in pairs(lock) do
  if not optional[name] and name:match('^[%w._-]+$') then base[#base + 1] = name end
end
-- Lazy itself and Mason are removed last, after the cleanup above.
for _, name in ipairs(diff(packs.plugins(before, base), packs.plugins(after, base))) do
  remove(data .. '/lazy/' .. name)
end
