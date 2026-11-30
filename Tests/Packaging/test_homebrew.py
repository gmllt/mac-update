import importlib.util
import json
from pathlib import Path
import plistlib
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("cask_generator", ROOT / "scripts/update-homebrew-cask.py")
generator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(generator)


class CaskTests(unittest.TestCase):
    def test_complete_bundle_and_cli_declaration(self):
        cask = generator.render("1.2.3", "a" * 64)
        self.assertIn('version "1.2.3"', cask)
        self.assertIn('releases/download/v#{version}/Upmantle-arm64.zip', cask)
        self.assertIn('binary "#{appdir}/Upmantle.app/Contents/MacOS/upmantle"', cask)
        self.assertIn('target: "mac-updater"', cask)
        self.assertNotIn("@VERSION@", cask)
        self.assertNotIn("postflight", cask)
        self.assertNotIn("xattr", cask)

    def test_upmantle_retains_preferences_identity_and_distinct_executables(self):
        with (ROOT / "scripts/Info.plist").open("rb") as handle:
            info = plistlib.load(handle)
        self.assertEqual(info["CFBundleDisplayName"], "Upmantle")
        self.assertEqual(info["CFBundleName"], "Upmantle")
        self.assertEqual(info["CFBundleIdentifier"], "fr.local.mac-updater")
        self.assertNotEqual(info["CFBundleExecutable"].casefold(), "upmantle")
        cask = generator.render("1.2.3", "a" * 64)
        self.assertIn('cask "upmantle"', cask)
        self.assertIn('app "Upmantle.app"', cask)
        self.assertIn('target: "mac-updater"', cask)
        self.assertIn('https://github.com/gmllt/upmantle', cask)

    def test_invalid_input_never_becomes_ruby(self):
        for version in ["v1.0.0", "1.0.0-rc1", '1.0.0";system("id")', "01.0.0"]:
            with self.assertRaises(ValueError):
                generator.render(version, "a" * 64)
        for digest in ["a" * 63, "g" * 64, "A" * 64]:
            with self.assertRaises(ValueError):
                generator.render("1.0.0", digest)

    def test_immutable_versions_and_monotonic_updates(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "Casks/upmantle.rb"
            self.assertTrue(generator.update(output, "1.0.0", "a" * 64))
            self.assertFalse(generator.update(output, "1.0.0", "a" * 64))
            with self.assertRaises(ValueError):
                generator.update(output, "1.0.0", "b" * 64)
            with self.assertRaises(ValueError):
                generator.update(output, "0.9.0", "a" * 64)
            self.assertTrue(generator.update(output, "1.0.1", "b" * 64))

    def test_rename_preserves_other_packages_and_collapses_old_aliases(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "cask_renames.json"
            output.write_text(json.dumps({"other-old": "other-new", "older-updater": "mac-updater"}))
            self.assertTrue(generator.update_renames(output))
            self.assertEqual(json.loads(output.read_text()), {
                "other-old": "other-new", "older-updater": "upmantle", "mac-updater": "upmantle"
            })
            self.assertFalse(generator.update_renames(output))

    def test_rename_rejects_conflicting_or_invalid_metadata(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "cask_renames.json"
            for value in [{"upmantle": "elsewhere"}, {"mac-updater": "elsewhere"}, [], {"old": 3}]:
                output.write_text(json.dumps(value))
                with self.assertRaises(ValueError):
                    generator.update_renames(output)
                self.assertEqual(json.loads(output.read_text()), value)

    def test_first_rename_still_enforces_legacy_release_integrity(self):
        with tempfile.TemporaryDirectory() as directory:
            old = Path(directory) / "mac-updater.rb"
            old.write_text(generator.render("1.3.1", "a" * 64).replace('cask "upmantle"', 'cask "mac-updater"'))
            output = old.with_name("upmantle.rb")
            with self.assertRaises(ValueError):
                generator.update(output, "1.2.0", "a" * 64)
            with self.assertRaises(ValueError):
                generator.update(output, "1.3.1", "b" * 64)
            self.assertFalse(output.exists())
            self.assertTrue(generator.update(output, "1.3.1", "a" * 64))
            self.assertIn('cask "upmantle"', output.read_text())


if __name__ == "__main__":
    unittest.main()
