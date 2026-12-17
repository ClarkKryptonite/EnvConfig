#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_HOME="${TARGET_HOME:-$HOME}"
DRY_RUN=false
DO_BUNDLE=true
DO_LINK=true
TIMESTAMP="${TIMESTAMP:-$(date +%Y%m%d-%H%M%S)}"
BACKUP_DIR=""

BREWFILE="$DOTFILES_DIR/homebrew/Brewfile"
PLIST_REL_SRC="homebrew/com.dotfiles.brew-sync.plist"
PLIST_REL_DST="Library/LaunchAgents/com.dotfiles.brew-sync.plist"

usage() {
  cat <<EOF
用法: $(basename "$0") [选项]

选项:
  --target <dir>   指定安装目标主目录（默认: \$HOME 或 \$TARGET_HOME）
  --dry-run        仅预览将要执行的操作，不做实际修改
  --no-bundle      不执行 brew bundle 安装 Brewfile
  --no-link        不软链接 com.dotfiles.brew-sync.plist
  -h, --help       显示此帮助信息
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target)
      if [[ $# -lt 2 ]]; then
        echo "错误: --target 需要提供一个目录路径" >&2
        exit 1
      fi
      TARGET_HOME="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --no-bundle)
      DO_BUNDLE=false
      shift
      ;;
    --no-link)
      DO_LINK=false
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "错误: 未知参数 $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ ! -d "$TARGET_HOME" ]]; then
  echo "错误: 目标目录不存在: $TARGET_HOME" >&2
  exit 1
fi

TARGET_HOME="$(cd "$TARGET_HOME" && pwd)"

ensure_backup_dir() {
  if [[ -z "$BACKUP_DIR" ]]; then
    BACKUP_DIR="$TARGET_HOME/.dotfiles_backup/$TIMESTAMP"
  fi
  if [[ "$DRY_RUN" == false ]]; then
    mkdir -p "$BACKUP_DIR"
  fi
}

link_plist() {
  local src="$DOTFILES_DIR/$PLIST_REL_SRC"
  local dst="$TARGET_HOME/$PLIST_REL_DST"
  local parent_dir
  parent_dir="$(dirname "$dst")"

  if [[ ! -e "$src" ]]; then
    echo "[WARN] 源文件不存在，跳过: $src" >&2
    return 0
  fi

  if [[ -L "$dst" ]]; then
    local current_target
    current_target="$(readlink "$dst")"
    if [[ "$current_target" == "$src" ]]; then
      echo "[SKIP] ${dst}（已正确链接）"
      return 0
    fi
  fi

  if [[ ! -e "$dst" && ! -L "$dst" ]]; then
    if [[ "$DRY_RUN" == true ]]; then
      if [[ ! -d "$parent_dir" ]]; then
        echo "  [DRY-RUN] mkdir -p \"$parent_dir\""
      fi
      echo "  [DRY-RUN] ln -s \"$src\" \"$dst\""
    else
      mkdir -p "$parent_dir"
      ln -s "$src" "$dst"
      echo "  [LINKED] $dst -> $src"
    fi
    return 0
  fi

  local conflict_desc
  if [[ -L "$dst" ]]; then
    conflict_desc="软链接 -> $(readlink "$dst")"
  elif [[ -d "$dst" ]]; then
    conflict_desc="目录"
  else
    conflict_desc="普通文件"
  fi

  if [[ "$DRY_RUN" == true ]]; then
    echo "[CONFLICT][DRY-RUN] ${dst} 已存在（${conflict_desc}），正式运行时将交互询问 [b]备份 / [o]覆盖 / [s]跳过"
    return 0
  fi

  echo "[CONFLICT] ${dst} 已存在（${conflict_desc}）"
  while true; do
    printf "  请选择操作 [b]备份并链接 / [o]覆盖 / [s]跳过: "
    local choice=""
    if ! IFS= read -r choice; then
      echo ""
      echo "  [SKIP] 未读取到输入，默认跳过 $dst"
      choice="s"
    fi
    case "$choice" in
      b|B)
        ensure_backup_dir
        local backup_target="$BACKUP_DIR/$PLIST_REL_DST"
        mkdir -p "$(dirname "$backup_target")"
        mv "$dst" "$backup_target"
        echo "  [BACKUP] 已备份至 $backup_target"
        mkdir -p "$parent_dir"
        ln -s "$src" "$dst"
        echo "  [LINKED] $dst -> $src"
        break
        ;;
      o|O)
        rm -rf "$dst"
        mkdir -p "$parent_dir"
        ln -s "$src" "$dst"
        echo "  [LINKED] $dst -> $src"
        break
        ;;
      s|S)
        echo "  [SKIP] 保留原文件 $dst"
        break
        ;;
      *)
        echo "  无效选项，请输入 b、o 或 s。"
        ;;
    esac
  done
}

install_brewfile() {
  if [[ ! -f "$BREWFILE" ]]; then
    echo "[WARN] Brewfile 不存在，跳过安装: $BREWFILE" >&2
    return 0
  fi

  if [[ "$DRY_RUN" == true ]]; then
    echo "  [DRY-RUN] brew bundle --file=\"$BREWFILE\""
    return 0
  fi

  if ! command -v brew >/dev/null 2>&1; then
    echo "[ERROR] 未找到 brew 命令，无法安装 Brewfile" >&2
    return 1
  fi

  echo "[BREW] 正在通过 Brewfile 安装软件: $BREWFILE"
  brew bundle --file="$BREWFILE"
}

if [[ "$DO_LINK" == true ]]; then
  link_plist
else
  echo "[SKIP] 已跳过 LaunchAgent 软链接: $PLIST_REL_DST"
fi

if [[ "$DO_BUNDLE" == true ]]; then
  install_brewfile
else
  echo "[SKIP] 已跳过 Brewfile 安装: $BREWFILE"
fi
