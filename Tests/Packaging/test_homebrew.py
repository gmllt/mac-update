import importlib.util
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
        self.assertIn('cask "mac-updater"', cask)
        self.assertIn('app "Upmantle.app"', cask)
        self.assertIn('target: "mac-updater"', cask)
        self.assertIn('https://github.com/gmllt/mac-update', cask)

    def test_invalid_input_never_becomes_ruby(self):
        for version in ["v1.0.0", "1.0.0-rc1", '1.0.0";system("id")', "01.0.0"]:
            with self.assertRaises(ValueError):
                generator.render(version, "a" * 64)
        for digest in ["a" * 63, "g" * 64, "A" * 64]:
            with self.assertRaises(ValueError):
                generator.render("1.0.0", digest)

    def test_immutable_versions_and_monotonic_updates(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "Casks/mac-updater.rb"
            self.assertTrue(generator.update(output, "1.0.0", "a" * 64))
            self.assertFalse(generator.update(output, "1.0.0", "a" * 64))
            with self.assertRaises(ValueError):
                generator.update(output, "1.0.0", "b" * 64)
            with self.assertRaises(ValueError):
                generator.update(output, "0.9.0", "a" * 64)
            self.assertTrue(generator.update(output, "1.0.1", "b" * 64))


if __name__ == "__main__":
    unittest.main()
