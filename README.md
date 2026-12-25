# nvim 配置

基于 lazy.nvim 的模块化 Neovim 配置，面向 Python、Lua、C/C++、JSON/YAML/TOML、XML 开发。

## 主要功能

- LSP 与补全：Python、Lua、C/C++、JSON、YAML、TOML（nvim-cmp）
- 调试：Python（debugpy）
- 格式化：conform.nvim（ruff/black、clang-format、stylua、prettier、jq、shfmt、xmlformatter）
- Tree-sitter 语法高亮与折叠（Neovim 内置，不需要 nvim-treesitter 插件）
- 搜索与文件管理：Telescope、Oil
- Git：Neogit
- Markdown 渲染：render-markdown
- 界面：tokyonight、barbecue/nvim-navic、indent-blankline、rainbow-delimiters

## 环境要求

- Neovim 0.11+
- Git
- Node.js >= 18
- Python >= 3.10
- Linux x86_64（在线/离线，WSL2 可用）、Linux arm64（仅离线）或 Windows x86_64（仅离线）
- 可选：`fd`

## 安装

离线包只包含外部工具和 Tree-sitter 解析器，不包含 Neovim 本体、lazy.nvim 插件目录、Node.js 和 Python 运行时。离线安装需要提前初始化 `vendor/offline` 子模块。

### Linux x86_64（在线）

```bash
git clone --recurse-submodules https://github.com/你的仓库/nvim.git ~/.config/nvim
cd ~/.config/nvim
./scripts/install-binaries.sh
```

需要 `curl`、`tar`、`gzip`、`uv`、Node.js/npm，以及 `unzip` 或 `python3`。

### Linux x86_64（离线）

Linux x86_64 使用子模块默认的 `linux-x86_64` 分支。在联网机器上准备好包含子模块的仓库并复制到服务器，然后在服务器执行：

```bash
cd ~/.config/nvim
./scripts/install-binaries-offline.sh
```

服务器需要 Linux x86_64、`tar`、`xz`。目标工具目录已存在时默认拒绝覆盖，可加 `--force` 备份后重装。

### Linux arm64（离线）

Linux arm64 使用子模块的 `linux-arm64` 分支。在联网机器上切换分支：

```bash
git -C vendor/offline fetch origin linux-arm64
git -C vendor/offline checkout linux-arm64
```

复制到服务器后执行：

```bash
./scripts/install-binaries-offline.sh
```

脚本会自动识别架构，服务器需要 Linux arm64（aarch64）、`tar`、`xz`。

### Windows x86_64（离线）

Windows 使用子模块的 `windows-x86_64` 分支。在联网机器上切换分支：

```powershell
git -C vendor/offline fetch origin windows-x86_64
git -C vendor/offline checkout windows-x86_64
```

复制到 Windows 服务器后执行：

```powershell
.\scripts\install-binaries-offline.ps1
```

需要 Windows 10+ x86_64、PowerShell 5.1+。目标工具目录已存在时可加 `-Force` 备份后重装。若 PowerShell 执行策略阻止脚本：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\install-binaries-offline.ps1
```

## 使用

启动 `nvim`。leader 键为空格，插件通过 `:Lazy` 管理，LSP 工具通过 `:Mason` 管理。

### 主要快捷键

| 快捷键 | 功能 |
|--------|------|
| `<leader>w` / `<leader>q` | 保存 / 退出 |
| `<leader>e` | 文件浏览器 |
| `<leader>ss` | 搜索文件 |
| `<leader>sg` | 全文搜索 |
| `<leader>g` | Neogit |
| `<leader>o` | 符号大纲 |
| `<leader>md` | Markdown 渲染开关 |
| `<A-S-f>` | 格式化当前文件 |
| `gd` / `gD` | 跳转定义 / 声明 |
| `<leader>b` | 切换断点 |
| `<F5>` | 继续调试 |
| `<F10>` / `<F11>` / `<F12>` | 单步跳过 / 进入 / 离开 |
| `<C-\>` | 打开/关闭终端 |

## 更多

- [离线包说明](vendor/offline/README.md)
- [第三方许可证与声明](vendor/offline/THIRD_PARTY_NOTICES.md)
