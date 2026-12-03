// -----------------------------------------------------------------------
// init.js —— 应用切换快捷键配置 + 绑定（本目录的功能入口）
//   option + 字母            -> 切换 key2App 中对应的应用
//   option + 前缀键 + 第二键 -> 切换 prefixSequences 中配置的应用
//
// 注释掉的 option+d 是示例，需要时取消注释即可。
// -----------------------------------------------------------------------

const appSwitcher = require("./app-switcher.js")
const prefixSequence = require("./prefix-sequence.js")

const mods = ["alt"]

// option + 字母 对应的应用
const key2App = {
	"0": "com.apple.systempreferences",
	"1": "com.apple.ActivityMonitor",
	"2": "com.apple.iBooksX",
	"3": "com.apple.calculator",
	"4": "com.apple.Dictionary",
	"5": "com.apple.Notes",
	"6": "com.apple.finder",
	"7": "com.apple.Preview",
	"9": "com.apple.reminders",
	a: "com.google.android.studio",
	b: "com.google.Chrome",
	c: "xyz.chatboxapp.app",
	// d: "com.alibaba.DingTalkMac",
	e: "com.microsoft.VSCode",
	f: "is.follow",
	i: "com.jetbrains.intellij",
	l: "io.github.clash-verge-rev.clash-verge-rev",
	m: "com.apple.Music",
	n: "com.prect.NavicatPremium15",
	// o: "com.microsoft.onenote.mac", // OneNote 未安装，暂不绑定
	p: "com.jetbrains.pycharm",
	q: "com.tencent.qq",
	r: "com.mrrss.app",
	s: "com.apple.stocks",
	t: "com.tdesktop.Telegram",
	v: "com.colliderli.iina",
	w: "com.tencent.xinWeChat",
	x: "com.apple.dt.Xcode",
	z: "com.googlecode.iterm2",
}

// option + 前缀键 + 第二键 对应的应用
//   { [前缀键]: { [第二键]: bundleID, "*": bundleID } }
//   - 按住 option 按前缀键进入前缀模式，再按第二键触发
//   - "*" 是该前缀下任意未配置键的兜底
//   - 前缀键不要出现在 key2App 里
const prefixSequences = {
	h: {
		h: "com.deepseek.dsh",
		o: "com.huawei.devecostudio.ds",
	},
	// 示例：需要时取消注释
	// d: {
	// 	d: "com.alibaba.DingTalkMac",
	// 	c: "com.apple.Dictionary",
	// 	"*": "com.apple.Dictionary",
	// },
}

// option + 字母 绑定
const appHotkeys = []
Object.entries(key2App).forEach(([key, bundleID]) => {
	appHotkeys.push(hs.hotkey.bind(mods, key, () => appSwitcher.toggle(bundleID)))
})

// 前缀序列绑定（配置切换时整体暂停 appHotkeys，避免同一组合被触发两次）
const prefixBindings = prefixSequence.create({
	sequences: prefixSequences,
	mods,
	onTrigger: (bundleID) => appSwitcher.toggle(bundleID),
	pauseHotkeys: appHotkeys,
})

module.exports = { hotkeys: appHotkeys.concat(prefixBindings.prefixHotkeys) }
