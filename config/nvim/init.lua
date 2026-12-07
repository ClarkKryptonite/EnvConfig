-- leader 必须在 lazy 加载插件之前设置，否则插件加载期间注册的 <leader> 映射会绑到默认的 "\"
vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- 内置的 lua 模块缓存（0.9+），替代已停止维护的 impatient.nvim
vim.loader.enable()

-- nvim-tree 要求：必须在使用 netrw 之前禁用它，所以放在插件加载之前
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- 基础选项与无插件依赖的全局键位
require("settings")
require("mappings")

-- 自定义脚本（先加载以便 lualine 状态组件直接使用）
require("users.autosave")

-- lazy.nvim 自举并按 lua/plugins/*.lua 懒加载全部插件
require("lazy-config")
