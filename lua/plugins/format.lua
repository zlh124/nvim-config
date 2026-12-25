return {
    {
        "stevearc/conform.nvim",
        event = { "BufReadPre", "BufNewFile" },
        config = function()
            require("conform").setup({
                formatters_by_ft = {
                    python = { "ruff", "black" },
                    lua = { "stylua" },
                    c = { "clang_format" },
                    cpp = { "clang_format" },
                    -- jq 的缩进自动跟随 shiftwidth（options.lua 中为 4）
                    json = { "jq" },
                    -- jsonc 含注释，jq 无法处理，用 prettier（parser 由 .jsonc 扩展名自动推断）
                    jsonc = { "prettier" },
                    markdown = { "prettier_md" },
                    sh = { "shfmt" },
                    xml = { "xmlformatter" }
                },

                formatters = {
                    prettier = {
                        -- jsonc 格式化使用 4 空格缩进
                        prepend_args = { "--tab-width", "4" },
                    },
                    clang_format = {
                        prepend_args = {
                            "--style",
                            "{BasedOnStyle: LLVM, IndentWidth: 4, UseTab: Never, ColumnLimit: 120}",
                        },
                    },
                    prettier_md = {
                        command = "prettier",
                        args = { "--tab-width", "4", "--stdin-filepath", "$FILENAME" },
                    },
                    xmlformatter = {
                        prepend_args = { "--indent", "4", "--eof-newline" },
                    },
                },
            })
        end,
    },
}
