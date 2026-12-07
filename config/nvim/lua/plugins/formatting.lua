return {
	-- 替代长期停更的 formatter.nvim：内置全套 formatter、自动安全传参，且支持 LSP fallback（如 tombi）
	-- 各文件类型对应的 formatter 统一在 lua/languages.lua 中维护，打开文件时自动按需安装。
	{
		"stevearc/conform.nvim",
		cmd = { "ConformInfo" },
		keys = {
			{
				"<leader>rc",
				function()
					local is_normal = vim.fn.mode() == "n"
					require("conform").format({ async = false, lsp_format = "fallback" }, function(err)
						if not err and is_normal and vim.bo.buftype == "" and vim.api.nvim_buf_get_name(0) ~= "" then
							vim.cmd("write")
						end
					end)
				end,
				mode = { "n", "v" },
				desc = "格式化（Normal 模式下同步保存）",
			},
		},
		opts = function()
			return {
				-- 不开启 format_on_save（保持手动 <leader>rc 触发，避免与 autosave 冲突）
				format_on_save = false,
				formatters_by_ft = require("languages").formatters_by_ft(),
				formatters = {
					["google-java-format"] = {
						-- AOSP 风格（4 空格缩进）
						prepend_args = { "--aosp" },
					},
				},
			}
		end,
	},
}
