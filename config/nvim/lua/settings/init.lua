local set = vim.opt

set.expandtab = true
set.smarttab = true
set.shiftwidth = 4
set.tabstop = 4

set.hlsearch = true
set.incsearch = true
set.ignorecase = true
set.smartcase = true

set.splitbelow = true
set.splitright = true
set.wrap = true
set.scrolloff = 5
set.fileencoding = "utf-8"
set.termguicolors = true

set.number = true
set.relativenumber = true
set.numberwidth = 3
set.cursorline = true

-- 体验相关 --
set.undofile = true -- 重启后仍可撤销
set.clipboard = "unnamedplus" -- 与系统剪贴板共享（macOS 用 pbcopy/pbpaste）
set.signcolumn = "no" -- 符号统一由下方 statuscolumn 渲染，避免重复占列
set.updatetime = 250 -- 更快的诊断/悬浮响应
set.timeoutlen = 300 -- 组合键等待更短
set.winborder = "rounded" -- Neovim 0.11+ 全局浮窗统一圆角边框（hover、signature、diagnostic 等）

-- 现代编辑器风格边栏：行号在最左 + 诊断槽位 + 贯穿竖线（有 Git 改动时直接替换为 Git 竖线）+ 呼吸间距
local function statuscol_signs(bufnr, lnum)
	local marks = vim.api.nvim_buf_get_extmarks(bufnr, -1, { lnum - 1, 0 }, { lnum - 1, -1 }, {
		type = "sign",
		details = true,
	})

	local diag_sign, diag_pri = nil, -1
	local git_sign, git_pri = nil, -1

	for _, mark in ipairs(marks) do
		local d = mark[4]
		if d and d.sign_text and d.sign_text ~= "" then
			local pri = d.priority or 0
			local hl = d.sign_hl_group or ""
			if hl:match("^GitSigns") then
				if pri > git_pri then
					git_sign, git_pri = d, pri
				end
			elseif pri > diag_pri then
				diag_sign, diag_pri = d, pri
			end
		end
	end

	return diag_sign, git_sign
end

function _G.custom_statuscolumn()
	if vim.bo.buftype ~= "" or (not vim.wo.number and not vim.wo.relativenumber) then
		return ""
	end

	local bufnr = vim.api.nvim_get_current_buf()
	local diag_sign, git_sign = statuscol_signs(bufnr, vim.v.lnum)
	local is_real_line = vim.v.virtnum == 0

	local lnum = is_real_line and "%l" or ""

	-- 诊断槽位：固定 2 格宽度（仅在真实行首显示，折行续行留空对齐）
	local diag_cell = "  "
	if is_real_line and diag_sign then
		local ch = vim.fn.strcharpart(vim.trim(diag_sign.sign_text), 0, 1)
		if ch ~= "" then
			local pad = vim.fn.strdisplaywidth(ch) < 2 and " " or ""
			local hl = diag_sign.sign_hl_group or "Normal"
			diag_cell = "%#" .. hl .. "#" .. ch .. "%*" .. pad
		end
	end

	-- 竖线槽位：有 Git 改动时直接用 Git 竖线替换默认 │，折行续行也保持贯通
	local sep = "%#WinSeparator#│%*"
	if git_sign then
		local ch = vim.fn.strcharpart(vim.trim(git_sign.sign_text), 0, 1)
		if ch ~= "" then
			local hl = git_sign.sign_hl_group or "WinSeparator"
			sep = "%#" .. hl .. "#" .. ch .. "%*"
		end
	end

	return "%=" .. lnum .. " " .. diag_cell .. sep .. " "
end
set.statuscolumn = "%!v:lua.custom_statuscolumn()"

-- fold --
-- nvim-treesitter 的 main 分支已经删掉了 nvim_treesitter#foldexpr() 这个 Vim 函数，
-- 折叠现在由 Neovim 内置的 vim.treesitter.foldexpr() 提供。
-- 不想要折叠的话，把 foldenable 改成 false 即可。
set.foldmethod = "expr"
set.foldexpr = "v:lua.vim.treesitter.foldexpr()"
set.foldenable = true
set.foldlevel = 99
