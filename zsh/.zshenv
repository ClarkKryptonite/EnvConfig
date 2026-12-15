# 非交互 zsh（`zsh -c`/脚本/Agent）在这里直接加载轻量核心环境；
# 交互式 zsh 延迟到 ~/.zshrc 末尾（Powerlevel10k Instant Prompt 之后）加载，避免阻塞首帧提示符渲染。
if [[ ! -o interactive && -f "$HOME/.zshrc.agent" ]]; then
  source "$HOME/.zshrc.agent"
fi
