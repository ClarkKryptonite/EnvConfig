local set = vim.opt

vim.notify = require("notify")

set.expandtab = true
set.smarttab = true
set.shiftwidth = 4
set.tabstop = 4

set.hlsearch = true
set.incsearch = true
set.ignorecase = true
set.smartcase = true

set.splitbelow = true
set.splitright = true
set.wrap = true
set.scrolloff = 5
set.fileencoding = "utf-8"
set.termguicolors = true

set.number = true
set.relativenumber = true
set.cursorline = true

-- fold --
-- nvim-treesitter 的 main 分支已经删掉了 nvim_treesitter#foldexpr() 这个 Vim 函数，
-- 折叠现在由 Neovim 内置的 vim.treesitter.foldexpr() 提供。
-- 不想要折叠的话，把 foldenable 改成 false 即可。
set.foldmethod = "expr"
set.foldexpr = "v:lua.vim.treesitter.foldexpr()"
set.foldenable = true
set.foldlevel = 99
-- 旧的 `normal! zx` workaround（telescope.nvim#559）已不再需要，故删除。
