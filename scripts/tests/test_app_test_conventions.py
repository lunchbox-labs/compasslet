"""New app tests use Swift Testing, and every test configures the shared fakes."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP_TESTS = ROOT / 'AppTests'
FAKES = APP_TESTS / 'Fakes'

# These XCTest files predate the move to Swift Testing and stay as they are. ScreenshotTests
# drives the simulator through XCTest. Don't add to this list: write new tests with Swift Testing.
XCTEST_FILES = frozenset((
    'CarPlayPresentationTests.swift',
    'CompassDiagnosticsTests.swift',
    'DriveSessionControllerTests.swift',
    'HeadingControllerTests.swift',
    'OnboardingStateTests.swift',
    'PhoneLocationControllerTests.swift',
    'ScreenshotTests.swift',
))

TYPE_DECLARATION = re.compile(
    r'^\s*(?:(?:final|private|fileprivate|public|internal|@MainActor)\s+)*'
    r'(?:class|struct|actor)\s+(\w+)\s*(?:<[^>]*>)?\s*:\s*([^{]+)\{', re.MULTILINE)


def conformances(source):
    for name, inherited in TYPE_DECLARATION.findall(source):
        yield name, {item.strip().split('<')[0].removeprefix('@preconcurrency ')
                     for item in inherited.split(',')}


class AppTestConventionTests(unittest.TestCase):
    def test_only_the_listed_files_use_xctest(self):
        for path in sorted(APP_TESTS.rglob('*.swift')):
            with self.subTest(file=str(path.relative_to(ROOT))):
                if re.search(r'^import XCTest$', path.read_text(), re.MULTILINE):
                    self.assertIn(path.name, XCTEST_FILES,
                                  'Write new app tests with Swift Testing (import Testing)')
        for name in XCTEST_FILES:
            with self.subTest(listed=name):
                self.assertTrue((APP_TESTS / name).is_file(),
                                name + ' no longer exists; remove it from XCTEST_FILES')

    def test_sensor_and_system_fakes_live_only_in_the_shared_fakes(self):
        faked = set()
        for path in sorted(FAKES.glob('*.swift')):
            for _, protocols in conformances(path.read_text()):
                faked |= protocols
        faked -= {'NSObject', 'Sendable', 'AnyObject'}
        self.assertTrue(faked, 'AppTests/Fakes declares no fakes')
        for path in sorted(APP_TESTS.glob('*.swift')):
            for name, protocols in conformances(path.read_text()):
                with self.subTest(file=path.name, type=name):
                    self.assertFalse(protocols & faked,
                                     'Configure the fake in AppTests/Fakes rather than adding '
                                     'a private copy of it')


if __name__ == '__main__':
    unittest.main()
