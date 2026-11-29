-- nvim-web-devicons v3 有 130 多个图标落在平面 15 的补充私有区（U+F0000–U+FFFFF），
-- 例如 .txt 的 U+F0219、docker 的 U+F0868。这类字符 UTF-8 是 4 字节，
-- iTerm2 能渲染，但 JetBrains 的 JediTerm 不渲染，图标位会直接空掉。
--
-- 这里只在 JediTerm 下（它会把 TERMINAL_EMULATOR 设成 JetBrains-JediTerm）
-- 把这些字符统一替换成 BMP 内的通用文件图标；其它终端保持原样。

local is_jediterm = vim.env.TERMINAL_EMULATOR == "JetBrains-JediTerm"
	or vim.env.TERM_PROGRAM == "JetBrains-JediTerm"

if not is_jediterm then
	return
end

local FALLBACK = vim.fn.nr2char(0xF15B) -- nf-fa-file，BMP 内且有字形

-- 4 字节 UTF-8 的码位必然 >= U+10000，按字节长度判断比再解析码位省事。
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

-- 深拷贝式修正：图标表里的值是共享的，原地改掉即可（只在 JediTerm 下执行）。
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

-- get_icon 返回 (icon, 高亮组名)，第二个返回值要原样带出来。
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
