"""The app spells out its GitHub address once, in SourceRepository, and builds other links from it."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIRECTORIES = ('App', 'CompassActivity', 'Shared', 'Sources')
HOME = 'Sources/CompassCore/SourceRepository.swift'

# A string literal naming the repository; comments that link an issue are fine.
ADDRESS = re.compile(r'"[^"\n]*github\.com/lunchbox-labs/compasslet\b[^"\n]*"')


class SourceRepositoryTests(unittest.TestCase):
    def test_only_source_repository_spells_out_the_address(self):
        for directory in SOURCE_DIRECTORIES:
            for path in sorted((ROOT / directory).rglob('*.swift')):
                name = path.relative_to(ROOT).as_posix()
                if name == HOME:
                    continue
                for number, line in enumerate(path.read_text().splitlines(), 1):
                    if line.lstrip().startswith('//'):
                        continue
                    with self.subTest(file=name, line=number):
                        self.assertNotRegex(
                            line, ADDRESS,
                            f'Build GitHub links from SourceRepository in {HOME} instead')

    def test_source_repository_spells_out_the_address(self):
        self.assertRegex((ROOT / HOME).read_text(), ADDRESS)


if __name__ == '__main__':
    unittest.main()
