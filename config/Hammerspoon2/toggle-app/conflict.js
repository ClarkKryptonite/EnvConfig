// -----------------------------------------------------------------------
// conflict.js —— option+单键 与 option+前缀键 的冲突检测与提示
//
// 同一个键同时出现在 key2App（单键）和 prefixSequences（前缀键）里时，
// hs.hotkey 只会让先绑定的单键生效，前缀序列永远进不去，而且没有任何提示。
// 这里把冲突找出来，由 init.js 把该键改绑成「冲突提示」：
// 按下时显示冲突详情（红字），松开按键即消失，两个绑定都不触发。
//
// 提示用 hs.canvas 而不是 hs.ui.alert：alert 没有设置文字颜色的接口。
// -----------------------------------------------------------------------

const hint = require("../hint.js")

// 提示停留时长（收不到松开事件时的兜底）；连续按冲突键时重新计时
const CONFLICT_SECONDS = 5

// 红字；canvas 的 textColor 直接接受十六进制颜色
const CONFLICT_COLOR = "#FF3B30"

// 提示框内边距、Menlo 13 的行高与字宽（与 hint.js 的字体保持一致；
// Menlo 13 实际行高约 16px，留出余量避免 clip 裁切最后一行底部）
const PADDING = 20
const LINE_HEIGHT = 18
const CHAR_WIDTH = 7.83

// 返回 [{ key, bundleID, entries }]：
//   key      前缀键（保留配置里的原始写法，用于提示）
//   bundleID 同一按键在 key2App 里的应用
//   entries  该前缀键的第二键配置
function detect(key2App, prefixSequences) {
	const single = new Map()
	Object.keys(key2App).forEach((key) => {
		single.set(String(key).toLowerCase(), key2App[key])
	})

	const conflicts = []
	Object.keys(prefixSequences).forEach((prefix) => {
		const normalized = String(prefix).toLowerCase()
		if (!single.has(normalized)) return
		conflicts.push({
			key: prefix,
			bundleID: single.get(normalized),
			entries: prefixSequences[prefix],
		})
	})
	return conflicts
}

function format(info) {
	const prefix = String(info.key).toUpperCase()
	const second = Object.keys(info.entries).join(", ")
	const lines = [
		"Hotkey conflict: option+" + prefix,
		"  Single: " + info.bundleID,
		"  Prefix: " + prefix + " -> " + second,
		"Nothing fires while this conflict exists",
		"Remove one from key2App / prefixSequences",
	]
	const width = Math.max(...lines.map((line) => line.length))
	// 标题在整块提示里居中，下面的内容保持左对齐
	lines[0] = hint.centerLine(lines[0], width)
	return lines.join("\n")
}

function canvasFrame(text) {
	const lines = text.split("\n")
	const width = Math.ceil(Math.max(...lines.map((line) => line.length)) * CHAR_WIDTH) + PADDING * 2
	const height = lines.length * LINE_HEIGHT + PADDING * 2
	const screen = (hs.screen.main() || {}).frame || { x: 0, y: 0, w: width, h: height }
	return {
		x: Math.round(screen.x + (screen.w - width) / 2),
		y: Math.round(screen.y + (screen.h - height) / 2),
		w: width,
		h: height,
	}
}

// 当前显示的冲突提示：连续按不同冲突键时先关掉旧的，避免提示叠加
let activeCanvas = null
let closeTimer = null

function close() {
	if (closeTimer) {
		closeTimer.stop()
		closeTimer = null
	}
	if (!activeCanvas) return
	const canvas = activeCanvas
	activeCanvas = null
	try {
		canvas.destroy()
	} catch (error) {
		console.error("toggle-app: 关闭冲突提示失败: " + error)
	}
}

function show(info) {
	close()
	const text = format(info)
	const frame = canvasFrame(text)
	let canvas = null
	try {
		canvas = hs.canvas.create(frame)
		canvas.appendElements([
			{
				type: "rectangle",
				frame: { x: 0, y: 0, w: frame.w, h: frame.h },
				fillColor: "#1C1C1E",
				roundedRectRadii: 12,
			},
			{
				type: "text",
				frame: { x: PADDING, y: PADDING, w: frame.w - PADDING * 2, h: frame.h - PADDING * 2 },
				text,
				textFont: "Menlo",
				textSize: 13,
				textColor: CONFLICT_COLOR,
				textAlignment: "left",
				textLineBreak: "clip",
			},
		])
		canvas
			.level("floating")
			.behavior("canJoinAllSpaces")
			.clickActivating(false)
			.ignoreMouseEvents(true)
			.show()
		activeCanvas = canvas
		closeTimer = hs.timer.doAfter(CONFLICT_SECONDS, close)
	} catch (error) {
		if (canvas) {
			try {
				canvas.destroy()
			} catch (destroyError) {
				console.error("toggle-app: 清理冲突提示失败: " + destroyError)
			}
		}
		activeCanvas = null
		console.error("toggle-app: 显示冲突提示失败: " + error)
	}
}

module.exports = { CONFLICT_COLOR, CONFLICT_SECONDS, close, detect, format, show }
