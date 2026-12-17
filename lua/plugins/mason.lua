local tools_dir = vim.env.NVIM_TOOLS_DIR or (vim.fn.stdpath("data") .. "/tools")
local has_local_tools = vim.fn.isdirectory(tools_dir .. "/bin") == 1

-- LSP 包名 -> 可执行文件名，用来判断脚本是否已经安装过
local lsp_commands = {
  pyright = "pyright-langserver",
  lua_ls = "lua-language-server",
  clangd = "clangd",
  jsonls = "vscode-json-language-server",
  yamlls = "yaml-language-server",
  taplo = "taplo",
}

local function missing_lsp_servers()
  local missing = {}
  for server, command in pairs(lsp_commands) do
    if vim.fn.executable(command) == 0 then
      table.insert(missing, server)
    end
  end
  return missing
end

return {
  {
    "williamboman/mason.nvim",
    build = ":MasonUpdate",
    config = function()
      -- 脚本安装的工具目录在 PATH 最前面；让 Mason 追加到后面，避免遮住新版本
      require("mason").setup({ PATH = has_local_tools and "append" or "prepend" })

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
    config = function()
      -- 只让 Mason 补齐 PATH 中缺失的服务器
      require("mason-lspconfig").setup({ ensure_installed = missing_lsp_servers() })
    end,
  },

  -- 将 mason 安装的 DAP adapter 自动配置到 nvim-dap
  {
    "jay-babu/mason-nvim-dap.nvim",
    dependencies = {
      "williamboman/mason.nvim",
      "mfussenegger/nvim-dap",
    },
    config = function()
      local ensure_installed = {}
      if vim.fn.executable("codelldb") == 0 then
        ensure_installed = { "codelldb" }
      end
      require("mason-nvim-dap").setup({ ensure_installed = ensure_installed })
    end,
  },
}
