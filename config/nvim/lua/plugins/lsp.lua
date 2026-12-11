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

					map("gD", vim.lsp.buf.declaration, "LSP: 跳转到声明")
					map("gd", vim.lsp.buf.definition, "LSP: 跳转到定义")
					map("K", vim.lsp.buf.hover, "LSP: 悬浮文档")
					map("gi", vim.lsp.buf.implementation, "LSP: 跳转到实现")
					map("<C-k>", vim.lsp.buf.signature_help, "LSP: 函数签名帮助")
					map("<leader>D", vim.lsp.buf.type_definition, "LSP: 跳转到类型定义")
					map("<leader>re", vim.lsp.buf.rename, "LSP: 重命名符号")
					map("<leader>ca", vim.lsp.buf.code_action, "LSP: 代码操作")
					-- 避免占用 Neovim 内置的 grn/gra/grr 前缀与 gitsigns 的 <leader>gr
					map("gR", vim.lsp.buf.references, "LSP: 查看所有引用")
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
