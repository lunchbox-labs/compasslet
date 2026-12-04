"""Every app screen has an entry in ScreenshotTests, so captures show it."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCREENSHOT_TESTS = ROOT / 'AppTests/ScreenshotTests.swift'

# A view's declaration, with any attributes, modifiers and generic parameters.
VIEW = re.compile(
    r'^\s*(?:@[\w.]+(?:\([^)]*\))?\s+|(?:private|fileprivate|internal|public|final)\s+)*'
    r'(?:struct|class)\s+(\w+)\s*(?:<[^>]*>)?\s*:\s*(?:[\w.<>]+,\s*)*View\b', re.MULTILINE)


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
                # The screen is built by name, with arguments or a trailing closure.
                self.assertRegex(rendered, r'\b' + view + r'\s*[({]',
                                 'Add an entry for this screen to ScreenshotTests.screens')
        self.assertGreater(found, 3)

    def test_reads_views_with_attributes_modifiers_and_generics(self):
        source = '\n'.join((
            'private struct A: View {}', '@MainActor struct B: View {}',
            'struct C<Content: View>: View {}', 'final class D: Equatable, View {}',
            'struct E: Equatable {}'))
        self.assertEqual([match.group(1) for match in VIEW.finditer(source)], ['A', 'B', 'C', 'D'])


if __name__ == '__main__':
    unittest.main()
