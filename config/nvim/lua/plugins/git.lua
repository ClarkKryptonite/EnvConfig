return {
	-- Git 行内变更标记与 Blame
	{
		"lewis6991/gitsigns.nvim",
		event = { "BufReadPre", "BufNewFile" },
		opts = {
			current_line_blame = true,
			current_line_blame_opts = {
				-- 250ms 防抖：避免长按 j/k 快速滚动时每行立即触发 git blame 造成卡顿
				delay = 250,
			},
			current_line_blame_formatter = "    <author>, <author_time:%R> - <summary>",
			preview_config = {
				border = "rounded",
			},
			on_attach = function(bufnr)
				local gs = require("gitsigns")

				local function map(mode, lhs, rhs, opts)
					opts = opts or {}
					opts.buffer = bufnr
					vim.keymap.set(mode, lhs, rhs, opts)
				end

				-- Hunk 导航（替代已废弃的 next_hunk / prev_hunk）
				map("n", "]c", function()
					if vim.wo.diff then
						vim.cmd.normal({ "]c", bang = true })
					else
						gs.nav_hunk("next")
					end
				end, { desc = "Git: 下一个变更块" })

				map("n", "[c", function()
					if vim.wo.diff then
						vim.cmd.normal({ "[c", bang = true })
					else
						gs.nav_hunk("prev")
					end
				end, { desc = "Git: 上一个变更块" })

				-- Actions
				map("n", "<leader>gs", gs.stage_hunk, { desc = "Git: 暂存/取消暂存当前块" })
				map("n", "<leader>gr", gs.reset_hunk, { desc = "Git: 重置当前块" })
				map("v", "<leader>gs", function()
					gs.stage_hunk({ vim.fn.line("."), vim.fn.line("v") })
				end, { desc = "Git: 暂存选中行" })
				map("v", "<leader>gr", function()
					gs.reset_hunk({ vim.fn.line("."), vim.fn.line("v") })
				end, { desc = "Git: 重置选中行" })
				map("n", "<leader>gS", gs.stage_buffer, { desc = "Git: 暂存整个文件" })
				map("n", "<leader>gu", gs.stage_hunk, { desc = "Git: 撤销暂存当前块 (toggle)" })
				map("n", "<leader>gR", gs.reset_buffer, { desc = "Git: 重置整个文件" })
				map("n", "<leader>gl", gs.preview_hunk, { desc = "Git: 预览当前块" })
				map("n", "<leader>gd", gs.diffthis, { desc = "Git: 与暂存区 Diff" })
				map("n", "<leader>gD", function()
					gs.diffthis("~")
				end, { desc = "Git: 与上一提交 Diff" })
				map("n", "<leader>td", gs.preview_hunk_inline, { desc = "Git: 行内预览删除内容" })

				-- Text object
				map({ "o", "x" }, "ih", gs.select_hunk, { desc = "Git: 选中当前变更块" })
			end,
		},
	},

	-- Git Diff / 文件历史视图（按命令懒加载，不再拷贝 178 行默认配置）
	{
		"sindrets/diffview.nvim",
		dependencies = { "nvim-tree/nvim-web-devicons" },
		cmd = {
			"DiffviewOpen",
			"DiffviewClose",
			"DiffviewToggleFiles",
			"DiffviewFocusFiles",
			"DiffviewFileHistory",
		},
		opts = {},
	},
}
