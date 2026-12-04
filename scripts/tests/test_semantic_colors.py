"""The app keeps iOS semantic colours: a colour given by its components needs a listed reason."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIRECTORIES = ('App', 'Shared', 'CompassActivity')

COMPONENT_COLOR = re.compile(r'\b(?:UI)?Color\((?:\.\w+,\s*)?(?:red|hue|white|displayP3Red):')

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
                        'Use a semantic system colour or an asset catalog colour (DESIGN.md)')

    def test_listed_files_still_need_their_exception(self):
        for name, allowed in ALLOWED.items():
            with self.subTest(file=name):
                count = len(COMPONENT_COLOR.findall((ROOT / name).read_text()))
                self.assertEqual(count, allowed, 'Update ALLOWED to match the file')


if __name__ == '__main__':
    unittest.main()
