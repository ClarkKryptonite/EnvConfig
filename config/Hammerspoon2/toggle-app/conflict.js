// -----------------------------------------------------------------------
// conflict.js —— option+单键 与 option+前缀键 的冲突检测与提示
//
// 同一个键同时出现在 key2App（单键）和 prefixSequences（前缀键）里时，
// hs.hotkey 只会让先绑定的单键生效，前缀序列永远进不去，而且没有任何提示。
// 这里把冲突找出来，由 init.js 把该键改绑成「冲突提示」：
// 按下时显示冲突详情（红字），松开按键即消失，两个绑定都不触发。
//
// 提示复用 hint.showOverlay（hs.canvas），支持自定义文字颜色并可覆盖全屏窗口。
// -----------------------------------------------------------------------

const hint = require("../hint.js")

// 提示停留时长（收不到松开事件时的兜底）；连续按冲突键时重新计时
const CONFLICT_SECONDS = 5

// 红字；canvas 的 textColor 直接接受十六进制颜色
const CONFLICT_COLOR = "#FF3B30"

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

// 当前显示的冲突提示：连续按不同冲突键时先关掉旧的，避免提示叠加
let activeOverlay = null

function close() {
	if (!activeOverlay) return
	const overlay = activeOverlay
	activeOverlay = null
	try {
		overlay.close()
	} catch (error) {
		console.error("toggle-app: 关闭冲突提示失败: " + error)
	}
}

function show(info) {
	close()
	const text = format(info)
	try {
		activeOverlay = hint.showOverlay(text, {
			textColor: CONFLICT_COLOR,
			duration: CONFLICT_SECONDS,
		})
	} catch (error) {
		activeOverlay = null
		console.error("toggle-app: 显示冲突提示失败: " + error)
	}
}

module.exports = { CONFLICT_COLOR, CONFLICT_SECONDS, close, detect, format, show }
