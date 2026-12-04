# nvim-configuration

基于 lazy.nvim + mason + nvim-treesitter 的个人 Neovim 配置。

## 环境要求

- Neovim >= 0.11（配置使用 `vim.lsp.config` / `vim.lsp.enable`）
- `git`、`make`（编译 telescope-fzf-native、LuaSnip jsregexp）
- `node`（markdown-preview.nvim 构建）
- `tree-sitter` CLI >= 0.25（nvim-treesitter main 分支编译 parser）
- `luarocks`（luarocks.nvim 为 rest.nvim 安装 rocks）
- `fd`、`ripgrep`（telescope 搜索）
- Nerd Font（推荐 Hack Nerd Font Mono）
- macOS 下 `clipboard=unnamedplus` 直接使用 pbcopy/pbpaste

## 安装

```sh
git clone <this-repo> ~/.config/nvim
nvim
```

首次启动会自动完成：

1. 下载并加载 lazy.nvim；
2. 按 `lazy-lock.json`（已纳入版本控制）安装锁定版本的插件；
3. mason-lspconfig 按 `ensure_installed` 自动安装 LSP server（headless 模式不会安装）；
4. nvim-treesitter 安装 `lua/treesitter-config/init.lua` 里列出的 parser。

检查：`:Lazy`、`:Mason`、`:checkhealth`。

## 格式化

统一走 formatter.nvim，快捷键 `<leader>rc`（`:FormatWrite`），没有开启保存时自动格式化。

| 文件类型 | 工具 |
| --- | --- |
| lua | stylua |
| js/ts/jsx/tsx/vue/html/css/scss/less/json/jsonc/json5/yaml | prettier |
| python | black |
| c/cpp | clang-format |
| java | google-java-format |
| kotlin | ktlint |
| sh | shfmt |

格式化工具不会自动安装，按需执行：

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
  settings/          编辑器选项
  mappings/          全局键位
  lazy-config/       插件清单（lazy.nvim 自举）
  lsp-config/        mason、mason-lspconfig、cmp、formatter
  treesitter-config/ parser 安装与高亮
  telescope-config/  telescope 配置与 fzf 扩展
  nvim-tree-config/  文件树
  git-config/        gitsigns、diffview
  markdown-config/   markdown 预览、table-mode、md-img-paste
  session-manager-config/
  hop-config/        hop 跳转
  rest-config/       rest.nvim
  users/autosave.lua 自动保存
```

## 常用键位

- `<leader>ff` 查找文件、`<leader>fg` 全局搜索、`<leader>fb` buffer、`<leader>fh` 帮助
- `<leader>e` 诊断浮窗、`]d`/`[d` 上/下一条诊断
- `gd` 定义、`gR` 引用、`K` hover、`<leader>re` 重命名、`<leader>ca` code action
- `<leader>rc` 格式化
- `<leader>rr`/`<leader>ro`/`<leader>rl` 运行 HTTP 请求 / 打开结果 / 重跑
