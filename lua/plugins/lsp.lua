return {
    {
        "neovim/nvim-lspconfig",
        config = function()
            local capabilities = require("cmp_nvim_lsp").default_capabilities()

            -- Pyright 配置：自动检测虚拟环境
            vim.lsp.config("pyright", {
                capabilities = capabilities,
                settings = {
                    python = {
                        analysis = {
                            autoSearchPaths = true,
                            useLibraryCodeForTypes = true,
                            diagnosticMode = "workspace",
                            typeCheckingMode = "basic",
                        },
                    },
                },
                before_init = function(params, config)
                    local root = config.root_dir or vim.fn.getcwd()
                    local candidates = { ".venv", "venv", "env" }
                    for _, dir in ipairs(candidates) do
                        local venv = vim.fn.finddir(dir, root .. ";")
                        if venv ~= "" then
                            config.settings.python.pythonPath = venv .. "/bin/python"
                            return
                        end
                    end
                end,
            })
            vim.lsp.enable("pyright")

            -- Lua LSP 配置
            vim.lsp.config("lua_ls", {
                capabilities = capabilities,
            })
            vim.lsp.enable("lua_ls")

            -- C++ LSP 配置 (clangd)
            vim.lsp.config("clangd", {
                capabilities = capabilities,
                cmd = {
                    "clangd",
                    "--background-index",
                    "--clang-tidy",
                    "--header-insertion=iwyu",
                },
            })
            vim.lsp.enable("clangd")

            -- JSON LSP 配置 (vscode-json-language-server)
            vim.lsp.config("jsonls", {
                capabilities = capabilities,
                cmd = { "vscode-json-language-server", "--stdio" },
            })
            vim.lsp.enable("jsonls")

            -- YAML LSP 配置 (yaml-language-server)
            vim.lsp.config("yamlls", {
                capabilities = capabilities,
                cmd = { "yaml-language-server", "--stdio" },
            })
            vim.lsp.enable("yamlls")

            -- TOML LSP 配置 (taplo)
            vim.lsp.config("taplo", {
                capabilities = capabilities,
                cmd = { "taplo", "lsp", "stdio" },
            })
            vim.lsp.enable("taplo")

            -- Typos 拼写检查
            vim.lsp.config("typos_lsp", {
                capabilities = capabilities,
                single_file_support = true,
            })
            vim.lsp.enable("typos_lsp")
        end,
    },
}
