// -----------------------------------------------------------------------
// prefix-sequence.js —— 前缀序列引擎
//   按住 option 按前缀键进入前缀模式，再按第二键触发对应应用。
//   配置见 init.js 的 prefixSequences。
//
// 行为：未配置的第二键直接退出前缀模式并放行；esc 退出；松开 option 退出；
//       前缀模式期间暂停普通 option+字母 快捷键，退出后恢复。
//       任何异常/超时都会兜底退出并恢复快捷键，避免 option+字母 失效。
// -----------------------------------------------------------------------

const hint = require("../hint.js")

function create(options) {
	const sequences = options.sequences || {}
	const mods = options.mods || ["alt"]
	const onTrigger = options.onTrigger || function () {}
	const paused = options.pauseHotkeys || []
	// 提示窗口只在按住 option 期间显示：退出前缀模式时主动 close，所以给一个足够长的兜底时长
	const HINT_SECONDS = 30

	const state = {
		active: false,
		prefix: null,
		waitingPrefixRelease: false,
		tap: null,
		hint: null,
		restoreTimer: null,
		watchdog: null,
	}
	const prefixHotkeys = []
	const prefixCallbacks = []

	function trace(message) {
		globalThis.__prefixLog = globalThis.__prefixLog || []
		globalThis.__prefixLog.push(message)
		if (globalThis.__prefixLog.length > 50) globalThis.__prefixLog.shift()
	}

	function modHeld() {
		const flags = hs.eventtap.currentModifiers()
		return mods.every((mod) => flags.includes(mod))
	}

	function findBundleID(entries, normalizedKey) {
		if (normalizedKey) {
			if (Object.prototype.hasOwnProperty.call(entries, normalizedKey)) {
				return entries[normalizedKey]
			}
			for (const key of Object.keys(entries)) {
				if (key !== "*" && String(key).toLowerCase() === normalizedKey) {
					return entries[key]
				}
			}
		}
		return Object.prototype.hasOwnProperty.call(entries, "*") ? entries["*"] : undefined
	}

	function hintText(prefix) {
		const entries = sequences[prefix] || {}
		const keys = Object.keys(entries).filter((key) => key !== "*")
		const keyWidth = Math.max(1, ...keys.map((key) => key.length))
		const lines = ["Prefix Key: " + prefix.toUpperCase()]
		if (keys.length > 0 || entries["*"]) lines.push("")
		keys.forEach((key) => lines.push(key.padEnd(keyWidth) + ": " + entries[key]))
		if (entries["*"]) lines.push("*".padEnd(keyWidth) + ": " + entries["*"])
		// 第一行标题在整块提示里居中，下面的按键列表保持左对齐
		const width = Math.max(...lines.map((line) => line.length))
		lines[0] = hint.centerLine(lines[0], width)
		return lines.join("\n")
	}

	function pauseHotkeys(flag) {
		paused.concat(prefixHotkeys).forEach((hotkey) => {
			if (!hotkey) return
			try {
				if (flag) hotkey.disable()
				else hotkey.enable()
			} catch (error) {
				trace("pauseHotkeys 失败: " + error)
			}
		})
	}

	function closeHint() {
		if (!state.hint) return
		try {
			state.hint.close()
			trace("hint closed")
		} catch (error) {
			trace("hint.close 失败: " + error)
		}
		state.hint = null
	}

	function stopTap() {
		if (!state.tap) return
		try {
			state.tap.stop()
		} catch (error) {
			trace("tap.stop 失败: " + error)
		}
		try {
			hs.eventtap.removeWatcher(state.tap)
		} catch (error) {
			trace("removeWatcher 失败: " + error)
		}
		state.tap = null
	}

	function exit() {
		if (!state.active && !state.tap) return
		trace("exit")
		closeHint()
		state.active = false
		state.prefix = null
		state.waitingPrefixRelease = false
		if (state.watchdog) {
			state.watchdog.stop()
			state.watchdog = null
		}
		stopTap()
		if (state.restoreTimer) state.restoreTimer.stop()
		// 稍后再恢复快捷键，避免同一次按键立刻二次触发
		state.restoreTimer = hs.timer.doAfter(0.05, () => {
			state.restoreTimer = null
			pauseHotkeys(false)
		})
	}

	function trigger(bundleID) {
		const prefix = state.prefix
		exit()
		onTrigger(bundleID, prefix)
	}

	function onEvent(event) {
		if (!state.active) return hs.eventtap.emit

		try {
			// 注意：HSEventTapEvent.typeName 在 hs2 里返回类名 "HSEventTapEvent"，
			// 判断事件种类要用 event.code（与 hs.eventtap.eventTypes 对应）。
			const types = hs.eventtap.eventTypes
			if (event.code === types.flagsChanged) {
				if (!modHeld()) exit()
				return hs.eventtap.emit
			}
			if (event.code === types.keyUp) {
				const keyName = hs.keycodes.names[event.keyCode]
				if (keyName && String(keyName).toLowerCase() === String(state.prefix).toLowerCase()) {
					state.waitingPrefixRelease = false
				}
				return hs.eventtap.emit
			}
			if (event.code !== types.keyDown) return hs.eventtap.emit

			// 兜底：若此前漏掉 flagsChanged，修饰键已松开时不劫持后续普通按键
			if (!modHeld()) {
				exit()
				return hs.eventtap.emit
			}

			if (event.keyCode === 53) {
				// esc
				exit()
				return hs.eventtap.consume
			}

			const keyName = hs.keycodes.names[event.keyCode]
			const normalizedKey = keyName ? String(keyName).toLowerCase() : null
			if (
				state.waitingPrefixRelease &&
				normalizedKey &&
				normalizedKey === String(state.prefix).toLowerCase()
			) {
				// 前缀键尚未松开时的同键 keyDown 是系统自动重复，消费掉避免误触发或误退出
				return hs.eventtap.consume
			}

			const entries = sequences[state.prefix] || {}
			const bundleID = findBundleID(entries, normalizedKey)
			if (bundleID) {
				trigger(bundleID)
				return hs.eventtap.consume
			}

			// 按键未配置：退出前缀模式，让按键正常生效
			exit()
			return hs.eventtap.emit
		} catch (error) {
			trace("onEvent 异常: " + error)
			exit()
			return hs.eventtap.emit
		}
	}

	function enter(prefix) {
		if (state.active) {
			if (state.prefix === prefix) return
			exit()
		}
		state.active = true
		state.prefix = prefix
		state.waitingPrefixRelease = true
		if (state.restoreTimer) {
			state.restoreTimer.stop()
			state.restoreTimer = null
		}
		trace("enter " + prefix)

		// 先启动事件监听再显示提示窗口，尽量避免弹窗创建期间漏掉 keyUp / flagsChanged
		let tap = null
		try {
			tap = hs.eventtap.addWatcher(
				[
					hs.eventtap.eventTypes.keyDown,
					hs.eventtap.eventTypes.keyUp,
					hs.eventtap.eventTypes.flagsChanged,
				],
				onEvent
			)
		} catch (error) {
			trace("addWatcher 异常: " + error)
		}
		if (!tap) {
			// 没有事件监听就收不到第二键，必须立刻退出并恢复快捷键
			trace("addWatcher 返回 null，退出前缀模式")
			exit()
			return
		}
		state.tap = tap
		try {
			tap.start()
		} catch (error) {
			trace("tap.start 异常: " + error)
			exit()
			return
		}

		pauseHotkeys(true)

		if (!modHeld()) {
			trace("修饰键已松开，退出前缀模式")
			exit()
			return
		}

		closeHint()
		try {
			state.hint = hint.showOverlay(hintText(prefix), { duration: HINT_SECONDS })
		} catch (error) {
			trace("提示窗口失败: " + error)
		}

		if (!state.active) return
		if (!modHeld()) {
			trace("显示提示期间修饰键已松开，退出前缀模式")
			exit()
			return
		}

		// 看门狗：即使第二键或 flagsChanged 都没收到，也一定会退出并恢复快捷键
		state.watchdog = hs.timer.doAfter(HINT_SECONDS + 1, () => {
			state.watchdog = null
			if (state.active) {
				trace("前缀模式超时，自动退出")
				exit()
			}
		})
	}

	Object.keys(sequences).forEach((prefix) => {
		const onPressed = () => enter(prefix)
		const onReleased = () => {
			if (state.active && state.prefix === prefix) {
				state.waitingPrefixRelease = false
			}
		}
		prefixCallbacks.push(onPressed, onReleased)
		prefixHotkeys.push(hs.hotkey.bind(mods, prefix, onPressed, onReleased))
	})

	return { prefixHotkeys, prefixCallbacks, exit }
}

module.exports = { create }
