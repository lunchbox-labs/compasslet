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


def workflow_commands():
    workflow = (ROOT / '.github/workflows/check.yml').read_text()
    for block in re.findall(r'^ +(?:- )?run: (\|\n(?: {10,}.+\n)+|[^|\n].*)', workflow, re.MULTILINE):
        for line in block.removeprefix('|').splitlines():
            if line.strip():
                yield line.strip()


def normalized(command):
    return re.sub(r' -v$', '', command)


class CheckScriptTests(unittest.TestCase):
    def test_runs_every_command_of_the_check_workflow(self):
        script = (ROOT / 'scripts/check').read_text()
        commands = [command for command in workflow_commands() if command not in CI_ONLY]
        self.assertGreaterEqual(len(commands), 6)
        for command in commands:
            with self.subTest(command=command):
                self.assertIn('step ' + normalized(command) + '\n', script)


if __name__ == '__main__':
    unittest.main()
