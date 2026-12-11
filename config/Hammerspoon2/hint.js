// -----------------------------------------------------------------------
// hint.js —— 浮层提示窗口与文本排版
//
// 提示窗口统一用 hs.canvas 渲染（不依赖 hs.ui.alert）：
//   1. hs.ui.alert 未设置 fullScreenAuxiliary，无法显示在原生全屏应用之上；
//   2. hs.canvas 支持左对齐文本与自定义字体颜色，不再需要 U+2800 盲文空白补齐；
//   3. 配置 level("screenSaver") + behaviorList(["canJoinAllSpaces", "fullScreenAuxiliary"])
//      + clickActivating(false) + ignoreMouseEvents(true)，可稳定覆盖全屏窗口且不抢焦点。
// -----------------------------------------------------------------------

// 不可见的填充字符：盲文空白符，仅保留给 formatHint 兼容使用
const BLANK = "\u2800"

// U+2800 的实际字宽 / Menlo 普通字符字宽（实测约 1.15，取倒数用于补齐行）
const BLANK_RATIO = 1 / 1.15

// Menlo 是 macOS 自带的等宽字体；万一取不到就退回系统正文字体
const HINT_FONT = HSFont.custom("Menlo", 13) || HSFont.body()

// 浮层提示样式与窗口属性常量（Raycast 风格：不透明深灰卡片 + Retina 极细高光边 + 柔和阴影）
const OVERLAY_BG = { red: 0.115, green: 0.115, blue: 0.125, alpha: 1 }
const OVERLAY_BORDER_COLOR = { white: 1, alpha: 0.18 }
const OVERLAY_BORDER_WIDTH = 0.5
const OVERLAY_SHADOW = {
	blurRadius: 20,
	color: { white: 0, alpha: 0.5 },
	offset: { h: -8, w: 0 },
}
// 给阴影留出外侧透明画布边距，避免阴影被 canvas 窗口边缘裁切
const OVERLAY_SHADOW_MARGIN = 28
const OVERLAY_TEXT_COLOR = "#F5F5F7"
const OVERLAY_FONT = "Menlo"
const OVERLAY_FONT_SIZE = 13
const OVERLAY_CORNER_RADIUS = 14
const OVERLAY_PADDING = 20
// Menlo 13 实际行高约 15.1–15.5px；之前按 18px 会把多余高度全部累积到底部
const OVERLAY_LINE_HEIGHT = 15.5
const OVERLAY_CHAR_WIDTH = 7.83
const OVERLAY_LEVEL = "screenSaver"
const OVERLAY_BEHAVIORS = ["canJoinAllSpaces", "fullScreenAuxiliary"]

function formatHint(lines) {
	const width = Math.max(0, ...lines.map((line) => line.length))
	return lines
		.map((line) => line + BLANK.repeat(Math.round((width - line.length) * BLANK_RATIO)))
		.join("\n")
}

// 把一行内容在等宽行宽 width 内居中：左侧用普通空格（宽度精确 1 字符）
function centerLine(line, width) {
	const gap = width - line.length
	if (gap <= 0) return line
	return " ".repeat(Math.floor(gap / 2)) + line
}

// 估算单行等宽列宽：ASCII 计 1 列，非 ASCII（中文、省略号等）保守计 2 列，避免右侧裁切
function displayWidth(line) {
	let cols = 0
	for (const ch of String(line)) {
		cols += ch.codePointAt(0) > 0x7f ? 2 : 1
	}
	return cols
}

function overlayLayout(text) {
	const lines = String(text).split("\n")
	const maxCols = Math.max(1, ...lines.map(displayWidth))
	const cardW = Math.ceil(maxCols * OVERLAY_CHAR_WIDTH) + OVERLAY_PADDING * 2
	const cardH = Math.ceil(lines.length * OVERLAY_LINE_HEIGHT) + OVERLAY_PADDING * 2
	const canvasW = cardW + OVERLAY_SHADOW_MARGIN * 2
	const canvasH = cardH + OVERLAY_SHADOW_MARGIN * 2
	const screen = (hs.screen.main() || {}).frame || { x: 0, y: 0, w: canvasW, h: canvasH }
	return {
		frame: {
			x: Math.round(screen.x + (screen.w - canvasW) / 2),
			y: Math.round(screen.y + (screen.h - canvasH) / 2),
			w: canvasW,
			h: canvasH,
		},
		card: {
			x: OVERLAY_SHADOW_MARGIN + 0.25,
			y: OVERLAY_SHADOW_MARGIN + 0.25,
			w: cardW - 0.5,
			h: cardH - 0.5,
		},
		textFrame: {
			x: OVERLAY_SHADOW_MARGIN + OVERLAY_PADDING,
			y: OVERLAY_SHADOW_MARGIN + OVERLAY_PADDING,
			w: cardW - OVERLAY_PADDING * 2,
			// 文本框高度保留底部余量避免 clip 裁切下行字母，卡片总高度仍保持上下对称
			h: cardH - OVERLAY_PADDING,
		},
	}
}

// 显示可覆盖全屏窗口的居中浮层提示，返回带 close() 的句柄。
// options:
//   textColor 文字颜色（默认 #F5F5F7）
//   bgColor   背景颜色（默认深碳灰半透明）
//   duration  兜底自动关闭秒数（可选，正数时生效）
function showOverlay(text, options = {}) {
	const textColor = options.textColor || OVERLAY_TEXT_COLOR
	const bgColor = options.bgColor || OVERLAY_BG
	const duration = options.duration
	const layout = overlayLayout(text)

	let canvas = null
	let timer = null
	let closed = false

	function close() {
		if (closed) return
		closed = true
		if (timer) {
			timer.stop()
			timer = null
		}
		if (canvas) {
			const target = canvas
			canvas = null
			target.destroy()
		}
	}

	try {
		canvas = hs.canvas.create(layout.frame)
		canvas.appendElements([
			{
				type: "rectangle",
				action: "strokeAndFill",
				frame: layout.card,
				fillColor: bgColor,
				strokeColor: OVERLAY_BORDER_COLOR,
				strokeWidth: OVERLAY_BORDER_WIDTH,
				roundedRectRadii: OVERLAY_CORNER_RADIUS,
				withShadow: true,
				shadow: OVERLAY_SHADOW,
			},
			{
				type: "text",
				frame: layout.textFrame,
				text,
				textFont: OVERLAY_FONT,
				textSize: OVERLAY_FONT_SIZE,
				textColor,
				textAlignment: "left",
				textLineBreak: "clip",
			},
		])
		canvas
			.level(OVERLAY_LEVEL)
			.behaviorList(OVERLAY_BEHAVIORS)
			.clickActivating(false)
			.ignoreMouseEvents(true)
			.show()
		if (typeof duration === "number" && duration > 0) {
			timer = hs.timer.doAfter(duration, close)
		}
	} catch (error) {
		try {
			close()
		} catch (_) {}
		throw error
	}

	return { close, canvas, durationValue: duration }
}

module.exports = {
	BLANK_RATIO,
	HINT_FONT,
	OVERLAY_BEHAVIORS,
	OVERLAY_LEVEL,
	OVERLAY_TEXT_COLOR,
	centerLine,
	formatHint,
	showOverlay,
}
