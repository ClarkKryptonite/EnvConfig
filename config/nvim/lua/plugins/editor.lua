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

	-- 会话管理：仅当上次停留的页面是当前目录本身或其中文件时才自动恢复，否则保持默认空界面
	{
		"Shatur/neovim-session-manager",
		lazy = false,
		dependencies = { "nvim-lua/plenary.nvim" },
		config = function()
			local Path = require("plenary.path")
			local config = require("session_manager.config")
			local session_manager = require("session_manager")

			-- 规范化路径（解析软链接并去掉末尾斜杠），避免 macOS 软链接或前缀相似目录误判
			local function normalize_path(path)
				if not path or path == "" then
					return nil
				end
				local expanded = vim.fn.fnamemodify(path, ":p")
				local real = vim.uv.fs_realpath(expanded) or expanded
				if #real > 1 then
					real = real:gsub("/+$", "")
				end
				return real
			end

			local function is_inside_dir(path, dir)
				local target = normalize_path(path)
				local base = normalize_path(dir)
				if not target or not base then
					return false
				end
				if base == "/" then
					return target:sub(1, 1) == "/"
				end
				return target == base or target:sub(1, #base + 1) == (base .. "/")
			end

			local function is_current_buf_in_cwd(cwd)
				local buf = vim.api.nvim_get_current_buf()
				local bufname = vim.api.nvim_buf_get_name(buf)
				local buftype = vim.bo[buf].buftype
				if buftype ~= "" or bufname == "" then
					return false
				end
				return is_inside_dir(bufname, cwd)
			end

			-- 只读取文件末尾最多 64 字节，避免读入整个会话文件
			local function read_session_valid_marker(session_file)
				local fd = vim.uv.fs_open(session_file, "r", 438)
				if not fd then
					return nil
				end
				local stat = vim.uv.fs_fstat(fd)
				if not stat or stat.size == 0 then
					vim.uv.fs_close(fd)
					return nil
				end
				local read_size = math.min(stat.size, 64)
				local offset = stat.size - read_size
				local chunk = vim.uv.fs_read(fd, read_size, offset)
				vim.uv.fs_close(fd)
				if not chunk then
					return nil
				end
				local last_line = chunk:match("([^\r\n]+)[\r\n]*$")
				if not last_line then
					return nil
				end
				local marker = last_line:match('^"%s*sm_in_cwd:%s*([01])%s*$')
				if marker == "1" then
					return true
				elseif marker == "0" then
					return false
				end
				return nil
			end

			require("session_manager").setup({
				sessions_dir = Path:new(vim.fn.stdpath("data"), "sessions"),
				-- 关闭内置自动加载，改由下方 VimEnter 按“上次页面是否属于当前目录”精确控制
				autoload_mode = config.AutoloadMode.Disabled,
				autosave_last_session = true,
				autosave_ignore_not_normal = true,
				autosave_ignore_filetypes = { "gitcommit" },
				autosave_only_in_session = false,
				max_path_length = 80,
			})

			local group = vim.api.nvim_create_augroup("UserSessionFilter", { clear = true })

			-- 保存会话后，在文件末尾写入 Vimscript 注释标记，便于下次启动零副作用判断
			vim.api.nvim_create_autocmd("User", {
				group = group,
				pattern = "SessionSavePost",
				callback = function()
					local cwd = vim.uv.cwd()
					if not cwd then
						return
					end
					local session = config.dir_to_session_filename(cwd)
					if not session:exists() then
						return
					end
					local in_cwd = is_current_buf_in_cwd(cwd)
					local fd = vim.uv.fs_open(session.filename, "a", 420)
					if not fd then
						return
					end
					vim.uv.fs_write(fd, '\n" sm_in_cwd: ' .. (in_cwd and "1" or "0") .. "\n")
					vim.uv.fs_close(fd)
				end,
			})

			-- 不带参数启动时，仅当当前目录存在会话且上次停留页面在当前目录内才恢复
			vim.api.nvim_create_autocmd("VimEnter", {
				group = group,
				nested = true,
				callback = function()
					if vim.fn.argc() > 0 or vim.g.started_with_stdin then
						return
					end
					local cwd = vim.uv.cwd()
					if not cwd then
						return
					end
					local session = config.dir_to_session_filename(cwd)
					if not session:exists() then
						return
					end
					local marker = read_session_valid_marker(session.filename)
					if marker == false then
						return
					end
					session_manager.load_current_dir_session(true)
					-- 对尚未写入标记的旧会话做一次兜底校验
					if marker == nil and not is_current_buf_in_cwd(cwd) then
						local empty_buf = vim.api.nvim_create_buf(true, false)
						vim.api.nvim_set_current_buf(empty_buf)
						for _, buf in ipairs(vim.api.nvim_list_bufs()) do
							if buf ~= empty_buf and vim.api.nvim_buf_is_valid(buf) then
								pcall(vim.api.nvim_buf_delete, buf, { force = true })
							end
						end
						pcall(function()
							session:rm()
						end)
					end
				end,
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
