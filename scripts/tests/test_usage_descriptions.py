"""An app that reads a protected resource without its usage description crashes at that call."""
import plistlib
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# The framework whose import shows the app reads the resource, and the key iOS then requires.
REQUIRED = {
    'CoreMotion': 'NSMotionUsageDescription',
    'CoreLocation': 'NSLocationWhenInUseUsageDescription',
}


class UsageDescriptionTests(unittest.TestCase):
    def test_each_protected_framework_the_app_imports_has_its_usage_description(self):
        info = plistlib.loads((ROOT / 'App/Info.plist').read_bytes())
        sources = [path.read_text() for path in (ROOT / 'App').rglob('*.swift')]
        for framework, key in REQUIRED.items():
            with self.subTest(framework=framework):
                imported = any(f'import {framework}\n' in source for source in sources)
                self.assertTrue(imported, f'{framework} is no longer imported; drop it from this test')
                self.assertTrue(str(info.get(key, '')).strip(), f'{key} is missing from App/Info.plist')


if __name__ == '__main__':
    unittest.main()
