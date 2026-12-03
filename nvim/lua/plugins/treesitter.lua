return {
  'nvim-treesitter/nvim-treesitter',
  -- This plugin does not support lazy-loading
  lazy = false,
  build = ':TSUpdate',
  config = function()
    require('nvim-treesitter').setup {
      install_dir = vim.fn.stdpath 'data' .. '/site',
    }
    vim.api.nvim_create_autocmd('FileType', {
      callback = function()
        pcall(vim.treesitter.start)
      end,
    })
    local want = {
      'bash',
      'c',
      'diff',
      'html',
      'lua',
      'luadoc',
      'markdown',
      'markdown_inline',
      'query',
      'vim',
      'vimdoc',
      'python',
    }
    vim.api.nvim_create_autocmd('User', {
      pattern = 'VeryLazy',
      once = true,
      callback = function()
        local ts = require 'nvim-treesitter'
        local have = ts.get_installed()
        local need = vim.tbl_filter(function(p)
          return not vim.tbl_contains(have, p)
        end, want)
        if #need > 0 then
          ts.install(need):wait(300000)
        end
      end,
    })
  end,
}
