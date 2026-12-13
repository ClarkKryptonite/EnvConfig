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

// 窗口是否位于非当前 Space（例如全屏 Space 或其它桌面）
function isOnOtherSpace(win) {
	const spaces = win && win.spaces
	if (!Array.isArray(spaces) || spaces.length === 0) return false
	return !spaces.some((space) => space && space.isCurrent)
}

// 匹配菜单标题与窗口标题：支持 Chrome 去掉应用后缀、iTerm2 追加快捷键后缀，
// 以及长标题被菜单用「…」中间省略的情况
function menuTitleMatchesWindow(menuTitle, winTitle) {
	if (!menuTitle || !winTitle) return false
	if (menuTitle === winTitle) return true
	if (winTitle.startsWith(menuTitle) || menuTitle.startsWith(winTitle)) return true
	if (!menuTitle.includes("…")) return false

	const parts = menuTitle.split("…").filter(Boolean)
	if (parts.length === 0) return false
	let pos = 0
	for (const part of parts) {
		const found = winTitle.indexOf(part, pos)
		if (found === -1) return false
		pos = found + part.length
	}
	return true
}

// 读取应用「Window / 窗口」菜单末尾的窗口项，补盲 Hammerspoon WindowStore
// 因 macOS AX 限制而尚未追踪到的跨 Space / 全屏窗口。
// 仅在菜单窗口数大于已知标准窗口数时返回未追踪项，正常情况返回空数组。
function untrackedWindowMenuItems(app, windows) {
	if (!app || typeof app.axElement !== "function") return []
	try {
		const appAx = app.axElement()
		const menuBar = appAx && appAx.attributeValue("AXMenuBar")
		const menus = (menuBar && menuBar.attributeValue("AXChildren")) || []
		const winMenu = menus.find((menu) => {
			const title = menu && menu.attributeValue("AXTitle")
			return title === "Window" || title === "窗口"
		})
		const subMenus = (winMenu && winMenu.attributeValue("AXChildren")) || []
		const subMenu = subMenus[0]
		const items = (subMenu && subMenu.attributeValue("AXChildren")) || []

		let lastSep = -1
		for (let i = 0; i < items.length; i++) {
			const item = items[i]
			const title = item && item.attributeValue("AXTitle")
			const enabled = item && item.attributeValue("AXEnabled")
			if (!title && !enabled) lastSep = i
		}
		if (lastSep === -1) return []

		const candidates = items.slice(lastSep + 1).filter((item) => {
			if (!item) return false
			const title = item.attributeValue("AXTitle")
			if (!title) return false
			if (!item.attributeValue("AXEnabled")) return false
			if (item.attributeValue("AXMenuItemCmdChar")) return false
			const children = item.attributeValue("AXChildren")
			if (Array.isArray(children) && children.length > 0) return false
			return true
		})

		if (candidates.length <= windows.length) return []

		const knownTitles = windows.map((win) => win.title || "")
		// 若菜单末尾段没有任何一项匹配已知窗口（或带 ✓ 标记），说明不是标准窗口列表
		const hasKnownWindow =
			windows.length === 0 ||
			candidates.some((item) => {
				if (item.attributeValue("AXMenuItemMarkChar") === "✓") return true
				const title = item.attributeValue("AXTitle")
				return knownTitles.some((winTitle) => menuTitleMatchesWindow(title, winTitle))
			})
		if (!hasKnownWindow) return []

		return candidates.filter((item) => {
			if (item.attributeValue("AXMenuItemMarkChar") === "✓") return false
			const title = item.attributeValue("AXTitle")
			return !knownTitles.some((winTitle) => menuTitleMatchesWindow(title, winTitle))
		})
	} catch (_) {
		return []
	}
}

// 聚焦某个窗口：还原最小化状态后聚焦
// - 多窗口轮切或目标窗口在全屏/其它 Space 时：使用 HSWindow.focus()（底层走 SkyLight
//   wid 级激活 + 300ms 防抢回），跨全屏 Space 双向切换更稳；且多窗口不会触发 hide()，
//   不存在隐藏后被 300ms 延迟回调 un-hide 的问题。
// - 单窗口且在当前 Space 时：使用 becomeMain -> setFrontmost(false) -> raise，
//   无延迟任务，隐藏能立刻生效且不会触发 app.activate(true) 的 AXError -25205。
function focusAppWindow(app, win, useNativeFocus = false) {
	if (!win) return
	if (win.isMinimized) win.unminimize()
	if (useNativeFocus && typeof win.focus === "function") {
		win.focus()
		lastFocused = { bundleID: app.bundleID, time: Date.now() }
		return
	}
	win.becomeMain()
	app.setFrontmost(false)
	lastFocused = { bundleID: app.bundleID, time: Date.now() }
	// 同一应用内切换窗口时，焦点设置有时不会改变叠放顺序，raise 兜底
	win.raise()
}

// 通过 Window 菜单项原生切换到尚未被 WindowStore 追踪的全屏/跨 Space 窗口
function focusMenuWindow(app, item) {
	if (!item) return
	try {
		item.performAction("AXPress")
	} catch (_) {}
	app.setFrontmost(false)
	lastFocused = { bundleID: app.bundleID, time: Date.now() }
}

// 规则 3：当前窗口在稳定顺序中的下一个目标（到末尾后回到第一个）
// 若 focusedWindow() 返回非标准辅助窗（如 Chrome 全屏顶部栏），回退到 mainWindow
function nextTarget(app, windows, targets) {
	const current =
		standardWindow(hs.window.focusedWindow()) || standardWindow(app.mainWindow)
	let index = 0
	if (current) {
		const found = windows.findIndex((win) => win.id === current.id)
		if (found !== -1) index = found + 1
	}
	return targets[index % targets.length]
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
			const useNativeFocus =
				windows.length > 1 || Boolean(target.isFullscreen) || isOnOtherSpace(target)
			focusAppWindow(app, target, useNativeFocus)
		} else {
			// 运行中但没有任何窗口：重新激活，让应用按需新建窗口
			lastFocused = null
			hs.application.launchOrFocus(bundleID)
		}
		return
	}

	const untrackedItems = untrackedWindowMenuItems(app, windows)
	const targets = windows
		.map((win) => ({ type: "window", win }))
		.concat(untrackedItems.map((item) => ({ type: "menu", item })))

	// 2. 前台且不足两个窗口：唯一窗口被最小化时先还原聚焦，否则隐藏
	if (targets.length === 1 && windows.length === 1 && windows[0].isMinimized) {
		const useNativeFocus =
			Boolean(windows[0].isFullscreen) || isOnOtherSpace(windows[0])
		focusAppWindow(app, windows[0], useNativeFocus)
		return
	}
	if (targets.length < 2) {
		lastFocused = null
		app.hide()
		return
	}

	// 3. 前台多窗口：切到下一个窗口（含 Window 菜单补盲的未追踪全屏/跨 Space 窗口）
	const next = nextTarget(app, windows, targets)
	if (next.type === "menu") {
		focusMenuWindow(app, next.item)
		return
	}
	focusAppWindow(app, next.win, true)
}

module.exports = { toggle }
