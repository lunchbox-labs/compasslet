"""The app keeps iOS semantic colours: each colour-component initialiser, such as
`Color(red:green:blue:)` or `#colorLiteral`, needs a listed reason."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIRECTORIES = ('App', 'Shared', 'CompassActivity')

# Colour initialisers that take components, called by type name or as `.init` or `self.init`.
COMPONENT_COLOR = re.compile(
    r'(?:\b(?:UI|NS|CG)?Color|\.init)\(\s*(?:\.\w+,\s*)?'
    r'(?:red|hue|white|gray|displayP3Red|srgbRed):|#colorLiteral\(')

# Each file that may give a colour by its components, and why a semantic colour won't do.
ALLOWED = {
    # The dial's north marker is a functional red, distinguished by shape as well as colour.
    'App/Heading/CompassDial.swift': 2,
}


class SemanticColorTests(unittest.TestCase):
    def test_colors_given_by_components_are_listed(self):
        for directory in SOURCE_DIRECTORIES:
            for path in sorted((ROOT / directory).rglob('*.swift')):
                name = str(path.relative_to(ROOT))
                with self.subTest(file=name):
                    count = len(COMPONENT_COLOR.findall(path.read_text()))
                    self.assertLessEqual(
                        count, ALLOWED.get(name, 0),
                        'Use a semantic system colour or an asset catalog colour')

    def test_finds_every_form_of_component_colour(self):
        source = '\n'.join((
            'Color(red: 1, green: 0, blue: 0)', 'Color(.sRGB, white: 0.5)',
            'UIColor(displayP3Red: 1, green: 0, blue: 0, alpha: 1)', 'self.init(.sRGB, red: 1,',
            'let c: Color = .init(\n  hue: 0.1, saturation: 1, brightness: 1)',
            'CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)', '#colorLiteral(red: 1)',
            'Color(uiColor: .systemRed)', 'Color(.systemRed)'))
        self.assertEqual(len(COMPONENT_COLOR.findall(source)), 7)

    def test_listed_files_still_need_their_exception(self):
        for name, allowed in ALLOWED.items():
            with self.subTest(file=name):
                count = len(COMPONENT_COLOR.findall((ROOT / name).read_text()))
                self.assertEqual(count, allowed, 'Update ALLOWED to match the file')


if __name__ == '__main__':
    unittest.main()
