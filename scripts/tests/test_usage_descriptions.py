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



class SettingsBundleTests(unittest.TestCase):
    """The Settings app shows Compasslet's page from App/Settings.bundle, but only a bundle that
    the app target copies and whose specifiers iOS can read."""

    def test_the_app_target_copies_the_settings_bundle(self):
        project = (ROOT / 'Compass.xcodeproj/project.pbxproj').read_text()
        phases = project.split('/* Begin PBXResourcesBuildPhase section */')[1].split(
            '/* End PBXResourcesBuildPhase section */')[0]
        app_phase = next(phase for phase in phases.split('isa = PBXResourcesBuildPhase')
                         if 'Assets.xcassets in Resources' in phase)
        self.assertIn('Settings.bundle in Resources', app_phase)

    def test_every_specifier_has_a_type_and_text(self):
        root = plistlib.loads((ROOT / 'App/Settings.bundle/Root.plist').read_bytes())
        specifiers = root['PreferenceSpecifiers']
        self.assertTrue(specifiers)
        for specifier in specifiers:
            with self.subTest(specifier=specifier):
                self.assertEqual(specifier.get('Type'), 'PSGroupSpecifier')
                self.assertTrue(str(specifier.get('FooterText', '')).strip())


if __name__ == '__main__':
    unittest.main()
