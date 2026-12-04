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

-- 体验相关 --
set.undofile = true -- 重启后仍可撤销
set.clipboard = "unnamedplus" -- 与系统剪贴板共享（macOS 用 pbcopy/pbpaste）
set.signcolumn = "yes" -- 固定 symbol 列，避免诊断出现时文本左右跳动
set.updatetime = 250 -- 更快的诊断/悬浮响应
set.timeoutlen = 300 -- 组合键等待更短

-- fold --
-- nvim-treesitter 的 main 分支已经删掉了 nvim_treesitter#foldexpr() 这个 Vim 函数，
-- 折叠现在由 Neovim 内置的 vim.treesitter.foldexpr() 提供。
-- 不想要折叠的话，把 foldenable 改成 false 即可。
set.foldmethod = "expr"
set.foldexpr = "v:lua.vim.treesitter.foldexpr()"
set.foldenable = true
set.foldlevel = 99
-- 旧的 `normal! zx` workaround（telescope.nvim#559）已不再需要，故删除。
