// -----------------------------------------------------------------------
// app-switcher.js —— 应用切换核心实现（toggle-application 的移植）
//
// 触发方式：option + 字母 / option + 前缀键 + 第二键（绑定在 init.js）
// 规则（与旧配置 app-switcher.lua 保持一致）：
//   1. 应用未运行                -> 启动并聚焦
//   2. 应用已在前台，只有一个窗口 -> 隐藏
//   3. 应用已在前台，有多个窗口   -> 切到下一个窗口（按窗口创建顺序循环）
//   4. 应用在后台                -> 聚焦该应用；多窗口时回到它上次聚焦的窗口
// -----------------------------------------------------------------------

// 每个应用的窗口顺序：首次见到时按窗口 id 排序，之后只做增删。
// 规则 3 依赖这个稳定顺序；如果直接用实时 z-order，「下一个窗口」会在
// 相邻两个窗口之间来回跳（被聚焦的窗口总是排到最前）。
const windowOrder = {}

// 最近一次由本模块聚焦的应用：在 150ms 内一律算「在前台」。
// 激活和 NSWorkspace 的前台通知都有几帧延迟，连按太快（~60ms）时 isActive 和
// frontmost() 可能还停留在原来的应用上；这个短窗口兜住那几帧，避免第二次按被
// 当成「还在后台」而重复聚焦。只记录单个最近聚焦的应用，并在 hide / launchOrFocus
// 时清除，避免隐藏后立刻呼出或 A->B->A 快切时误判。
let lastFocused = null

// 应用现在是不是前台。
// 只看 isActive 不够：激活后 isActive / frontmost() 都要过几帧才更新，
// 连按时第二次按会赶在更新之前，被误判成「还在后台」再聚焦一遍。
// 所以再补两个判据：最近被我们聚焦过（150ms 内），以及 frontmost()。
function isFront(app) {
	if (app.isActive) return true
	if (
		lastFocused &&
		lastFocused.bundleID === app.bundleID &&
		Date.now() - lastFocused.time < 150
	) {
		return true
	}
	const front = hs.application.frontmost()
	return !!front && front.bundleID === app.bundleID
}

// 取应用的标准窗口（包含最小化窗口），顺序稳定
function appWindows(app) {
	const bundleID = app.bundleID
	const byID = new Map()
	for (const win of app.allWindows || []) {
		if (win && win.isStandard) byID.set(win.id, win)
	}

	const kept = []
	const windows = []
	for (const id of windowOrder[bundleID] || []) {
		const win = byID.get(id)
		if (win) {
			kept.push(id)
			windows.push(win)
			byID.delete(id)
		}
	}
	// 新出现的窗口接到末尾，按 id 排序保证顺序确定
	const added = [...byID.keys()].sort((a, b) => a - b)
	for (const id of added) {
		kept.push(id)
		windows.push(byID.get(id))
	}
	windowOrder[bundleID] = kept

	return windows
}

// 仅接受标准窗口，过滤掉 Chrome 全屏顶部栏等非标准辅助窗口（AXMain 不可写）
function standardWindow(win) {
	return win && win.isStandard ? win : null
}

// 聚焦某个窗口：还原最小化状态，先设主窗口再把应用提到前台
// 注意：
// - 先 becomeMain 再 setFrontmost(false)，与 HSWindow.focus() 一致：
//   避免 app.activate(true) 内部先对非标准 focusedWindow 调 becomeMain（报 AXError -25205），
//   也避免 activate(true) 拉起当前 Space 全部窗口导致无法跨到全屏窗口所在的 Space。
// - 不要先 unhide 再激活——隐藏应用刚取消隐藏时 macOS 会忽略紧随其后的激活；
//   setFrontmost(false) 本身会取消隐藏。
// - 不要用 HSWindow.focus()：它会在 300ms 后补一次 becomeMain 来防 macOS 抢回
//   主窗口；如果应用在这之前被隐藏了，那次 becomeMain 会让 macOS 把整个应用
//   un-hide（「用了一下又冒出来，焦点还在别处」）。
function focusAppWindow(app, win) {
	if (!win) return
	if (win.isMinimized) win.unminimize()
	win.becomeMain()
	app.setFrontmost(false)
	lastFocused = { bundleID: app.bundleID, time: Date.now() }
	// 同一应用内切换窗口时，焦点设置有时不会改变叠放顺序，raise 兜底
	win.raise()
}

// 规则 3：当前窗口在稳定顺序中的下一个窗口（到末尾后回到第一个）
function nextWindow(windows) {
	const current = hs.window.focusedWindow()
	let index = 0
	if (current) {
		const found = windows.findIndex((win) => win.id === current.id)
		if (found !== -1) index = found + 1
	}
	return windows[index % windows.length]
}

function toggle(bundleID) {
	const app = hs.application.matchingBundleID(bundleID)

	// 1. 未运行：启动并聚焦；清掉它的窗口顺序记录，避免残留旧应用的 key
	if (!app || !app.isRunning) {
		delete windowOrder[bundleID]
		lastFocused = null
		hs.application.launchOrFocus(bundleID)
		return
	}

	const windows = appWindows(app)

	// 4. 在后台：聚焦；多窗口时回到上次聚焦的窗口（应用自身的 AX 焦点窗口）
	// 用 isFront 而不是 app.isActive：连按两次时第二次可能赶在 isActive 更新之前，
	// 那样会被当成「还在后台」再聚焦一遍，等于按了没反应。
	if (!isFront(app)) {
		const target =
			(windows.length > 1 && standardWindow(app.focusedWindow)) ||
			standardWindow(app.mainWindow) ||
			windows[0]
		if (target) {
			focusAppWindow(app, target)
		} else {
			// 运行中但没有任何窗口：重新激活，让应用按需新建窗口
			lastFocused = null
			hs.application.launchOrFocus(bundleID)
		}
		return
	}

	// 2. 前台且不足两个窗口：唯一窗口被最小化时先还原聚焦，否则隐藏
	if (windows.length === 1 && windows[0].isMinimized) {
		focusAppWindow(app, windows[0])
		return
	}
	if (windows.length < 2) {
		lastFocused = null
		app.hide()
		return
	}

	// 3. 前台多窗口：切到下一个窗口
	focusAppWindow(app, nextWindow(windows))
}

module.exports = { toggle }
