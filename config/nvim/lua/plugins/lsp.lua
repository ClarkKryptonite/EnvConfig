-- mise 安装目录下 temurin-21 / temurin-25 是符号链接，glob 第一个匹配即可。
-- 注意别用 vim.fn.expand("~...*")：expand 会把通配符展开成换行拼接的字符串，
-- 再喂给 glob 反而匹配不到；直接拼 HOME 路径交给 glob。
local function mise_java(pattern)
	return vim.fn.glob(vim.env.HOME .. "/.local/share/mise/installs/java/" .. pattern, false, true)[1]
end

return {
	-- Neovim Lua 开发补全与类型检查（消除 lua_ls 的 Undefined global 'vim' 警告）
	{
		"folke/lazydev.nvim",
		ft = "lua",
		opts = {
			library = {
				-- 直接常驻加载 luv 类型，避免切到含 vim.uv 的文件时才动态推送配置导致诊断闪烁
				{ path = "${3rd}/luv/library" },
			},
		},
	},

	-- Mason 包管理器（仅在此处 setup 一次，避免重复调用）
	{
		"mason-org/mason.nvim",
		cmd = "Mason",
		opts = {
			ui = {
				icons = {
					package_installed = "✓",
					package_pending = "➜",
					package_uninstalled = "✗",
				},
			},
		},
	},

	-- LSP 自动启用与配置（按当前文件类型按需安装 LSP + Formatter，见 lua/languages.lua）
	{
		"mason-org/mason-lspconfig.nvim",
		event = { "BufReadPre", "BufNewFile" },
		dependencies = {
			"mason-org/mason.nvim",
			"neovim/nvim-lspconfig",
			"hrsh7th/cmp-nvim-lsp",
			"folke/lazydev.nvim",
		},
		config = function()
			-- 行内诊断（Neovim 0.12 默认 virtual_text=false）
			vim.diagnostic.config({
				virtual_text = { spacing = 2, prefix = "●" },
				severity_sort = true,
				float = { border = "rounded", source = true },
			})

			-- 全局诊断快捷键（Neovim 0.11+ 已废弃 goto_prev/goto_next，改用 vim.diagnostic.jump）
			-- <leader>e 支持开关：再按一次直接关闭；内容过长时按 <C-w>w 可切入浮窗滚动，按 q / <Esc> 退出
			local diag_float_win = nil
			vim.keymap.set("n", "<leader>e", function()
				if diag_float_win and vim.api.nvim_win_is_valid(diag_float_win) then
					vim.api.nvim_win_close(diag_float_win, true)
					diag_float_win = nil
					return
				end
				local bufnr, winid = vim.diagnostic.open_float()
				diag_float_win = winid
				if bufnr and winid then
					for _, key in ipairs({ "q", "<Esc>" }) do
						vim.keymap.set("n", key, function()
							if vim.api.nvim_win_is_valid(winid) then
								vim.api.nvim_win_close(winid, true)
							end
						end, { buffer = bufnr, nowait = true, desc = "关闭诊断浮窗" })
					end
				end
			end, { desc = "诊断: 打开/关闭浮窗" })
			vim.keymap.set("n", "[d", function()
				vim.diagnostic.jump({ count = -1, float = true })
			end, { desc = "诊断: 上一条" })
			vim.keymap.set("n", "]d", function()
				vim.diagnostic.jump({ count = 1, float = true })
			end, { desc = "诊断: 下一条" })
			vim.keymap.set("n", "<leader>q", vim.diagnostic.setloclist, { desc = "诊断: 写入位置列表" })

			-- 把 nvim-cmp 的 capabilities 传给所有 server，不覆盖各 server 自带的 on_attach
			vim.lsp.config("*", {
				capabilities = require("cmp_nvim_lsp").default_capabilities(),
			})

			-- 预先声明全局 vim，避免 lua_ls 首次扫描新打开的 buffer 时短暂误报 Undefined global 'vim'
			vim.lsp.config("lua_ls", {
				settings = {
					Lua = {
						diagnostics = {
							globals = { "vim" },
						},
					},
				},
			})

			-- Mason 里的 stylua 是给 conform.nvim 用的，但 nvim-lspconfig 也有 `stylua --lsp` 配置，
			-- 清空 filetypes 阻止它挂到 lua buffer 上；格式化统一走 conform.nvim。
			vim.lsp.config("stylua", { filetypes = {} })

			-- 各 server 对 JDK 版本要求冲突，按 server 单独钉 JAVA_HOME（cmd_env 只作用于该子进程）：
			-- · jdtls（eclipse.jdt.ls 1.63.0 快照）要求 JavaSE 25，用 21 启动会 exit 13；
			-- · kotlin-language-server 1.3.13 不认识 Java 25.x，必须用 <= 21。
			local java25 = mise_java("temurin-25*")
			if java25 then
				vim.lsp.config("jdtls", {
					cmd_env = { JAVA_HOME = java25 },
				})
			end

			local kls_cfg = {
				-- 空表会被 Neovim 编码成 initializationOptions: []，KLS 的 Gson 解析会抛 BEGIN_ARRAY；
				-- 无工程根目录时必须显式提供非空对象。
				init_options = { storagePath = vim.fn.stdpath("cache") .. "/kotlin-language-server" },
			}
			local java21 = mise_java("temurin-21*")
			if java21 then
				kls_cfg.cmd_env = { JAVA_HOME = java21 }
			end
			vim.lsp.config("kotlin_language_server", kls_cfg)

			-- 只在 server attach 到 buffer 之后绑定 LSP 快捷键
			vim.api.nvim_create_autocmd("LspAttach", {
				group = vim.api.nvim_create_augroup("UserLspAttach", { clear = true }),
				callback = function(ev)
					local bufnr = ev.buf
					local function map(lhs, rhs, desc)
						vim.keymap.set("n", lhs, rhs, { buffer = bufnr, desc = desc })
					end

					vim.bo[bufnr].omnifunc = "v:lua.vim.lsp.omnifunc"

					-- 判断当前光标是否位于定义位置，实现类似 IDEA Cmd+B 的定义/引用智能切换
					local function goto_definition_or_references()
						local clients = vim.lsp.get_clients({ bufnr = bufnr, method = "textDocument/definition" })
						if #clients == 0 then
							vim.lsp.buf.definition()
							return
						end

						local win = vim.api.nvim_get_current_win()
						local cursor = vim.api.nvim_win_get_cursor(win)
						local cur_line = cursor[1] - 1
						local cur_col = cursor[2]
						local cur_uri = vim.uri.from_buf(bufnr)

						local function char_to_byte(line_text, encoding, char)
							local ok, byte = pcall(vim.str_byteindex, line_text, encoding, char, false)
							return ok and byte or char
						end

						local function cursor_in_range(range, encoding)
							local s = range.start
							local e = range["end"]
							if cur_line < s.line or cur_line > e.line then
								return false
							end
							if cur_line > s.line and cur_line < e.line then
								return true
							end
							local line_text = vim.api.nvim_buf_get_lines(bufnr, cur_line, cur_line + 1, false)[1] or ""
							local start_byte = cur_line == s.line and char_to_byte(line_text, encoding, s.character) or 0
							local end_byte = cur_line == e.line and char_to_byte(line_text, encoding, e.character) or (#line_text + 1)
							if start_byte == end_byte then
								return cur_col == start_byte
							end
							return cur_col >= start_byte and cur_col < end_byte
						end

						vim.lsp.buf_request_all(bufnr, "textDocument/definition", function(client)
							return vim.lsp.util.make_position_params(win, client.offset_encoding)
						end, function(results)
							if vim.api.nvim_get_current_buf() ~= bufnr then
								return
							end
							local at_definition = false
							local all_locs = {}
							for client_id, resp in pairs(results) do
								local result = resp and resp.result
								if result then
									local locs = (result.uri or result.targetUri) and { result } or result
									local client = vim.lsp.get_client_by_id(client_id)
									local enc = client and client.offset_encoding or "utf-16"
									for _, loc in ipairs(locs) do
										table.insert(all_locs, { loc = loc, encoding = enc })
										local uri = loc.targetUri or loc.uri
										local range = loc.targetSelectionRange or loc.targetRange or loc.range
										if not at_definition and uri == cur_uri and range and cursor_in_range(range, enc) then
											at_definition = true
										end
									end
								end
							end

							if at_definition then
								vim.lsp.buf.references({ includeDeclaration = false })
							elseif #all_locs == 0 then
								vim.notify("No definition found", vim.log.levels.INFO)
							elseif #all_locs == 1 then
								vim.lsp.util.show_document(all_locs[1].loc, all_locs[1].encoding, { focus = true })
							else
								local qf_items = {}
								for _, item in ipairs(all_locs) do
									vim.list_extend(qf_items, vim.lsp.util.locations_to_items({ item.loc }, item.encoding))
								end
								vim.fn.setqflist({}, " ", { title = "LSP Definitions", items = qf_items })
								vim.cmd("copen")
							end
						end)
					end

					map("gD", vim.lsp.buf.declaration, "LSP: 跳转到声明")
					map("gd", goto_definition_or_references, "LSP: 跳转到定义或查看引用")
					map("K", vim.lsp.buf.hover, "LSP: 悬浮文档")
					map("gi", vim.lsp.buf.implementation, "LSP: 跳转到实现")
					vim.keymap.set(
						{ "n", "i" },
						"<C-k>",
						vim.lsp.buf.signature_help,
						{ buffer = bufnr, desc = "LSP: 函数签名帮助" }
					)
					map("<leader>D", vim.lsp.buf.type_definition, "LSP: 跳转到类型定义")
					map("<leader>re", vim.lsp.buf.rename, "LSP: 重命名符号")
					map("<leader>ca", vim.lsp.buf.code_action, "LSP: 代码操作")
				end,
			})

			-- 不在启动时全量安装；保留 automatic_enable = true 自动启用已安装的 LSP
			require("mason-lspconfig").setup({
				ensure_installed = {},
			})

			-- 按当前打开的文件类型按需安装缺失的 LSP 与 Formatter
			local languages = require("languages")
			vim.api.nvim_create_autocmd("FileType", {
				group = vim.api.nvim_create_augroup("UserAutoInstallLang", { clear = true }),
				callback = function(ev)
					languages.ensure_for_ft(ev.match)
				end,
			})
			-- 若首个 buffer 的 FileType 在插件加载前已触发，补检查一次
			if vim.bo.filetype ~= "" then
				languages.ensure_for_ft(vim.bo.filetype)
			end
		end,
	},
}
