vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

-- Don't probe for Python/Ruby/Perl/Node remote-plugin hosts (cost ~50ms on every .py file).
-- LSP/formatters don't need them.
vim.g.loaded_python3_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_node_provider = 0

local opt = vim.opt
vim.opt.clipboard = 'unnamedplus'
opt.number = false
opt.mouse = 'a'
opt.showmode = true
opt.undofile = true
opt.signcolumn = 'no'
opt.cursorline = false
opt.scrolloff = 8
opt.confirm = false
opt.guicursor = ''
opt.incsearch = true
opt.fillchars = { eob = ' ' }
vim.opt.tabstop = 4
vim.opt.softtabstop = 4
vim.opt.shiftwidth = 4
vim.opt.expandtab = true
opt.wrap = false
vim.opt.updatetime = 50
vim.opt.hlsearch = true
vim.opt.smartindent = true
vim.opt.swapfile = false
vim.opt.backup = false
vim.opt.termguicolors = true
vim.opt.relativenumber = true
vim.opt.number = true
