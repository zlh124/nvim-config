-- install-binaries*.sh / install-binaries-offline.ps1 管理的工具目录。
-- 在配置加载最前面加入 PATH，保证 Neovim 及其子进程优先使用这里的可执行文件。
local tools_dir = vim.env.NVIM_TOOLS_DIR or (vim.fn.stdpath("data") .. "/tools")
local dir_sep = package.config:sub(1, 1)
if dir_sep == "\\" then
	tools_dir = vim.fs.normalize(tools_dir)
end
local bin_dir = tools_dir .. dir_sep .. "bin"
local path_sep = dir_sep == "\\" and ";" or ":"

if vim.fn.isdirectory(bin_dir) == 1 then
	local path = vim.env.PATH or ""
	if not path:find(bin_dir, 1, true) then
		vim.env.PATH = bin_dir .. path_sep .. path
	end
end
