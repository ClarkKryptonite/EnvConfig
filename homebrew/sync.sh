#!/usr/bin/env bash
set -euo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export HOMEBREW_NO_AUTO_UPDATE=1

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BREWFILE="$DOTFILES_DIR/homebrew/Brewfile"

if ! command -v brew >/dev/null 2>&1; then
  echo "错误: 未找到 brew 命令" >&2
  exit 1
fi

brew bundle dump --force \
  --no-mas --no-vscode --no-go --no-cargo --no-uv --no-krew --no-npm \
  --file="$BREWFILE"

echo "[$(date "+%Y-%m-%d %H:%M:%S")] 已同步 Homebrew 软件清单至: $BREWFILE"
