"""Control labels, navigation titles and section headings use title case."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIRECTORIES = ('App', 'Shared', 'CompassActivity')

# What comes before a string literal that is a visible heading, control label or title. A
# confirmation dialog's title is a question, so it stays in sentence case and isn't listed.
LABEL_PREFIXES = (
    r'\b(?:Button|DisclosureGroup|Label|LabeledContent|Menu|NavigationLink|Picker|Section|Stepper'
    r'|Toggle|alert|navigationTitle)\(\s*',
    r'\baccessibilityAction\(named:\s*',
    # Shortcut actions, their parameters and CarPlay templates.
    r'\btitle: LocalizedStringResource \{\s*',
    r'\btitle:\s*',
)
LABEL = re.compile(r'(?:' + '|'.join(LABEL_PREFIXES) + r')"((?:[^"\\]|\\.)*)"')

# Articles, coordinating conjunctions and short prepositions stay lowercase unless first or last.
MINOR_WORDS = frozenset(
    'a an the and but or nor for so yet as at by in of off on per to up via vs'.split())
# Product names keep their own casing.
PRODUCT_NAMES = frozenset(('iPhone', 'iPad', 'iOS', 'CarPlay', 'VoiceOver', 'watchOS'))


def title_case_problems(label):
    words = [word.strip('“”"‘’()…,.:') for word in label.split()]
    words = [word for word in words if word]
    problems = []
    for index, word in enumerate(words):
        if word in PRODUCT_NAMES or not word[0].isalpha():
            continue
        edge = index in (0, len(words) - 1)
        for part in word.split('-'):
            if not part or not part[0].isalpha():
                continue
            if part.lower() in MINOR_WORDS and not edge:
                if part != part.lower():
                    problems.append(f'“{part}” should be lowercase')
            elif part[0].islower():
                problems.append(f'“{part}” should start with a capital')
    return problems


def labels():
    for directory in SOURCE_DIRECTORIES:
        for path in sorted((ROOT / directory).rglob('*.swift')):
            source = path.read_text()
            for match in LABEL.finditer(source):
                text = match.group(1)
                # Interpolated labels are built from values checked where they're defined.
                if '\\(' in text:
                    continue
                line = source.count('\n', 0, match.start()) + 1
                yield f'{path.relative_to(ROOT)}:{line}', text


class TitleCaseRuleTests(unittest.TestCase):
    def test_examples_from_the_guidance(self):
        for label in ('Custom Text Size', 'Minor Ticks per Quarter', 'Keep the Dial',
                      'Show iPhone Readout', 'About Auto-Stop', 'Every 5 Seconds', 'Motion & Fitness',
                      'Turn It On'):
            with self.subTest(label=label):
                self.assertEqual(title_case_problems(label), [])

    def test_flags_sentence_case_and_capitalized_minor_words(self):
        self.assertEqual(title_case_problems('Custom text size'),
                         ['“text” should start with a capital', '“size” should start with a capital'])
        self.assertEqual(title_case_problems('Minor Ticks Per Quarter'), ['“Per” should be lowercase'])
        self.assertEqual(title_case_problems('Auto-stop'), ['“stop” should start with a capital'])


class UICapitalizationTests(unittest.TestCase):
    def test_visible_labels_use_title_case(self):
        found = 0
        for location, text in labels():
            found += 1
            with self.subTest(location=location, label=text):
                self.assertEqual(title_case_problems(text), [],
                                 'Use title case for headings and control labels (AGENTS.md)')
        self.assertGreater(found, 20)


if __name__ == '__main__':
    unittest.main()
