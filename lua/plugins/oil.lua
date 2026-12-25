local function find_oil_sidebar()
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        local ok, is_sidebar = pcall(vim.api.nvim_win_get_var, win, "oil_sidebar")
        if ok and is_sidebar then
            return win
        end
    end
end

local function open_in_vertical_split()
    local sidebar = find_oil_sidebar()
    if sidebar then
        vim.wo[sidebar].winfixwidth = true
    end
    require("oil").select({ vertical = true, split = "belowright" }, function(err)
        if not err then
            vim.cmd("wincmd =")
        end
    end)
end

return {
    {
        "stevearc/oil.nvim",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        opts = {
            win_options = {
                signcolumn = "auto",
            },
            keymaps = {
                ["gR"] = "actions.refresh",
                ["<C-CR>"] = {
                    callback = open_in_vertical_split,
                    desc = "Open in vertical split",
                },
                ["<S-CR>"] = {
                    "actions.select",
                    opts = { tab = true },
                    desc = "Open in new tab",
                },
            },
        },
        config = function(_, opts)
            require("oil").setup(opts)

            vim.api.nvim_create_autocmd("FileType", {
                pattern = "oil",
                callback = function()
                    local function copy_path(absolute)
                        local entry = require("oil").get_cursor_entry()
                        if not entry then
                            return
                        end
                        local dir = require("oil").get_current_dir()
                        if not dir then
                            return
                        end
                        local full = vim.fs.joinpath(dir, entry.name)
                        if absolute then
                            vim.fn.setreg("+", full)
                        else
                            local rel = vim.fn.fnamemodify(full, ":.")
                            vim.fn.setreg("+", rel)
                        end
                        vim.notify("Copied: " .. vim.fn.getreg("+"), vim.log.levels.INFO, { title = "Oil" })
                    end

                    vim.keymap.set("n", "<leader>y", function()
                        copy_path(false)
                    end, { buffer = true, desc = "Copy relative path" })

                    vim.keymap.set("n", "<leader>Y", function()
                        copy_path(true)
                    end, { buffer = true, desc = "Copy absolute path" })
                end,
            })
        end,
    },
}
