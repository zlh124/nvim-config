return {
	{
		"mfussenegger/nvim-dap",
		config = function()
			local dap = require("dap")

			-- 断点样式：红色圆点
			vim.fn.sign_define("DapBreakpoint", { text = "●", texthl = "DapBreakpoint", linehl = "", numhl = "" })
			vim.fn.sign_define("DapBreakpointCondition", { text = "◆", texthl = "DapBreakpointCondition", linehl = "", numhl = "" })
			vim.fn.sign_define("DapBreakpointRejected", { text = "●", texthl = "DapBreakpointRejected", linehl = "", numhl = "" })
			vim.fn.sign_define("DapLogPoint", { text = "◆", texthl = "DapLogPoint", linehl = "", numhl = "" })
			vim.fn.sign_define("DapStopped", { text = "→", texthl = "DapStopped", linehl = "DapStopped", numhl = "DapStopped" })

			-- 断点颜色
			vim.api.nvim_set_hl(0, "DapBreakpoint", { fg = "#e06c75", bg = "NONE" })
			vim.api.nvim_set_hl(0, "DapBreakpointCondition", { fg = "#e5c07b", bg = "NONE" })
			vim.api.nvim_set_hl(0, "DapBreakpointRejected", { fg = "#565c64", bg = "NONE" })
			vim.api.nvim_set_hl(0, "DapLogPoint", { fg = "#61afef", bg = "NONE" })
			vim.api.nvim_set_hl(0, "DapStopped", { fg = "#98c379", bg = "#2c323c" })

			-- Python / pytest 调试配置
			dap.configurations.python = {
				{
					type = "python",
					request = "launch",
					name = "pytest (current file)",
					module = "pytest",
					args = { "${file}", "-v", "-s" },
					console = "integratedTerminal",
					justMyCode = false,
				},
				{
					type = "python",
					request = "launch",
					name = "pytest (select test)",
					module = "pytest",
					args = function()
						local test_name = vim.fn.expand("<cword>")
						return { vim.fn.expand("%"), "-v", "-s", "-k", test_name }
					end,
					console = "integratedTerminal",
					justMyCode = false,
				},
				{
					type = "python",
					request = "launch",
					name = "pytest (custom args)",
					module = "pytest",
					args = function()
						local args_str = vim.fn.input("pytest args: ", "-v -s ")
						return vim.split(args_str, " ")
					end,
					console = "integratedTerminal",
					justMyCode = false,
				},
			}
		end,
	},

	{
		"rcarriga/nvim-dap-ui",
		dependencies = { "mfussenegger/nvim-dap", "nvim-neotest/nvim-nio" },
		config = function()
			local dap = require("dap")
			local dapui = require("dapui")

			dapui.setup()

			dap.listeners.after.event_initialized["dapui"] = function()
				dapui.open()
			end

			dap.listeners.before.event_terminated["dapui"] = function()
				dapui.close()
			end

			dap.listeners.before.event_exited["dapui"] = function()
				dapui.close()
			end
		end,
	},

	{
		"mfussenegger/nvim-dap-python",
		dependencies = { "mfussenegger/nvim-dap" },
		config = function()
			-- 使用 uv 安装的独立 debugpy-adapter 二进制，不依赖任何 Python 环境
			require("dap-python").setup("debugpy-adapter")
			if vim.fn.has("win32") == 1 then
				-- nvim-dap 直接 spawn 时不解析 PATH 中的 .cmd，Windows 下先解析为完整路径
				local dap = require("dap")
				local resolve_adapter = dap.adapters.python
				dap.adapters.python = function(cb, config)
					resolve_adapter(function(adapter)
						if adapter and adapter.type == "executable" and adapter.command == "debugpy-adapter" then
							local command = vim.fn.exepath("debugpy-adapter")
							if command ~= "" then
								adapter.command = command
							end
						end
						cb(adapter)
					end, config)
				end
				dap.adapters.debugpy = dap.adapters.python
			end
			-- dap-python 内置了 venv 检测（venv/.venv/env/.env），无需额外配置
			require("dap-python").test_runner = "pytest"
		end,
	},
}
