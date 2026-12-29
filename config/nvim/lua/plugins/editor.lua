return {
	-- 文件树（netrw 已在 init.lua 开头禁用）
	{
		"nvim-tree/nvim-tree.lua",
		dependencies = { "nvim-tree/nvim-web-devicons" },
		cmd = { "NvimTreeToggle", "NvimTreeFocus", "NvimTreeClose", "NvimTreeFindFile" },
		keys = {
			{ "<leader>at", "<cmd>NvimTreeToggle<CR>", desc = "开关文件树" },
			{ "<leader>af", "<cmd>NvimTreeFindFile<CR>", desc = "在文件树中定位当前文件" },
		},
		opts = {
			sort = {
				sorter = "case_sensitive",
			},
			diagnostics = {
				enable = true,
			},
			renderer = {
				group_empty = true,
			},
		},
	},

	-- 模糊搜索
	{
		"nvim-telescope/telescope.nvim",
		version = "*",
		cmd = "Telescope",
		dependencies = {
			"nvim-lua/plenary.nvim",
			"nvim-tree/nvim-web-devicons",
			{ "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
		},
		keys = {
			{ "<leader>ff", "<cmd>Telescope find_files<CR>", desc = "查找文件" },
			{ "<leader>fg", "<cmd>Telescope live_grep<CR>", desc = "全局内容搜索" },
			{ "<leader>fb", "<cmd>Telescope buffers<CR>", desc = "切换 Buffer" },
			{ "<leader>fh", "<cmd>Telescope help_tags<CR>", desc = "搜索帮助文档" },
			{ "<leader>fd", "<cmd>Telescope diagnostics<CR>", desc = "搜索诊断信息" },
			{ "<leader>fk", "<cmd>Telescope keymaps<CR>", desc = "搜索快捷键" },
			{ "<leader>fr", "<cmd>Telescope oldfiles<CR>", desc = "最近打开的文件" },
		},
		config = function()
			local telescope = require("telescope")
			telescope.setup({
				defaults = {
					file_ignore_patterns = { "^%.git/" },
				},
			})
			-- fzf 扩展为原生 C 实现，make 失败时不影响 telescope 本身
			pcall(telescope.load_extension, "fzf")
		end,
	},

	-- 会话管理：AutoloadMode.CurrentDir 需要在 VimEnter 时生效，因此不延迟加载
	{
		"Shatur/neovim-session-manager",
		lazy = false,
		dependencies = { "nvim-lua/plenary.nvim" },
		config = function()
			local Path = require("plenary.path")
			local config = require("session_manager.config")
			require("session_manager").setup({
				sessions_dir = Path:new(vim.fn.stdpath("data"), "sessions"),
				autoload_mode = config.AutoloadMode.CurrentDir,
				autosave_last_session = true,
				autosave_ignore_not_normal = true,
				autosave_ignore_filetypes = { "gitcommit" },
				autosave_only_in_session = false,
				max_path_length = 80,
			})
		end,
	},

	-- 快速字符跳转（合并配置，修复原先 lazy spec 与 hop-config 重复 setup 导致 keys 被覆盖的问题）
	{
		"smoka7/hop.nvim",
		version = "*",
		opts = {
			keys = "etovxqpdygfblzhckisuran",
			case_insensitive = true,
		},
		keys = {
			{
				"f",
				function()
					require("hop").hint_char1({
						direction = require("hop.hint").HintDirection.AFTER_CURSOR,
						current_line_only = true,
					})
				end,
				mode = { "n", "x", "o" },
				desc = "Hop: 行内向后找字符",
			},
			{
				"<leader><leader>f",
				function()
					require("hop").hint_char1({
						direction = require("hop.hint").HintDirection.AFTER_CURSOR,
					})
				end,
				mode = { "n", "x", "o" },
				desc = "Hop: 全文向后找字符",
			},
			{
				"F",
				function()
					require("hop").hint_char1({
						direction = require("hop.hint").HintDirection.BEFORE_CURSOR,
						current_line_only = true,
					})
				end,
				mode = { "n", "x", "o" },
				desc = "Hop: 行内向前找字符",
			},
			{
				"<leader><leader>F",
				function()
					require("hop").hint_char1({
						direction = require("hop.hint").HintDirection.BEFORE_CURSOR,
					})
				end,
				mode = { "n", "x", "o" },
				desc = "Hop: 全文向前找字符",
			},
			{
				"t",
				function()
					require("hop").hint_char1({
						direction = require("hop.hint").HintDirection.AFTER_CURSOR,
						hint_offset = -1,
						current_line_only = true,
					})
				end,
				mode = { "n", "x", "o" },
				desc = "Hop: 行内向后跳至字符前",
			},
			{
				"<leader><leader>t",
				function()
					require("hop").hint_char1({
						direction = require("hop.hint").HintDirection.AFTER_CURSOR,
						hint_offset = -1,
					})
				end,
				mode = { "n", "x", "o" },
				desc = "Hop: 全文向后跳至字符前",
			},
			{
				"T",
				function()
					require("hop").hint_char1({
						direction = require("hop.hint").HintDirection.BEFORE_CURSOR,
						hint_offset = 1,
						current_line_only = true,
					})
				end,
				mode = { "n", "x", "o" },
				desc = "Hop: 行内向前跳至字符后",
			},
			{
				"<leader><leader>T",
				function()
					require("hop").hint_char1({
						direction = require("hop.hint").HintDirection.BEFORE_CURSOR,
						hint_offset = 1,
					})
				end,
				mode = { "n", "x", "o" },
				desc = "Hop: 全文向前跳至字符后",
			},
		},
	},

	-- 包裹编辑与重复
	{
		"tpope/vim-surround",
		event = "VeryLazy",
		dependencies = { "tpope/vim-repeat" },
	},

	-- 配合 Neovim 0.10+ 原生 gc/gcc 注释，支持 TSX/JSX/Vue/HTML 等多语言注入注释
	-- （已移除不再需要的 tpope/vim-commentary）
	{
		"folke/ts-comments.nvim",
		event = "VeryLazy",
		opts = {},
	},
}
