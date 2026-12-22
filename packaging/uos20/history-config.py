#!/usr/bin/env python3
import argparse
import json
import os
from pathlib import Path
import tempfile


def configure(path, enable_sync=False, disable_server=False):
    if path.is_symlink() or path.stat().st_uid != os.getuid():
        raise ValueError
    original = path.read_bytes()
    config = json.loads(original)
    if not isinstance(config, dict) or config.get("ConfigVersion") != 3:
        raise ValueError
    changes = []
    for section, key, requested in (
        ("History", "EnableHistory", True if enable_sync else None),
        ("History", "EnableSyncHistory", True if enable_sync else None),
        ("ServerService", "SwitchOn", False if disable_server else None),
    ):
        values = config.get(section, {})
        if not isinstance(values, dict) or not isinstance(values.get(key, False), bool):
            raise ValueError
        print(section + "." + key, values.get(key, "missing"))
        if requested is not None and values.get(key, False) != requested:
            changes.append((section, key, requested))
    if not changes:
        return
    for process in Path("/proc").glob("[0-9]*/exe"):
        try:
            executable = os.readlink(process)
        except OSError:
            continue
        if Path(executable).name.startswith("SyncClipboard.Desktop"):
            raise SystemExit("请从托盘退出 SyncClipboard 后重试。")
    for section, key, requested in changes:
        config.setdefault(section, {})[key] = requested
    with tempfile.NamedTemporaryFile(dir=path.parent, prefix="SyncClipboard.json.bak-", delete=False) as backup:
        backup.write(original)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as output:
        temporary = Path(output.name)
        try:
            output.write(json.dumps(config, indent=2, ensure_ascii=False).encode())
            output.flush()
            os.fsync(output.fileno())
            if path.read_bytes() != original:
                raise SystemExit("配置已变化，未覆盖。")
            os.replace(temporary, path)
        finally:
            if temporary.exists():
                temporary.unlink()
    print("已更新，备份文件：", Path(backup.name).name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="只读检查当前用户的 SyncClipboard v3 主配置。")
    parser.add_argument("--enable-sync", action="store_true", help="开启本地历史和历史同步")
    parser.add_argument("--disable-server", action="store_true", help="关闭本机内置服务器")
    args = parser.parse_args()
    folder = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    try:
        configure(folder / "SyncClipboard/SyncClipboard.json", args.enable_sync, args.disable_server)
    except (OSError, ValueError) as error:
        raise SystemExit("请检查配置文件、权限和版本：" + type(error).__name__) from None
