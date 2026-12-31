#!/usr/bin/env python3
"""把离线 bundle 解压到当前用户的 Neovim 目录。

用法:
    python3 scripts/import-offline-bundle.py [bundle.tar.xz]

export-offline-bundle.py 会生成外层安装包；解开安装包后，根目录中会有
import-offline-bundle.py 和 nvim-offline-bundle-*.tar.xz，直接运行本脚本即可。

未指定压缩包时，会在当前目录和用户主目录中查找
nvim-offline-bundle-*.tar.xz。目标配置目录和 lazy.nvim 插件目录如果已存在，
会先改名为 .bak.<时间戳> 备份，再替换。
"""

from __future__ import annotations

import argparse
import json
import os
import platform as host_platform
import shutil
import subprocess
import sys
import tarfile
import tempfile
from datetime import datetime
from pathlib import Path

BUNDLE_FORMAT = 1


def current_platform() -> str:
    system = host_platform.system().lower()
    machine = host_platform.machine().lower()
    if system == "linux":
        if machine in {"x86_64", "amd64"}:
            return "linux-x86_64"
        if machine in {"aarch64", "arm64"}:
            return "linux-arm64"
    if system == "windows" and machine in {"amd64", "x86_64"}:
        return "windows-x86_64"
    raise SystemExit(
        f"当前平台不受支持: system={host_platform.system()!r}, "
        f"machine={host_platform.machine()!r}\n"
        "支持: linux-x86_64, linux-arm64, windows-x86_64"
    )


def find_nvim() -> str | None:
    nvim = os.environ.get("NVIM_BIN") or shutil.which("nvim")
    return nvim


def get_nvim_stdpaths(nvim: str) -> tuple[Path, Path] | None:
    lua = (
        "lua print('__NVIM_CONFIG__'..vim.fn.stdpath('config')); "
        "print('__NVIM_DATA__'..vim.fn.stdpath('data'))"
    )
    try:
        result = subprocess.run(
            [nvim, "--headless", "--clean", "-i", "NONE", "-c", lua, "-c", "qa"],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=60,
        )
    except (OSError, subprocess.TimeoutExpired):
        return None
    if result.returncode != 0:
        return None

    config = data = None
    for line in result.stdout.splitlines():
        line = line.rstrip("\r\n")
        if line.startswith("__NVIM_CONFIG__"):
            config = line[len("__NVIM_CONFIG__") :]
        elif line.startswith("__NVIM_DATA__"):
            data = line[len("__NVIM_DATA__") :]
    if not config or not data:
        return None
    return Path(config), Path(data)


def default_target_paths() -> tuple[Path, Path]:
    if os.name == "nt":
        base = Path(os.environ.get("LOCALAPPDATA") or Path.home() / "AppData" / "Local")
        return base / "nvim", base / "nvim-data"
    config_base = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    data_base = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local" / "share")
    return config_base / "nvim", data_base / "nvim"


def find_archive(explicit: str | None, platform: str) -> Path:
    if explicit:
        archive = Path(explicit).expanduser()
        if not archive.is_file():
            raise SystemExit(f"压缩包不存在: {archive}")
        return archive

    expected = f"nvim-offline-bundle-{platform}.tar.xz"
    searched: list[Path] = []
    exact: list[Path] = []
    for directory in (Path.cwd(), Path.home()):
        candidate = directory / expected
        searched.append(candidate)
        if candidate.is_file() and candidate not in exact:
            exact.append(candidate)

    if len(exact) == 1:
        return exact[0]
    if len(exact) > 1:
        raise SystemExit(
            "找到多个同名压缩包，请显式指定路径:\n  "
            + "\n  ".join(str(p) for p in exact)
        )

    matches: list[Path] = []
    for directory in (Path.cwd(), Path.home()):
        for candidate in sorted(directory.glob("nvim-offline-bundle-*.tar.xz")):
            if candidate not in matches:
                matches.append(candidate)
    if len(matches) == 1:
        return matches[0]
    if matches:
        raise SystemExit(
            "找到多个压缩包，请显式指定路径:\n  "
            + "\n  ".join(str(p) for p in matches)
        )
    raise SystemExit(
        "未找到 nvim-offline-bundle-*.tar.xz。\n"
        "请把压缩包放到当前目录、用户主目录，或把路径作为参数传入。"
    )


def read_manifest(archive: Path) -> dict:
    try:
        with tarfile.open(archive, "r:xz") as tf:
            try:
                member = tf.getmember("manifest.json")
            except KeyError:
                names = tf.getnames()
                if "import-offline-bundle.py" in names and any(
                    name.startswith("nvim-offline-bundle-") and name.endswith(".tar.xz")
                    for name in names
                ):
                    raise SystemExit(
                        "这是外层安装包，请先解压它，然后运行根目录中的 "
                        "import-offline-bundle.py。"
                    )
                raise
            fileobj = tf.extractfile(member)
            if fileobj is None:
                raise SystemExit("压缩包中的 manifest.json 不是普通文件")
            manifest = json.load(fileobj)
    except (tarfile.TarError, KeyError, json.JSONDecodeError, OSError) as exc:
        raise SystemExit(f"无法读取压缩包 manifest: {exc}") from exc
    if not isinstance(manifest, dict) or manifest.get("format") != BUNDLE_FORMAT:
        raise SystemExit("压缩包格式版本不受支持")
    if not isinstance(manifest.get("platform"), str):
        raise SystemExit("压缩包 manifest 缺少 platform")
    return manifest


def path_exists(path: Path) -> bool:
    return path.exists() or path.is_symlink()


def remove_path(path: Path) -> None:
    if path.is_dir() and not path.is_symlink():
        shutil.rmtree(path)
    elif path_exists(path):
        path.unlink()


def validate_members(tf: tarfile.TarFile, destination: Path) -> None:
    """为没有 tarfile extraction filter 的旧 Python 做基本路径校验。"""
    dest_real = os.path.realpath(str(destination))
    for member in tf.getmembers():
        name = member.name.replace("\\", "/")
        parts = [part for part in name.split("/") if part]
        if name.startswith("/") or any(part == ".." for part in parts):
            raise SystemExit(f"压缩包包含危险路径: {member.name}")
        if member.issym() or member.islnk():
            target = member.linkname
            if target.startswith("/") or os.path.isabs(target):
                raise SystemExit(f"压缩包包含绝对符号链接: {member.name} -> {target}")
            link_path = os.path.normpath(
                os.path.join(os.path.dirname(name), target)
            )
            if os.path.commonpath([dest_real, os.path.join(dest_real, link_path)]) != dest_real:
                raise SystemExit(f"压缩包符号链接越界: {member.name} -> {target}")
        if not (member.isfile() or member.isdir() or member.issym() or member.islnk()):
            raise SystemExit(f"压缩包包含不支持的文件类型: {member.name}")


def extract_archive(archive: Path, destination: Path) -> None:
    with tarfile.open(archive, "r:xz") as tf:
        if sys.version_info >= (3, 12):
            tf.extractall(destination, filter="data")
        else:
            validate_members(tf, destination)
            tf.extractall(destination)


def make_scripts_executable(config_root: Path) -> None:
    if os.name == "nt":
        return
    scripts = config_root / "scripts"
    if not scripts.is_dir():
        return
    for path in scripts.iterdir():
        if path.is_file() and path.suffix in {".sh", ".py"}:
            path.chmod(path.stat().st_mode | 0o111)


def backup_path(path: Path) -> Path | None:
    if not path_exists(path):
        return None
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    backup = path.with_name(f"{path.name}.bak.{stamp}")
    index = 1
    while path_exists(backup):
        backup = path.with_name(f"{path.name}.bak.{stamp}-{index}")
        index += 1
    shutil.move(str(path), str(backup))
    return backup


def install_extracted(temp_root: Path, config_dir: Path, lazy_dir: Path) -> dict[Path, Path]:
    source_config = temp_root / "config"
    source_lazy = temp_root / "lazy"
    if not source_config.is_dir():
        raise SystemExit("压缩包中缺少 config/ 目录")
    if not source_lazy.is_dir():
        raise SystemExit("压缩包中缺少 lazy/ 目录")

    backups: dict[Path, Path] = {}
    moved: list[Path] = []
    pairs = [(source_config, config_dir), (source_lazy, lazy_dir)]
    try:
        for source, target in pairs:
            target.parent.mkdir(parents=True, exist_ok=True)
            backup = backup_path(target)
            if backup is not None:
                backups[target] = backup
            shutil.move(str(source), str(target))
            moved.append(target)
    except Exception:
        for target in reversed(moved):
            try:
                remove_path(target)
            except OSError:
                pass
        for target, backup in backups.items():
            try:
                if path_exists(backup):
                    remove_path(target)
                    shutil.move(str(backup), str(target))
            except OSError:
                pass
        raise
    return backups


def main() -> int:
    parser = argparse.ArgumentParser(
        description="把离线 bundle 解压到当前用户的 Neovim 配置和插件目录"
    )
    parser.add_argument(
        "archive",
        nargs="?",
        help="nvim-offline-bundle-*.tar.xz；省略时自动在当前目录或用户主目录查找",
    )
    args = parser.parse_args()

    platform = current_platform()
    archive = find_archive(args.archive, platform)
    manifest = read_manifest(archive)
    if manifest["platform"] != platform:
        raise SystemExit(
            f"压缩包目标平台为 {manifest['platform']!r}，"
            f"当前机器平台为 {platform!r}，拒绝导入。"
        )

    nvim = find_nvim()
    if nvim:
        paths = get_nvim_stdpaths(nvim)
    else:
        paths = None
    if paths:
        config_dir, data_dir = paths
    else:
        config_dir, data_dir = default_target_paths()
        if nvim:
            print("警告: 无法通过 nvim 获取 stdpath，使用默认目录", file=sys.stderr)
        else:
            print("警告: 未找到 nvim，使用当前平台的默认 Neovim 目录", file=sys.stderr)
    lazy_dir = data_dir / "lazy"

    # 在 Windows 上，目标目录不能是被当前 shell 占用的工作目录。
    try:
        cwd = Path.cwd().resolve()
    except OSError:
        cwd = None
    if cwd is not None:
        for target in (config_dir, lazy_dir):
            try:
                if cwd == target.resolve() or target.resolve() in cwd.parents:
                    os.chdir(Path.home())
                    break
            except OSError:
                continue

    with tempfile.TemporaryDirectory(prefix="nvim-offline-bundle-") as temp:
        temp_root = Path(temp)
        extract_archive(archive, temp_root)

        config_root = temp_root / "config"
        if not (config_root / "vendor" / "offline" / platform).is_dir():
            raise SystemExit(
                "压缩包内的配置缺少对应平台的离线包: "
                f"vendor/offline/{platform}/"
            )
        if not (config_root / "vendor" / "offline" / "parsers" / platform).is_dir():
            raise SystemExit(
                "压缩包内的配置缺少对应平台的解析器目录: "
                f"vendor/offline/parsers/{platform}/"
            )
        make_scripts_executable(config_root)

        backups = install_extracted(temp_root, config_dir, lazy_dir)

    print(f"配置已解压到: {config_dir}")
    print(f"插件已解压到: {lazy_dir}")
    for target, backup in backups.items():
        print(f"已备份 {target} -> {backup}")

    if platform == "windows-x86_64":
        next_step = r".\scripts\install-binaries-offline.ps1"
    else:
        next_step = "./scripts/install-binaries-offline.sh"
    print()
    print("如果目标机器尚未安装外部工具和 Tree-sitter 解析器，请继续运行:")
    print(f"  cd {config_dir}")
    print(f"  {next_step}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
