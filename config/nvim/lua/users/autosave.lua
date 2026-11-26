local M = {}

-----------------------------------------------------------
-- 基础配置与状态持久化
-----------------------------------------------------------
local state_file = vim.fn.stdpath("data") .. "/autosave_setting"

local function load_state()
	local f = io.open(state_file, "r")
	if f then
		local content = f:read("*all")
		f:close()
		return content == "true"
	end
	return false
end

local function save_state(value)
	local f = io.open(state_file, "w")
	if f then
		f:write(tostring(value))
		f:close()
	end
end

vim.g.Autosave_enabled = load_state()
local autosave_group = vim.api.nvim_create_augroup("CustomAutosave", { clear = true })
local permanent_extensions = { "txt", "md" }

-----------------------------------------------------------
-- 核心逻辑：保存判定
-----------------------------------------------------------
---@param bufnr integer
---@return boolean
local function should_save(bufnr)
	if not vim.api.nvim_buf_is_valid(bufnr) then
		return false
	end

	-- 仅当 buffer 被修改、非特殊类型 buffer (如 terminal, quickfix, 文件浏览器) 时保存
	if not vim.bo[bufnr].modified or vim.bo[bufnr].buftype ~= "" then
		return false
	end
	-- 只读 / 不可写（例如 :set nomodifiable）的 buffer 直接跳过，避免无效写入
	if not vim.bo[bufnr].modifiable or vim.bo[bufnr].readonly then
		return false
	end

	local extension = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(bufnr), ":e")
	local is_permanent = vim.tbl_contains(permanent_extensions, extension)

	-- 如果全局开关开启，或者属于永久保存后缀，则允许保存
	return vim.g.Autosave_enabled or is_permanent
end

---@param bufnr integer
local function do_save(bufnr)
	if not should_save(bufnr) then
		return
	end

	-- 关键：保存「触发事件的那个 buffer」，而不是执行时的当前 buffer。
	-- 之前的写法用 vim.schedule + 隐式当前 buffer，防抖期间切换 buffer 会写错文件，
	-- 切到 nofile buffer 时还会被 silent! 吞掉错误（结果原文件根本没存）。
	vim.api.nvim_buf_call(bufnr, function()
		if vim.bo[bufnr].modified then
			vim.cmd("silent! write")
		end
	end)
end

-----------------------------------------------------------
-- 保存策略：立即保存 vs 防抖保存
-----------------------------------------------------------
local save_timer = nil

--- 取消待执行的防抖定时器（vim.defer_fn 触发后会自己 close，所以这里要 pcall）
local function cancel_pending_save()
	if save_timer then
		pcall(function()
			save_timer:stop()
		end)
		save_timer = nil
	end
end

-- 1. 立即保存函数 (用于 TextChanged, InsertLeave)
---@param bufnr integer
local function instant_save(bufnr)
	cancel_pending_save()
	do_save(bufnr)
end

-- 2. 防抖保存函数 (用于 TextChangedI)
---@param bufnr integer
local function debounced_save(bufnr)
	cancel_pending_save()

	save_timer = vim.defer_fn(function()
		save_timer = nil
		do_save(bufnr)
	end, 1000) -- 插入模式下 1000ms 停顿后保存
end

-----------------------------------------------------------
-- 事件监听绑定
-----------------------------------------------------------

-- 策略 A: 插入模式下的变动 -> 防抖处理
vim.api.nvim_create_autocmd({ "TextChangedI" }, {
	group = autosave_group,
	callback = function(ev)
		debounced_save(ev.buf)
	end,
})

-- 策略 B: 普通模式变动 或 退出插入模式 -> 立即处理
vim.api.nvim_create_autocmd({ "TextChanged", "InsertLeave" }, {
	group = autosave_group,
	callback = function(ev)
		instant_save(ev.buf)
	end,
})

-----------------------------------------------------------
-- 用户命令与状态显示
-----------------------------------------------------------
vim.api.nvim_create_user_command("AutosaveToggle", function()
	vim.g.Autosave_enabled = not vim.g.Autosave_enabled
	save_state(vim.g.Autosave_enabled)
	vim.cmd.redrawstatus()

	local msg = vim.g.Autosave_enabled and "自动保存：全格式模式 (ALL)"
		or "自动保存：仅限文档模式 (TXT/MD)"
	local level = vim.g.Autosave_enabled and vim.log.levels.INFO or vim.log.levels.WARN
	vim.notify(msg, level, { title = "Autosave" })
end, { desc = "Toggle autosave (all files vs. txt/md only)" })

function M.get_status()
	return vim.g.Autosave_enabled and "💾 AS:ALL" or "📝 AS:DOC"
end

return M
