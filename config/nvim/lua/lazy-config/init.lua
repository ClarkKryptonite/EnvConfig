local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
	vim.fn.system({
		"git",
		"clone",
		"--filter=blob:none",
		"https://github.com/folke/lazy.nvim.git",
		"--branch=stable", -- latest stable release
		lazypath,
	})
end
vim.opt.rtp:prepend(lazypath)

return require("lazy").setup({
	"EdenEast/nightfox.nvim",
	"nvim-tree/nvim-tree.lua", -- file explorer（旧组织名 kyazdani42 已迁移）
	"rcarriga/nvim-notify",
	{
		"nvim-tree/nvim-web-devicons",
		-- JetBrains 的 JediTerm 不渲染平面 15 的图标码位，见 lua/devicons-config/init.lua
		config = function()
			require("devicons-config")
		end,
	},
	-- a statusline sritten in lua
	{
		"nvim-lualine/lualine.nvim",
		dependencies = { "nvim-tree/nvim-web-devicons" },
	},
	{
		"romgrk/barbar.nvim", -- tabs for neovim
		-- 必须在插件被 source 之前设置，否则 barbar 的 plugin/barbar.lua 已经用默认值 setup 过一次
		init = function()
			vim.g.barbar_auto_setup = false
		end,
	},
	{
		"nvim-treesitter/nvim-treesitter",
		lazy = false,
		build = ":TSUpdate",
		branch = "main",
	},
	-- "nvim-treesitter/nvim-treesitter-refactor",
	{
		"nvim-telescope/telescope.nvim",
		version = "*",
		dependencies = {
			"nvim-lua/plenary.nvim",
			-- optional but recommended
			{ "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
		},
	},
	"windwp/nvim-autopairs",
	-- 注意：impatient.nvim 自 Neovim 0.9 起已不需要（README 明确写了用 vim.loader.enable()），
	-- 已在 init.lua 里改用内置的 vim.loader。
	{
		"Shatur/neovim-session-manager", -- Manage sessions like folders in VSCode
		dependencies = { "nvim-lua/plenary.nvim" }, -- session-manager 直接 require("plenary.path")
	},

	-- rest client, like postman, paw
	{
		"vhyrro/luarocks.nvim",
		priority = 1000,
		config = true,
		opts = {
			rocks = { "lua-curl", "nvim-nio", "mimetypes", "xml2lua" },
		},
	},
	{
		"rest-nvim/rest.nvim",
		dependencies = {
			-- http parser 已经在 treesitter-config 的 install 列表里，这里不用再塞 opts
			-- （opts 是 spec 字段，写在 dependencies 列表里只会被 lazy 忽略）。
			"nvim-treesitter/nvim-treesitter",
			"j-hui/fidget.nvim",
		},
	}, -- rest client

	-- managing & installing lsp servers, linter & formatters
	{
		"mason-org/mason-lspconfig.nvim", --> mason-lspconfig bridges mason.nvim with the lspconfig plugin - making it easier to use both plugins together.
		-- 注意：不要在这里写 opts，否则 lazy 会先 setup 一次，lsp-config/mason-lspconfig.lua 里又 setup 一次。
		dependencies = {
			{ "mason-org/mason.nvim", opts = {} }, -- Companion plugin for lsp-config, allows us to seamlesly install language servers
			"neovim/nvim-lspconfig", -- Collection of configurations for built-in LSP client
		},
	},

	-- formatters
	"mhartington/formatter.nvim",

	-- formatting & linting
	-- {
	--     "jay-babu/mason-null-ls.nvim",
	--     event = { "BufReadPre", "BufNewFile" },
	--     dependencies = {
	--         "williamboman/mason.nvim",
	--         "nvimtools/none-ls.nvim",
	--     },
	-- },

	-- autocompletion
	"hrsh7th/nvim-cmp",
	"hrsh7th/cmp-buffer",
	"hrsh7th/cmp-path",
	"hrsh7th/cmp-nvim-lsp", -- LSP source for nvim-cmp

	-- snippet
	"saadparwaiz1/cmp_luasnip", -- Snippets source for nvim-cmp
	{
		"L3MON4D3/LuaSnip",
		-- follow latest release.
		version = "v2.*", -- Replace <CurrentMajor> by the latest released major (first number of latest release)
		-- install jsregexp (optional!).
		build = "make install_jsregexp",
		dependencies = { "rafamadriz/friendly-snippets" },
	},
	"onsails/lspkind-nvim", -- vscode-like pictograms for neovim lsp completion items

	-- tpope's plugins that should be part of vim
	"tpope/vim-surround",
	"tpope/vim-repeat",
	"tpope/vim-commentary",

	-- markdown
	{
		"iamcco/markdown-preview.nvim",
		build = function()
			vim.fn["mkdp#util#install"]()
		end,
	},
	"dhruvasagar/vim-table-mode",
	"mzlogin/vim-markdown-toc",
	"ferrine/md-img-paste.vim",

	-- git
	"lewis6991/gitsigns.nvim",
	"sindrets/diffview.nvim",

	-- nvim motions on speed
	{
		"smoka7/hop.nvim",
		version = "*",
		opts = {
			keys = "etovxqpdygfblzhckisuran",
		},
	},
})
