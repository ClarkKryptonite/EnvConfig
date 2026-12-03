// -----------------------------------------------------------------------
// hint.js —— 提示窗口的文本排版
//
// hs2 的 hs.ui.alert 多行文本是逐行居中的，要看起来左对齐，只能把每行补到
// 同样的渲染宽度。这里用等宽字体 Menlo，行尾补不可见的盲文空白 U+2800。
//
// 注意：文字末尾的普通空格 / NBSP 会被渲染器当空白裁掉，不占宽度；U+2800
// 不算空白，会真的占位，所以拿它当填充字符。但它在 Menlo 里回退到别的
// 字体渲染，字宽比 Menlo 字符宽约 15%，所以填充个数要按比例打折，
// 否则居中后各行左边缘反而会错开。
// -----------------------------------------------------------------------

// 不可见的填充字符：盲文空白符，渲染为空白但占一个字形位
const BLANK = "\u2800"

// U+2800 的实际字宽 / Menlo 普通字符字宽（实测约 1.15，取倒数用于补齐行）
const BLANK_RATIO = 1 / 1.15

// Menlo 是 macOS 自带的等宽字体；万一取不到就退回系统正文字体（此时对齐会失效）
const HINT_FONT = HSFont.custom("Menlo", 13) || HSFont.body()

function formatHint(lines) {
	const width = Math.max(0, ...lines.map((line) => line.length))
	return lines
		.map((line) => line + BLANK.repeat(Math.round((width - line.length) * BLANK_RATIO)))
		.join("\n")
}

// 把一行内容在等宽行宽 width 内居中：左侧用普通空格（宽度精确 1 字符），
// 右侧的剩余部分交给 formatHint 用 U+2800 补齐，这样整行仍与其它行等宽。
function centerLine(line, width) {
	const gap = width - line.length
	if (gap <= 0) return line
	return " ".repeat(Math.floor(gap / 2)) + line
}

module.exports = { BLANK_RATIO, HINT_FONT, centerLine, formatHint }
