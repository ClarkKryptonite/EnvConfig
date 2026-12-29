-- Nerd Font 辅助：用码位生成字符，避免源码中出现难以辨认的私有区字符。
-- 仅使用 BMP 内码位（<= U+FFFF），兼容 JetBrains JediTerm 与 iTerm2。
local function nf(cp)
	return vim.fn.nr2char(cp)
end

-- nvim-web-devicons v3 有 130+ 图标落在平面 15（U+F0000–U+FFFFF），UTF-8 为 4 字节，
-- JetBrains JediTerm 不渲染这些码位。只在 JediTerm 下将其回退到 BMP 内的通用文件图标。
local function patch_devicons_for_jediterm()
	local is_jediterm = vim.env.TERMINAL_EMULATOR == "JetBrains-JediTerm"
		or vim.env.TERM_PROGRAM == "JetBrains-JediTerm"
	if not is_jediterm then
		return
	end

	local FALLBACK = nf(0xF15B) -- nf-fa-file（BMP 内）

	local function bmp_only(s)
		if type(s) ~= "string" or s == "" then
			return s
		end
		local out, i = {}, 1
		while i <= #s do
			local b = s:byte(i)
			local n = b < 0x80 and 1 or (b < 0xE0 and 2) or (b < 0xF0 and 3) or 4
			out[#out + 1] = n == 4 and FALLBACK or s:sub(i, i + n - 1)
			i = i + n
		end
		return table.concat(out)
	end

	local function fix_deep(v, seen)
		if type(v) == "string" then
			return bmp_only(v)
		elseif type(v) == "table" then
			seen = seen or {}
			if seen[v] then
				return v
			end
			seen[v] = true
			for k, val in pairs(v) do
				v[k] = fix_deep(val, seen)
			end
		end
		return v
	end

	local devicons = require("nvim-web-devicons")

	local get_icon = devicons.get_icon
	devicons.get_icon = function(...)
		local icon, hl = get_icon(...)
		return bmp_only(icon), hl
	end

	local get_default_icon = devicons.get_default_icon
	devicons.get_default_icon = function(...)
		return fix_deep(get_default_icon(...))
	end

	for _, name in ipairs({
		"get_icons",
		"get_icons_by_filename",
		"get_icons_by_extension",
		"get_icons_by_operating_system",
		"get_icons_by_desktop_environment",
		"get_icons_by_window_manager",
	}) do
		local orig = devicons[name]
		if type(orig) == "function" then
			devicons[name] = function(...)
				return fix_deep(orig(...))
			end
		end
	end
end

return {
	-- 配色方案：必须最先加载
	{
		"EdenEast/nightfox.nvim",
		lazy = false,
		priority = 1000,
		config = function()
			vim.cmd.colorscheme("nightfox")
		end,
	},

	-- 通知弹窗：首次调用 vim.notify 时按需加载
	{
		"rcarriga/nvim-notify",
		lazy = true,
		init = function()
			vim.notify = function(...)
				vim.notify = require("notify")
				return vim.notify(...)
			end
		end,
		opts = {
			timeout = 3000,
			max_width = 80,
		},
	},

	-- 文件图标（按需加载，并在 JediTerm 下做 BMP 回退）
	{
		"nvim-tree/nvim-web-devicons",
		lazy = true,
		config = function()
			require("nvim-web-devicons").setup({})
			patch_devicons_for_jediterm()
		end,
	},

	-- 状态栏
	{
		"nvim-lualine/lualine.nvim",
		event = "VeryLazy",
		dependencies = { "nvim-tree/nvim-web-devicons" },
		config = function()
			local autosave = require("users.autosave")
			require("lualine").setup({
				options = {
					component_separators = { left = "", right = "" },
					section_separators = { left = "", right = "" },
				},
				sections = {
					lualine_a = { "mode" },
					lualine_b = { "branch", "diff", "diagnostics" },
					lualine_c = { "filename" },
					lualine_x = {
						{
							function()
								return autosave.get_status()
							end,
							color = function()
								return { fg = vim.g.Autosave_enabled and "#98be65" or "#ff8800" }
							end,
						},
						"encoding",
						"fileformat",
						"filetype",
					},
					lualine_y = { "progress" },
					lualine_z = { "location" },
				},
			})
		end,
	},

	-- Buffer 标签栏
	{
		"romgrk/barbar.nvim",
		event = "VeryLazy",
		dependencies = { "nvim-tree/nvim-web-devicons" },
		-- 必须在插件被 source 之前设置，否则 barbar 会先用默认值 setup 一次
		init = function()
			vim.g.barbar_auto_setup = false
		end,
		keys = {
			{ "[b", "<cmd>BufferPrevious<CR>", desc = "上一个 Buffer" },
			{ "]b", "<cmd>BufferNext<CR>", desc = "下一个 Buffer" },
			{ "<leader><<", "<cmd>BufferMovePrevious<CR>", desc = "左移 Buffer" },
			{ "<leader>>>", "<cmd>BufferMoveNext<CR>", desc = "右移 Buffer" },
			{ "[B", "<cmd>BufferGoto 1<CR>", desc = "跳到第 1 个 Buffer" },
			{ "]B", "<cmd>BufferLast<CR>", desc = "跳到最后一个 Buffer" },
			{ "<leader>b2", "<cmd>BufferGoto 2<CR>", desc = "跳到第 2 个 Buffer" },
			{ "<leader>b3", "<cmd>BufferGoto 3<CR>", desc = "跳到第 3 个 Buffer" },
			{ "<leader>b4", "<cmd>BufferGoto 4<CR>", desc = "跳到第 4 个 Buffer" },
			{ "<leader>b5", "<cmd>BufferGoto 5<CR>", desc = "跳到第 5 个 Buffer" },
			{ "<leader>b6", "<cmd>BufferGoto 6<CR>", desc = "跳到第 6 个 Buffer" },
			{ "<leader>b7", "<cmd>BufferGoto 7<CR>", desc = "跳到第 7 个 Buffer" },
			{ "<leader>b8", "<cmd>BufferGoto 8<CR>", desc = "跳到第 8 个 Buffer" },
			{ "<leader>b9", "<cmd>BufferGoto 9<CR>", desc = "跳到第 9 个 Buffer" },
			{ "<leader>bc", "<cmd>BufferClose<CR>", desc = "关闭当前 Buffer" },
			{ "<leader>bx", "<cmd>BufferClose!<CR>", desc = "强制关闭当前 Buffer" },
			{ "<leader>bo", "<cmd>BufferCloseAllButCurrent<CR>", desc = "关闭其他所有 Buffer" },
			{ "<leader>bp", "<cmd>BufferPick<CR>", desc = "快速选择 Buffer" },
			{ "<leader>bb", "<cmd>BufferOrderByBufferNumber<CR>", desc = "按编号排序 Buffer" },
			{ "<leader>bd", "<cmd>BufferOrderByDirectory<CR>", desc = "按目录排序 Buffer" },
			{ "<leader>bn", "<cmd>tabnew<CR>", desc = "新建标签页" },
			{ "<leader>bl", "<cmd>BufferOrderByLanguage<CR>", desc = "按语言排序 Buffer" },
		},
		opts = {
			animation = true,
			-- 打开 nvim-tree 时自动偏移标签栏，避免压在文件树上方
			sidebar_filetypes = {
				NvimTree = true,
			},
			icons = {
				buffer_index = false,
				buffer_number = false,
				button = nf(0xF467), -- BMP 内关闭图标
				diagnostics = {
					[vim.diagnostic.severity.ERROR] = { enabled = true, icon = nf(0xF057) },
					[vim.diagnostic.severity.WARN] = { enabled = false },
					[vim.diagnostic.severity.INFO] = { enabled = false },
					[vim.diagnostic.severity.HINT] = { enabled = true },
				},
				filetype = {
					custom_colors = false,
					enabled = true,
				},
				separator = { left = "▎", right = "" },
				modified = { button = "●" },
				pinned = { button = nf(0xF08D), filename = true, separator = { right = "" } },
				alternate = { filetype = { enabled = false } },
				current = { buffer_index = true },
				inactive = { button = "×" },
				visible = { modified = { buffer_number = false } },
			},
		},
	},

	-- 快捷键提示面板
	{
		"folke/which-key.nvim",
		event = "VeryLazy",
		opts = {
			spec = {
				{ "<leader>a", group = "文件树" },
				{ "<leader>b", group = "Buffer" },
				{ "<leader>c", group = "代码" },
				{ "<leader>f", group = "查找 (Telescope)" },
				{ "<leader>g", group = "Git" },
				{ "<leader>m", group = "Markdown" },
				{ "<leader>r", group = "格式化/HTTP/重命名" },
				{ "<leader>s", group = "分屏/脚本" },
				{ "<leader>w", group = "保存" },
				{ "<leader><leader>", group = "Hop 跳转" },
				{ "[", group = "上一个" },
				{ "]", group = "下一个" },
			},
		},
		keys = {
			{
				"<leader>?",
				function()
					require("which-key").show({ global = false })
				end,
				desc = "查看当前 Buffer 快捷键",
			},
		},
	},
}
