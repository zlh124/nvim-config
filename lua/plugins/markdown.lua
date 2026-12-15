return {
	{
		"MeanderingProgrammer/render-markdown.nvim",
--		dir = "/home/jayzhu/projects/render-markdown.nvim",
		ft = { "markdown" },
		dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-mini/mini.nvim" },
		config = function()
			require("render-markdown").setup({
				pipe_table = {
					style = "full",
					cell = "padded",
					max_table_width = 0.8,
				},
				latex = {
					enabled = false,
					render_modes = true,
					converter = { "utftex", "latex2text" },
					highlight = "RenderMarkdownMath",
					position = "center",
					top_pad = 0,
					bottom_pad = 0,
				},
			})
		end,
	},
}
