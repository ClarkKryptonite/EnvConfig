# 所有 zsh（登录/交互/非交互 `zsh -c`/脚本）都会先读这里：代理变量放这里才全局生效。
# 只有 Clash 混合端口 7890 可达时才导出；Clash 没启动就跳过，避免命令全部卡超时。
if zmodload zsh/net/tcp 2>/dev/null && ztcp 127.0.0.1 7890 2>/dev/null; then
    ztcp -c $REPLY 2>/dev/null
    export http_proxy="http://127.0.0.1:7890"
    export https_proxy="http://127.0.0.1:7890"
    export all_proxy="http://127.0.0.1:7890"
    export HTTP_PROXY="$http_proxy" HTTPS_PROXY="$https_proxy" ALL_PROXY="$all_proxy"
    export no_proxy="localhost,127.0.0.1,::1,*.local,192.168.0.0/16,10.0.0.0/8,169.254.0.0/16"
    export NO_PROXY="$no_proxy"
fi
