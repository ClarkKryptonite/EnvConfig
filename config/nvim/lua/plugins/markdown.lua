-- Markdown 专属 buffer-local 快捷键与自动开启表格模式
local function setup_markdown_buffer(bufnr)
	if not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].filetype ~= "markdown" then
		return
	end

	local function buf_map(mode, lhs, rhs, desc)
		vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, silent = true, desc = desc })
	end

	-- 静默启用表格模式，避免每次打开 md 都 echo "Table Mode Enabled"
	vim.api.nvim_buf_call(bufnr, function()
		pcall(vim.cmd, "silent TableModeEnable")
	end)

	-- Normal 模式
	buf_map("n", "<leader>tc", "<cmd>GenTocMarked<CR>", "Markdown: 生成目录 (TOC)")

	-- Insert 模式功能键（仅在 markdown buffer 生效）
	buf_map("i", ";t", "<cmd>GenTocMarked<CR>", "Markdown: 生成目录")
	buf_map("i", ";o", "<cmd>MarkdownPreview<CR>", "Markdown: 打开预览")
	buf_map("i", ";O", "<cmd>MarkdownPreviewStop<CR>", "Markdown: 关闭预览")
	buf_map("i", ";p", "<cmd>call mdip#MarkdownClipboardImage()<CR><Esc><Esc>A", "Markdown: 粘贴剪贴板图片")

	-- Insert 模式快捷片段
	buf_map("i", ";f", "<Esc>/<++><CR>:nohlsearch<CR>c4l", "Markdown: 跳到下一个占位符")
	buf_map("i", ";n", "---<Enter><Enter>", "Markdown: 分隔线")
	buf_map("i", ";b", "****<++><ESC>5hi", "Markdown: 加粗")
	buf_map("i", ";s", "~~~~<++><ESC>5hi", "Markdown: 删除线")
	buf_map("i", ";i", "**<++><ESC>4hi", "Markdown: 斜体")
	buf_map("i", ";c", "``<++><ESC>4hi", "Markdown: 行内代码")
	buf_map("i", ";C", "```<Enter><++><Enter>```<Enter><Enter><++><Esc>4kA", "Markdown: 代码块")
	buf_map("i", ";h", "====<Space><++><ESC>6hi", "Markdown: 高亮")
	buf_map("i", ";r", "![](<++>)  <++><Esc>12hi", "Markdown: 图片链接")
	buf_map("i", ";a", "[](<++>)<++><Esc>10hi", "Markdown: 超链接")
	buf_map("i", ";1", "#<Space><Enter><++><Esc>kA", "Markdown: 一级标题")
	buf_map("i", ";2", "##<Space><Enter><++><Esc>kA", "Markdown: 二级标题")
	buf_map("i", ";3", "###<Space><Enter><++><Esc>kA", "Markdown: 三级标题")
	buf_map("i", ";4", "####<Space><Enter><++><Esc>kA", "Markdown: 四级标题")
	buf_map("i", ";l", "--------<Enter><Enter>", "Markdown: 长分隔线")
end

return {
	{
		"iamcco/markdown-preview.nvim",
		ft = { "markdown" },
		cmd = { "MarkdownPreviewToggle", "MarkdownPreview", "MarkdownPreviewStop" },
		build = function()
			vim.fn["mkdp#util#install"]()
		end,
		init = function()
			vim.g.mkdp_filetypes = { "markdown" }
			vim.g.mkdp_auto_close = 0
			vim.g.mkdp_open_to_the_world = 0
			vim.g.mkdp_theme = "light"
		end,
		keys = {
			{
				"<leader>mt",
				function()
					if vim.bo.filetype ~= "markdown" then
						vim.notify("当前不是 Markdown 文件，已跳过预览", vim.log.levels.WARN, { title = "Markdown" })
						return
					end
					if vim.fn.exists(":MarkdownPreviewToggle") == 2 then
						vim.cmd("MarkdownPreviewToggle")
					end
				end,
				desc = "Markdown: 切换实时预览",
			},
		},
	},

	{
		"dhruvasagar/vim-table-mode",
		ft = { "markdown" },
		config = function()
			vim.api.nvim_create_autocmd("FileType", {
				pattern = "markdown",
				group = vim.api.nvim_create_augroup("MarkdownSnippet", { clear = true }),
				callback = function(ev)
					setup_markdown_buffer(ev.buf)
				end,
			})
			-- 首次打开 markdown 文件触发懒加载时 FileType 已触发完毕，主动初始化当前 buffer
			setup_markdown_buffer(vim.api.nvim_get_current_buf())
		end,
	},

	{
		"mzlogin/vim-markdown-toc",
		ft = { "markdown" },
		init = function()
			vim.g.vmt_auto_update_on_save = 1
		end,
	},

	{
		"ferrine/md-img-paste.vim",
		ft = { "markdown" },
	},
}
