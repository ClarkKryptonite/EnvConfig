-- vim.g.barbar_auto_setup = false 已经移到 lazy spec 的 init 里：
-- 在 init.lua 里设置太晚，barbar 的 plugin/barbar.lua 那时已经被 source 并 setup 过默认值了。

-- 图标码位有两个坑：
-- 1) 必须是 Nerd Font v3 的码位：v2 的 Material Design 旧段（U+F500–U+FD46，
--    如 U+F655、U+F902）在 v3 字体里已被删除，写进去只会显示成方块问号。
-- 2) 必须落在 BMP 内（<= U+FFFF）：v3 的新 MDI 段（U+F0001–U+F1AF0）在平面 15
--    的补充私有区，UTF-8 要 4 字节，iTerm2 能渲染，但 JetBrains 的 JediTerm
--    不支持，表现是图标整块消失。所以下面只用 BMP 内的 Nerd Font 码位。
-- 用 nr2char 写码位，源码里就不必出现难辨认的私有区字符。
local nf = function(cp)
	return vim.fn.nr2char(cp)
end

require("barbar").setup({
	animation = true,
	icons = {
		-- Configure the base icons on the bufferline.
		buffer_index = false,
		buffer_number = false,
		button = nf(0xF467), -- nf 关闭图标（barbar 自己的默认值，BMP 内）
		-- Enables / disables diagnostic symbols
		diagnostics = {
			[vim.diagnostic.severity.ERROR] = { enabled = true, icon = nf(0xF057) }, -- nf-fa-times_circle
			[vim.diagnostic.severity.WARN] = { enabled = false },
			[vim.diagnostic.severity.INFO] = { enabled = false },
			[vim.diagnostic.severity.HINT] = { enabled = true },
		},
		filetype = {
			-- Sets the icon's highlight group.
			-- If false, will use nvim-web-devicons colors
			custom_colors = false,
			-- Requires `nvim-web-devicons` if `true`
			enabled = true,
		},
		separator = { left = "▎", right = "" },
		-- Configure the icons on the bufferline when modified or pinned.
		-- Supports all the base icon options.
		modified = { button = "●" },
		pinned = { button = nf(0xF08D), filename = true, separator = { right = "" } }, -- nf-fa-thumb_tack（BMP 内）
		-- Configure the icons on the bufferline based on the visibility of a buffer.
		-- Supports all the base icon options, plus `modified` and `pinned`.
		alternate = { filetype = { enabled = false } },
		current = { buffer_index = true },
		inactive = { button = "×" },
		visible = { modified = { buffer_number = false } },
	},
})
