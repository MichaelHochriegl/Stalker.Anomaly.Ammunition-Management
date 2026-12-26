"""Portable checks for the same tag handling used by GitHub Actions."""
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

from tools import package


class ReleaseTests(unittest.TestCase):
    def test_release_stamp_is_confined_to_zip(self):
        original = {key: (package.ROOT / key).read_bytes() for key in package.FILES}
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            for name, data in original.items():
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(data)
            # The workflow runs full validation and simulation in a separate step.
            with patch.object(package, "ROOT", root), patch.object(package, "validate"), patch.object(package, "exercise"):
                for tag in ("v9.8.7-beta.1", "9.8.7-beta.1", "V9.8.7-beta.1"):
                    target = package.build(release=tag)
                    self.assertEqual(target, root / "dist/Ammunition-Management-v9.8.7-beta.1.zip")
                with ZipFile(target) as release:
                    self.assertEqual(release.namelist(), package.FILES)
                    self.assertIn(b'local VERSION="9.8.7-beta.1"', release.read(package.MAIN))
                    for key, data in original.items():
                        self.assertEqual((root / key).read_bytes(), data)
                        if key != package.MAIN:
                            self.assertEqual(release.read(key), data)
                before = target.read_bytes()
                (root / "README.md").write_text("different content")
                with self.assertRaises(FileExistsError):
                    package.build(release="v9.8.7-beta.1")
                self.assertEqual(target.read_bytes(), before)
                (root / "gamedata/backup.script").touch()
                with self.assertRaises(ValueError):
                    package.build(check=True)

    def test_reject_unsafe_tags(self):
        for tag in ("", "vv1.0.0", "v../escape", "-flag", 'v1"\nprint(1)', "1.0.0/a", "<tag>"):
            with self.subTest(tag=tag), self.assertRaises(ValueError):
                package.release_version(tag)

    def test_source_version_and_player_readme(self):
        files = {package.MAIN: (package.ROOT / package.MAIN).read_bytes()}
        version = package.prepare_version(files, None)
        readme = (package.ROOT / "README.md").read_text()
        self.assertEqual(readme.splitlines()[0], "# Ammunition Management")
        self.assertNotIn(version, readme)
        self.assertNotIn("Ammunition-Management-v", readme)
        self.assertIn("[license](LICENSE)", readme)
        self.assertIn(b'v%s ready', files[package.MAIN])


if __name__ == "__main__":
    unittest.main()
