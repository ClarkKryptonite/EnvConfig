-- telescope 未显式 setup 时用的是默认配置，这里补上 setup 以便加载扩展。
require("telescope").setup({})

-- fzf 扩展是原生 C 实现，telescope-fzf-native.nvim 需要在启动后显式加载才会生效。
-- 用 pcall：make 失败（没装 make 或编译报错）时不影响 telescope 本身。
pcall(require("telescope").load_extension, "fzf")
