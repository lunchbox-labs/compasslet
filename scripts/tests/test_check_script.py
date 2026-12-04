"""scripts/check runs the same commands as the Check workflow, so a local pass predicts CI."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# Steps that only make sense on a CI runner.
CI_ONLY = (
    'git config --global --add safe.directory "$GITHUB_WORKSPACE"',
    'python3 scripts/ci-scope',
)


RUN = re.compile(r'^(?P<indent> *(?:- )?)run:[ \t]*(?P<value>.*)$')


def run_values(workflow):
    """Each step's `run` value, reading literal (|) and folded (>) block scalars in full."""
    lines = workflow.splitlines()
    index = 0
    while index < len(lines):
        match = RUN.match(lines[index])
        index += 1
        if not match:
            continue
        value = match.group('value').strip()
        if not value.startswith(('|', '>')):
            yield [value]
            continue
        # The block is the lines indented past the step's keys; `- ` counts toward their column.
        key_column = len(match.group('indent'))
        block = []
        while index < len(lines) and (
                not lines[index].strip()
                or len(lines[index]) - len(lines[index].lstrip()) > key_column):
            block.append(lines[index].strip())
            index += 1
        if value.startswith('>'):
            # Folded lines join into one line per paragraph.
            block = [' '.join(paragraph.split('\n'))
                     for paragraph in '\n'.join(block).split('\n\n')]
        yield block


def workflow_commands(workflow=None):
    if workflow is None:
        workflow = (ROOT / '.github/workflows/check.yml').read_text()
    for value in run_values(workflow):
        for line in value:
            if line.strip() and not line.strip().startswith('#'):
                yield line.strip()


def normalized(command):
    return re.sub(r' -v$', '', command)


class CheckScriptTests(unittest.TestCase):
    def test_reads_every_form_of_run(self):
        workflow = '\n'.join((
            'jobs:', '  a:', '    steps:',
            '      - run: one',
            '      - name: Two', '        run: |-', '          two', '', '          three',
            '      - run: >', '          four', '          five',
            '      - run: |+', '          six', '      - uses: x',
            '      - run: |', '          seven', '        shell: bash'))
        self.assertEqual(list(workflow_commands(workflow)),
                         ['one', 'two', 'three', 'four five', 'six', 'seven'])

    def test_runs_every_command_of_the_check_workflow(self):
        script = (ROOT / 'scripts/check').read_text()
        commands = [command for command in workflow_commands() if command not in CI_ONLY]
        self.assertGreaterEqual(len(commands), 6)
        for command in commands:
            with self.subTest(command=command):
                self.assertIn('step ' + normalized(command) + '\n', script)


if __name__ == '__main__':
    unittest.main()
