require("nvim-treesitter").install({
	"python",
	"lua",
	"java",
	"kotlin",
	"javascript",
	"html",
	"typescript",
	"tsx",
	"json",
	"yaml",
	"http",
	"xml",
	"graphql",
	"toml",
})

-- main 分支不再自动开启高亮（旧的 require("nvim-treesitter.configs").setup() 也已不存在），
-- 需要自己调用 vim.treesitter.start()。
-- 用 pcall：某个 parser 的 query 和 parser 版本不匹配时（例如 kotlin），不应该让 FileType 报错。
vim.api.nvim_create_autocmd("FileType", {
	callback = function(ev)
		pcall(vim.treesitter.start, ev.buf)
	end,
})
