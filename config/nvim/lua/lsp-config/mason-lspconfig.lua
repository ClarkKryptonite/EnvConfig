require("mason-lspconfig").setup({
	ensure_installed = {
		"lua_ls",
		"bashls",
		"emmet_ls",
		"pyright",
		"clangd",
		"kotlin_language_server",
		"jdtls",
		"jsonls",
		"tombi",
		"html",
		"cssls",
		"ts_ls",
	},
})

-- Mason 里的 stylua 是给 formatter.nvim 用的，但 nvim-lspconfig 也有一份
-- `stylua --lsp` 的 LSP 配置，mason-lspconfig 会自动把它启用。
-- 清空 filetypes 阻止它挂到 lua buffer 上；格式化仍走 formatter.nvim。
vim.lsp.config("stylua", { filetypes = {} })

-- 行内诊断（Neovim 0.12 默认 virtual_text=false，不设就看不到具体报错文字）
vim.diagnostic.config({
	virtual_text = { spacing = 2, prefix = "●" },
	severity_sort = true,
	float = { border = "rounded", source = true },
})

-- 把 nvim-cmp 的 capabilities 传给所有 server（否则 cmp-nvim-lsp 等于没装）。
-- 这里只覆盖 capabilities，on_attach 走下面的 LspAttach，避免覆盖各 server 自带的 on_attach
-- （clangd、pyright 等在 nvim-lspconfig 里都有自己的 on_attach）。
vim.lsp.config("*", {
	capabilities = require("cmp_nvim_lsp").default_capabilities(),
})

-- 各 server 对 JDK 版本要求冲突，按 server 单独钉 JAVA_HOME（cmd_env 只作用于该子进程）：
-- · jdtls（mason 里的 eclipse.jdt.ls 1.63.0 快照）的 bundle 要求 JavaSE 25，
--   用 21 启动会找不到 org.eclipse.jdt.ls.core.id1，直接 exit 13；
-- · kotlin-language-server 1.3.13 内置的 IntelliJ JavaVersion 解析器不认识 25.x，
--   在 Java 25 下启动即 IllegalArgumentException、exit 1，必须用 <= 21。
-- mise 安装目录下 temurin-21 / temurin-25 是符号链接，glob 第一个匹配即可。
local function mise_java(pattern)
	-- 注意别用 vim.fn.expand("~...*")：expand 会把通配符展开成换行拼接的字符串，
	-- 再喂给 glob 反而匹配不到；直接拼 HOME 路径交给 glob。
	return vim.fn.glob(vim.env.HOME .. "/.local/share/mise/installs/java/" .. pattern, false, true)[1]
end

vim.lsp.config("jdtls", {
	cmd_env = { JAVA_HOME = mise_java("temurin-25*") },
})

vim.lsp.config("kotlin_language_server", {
	cmd_env = { JAVA_HOME = mise_java("temurin-21*") },
	-- 空表会被 Neovim 编码成 initializationOptions: []（JSON 数组），
	-- KLS 用 Gson 按对象解析会抛 BEGIN_ARRAY。没有工程根目录（storagePath 为 nil）时
	-- 必须显式给一个非空对象，否则 initialize 直接失败、客户端根本不会 attach。
	init_options = { storagePath = vim.fn.stdpath("cache") .. "/kotlin-language-server" },
})

-- Mappings.
-- See `:help vim.diagnostic.*` for documentation on any of the below functions
local opts = { noremap = true, silent = true }
vim.keymap.set("n", "<leader>e", vim.diagnostic.open_float, opts)
vim.keymap.set("n", "[d", vim.diagnostic.goto_prev, opts)
vim.keymap.set("n", "]d", vim.diagnostic.goto_next, opts)
vim.keymap.set("n", "<leader>q", vim.diagnostic.setloclist, opts)

-- 只在 server attach 到 buffer 之后加键位。
-- mason-lspconfig v2 已经没有 setup_handlers 了，服务由 vim.lsp.enable 自动启用，
-- 所以用 LspAttach 而不是 on_attach 函数。
vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("UserLspAttach", { clear = true }),
	callback = function(ev)
		local bufnr = ev.buf
		local bufopts = { noremap = true, silent = true, buffer = bufnr }

		-- Enable completion triggered by <c-x><c-o>
		vim.bo[bufnr].omnifunc = "v:lua.vim.lsp.omnifunc"

		-- Mappings.
		-- See `:help vim.lsp.*` for documentation on any of the below functions
		vim.keymap.set("n", "gD", vim.lsp.buf.declaration, bufopts)
		vim.keymap.set("n", "gd", vim.lsp.buf.definition, bufopts)
		vim.keymap.set("n", "K", vim.lsp.buf.hover, bufopts)
		vim.keymap.set("n", "gi", vim.lsp.buf.implementation, bufopts)
		vim.keymap.set("n", "<C-k>", vim.lsp.buf.signature_help, bufopts)
		vim.keymap.set("n", "<leader>D", vim.lsp.buf.type_definition, bufopts)
		vim.keymap.set("n", "<leader>re", vim.lsp.buf.rename, bufopts)
		vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, bufopts)
		-- `<leader>gr` 被 gitsigns 的 reset_hunk 占用，这里用空闲的 `gR`；
		-- 避免直接映射 `gr` 后与 Neovim 内置的 grn/gra/grr 前缀互相等待。
		vim.keymap.set("n", "gR", vim.lsp.buf.references, bufopts)
		-- 格式化统一走 mappings 里全局的 <leader>rc（formatter.nvim 的 :FormatWrite），
		-- 这里不再重复绑定，避免两处映射互相覆盖。
		--
		-- 如果想让 LSP 在保存时自动格式化，取消下面注释即可（注意它会和 autosave、
		-- formatter.nvim 叠加，多个 server 都支持格式化时会依次执行）：
		-- local client = vim.lsp.get_client_by_id(ev.data.client_id)
		-- if client and client:supports_method("textDocument/formatting") then
		-- 	local group = vim.api.nvim_create_augroup("UserLspFormatOnSave" .. bufnr, { clear = true })
		-- 	vim.api.nvim_create_autocmd("BufWritePre", {
		-- 		group = group,
		-- 		buffer = bufnr,
		-- 		callback = function()
		-- 			vim.lsp.buf.format({ bufnr = bufnr, async = false })
		-- 		end,
		-- 	})
		-- end
	end,
})
