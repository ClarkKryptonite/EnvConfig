return {
	{
		"nvim-treesitter/nvim-treesitter",
		lazy = false,
		branch = "main",
		build = ":TSUpdate",
		config = function()
			require("nvim-treesitter").install({
				"python",
				"lua",
				"java",
				"kotlin",
				"go",
				"gomod",
				"gosum",
				"sql",
				"javascript",
				"typescript",
				"tsx",
				"html",
				"css",
				"json",
				"yaml",
				"toml",
				"http",
				"xml",
				"graphql",
				"c",
				"cpp",
				"bash",
				"markdown",
				"markdown_inline",
				"vim",
				"vimdoc",
			})

			-- main 分支不再自动开启高亮，需要通过 Neovim 内置的 vim.treesitter.start() 启用。
			-- 用 pcall：某个 parser 与 query 版本偶发不匹配时不中断 FileType 事件。
			vim.api.nvim_create_autocmd("FileType", {
				group = vim.api.nvim_create_augroup("UserTreesitterStart", { clear = true }),
				callback = function(ev)
					pcall(vim.treesitter.start, ev.buf)
				end,
			})
		end,
	},
}
