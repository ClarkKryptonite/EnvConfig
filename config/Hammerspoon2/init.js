// Hammerspoon 2 配置入口
//
// 每个功能放在自己的目录里，入口统一叫 init.js，由下面的 features 列表加载：
//   toggle-app/init.js —— 应用切换快捷键（option+字母 / option+前缀键+第二键）
//   fixed-ime/init.js  —— 切换应用时强制切回鼠须管 + ctrl+cmd+. 调试信息
// 提示窗口的排版在 hint.js。

// 功能目录列表：加功能只需建 <目录>/init.js 并把目录名加进来
const features = ["toggle-app", "fixed-ime"]

// 重新加载配置：ctrl+option+cmd+h（与旧配置保持一致）
hs.hotkey.bind(["ctrl", "alt", "cmd"], "h", () => hs.reload())

// 配置文件被修改保存后自动重载（对应旧配置里的 hs.pathwatcher）。
// 必须放在业务模块之前：某个模块加载失败时，重载能力仍然有效。
// 只关心 .js 改动，并且跳过 .git / node_modules / lib，避免提交、安装依赖、
// 打包时误触发重载。
const configWatcher = hs.fs.createPathWatcher(hs.appinfo.configDir)
let configReloadTimer = null
configWatcher.setCallback((paths) => {
	const relevant = paths.some((path) => {
		if (!path.endsWith(".js")) return false
		return !(
			path.includes("/.git/") ||
			path.includes("/node_modules/") ||
			path.includes("/lib/") ||
			path.endsWith("/bundle.js")
		)
	})
	if (!relevant) return

	if (configReloadTimer) configReloadTimer.stop()
	configReloadTimer = hs.timer.doAfter(0.5, () => {
		configReloadTimer = null
		hs.reload()
	})
})
configWatcher.start()

// 加载功能模块：单个模块出错只记日志，不影响其它模块和上面的重载能力
features.forEach((dir) => {
	try {
		require("./" + dir + "/init.js")
	} catch (error) {
		console.error("init: 加载 " + dir + "/init.js 失败: " + error)
	}
})

// 启动 hs2 命令行工具的 ipc 服务
try {
	hs.ipc.start()
} catch (error) {
	console.error("init: 启动 IPC 服务失败: " + error)
}

// 配置加载完成提示（对应旧配置的 hs.alert.show("Config loaded")）
hs.ui.alert("Config loaded").duration(1).show()
