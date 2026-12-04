-- Utilities for creating configurations
local util = require("formatter.util")

-- prettier 公共配置：路径必须 shellescape，否则文件名或目录带空格时
-- formatter.nvim 拼出的命令会被 shell 拆成多个参数，prettier 会报错
local function prettier()
	return {
		exe = "prettier",
		args = {
			"--stdin-filepath",
			util.escape_path(util.get_current_buffer_file_path()),
		},
		stdin = true,
		try_node_modules = true,
	}
end

-- Provides the Format, FormatWrite, FormatLock, and FormatWriteLock commands
require("formatter").setup({
	-- Enable or disable logging
	logging = true,
	-- Set the log level（WARN：只提示警告和错误，缺工具时能看见）
	log_level = vim.log.levels.WARN,
	-- All formatter configurations are opt-in
	filetype = {
		-- ========== Lua ==========
		lua = {
			-- 只保留一个 stylua 配置：上游模块 + 自定义函数会导致 stylua 连续跑两遍
			function()
				if util.get_current_buffer_file_name() == "special.lua" then
					return nil
				end
				return {
					exe = "stylua",
					args = {
						"--search-parent-directories",
						"--stdin-filepath",
						util.escape_path(util.get_current_buffer_file_path()),
						"--",
						"-",
					},
					stdin = true,
				}
			end,
		},

		-- ========== JavaScript / TypeScript ==========
		javascript = { prettier },
		typescript = { prettier },
		javascriptreact = { prettier },
		typescriptreact = { prettier },
		vue = { prettier },
		-- svelte 的 parser 不在 prettier 核心里，需要先装 prettier-plugin-svelte，
		-- 否则会报 "No parser could be inferred"，装好后再取消下面这行注释：
		-- svelte = { prettier },

		-- ========== HTML / CSS ==========
		html = { prettier },
		css = { prettier },
		scss = { prettier },
		less = { prettier },

		-- ========== JSON ==========
		json = { prettier },
		jsonc = { prettier },
		json5 = { prettier },

		-- ========== YAML ==========
		yaml = { prettier },

		-- ========== Python ==========
		python = {
			require("formatter.filetypes.python").black,
		},

		-- ========== C / C++ ==========
		c = {
			require("formatter.filetypes.c").clangformat,
		},
		cpp = {
			require("formatter.filetypes.cpp").clangformat,
		},

		-- ========== Java ==========
		java = {
			function()
				-- 不能用上游的 google_java_format：它传文件路径 + --replace，
				-- gjf 会原地改写磁盘文件、stdout 为空，buffer 不会更新。
				-- "-" 表示从 stdin 读、格式化结果写 stdout。
				return {
					exe = "google-java-format",
					args = { "--aosp", "-" },
					stdin = true,
				}
			end,
		},

		-- ========== Kotlin ==========
		kotlin = {
			require("formatter.filetypes.kotlin").ktlint,
		},

		-- ========== Bash ==========
		sh = {
			require("formatter.filetypes.sh").shfmt,
		},

		-- 纯文本才做「去尾空白」。
		-- 不能用 ["*"]：formatter.nvim 会把 "*" 追加到每个 filetype 后面，
		-- 那样 Markdown 行尾两个空格的硬换行也会被删掉。
		text = {
			require("formatter.filetypes.any").remove_trailing_whitespace,
		},
	},
})
