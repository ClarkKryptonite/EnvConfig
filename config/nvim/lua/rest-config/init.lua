-- rest.nvim 会把 `vim.g.rest_nvim` 和插件内置默认值做 deep merge
-- （见 rest-nvim/config/init.lua 里的 vim.tbl_deep_extend("force", default_config, opts)），
-- 所以这里只写需要覆盖的字段，不要把整份默认配置拷贝过来：
--   1) 拷贝会随插件升级而过时；
--   2) 之前拷贝里的 `require("rest-nvim.api").VERSION` 会在启动时强制加载 rest.nvim。
--
-- 例：
-- vim.g.rest_nvim = {
-- 	request = { skip_ssl_verification = true },
-- 	ui = { keybinds = { prev = "H", next = "L" } },
-- }
vim.g.rest_nvim = {}

-- rest.nvim 用 fidget 显示请求进度；不 setup 的话 fidget 不会初始化 UI。
require("fidget").setup({})

-- rest.nvim v3 没有默认 keymap，只提供 :Rest 子命令。
local map = vim.keymap.set
map("n", "<leader>rr", "<cmd>Rest run<cr>", { desc = "Rest: 运行当前请求" })
map("n", "<leader>ro", "<cmd>Rest open<cr>", { desc = "Rest: 打开结果面板" })
map("n", "<leader>rl", "<cmd>Rest last<cr>", { desc = "Rest: 重跑上一个请求" })
