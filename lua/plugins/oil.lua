return {
    {
        "stevearc/oil.nvim",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        opts = {
            win_options = {
                signcolumn = "auto",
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
