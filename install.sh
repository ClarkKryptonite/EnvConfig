#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_HOME="${TARGET_HOME:-$HOME}"
DRY_RUN=false
NO_BREW="${NO_BREW:-false}"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR=""

# 显式维护的配置文件/目录映射（仓库相对路径:目标相对路径）
FILES=(
  "zsh/.zshrc:.zshrc"
  "zsh/.zshrc.agent:.zshrc.agent"
  "zsh/.zshenv:.zshenv"
  "zsh/.p10k.zsh:.p10k.zsh"
  "zsh/.zlogin:.zlogin"
  "zsh/.inputrc:.inputrc"
  "git/.gitconfig:.gitconfig"
  "git/.gittemplate:.gittemplate"
  "editor/.vimrc:.vimrc"
  "tmux/.tmux.conf:.tmux.conf"
  "config/nvim:.config/nvim"
  "config/Hammerspoon2:.config/Hammerspoon2"
  "config/idea-vim:.config/idea-vim"
  "config/idea-vim/.ideavimrc:.ideavimrc"
  "config/yazi:.config/yazi"
  "config/mise/config.toml:.config/mise/config.toml"
  "config/karabiner/karabiner.json:.config/karabiner/karabiner.json"
  "config/gh/config.yml:.config/gh/config.yml"
  "config/rime/default.custom.yaml:Library/Rime/default.custom.yaml"
  "config/rime/squirrel.custom.yaml:Library/Rime/squirrel.custom.yaml"
  "config/clash-verge/Script.js:Library/Application Support/io.github.clash-verge-rev.clash-verge-rev/profiles/Script.js"
  "config/clash-verge/Merge.yaml:Library/Application Support/io.github.clash-verge-rev.clash-verge-rev/profiles/Merge.yaml"
)

usage() {
  cat <<EOF
用法: $(basename "$0") [选项]

选项:
  --target <dir>   指定安装目标主目录（默认: \$HOME 或 \$TARGET_HOME）
  --dry-run        仅预览将要执行的操作，不做实际修改
  --no-brew        忽略 Homebrew（不安装 Brewfile 且不链接 brew-sync.plist）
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
    --no-brew)
      NO_BREW=true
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

# 规范化目标目录绝对路径
TARGET_HOME="$(cd "$TARGET_HOME" && pwd)"

echo "Dotfiles 仓库: $DOTFILES_DIR"
echo "目标主目录:    $TARGET_HOME"
if [[ "$DRY_RUN" == true ]]; then
  echo "运行模式:      DRY-RUN（仅预览，不修改文件）"
fi
if [[ "$NO_BREW" == true ]]; then
  echo "Homebrew:      已忽略（--no-brew）"
fi
echo "----------------------------------------"

ensure_backup_dir() {
  if [[ -z "$BACKUP_DIR" ]]; then
    BACKUP_DIR="$TARGET_HOME/.dotfiles_backup/$TIMESTAMP"
  fi
  if [[ "$DRY_RUN" == false ]]; then
    mkdir -p "$BACKUP_DIR"
  fi
}

link_file() {
  local src="$1"
  local dst="$2"
  local parent_dir
  parent_dir="$(dirname "$dst")"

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
}

for entry in "${FILES[@]}"; do
  rel_src="${entry%%:*}"
  rel_dst="${entry#*:}"
  src="$DOTFILES_DIR/$rel_src"
  dst="$TARGET_HOME/$rel_dst"

  if [[ ! -e "$src" ]]; then
    echo "[WARN] 源文件不存在，跳过: $src" >&2
    continue
  fi

  # 已是软链接且指向完全一致 -> 幂等跳过
  if [[ -L "$dst" ]]; then
    current_target="$(readlink "$dst")"
    if [[ "$current_target" == "$src" ]]; then
      echo "[SKIP] ${dst}（已正确链接）"
      continue
    fi
  fi

  # 目标不存在（且不是悬空软链接）-> 直接创建
  if [[ ! -e "$dst" && ! -L "$dst" ]]; then
    link_file "$src" "$dst"
    continue
  fi

  # 存在冲突（普通文件、目录或指向其他目标的软链接）
  if [[ -L "$dst" ]]; then
    conflict_desc="软链接 -> $(readlink "$dst")"
  elif [[ -d "$dst" ]]; then
    conflict_desc="目录"
  else
    conflict_desc="普通文件"
  fi

  if [[ "$DRY_RUN" == true ]]; then
    echo "[CONFLICT][DRY-RUN] ${dst} 已存在（${conflict_desc}），正式运行时将交互询问 [b]备份 / [o]覆盖 / [s]跳过"
    continue
  fi

  echo "[CONFLICT] ${dst} 已存在（${conflict_desc}）"
  while true; do
    printf "  请选择操作 [b]备份并链接 / [o]覆盖 / [s]跳过: "
    if ! IFS= read -r choice; then
      echo ""
      echo "  [SKIP] 未读取到输入，默认跳过 $dst"
      choice="s"
    fi
    case "$choice" in
      b|B)
        ensure_backup_dir
        backup_target="$BACKUP_DIR/$rel_dst"
        mkdir -p "$(dirname "$backup_target")"
        mv "$dst" "$backup_target"
        echo "  [BACKUP] 已备份至 $backup_target"
        link_file "$src" "$dst"
        break
        ;;
      o|O)
        rm -rf "$dst"
        link_file "$src" "$dst"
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
done

echo "----------------------------------------"

BREW_INSTALL_SCRIPT="$DOTFILES_DIR/homebrew/install.sh"
if [[ "$NO_BREW" == true ]]; then
  echo "[SKIP] 已忽略 Homebrew（不安装 Brewfile 且不链接 brew-sync.plist）"
elif [[ ! -f "$BREW_INSTALL_SCRIPT" ]]; then
  echo "[WARN] 未找到 Homebrew 安装脚本，跳过: $BREW_INSTALL_SCRIPT" >&2
elif [[ "$DRY_RUN" == true ]]; then
  echo "[DRY-RUN] Homebrew 步骤：正式运行时将提供以下选项："
  echo "  1) 安装 Brewfile 并链接 brew-sync.plist"
  echo "  2) 安装 Brewfile 但不链接 brew-sync.plist"
  echo "  3) 不安装 Brewfile 但链接 brew-sync.plist"
  echo "  4) 不安装且不链接"
  echo "[DRY-RUN] 预览选项 1（安装并链接）的效果:"
  TIMESTAMP="$TIMESTAMP" bash "$BREW_INSTALL_SCRIPT" --target "$TARGET_HOME" --dry-run
else
  echo "[Homebrew] 请选择 Homebrew 处理方式:"
  echo "  1) 安装并链接（安装 Brewfile 并链接 brew-sync.plist）"
  echo "  2) 安装但不链接（安装 Brewfile，跳过 brew-sync.plist）"
  echo "  3) 不安装但链接（跳过 Brewfile，仅链接 brew-sync.plist）"
  echo "  4) 不安装且不链接（全部跳过）"
  while true; do
    printf "  请输入选项 [1-4]（默认 1）: "
    if ! IFS= read -r brew_choice; then
      echo ""
      echo "  [SKIP] 未读取到输入，默认选择 4（不安装且不链接）"
      brew_choice="4"
    fi
    if [[ -z "$brew_choice" ]]; then
      brew_choice="1"
    fi
    case "$brew_choice" in
      1)
        TIMESTAMP="$TIMESTAMP" bash "$BREW_INSTALL_SCRIPT" --target "$TARGET_HOME"
        break
        ;;
      2)
        TIMESTAMP="$TIMESTAMP" bash "$BREW_INSTALL_SCRIPT" --target "$TARGET_HOME" --no-link
        break
        ;;
      3)
        TIMESTAMP="$TIMESTAMP" bash "$BREW_INSTALL_SCRIPT" --target "$TARGET_HOME" --no-bundle
        break
        ;;
      4)
        echo "  [SKIP] 已跳过 Homebrew 安装与链接"
        break
        ;;
      *)
        echo "  无效选项，请输入 1、2、3 或 4。"
        ;;
    esac
  done
fi

echo "----------------------------------------"

ensure_git_repo() {
  local name="$1"
  local repo="$2"
  local dst="$3"

  if [[ -d "$dst" ]]; then
    echo "[SKIP] ${dst}（${name} 已存在）"
    return 0
  fi

  if [[ "$DRY_RUN" == true ]]; then
    echo "  [DRY-RUN] git clone --depth=1 \"$repo\" \"$dst\""
    return 0
  fi

  if ! command -v git >/dev/null 2>&1; then
    echo "[WARN] 未找到 git 命令，跳过安装 ${name}: $dst" >&2
    return 1
  fi

  mkdir -p "$(dirname "$dst")"
  echo "  [INSTALL] 正在安装 ${name} -> ${dst}"
  if git clone --depth=1 "$repo" "$dst"; then
    echo "  [INSTALLED] ${dst}"
  else
    echo "[WARN] 安装 ${name} 失败: $repo" >&2
    return 1
  fi
}

OMZ_DIR="$TARGET_HOME/.oh-my-zsh"
OMZ_CUSTOM_DIR="$OMZ_DIR/custom"

ensure_git_repo "Oh My Zsh" "https://github.com/ohmyzsh/ohmyzsh.git" "$OMZ_DIR" || true
if [[ -d "$OMZ_DIR" || "$DRY_RUN" == true ]]; then
  ensure_git_repo "Powerlevel10k" "https://github.com/romkatv/powerlevel10k.git" "$OMZ_CUSTOM_DIR/themes/powerlevel10k" || true
  ensure_git_repo "zsh-autosuggestions" "https://github.com/zsh-users/zsh-autosuggestions.git" "$OMZ_CUSTOM_DIR/plugins/zsh-autosuggestions" || true
  ensure_git_repo "zsh-syntax-highlighting" "https://github.com/zsh-users/zsh-syntax-highlighting.git" "$OMZ_CUSTOM_DIR/plugins/zsh-syntax-highlighting" || true
fi

echo "----------------------------------------"

missing_local_hints=()
if [[ ! -f "$TARGET_HOME/.zshrc.local" ]]; then
  missing_local_hints+=("  - 缺少 ${TARGET_HOME}/.zshrc.local（用于本机 API Key、代理、单机 PATH 等）"$'\n'"    可复制模板: cp \"$DOTFILES_DIR/zsh/.zshrc.local.example\" \"$TARGET_HOME/.zshrc.local\"")
fi
if [[ ! -f "$TARGET_HOME/.gitconfig.local" ]]; then
  missing_local_hints+=("  - 缺少 ${TARGET_HOME}/.gitconfig.local（用于单机/公司 Git 身份或代理覆盖）"$'\n'"    可复制模板: cp \"$DOTFILES_DIR/git/.gitconfig.local.example\" \"$TARGET_HOME/.gitconfig.local\"")
fi
if [[ ! -f "$TARGET_HOME/.config/gh/hosts.yml" ]]; then
  missing_local_hints+=("  - 缺少 ${TARGET_HOME}/.config/gh/hosts.yml（GitHub CLI 登录态未同步）"$'\n'"    请按需执行: gh auth login")
fi

if [[ ${#missing_local_hints[@]} -gt 0 ]]; then
  echo "[提示] 检测到以下本机私密/差异配置尚未设置（按需配置，不纳入 Git）："
  for hint in "${missing_local_hints[@]}"; do
    echo "$hint"
  done
  echo "----------------------------------------"
fi

echo "完成。"
