# test load module time start
# zmodload zsh/zprof

# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# If you come from bash you might have to change your $PATH.
# export PATH=$HOME/bin:/usr/local/bin:$PATH

# Path to your oh-my-zsh installation.
export ZSH=$HOME/.oh-my-zsh

# Set name of the theme to load --- if set to "random", it will
# load a random theme each time oh-my-zsh is loaded, in which case,
# to know which specific one was loaded, run: echo $RANDOM_THEME
# See https://github.com/robbyrussell/oh-my-zsh/wiki/Themes
ZSH_THEME="powerlevel10k/powerlevel10k"

# Set list of themes to pick from when loading at random
# Setting this variable when ZSH_THEME=random will cause zsh to load
# a theme from this variable instead of looking in ~/.oh-my-zsh/themes/
# If set to an empty array, this variable will have no effect.
# ZSH_THEME_RANDOM_CANDIDATES=( "robbyrussell" "agnoster" )

# Uncomment the following line to use case-sensitive completion.
# CASE_SENSITIVE="true"

# Uncomment the following line to use hyphen-insensitive completion.
# Case-sensitive completion must be off. _ and - will be interchangeable.
# HYPHEN_INSENSITIVE="true"

# Uncomment the following line to disable bi-weekly auto-update checks.
# DISABLE_AUTO_UPDATE="true"

# Uncomment the following line to automatically update without prompting.
# DISABLE_UPDATE_PROMPT="true"

# Uncomment the following line to change how often to auto-update (in days).
# export UPDATE_ZSH_DAYS=13

# Uncomment the following line if pasting URLs and other text is messed up.
# DISABLE_MAGIC_FUNCTIONS=true

# Uncomment the following line to disable colors in ls.
# DISABLE_LS_COLORS="true"

# Uncomment the following line to disable auto-setting terminal title.
# DISABLE_AUTO_TITLE="true"

# Uncomment the following line to enable command auto-correction.
# ENABLE_CORRECTION="true"

# Uncomment the following line to display red dots whilst waiting for completion.
# COMPLETION_WAITING_DOTS="true"

# Uncomment the following line if you want to disable marking untracked files
# under VCS as dirty. This makes repository status check for large repositories
# much, much faster.
# DISABLE_UNTRACKED_FILES_DIRTY="true"

# Uncomment the following line if you want to change the command execution time
# stamp shown in the history command output.
# You can set one of the optional three formats:
# "mm/dd/yyyy"|"dd.mm.yyyy"|"yyyy-mm-dd"
# or set a custom format using the strftime function format specifications,
# see 'man strftime' for details.
HIST_STAMPS="yyyy-mm-dd"

# Would you like to use another custom folder than $ZSH/custom?
# ZSH_CUSTOM=/path/to/new-custom-folder

# Which plugins would you like to load?
# Standard plugins can be found in ~/.oh-my-zsh/plugins/*
# Custom plugins may be added to ~/.oh-my-zsh/custom/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
plugins=(git z zsh-autosuggestions zsh-syntax-highlighting web-search)

source $ZSH/oh-my-zsh.sh

# User configuration

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
# if [[ -n $SSH_CONNECTION ]]; then
#   export EDITOR='vim'
# else
#   export EDITOR='mvim'
# fi

# Compilation flags
# export ARCHFLAGS="-arch x86_64"

# Set personal aliases, overriding those provided by oh-my-zsh libs,
# plugins, and themes. Aliases can be placed here, though oh-my-zsh
# users are encouraged to define aliases within the ZSH_CUSTOM folder.
# For a full list of active aliases, run `alias`.
#
# Example aliases
# alias zshconfig="mate ~/.zshrc"
# alias ohmyzsh="mate ~/.oh-my-zsh"

export ANDROID_HOME=$HOME/Library/Android/sdk
export HOMEBREW_REPOSITORY="/opt/homebrew"
export HOMEBREW_REPOSITORY_OPT="$HOMEBREW_REPOSITORY/opt"
export HARMONY_TOOL=/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains
export NDK_ROOT=$ANDROID_HOME/ndk/27.0.12077973

# PATH 只做 prepend；重复项由文件末尾的 path=(${(u)path}) 统一去掉，
# 这样从已有终端再开子 shell（tmux/ssh/IDE）不会越叠越长。
export PATH="${ANDROID_HOME}/cmdline-tools/bin:${ANDROID_HOME}/platform-tools:${ANDROID_HOME}/build-tools/36.0.0:$PATH"
export PATH="$HOMEBREW_REPOSITORY/bin:$HOMEBREW_REPOSITORY/sbin:$PATH"
export PATH="$HOMEBREW_REPOSITORY_OPT/sqlite/bin:$PATH"
export PATH="$HOMEBREW_REPOSITORY_OPT/openssl/bin:$PATH"
export PATH="$HOMEBREW_REPOSITORY_OPT/maven/bin:$PATH"
export PATH="$HOMEBREW_REPOSITORY_OPT/icu4c/bin:$PATH"
export PATH="$HOMEBREW_REPOSITORY_OPT/icu4c/sbin:$PATH"
export PATH="$HOMEBREW_REPOSITORY_OPT/ruby/bin:$PATH"
export PATH="$HOME/.cargo/bin:$PATH"
# NDK 根目录本身没有可执行文件，要用的是 toolchain 里的 clang 包装器
export PATH="$NDK_ROOT/toolchains/llvm/prebuilt/darwin-x86_64/bin:$PATH"
export PATH="$HARMONY_TOOL:$PATH"
# 编译参数不再全局导出：全局 -I/-L 会污染所有源码编译，Rosetta/x86_64 下
# 还会因为链到 arm64 的 zlib 失败。需要时临时开：
#   export LDFLAGS="-L$HOMEBREW_REPOSITORY_OPT/zlib/lib"
#   export CPPFLAGS="-I$HOMEBREW_REPOSITORY_OPT/zlib/include"
#   export PKG_CONFIG_PATH="$HOMEBREW_REPOSITORY_OPT/zlib/lib/pkgconfig"

# CocoaPods 和 Ruby 环境需要 UTF-8 编码支持, 运行CMP项目
export LANG=en_US.UTF-8

##pyenv init
#export PYENV_ROOT="$HOME/.pyenv"
#command -v pyenv >/dev/null || export PATH="$PYENV_ROOT/bin:$PATH"
#eval "$(pyenv init -)"
##pyenv end

#终端走代理（no_proxy 大小写都设：curl 读小写，很多工具读大写）
export no_proxy="localhost,127.0.0.1,::1,*.local,192.168.0.0/16,10.0.0.0/8,169.254.0.0/16"
export NO_PROXY="$no_proxy"

# 代理开关函数（大小写都设：curl 读小写，部分工具读大写）
proxy_on() {
    if ! command nc -z -G 1 127.0.0.1 7890 2>/dev/null; then
        echo "proxy 127.0.0.1:7890 not reachable, skipped"
        return 1
    fi
    export http_proxy="http://127.0.0.1:7890"
    export https_proxy="http://127.0.0.1:7890"
    export all_proxy="http://127.0.0.1:7890"
    export HTTP_PROXY="$http_proxy" HTTPS_PROXY="$https_proxy" ALL_PROXY="$all_proxy"
    echo "Terminal Proxy: ON"
}
# 新终端自动开代理：先探测 7890，Clash 没启动则跳过，不会拖慢 brew/git/npm
proxy_on >/dev/null 2>&1

proxy_off() {
    unset http_proxy https_proxy all_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY
    echo "Terminal Proxy: OFF"
}

alias https='http --default-scheme=https'
#自定义脚本
# cp 只加 -v；不要用 rsync 代替 cp：-n/-i/-f/-R 语义不同，且「同大小+同 mtime」会被静默跳过
alias cp='cp -v'
#drangrous command alias
alias mkdir='mkdir -v'
alias mv='mv -v'
alias rm='rm -v'
alias ln='ln -v'

# mise activate
command -v mise >/dev/null && eval "$(mise activate zsh)"

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
# 必须放在 source ~/.p10k.zsh 之后：p10k 配置顶部会 unset DEFAULT_USER
DEFAULT_USER="$USER"
# alias vi,vim to nvim
PATH_NVIM='/opt/homebrew/bin/nvim'
alias v=$PATH_NVIM
alias vi=$PATH_NVIM
alias vim=$PATH_NVIM

# yazi shell wrapper
# https://yazi-rs.github.io/docs/quick-start#shell-wrapper
function y() {
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
	command yazi "$@" --cwd-file="$tmp"
	IFS= read -r -d '' cwd < "$tmp"
	[ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd"
	command rm -f -- "$tmp"
}

# fuck oh-my-zsh rewrite diff at ~/.oh-my-zsh/lib/theme-and-appearance.zsh
unfunction diff 2>/dev/null

# 去重 PATH（子 shell 嵌套 / 重复 source 时不再无限叠加）
typeset -U path
path=(${(u)path})

# Load local machine-specific / private settings (not tracked by git)
[ -f ~/.zshrc.local ] && source ~/.zshrc.local

# *** test load module time end ***
# zprof
# --- test load module time end ---
