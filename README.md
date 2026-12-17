# nvim 配置

基于 lazy.nvim 的模块化 Neovim 配置，支持 Python、Lua、C/C++、JSON/YAML/TOML 开发。

## 在线安装（有外网）

在线安装脚本目前只支持 Linux x86_64；Windows 请使用下文的离线安装。

用下面的脚本把全部 19 个必需工具（外加可选 `fd`）安装到
`${NVIM_TOOLS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/nvim/tools}/bin`：

```bash
./scripts/install-binaries.sh
```

- 仅支持 Linux x86_64（WSL2 可用）。
- 需要：`curl`、`tar`、`gzip`、`uv`、Node.js/npm，以及 `unzip` 或 `python3`。
- 脚本通过 `uv tool` 安装 ruff / black / debugpy / pytest / clang-format，通过 npm 安装
  prettier / pyright / JSON LSP / YAML LSP，其余工具从 GitHub Releases 官方资源安装。
- 如果已初始化 `vendor/offline` 子模块，脚本还会调用 `scripts/install-parsers.sh` 安装随包的
  Tree-sitter 解析器；未初始化子模块时会跳过并给出提示。
- 默认跳过已有工具；`./scripts/install-binaries.sh --update` 重新安装并升级。
- `lua/config/path.lua` 会在 Neovim 启动时把这个 `bin` 目录加入 `PATH`，不需要改 shell
  配置；Mason 检测到命令已存在时也不会重复下载。
- 想换安装位置可设置 `NVIM_TOOLS_DIR`（安装脚本和 Neovim 读取同一个变量）。

## 离线安装（服务器无外网）

离线包位于独立仓库 `nvim-offline-tools`，主仓库通过 git submodule 挂载在
`vendor/offline`。在能联网的机器上克隆/更新子模块：

```bash
git clone --recurse-submodules https://github.com/你的仓库/nvim.git ~/.config/nvim
# 已经克隆过主仓库时：
git submodule update --init --recursive
```

把包含子模块内容的整个目录复制到服务器后，在服务器上运行（不联网）：

```bash
./scripts/install-binaries-offline.sh
```

- 全程不访问网络，安装到同一个
  `${NVIM_TOOLS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/nvim/tools}`，Neovim 启动时由
  `lua/config/path.lua` 自动注入 `PATH`。
- 需要 Linux x86_64、`tar`、`xz`；另外服务器需自备 Node.js（>= 18）和 Python 3.10+，
  离线包只包含工具本身，不包含这两个运行时。
- 目标工具目录已存在时默认拒绝覆盖；加 `--force` 会先备份旧目录再替换。
- 版本固定在 `vendor/offline/linux-x86_64/versions.txt`；许可证与源码说明见
  [vendor/offline/THIRD_PARTY_NOTICES.md](vendor/offline/THIRD_PARTY_NOTICES.md)。
- 离线包包含二进制工具和 Tree-sitter 解析器；Neovim 0.11+ 本身和 lazy.nvim 插件目录
  不在包内，服务器需要已有这些内容（例如一并复制 `~/.local/share/nvim/lazy`）。

### Windows 离线安装（x86_64）

Windows 使用子模块的 `windows-x86_64` 分支（`main` 已删除，默认分支 `linux-x86_64` 只对应
Linux）。在能联网的机器上初始化子模块后切换分支：

```powershell
git -C vendor/offline fetch origin windows-x86_64
git -C vendor/offline checkout windows-x86_64
```

把包含子模块内容的整个目录复制到 Windows 服务器后运行（不联网）：

```powershell
.\scripts\install-binaries-offline.ps1
```

- 需要 Windows 10+ x86_64、PowerShell 5.1+、Node.js >= 18、Python >= 3.10；不需要
  `tar`/`xz`，也不访问网络。
- 工具安装到 `%LOCALAPPDATA%\nvim-data\tools`（设置 `XDG_DATA_HOME` 时为
  `%XDG_DATA_HOME%\nvim\tools`，也可用 `NVIM_TOOLS_DIR` 覆盖）；解析器安装到
  `%LOCALAPPDATA%\nvim-data\site`（或 `%XDG_DATA_HOME%\nvim\site`）。
- 目标工具目录已存在时默认拒绝覆盖；加 `-Force` 会先备份旧目录再替换。
- 如果 PowerShell 执行策略阻止脚本，可使用：
  `powershell -ExecutionPolicy Bypass -File .\scripts\install-binaries-offline.ps1`
- 版本固定在 `vendor/offline/windows-x86_64/versions.txt`。脚本包含完整的工具、许可证、
  源码和 Tree-sitter 解析器安装逻辑，功能与 Linux 的离线安装脚本一致。

### 离线包内容

`vendor/offline/` 是子模块根目录。其中 `linux-x86_64/` 包含：

- `tools.tar.xz.part-00` ~ `tools.tar.xz.part-03`：四个分片，按文件名顺序拼接后为完整
  工具归档（约 202MB）。
- `tools.tar.xz.sha256`：完整归档的 SHA256，安装脚本会校验。
- `versions.txt`：版本清单。

Windows 分支使用相同的子模块结构，但目录为 `windows-x86_64/`，归档为
`tools.zip.part-00` ~ `tools.zip.part-02`（约 180MB），解析器位于
`parsers/windows-x86_64/`，二进制为 `.dll`。

子模块根目录还包含 `README.md`（离线包说明）、`licenses/`、`sources/`、
`parsers/` 和 `THIRD_PARTY_NOTICES.md`。

归档内包含以下 20 个工具（19 个必需工具 + 可选 `fd`）：

| 工具 | 版本 | 运行时依赖 | 分类 |
|------|------|------------|------|
| pyright | 1.1.414 | Node.js >= 18 | Python LSP |
| vscode-json-language-server | 4.10.0 | Node.js >= 18 | JSON LSP（来自 vscode-langservers-extracted） |
| yaml-language-server | 1.25.0 | Node.js >= 18 | YAML LSP |
| prettier | 3.10.3 | Node.js >= 18 | JSONC / Markdown 格式化 |
| black | 26.10.1 | Python >= 3.10 | Python 格式化 |
| pytest | 9.2.0 | Python >= 3.10 | Python 测试运行器 |
| debugpy-adapter | 1.8.22 | Python >= 3.10 | Python 调试适配器（来自 debugpy） |
| clangd | 23.1.0 | 无额外运行时 | C/C++ LSP |
| clang-format | 23.1.5 | 无额外运行时 | C/C++ 格式化 |
| ruff | 0.17.7 | 无额外运行时 | Python 格式化 / lint |
| lua-language-server | 3.19.4 | 无额外运行时 | Lua LSP |
| taplo | 0.10.0 | 无额外运行时 | TOML LSP / 格式化 |
| typos-lsp | 0.1.59 | 无额外运行时 | 拼写检查 LSP |
| codelldb | 1.12.3 | 无额外运行时 | C/C++/Rust 调试适配器 |
| lazygit | 0.68.0 | 无额外运行时 | Git TUI |
| stylua | 2.7.0 | 无额外运行时 | Lua 格式化 |
| jq | 1.8.2 | 无额外运行时 | JSON 格式化 |
| shfmt | 3.15.0 | 无额外运行时 | Shell 格式化 |
| ripgrep | 16.0.0 | 无额外运行时 | 全文搜索（命令 `rg`） |
| fd | 10.5.2 | 无额外运行时 | 文件搜索 |

归档内也附带 `licenses/`、`sources/` 和 `THIRD_PARTY_NOTICES.md`。

Linux 分支的 `parsers/linux-x86_64/` 和 Windows 分支的 `parsers/windows-x86_64/` 中包含
Tree-sitter 解析器二进制（分别为 `.so` / `.dll`）、queries 和 parser-info 版本元数据，固定到
nvim-treesitter 提交
`4916d6592ede8c07973490d9322f187e07dfefac`，构建时 Neovim 的
tree-sitter `language_version` 为 15：

| 解析器 | 版本 / 提交 |
|--------|-------------|
| lua | 10fe0054734eec83049514ea2e718b2a56acd0c9 |
| python | v0.25.0 |
| c | ae19b676b13bdcc13b7665397e6d9b14975473dd |
| cpp | 8b5b49eb196bec7040441bee33b2c9a4838d6967 |
| bash | a06c2e4415e9bc0346c6b86d401879ffb44058f7 |
| json | 001c28d7a29832b06b0e831ec77845553c89b56d |
| markdown | f969cd3ae3f9fbd4e43205431d0ae286014c05b5 |
| markdown_inline | f969cd3ae3f9fbd4e43205431d0ae286014c05b5 |
| java | e10607b45ff745f5f876bfa3e94fbcc6b44bdc11 |
| yaml | 4463985dfccc640f3d6991e3396a2047610cf5f8 |

Linux 分支由 `scripts/install-parsers.sh` 安装到
`${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site/{parser,parser-info,queries}`，在线和离线
shell 安装脚本都会调用它；Windows 分支由 `scripts/install-binaries-offline.ps1` 安装到
`%LOCALAPPDATA%\nvim-data\site`（或 `%XDG_DATA_HOME%\nvim\site`）。本配置使用 Neovim 内置
tree-sitter，不需要 nvim-treesitter 插件；queries 与 revision 元数据来自 nvim-treesitter
快照，仅用于固定 parser 版本。

## 依赖的二进制工具

本配置共依赖 **19 个二进制工具**（另 1 个可选），分为两类：

### 一、Mason 兜底自动安装（9 个）

运行过安装脚本后这些工具已经存在，Mason 会跳过；未运行脚本时，首次启动 Neovim 仍会由
Mason 自动下载，无需手动操作。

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

> 运行过在线或离线安装脚本后无需再执行本节命令；以下仅作为脚本未覆盖的平台或
> 不使用脚本时的参考。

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

Python 调试适配器（独立二进制，不依赖特定 Python 环境）。新版 `debugpy` 已经自带
`debugpy-adapter` 可执行文件。

```bash
uv tool install debugpy   # 同时提供 debugpy 和 debugpy-adapter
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

### 三、Treesitter 解析器（随离线包提供）

本配置使用 Neovim 内置的 tree-sitter 支持，不依赖 nvim-treesitter 插件。解析器二进制和
queries 随 `vendor/offline` 子模块提供，安装脚本会复制到
`${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site/{parser,parser-info,queries}`。支持的解析器：

`lua`、`python`、`c`、`cpp`、`bash`、`json`、`markdown`、`markdown_inline`、`java`、`yaml`

用于语法高亮和代码折叠；缩进使用 Neovim 自带的 filetype 缩进设置。

---

## 快速开始

```bash
# 1. 安装 Neovim 0.11+（lsp.lua 使用 vim.lsp.config/enable 新 API）
# 2. 克隆配置（含离线包子模块）
git clone --recurse-submodules https://github.com/你的仓库/nvim.git ~/.config/nvim

# 3. 一键安装全部二进制（Linux x86_64）
#    能联网：
~/.config/nvim/scripts/install-binaries.sh
#    不能联网（离线包位于 vendor/offline 子模块中）：
#    ~/.config/nvim/scripts/install-binaries-offline.sh

# 4. 启动 Neovim
nvim
```

Windows x86_64 离线安装：

```powershell
git -C vendor/offline fetch origin windows-x86_64
git -C vendor/offline checkout windows-x86_64
.\scripts\install-binaries-offline.ps1
```

未运行脚本时，Mason 会在首次启动时自动安装 9 个工具；其余 10 个仍需按上一节手动安装。

## 第三方许可证

独立子仓库 `nvim-offline-tools` 按各上游许可证再分发上述二进制和 Tree-sitter 解析器。各工具的主许可证如下；
再分发时请保留对应发行包内的 `LICENSE` / `NOTICE` 等文件。完整说明见
[vendor/offline/THIRD_PARTY_NOTICES.md](vendor/offline/THIRD_PARTY_NOTICES.md)，许可证全文在
`vendor/offline/licenses/`：

| 工具 | 许可证 |
|------|--------|
| pyright | MIT |
| lua-language-server | MIT |
| clangd | Apache-2.0 WITH LLVM-exception |
| vscode-json-language-server（vscode-langservers-extracted） | MIT |
| yaml-language-server | MIT |
| taplo | MIT |
| typos-lsp | MIT |
| clang-format | Apache-2.0 WITH LLVM-exception |
| codelldb | MIT（内含 LLDB 和 Python 3.12） |
| ruff | MIT |
| black | MIT |
| stylua | MPL-2.0 |
| jq | MIT |
| prettier | MIT |
| shfmt | BSD-3-Clause |
| debugpy-adapter（debugpy） | MIT |
| pytest | MIT |
| lazygit | MIT |
| ripgrep | MIT OR Unlicense |
| fd（可选） | MIT OR Apache-2.0 |

Tree-sitter 解析器、queries 及其传递依赖的许可证同样记录在
[vendor/offline/THIRD_PARTY_NOTICES.md](vendor/offline/THIRD_PARTY_NOTICES.md) 的
“Tree-sitter 解析器”章节。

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
