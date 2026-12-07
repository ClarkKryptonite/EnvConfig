local map = vim.keymap.set

-- leader 在 init.lua 最开头设置（必须在 lazy 加载插件之前），这里不再重复设置。
-- 插件专属快捷键已收口到各自 lua/plugins/*.lua 的 keys 中，以便 lazy.nvim 按需加载。

--- 保存（不用 Insert 模式的 `;` 前缀，避免写 Java/C++/TS 等语言输入分号时卡顿 timeoutlen）
map({ "n", "i" }, "<C-s>", "<cmd>w<CR>", { desc = "保存当前文件" })
map("n", "<leader>ws", "<cmd>w<CR>", { desc = "保存当前文件" })
map("n", "<leader>wa", "<cmd>wa<CR>", { desc = "保存所有文件" })

--- Visual 模式上下移动选中行（首行/末行保护，避免 E16: Invalid range）
map("v", "J", function()
	local last = math.max(vim.fn.line("v"), vim.fn.line("."))
	if last >= vim.fn.line("$") then
		return ""
	end
	return ":m '>+1<CR>gv=gv"
end, { expr = true, silent = true, desc = "下移选中行" })

map("v", "K", function()
	local first = math.min(vim.fn.line("v"), vim.fn.line("."))
	if first <= 1 then
		return ""
	end
	return ":m '<-2<CR>gv=gv"
end, { expr = true, silent = true, desc = "上移选中行" })

--- 执行当前 Lua 脚本
map("n", "<leader>ss", "<cmd>luafile %<CR>", { desc = "执行当前 Lua 文件" })
map("n", "<leader>sw", "<cmd>w<CR><cmd>luafile %<CR>", { desc = "保存并执行当前 Lua 文件" })
map("n", "<leader>sa", "<cmd>wa<CR><cmd>luafile %<CR>", { desc = "全部保存并执行当前 Lua 文件" })

--- 分屏与标签页
map("n", "<leader>sv", "<C-w>v", { desc = "垂直分屏" })
map("n", "<leader>sh", "<C-w>s", { desc = "水平分屏" })
map("n", "<leader>se", "<C-w>=", { desc = "等宽分屏" })
map("n", "<leader>sx", "<C-w>q", { desc = "关闭当前分屏" })
map("n", "<leader>nn", "<cmd>tabnew<CR>", { desc = "新建标签页" })

--- 清除搜索高亮
map("n", "<leader>hh", "<cmd>nohlsearch<CR>", { desc = "清除搜索高亮" })
