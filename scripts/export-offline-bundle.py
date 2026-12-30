#!/usr/bin/env python3
"""在联网机器上打包 Neovim 配置、离线工具子模块和 lazy.nvim 插件。

用法:
    python3 scripts/export-offline-bundle.py linux-x86_64

脚本会：
1. 把 vendor/offline 子模块切换到目标平台分支；
2. 用 headless nvim 安装并加载全部插件；
3. 把配置目录（不含 .git）和 lazy.nvim 插件目录打包为
   ~/nvim-offline-bundle-<platform>.tar.xz。
"""

from __future__ import annotations

import argparse
import io
import json
import os
import platform as host_platform
import shutil
import subprocess
import sys
import tarfile
import time
from datetime import datetime, timezone
from pathlib import Path

BUNDLE_FORMAT = 1

PLATFORM_ALIASES = {
    "linux-x86_64": "linux-x86_64",
    "linux-x86": "linux-x86_64",
    "linux-x86-64": "linux-x86_64",
    "linux-x64": "linux-x86_64",
    "linux-amd64": "linux-x86_64",
    "linux-arm64": "linux-arm64",
    "linux-arm": "linux-arm64",
    "linux-aarch64": "linux-arm64",
    "windows-x86_64": "windows-x86_64",
    "windows-x86": "windows-x86_64",
    "windows-x86-64": "windows-x86_64",
    "windows-x64": "windows-x86_64",
    "windows-amd64": "windows-x86_64",
    "win-x86_64": "windows-x86_64",
    "win-x86": "windows-x86_64",
    "win-x64": "windows-x86_64",
    "windows": "windows-x86_64",
    "win": "windows-x86_64",
}

PLATFORM_HELP = """目标平台:
  linux-x86_64   （别名: linux-x86, linux-x64, linux-amd64）
  linux-arm64    （别名: linux-arm, linux-aarch64）
  windows-x86_64 （别名: windows-x86, windows-x64, win-x86, win-x64）"""


def normalize_platform(parts: list[str]) -> str:
    raw = "-".join(parts).strip().lower().replace("_", "-").replace(" ", "-")
    raw = "-".join(part for part in raw.split("-") if part)
    platform = PLATFORM_ALIASES.get(raw)
    if not platform:
        raise SystemExit(
            f"不支持的平台: {' '.join(parts)!r}\n\n{PLATFORM_HELP}"
        )
    return platform


def find_nvim() -> str:
    nvim = os.environ.get("NVIM_BIN") or shutil.which("nvim")
    if not nvim:
        raise SystemExit("未在 PATH 中找到 nvim，可用环境变量 NVIM_BIN 指定 Neovim 路径")
    return nvim


def find_git() -> str:
    git = os.environ.get("GIT_BIN") or shutil.which("git")
    if not git:
        raise SystemExit("未在 PATH 中找到 git")
    return git


def run(cmd: list[str], *, cwd: Path | None = None, capture: bool = False) -> subprocess.CompletedProcess:
    print("+", " ".join(cmd), flush=True)
    return subprocess.run(
        cmd,
        cwd=str(cwd) if cwd else None,
        capture_output=capture,
        text=True,
        encoding="utf-8",
        errors="replace",
    )


def get_nvim_stdpaths(nvim: str) -> tuple[Path, Path]:
    lua = (
        "lua print('__NVIM_CONFIG__'..vim.fn.stdpath('config')); "
        "print('__NVIM_DATA__'..vim.fn.stdpath('data'))"
    )
    result = run(
        [nvim, "--headless", "--clean", "-i", "NONE", "-c", lua, "-c", "qa"],
        capture=True,
    )
    if result.returncode != 0:
        raise SystemExit(
            "无法通过 headless nvim 获取 stdpath:\n"
            f"{result.stdout}{result.stderr}"
        )

    config = data = None
    for line in result.stdout.splitlines():
        line = line.rstrip("\r\n")
        if line.startswith("__NVIM_CONFIG__"):
            config = line[len("__NVIM_CONFIG__") :]
        elif line.startswith("__NVIM_DATA__"):
            data = line[len("__NVIM_DATA__") :]
    if not config or not data:
        raise SystemExit(f"无法解析 Neovim stdpath 输出:\n{result.stdout}")
    return Path(config), Path(data)


def same_path(a: Path, b: Path) -> bool:
    return os.path.normcase(os.path.realpath(str(a))) == os.path.normcase(
        os.path.realpath(str(b))
    )


def run_git(git: str, repo: Path, *args: str, check: bool = True) -> subprocess.CompletedProcess:
    result = run([git, "-C", str(repo), *args], capture=True)
    if result.stdout.strip():
        print(result.stdout.rstrip())
    if result.stderr.strip():
        print(result.stderr.rstrip(), file=sys.stderr)
    if check and result.returncode != 0:
        raise SystemExit(f"git 命令失败: {' '.join(args)}")
    return result


def ensure_submodule(git: str, config_dir: Path) -> Path:
    offline_dir = config_dir / "vendor" / "offline"
    if not (offline_dir / ".git").exists():
        print("子模块尚未初始化，尝试初始化 vendor/offline ...", flush=True)
        run_git(git, config_dir, "submodule", "update", "--init", "--recursive")
    if not (offline_dir / ".git").exists():
        raise SystemExit(
            "vendor/offline 不是已初始化的 git 子模块，无法切换平台分支。"
            "请在联网机器上确认仓库包含 vendor/offline 子模块。"
        )

    inside = run_git(git, offline_dir, "rev-parse", "--is-inside-work-tree", check=False)
    if inside.returncode != 0 or inside.stdout.strip() != "true":
        raise SystemExit("vendor/offline 不是有效的 git 工作树")

    status = run_git(git, offline_dir, "status", "--porcelain", check=False)
    if status.stdout.strip():
        raise SystemExit(
            "vendor/offline 有未提交的修改，请先清理后再运行打包脚本:\n"
            f"{status.stdout.rstrip()}"
        )
    return offline_dir


def switch_submodule(git: str, offline_dir: Path, branch: str) -> None:
    run_git(git, offline_dir, "fetch", "origin", branch)

    local_branch = run_git(
        git, offline_dir, "show-ref", "--verify", "--quiet", f"refs/heads/{branch}", check=False
    )
    if local_branch.returncode == 0:
        run_git(git, offline_dir, "checkout", branch)
    else:
        run_git(git, offline_dir, "checkout", "-b", branch, "--track", f"origin/{branch}")

    # 如果本地分支落后于远端，则快进；若已经分叉则直接报错，避免静默覆盖本地提交。
    run_git(git, offline_dir, "merge", "--ff-only", f"origin/{branch}")

    current = run_git(git, offline_dir, "branch", "--show-current", check=False)
    if current.stdout.strip() != branch:
        raise SystemExit(
            f"子模块切换失败: 当前分支为 {current.stdout.strip()!r}，期望 {branch!r}"
        )

    if not (offline_dir / branch).is_dir():
        raise SystemExit(f"平台分支 {branch} 中缺少目录 {branch}/")
    if not (offline_dir / "parsers" / branch).is_dir():
        raise SystemExit(f"平台分支 {branch} 中缺少目录 parsers/{branch}/")

    print(f"vendor/offline 已切换到 {branch}", flush=True)


def run_lazy(nvim: str, config_dir: Path, lazy_command: str) -> None:
    lua = (
        "local ok, err = pcall(vim.cmd, 'Lazy! %s'); "
        "if not ok then io.stderr:write('Lazy %s 失败: ' .. tostring(err) .. '\\n'); "
        "vim.cmd('cquit 1') end"
    ) % (lazy_command, lazy_command)
    result = run(
        [nvim, "--headless", "-i", "NONE", "-c", f"lua {lua}", "-c", "qa!"],
        cwd=config_dir,
    )
    if result.returncode != 0:
        raise SystemExit(f"headless nvim 执行 Lazy! {lazy_command} 失败")


def check_plugins_installed(lazy_dir: Path, config_dir: Path) -> int:
    if not lazy_dir.is_dir():
        raise SystemExit(f"未找到 lazy.nvim 插件目录: {lazy_dir}")
    if not (lazy_dir / "lazy.nvim").is_dir():
        raise SystemExit(f"插件目录中缺少 lazy.nvim: {lazy_dir / 'lazy.nvim'}")

    lock_file = config_dir / "lazy-lock.json"
    if not lock_file.is_file():
        raise SystemExit(f"未找到 lazy-lock.json: {lock_file}")
    lock = json.loads(lock_file.read_text(encoding="utf-8"))
    missing = [name for name in lock if not (lazy_dir / name).is_dir()]
    if missing:
        raise SystemExit(
            "以下插件尚未安装，请检查 headless nvim 输出:\n  "
            + "\n  ".join(missing)
        )
    print(f"已确认 {len(lock)} 个插件目录存在", flush=True)
    return len(lock)


def add_tree(
    tar: tarfile.TarFile,
    src: Path,
    arcname: str,
    *,
    excluded_names: set[str],
    dereference: bool,
    seen: set[str],
) -> None:
    if src.name in excluded_names:
        return

    if src.is_symlink() and not dereference:
        tar.add(src, arcname=arcname, recursive=False)
        return

    if src.is_dir():
        real = os.path.realpath(str(src))
        if dereference and real in seen:
            raise SystemExit(f"检测到符号链接目录循环: {src}")
        seen.add(real)
        tar.add(src, arcname=arcname, recursive=False)
        for child in sorted(src.iterdir(), key=lambda p: p.name):
            add_tree(
                tar,
                child,
                f"{arcname}/{child.name}",
                excluded_names=excluded_names,
                dereference=dereference,
                seen=seen,
            )
        seen.remove(real)
        return

    tar.add(src, arcname=arcname, recursive=False)


def write_manifest(tar: tarfile.TarFile, manifest: dict) -> None:
    payload = json.dumps(manifest, ensure_ascii=False, indent=2).encode("utf-8")
    info = tarfile.TarInfo("manifest.json")
    info.size = len(payload)
    info.mode = 0o644
    info.mtime = int(time.time())
    tar.addfile(info, io.BytesIO(payload))


def create_bundle(
    output: Path,
    config_dir: Path,
    lazy_dir: Path,
    target_platform: str,
    branch: str,
    plugin_count: int,
) -> None:
    manifest = {
        "format": BUNDLE_FORMAT,
        "platform": target_platform,
        "submodule_branch": branch,
        "created_at": datetime.now(timezone.utc).isoformat(),
        "source_host": {
            "system": host_platform.system(),
            "machine": host_platform.machine(),
        },
        "plugin_count": plugin_count,
    }

    # Windows 对符号链接支持有限；为 Windows 打包时把符号链接展开成实际内容。
    dereference = target_platform == "windows-x86_64"
    partial = output.with_name(output.name + ".part")
    output.parent.mkdir(parents=True, exist_ok=True)

    print(f"打包中: {output}", flush=True)
    try:
        with tarfile.open(
            partial,
            "w:xz",
            format=tarfile.PAX_FORMAT,
            dereference=dereference,
        ) as tar:
            write_manifest(tar, manifest)
            add_tree(
                tar,
                config_dir,
                "config",
                excluded_names={".git", "__pycache__"},
                dereference=dereference,
                seen=set(),
            )
            add_tree(
                tar,
                lazy_dir,
                "lazy",
                excluded_names=set(),
                dereference=dereference,
                seen=set(),
            )
        os.replace(partial, output)
    finally:
        if partial.exists():
            partial.unlink()

    size_mb = output.stat().st_size / 1024 / 1024
    print(f"打包完成: {output} ({size_mb:.1f} MiB)", flush=True)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="打包 Neovim 配置、离线工具子模块和 lazy.nvim 插件",
        epilog=PLATFORM_HELP,
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    parser.add_argument("platform", nargs="+", help="目标平台，例如 linux-x86_64")
    args = parser.parse_args()

    target_platform = normalize_platform(args.platform)
    branch = target_platform
    nvim = find_nvim()
    git = find_git()

    nvim_config, nvim_data = get_nvim_stdpaths(nvim)
    config_dir = Path(__file__).resolve().parents[1]
    if not same_path(config_dir, nvim_config):
        raise SystemExit(
            "当前脚本所在仓库不是 Neovim 正在使用的配置目录，拒绝打包:\n"
            f"  脚本所在仓库: {config_dir}\n"
            f"  Neovim 配置目录: {nvim_config}\n"
            "请在当前生效的 Neovim 配置仓库中运行该脚本。"
        )

    lazy_dir = nvim_data / "lazy"
    offline_dir = ensure_submodule(git, config_dir)
    switch_submodule(git, offline_dir, branch)

    run_lazy(nvim, config_dir, "install")
    run_lazy(nvim, config_dir, "load all")
    plugin_count = check_plugins_installed(lazy_dir, config_dir)

    output = Path.home() / f"nvim-offline-bundle-{target_platform}.tar.xz"
    for source_dir in (config_dir, lazy_dir):
        try:
            output.resolve().relative_to(source_dir.resolve())
        except ValueError:
            continue
        raise SystemExit(
            f"输出压缩包不能位于要打包的目录内: {output}\n"
            f"请调整 HOME 或运行环境，避免把压缩包打进配置/插件目录。"
        )

    create_bundle(
        output,
        config_dir,
        lazy_dir,
        target_platform,
        branch,
        plugin_count,
    )
    print("下一步: 把该压缩包复制到目标机器，运行 scripts/import-offline-bundle.py 导入。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
