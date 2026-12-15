return {
  {
    "williamboman/mason.nvim",
    build = ":MasonUpdate",
    config = function()
      require("mason").setup({})

      -- mason v2 移除了 ensure_installed，改用 registry API 安装非 LSP 的通用工具
      -- 仅当 PATH 上找不到该命令时才尝试安装（本机 clang-format 已用 uv 安装则跳过）
      local registry = require("mason-registry")
      local tools = { "clang-format", "typos-lsp" }
      local missing = {}
      for _, name in ipairs(tools) do
        if vim.fn.executable(name) == 0 then
          table.insert(missing, name)
        end
      end
      if #missing > 0 then
        registry.refresh(vim.schedule_wrap(function()
          for _, name in ipairs(missing) do
            local ok, pkg = pcall(registry.get_package, name)
            if ok and not pkg:is_installed() then
              pkg:install()
              vim.notify("[mason] 正在安装 " .. name, vim.log.levels.INFO)
            end
          end
        end))
      end
    end,
  },

  {
    "williamboman/mason-lspconfig.nvim",
    dependencies = {
      "williamboman/mason.nvim",
    },
    opts = {
      ensure_installed = {
        "pyright",
        "lua_ls",
        "clangd",
        "jsonls",
        "yamlls",
        "taplo",
      },
    },
  },

  -- 将 mason 安装的 DAP adapter 自动配置到 nvim-dap
  {
    "jay-babu/mason-nvim-dap.nvim",
    dependencies = {
      "williamboman/mason.nvim",
      "mfussenegger/nvim-dap",
    },
    opts = {
      ensure_installed = {
        "codelldb",
      },
    },
  },
}

