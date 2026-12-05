"""AGENTS.md links the shared Lunchbox Labs agent guidance, which GitHub doesn't inherit."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GUIDANCE = 'https://github.com/lunchbox-labs/.github/blob/main/agent-guidance/'
DOCUMENTS = ('common', 'workflows', 'ios-apps', 'agent-tooling')


class AgentGuidanceTests(unittest.TestCase):
    def test_agents_md_links_the_org_guidance(self):
        text = (ROOT / 'AGENTS.md').read_text()
        for document in DOCUMENTS:
            with self.subTest(document=document):
                self.assertIn(f']({GUIDANCE}{document}.md)', text,
                              'Keep the links to the org agent guidance in AGENTS.md')


if __name__ == '__main__':
    unittest.main()
