-- 所有语言的 LSP 与 Formatter 单一数据源，并实现「打开某类文件时按需安装」：
--   1. conform.nvim 直接通过 M.formatters_by_ft() 读取格式化配置；
--   2. 打开某类文件（FileType）时，仅检查并后台安装该文件类型缺失的 LSP 与 Formatter，
--      不在启动时全量下载没用到的语言工具；
--   3. LSP 安装完成后自动 enable 并挂载到已打开的对应 buffer，无需重开文件。
local M = {}

---@class LangSpec
---@field lsp? string[] lspconfig server 名称列表
---@field fmt? string[] conform formatter 名称列表

---@type table<string, LangSpec>
M.by_ft = {
	lua = { lsp = { "lua_ls" }, fmt = { "stylua" } },
	sh = { lsp = { "bashls" }, fmt = { "shfmt" } },
	bash = { lsp = { "bashls" }, fmt = { "shfmt" } },
	python = { lsp = { "pyright" }, fmt = { "black" } },
	c = { lsp = { "clangd" }, fmt = { "clang-format" } },
	cpp = { lsp = { "clangd" }, fmt = { "clang-format" } },
	java = { lsp = { "jdtls" }, fmt = { "google-java-format" } },
	kotlin = { lsp = { "kotlin_language_server" }, fmt = { "ktlint" } },
	go = { lsp = { "gopls" }, fmt = { "goimports", "gofumpt" } },
	toml = { lsp = { "tombi" } },
	html = { lsp = { "html", "emmet_language_server" }, fmt = { "prettier" } },
	css = { lsp = { "cssls", "emmet_language_server" }, fmt = { "prettier" } },
	scss = { lsp = { "cssls", "emmet_language_server" }, fmt = { "prettier" } },
	less = { lsp = { "cssls", "emmet_language_server" }, fmt = { "prettier" } },
	javascript = { lsp = { "ts_ls" }, fmt = { "prettier" } },
	typescript = { lsp = { "ts_ls" }, fmt = { "prettier" } },
	javascriptreact = { lsp = { "ts_ls", "emmet_language_server" }, fmt = { "prettier" } },
	typescriptreact = { lsp = { "ts_ls", "emmet_language_server" }, fmt = { "prettier" } },
	vue = { lsp = { "ts_ls" }, fmt = { "prettier" } },
	-- svelte 需要先装 prettier-plugin-svelte，装好后再取消注释：
	-- svelte = { fmt = { "prettier" } },
	json = { lsp = { "jsonls" }, fmt = { "prettier" } },
	jsonc = { lsp = { "jsonls" }, fmt = { "prettier" } },
	json5 = { fmt = { "prettier" } },
	yaml = { fmt = { "prettier" } },
	-- 仅对纯文本去尾空白，避免误删 Markdown 行尾两个空格的硬换行
	text = { fmt = { "trim_whitespace" } },
}

-- conform 内置 formatter，不走 Mason 安装
local builtin_formatters = {
	trim_whitespace = true,
	trim_newlines = true,
}

-- 若将来新增 conform 名与 Mason 包名不同的 formatter（例如 ruff_format -> ruff），在此映射
local formatter_to_mason = {
	-- ruff_format = "ruff",
}

--- 生成供 conform.nvim 使用的 formatters_by_ft 表
---@return table<string, string[]>
function M.formatters_by_ft()
	local result = {}
	for ft, spec in pairs(M.by_ft) do
		if spec.fmt and #spec.fmt > 0 then
			result[ft] = spec.fmt
		end
	end
	return result
end

-- 单次会话内对同一 Mason 包只尝试安装一次，避免断网或缺少运行时时重复弹窗
local attempted = {}
local refreshed = false

--- 对已打开且匹配指定 LSP 的所有 buffer 触发挂载（仅触发 nvim.lsp.enable 组，不重复跑 ftplugin）
---@param server_name string
local function attach_lsp_to_open_buffers(server_name)
	vim.lsp.enable(server_name)
	for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
		if vim.api.nvim_buf_is_loaded(bufnr) then
			local ft = vim.bo[bufnr].filetype
			local spec = M.by_ft[ft]
			if spec and spec.lsp and vim.tbl_contains(spec.lsp, server_name) then
				pcall(vim.api.nvim_exec_autocmds, "FileType", {
					group = "nvim.lsp.enable",
					buffer = bufnr,
					modeline = false,
				})
			end
		end
	end
end

---@param registry table
---@param pkg_name string
---@param lsp_server? string
local function install_package(registry, pkg_name, lsp_server)
	if attempted[pkg_name] then
		return
	end

	local ok, pkg = pcall(registry.get_package, pkg_name)
	if not ok then
		return
	end

	if pkg:is_installed() or pkg:is_installing() then
		return
	end

	attempted[pkg_name] = true
	vim.notify("正在按需安装: " .. pkg_name, vim.log.levels.INFO, { title = "Mason" })

	pkg:once(
		"install:success",
		vim.schedule_wrap(function()
			vim.notify("安装完成: " .. pkg_name, vim.log.levels.INFO, { title = "Mason" })
			if lsp_server then
				attach_lsp_to_open_buffers(lsp_server)
			end
		end)
	)

	pkg:once(
		"install:failed",
		vim.schedule_wrap(function()
			vim.notify("安装失败: " .. pkg_name .. "（可执行 :Mason 查看日志）", vim.log.levels.WARN, {
				title = "Mason",
			})
		end)
	)

	pkg:install()
end

--- 检查并按需安装指定 filetype 所需的 LSP 与 Formatter
---@param ft string
function M.ensure_for_ft(ft)
	-- headless 模式（如脚本校验/CI）不触发自动下载
	if #vim.api.nvim_list_uis() == 0 then
		return
	end

	local spec = M.by_ft[ft]
	if not spec then
		return
	end

	local ok_reg, registry = pcall(require, "mason-registry")
	if not ok_reg then
		return
	end

	local lsp_map = {}
	local ok_mlsp, mason_lspconfig = pcall(require, "mason-lspconfig")
	if ok_mlsp and type(mason_lspconfig.get_mappings) == "function" then
		lsp_map = mason_lspconfig.get_mappings().lspconfig_to_package or {}
	end

	-- 收集当前文件类型需要的全部 Mason 包：{ pkg_name, lsp_server? }
	local targets = {}
	if spec.lsp then
		for _, server in ipairs(spec.lsp) do
			local pkg_name = lsp_map[server]
			if pkg_name then
				table.insert(targets, { pkg = pkg_name, lsp = server })
			end
		end
	end
	if spec.fmt then
		for _, fmt in ipairs(spec.fmt) do
			if type(fmt) == "string" and not builtin_formatters[fmt] then
				table.insert(targets, { pkg = formatter_to_mason[fmt] or fmt })
			end
		end
	end

	if #targets == 0 then
		return
	end

	local function run()
		for _, item in ipairs(targets) do
			install_package(registry, item.pkg, item.lsp)
		end
	end

	-- 新电脑首次启动本地还没有 Mason registry 索引时，先异步 refresh 再安装；
	-- 已安装过的日常场景直接走本地判断，零网络开销。
	local needs_refresh = false
	for _, item in ipairs(targets) do
		if not registry.has_package(item.pkg) then
			needs_refresh = true
			break
		end
	end

	if needs_refresh and not refreshed then
		refreshed = true
		registry.refresh(vim.schedule_wrap(run))
	else
		run()
	end
end

return M
