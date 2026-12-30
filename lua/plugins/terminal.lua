return {
	{
		"akinsho/toggleterm.nvim",
		version = "*",
		config = function()
			-- Windows 优先使用 PowerShell 7（pwsh），找不到时回退到 cmd。
			-- ToggleTerm 会读取 vim.o.shell 来构造终端命令，因此这里需要
			-- 同步设置 Neovim 的 shell 选项，而不只是传给 ToggleTerm。
			local shell = vim.o.shell
			if vim.fn.has("win32") == 1 then
				if vim.fn.executable("pwsh") == 1 then
					shell = "pwsh"
					vim.o.shell = "pwsh"
					vim.o.shellcmdflag = "-NoLogo -NoProfile -ExecutionPolicy RemoteSigned -Command "
						.. "[Console]::InputEncoding=[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new();"
						.. "$PSDefaultParameterValues['Out-File:Encoding']='utf8';"
						.. "$PSStyle.OutputRendering = 'PlainText';"
					vim.o.shellpipe = "> %s 2>&1"
					vim.o.shellquote = ""
					vim.o.shellxquote = ""
					vim.o.shelltemp = false
					vim.env.__SuppressAnsiEscapeSequences = "1"
				else
					shell = "cmd.exe"
					vim.o.shell = "cmd.exe"
					vim.o.shellcmdflag = "/s /c"
					vim.o.shellquote = ""
					vim.o.shellxquote = '"'
					vim.o.shelltemp = false
				end
			end

			require("toggleterm").setup({
				shell = shell,
				open_mapping = [[<c-\>]], -- 一键开关
				direction = "float", -- float / horizontal / vertical / tab
				size = function(term)
					if term.direction == "horizontal" then
						return 15
					elseif term.direction == "vertical" then
						return vim.o.columns * 0.4
					end
				end,
				float_opts = { border = "curved", title_pos = "center" },
				shade_terminals = true,
				start_in_insert = true,
				persist_size = true,
				-- 给没有名字的终端自动添加 "Terminal N" 标题
				-- on_create 在窗口创建之后才触发，首次打开时标题来不及生效，这里立即补上
				on_create = function(term)
					term.display_name = term.display_name or ("Terminal " .. term.id)
					if term.direction == "float" and term.window and vim.api.nvim_win_is_valid(term.window) then
						vim.api.nvim_win_set_config(term.window, {
							title = term.display_name,
							title_pos = term.float_opts.title_pos or "center",
						})
					end
				end,
			})

			local Terminal = require("toggleterm.terminal").Terminal

			local lazygit = Terminal:new({
				cmd = "lazygit",
				hidden = true,
				direction = "float",
				display_name = "lazygit",
			})

			function _LAZYGIT_TOGGLE()
				lazygit:toggle()
			end
		end,
	},
}
