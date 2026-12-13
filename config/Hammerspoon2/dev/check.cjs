#!/usr/bin/env node
// -----------------------------------------------------------------------
// check.cjs —— 离线验证 toggle-app 的快捷键冲突提示
//
// 不启动 Hammerspoon、不发真实按键：用 mock 的 hs API 加载 init.js，
// 检查热键注册、前缀序列、冲突提示文本与按下/松开行为。
// 运行：node dev/check.cjs
// -----------------------------------------------------------------------

const path = require("path")

const LAB = path.resolve(__dirname, "..")
const TOGGLE = path.join(LAB, "toggle-app")
const FIXED_IME = path.join(LAB, "fixed-ime")

// ------------------------------- 断言 -------------------------------

let passed = 0
let failed = 0
const failures = []

function ok(condition, message) {
	if (condition) {
		passed++
		console.log("  ✓ " + message)
	} else {
		failed++
		failures.push(message)
		console.log("  ✗ " + message)
	}
}

function eq(actual, expected, message) {
	ok(
		JSON.stringify(actual) === JSON.stringify(expected),
		message + "（实际: " + JSON.stringify(actual) + "）",
	)
}

// ------------------------------- mock hs -------------------------------

const eventTypes = {
	keyDown: 10,
	keyUp: 11,
	flagsChanged: 12,
}

const keyNames = {
	0: "a", 1: "s", 2: "d", 3: "f", 4: "h", 5: "g", 6: "z", 7: "x",
	8: "c", 9: "v", 11: "b", 12: "q", 13: "w", 14: "e", 15: "r",
	16: "y", 17: "t", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6",
	23: "5", 25: "9", 26: "7", 28: "8", 29: "0", 31: "o", 32: "u",
	34: "i", 35: "p", 37: "l", 38: "j", 40: "k", 45: "n", 46: "m",
	49: "space", 53: "escape",
}

let hotkeys = []
let timers = []
let watchers = []
let alerts = []
let canvases = []
let launched = []
let currentModifiers = ["alt"]
let now = 0
let warned = []
let appsByBundleID = new Map()
let frontmostApp = null
let focusedWin = null
let appListeners = []
let currentSourceIDValue = "com.apple.keylayout.ABC"
let addWatcherOverride = null
let onAlertShow = null
let onCanvasShow = null

function reset() {
	hotkeys = []
	timers = []
	watchers = []
	alerts = []
	canvases = []
	launched = []
	currentModifiers = ["alt"]
	now = 0
	warned = []
	appsByBundleID = new Map()
	frontmostApp = null
	focusedWin = null
	appListeners = []
	currentSourceIDValue = "com.apple.keylayout.ABC"
	addWatcherOverride = null
	onAlertShow = null
	onCanvasShow = null
	globalThis.__hsRefs = []
}

function sameMods(a, b) {
	const left = [...a].sort().join("+")
	const right = [...b].sort().join("+")
	return left === right
}

const hs = {
	hotkey: {
		bind(mods, key, onPressed, onReleased) {
			const hotkey = {
				mods: [...mods],
				key,
				onPressed,
				onReleased,
				enabled: true,
				enable() {
					this.enabled = true
				},
				disable() {
					this.enabled = false
				},
				destroy() {
					this.enabled = false
				},
			}
			hotkeys.push(hotkey)
			return hotkey
		},
		getHotkeys() {
			return hotkeys.filter((hotkey) => hotkey.enabled)
		},
	},
	eventtap: {
		eventTypes,
		emit: "emit",
		consume: "consume",
		currentModifiers() {
			return currentModifiers
		},
		addWatcher(types, callback) {
			if (addWatcherOverride) return addWatcherOverride(types, callback)
			const tap = {
				types,
				callback,
				started: false,
				start() {
					this.started = true
					if (!watchers.includes(this)) watchers.push(this)
				},
				stop() {
					this.started = false
					const index = watchers.indexOf(this)
					if (index !== -1) watchers.splice(index, 1)
				},
			}
			return tap
		},
		removeWatcher(tap) {
			tap.stop()
		},
	},
	timer: {
		doAfter(seconds, callback) {
			const timer = {
				due: now + seconds * 1000,
				callback,
				stopped: false,
				stop() {
					this.stopped = true
				},
			}
			timers.push(timer)
			return timer
		},
	},
	ui: {
		alert(message) {
			const alert = {
				message,
				shown: false,
				closed: false,
				font() {
					return this
				},
				duration(seconds) {
					this.durationValue = seconds
					return this
				},
				padding() {
					return this
				},
				position() {
					return this
				},
				show() {
					this.shown = true
					alerts.push(this)
					if (onAlertShow) onAlertShow(this)
					return this
				},
				close() {
					this.closed = true
				},
			}
			return alert
		},
	},
	screen: {
		main() {
			return { frame: { x: 0, y: 0, w: 1440, h: 900 } }
		},
	},
	canvas: {
		create(rect) {
			const canvas = {
				rect,
				elements: [],
				shown: false,
				destroyed: false,
				appendElements(elements) {
					this.elements.push(...elements)
					return this
				},
				level(name) {
					this.levelName = name
					return this
				},
				behavior(name) {
					this.behaviorName = name
					return this
				},
				behaviorList(names) {
					this.behaviorListValue = [...names]
					return this
				},
				clickActivating(flag) {
					this.clickActivatingValue = flag
					return this
				},
				ignoreMouseEvents(flag) {
					this.ignoreMouseEventsValue = flag
					return this
				},
				show() {
					this.shown = true
					canvases.push(this)
					if (onCanvasShow) onCanvasShow(this)
					return this
				},
				destroy() {
					this.destroyed = true
					this.shown = false
				},
			}
			return canvas
		},
	},
	keycodes: {
		names: keyNames,
		currentSourceID() {
			return currentSourceIDValue
		},
		setSourceID(sourceID) {
			currentSourceIDValue = sourceID
			return true
		},
	},
	application: {
		matchingBundleID(bundleID) {
			return appsByBundleID.get(bundleID) || null
		},
		launchOrFocus(bundleID) {
			launched.push(bundleID)
		},
		frontmost() {
			return frontmostApp
		},
		on(eventName, callback) {
			appListeners.push({ eventName, callback })
		},
	},
	window: {
		focusedWindow() {
			return focusedWin
		},
	},
}

globalThis.hs = hs
globalThis.HSFont = {
	custom() {
		return { name: "Menlo", size: 13 }
	},
	body() {
		return { name: "body", size: 13 }
	},
}

// 模拟按键：按注册顺序取第一个启用的同组合热键（与「先绑定者生效」一致）
function findHotkey(key, mods = ["alt"]) {
	return hotkeys.find(
		(hotkey) => hotkey.enabled && hotkey.key === key && sameMods(hotkey.mods, mods),
	)
}

function pressHotkey(key) {
	const hotkey = findHotkey(key)
	if (!hotkey) throw new Error("没有找到 alt+" + key + " 热键")
	currentModifiers = ["alt"]
	if (hotkey.onPressed) hotkey.onPressed()
	return hotkey
}

function releaseHotkey(hotkey) {
	if (hotkey && hotkey.onReleased) hotkey.onReleased()
}

function keyDown(keyCode) {
	let result = "emitted"
	for (const tap of [...watchers]) {
		result = tap.callback({ code: eventTypes.keyDown, keyCode })
		if (result === hs.eventtap.consume) break
	}
	return result
}

function keyUp(keyCode) {
	let result = "emitted"
	for (const tap of [...watchers]) {
		result = tap.callback({ code: eventTypes.keyUp, keyCode })
		if (result === hs.eventtap.consume) break
	}
	return result
}

function optionUp() {
	currentModifiers = []
	for (const tap of [...watchers]) {
		tap.callback({ code: eventTypes.flagsChanged })
	}
}

function advance(ms) {
	const target = now + ms
	for (;;) {
		let next = null
		for (const timer of timers) {
			if (timer.stopped || timer.due > target) continue
			if (!next || timer.due < next.due) next = timer
		}
		if (!next) break
		timers.splice(timers.indexOf(next), 1)
		now = next.due
		next.callback()
	}
	now = target
}

function lastAlert() {
	return alerts[alerts.length - 1]
}

function lastCanvas() {
	return canvases[canvases.length - 1]
}

function canvasText(canvas) {
	return canvas && canvas.elements[1] ? canvas.elements[1].text : ""
}

function clearCache() {
	for (const file of [
		"init.js",
		"app-switcher.js",
		"prefix-sequence.js",
		"conflict.js",
	]) {
		const resolved = path.join(TOGGLE, file)
		delete require.cache[require.resolve(resolved)]
	}
	delete require.cache[require.resolve(path.join(FIXED_IME, "init.js"))]
	delete require.cache[require.resolve(path.join(LAB, "hint.js"))]
}

// ------------------------------- 场景 -------------------------------

function loadRealConfig() {
	reset()
	clearCache()
	const init = require(path.join(TOGGLE, "init.js"))
	return init
}

function scenarioRealConfig() {
	console.log("\n[1] 当前实时配置（无冲突）")
	const init = loadRealConfig()

	eq(init.conflicts, [], "没有检测到冲突")
	eq(
		hotkeys.filter((hotkey) => sameMods(hotkey.mods, ["alt"]) && hotkey.key === "i").length,
		1,
		"option+i 只有一个绑定（前缀序列）",
	)
	ok(findHotkey("i") !== undefined, "option+i 已绑定")
	ok(
		hotkeys.every(
			(hotkey) =>
				globalThis.__hsRefs.includes(hotkey) &&
				globalThis.__hsRefs.includes(hotkey.onPressed) &&
				(!hotkey.onReleased || globalThis.__hsRefs.includes(hotkey.onReleased)),
		),
		"所有 toggle-app 热键及回调均被 globalThis.__hsRefs 强引用",
	)

	// option+i 应进入前缀模式，使用可覆盖全屏窗口的 canvas 浮层提示
	pressHotkey("i")
	const prefixCanvas = lastCanvas()
	eq(alerts.length, 0, "前缀提示不再使用 hs.ui.alert")
	ok(
		canvasText(prefixCanvas).includes("Prefix Key: I"),
		"按 option+i 显示前缀提示（未触发单键应用）",
	)
	eq(canvasText(prefixCanvas).split("\n")[1], "", "前缀提示标题与热键列表之间空一行")
	ok(!canvasText(prefixCanvas).includes("\u2800"), "前缀提示不再使用 U+2800 填充")
	eq(prefixCanvas.levelName, "screenSaver", "前缀提示层级为 screenSaver")
	eq(
		prefixCanvas.behaviorListValue,
		["canJoinAllSpaces", "fullScreenAuxiliary"],
		"前缀提示支持所有 Space 与原生全屏窗口覆盖",
	)
	eq(prefixCanvas.clickActivatingValue, false, "前缀提示不激活 Hammerspoon")
	eq(prefixCanvas.ignoreMouseEventsValue, true, "前缀提示不拦截鼠标")
	eq(launched, [], "进入前缀模式时不启动应用")

	// 第二键 c -> CLion
	eq(keyDown(8), hs.eventtap.consume, "前缀模式下按 c 被消费")
	eq(launched, ["com.jetbrains.CLion"], "option+i+c 启动 CLion")
	ok(prefixCanvas.destroyed, "触发应用后前缀提示立即销毁")

	advance(100)
	ok(findHotkey("i") && findHotkey("i").enabled, "退出前缀模式后 option+i 恢复启用")

	// option+i+o -> DevEco
	pressHotkey("i")
	ok(
		canvasText(lastCanvas()).includes("Prefix Key: I"),
		"再次按 option+i 显示前缀提示",
	)
	keyDown(31) // o
	eq(launched.slice(-1), ["com.huawei.devecostudio.ds"], "option+i+o 启动 DevEco")
	advance(100)
	optionUp()
	advance(100)
}

function scenarioConflict() {
	console.log("\n[2] 合成冲突配置：option+c 同时是单键和前缀")
	reset()
	clearCache()
	const init = require(path.join(TOGGLE, "init.js"))
	warned = []
	const originalWarn = console.warn
	console.warn = (...args) => warned.push(args.join(" "))

	// 清掉实时配置注册的热键，避免重复组合干扰
	hotkeys = []
	timers = []
	watchers = []
	alerts = []
	launched = []

	const config = {
		key2App: {
			c: "com.example.single-c",
			b: "com.example.single-b",
		},
		prefixSequences: {
			c: {
				c: "com.example.prefix-c",
				l: "com.example.prefix-l",
			},
			h: {
				h: "com.example.prefix-h",
			},
		},
	}
	let bindings
	try {
		bindings = init.createBindings(config)
	} finally {
		console.warn = originalWarn
	}

	eq(bindings.conflicts.length, 1, "检测到 1 个冲突")
	eq(bindings.conflicts[0].key, "c", "冲突键是 c")
	eq(
		bindings.conflicts[0].bundleID,
		"com.example.single-c",
		"冲突记录了单键应用",
	)
	ok(
		warned.some((line) => line.includes("option+C") && line.includes("冲突")),
		"加载配置时 console.warn 提示 option+C 冲突",
	)

	const cHotkeys = hotkeys.filter(
		(hotkey) => sameMods(hotkey.mods, ["alt"]) && hotkey.key === "c",
	)
	eq(cHotkeys.length, 1, "冲突键只绑定一次（不会两个绑定同时存在）")

	// 按下显示冲突提示，不触发任何应用
	const hotkey = pressHotkey("c")
	eq(canvases.length, 1, "按下 option+c 只弹出一个提示")
	eq(alerts.length, 0, "冲突提示不使用 hs.ui.alert")
	const canvas = canvases[0]
	const textElement = canvas.elements[1]
	const text = textElement.text
	eq(textElement.textColor, "#FF3B30", "冲突提示字体是红色")
	eq(textElement.textFont, "Menlo", "冲突提示使用等宽字体")
	ok(text.includes("Hotkey conflict: option+C"), "提示包含冲突标题")
	ok(text.includes("com.example.single-c"), "提示包含单键应用 bundleID")
	ok(text.includes("C -> c, l"), "提示包含前缀第二键")
	ok(text.includes("Nothing fires"), "提示说明冲突期间不触发")
	eq(canvas.levelName, "screenSaver", "冲突提示层级为 screenSaver")
	eq(
		canvas.behaviorListValue,
		["canJoinAllSpaces", "fullScreenAuxiliary"],
		"冲突提示跟随所有 Space 并支持覆盖全屏窗口",
	)
	eq(canvas.clickActivatingValue, false, "点击提示不激活 Hammerspoon")
	eq(canvas.ignoreMouseEventsValue, true, "冲突提示不拦截鼠标")
	eq(
		canvas.elements[0].fillColor,
		{ red: 0.115, green: 0.115, blue: 0.125, alpha: 1 },
		"冲突提示有不透明深灰背景",
	)
	eq(canvas.elements[0].action, "strokeAndFill", "卡片同时绘制填充与高光描边")
	eq(canvas.elements[0].strokeColor, { white: 1, alpha: 0.18 }, "卡片带极细浅色高光边")
	eq(canvas.elements[0].strokeWidth, 0.5, "高光描边为 0.5pt（Retina 1px 细边）")
	eq(canvas.elements[0].withShadow, true, "卡片带外侧柔和阴影")
	eq(canvas.elements[0].roundedRectRadii, 14, "提示卡片使用适中圆角")
	eq(launched, [], "冲突时不启动任何应用")

	// 松开按键后提示立即消失
	releaseHotkey(hotkey)
	ok(canvas.destroyed, "松开 option+c 后提示消失")

	// 冲突键不能再作为前缀键进入前缀模式
	const beforeWatchers = watchers.length
	pressHotkey("c")
	eq(canvases.length, 2, "再次按下显示新的冲突提示")
	eq(canvases[0].destroyed, true, "再次按下时旧提示已关闭")
	eq(canvases[1].destroyed, false, "新提示正在显示")
	eq(watchers.length, beforeWatchers, "冲突键不会启动前缀模式的事件监听")
	ok(
		canvases[1].elements[1].text.includes("Hotkey conflict"),
		"再次按下仍然显示冲突提示，而不是前缀提示",
	)
	eq(launched, [], "再次按下仍未启动应用")

	// 松开事件丢失时，提示 5 秒后自动关闭
	const fallbackHotkey = pressHotkey("c")
	eq(canvases.length, 3, "连续按下仍能刷新提示")
	advance(5000)
	ok(canvases[2].destroyed, "未收到松开事件时提示 5 秒后自动关闭")
	releaseHotkey(fallbackHotkey)

	// 其它单键不受影响
	pressHotkey("b")
	eq(launched, ["com.example.single-b"], "option+b 仍正常切换单键应用")

	// 非冲突前缀不受影响
	pressHotkey("h")
	ok(
		canvasText(lastCanvas()).includes("Prefix Key: H"),
		"option+h 仍进入前缀模式",
	)
	keyUp(4) // 松开首次 h
	keyDown(4) // 再按 h
	eq(launched.slice(-1), ["com.example.prefix-h"], "option+h+h 正常触发")
	advance(100)

	// 退出前缀模式后，冲突键重新启用
	ok(findHotkey("c").enabled, "退出前缀模式后冲突键恢复启用")
}

function scenarioDetectUnit() {
	console.log("\n[3] conflict.detect 单元检查")
	reset()
	clearCache()
	const init = require(path.join(TOGGLE, "init.js"))
	const conflict = require(path.join(TOGGLE, "conflict.js"))

	const cases = [
		{
			name: "大小写不同也算冲突",
			key2App: { C: "com.example.C" },
			prefixSequences: { c: { c: "com.example.c" } },
			count: 1,
		},
		{
			name: "完全不同不算冲突",
			key2App: { c: "com.example.C" },
			prefixSequences: { h: { h: "com.example.H" } },
			count: 0,
		},
		{
			name: "多个冲突全部列出",
			key2App: { c: "com.example.C", h: "com.example.H" },
			prefixSequences: { c: { c: "x" }, h: { h: "y" } },
			count: 2,
		},
		{
			name: "数字键冲突",
			key2App: { 1: "com.example.one" },
			prefixSequences: { 1: { 2: "com.example.two" } },
			count: 1,
		},
	]
	for (const testCase of cases) {
		const found = conflict.detect(testCase.key2App, testCase.prefixSequences)
		eq(found.length, testCase.count, testCase.name)
	}

	// 提示文本：标题居中、正文左对齐；不再用 U+2800 盲文填充
	const text = conflict.format(
		conflict.detect(
			{ c: "com.example.single-c" },
			{ c: { c: "x", l: "y" } },
		)[0],
	)
	const lines = text.split("\n")
	eq(lines.length, 5, "冲突提示共 5 行")
	ok(!text.includes("\u2800"), "canvas 提示不再使用 U+2800 填充")
	ok(lines[0].startsWith(" "), "标题用前导空格居中")
	ok(lines[1].startsWith("  Single:"), "正文第一项左对齐")
	ok(lines[2].startsWith("  Prefix:"), "正文第二项左对齐")
	eq(conflict.CONFLICT_COLOR, "#FF3B30", "冲突提示颜色常量为红色")

	// init.js 本身导出的实时配置冲突列表为空
	eq(init.conflicts, [], "init.js 导出的实时配置无冲突")
}

function scenarioPrefixEdgeCases() {
	console.log("\n[4] prefix-sequence 边界：长按自动重复与修饰键竞态")
	reset()
	clearCache()
	const init = require(path.join(TOGGLE, "init.js"))
	hotkeys = []
	timers = []
	watchers = []
	alerts = []
	launched = []
	init.createBindings({
		key2App: { b: "com.example.browser" },
		prefixSequences: {
			c: { l: "com.example.clion" },
			m: { m: "com.example.music", s: "com.example.safari" },
		},
	})

	// rollover：不先松开 m 直接按 s 应立即触发 Safari
	pressHotkey("m")
	eq(keyDown(1), hs.eventtap.consume, "rollover 按 s 被消费")
	eq(launched, ["com.example.safari"], "option+m+s rollover 触发 Safari")
	advance(100)

	// 长按 option+m（松开前产生重复 keyDown）不应误触发 m->m
	pressHotkey("m")
	eq(keyDown(46), hs.eventtap.consume, "长按 option+m 重复事件被消费")
	eq(launched, ["com.example.safari"], "长按 option+m 不误触发 Music")
	eq(watchers.length, 1, "长按重复不会退出前缀模式")
	// 松开 m 后再按 m 才触发
	keyUp(46)
	eq(keyDown(46), hs.eventtap.consume, "松开后再按 m 被消费")
	eq(launched.slice(-1), ["com.example.music"], "松开后再按 m 触发 Music")
	advance(100)

	// 长按 option+c（未配置 c->c）不应误退出或放行字符
	pressHotkey("c")
	eq(keyDown(8), hs.eventtap.consume, "长按 option+c 重复事件被消费")
	eq(watchers.length, 1, "长按 option+c 保持在前缀模式")
	eq(keyDown(37), hs.eventtap.consume, "长按后再按 l 仍可正常触发")
	eq(launched.slice(-1), ["com.example.clion"], "option+c 长按后再按 l 启动 CLion")
	advance(100)

	// 竞态 1：canvas.show() 期间松开 option 且未收到 flagsChanged，应立刻退出并关闭提示
	onCanvasShow = () => {
		currentModifiers = []
	}
	pressHotkey("c")
	onCanvasShow = null
	ok(lastCanvas().destroyed, "canvas.show() 期间松开 option 时提示立刻关闭")
	eq(watchers.length, 0, "canvas.show() 期间松开 option 时监听已停止")
	advance(100)
	ok(findHotkey("c").enabled, "竞态退出后快捷键恢复启用")

	// 竞态 2：若前缀模式期间漏掉 flagsChanged，后续不带 option 的普通按键应退出并放行
	pressHotkey("c")
	currentModifiers = []
	eq(keyDown(37), hs.eventtap.emit, "漏掉 flagsChanged 后普通按键 l 正常放行")
	eq(watchers.length, 0, "普通按键放行同时退出前缀模式")
	eq(launched.slice(-1), ["com.example.clion"], "未误触发新应用")
	advance(100)
}

function makeMockApp(bundleID, windows = []) {
	const app = {
		bundleID,
		isRunning: true,
		isActive: false,
		allWindows: windows,
		focusedWindow: windows[0] || null,
		mainWindow: windows[0] || null,
		activatedCount: 0,
		setFrontmostArgs: [],
		hiddenCount: 0,
		activate() {
			this.activatedCount++
		},
		setFrontmost(allWindows) {
			this.activatedCount++
			this.setFrontmostArgs.push(allWindows)
		},
		hide() {
			this.hiddenCount++
			this.isActive = false
			if (frontmostApp === this) frontmostApp = null
		},
	}
	appsByBundleID.set(bundleID, app)
	return app
}

function makeMockWindow(id, options = {}) {
	return {
		id,
		title: options.title || "",
		isStandard: options.isStandard !== false,
		isMinimized: Boolean(options.isMinimized),
		isFullscreen: Boolean(options.isFullscreen),
		spaces: options.spaces || [],
		unminimizedCount: 0,
		focusCount: 0,
		becomeMainCount: 0,
		raiseCount: 0,
		unminimize() {
			this.isMinimized = false
			this.unminimizedCount++
		},
		focus() {
			this.focusCount++
			return true
		},
		becomeMain() {
			this.becomeMainCount++
		},
		raise() {
			this.raiseCount++
		},
	}
}

function makeMockWindowMenuAx(itemSpecs, menuTitle = "Window") {
	const makeItem = (spec) => ({
		pressedCount: 0,
		attributeValue(attr) {
			if (attr === "AXTitle") return spec.title || ""
			if (attr === "AXEnabled") return spec.enabled !== false
			if (attr === "AXMenuItemCmdChar") return spec.cmd || null
			if (attr === "AXMenuItemMarkChar") return spec.mark || null
			if (attr === "AXChildren") return spec.hasSub ? [{}] : []
			return null
		},
		performAction(action) {
			if (action === "AXPress") {
				this.pressedCount++
				return true
			}
			return false
		},
	})
	const sep = {
		attributeValue(attr) {
			if (attr === "AXTitle") return ""
			if (attr === "AXEnabled") return false
			return null
		},
	}
	const items = [makeItem({ title: "Minimize", cmd: "M" }), sep, ...itemSpecs.map(makeItem)]
	const subMenu = {
		attributeValue(attr) {
			return attr === "AXChildren" ? items : null
		},
	}
	const winMenu = {
		attributeValue(attr) {
			if (attr === "AXTitle") return menuTitle
			if (attr === "AXChildren") return [subMenu]
			return null
		},
	}
	const menuBar = {
		attributeValue(attr) {
			return attr === "AXChildren" ? [winMenu] : null
		},
	}
	return {
		items: items.slice(2),
		axElement() {
			return {
				attributeValue(attr) {
					return attr === "AXMenuBar" ? menuBar : null
				},
			}
		},
	}
}

function scenarioAppSwitcher() {
	console.log("\n[5] app-switcher 焦点状态与窗口边界")
	reset()
	clearCache()
	const appSwitcher = require(path.join(TOGGLE, "app-switcher.js"))

	// 150ms 内：聚焦 -> 隐藏 -> 再次呼出，不应因残留 recentFocus 再次隐藏
	const winA = makeMockWindow(1)
	const appA = makeMockApp("com.example.a", [winA])
	appSwitcher.toggle("com.example.a")
	eq(appA.activatedCount, 1, "首次切换聚焦应用 A")
	// 模拟系统尚未刷新 isActive，靠 150ms 兜底判定已在前台并隐藏
	appSwitcher.toggle("com.example.a")
	eq(appA.hiddenCount, 1, "短时间内再次按下隐藏应用 A")
	// 立刻再按一次应重新聚焦，而不是再次隐藏
	appSwitcher.toggle("com.example.a")
	eq(appA.activatedCount, 2, "隐藏后立刻再按会重新聚焦 A")
	eq(appA.hiddenCount, 1, "隐藏后立刻再按不会重复 hide")

	// 150ms 内 A -> B -> A 切换：切到 B 后应使 A 的最近聚焦失效
	const winB = makeMockWindow(2)
	const appB = makeMockApp("com.example.b", [winB])
	appSwitcher.toggle("com.example.b")
	eq(appB.activatedCount, 1, "切到应用 B 聚焦 B")
	appSwitcher.toggle("com.example.a")
	eq(appA.activatedCount, 3, "A->B->A 快速切换会重新聚焦 A")
	eq(appA.hiddenCount, 1, "A->B->A 不会把后台的 A 误判为前台并隐藏")

	// 前台应用唯一窗口被最小化时，应取消最小化而不是 hide
	const minWin = makeMockWindow(3, { isMinimized: true })
	const appMin = makeMockApp("com.example.min", [minWin])
	appMin.isActive = true
	frontmostApp = appMin
	appSwitcher.toggle("com.example.min")
	eq(minWin.unminimizedCount, 1, "前台唯一最小化窗口会被取消最小化")
	eq(appMin.hiddenCount, 0, "不会对唯一最小化窗口直接 hide")

	// app.allWindows 为 null 时不抛异常，回退到 launchOrFocus
	const appNoWin = makeMockApp("com.example.nowin", [])
	appNoWin.allWindows = null
	appNoWin.mainWindow = null
	appNoWin.focusedWindow = null
	appSwitcher.toggle("com.example.nowin")
	eq(launched.slice(-1), ["com.example.nowin"], "allWindows 为 null 时安全回退到 launchOrFocus")

	// 聚焦顺序：先 becomeMain，再 setFrontmost(false)，再 raise（不调 activate）
	const order = []
	const winOrder = makeMockWindow(10)
	const origBecomeMain = winOrder.becomeMain.bind(winOrder)
	const origRaise = winOrder.raise.bind(winOrder)
	winOrder.becomeMain = () => {
		order.push("becomeMain")
		origBecomeMain()
	}
	winOrder.raise = () => {
		order.push("raise")
		origRaise()
	}
	const appOrder = makeMockApp("com.example.order", [winOrder])
	const origSetFrontmost = appOrder.setFrontmost.bind(appOrder)
	appOrder.setFrontmost = (allWindows) => {
		order.push("setFrontmost:" + String(allWindows))
		origSetFrontmost(allWindows)
	}
	appSwitcher.toggle("com.example.order")
	eq(order, ["becomeMain", "setFrontmost:false", "raise"], "按 becomeMain -> setFrontmost(false) -> raise 顺序聚焦")

	// 后台应用 focusedWindow 为非标准辅助窗口时，跳过并回退到标准窗口（多窗口走 win.focus）
	const auxWin = makeMockWindow(20, { isStandard: false })
	const stdWin1 = makeMockWindow(21)
	const stdWin2 = makeMockWindow(22)
	const appAux = makeMockApp("com.example.aux", [auxWin, stdWin1, stdWin2])
	appAux.focusedWindow = auxWin
	appAux.mainWindow = stdWin1
	appSwitcher.toggle("com.example.aux")
	eq(auxWin.becomeMainCount, 0, "不对非标准辅助窗口调用 becomeMain")
	eq(auxWin.focusCount, 0, "不对非标准辅助窗口调用 focus")
	eq(stdWin1.focusCount, 1, "focusedWindow 非标准时回退到标准 mainWindow 并走 win.focus")

	// 前台多窗口且 focusedWindow 为非标准辅助窗口时，回退 mainWindow 正确切到下一个窗口
	appAux.isActive = true
	frontmostApp = appAux
	focusedWin = auxWin
	appAux.mainWindow = stdWin1
	appSwitcher.toggle("com.example.aux")
	eq(stdWin2.focusCount, 1, "focusedWindow 非标准时回退 mainWindow 并切到下一个标准窗口")

	// WindowStore 失明场景 1：仅追踪到 1 个桌面窗，但 Window 菜单有 2 个窗口（含全屏窗），不误 hide
	const soloTracked = makeMockWindow(30, { title: "Tab A - Google Chrome - KUN" })
	const menu1 = makeMockWindowMenuAx([
		{ title: "Tab A", mark: "✓" },
		{ title: "Full Screen Page" },
	])
	const appBlind1 = makeMockApp("com.example.blind1", [soloTracked])
	appBlind1.axElement = menu1.axElement
	appBlind1.isActive = true
	frontmostApp = appBlind1
	focusedWin = soloTracked
	appSwitcher.toggle("com.example.blind1")
	eq(appBlind1.hiddenCount, 0, "存在未追踪全屏窗口时，单可见窗口不误 hide")
	eq(menu1.items[1].pressedCount, 1, "通过 Window 菜单 AXPress 切到未追踪全屏窗口")

	// WindowStore 失明场景 2：追踪到 2 个桌面窗，第 3 个全屏窗在 Window 菜单里（含省略号标题匹配）
	const dWin1 = makeMockWindow(40, { title: "First Page - Google Chrome - KUN" })
	const dWin2 = makeMockWindow(41, {
		title: "Okay so what's the full long title of ART, with the system settings / X - Google Chrome - KUN",
	})
	const menu2 = makeMockWindowMenuAx([
		{ title: "First Page" },
		{ title: "Okay so what's…f ART, with the system se… / X" },
		{ title: "[功能请求] 全屏窗口" },
	])
	const appBlind2 = makeMockApp("com.example.blind2", [dWin1, dWin2])
	appBlind2.axElement = menu2.axElement
	appBlind2.isActive = true
	frontmostApp = appBlind2
	focusedWin = dWin2
	appSwitcher.toggle("com.example.blind2")
	eq(menu2.items[2].pressedCount, 1, "轮切到末尾时通过 AXPress 切到未追踪全屏窗口（带省略号标题正确排重）")
	eq(dWin1.focusCount, 0, "不会跳过未追踪全屏窗口直接回到第一个桌面窗")
}

function scenarioFixedIme() {
	console.log("\n[6] fixed-ime 调试提示边界")
	reset()
	clearCache()
	const fixedIme = require(path.join(FIXED_IME, "init.js"))
	const debugHotkey = findHotkey(".", ["ctrl", "cmd"])
	ok(
		debugHotkey &&
			globalThis.__hsRefs.includes(debugHotkey) &&
			globalThis.__hsRefs.includes(fixedIme.showHint),
		"fixed-ime 调试热键及回调被 globalThis.__hsRefs 强引用",
	)

	// 无焦点窗口时回退到 hs.application.frontmost()
	focusedWin = null
	frontmostApp = {
		bundlePath: "/Applications/Finder.app",
		name: "Finder",
		bundleID: "com.apple.finder",
	}
	currentModifiers = ["ctrl", "cmd"]
	fixedIme.showHint()
	ok(
		canvasText(lastCanvas()).includes("com.apple.finder"),
		"focusedWindow 为空时回退到 frontmost() 显示 BundleID",
	)
	eq(
		lastCanvas().behaviorListValue,
		["canJoinAllSpaces", "fullScreenAuxiliary"],
		"fixed-ime 提示支持覆盖全屏窗口",
	)
	ok(!lastCanvas().destroyed, "按住 ctrl+cmd 时提示保持打开")
	currentModifiers = []
	for (const tap of [...watchers]) {
		tap.callback({ code: eventTypes.flagsChanged })
	}
	ok(lastCanvas().destroyed, "松开修饰键后提示关闭")

	// canvas.show() 期间松开修饰键，应立刻关闭且清理 watcher
	currentModifiers = ["ctrl", "cmd"]
	onCanvasShow = () => {
		currentModifiers = []
	}
	fixedIme.showHint()
	onCanvasShow = null
	ok(lastCanvas().destroyed, "canvas.show() 期间松开 ctrl+cmd 时提示立刻关闭")
	eq(watchers.length, 0, "竞态关闭后不残留 flagsChanged 监听")

	// addWatcher 失败时退化为 3 秒短提示，不滞留 30 秒
	currentModifiers = ["ctrl", "cmd"]
	addWatcherOverride = () => null
	fixedIme.showHint()
	addWatcherOverride = null
	const fallbackCanvas = lastCanvas()
	ok(!fallbackCanvas.destroyed, "监听不可用时先显示降级提示")
	advance(3000)
	ok(fallbackCanvas.destroyed, "3 秒后自动关闭降级提示")
}

// ------------------------------- 运行 -------------------------------

scenarioRealConfig()
scenarioConflict()
scenarioDetectUnit()
scenarioPrefixEdgeCases()
scenarioAppSwitcher()
scenarioFixedIme()

console.log("\n" + "-".repeat(48))
console.log("通过 " + passed + " 项，失败 " + failed + " 项")
if (failed > 0) {
	console.log("失败项：")
	failures.forEach((message) => console.log("  - " + message))
	process.exit(1)
}
