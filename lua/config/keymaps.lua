vim.keymap.set("n", "<leader>w", "<cmd>w<cr>")
vim.keymap.set("n", "<leader>q", "<cmd>q<cr>")
vim.keymap.set("n", "<leader>e", "<cmd>Oil<cr>")

vim.keymap.set("n", "gd", vim.lsp.buf.definition, { desc = "Go to definition" })
vim.keymap.set("n", "gD", vim.lsp.buf.declaration, { desc = "Go to declaration" })

-- 终端
vim.api.nvim_create_autocmd("TermOpen", {
    pattern = "term://*toggleterm#*",
    callback = function()
        local opts = { buffer = 0 }
        vim.keymap.set("t", "<esc>", [[<C-\><C-n>]], opts)
        -- vim.keymap.set("t", "<C-h>", [[<Cmd>wincmd h<CR>]], opts)
        -- vim.keymap.set("t", "<C-j>", [[<Cmd>wincmd j<CR>]], opts)
        -- vim.keymap.set("t", "<C-k>", [[<Cmd>wincmd k<CR>]], opts)
        -- vim.keymap.set("t", "<C-l>", [[<Cmd>wincmd l<CR>]], opts)
        vim.keymap.set("t", "<C-e>", function()
            vim.api.nvim_chan_send(vim.b.terminal_job_id, "\x1b")
        end, { noremap = true, silent = true })
    end,
})

-- md 渲染开关
vim.keymap.set("n", "<leader>md", "<cmd>RenderMarkdown toggle<cr>")

-- debug
local dap = require("dap")

vim.keymap.set("n", "<F5>", dap.continue)
vim.keymap.set("n", "<F10>", dap.step_over)
vim.keymap.set("n", "<F11>", dap.step_into)
vim.keymap.set("n", "<F12>", dap.step_out)

vim.keymap.set("n", "<leader>b", dap.toggle_breakpoint)
vim.keymap.set("n", "<leader>dr", dap.repl.open)

-- format
vim.keymap.set("n", "<A-S-f>", function()
    require("conform").format({ async = true })
end, { desc = "Format buffer" })

-- git
vim.keymap.set("n", "<leader>g", "<cmd>Neogit<CR>")

-- filesearch
vim.keymap.set("n", "<leader>ss", "<cmd>Telescope find_files<cr>")
vim.keymap.set("n", "<leader>sg", "<cmd>Telescope live_grep<cr>")
vim.keymap.set("n", "<leader>sb", "<cmd>Telescope buffers<cr>")
vim.keymap.set("n", "<leader>sh", "<cmd>Telescope help_tags<cr>")

-- oil
require("oil").setup({
    keymaps = {
        ["gR"] = "actions.refresh",
    },
})
