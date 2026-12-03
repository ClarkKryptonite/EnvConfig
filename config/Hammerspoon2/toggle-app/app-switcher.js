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

// 取应用的标准窗口（包含最小化窗口），顺序稳定
function appWindows(app) {
	const bundleID = app.bundleID
	const byID = new Map()
	for (const win of app.allWindows) {
		if (win.isStandard) byID.set(win.id, win)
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

// 聚焦某个窗口：还原最小化状态，再激活应用并聚焦
// 注意：不要先 unhide 再 activate——隐藏应用刚取消隐藏时 macOS 会忽略紧随其后的
// activate；hs2 的 activate(true) 本身就会取消隐藏
function focusAppWindow(app, win) {
	if (!win) return
	if (win.isMinimized) win.unminimize()
	app.activate(true)
	win.focus()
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
		hs.application.launchOrFocus(bundleID)
		return
	}

	const windows = appWindows(app)

	// 4. 在后台：聚焦；多窗口时回到上次聚焦的窗口（应用自身的 AX 焦点窗口）
	if (!app.isActive) {
		const target = (windows.length > 1 && app.focusedWindow) || app.mainWindow || windows[0]
		if (target) {
			focusAppWindow(app, target)
		} else {
			// 运行中但没有任何窗口：重新激活，让应用按需新建窗口
			hs.application.launchOrFocus(bundleID)
		}
		return
	}

	// 2. 前台且不足两个窗口：隐藏
	if (windows.length < 2) {
		app.hide()
		return
	}

	// 3. 前台多窗口：切到下一个窗口
	focusAppWindow(app, nextWindow(windows))
}

module.exports = { toggle }
