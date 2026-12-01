import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { data, Evaluator, Lexer, Parser } from '@actions/expressions';
import { parse } from 'yaml';

const workflow = parse(readFileSync(new URL('../../../.github/workflows/publish.yml', import.meta.url), 'utf8'));
const job = workflow.jobs['release-draft'];

function drafts({ result = 'success', releaseCandidate = true, eventName = 'workflow_dispatch', ref = 'refs/heads/main' }) {
  const tree = new Parser(new Lexer(job.if).lex().tokens, ['github', 'inputs', 'needs'], []).parse();
  const context = JSON.parse(JSON.stringify({
    github: { event_name: eventName, ref },
    inputs: { release_candidate: releaseCandidate },
    needs: { publish: { result } },
  }), data.reviver);
  return new Evaluator(tree, context).evaluate().value;
}

for (const [name, options, expected] of [
  ['an uploaded release candidate from main', {}, true],
  ['a test build', { releaseCandidate: false }, false],
  ['a failed upload', { result: 'failure' }, false],
  ['a cancelled upload', { result: 'cancelled' }, false],
  ['a run from another branch', { ref: 'refs/heads/feature' }, false],
]) {
  test(`${name} drafts a release: ${expected}`, () => {
    assert.equal(Boolean(drafts(options)), expected);
  });
}

test('the draft follows the upload and only it can write releases', () => {
  assert.equal(job.needs, 'publish');
  assert.deepEqual(workflow.permissions, { contents: 'read' });
  assert.deepEqual(job.permissions, { contents: 'write' });
  for (const [name, other] of Object.entries(workflow.jobs)) {
    if (name !== 'release-draft') assert.equal(other.permissions, undefined, name);
  }
});

test('the draft is made from the uploaded commit and build', () => {
  const checkout = job.steps.find(step => step.uses?.startsWith('actions/checkout@'));
  assert.equal(checkout.with.ref, '${{ needs.publish.outputs.source_sha }}');
  assert.equal(checkout.with['persist-credentials'], false);
  const draft = job.steps.find(step => step.run === 'python3 scripts/release_draft.py');
  assert.equal(draft.env.RELEASE_SOURCE_SHA, '${{ needs.publish.outputs.source_sha }}');
  assert.equal(draft.env.RELEASE_BUILD_NUMBER, '${{ needs.publish.outputs.build_number }}');
  assert.equal(draft.env.RELEASE_MARKETING_VERSION, '${{ needs.publish.outputs.marketing_version }}');
});
