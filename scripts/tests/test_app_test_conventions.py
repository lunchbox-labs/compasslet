"""New app tests use Swift Testing, and every test configures the shared fakes."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP_TESTS = ROOT / 'AppTests'
FAKES = APP_TESTS / 'Fakes'
APP_DIRECTORIES = ('App', 'Shared', 'Sources', 'CompassActivity')

# These XCTest files predate the move to Swift Testing and keep at most this many XCTest methods.
# ScreenshotTests drives the simulator through XCTest. Don't add files or raise a count: write new
# tests with Swift Testing. Lower a count when you remove tests.
XCTEST_FILES = {
    'CarPlayPresentationTests.swift': 23,
    'CompassDiagnosticsTests.swift': 16,
    'DriveSessionControllerTests.swift': 86,
    'HeadingControllerTests.swift': 14,
    'OnboardingStateTests.swift': 3,
    'PhoneLocationControllerTests.swift': 13,
    'ScreenshotTests.swift': 1,
}

XCTEST_IMPORT = re.compile(r'^\s*(?:@\w+\s+)*import\s+XCTest\b', re.MULTILINE)
# An attribute, whose arguments may hold strings with parentheses, as `@Test("Ends (after) it")`.
ATTRIBUTE = r'@\w+(?:\((?:"(?:[^"\\]|\\.)*"|[^()"])*\))?\s+'
XCTEST_METHOD = re.compile(
    r'^\s*((?:' + ATTRIBUTE + r')*)(?:(?:private|fileprivate|internal|public|final|override'
    r'|nonisolated)\s+)*func test\w*\(', re.MULTILINE)
ATTRIBUTES_AND_MODIFIERS = (
    r'(?:@[\w.]+(?:\([^)]*\))?\s+|(?:private|fileprivate|internal|public|open|final|nonisolated'
    r'|indirect)\s+)*')
TYPE_DECLARATION = re.compile(
    r'^\s*' + ATTRIBUTES_AND_MODIFIERS +
    r'(?:class|struct|actor|enum|extension)\s+([\w.]+)\s*(?:<[^>]*>)?\s*:\s*([^{]+)\{',
    re.MULTILINE)
PROTOCOL_DECLARATION = re.compile(r'^\s*' + ATTRIBUTES_AND_MODIFIERS + r'protocol\s+(\w+)',
                                  re.MULTILINE)


def conformances(source):
    for name, inherited in TYPE_DECLARATION.findall(source):
        inherited = re.sub(r'\bwhere\b.*', '', inherited, flags=re.DOTALL)
        yield name, {re.sub(r'^(?:@\w+\s+)+', '', item.strip()).split('<')[0]
                     for item in inherited.split(',')}


def app_protocols():
    return {name for directory in APP_DIRECTORIES
            for path in (ROOT / directory).rglob('*.swift')
            for name in PROTOCOL_DECLARATION.findall(path.read_text())}


def xctest_methods(source):
    """XCTest methods, leaving out Swift Testing tests whose names also start with `test`."""
    return sum('@Test' not in attributes for attributes in XCTEST_METHOD.findall(source))


def test_files():
    return [path for path in sorted(APP_TESTS.rglob('*.swift')) if FAKES not in path.parents]


class AppTestConventionTests(unittest.TestCase):
    def test_only_the_listed_files_use_xctest(self):
        for path in sorted(APP_TESTS.rglob('*.swift')):
            source = path.read_text()
            with self.subTest(file=str(path.relative_to(ROOT))):
                if XCTEST_IMPORT.search(source):
                    self.assertIn(path.name, XCTEST_FILES,
                                  'Write new app tests with Swift Testing (import Testing)')
                    self.assertLessEqual(xctest_methods(source), XCTEST_FILES[path.name],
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
        faked &= app_protocols()
        self.assertTrue(faked, 'AppTests/Fakes declares no fakes of the app’s protocols')
        for path in test_files():
            for name, protocols in conformances(path.read_text()):
                with self.subTest(file=str(path.relative_to(ROOT)), type=name):
                    self.assertFalse(protocols & faked,
                                     'Configure the fake in AppTests/Fakes rather than adding '
                                     'a private copy of it')

    def test_reads_declarations_with_attributes_and_extensions(self):
        source = '\n'.join((
            '@preconcurrency import XCTest',
            '@Observable final class A: HeadingSensor {}',
            'nonisolated final class B: DriveClock, @unchecked Sendable {}',
            'extension C: TravelLocationSensor where T: Equatable {}',
            'enum D: Equatable {}'))
        self.assertTrue(XCTEST_IMPORT.search(source))
        self.assertEqual(xctest_methods('\n'.join((
            'func testA() {}', '  @MainActor func testB() {}', '  @Test("C")', '  func testC() {}',
            '  @Test("Ends (after) it") func testD() {}'))), 2)
        self.assertEqual(dict(conformances(source)), {
            'A': {'HeadingSensor'}, 'B': {'DriveClock', 'Sendable'},
            'C': {'TravelLocationSensor'}, 'D': {'Equatable'}})


if __name__ == '__main__':
    unittest.main()
