import json
from pathlib import Path
import shutil
import subprocess
import tempfile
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

    def test_packaging_accepts_native_and_swiftbuild_resource_layouts(self):
        for layout in ["", "Contents/Resources"]:
            with self.subTest(layout=layout), tempfile.TemporaryDirectory() as directory:
                bundle = Path(directory) / "Resources.bundle"
                for language in ["fr", "en"]:
                    target = bundle / layout / f"{language}.lproj"
                    target.mkdir(parents=True)
                    (target / "Localizable.strings").write_text('"Ready" = "Ready";\n')
                subprocess.run(["bash", str(ROOT / "scripts/validate-localizations.sh"), str(bundle)], check=True, capture_output=True)

    def test_packaging_rejects_missing_localization(self):
        with tempfile.TemporaryDirectory() as directory:
            bundle = Path(directory) / "Resources.bundle"
            (bundle / "fr.lproj").mkdir(parents=True)
            (bundle / "fr.lproj/Localizable.strings").write_text('"Ready" = "Ready";\n')
            result = subprocess.run(["bash", str(ROOT / "scripts/validate-localizations.sh"), str(bundle)], capture_output=True)
            self.assertNotEqual(result.returncode, 0)
