return {
  'tpope/vim-commentary',
  {
    -- Lazy: Neovim's core already detects terraform/hcl filetypes on its own,
    -- so this trigger fires without the plugin's ftdetect being loaded.
    'hashivim/vim-terraform',
    enabled = require('config.features').devops,
    ft = { 'terraform', 'hcl' },
  },
  {
    -- Lazy: loaded on the filetypes it supports, plus its own commands so
    -- :Emmet still works.
    'mattn/emmet-vim',
    enabled = require('config.features').web,
    ft = {
      'html',
      'css',
      'scss',
      'sass',
      'less',
      'javascript',
      'javascriptreact',
      'typescript',
      'typescriptreact',
      'vue',
      'php',
      'haml',
      'slim',
    },
    cmd = { 'Emmet', 'EmmetInstall' },
  },
}
