# nvim-configuration

基于 lazy.nvim + mason + nvim-treesitter + conform.nvim 的个人 Neovim 配置。

## 环境要求

- Neovim >= 0.11（配置使用 `vim.lsp.config` / `vim.lsp.enable`、`winborder`、原生 `gc` 注释）
- `git`、`make`（编译 telescope-fzf-native、LuaSnip jsregexp）
- `node`（markdown-preview.nvim 构建）
- `tree-sitter` CLI >= 0.25（nvim-treesitter main 分支编译 parser）
- `curl`（kulala.nvim 发送 HTTP 请求，无需 luarocks）
- `fd`、`ripgrep`（telescope 搜索）
- Nerd Font（推荐 Hack Nerd Font Mono，已兼容 JetBrains JediTerm）
- macOS 下 `clipboard=unnamedplus` 直接使用 pbcopy/pbpaste

## 安装

```sh
git clone <this-repo> ~/.config/nvim
nvim
```

首次启动会自动完成：

1. 下载并加载 lazy.nvim；
2. 按 `lua/plugins/*.lua` 同步并按需懒加载插件；
3. nvim-treesitter 安装 `lua/plugins/treesitter.lua` 里列出的 parser；
4. **LSP 与 Formatter 均按需安装**：打开某类文件时，仅自动后台安装该文件类型在 `lua/languages.lua` 中声明且尚未安装的 LSP 和 Formatter（不打开的文件类型不会提前下载）。

首次同步或重构插件清单后建议执行：`:Lazy sync`（安装新插件、清理旧插件并更新 `lazy-lock.json`）、`:Mason`、`:checkhealth`。

## 格式化

统一走 `conform.nvim`，快捷键 `<leader>rc`（Normal 模式下格式化并保存，Visual 模式下格式化选中区域），未开启保存时自动格式化；未配置独立 formatter 的语言（如 `toml`）自动回退到 LSP 格式化（`lsp_format = "fallback"`）。

| 文件类型 | 工具 |
| --- | --- |
| lua | stylua |
| js/ts/jsx/tsx/vue/html/css/scss/less/json/jsonc/json5/yaml | prettier |
| python | black |
| c/cpp | clang-format |
| java | google-java-format（`--aosp`） |
| kotlin | ktlint |
| sh | shfmt |

格式化工具与 LSP 均在 `lua/languages.lua` 中统一维护，打开对应文件时会自动按需安装；如需手动提前批量安装，也可执行：

```vim
:MasonInstall stylua prettier black clang-format google-java-format shfmt ktlint
```

说明：

- Markdown 不跑「去尾空白」，避免删掉行尾两个空格的硬换行。
- svelte 暂未启用（需要额外安装 prettier-plugin-svelte）。
- stylua 同时是 Mason 包，nvim-lspconfig 会把它识别成 LSP；配置里已清空其
  filetypes，避免在 lua buffer 上多起一个 LSP。

## 目录结构

```
init.lua
lua/
  settings/          编辑器选项（含 winborder、treesitter fold）
  mappings/          全局基础键位
  lazy-config/       lazy.nvim 自举入口
  languages.lua      各语言 LSP / Formatter 单一声明表与按文件类型按需安装逻辑
  users/autosave.lua 按 buffer 防抖自动保存
  plugins/
    ui.lua           nightfox、nvim-notify、devicons(JediTerm 补丁)、lualine、barbar、which-key
    editor.lua       nvim-tree、telescope(+fzf)、session-manager、hop、vim-surround、ts-comments
    treesitter.lua   parser 安装与高亮
    lsp.lua          lazydev、mason、mason-lspconfig、JDK 隔离与 LspAttach 键位
    completion.lua   nvim-cmp、LuaSnip、nvim-autopairs 联动
    formatting.lua   conform.nvim
    git.lua          gitsigns、diffview
    markdown.lua     markdown-preview、vim-table-mode、vim-markdown-toc、md-img-paste
    rest.lua         kulala.nvim（.http/.rest 请求客户端）
```

## 常用键位

- `<C-s>` / `<leader>ws` 保存当前文件、`<leader>wa` 保存所有文件
- `<leader>ff` 查找文件、`<leader>fg` 全局搜索、`<leader>fb` buffer、`<leader>fh` 帮助、`<leader>fd` 诊断、`<leader>fk` 快捷键、`<leader>fr` 最近文件
- `<leader>e` 诊断浮窗、`]d`/`[d` 上/下一条诊断
- `gd` 定义/引用（在定义处显示引用）、`K` hover、`<leader>re` 重命名、`<leader>ca` code action
- `<leader>rc` 格式化（Normal 模式同步保存）
- `<leader>rr`/`<leader>ro`/`<leader>rl`/`<leader>rt` 运行 HTTP 请求 / 打开结果 / 重跑 / 切换视图
- `<leader>?` 查看当前 Buffer 快捷键（which-key）
