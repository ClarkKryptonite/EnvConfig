local M = {}

-----------------------------------------------------------
-- 基础配置与状态持久化
-----------------------------------------------------------
local state_file = vim.fn.stdpath("data") .. "/autosave_enabled"

local function load_state()
	local f = io.open(state_file, "r")
	if f then
		local content = f:read("*all")
		f:close()
		return vim.trim(content or "") == "true"
	end
	-- 默认开启全文本自动保存（二进制文件除外）
	return true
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
---@type table<integer, { name: string, is_binary: boolean }>
local binary_cache = {}

local BINARY_SAMPLE_BYTES = 8192

--- 判断文件头采样数据是否为二进制内容
--- 1) 包含 NUL 字节（\0）
--- 2) 非打印控制字符（0x01-0x08, 0x0E-0x1F，排除 \t \n \r \f）占比超过 10%
---    （UTF-8 多字节字符均在 0x80-0xFF，不会被误判）
---@param chunk string
---@return boolean
local function is_binary_content(chunk)
	if #chunk == 0 then
		return false
	end
	if chunk:find("\0", 1, true) ~= nil then
		return true
	end

	local control_count = 0
	for i = 1, #chunk do
		local b = chunk:byte(i)
		if (b >= 1 and b <= 8) or (b >= 14 and b <= 31) then
			control_count = control_count + 1
		end
	end
	return (control_count / #chunk) > 0.1
end

--- 判断指定文件/buffer 是否为二进制文件（不依赖扩展名）
---@param bufnr integer
---@param bufname string
---@return boolean
local function is_binary_buffer(bufnr, bufname)
	if vim.bo[bufnr].binary then
		return true
	end

	local cached = binary_cache[bufnr]
	if cached and cached.name == bufname then
		return cached.is_binary
	end

	local result = false
	local ok, f = pcall(io.open, bufname, "rb")
	if ok and f then
		local chunk = f:read(BINARY_SAMPLE_BYTES)
		f:close()
		if chunk and is_binary_content(chunk) then
			result = true
		end
	end

	binary_cache[bufnr] = { name = bufname, is_binary = result }
	return result
end

-----------------------------------------------------------
-- 核心逻辑：保存判定
-----------------------------------------------------------
---@param bufnr integer
---@return boolean
local function should_save(bufnr)
	if not vim.g.Autosave_enabled then
		return false
	end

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

	-- 跳过未命名 buffer（例如 :enew），避免每次按键白白触发失败的 :write
	local bufname = vim.api.nvim_buf_get_name(bufnr)
	if bufname == "" then
		return false
	end

	-- 二进制文件一律不自动保存
	if is_binary_buffer(bufnr, bufname) then
		return false
	end

	return true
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
-- 保存策略：按 buffer 独立防抖 + 离开时立即保存
-----------------------------------------------------------
---@type table<integer, uv.uv_timer_t>
local save_timers = {}

--- 取消指定 buffer 待执行的防抖定时器（vim.defer_fn 触发后会自己 close，所以这里要 pcall）
---@param bufnr integer
local function cancel_pending_save(bufnr)
	local timer = save_timers[bufnr]
	if timer then
		pcall(function()
			timer:stop()
			timer:close()
		end)
		save_timers[bufnr] = nil
	end
end

-- 1. 立即保存函数 (用于 InsertLeave, BufLeave, FocusLost)
---@param bufnr integer
local function instant_save(bufnr)
	cancel_pending_save(bufnr)
	do_save(bufnr)
end

-- 2. 防抖保存函数 (按 buffer 独立管理，避免多 buffer 并发编辑时互相取消)
---@param bufnr integer
---@param delay_ms integer
local function debounced_save(bufnr, delay_ms)
	cancel_pending_save(bufnr)
	if not vim.g.Autosave_enabled then
		return
	end

	save_timers[bufnr] = vim.defer_fn(function()
		save_timers[bufnr] = nil
		do_save(bufnr)
	end, delay_ms)
end

-----------------------------------------------------------
-- 事件监听绑定
-----------------------------------------------------------

-- 策略 A: 插入模式下的变动 -> 1000ms 防抖
vim.api.nvim_create_autocmd("TextChangedI", {
	group = autosave_group,
	callback = function(ev)
		debounced_save(ev.buf, 1000)
	end,
})

-- 策略 B: 普通模式变动 -> 400ms 短防抖（避免 Markdown 连续编辑时高频触发 write + TOC 更新）
vim.api.nvim_create_autocmd("TextChanged", {
	group = autosave_group,
	callback = function(ev)
		debounced_save(ev.buf, 400)
	end,
})

-- 策略 C: 退出插入模式 / 切换 buffer / 窗口失焦 -> 立即保存
vim.api.nvim_create_autocmd({ "InsertLeave", "BufLeave" }, {
	group = autosave_group,
	callback = function(ev)
		instant_save(ev.buf)
	end,
})

vim.api.nvim_create_autocmd("FocusLost", {
	group = autosave_group,
	callback = function()
		for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
			if vim.api.nvim_buf_is_loaded(bufnr) then
				instant_save(bufnr)
			end
		end
	end,
})

-- 清理已关闭 buffer 的定时器与缓存引用
vim.api.nvim_create_autocmd({ "BufDelete", "BufWipeout" }, {
	group = autosave_group,
	callback = function(ev)
		cancel_pending_save(ev.buf)
		binary_cache[ev.buf] = nil
	end,
})

-- 重新读取文件时失效二进制判定缓存
vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
	group = autosave_group,
	callback = function(ev)
		binary_cache[ev.buf] = nil
	end,
})

-----------------------------------------------------------
-- 用户命令与状态显示
-----------------------------------------------------------
vim.api.nvim_create_user_command("AutosaveToggle", function()
	vim.g.Autosave_enabled = not vim.g.Autosave_enabled
	save_state(vim.g.Autosave_enabled)
	vim.cmd.redrawstatus()

	local msg = vim.g.Autosave_enabled and "自动保存：全文本模式 (跳过二进制文件)"
		or "自动保存：已禁用"
	local level = vim.g.Autosave_enabled and vim.log.levels.INFO or vim.log.levels.WARN
	vim.notify(msg, level, { title = "Autosave" })
end, { desc = "Toggle autosave (all text files / disabled)" })

function M.get_status()
	return vim.g.Autosave_enabled and "💾 AS:TXT" or "⏸ AS:OFF"
end

return M
