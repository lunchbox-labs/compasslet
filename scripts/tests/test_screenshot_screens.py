"""Every app screen has an entry in ScreenshotTests, so captures show it."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCREENSHOT_TESTS = ROOT / 'AppTests/ScreenshotTests.swift'

VIEW = re.compile(r'^(?:struct|final class)\s+(\w+)\s*:\s*(?:[\w.]+,\s*)*View\b', re.MULTILINE)


def screens():
    """Views that set a navigation title, which is what makes a view a screen of its own."""
    for path in sorted((ROOT / 'App').rglob('*.swift')):
        source = path.read_text()
        declarations = list(VIEW.finditer(source))
        for index, declaration in enumerate(declarations):
            end = declarations[index + 1].start() if index + 1 < len(declarations) else len(source)
            if '.navigationTitle(' in source[declaration.end():end]:
                yield path.relative_to(ROOT), declaration.group(1)


class ScreenshotScreenTests(unittest.TestCase):
    def test_every_screen_is_rendered_by_the_screenshot_tests(self):
        rendered = SCREENSHOT_TESTS.read_text()
        found = 0
        for path, view in screens():
            found += 1
            with self.subTest(file=str(path), view=view):
                self.assertRegex(rendered, r'\b' + view + r'\(',
                                 'Add an entry for this screen to ScreenshotTests.screens')
        self.assertGreater(found, 3)


if __name__ == '__main__':
    unittest.main()
