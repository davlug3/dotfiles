-- Flutter Tools owns the Dart language server; Mason must not start another.
-- The Flutter SDK (including dart) must be available on PATH.
return {
  {
    'nvim-flutter/flutter-tools.nvim',
    enabled = require('config.features').flutter,
    ft = { 'dart' },
    dependencies = {
      'nvim-lua/plenary.nvim',
      'hrsh7th/cmp-nvim-lsp',
      'mfussenegger/nvim-dap',
    },
    config = function()
      require('flutter-tools').setup({
        debugger = {
          enabled = true,
        },
        lsp = {
          capabilities = require('cmp_nvim_lsp').default_capabilities(),
          settings = {
            completeFunctionCalls = true,
            showTodos = true,
            enableSnippets = true,
          },
        },
      })
    end,
  },
}
