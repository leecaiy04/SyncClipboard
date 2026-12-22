import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


class HistoryConfigTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.path = self.root / "SyncClipboard/SyncClipboard.json"
        self.path.parent.mkdir()

    def invoke(self, *args, success=True):
        result = subprocess.run(
            [sys.executable, str(Path(__file__).with_name("history-config.py")), *args],
            env=dict(os.environ, XDG_CONFIG_HOME=str(self.root)),
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        )
        self.assertEqual(result.returncode == 0, success)
        self.assertNotIn(b"private-test-value", result.stdout)

    def test_missing_history_and_restart(self):
        original = {"ConfigVersion": 3, "ServerService": {"SwitchOn": True, "Password": "private-test-value"}}
        content = json.dumps(original).encode()
        self.path.write_bytes(content)
        self.invoke()
        self.assertEqual(self.path.read_bytes(), content)
        self.invoke("--enable-sync")
        expected = dict(original, History={"EnableHistory": True, "EnableSyncHistory": True})
        self.invoke("--enable-sync")
        self.assertEqual(json.loads(self.path.read_bytes()), expected)
        backup, = self.path.parent.glob("SyncClipboard.json.bak-*")
        self.assertEqual(backup.read_bytes(), content)
        self.assertEqual(backup.stat().st_mode & 0o777, 0o600)
        self.assertEqual(self.path.stat().st_mode & 0o777, 0o600)

    def test_server_change_preserves_history_preferences(self):
        for enabled in (True, False):
            config = {"ConfigVersion": 3, "ServerService": {"SwitchOn": True, "Port": 5033},
                      "History": {"EnableHistory": enabled, "EnableSyncHistory": False, "MaxItemCount": 42}}
            self.path.write_text(json.dumps(config))
            self.invoke("--disable-server")
            config["ServerService"]["SwitchOn"] = False
            self.assertEqual(json.loads(self.path.read_bytes()), config)

    def test_refuse_invalid_or_unmigrated_config(self):
        for content in (b"{", b'{"ConfigVersion":2}', b'{"ConfigVersion":3,"History":null}'):
            self.path.write_bytes(content)
            self.invoke("--enable-sync", success=False)
            self.assertEqual(self.path.read_bytes(), content)


if __name__ == "__main__":
    unittest.main()
