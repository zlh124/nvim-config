#!/usr/bin/env bash
#
# 安装离线子模块中预先构建好的 Tree-sitter 解析器和 queries。
#
# - 不需要 nvim-treesitter 插件，也不需要网络。
# - 来源：vendor/offline/parsers/linux-x86_64
# - 目标：${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PARSER_DIR="$ROOT_DIR/vendor/offline/parsers/linux-x86_64"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
SITE_DIR="$DATA_HOME/nvim/site"
PARSERS=(lua python c cpp bash json markdown markdown_inline java yaml)

usage() {
  cat <<EOF
用法: $(basename "$0")

安装到:
  $SITE_DIR
EOF
}

info() { printf '[parsers] %s\n' "$*"; }
die() {
  printf '[error]   %s\n' "$*" >&2
  exit 1
}

for arg in "$@"; do
  case "$arg" in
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

for cmd in cp install mkdir rm; do
  command -v "$cmd" >/dev/null 2>&1 || die "缺少命令: $cmd"
done

for lang in "${PARSERS[@]}"; do
  [[ -f "$PARSER_DIR/parser/$lang.so" ]] || die "缺少 Tree-sitter 解析器: $lang"
  [[ -f "$PARSER_DIR/parser-info/$lang.revision" ]] || die "缺少 parser revision: $lang"
  [[ -d "$PARSER_DIR/queries/$lang" ]] || die "缺少 Tree-sitter queries: $lang"
done

mkdir -p "$SITE_DIR/parser" "$SITE_DIR/parser-info" "$SITE_DIR/queries"
for lang in "${PARSERS[@]}"; do
  install -m 755 "$PARSER_DIR/parser/$lang.so" "$SITE_DIR/parser/$lang.so"
  install -m 644 "$PARSER_DIR/parser-info/$lang.revision" "$SITE_DIR/parser-info/$lang.revision"
  rm -rf -- "$SITE_DIR/queries/$lang"
  cp -a "$PARSER_DIR/queries/$lang" "$SITE_DIR/queries/$lang"
done
if [[ -f "$PARSER_DIR/versions.txt" ]]; then
  install -m 644 "$PARSER_DIR/versions.txt" "$SITE_DIR/parser-info/treesitter-versions.txt"
fi

info "已安装 ${#PARSERS[@]} 个 Tree-sitter 解析器到 $SITE_DIR"
