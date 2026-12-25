-- 使用 Neovim 内置的 tree-sitter 支持，不依赖 nvim-treesitter 插件。
-- 解析器二进制和 queries 由安装脚本放到 stdpath("data")/site。
local filetypes = {
	lua = "lua",
	python = "python",
	c = "c",
	cpp = "cpp",
	bash = "bash",
	sh = "bash",
	json = "json",
	jsonc = "json",
	markdown = "markdown",
	java = "java",
	yaml = "yaml",
	xml = "xml",
	dtd = "dtd",
}

-- 让其他插件和 vim.treesitter 也能解析这些 filetype 别名
vim.treesitter.language.register("bash", "sh")
vim.treesitter.language.register("json", "jsonc")

local group = vim.api.nvim_create_augroup("TreesitterHighlight", { clear = true })
vim.api.nvim_create_autocmd("FileType", {
	group = group,
	pattern = vim.tbl_keys(filetypes),
	callback = function(args)
		local lang = filetypes[vim.bo[args.buf].filetype]
		if not lang then
			return
		end
		-- 解析器未安装时不报错，只是不启用高亮
		pcall(vim.treesitter.start, args.buf, lang)
	end,
})
