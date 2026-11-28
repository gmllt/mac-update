import json
from pathlib import Path
import shutil
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]


@unittest.skipUnless(shutil.which("plutil"), "macOS plutil is required")
class LocalizationResourcesTests(unittest.TestCase):
    def load(self, language):
        path = ROOT / "Sources/MacUpdaterCore/Resources" / f"{language}.lproj/Localizable.strings"
        return json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", str(path)]))

    def test_language_catalogs_have_matching_keys(self):
        self.assertEqual(set(self.load("fr")), set(self.load("en")))

    def test_translations_preserve_argument_placeholders(self):
        for key, translated in self.load("en").items():
            with self.subTest(key=key):
                self.assertEqual(key.count("%@"), translated.count("%@"))
