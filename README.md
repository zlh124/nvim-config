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

`vendor/offline` 子模块只包含外部工具和 Tree-sitter 解析器，不包含 Neovim 本体、lazy.nvim 插件目录、Node.js 和 Python 运行时。离线安装需要提前初始化 `vendor/offline` 子模块；如果需要把配置和 lazy 插件一起打包迁移，见下面的“打包迁移”一节。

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

## 打包迁移（配置 + lazy 插件 + 平台离线包）

在联网机器上运行导出脚本，可以一次打包当前 Neovim 配置目录（包含 `vendor/offline`）和 lazy.nvim 插件目录：

```bash
cd ~/.config/nvim
python3 scripts/export-offline-bundle.py linux-x86_64
# 默认输出: ./nvim-offline-installer-linux-x86_64.tar.xz

# 指定压缩包目标文件夹
python3 scripts/export-offline-bundle.py linux-x86_64 ~/bundles
```

平台参数支持：

- `linux-x86_64`（别名 `linux-x86`、`linux-x64`、`linux-amd64`）
- `linux-arm64`（别名 `linux-arm`、`linux-aarch64`）
- `windows-x86_64`（别名 `windows-x86`、`windows-x64`、`win-x86`、`win-x64`）

脚本会先 fetch/checkout `vendor/offline` 子模块到对应平台分支，再用 headless Neovim 执行 `Lazy! install` 和 `Lazy! load all`，最后打包：

- `config/`：当前配置目录，排除 `.git` 和 `__pycache__`
- `lazy/`：完整的 lazy.nvim 插件目录，保留插件的 `.git`

安装包默认写入当前终端的 `pwd`；第二个参数可以指定目标文件夹，该文件夹不存在时会自动创建。输出目录中已有的 `nvim-offline-bundle-*.tar.xz` 和 `nvim-offline-installer-*.tar.xz` 不会被再次打进压缩包。

Windows 目标的压缩包会把插件目录中的符号链接展开为普通文件；Linux 目标保留符号链接。压缩包不包含 Neovim 本体、Node.js、Python，也不包含已经安装到 data 目录的 tools/site；目标机器的离线工具安装仍由平台对应的离线安装脚本完成。

外层安装包的根目录只有两个文件：

```text
import-offline-bundle.py
nvim-offline-bundle-linux-x86_64.tar.xz
```

在目标机器上解压外层安装包，然后直接运行：

```bash
tar -xf nvim-offline-installer-linux-x86_64.tar.xz
python3 import-offline-bundle.py
```

Windows 上可以使用 Windows 10+ 自带的 `tar -xf`，或用 7-Zip 解压安装包。

不传压缩包路径时，脚本会在当前目录和用户主目录查找 `nvim-offline-bundle-*.tar.xz`。导入会校验目标平台，并把现有的配置目录和 lazy 目录改名为 `.bak.<时间戳>` 备份后，再解压到当前用户的 `stdpath("config")` 和 `stdpath("data")/lazy`。Windows 上建议从用户主目录运行，避免目标目录被当前 shell 占用。

导入完成后，如果目标机器尚未安装外部工具和 Tree-sitter 解析器，按对应平台运行：

```bash
cd ~/.config/nvim
./scripts/install-binaries-offline.sh
```

Windows 上运行 `.\scripts\install-binaries-offline.ps1`。离线包已经在 `vendor/offline` 中，无需再切换分支。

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
