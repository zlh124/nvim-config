#!/usr/bin/env bash
#
# 一键安装本 Neovim 配置依赖的全部二进制工具。
#
# - 安装到用户目录，不修改系统目录，也不向仓库写入可执行文件。
# - 支持平台：Linux x86_64（WSL2 可用）。
# - 依赖：curl、tar、gzip、uv、Node.js/npm，以及 unzip 或 python3。
# - 如果 vendor/offline 子模块已初始化，还会安装随包的 Tree-sitter 解析器。
#
# 用法：
#   ./scripts/install-binaries.sh            # 跳过已经安装的工具
#   ./scripts/install-binaries.sh --update   # 重新安装 / 升级
#
# 安装目录：
#   ${NVIM_TOOLS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/nvim/tools}/bin
# 该目录会由 lua/config/path.lua 在 Neovim 启动时加入 PATH。
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOLS_DIR="${NVIM_TOOLS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/nvim/tools}"
BIN_DIR="$TOOLS_DIR/bin"
NPM_PREFIX="$TOOLS_DIR/npm"
NPM_PACKAGES=(prettier pyright vscode-langservers-extracted yaml-language-server)
NPM_COMMANDS=(prettier pyright pyright-langserver vscode-json-language-server yaml-language-server)
UPDATE=0

usage() {
  cat <<EOF
用法: $(basename "$0") [--update]

  --update, -u   重新安装并升级所有工具（默认跳过已存在的工具）
  --help, -h     显示本帮助

工具会被安装到:
  $BIN_DIR

如果已初始化 vendor/offline 子模块，Tree-sitter 解析器也会安装到
  ${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site
EOF
}

info() { printf '[install] %s\n' "$*"; }
ok() { printf '[ok]      %s\n' "$*"; }
warn() { printf '[warn]    %s\n' "$*" >&2; }
die() {
  printf '[error]   %s\n' "$*" >&2
  exit 1
}

for arg in "$@"; do
  case "$arg" in
    --update | -u) UPDATE=1 ;;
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
  die "在线安装脚本仅支持 Linux x86_64（检测到 $(uname -s) $(uname -m)）；Linux arm64 请使用离线安装。"
fi

for cmd in curl tar gzip mktemp install npm uv uname; do
  command -v "$cmd" >/dev/null 2>&1 || die "缺少命令: $cmd"
done
if ! command -v unzip >/dev/null 2>&1 && ! command -v python3 >/dev/null 2>&1; then
  die "解压 zip 需要 unzip 或 python3，请先安装其中一个"
fi

mkdir -p "$BIN_DIR"
export PATH="$BIN_DIR:$PATH"

# 让 uv 把工具环境和可执行文件都放到受管目录里
export UV_TOOL_DIR="$TOOLS_DIR/uv-tools"
export UV_TOOL_BIN_DIR="$BIN_DIR"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

have() { [[ -x "$BIN_DIR/$1" ]]; }

fetch() {
  local url="$1" out="$2"
  curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 20 -o "$out" "$url"
}

extract_zip() {
  local archive="$1" dest="$2"
  mkdir -p "$dest"
  if command -v unzip >/dev/null 2>&1; then
    unzip -q -o "$archive" -d "$dest"
  else
    # python 的 zipfile 默认不会保留可执行权限，这里手动恢复
    python3 - "$archive" "$dest" <<'PY'
import os
import sys
import zipfile

archive, dest = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(archive) as zf:
    for info in zf.infolist():
        zf.extract(info, dest)
        mode = (info.external_attr >> 16) & 0o777
        if mode and not info.is_dir():
            os.chmod(os.path.join(dest, info.filename), mode)
PY
  fi
}

latest_tag() {
  local repo="$1" effective
  if ! effective=$(
    curl -fsSLI --max-time 20 --connect-timeout 10 --retry 2 --retry-delay 1 \
      -o /dev/null -w '%{url_effective}' \
      "https://github.com/$repo/releases/latest"
  ); then
    die "无法获取 $repo 的最新版本信息"
  fi
  case "$effective" in
    */releases/tag/*) printf '%s\n' "${effective##*/}" ;;
    *) die "无法从 $repo 解析最新版本号（$effective）" ;;
  esac
}

install_uv_tool() {
  local package="$1" command="$2"
  if have "$command" && [[ $UPDATE -eq 0 ]]; then
    info "跳过 $command（已安装）"
    return 0
  fi
  info "使用 uv 安装 $package"
  if [[ $UPDATE -eq 1 ]]; then
    uv tool install --upgrade "$package"
  else
    uv tool install "$package"
  fi
  have "$command" || die "$package 安装后找不到可执行文件 $command"
  ok "$command"
}

install_npm_tools() {
  local cmd all_present=1
  for cmd in "${NPM_COMMANDS[@]}"; do
    if ! have "$cmd"; then
      all_present=0
      break
    fi
  done
  if [[ $all_present -eq 1 && $UPDATE -eq 0 ]]; then
    info "跳过 prettier / pyright / JSON LSP / YAML LSP（已安装）"
    return 0
  fi

  info "使用 npm 安装 prettier、pyright、vscode-langservers-extracted、yaml-language-server"
  npm install --global --prefix "$NPM_PREFIX" --no-fund --no-audit "${NPM_PACKAGES[@]}"

  for cmd in "${NPM_COMMANDS[@]}"; do
    [[ -e "$NPM_PREFIX/bin/$cmd" ]] || die "npm 安装后找不到 $NPM_PREFIX/bin/$cmd"
    ln -sfnT "../npm/bin/$cmd" "$BIN_DIR/$cmd"
    have "$cmd" || die "无法链接 $cmd 到 $BIN_DIR"
  done
  ok "prettier / pyright / JSON LSP / YAML LSP"
}

install_github_tool() {
  local cmd="$1" repo="$2" asset_tpl="$3" kind="$4" path_tpl="$5" mode="$6"
  if have "$cmd" && [[ $UPDATE -eq 0 ]]; then
    info "跳过 $cmd（已安装）"
    return 0
  fi

  local tag ver asset path url archive
  tag="$(latest_tag "$repo")"
  ver="${tag#v}"
  asset="${asset_tpl//\{tag\}/$tag}"
  asset="${asset//\{ver\}/$ver}"
  path="${path_tpl//\{tag\}/$tag}"
  path="${path//\{ver\}/$ver}"
  url="https://github.com/$repo/releases/download/$tag/$asset"
  archive="$TMP_DIR/$asset"

  info "下载 $cmd ($repo@$tag)"
  fetch "$url" "$archive"

  case "$kind" in
    raw)
      install -m 755 "$archive" "$BIN_DIR/$cmd"
      ;;
    gz)
      gzip -dc "$archive" >"$BIN_DIR/$cmd"
      chmod 755 "$BIN_DIR/$cmd"
      ;;
    tar | zip)
      if [[ "$mode" == "tree" ]]; then
        local dest="$TOOLS_DIR/$cmd"
        rm -rf -- "$dest"
        mkdir -p "$dest"
        if [[ "$kind" == "tar" ]]; then
          tar -xzf "$archive" -C "$dest"
        else
          extract_zip "$archive" "$dest"
        fi
        [[ -e "$dest/$path" ]] || die "$cmd: 压缩包中找不到 $path"
        chmod +x "$dest/$path"
        ln -sfnT "../$cmd/$path" "$BIN_DIR/$cmd"
      else
        local extracted="$TMP_DIR/extract-$cmd"
        rm -rf -- "$extracted"
        mkdir -p "$extracted"
        if [[ "$kind" == "tar" ]]; then
          tar -xzf "$archive" -C "$extracted"
        else
          extract_zip "$archive" "$extracted"
        fi
        [[ -f "$extracted/$path" ]] || die "$cmd: 压缩包中找不到 $path"
        install -m 755 "$extracted/$path" "$BIN_DIR/$cmd"
      fi
      ;;
    *)
      die "$cmd: 未知的压缩类型 $kind"
      ;;
  esac

  have "$cmd" || die "$cmd 安装后不可执行"
  ok "$cmd"
}

info "安装目录: $BIN_DIR"

install_uv_tool ruff ruff
install_uv_tool black black
# debugpy 自带 debugpy-adapter（nvim-dap-python 使用）
install_uv_tool debugpy debugpy-adapter
install_uv_tool pytest pytest
install_uv_tool clang-format clang-format

install_npm_tools

# 字段：命令名|仓库|资源模板|类型|压缩包内路径|安装方式
# 资源模板可用占位符 {tag}（完整 tag，如 v2.7.0）和 {ver}（去掉 v）
GITHUB_TOOLS=(
  "lua-language-server|LuaLS/lua-language-server|lua-language-server-{ver}-linux-x64.tar.gz|tar|bin/lua-language-server|tree"
  "clangd|clangd/clangd|clangd-linux-{ver}.zip|zip|clangd_{ver}/bin/clangd|tree"
  "taplo|tamasfe/taplo|taplo-linux-x86_64.gz|gz|-|file"
  "typos-lsp|tekumara/typos-lsp|typos-lsp-{tag}-x86_64-unknown-linux-musl.tar.gz|tar|typos-lsp|file"
  "codelldb|vadimcn/codelldb|codelldb-linux-x64.vsix|zip|extension/adapter/codelldb|tree"
  "lazygit|jesseduffield/lazygit|lazygit_{ver}_linux_x86_64.tar.gz|tar|lazygit|file"
  "stylua|JohnnyMorganz/StyLua|stylua-linux-x86_64.zip|zip|stylua|file"
  "jq|jqlang/jq|jq-linux-amd64|raw|-|file"
  "shfmt|mvdan/sh|shfmt_{tag}_linux_amd64|raw|-|file"
  "rg|BurntSushi/ripgrep|ripgrep-{ver}-x86_64-unknown-linux-musl.tar.gz|tar|ripgrep-{ver}-x86_64-unknown-linux-musl/rg|file"
  "fd|sharkdp/fd|fd-{tag}-x86_64-unknown-linux-musl.tar.gz|tar|fd-{tag}-x86_64-unknown-linux-musl/fd|file"
)

for spec in "${GITHUB_TOOLS[@]}"; do
  IFS='|' read -r cmd repo asset_tpl kind path_tpl mode <<<"$spec"
  install_github_tool "$cmd" "$repo" "$asset_tpl" "$kind" "$path_tpl" "$mode"
done

if [[ -d "$ROOT_DIR/vendor/offline/parsers/linux-x86_64" && -x "$ROOT_DIR/scripts/install-parsers.sh" ]]; then
  "$ROOT_DIR/scripts/install-parsers.sh"
else
  warn "未找到 vendor/offline/parsers；跳过 Tree-sitter 解析器。请先在联网环境执行 git submodule update --init --recursive，再运行 scripts/install-parsers.sh。"
fi

echo
info "全部完成，可执行文件位于 $BIN_DIR"
info "Neovim 启动时会通过 lua/config/path.lua 自动把该目录加入 PATH。"
info "如果也想在终端直接使用这些命令，可把下面一行加入 shell 配置文件："
printf '  export PATH="%s:$PATH"\n' "$BIN_DIR"
