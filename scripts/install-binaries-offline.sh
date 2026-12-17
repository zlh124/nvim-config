#!/usr/bin/env bash
#
# 从仓库内自带的离线包安装全部二进制工具，全程不访问网络。
#
# 离线包位置：vendor/offline/linux-x86_64/tools.tar.xz.part-*
# 安装位置：  ${NVIM_TOOLS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/nvim/tools}
# Tree-sitter：${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site
# Neovim 启动时由 lua/config/path.lua 把安装位置下的 bin 目录加入 PATH。
#
# 注意：运行时尚需要服务器自己提供 Node.js 和 Python 3：
#   - Node.js >= 18：prettier / pyright / JSON LSP / YAML LSP
#   - Python  >= 3.10：black / pytest / debugpy-adapter
# 脚本只安装工具本身，不包含这两个运行时。
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OFFLINE_DIR="$ROOT_DIR/vendor/offline"
BUNDLE_DIR="${NVIM_OFFLINE_BUNDLE:-$OFFLINE_DIR/linux-x86_64}"
PARSER_DIR="$OFFLINE_DIR/parsers/linux-x86_64"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
TOOLS_DIR="${NVIM_TOOLS_DIR:-$DATA_HOME/nvim/tools}"
TOOLS_DIR="${TOOLS_DIR%/}"
SITE_DIR="$DATA_HOME/nvim/site"
TREE_SITTER_PARSERS=(lua python c cpp bash json markdown markdown_inline java yaml)
FORCE=0

usage() {
  cat <<EOF
用法: $(basename "$0") [--force]

  --force   如果目标工具目录已存在，先备份再替换
  --help    显示本帮助

读取的离线包:
  $BUNDLE_DIR/tools.tar.xz.part-*

安装到:
  $TOOLS_DIR

Tree-sitter 解析器安装到:
  $SITE_DIR
EOF
}

info() { printf '[offline] %s\n' "$*"; }
warn() { printf '[warn]    %s\n' "$*" >&2; }
die() {
  printf '[error]   %s\n' "$*" >&2
  exit 1
}

for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    --help | -h)
      usage
      exit 0
      ;;
    *)
      printf '[error]   未知参数: %s\n' "$arg" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ "$(uname -s)" != "Linux" || "$(uname -m)" != "x86_64" ]]; then
  die "离线包仅适用于 Linux x86_64（检测到 $(uname -s) $(uname -m)）"
fi

for cmd in cp install tar xz mktemp sha256sum uname; do
  command -v "$cmd" >/dev/null 2>&1 || die "缺少命令: $cmd"
done

shopt -s nullglob
PARTS=("$BUNDLE_DIR"/tools.tar.xz.part-*)
if (( ${#PARTS[@]} == 0 )); then
  if [[ -f "$BUNDLE_DIR/tools.tar.xz" ]]; then
    PARTS=("$BUNDLE_DIR/tools.tar.xz")
  else
    die "找不到离线包: $BUNDLE_DIR/tools.tar.xz.part-*。如果这是刚克隆的主仓库，请先执行: git submodule update --init --recursive（需要能访问 nvim-offline-tools 仓库）。"
  fi
fi

checksum_file="$BUNDLE_DIR/tools.tar.xz.sha256"
if [[ -f "$checksum_file" ]]; then
  info "校验离线包 SHA256"
  read -r expected_sha _ <"$checksum_file"
  actual_sha="$(cat "${PARTS[@]}" | sha256sum)"
  actual_sha="${actual_sha%% *}"
  if [[ "$actual_sha" != "$expected_sha" ]]; then
    die "离线包校验失败：期望 $expected_sha，实际 $actual_sha"
  fi
else
  warn "缺少校验文件 $checksum_file，跳过 SHA256 校验"
fi

for lang in "${TREE_SITTER_PARSERS[@]}"; do
  [[ -f "$PARSER_DIR/parser/$lang.so" ]] || die "离线包缺少 Tree-sitter 解析器: $lang"
  [[ -f "$PARSER_DIR/parser-info/$lang.revision" ]] || die "离线包缺少 parser revision: $lang"
  [[ -d "$PARSER_DIR/queries/$lang" ]] || die "离线包缺少 Tree-sitter queries: $lang"
done

# 检查可选运行时，不阻止安装；缺失只影响依赖它的工具
if command -v node >/dev/null 2>&1; then
  node_version="$(node -p 'process.versions.node' 2>/dev/null || true)"
  node_major="${node_version%%.*}"
  if [[ "$node_major" =~ ^[0-9]+$ ]] && (( node_major < 18 )); then
    warn "Node.js 版本为 $node_version，建议使用 >= 18（JS 语言服务器可能无法运行）"
  fi
else
  warn "未找到 node：prettier / pyright / JSON LSP / YAML LSP 将无法运行"
fi

if command -v python3 >/dev/null 2>&1; then
  if ! python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)'; then
    warn "Python 版本过低，需要 >= 3.10（black / pytest / debugpy-adapter 可能无法运行）"
  fi
else
  warn "未找到 python3：black / pytest / debugpy-adapter 将无法运行"
fi

PARENT_DIR="$(dirname "$TOOLS_DIR")"
mkdir -p "$PARENT_DIR"

if [[ -e "$TOOLS_DIR" ]]; then
  if [[ "$FORCE" -ne 1 ]]; then
    die "目标目录已存在: $TOOLS_DIR。使用 --force 备份旧目录后重新安装，或设置 NVIM_TOOLS_DIR 指定其他位置。"
  fi
  backup="${TOOLS_DIR}.bak.$(date +%Y%m%d-%H%M%S)"
  mv "$TOOLS_DIR" "$backup"
  info "旧工具目录已备份到 $backup"
fi

WORK_DIR="$(mktemp -d "$PARENT_DIR/.nvim-tools-install.XXXXXX")"
trap 'rm -rf -- "$WORK_DIR"' EXIT

info "解压离线包到 $WORK_DIR"
cat "${PARTS[@]}" | xz -dc | tar -xf - -C "$WORK_DIR"

# 以子模块中的许可证/源码目录为准，避免离线包快照落后于仓库
if [[ -d "$ROOT_DIR/vendor/offline/licenses" ]]; then
  rm -rf -- "$WORK_DIR/licenses"
  cp -a "$ROOT_DIR/vendor/offline/licenses" "$WORK_DIR/licenses"
fi
if [[ -d "$ROOT_DIR/vendor/offline/sources" ]]; then
  rm -rf -- "$WORK_DIR/sources"
  cp -a "$ROOT_DIR/vendor/offline/sources" "$WORK_DIR/sources"
fi
if [[ -f "$ROOT_DIR/vendor/offline/THIRD_PARTY_NOTICES.md" ]]; then
  cp "$ROOT_DIR/vendor/offline/THIRD_PARTY_NOTICES.md" "$WORK_DIR/THIRD_PARTY_NOTICES.md"
fi
if [[ -f "$BUNDLE_DIR/versions.txt" ]]; then
  cp "$BUNDLE_DIR/versions.txt" "$WORK_DIR/VERSIONS.txt"
fi

REQUIRED_COMMANDS=(
  black clang-format clangd codelldb debugpy-adapter fd jq lazygit
  lua-language-server prettier pyright pyright-langserver pytest rg
  ruff shfmt stylua taplo typos-lsp vscode-json-language-server
  yaml-language-server
)
for cmd in "${REQUIRED_COMMANDS[@]}"; do
  [[ -x "$WORK_DIR/bin/$cmd" ]] || die "离线包不完整，缺少可执行文件: $cmd"
done

mv "$WORK_DIR" "$TOOLS_DIR"
trap - EXIT

info "安装 Tree-sitter 解析器到 $SITE_DIR"
mkdir -p "$SITE_DIR/parser" "$SITE_DIR/parser-info" "$SITE_DIR/queries"
for lang in "${TREE_SITTER_PARSERS[@]}"; do
  install -m 755 "$PARSER_DIR/parser/$lang.so" "$SITE_DIR/parser/$lang.so"
  install -m 644 "$PARSER_DIR/parser-info/$lang.revision" "$SITE_DIR/parser-info/$lang.revision"
  rm -rf -- "$SITE_DIR/queries/$lang"
  cp -a "$PARSER_DIR/queries/$lang" "$SITE_DIR/queries/$lang"
done

info "安装完成: $TOOLS_DIR"
info "Tree-sitter 解析器已安装: $SITE_DIR（${#TREE_SITTER_PARSERS[@]} 个解析器）"
info "许可证与第三方声明位于 $TOOLS_DIR/licenses 和 $TOOLS_DIR/THIRD_PARTY_NOTICES.md"
info "重启 Neovim 后，lua/config/path.lua 会自动把 $TOOLS_DIR/bin 加入 PATH。"
