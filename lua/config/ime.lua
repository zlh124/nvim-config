local im_select = vim.env.IM_SELECT_EXE_PATH or "/mnt/d/dev/tools/im-select.exe"
local default_ime = "1033"
local saved_ime = nil

-- 可执行文件不存在则不执行任何操作
if vim.fn.executable(im_select) ~= 1 then
    return
end

local function im_select_get()
    local output = vim.fn.system({ im_select })
    if vim.v.shell_error == 0 then
        return vim.trim(output)
    end
    return nil
end

local function im_select_set(ime)
    vim.fn.jobstart({ im_select, ime }, { detach = true })
end

local group = vim.api.nvim_create_augroup("ImeAutoSwitch", { clear = true })

-- 启动时切换到默认输入法 (1033)
vim.api.nvim_create_autocmd("VimEnter", {
    group = group,
    callback = function()
        im_select_set(default_ime)
    end,
})

-- 退出插入模式：记录当前输入法，然后切换到默认输入法
vim.api.nvim_create_autocmd("InsertLeave", {
    group = group,
    callback = function()
        saved_ime = im_select_get()
        im_select_set(default_ime)
    end,
})

-- 进入插入模式：恢复到之前记录的输入法
vim.api.nvim_create_autocmd("InsertEnter", {
    group = group,
    callback = function()
        if saved_ime then
            im_select_set(saved_ime)
        end
    end,
})

-- 离开 toggleterm 窗口时：保存并切换到默认输入法
-- 因为关闭终端窗口不会触发 InsertLeave，需要单独处理
vim.api.nvim_create_autocmd("BufWinLeave", {
    group = group,
    pattern = "term://*",
    callback = function()
        if vim.bo.filetype == "toggleterm" then
            saved_ime = im_select_get()
            im_select_set(default_ime)
        end
    end,
})

-- 进入 toggleterm 窗口时：恢复输入法（处理终端不在 insert 模式的情况）
vim.api.nvim_create_autocmd("BufWinEnter", {
    group = group,
    pattern = "term://*",
    callback = function()
        if vim.bo.filetype == "toggleterm" and saved_ime then
            im_select_set(saved_ime)
        end
    end,
})
