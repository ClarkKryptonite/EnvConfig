-- netrw 在 init.lua 里就已经关闭（必须在插件加载前），这里不再重复设置。

require("nvim-tree").setup({
	sort = {
		sorter = "case_sensitive",
	},
	diagnostics = {
		enable = true,
	},
	-- view.width 是 { min, max, padding } 形式的表，且会和默认值 deep merge。
	-- 原来写的 `width = {}` 等于没写（实测窗口仍是默认的 30），所以直接删掉。
	renderer = {
		group_empty = true,
	},
})
