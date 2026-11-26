local map = vim.api.nvim_set_keymap
local opts = { noremap = true, silent = true }

local cmd = vim.api.nvim_create_autocmd

map("n", "<leader>mt", "<cmd>MarkdownPreviewToggle<CR>", opts)

-- markdown toc setting
vim.g.vmt_auto_update_on_save = 1
vim.g.mkdp_auto_close = 0
vim.g.mkdp_open_to_the_world = 0
vim.g.mkdp_theme = "light"

cmd("FileType", {
	pattern = "markdown",
	group = vim.api.nvim_create_augroup("MarkdownSnippet", { clear = true }),
	callback = function(ev)
		-- 这些映射必须是 buffer-local（{ buffer = ev.buf }），
		-- 否则打开过一次 markdown 之后，它们会在所有 buffer 里生效（比如在 .py 里插入 **<++>）。
		local function buf_map(mode, lhs, rhs)
			vim.keymap.set(mode, lhs, rhs, { buffer = ev.buf, silent = true, noremap = true })
		end

		-- enable table snippet（silent：避免每次打开 md 都 echo "Table Mode Enabled"）
		vim.cmd("silent TableModeEnable")

		-- normal mode keymap
		buf_map("n", "<leader>tc", "<cmd>GenTocMarked<CR>")
		buf_map("i", ";t", "<cmd>GenTocMarked<CR>")

		-- insert mode keymap
		-- function
		buf_map("i", ";o", "<cmd>MarkdownPreview<CR>")
		buf_map("i", ";O", "<cmd>MarkdownPreviewStop<CR>")
		buf_map("i", ";p", "<cmd>call mdip#MarkdownClipboardImage()<CR><Esc><Esc>A")
		-- snippet
		buf_map("i", ";f", "<Esc>/<++><CR>:nohlsearch<CR>c4l")
		buf_map("i", ";n", "---<Enter><Enter>")
		buf_map("i", ";b", "****<++><ESC>5hi")
		buf_map("i", ";s", "~~~~<++><ESC>5hi")
		buf_map("i", ";i", "**<++><ESC>4hi")
		buf_map("i", ";c", "``<++><ESC>4hi")
		buf_map("i", ";C", "```<Enter><++><Enter>```<Enter><Enter><++><Esc>4kA")
		buf_map("i", ";h", "====<Space><++><ESC>6hi")
		buf_map("i", ";r", "![](<++>)  <++><Esc>12hi")
		buf_map("i", ";a", "[](<++>)<++><Esc>10hi")
		buf_map("i", ";1", "#<Space><Enter><++><Esc>kA")
		buf_map("i", ";2", "##<Space><Enter><++><Esc>kA")
		buf_map("i", ";3", "###<Space><Enter><++><Esc>kA")
		buf_map("i", ";4", "####<Space><Enter><++><Esc>kA")
		buf_map("i", ";l", "--------<Enter><Enter>")
	end,
})
