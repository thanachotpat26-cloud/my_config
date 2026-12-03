return {
  'stevearc/oil.nvim',
  ---@module 'oil'
  ---@type oil.SetupOpts
  opts = {
    -- free <C-h>/<C-l> for split navigation (oil maps them to split/refresh)
    keymaps = { ['<C-h>'] = false, ['<C-l>'] = false },
  },
  dependencies = { 'nvim-mini/mini.icons' },
  lazy = false,
}
