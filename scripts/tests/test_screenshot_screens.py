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
EXTENSION = re.compile(r'^\s*(?:(?:private|fileprivate|internal|public)\s+)*extension\s+(\w+)\b',
                       re.MULTILINE)


# Strings and comments, whose braces don't open or close a body.
STRING_OR_COMMENT = re.compile(r'"""(?:[^\\]|\\.)*?"""|"(?:[^"\\\n]|\\.)*"|/\*.*?\*/|//[^\n]*',
                               re.DOTALL)


def body_end(code, start):
    """Where the body whose `{` is at `start` ends, in code with strings and comments blanked."""
    depth = 0
    for index in range(start, len(code)):
        depth += {'{': 1, '}': -1}.get(code[index], 0)
        if depth == 0:
            return index
    return len(code)


def blanked(source):
    return STRING_OR_COMMENT.sub(lambda match: ' ' * len(match.group()), source)


def screen_views(source, view_names):
    """Each view that sets a navigation title, credited to the innermost view, or extension of one
    of `view_names`, around it; None for a title set elsewhere, such as in a view modifier or an
    extension of `View`."""
    code = blanked(source)
    views = []
    extensions = [match for match in EXTENSION.finditer(code) if match.group(1) in view_names]
    for declaration in [*VIEW.finditer(code), *extensions]:
        start = code.index('{', declaration.end())
        views.append((start, body_end(code, start), declaration.group(1)))
    for title in re.finditer(r'\bnavigationTitle\(', code):
        around = [view for view in views if view[0] < title.start() < view[1]]
        yield max(around)[2] if around else None


def screens():
    """Views that set a navigation title, which is what makes a view a screen of its own."""
    paths = sorted((ROOT / 'App').rglob('*.swift'))
    view_names = {match.group(1) for path in paths
                  for match in VIEW.finditer(blanked(path.read_text()))}
    for path in paths:
        for view in dict.fromkeys(screen_views(path.read_text(), view_names)):
            yield path.relative_to(ROOT), view


class ScreenshotScreenTests(unittest.TestCase):
    def test_every_screen_is_rendered_by_the_screenshot_tests(self):
        rendered = SCREENSHOT_TESTS.read_text()
        found = 0
        for path, view in screens():
            found += 1
            with self.subTest(file=str(path), view=view):
                self.assertIsNotNone(view, 'Set a navigation title in its screen’s view or an '
                                     'extension of it, so this test finds the screen')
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

    def test_credits_a_title_to_the_view_around_it(self):
        source = '\n'.join((
            'struct Screen: View {', '  private struct Row: View {',
            '    var body: some View { Text("}") }', '  }',
            '  var body: some View { List { Row() }.navigationTitle("Screen") }', '}',
            'struct Other: View {', '  var body: some View { Text("x") }', '}',
            'extension Other {',
            '  var content: some View { Form {}.navigationTitle("Other") }', '}',
            'struct Titled: ViewModifier {',
            '  func body(content: Content) -> some View { content.navigationTitle("T") }', '}',
            'extension View {',
            '  func titled(_ title: String) -> some View { navigationTitle(title) }', '}'))
        self.assertEqual(list(screen_views(source, {'Screen', 'Row', 'Other'})),
                         ['Screen', 'Other', None, None])


if __name__ == '__main__':
    unittest.main()
