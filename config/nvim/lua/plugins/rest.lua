return {
	-- 替代 luarocks.nvim + rest.nvim + fidget.nvim：零 luarocks 依赖，直接调用系统 curl
	{
		"mistweaverco/kulala.nvim",
		ft = { "http", "rest" },
		keys = {
			{
				"<leader>rr",
				function()
					require("kulala").run()
				end,
				ft = { "http", "rest" },
				desc = "HTTP: 运行当前请求",
			},
			{
				"<leader>ro",
				function()
					require("kulala").open()
				end,
				ft = { "http", "rest" },
				desc = "HTTP: 打开结果面板",
			},
			{
				"<leader>rl",
				function()
					require("kulala").replay()
				end,
				ft = { "http", "rest" },
				desc = "HTTP: 重跑上一个请求",
			},
			{
				"<leader>rt",
				function()
					require("kulala").toggle_view()
				end,
				ft = { "http", "rest" },
				desc = "HTTP: 切换 Header / Body 视图",
			},
		},
		opts = {},
	},
}
