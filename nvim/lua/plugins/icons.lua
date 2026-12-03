return {
  'nvim-mini/mini.icons',
  lazy = true,
  opts = {},
  init = function()
    -- Lets plugins that expect nvim-web-devicons (Telescope, etc.) use mini.icons instead
    package.preload['nvim-web-devicons'] = function()
      require('mini.icons').mock_nvim_web_devicons()
      return package.loaded['nvim-web-devicons']
    end
  end,
}
