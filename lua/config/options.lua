vim.g.mapleader = " "

vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.mouse = "a"
vim.opt.clipboard = "unnamedplus"

vim.opt.tabstop = 4
vim.opt.shiftwidth = 4
vim.opt.expandtab = true

vim.opt.scrolloff = 5

-- 开启折叠
vim.opt.foldmethod = "expr"
vim.opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
vim.opt.foldenable = true
vim.opt.foldlevel = 99


-- 弹窗颜色(在color scheme 之后设置)
--vim.api.nvim_set_hl(0, "Pmenu", { bg = "#bcbcbc", fg="#c0caf5" })
--vim.api.nvim_set_hl(0, "PmenuSel", { bg = "#5e81ac", fg = "#ffffff", bold=true })
--vim.api.nvim_set_hl(0, "PmenuSbar", { bg = "#2a2e3f" })
--vim.api.nvim_set_hl(0, "PmenuThumb", { bg = "#7aa2f7" })

-- 行内显示警告
vim.diagnostic.config({
    virtual_text = {
        spacing = 4,
        prefix = "●",
        format = function(diag)
            local msg = diag.message
            local width = vim.api.nvim_win_get_width(0)
            local max = math.max(20, width - vim.fn.indent(vim.fn.line(".")) - 8)
            if #msg <= max then
                return msg
            end
            local lines = {}
            local i = 1
            while i <= #msg do
                local chunk = msg:sub(i, i + max - 1)
                table.insert(lines, chunk)
                i = i + max
            end
            return table.concat(lines, "\n")
        end,
    },
    signs = true,
    underline = true,
    update_in_insert = false,
    severity_sort = true,
})

-- 复制内容高亮
vim.api.nvim_create_autocmd("TextYankPost", {
    callback = function()
        vim.highlight.on_yank({
            higroup = "IncSearch",
            timeout = 200,
        })
    end,
})

vim.opt.termguicolors = true
vim.opt.cursorline = true

-- 文件类型识别：jsonc 扩展名与常见 jsonc 风格的配置文件
vim.filetype.add({
    extension = {
        jsonc = "jsonc",
    },
    pattern = {
        ["tsconfig.*%.json"] = "jsonc",
        [".*%.jsonc"] = "jsonc",
    },
})

-- 文件自动刷新（外部修改时重载）
vim.opt.autoread = true
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold", "CursorHoldI" }, {
    pattern = "*",
    command = "checktime",
})
-- 解决 WSL2 下 inotify 对 /mnt/ 文件系统不生效的问题
-- checktime 作为备选方案，需配合 autoread 使用

-- 自动保存：切换焦点 / 离开 buffer 时保存
vim.api.nvim_create_autocmd({ "FocusLost", "BufLeave" }, {
    pattern = "*",
    callback = function()
        if vim.bo.modified and vim.bo.buftype == "" then
            vim.cmd("silent! write")
        end
    end,
})
