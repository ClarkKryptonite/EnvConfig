# 所有 zsh（登录/交互/非交互 `zsh -c`/脚本）都会先读这里：统一加载轻量核心环境。
[[ -f "$HOME/.zshrc.agent" ]] && source "$HOME/.zshrc.agent"
