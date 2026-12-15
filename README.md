# nvim 配置

基于 lazy.nvim 的模块化 Neovim 配置，支持 Python、Lua、C/C++、JSON/YAML/TOML 开发。

## 依赖的二进制工具

本配置共依赖 **19 个二进制工具**（另 1 个可选），分为两类：

### 一、Mason 自动安装（9 个）

启动 Neovim 后 Mason 会自动下载，无需手动操作。

| 工具 | 功能 | 用途 |
|------|------|------|
| [pyright](https://github.com/microsoft/pyright) | Python LSP 服务器 | 类型检查、代码补全、跳转定义、悬停文档 |
| [lua_ls](https://github.com/LuaLS/lua-language-server) | Lua LSP 服务器 | Lua 代码补全、诊断、跳转 |
| [clangd](https://clangd.llvm.org/) | C/C++ LSP 服务器 | C/C++ 代码补全、诊断、重构（含 clang-tidy） |
| [vscode-json-language-server](https://www.npmjs.com/package/vscode-langservers-extracted) | JSON LSP 服务器 | JSON Schema 校验、补全、诊断 |
| [yaml-language-server](https://github.com/redhat-developer/yaml-language-server) | YAML LSP 服务器 | YAML schema 校验、补全、诊断 |
| [taplo](https://github.com/tamasfe/taplo) | TOML LSP 服务器 | TOML 补全、诊断、格式化 |
| [typos-lsp](https://github.com/tekumara/typos-lsp) | 拼写检查 LSP | 代码中拼写错误的实时提示 |
| [clang-format](https://releases.llvm.org/download.html) | C/C++ 格式化 | 格式化 C/C++ 代码（基于 LLVM 风格，4 空格缩进） |
| [codelldb](https://github.com/vadimcn/vscode-lldb) | 调试适配器 | C/C++/Rust 断点调试 |

> 注：`clang-format` 的 Mason 安装脚本依赖 `python3-venv`。若安装失败（报错 `spawn: python3 failed`），可改用 `uv tool install clang-format` 或系统包管理器安装，效果相同（mason.lua 检测到 PATH 中已有该命令时会自动跳过 Mason 安装）。

### 二、需手动安装（10 个必需 + 1 个可选）

这些工具 Mason 无法自动获取，需要通过系统包管理器、pip、npm 或 cargo 等方式安装。

#### 格式化工具

**1. ruff**

Python 快速格式化 + lint 工具，作为 Python 格式化的首选。

```bash
pip install ruff
# 或
uv tool install ruff
```

**2. black**

Python 代码格式化（当 ruff 不可用时的 fallback）。

```bash
pip install black
# 或
uv tool install black
```

**3. stylua**

Lua 代码格式化。

```bash
# cargo
cargo install stylua

# macOS
brew install stylua

# Arch Linux
pacman -S stylua

# 或从 GitHub Releases 下载
```

**4. jq**

JSON 格式化 & 命令行 JSON 处理器。conform 会自动让 jq 的缩进跟随 `shiftwidth`（本配置为 4 空格）。

```bash
# Ubuntu/Debian
sudo apt install jq

# macOS
brew install jq

# Arch Linux
pacman -S jq

# Fedora
sudo dnf install jq
```

**5. prettier**

Markdown 与 JSONC 代码格式化（JSONC 含注释/尾逗号，jq 无法处理）。

```bash
npm install -g prettier
```

**6. shfmt**

Shell 脚本格式化。

```bash
# Ubuntu/Debian
sudo apt install shfmt

# macOS
brew install shfmt

# Arch Linux
pacman -S shfmt

# Go
go install mvdan.cc/sh/v3/cmd/shfmt@latest
```

#### 调试工具

**7. debugpy-adapter**

Python 调试适配器（独立二进制，不依赖特定 Python 环境）。

```bash
uv tool install debugpy-adapter
```

**8. pytest**

Python 测试框架（`nvim-dap-python` 使用 pytest 运行调试测试；实际调试时优先使用项目虚拟环境中的 pytest）。

```bash
pip install pytest
# 或
uv tool install pytest
```

#### 终端工具

**9. lazygit**

Git TUI 终端界面，集成在 toggleterm 中（`<leader>g` 打开 Neogit，lazygit 作为浮动终端）。

```bash
# Ubuntu/Debian
sudo add-apt-repository ppa:lazygit-team/release
sudo apt update
sudo apt install lazygit

# macOS
brew install lazygit

# Arch Linux
pacman -S lazygit

# 或从 GitHub Releases 下载
```

#### 搜索工具

**10. ripgrep**

Telescope 全文搜索（`<leader>sg` live_grep）必需；文件搜索（`<leader>ss`）在无 fd 时也会退回到 ripgrep。

```bash
# Ubuntu/Debian
sudo apt install ripgrep

# macOS
brew install ripgrep

# Arch Linux
pacman -S ripgrep
```

**11. fd（可选）**

Telescope 文件搜索的更快后端；未安装时自动退回到 ripgrep。

```bash
# Ubuntu/Debian
sudo apt install fd-find    # 命令名为 fdfind，telescope 可识别

# macOS
brew install fd
```

### 三、Treesitter 解析器（可选，自动安装）

启动 Neovim 后通过 `:TSUpdate` 自动安装以下语言的语法解析器，无需手动操作：

`lua`、`python`、`c`、`cpp`、`bash`、`json`、`markdown`、`markdown_inline`、`java`、`yaml`

用于语法高亮、代码折叠和缩进。

---

## 快速开始

```bash
# 1. 安装 Neovim 0.11+（lsp.lua 使用 vim.lsp.config/enable 新 API）
# 2. 克隆配置
git clone https://github.com/你的仓库/nvim.git ~/.config/nvim

# 3. 安装手动依赖
sudo apt install jq shfmt ripgrep             # 系统包管理器
uv tool install ruff                          # 或 pip install
uv tool install black
uv tool install debugpy-adapter
uv tool install pytest
npm install -g prettier                       # Markdown 格式化
cargo install stylua                          # Lua 格式化（或 brew/pacman）
# lazygit 见上文安装方式                      # 浮动终端 Git TUI
uv tool install clang-format                  # 可选：当 Mason 安装 clang-format 失败时

# 4. 启动 Neovim，Mason 自动安装剩余 9 个二进制
nvim
```

## 主要快捷键

| 快捷键 | 功能 |
|--------|------|
| `<leader>ss` | 搜索文件 |
| `<leader>sg` | 全文搜索 |
| `<leader>e` | 打开文件浏览器 |
| `<leader>g` | 打开 Neogit |
| `<A-S-f>` | 格式化当前文件 |
| `<leader>o` | 符号大纲 |
| `<leader>md` | Markdown 渲染开关 |
| `<leader>b` | 切换断点 |
| `<F5>` | 继续调试 |
| `<F10>` | 单步跳过 |
| `gd` | 跳转到定义 |
| `gD` | 跳转到声明 |
