// -----------------------------------------------------------------------
// init.js —— 输入法同步 + 调试信息（本目录的功能入口）
//
// 1. 切换 / 启动应用时，把输入法切回 Rime（鼠须管）：
//      im.rime.inputmethod.Squirrel.Hans
// 2. 按住 ctrl + cmd 时按 .，显示当前窗口所属应用的路径 / 名称 / BundleID，
//    以及当前输入法的 source id；松开 ctrl 或 cmd 关闭提示。
//
// 对应旧配置的 input-method.lua。
// -----------------------------------------------------------------------

const hint = require("../hint.js")

const RIME_SOURCE_ID = "im.rime.inputmethod.Squirrel.Hans"

// 提示窗口只在按住 ctrl+cmd 期间显示：松开修饰键时主动 close，
// 所以给一个足够长的兜底时长，正常操作都会提前关闭。
const HINT_SECONDS = 30

// 鼠须管没启用时只在控制台提示一次，避免每次切换应用都刷屏
let warnedRimeMissing = false

// 当前提示窗口与监听修饰键的事件 tap
let hintAlert = null
let hintTap = null
let hintTimer = null

// 一行最长约 60 个等宽字符，超过后提示窗口会把右侧裁掉，所以中间省略
const HINT_LINE_LIMIT = 60

function forceRime() {
	if (hs.keycodes.currentSourceID() === RIME_SOURCE_ID) return

	const ok = hs.keycodes.setSourceID(RIME_SOURCE_ID)
	if (!ok && !warnedRimeMissing) {
		warnedRimeMissing = true
		console.log(
			"input-method: 无法切换到 " + RIME_SOURCE_ID + "，请确认鼠须管（Rime）已启用"
		)
	}
}

// 应用被激活或启动时切回鼠须管（与旧配置的 activated / launched 一致）
hs.application.on("didActivate", forceRime)
hs.application.on("didLaunch", forceRime)

function closeHint() {
	if (hintAlert) {
		try {
			hintAlert.close()
		} catch (error) {
			console.log("input-method: 关闭提示失败: " + error)
		}
		hintAlert = null
	}
	if (hintTap) {
		try {
			hintTap.stop()
			hs.eventtap.removeWatcher(hintTap)
		} catch (error) {
			console.log("input-method: 停止修饰键监听失败: " + error)
		}
		hintTap = null
	}
	if (hintTimer) {
		hintTimer.stop()
		hintTimer = null
	}
}

function fitValue(value, max) {
	if (typeof value !== "string" || value.length <= max) return value
	return value.slice(0, max - 11) + "…" + value.slice(-10)
}

function hintText() {
	const window = hs.window.focusedWindow()
	const app = (window && window.application) || hs.application.frontmost()
	const rows = [
		["App path:", app && app.bundlePath],
		["App name:", app && app.name],
		["BundleID:", app && app.bundleID],
		["IM source id:", hs.keycodes.currentSourceID()],
	]
	const labelWidth = Math.max(...rows.map(([label]) => label.length))
	const valueWidth = HINT_LINE_LIMIT - labelWidth - 1
	const values = rows.map(([label, value]) => [
		label,
		value === null || value === undefined ? "(未知)" : fitValue(value, valueWidth),
	])
	// 值右对齐：每行长度完全相同（标签左对齐、值右边缘对齐）
	const width = Math.max(...values.map(([, value]) => value.length))
	const lines = values.map(
		([label, value]) => label.padEnd(labelWidth) + " " + value.padStart(width)
	)
	return lines.join("\n")
}

function modsHeld() {
	const mods = hs.eventtap.currentModifiers()
	return mods.includes("ctrl") && mods.includes("cmd")
}

function showHint() {
	// 提示已经在显示时不再重建，避免连按快捷键重复播放出现动画
	if (hintAlert) return

	closeHint()

	// 先建立修饰键监听，再显示提示窗口，避免 alert 创建期间松开修饰键漏掉 flagsChanged
	let tapReady = false
	try {
		hintTap = hs.eventtap.addWatcher([hs.eventtap.eventTypes.flagsChanged], () => {
			if (!modsHeld()) closeHint()
			return hs.eventtap.emit
		})
		if (hintTap) {
			hintTap.start()
			tapReady = true
		}
	} catch (error) {
		console.log("input-method: 监听修饰键失败: " + error)
		hintTap = null
	}

	if (tapReady && !modsHeld()) {
		closeHint()
		return
	}

	// 修饰键监听不可用时改用短时长提示，避免弹窗滞留 30 秒
	const duration = tapReady ? HINT_SECONDS : 3
	try {
		hintAlert = hint.showOverlay(hintText(), { duration })
	} catch (error) {
		console.log("input-method: 显示提示失败: " + error)
		closeHint()
		return
	}

	if (tapReady && !modsHeld()) {
		closeHint()
		return
	}

	// 兜底：即使松开修饰键的事件没收到，也会在 duration 后自动关闭
	hintTimer = hs.timer.doAfter(duration, () => {
		hintTimer = null
		if (hintAlert) closeHint()
	})
}

// 调试用：按住 ctrl + cmd 再按 .
const debugHotkey = hs.hotkey.bind(["ctrl", "cmd"], ".", showHint)

// 强引用常驻热键及回调，避免 Hammerspoon 2 的 JSManagedValue 被 JSCore GC 回收
globalThis.__hsRefs = globalThis.__hsRefs || []
globalThis.__hsRefs.push(debugHotkey, forceRime, showHint)

// 导出给调试 / 测试用（正常使用只依赖上面的热键和事件回调）
module.exports = { closeHint, showHint }
