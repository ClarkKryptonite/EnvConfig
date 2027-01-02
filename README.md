# Dotfiles

个人核心配置文件仓库，通过软链接方式映射到 `~/`、`~/.config/`、`~/Library/Rime/` 与 `~/Library/Application Support/` 等目录。

## 目录结构

```text
~/.dotfiles/
├── install.sh        # 软链接安装脚本（支持多级路径与目录级冲突备份）
├── zsh/              # .zshrc, .zshrc.agent（无 UI 轻量版）, .zshenv, .p10k.zsh, .zlogin, .inputrc
├── git/              # .gitconfig, .gittemplate
├── editor/           # .vimrc
├── tmux/             # .tmux.conf
├── homebrew/         # Brewfile、install.sh（安装与链接）、sync.sh（导出同步）与 LaunchAgent 配置
└── config/
    ├── nvim/         # Neovim 配置（通过 git subtree 合并完整历史）
    ├── Hammerspoon2/ # Hammerspoon 2 配置（通过 git subtree 合并完整历史）
    ├── idea-vim/     # IdeaVim 配置（通过 git subtree 合并完整历史，同时链接 ~/.ideavimrc）
    ├── yazi/         # Yazi 主题与插件配置
    ├── mise/         # mise/config.toml
    ├── karabiner/    # karabiner/karabiner.json（排除 automatic_backups）
    ├── gh/           # gh/config.yml（排除含凭据的 hosts.yml）
    ├── rime/         # Rime/鼠须管个人配置（default.custom.yaml, squirrel.custom.yaml）
    └── clash-verge/  # Clash Verge Rev 全局扩展脚本（Script.js）与全局扩展配置（Merge.yaml）
```

## 快速使用

预览将要创建的软链接（不修改任何文件）：

```bash
~/.dotfiles/install.sh --dry-run
```

执行安装（遇到已有同名文件或目录时交互式询问：备份 / 覆盖 / 跳过；进行到 Homebrew 部分可交互选择是否安装 Brewfile 及链接同步服务）：

```bash
~/.dotfiles/install.sh
```

如需直接跳过 Homebrew（不安装 `Brewfile` 且不链接 `brew-sync.plist`）：

```bash
~/.dotfiles/install.sh --no-brew
```

## 本地私密与多机差异配置

仓库本身只存放可复用的通用配置，不保存任何 API Key、Token 或单机专属参数：

- **Shell 本地覆盖**：创建 `~/.zshrc.local`，`.zshrc` 末尾会自动加载（可参考 `cp ~/.dotfiles/zsh/.zshrc.local.example ~/.zshrc.local`）。
- **Git 本地覆盖**：创建 `~/.gitconfig.local`，`.gitconfig` 末尾会自动 `[include]`（可参考 `cp ~/.dotfiles/git/.gitconfig.local.example ~/.gitconfig.local`）。
- **GitHub CLI 登录态**：`~/.config/gh/hosts.yml` 不纳入仓库，新机器请执行 `gh auth login`。

## Homebrew 软件同步与恢复

- **独立安装与链接**：可单独运行 `~/.dotfiles/homebrew/install.sh`（支持 `--dry-run`、`--no-bundle`、`--no-link`、`--target <dir>`）。
- **自动同步**：选择链接 `homebrew/com.dotfiles.brew-sync.plist` 至 `~/Library/LaunchAgents/` 后，将监听 Homebrew 目录变更（60 秒防抖），在软件安装/卸载后自动运行 `sync.sh` 更新 `homebrew/Brewfile`。首次安装后可执行以下命令立即启用：
  ```bash
  launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/com.dotfiles.brew-sync.plist"
  ```
- **手动同步**：随时执行 `~/.dotfiles/homebrew/sync.sh` 立即导出最新清单。
- **新机恢复**：
  ```bash
  brew bundle --file="$HOME/.dotfiles/homebrew/Brewfile"
  ```
