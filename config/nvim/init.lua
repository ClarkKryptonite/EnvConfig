-- leader 必须在 lazy 加载插件之前设置，否则插件加载期间注册的 <leader> 映射会绑到默认的 "\"
vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- 内置的 lua 模块缓存（0.9+），替代已停止维护的 impatient.nvim
vim.loader.enable()

-- nvim-tree 要求：必须在使用 netrw 之前禁用它，所以放在插件加载之前
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

require("lazy-config")
require("settings")
require("mappings")
require("telescope-config")
require("colorschemes-config.nightfox")
require("nvim-tree-config")
require("lsp-config.mason")
require("lsp-config.mason-lspconfig")
require("lsp-config.formatter")
require("lsp-config.nvim-cmp")
require("lualine-config")
require("barbar-config")
require("treesitter-config")
require("autopairs-config")
require("markdown-config")
require("git-config.gitsigns")
require("git-config.diffview")
require("session-manager-config")
require("hop-config")
require("rest-config")
-- 自己写的脚本
require("users.autosave")
