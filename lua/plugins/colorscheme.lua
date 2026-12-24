return {
	{
		"navarasu/onedark.nvim",
		priority = 1000,
		config = function()
			require("onedark").setup({
				style = "dark",
				transparent = false,
				term_colors = false,
				ending_tildes = false,

				code_style = {
					comments = "italic",
					keywords = "none",
					functions = "none",
					strings = "none",
					variables = "none",
				},

				colors = {
					bg_statusline = "#2c323c",
				},

				highlights = {
					-- 活动窗口 / 非活动窗口背景区分
					NormalNC = { bg = "#21252b" },
					CursorLineNC = { bg = "#2c323c" },
					Comment = { fg = "#5c6370", italic = true },
					Function = { fg = "#61afef" },
					Keyword = { fg = "#c678dd" },
					String = { fg = "#98c379" },
					Type = { fg = "#e5c07b" },
					Constant = { fg = "#d19a66" },
					Identifier = { fg = "#e06c75" },
					Pmenu = { fg = "#abb2bf", bg = "#3e4452" },
					PmenuSel = { fg = "#ffffff", bg = "#61afef", bold = true },
					PmenuSbar = { bg = "#2c323c" },
					PmenuThumb = { bg = "#528bff" },
				},
			})

			require("onedark").load()

			local inactive_bg = "#1e222a"
			local inactive_bg_alt = "#252931"

			-- 自定义“非激活窗口”专用高亮组
			vim.api.nvim_set_hl(0, "InactiveWindow", { bg = inactive_bg })
			vim.api.nvim_set_hl(0, "InactiveEndOfBuffer", { fg = inactive_bg, bg = inactive_bg })
			vim.api.nvim_set_hl(0, "InactiveLineNr", { fg = "#4b5263", bg = inactive_bg })
			vim.api.nvim_set_hl(0, "InactiveSignColumn", { bg = inactive_bg })
			vim.api.nvim_set_hl(0, "InactiveFoldColumn", { bg = inactive_bg })
			vim.api.nvim_set_hl(0, "InactiveCursorLine", { bg = inactive_bg_alt })
			vim.api.nvim_set_hl(0, "InactiveColorColumn", { bg = inactive_bg_alt })
			vim.api.nvim_set_hl(0, "InactiveNonText", { fg = inactive_bg, bg = inactive_bg })

			-- 窗口分隔线
			vim.api.nvim_set_hl(0, "WinSeparator", { fg = "#181a1f", bg = inactive_bg })
			local function update_inactive_window_highlights()
				local current_win = vim.api.nvim_get_current_win()

				for _, win in ipairs(vim.api.nvim_list_wins()) do
					-- 跳过浮动窗口
					if vim.api.nvim_win_get_config(win).relative == "" then
						if win == current_win then
							-- 当前窗口恢复默认
							vim.wo[win].winhighlight = ""
						else
							-- 非当前窗口使用自定义映射
							vim.wo[win].winhighlight = table.concat({
								"Normal:InactiveWindow",
								"NormalNC:InactiveWindow",
								"EndOfBuffer:InactiveEndOfBuffer",
								"LineNr:InactiveLineNr",
								"SignColumn:InactiveSignColumn",
								"FoldColumn:InactiveFoldColumn",
								"CursorLine:InactiveCursorLine",
								"ColorColumn:InactiveColorColumn",
								"NonText:InactiveNonText",
							}, ",")
						end
					end
				end
			end

			local group = vim.api.nvim_create_augroup("InactiveWindowHighlight", { clear = true })

			vim.api.nvim_create_autocmd({ "WinEnter", "WinLeave", "BufWinEnter", "TabEnter", "WinNew", "VimEnter" }, {
				group = group,
				callback = function()
					vim.schedule(update_inactive_window_highlights)
				end,
			})

			-- session 恢复后主动再刷新一次
			vim.api.nvim_create_autocmd("User", {
				group = group,
				pattern = "SessionRestored",
				callback = function()
					vim.schedule(update_inactive_window_highlights)
				end,
			})

			-- 初始执行一次
			vim.schedule(update_inactive_window_highlights)
		end,
	},

	{
		"itchyny/lightline.vim",
		lazy = false,
		init = function()
			local c = {
				bg = "#282c34",
				bg2 = "#3e4452",
				fg = "#abb2bf",
				dim = "#5c6370",

				blue = "#61afef",
				cyan = "#56b6c2",
				green = "#98c379",
				yellow = "#e5c07b",
				orange = "#d19a66",
				red = "#e06c75",
				purple = "#c678dd",
				white = "#ffffff",
			}

			vim.g.lightline = {
				colorscheme = "onedark_custom",
				enable = { statusline = 1, tabline = 0 },

				separator = { left = "", right = "" },
				subseparator = { left = "", right = "" },

				active = {
					left = {
						{ "mode", "paste" },
						{ "readonly", "filename", "modified" },
					},
					right = {
						{ "lineinfo" }, -- 当前光标行列号
						{ "percent" },
						{ "fileformat", "fileencoding", "filetype" },
					},
				},
			}

			vim.g["lightline#colorscheme#onedark_custom#palette"] = {
				normal = {
					left = {
						{ c.bg, c.blue, 235, 75, "bold" },
						{ c.fg, c.bg2, 145, 238 },
					},
					middle = {
						{ c.fg, c.white, 145, 235 },
					},
					right = {
						-- 这里就是右下角当前光标位置的格子
						-- 想更醒目就改这里的背景色和 bold
						{ c.bg, c.yellow, 235, 179, "bold" },

						{ c.bg, c.blue, 235, 75 },
						{ c.fg, c.bg2, 145, 238 },
					},
					error = {
						{ c.bg, c.red, 235, 168, "bold" },
					},
					warning = {
						{ c.bg, c.orange, 235, 173 },
					},
				},

				insert = {
					left = {
						{ c.bg, c.green, 235, 114, "bold" },
						{ c.fg, c.bg2, 145, 238 },
					},
					middle = {
						{ c.fg, c.white, 145, 235 },
					},
					right = {
						-- Insert 模式下的光标位置格子
						{ c.bg, c.green, 235, 114, "bold" },

						{ c.bg, c.blue, 235, 75 },
						{ c.fg, c.bg2, 145, 238 },
					},
				},

				visual = {
					left = {
						{ c.bg, c.purple, 235, 176, "bold" },
						{ c.fg, c.bg2, 145, 238 },
					},
					middle = {
						{ c.fg, c.white, 145, 235 },
					},
					right = {
						-- Visual 模式下的光标位置格子
						{ c.bg, c.purple, 235, 176, "bold" },

						{ c.bg, c.blue, 235, 75 },
						{ c.fg, c.bg2, 145, 238 },
					},
				},

				replace = {
					left = {
						{ c.bg, c.red, 235, 168, "bold" },
						{ c.fg, c.bg2, 145, 238 },
					},
					middle = {
						{ c.fg, c.white, 145, 235 },
					},
					right = {
						-- Replace 模式下的光标位置格子
						{ c.bg, c.red, 235, 168, "bold" },

						{ c.bg, c.blue, 235, 75 },
						{ c.fg, c.bg2, 145, 238 },
					},
				},

				inactive = {
					left = {
						{ c.dim, c.bg2, 240, 238 },
						{ c.dim, c.bg2, 240, 238 },
					},
					middle = {
						{ c.dim, c.fg2, 240, 235 },
					},
					right = {
						{ c.dim, c.bg2, 240, 238 },
						{ c.dim, c.bg2, 240, 238 },
						{ c.dim, c.bg2, 240, 238 },
					},
				},
			}
		end,
	},
}
