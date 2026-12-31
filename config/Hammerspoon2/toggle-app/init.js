// -----------------------------------------------------------------------
// init.js —— 应用切换快捷键配置 + 绑定（本目录的功能入口）
//   option + 字母            -> 切换 key2App 中对应的应用
//   option + 前缀键 + 第二键 -> 切换 prefixSequences 中配置的应用
//
// 同一个键同时出现在 key2App 和 prefixSequences 里时，不触发任何应用，
// 而是弹出冲突提示（见 conflict.js）。
//
// 注释掉的 option+d 是示例，需要时取消注释即可。
// -----------------------------------------------------------------------

const appSwitcher = require("./app-switcher.js");
const conflict = require("./conflict.js");
const prefixSequence = require("./prefix-sequence.js");

const mods = ["alt"];

// option + 字母 对应的应用
const key2App = {
  0: "com.apple.systempreferences",
  1: "com.apple.ActivityMonitor",
  2: "com.apple.iBooksX",
  3: "com.apple.calculator",
  4: "com.apple.Dictionary",
  5: "com.apple.Notes",
  6: "com.apple.finder",
  7: "com.apple.Preview",
  8: "com.apple.ScreenContinuity",
  9: "com.apple.reminders",
  // a for prefix key
  b: "com.google.Chrome",
  // c for prefix key
  // d: "com.alibaba.DingTalkMac",
  e: "com.microsoft.VSCode",
  f: "is.follow",
  // i for prefix key
  l: "io.github.clash-verge-rev.clash-verge-rev",
  m: "com.apple.Music",
  n: "com.prect.NavicatPremium15",
  // o: "com.microsoft.onenote.mac", // OneNote 未安装，暂不绑定
  q: "com.tencent.qq",
  r: "com.mrrss.app",
  s: "com.apple.stocks",
  t: "com.tdesktop.Telegram",
  v: "com.colliderli.iina",
  w: "com.tencent.xinWeChat",
  z: "com.googlecode.iterm2",
};

// option + 前缀键 + 第二键 对应的应用
//   { [前缀键]: { [第二键]: bundleID, "*": bundleID } }
//   - 按住 option 按前缀键进入前缀模式，再按第二键触发
//   - "*" 是该前缀下任意未配置键的兜底
//   - 前缀键不要出现在 key2App 里；同时出现时该键改为显示冲突提示
const prefixSequences = {
  // system software
  // agent - related
  a: {
    a: "com.google.antigravity",
    g: "com.google.GeminiMacOS",
    d: "com.deepseek.dsh",
    m: "com.yetone.magpie",
    w: "com.tencent.workbuddy.mac",
  },
  // c: {
  //   c: "com.ccswitch.desktop",
  // },
  // ide
  i: {
    a: "com.google.android.studio",
    c: "com.jetbrains.CLion",
    i: "com.jetbrains.intellij",
    o: "com.huawei.devecostudio.ds",
    p: "com.jetbrains.pycharm",
    t: "com.jetbrains.toolbox",
    x: "com.apple.dt.Xcode",
  },
  // m: {
  //   s: "com.apple.Safari",
  // },
  // 示例：需要时取消注释
  // d: {
  // 	d: "com.alibaba.DingTalkMac",
  // 	c: "com.apple.Dictionary",
  // 	"*": "com.apple.Dictionary",
  // },
};

// 检测冲突并完成绑定。
// config 单独作为参数，方便隔离环境里用合成配置测试冲突分支。
function createBindings(config) {
  const key2App = config.key2App;
  const prefixSequences = config.prefixSequences;
  const conflicts = conflict.detect(key2App, prefixSequences);
  const conflictByKey = new Map(
    conflicts.map((info) => [String(info.key).toLowerCase(), info]),
  );

  conflicts.forEach((info) => {
    console.warn(
      "toggle-app: option+" +
        String(info.key).toUpperCase() +
        " 冲突：单键 " +
        info.bundleID +
        "，前缀 " +
        Object.keys(info.entries).join(",") +
        "；已改为显示冲突提示",
    );
  });

  // option + 字母 绑定
  // 冲突键：按下显示冲突提示，松开消失；不切换应用
  const appHotkeys = [];
  const appCallbacks = [];
  Object.entries(key2App).forEach(([key, bundleID]) => {
    const info = conflictByKey.get(String(key).toLowerCase());
    if (info) {
      const onPressed = () => conflict.show(info);
      const onReleased = () => conflict.close();
      appCallbacks.push(onPressed, onReleased);
      appHotkeys.push(hs.hotkey.bind(mods, key, onPressed, onReleased));
      return;
    }
    const onPressed = () => appSwitcher.toggle(bundleID);
    appCallbacks.push(onPressed);
    appHotkeys.push(hs.hotkey.bind(mods, key, onPressed));
  });

  // 冲突键不再注册前缀序列，否则按 option+前缀键 会进入前缀模式，
  // 看不到冲突提示。
  const activePrefixSequences = {};
  Object.keys(prefixSequences).forEach((key) => {
    if (!conflictByKey.has(String(key).toLowerCase())) {
      activePrefixSequences[key] = prefixSequences[key];
    }
  });

  // 前缀序列绑定（配置切换时整体暂停 appHotkeys，避免同一组合被触发两次）
  const prefixBindings = prefixSequence.create({
    sequences: activePrefixSequences,
    mods,
    onTrigger: (bundleID) => appSwitcher.toggle(bundleID),
    pauseHotkeys: appHotkeys,
  });

  return {
    conflicts,
    hotkeys: appHotkeys.concat(prefixBindings.prefixHotkeys),
    callbacks: appCallbacks.concat(prefixBindings.prefixCallbacks),
  };
}

const bindings = createBindings({ key2App, prefixSequences });

// 强引用常驻热键及回调，避免 Hammerspoon 2 的 JSManagedValue 被 JSCore GC 回收
globalThis.__hsRefs = globalThis.__hsRefs || [];
globalThis.__hsRefs.push(...bindings.hotkeys, ...bindings.callbacks);

module.exports = {
  conflicts: bindings.conflicts,
  createBindings,
  hotkeys: bindings.hotkeys,
  callbacks: bindings.callbacks,
};
