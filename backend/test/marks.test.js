import test from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';

async function makeExam(env, scores) {
  const { call, login, info } = env;
  const t = await login('T01'); const st = info.students.filter((s) => s.class === '7-A');
  const out = {};
  for (const [subject, per] of Object.entries(scores)) {
    const r = await call('POST', '/tests', { token: t, body: { class: '7-A', subject, type: 'EXAM', exam: 'Half Yearly', max: 100, date: '2026-12-10' } });
    assert.equal(r.status, 201); out[subject] = r.body.test.id;
    const marks = {}; st.forEach((s, i) => { marks[s.id] = per[i]; });
    assert.equal((await call('POST', '/tests/' + r.body.test.id + '/marks', { token: t, body: { marks } })).status, 200);
  }
  return { t, st, out };
}

test('marks are validated against max and class membership', async () => {
  const env = await setup(); const { call, login, info } = env;
  const t = await login('T01'); const a = info.students.filter((s) => s.class === '7-A'); const b = info.students.filter((s) => s.class === '7-B');
  const tid = (await call('POST', '/tests', { token: t, body: { class: '7-A', subject: 'Maths', type: 'WEEKLY', exam: 'Weekly 1', max: 25, date: '2026-12-15' } })).body.test.id;
  const put = (marks) => call('POST', '/tests/' + tid + '/marks', { token: t, body: { marks } });
  assert.equal((await put({ [a[0].id]: 26 })).status, 400);
  assert.equal((await put({ [a[0].id]: -1 })).status, 400);
  assert.equal((await put({ [a[0].id]: 'x' })).status, 400);
  assert.equal((await put({ [b[0].id]: 10 })).status, 400);
  assert.equal((await put({ [a[0].id]: 25, [a[1].id]: 0 })).status, 200);
});
test('test creation validates type and max', async () => {
  const { call, login } = await setup(); const t = await login('T01');
  const mk = (o) => call('POST', '/tests', { token: t, body: { class: '7-A', subject: 'Maths', type: 'WEEKLY', exam: 'W', max: 25, date: '2026-12-15', ...o } });
  assert.equal((await mk({ type: 'QUIZ' })).status, 400);
  assert.equal((await mk({ max: 0 })).status, 400);
  assert.equal((await mk({ class: 'zz' })).status, 400);
});
test('marksheet computes totals, percent, division and ranks with ties', async () => {
  const env = await setup();
  const { t, st } = await makeExam(env, { Maths: [90, 70, 70, 20], Hindi: [90, 70, 70, 20] });
  const r = await env.call('GET', '/marksheet', { token: t, query: { class: '7-A', exam: 'Half Yearly' } });
  assert.equal(r.status, 200);
  const rows = r.body.rows;
  assert.deepEqual(rows.map((x) => x.rank), [1, 2, 2, 4]);
  assert.equal(rows[0].total, 180); assert.equal(rows[0].max, 200); assert.equal(rows[0].percent, 90);
  assert.equal(rows[0].division, 'First'); assert.equal(rows[1].division, 'First');
  assert.equal(rows[3].result, 'FAIL'); assert.equal(rows[3].division, 'Fail');
  assert.equal(rows[0].studentId, st[0].id);
});
test('division boundaries: 60 First, 45 Second, 33 Third', async () => {
  const env = await setup();
  const { t } = await makeExam(env, { Maths: [60, 45, 33, 32] });
  const rows = (await env.call('GET', '/marksheet', { token: t, query: { class: '7-A', exam: 'Half Yearly' } })).body.rows;
  assert.deepEqual(rows.map((x) => x.division), ['First', 'Second', 'Third', 'Fail']);
});
test('failing one subject fails the student even with a good total', async () => {
  const env = await setup();
  const { t } = await makeExam(env, { Maths: [100, 90, 90, 90], Hindi: [100, 20, 90, 90] });
  const rows = (await env.call('GET', '/marksheet', { token: t, query: { class: '7-A', exam: 'Half Yearly' } })).body.rows;
  const failed = rows.find((r) => r.result === 'FAIL');
  assert.ok(failed); assert.equal(failed.division, 'Fail');
});
test('parent sees only own row but with the true class rank', async () => {
  const env = await setup();
  const { st } = await makeExam(env, { Maths: [90, 80, 70, 60] });
  const p = await env.login(st[1].admNo);
  const r = await env.call('GET', '/marksheet', { token: p, query: { class: '7-A', exam: 'Half Yearly' } });
  assert.equal(r.body.rows.length, 1); assert.equal(r.body.rows[0].rank, 2);
  assert.equal((await env.call('GET', '/marksheet', { token: p, query: { class: '7-B', exam: 'Half Yearly' } })).status, 403);
});
test('empty exam gives empty rows, tests list filters by class', async () => {
  const env = await setup(); const t = await env.login('principal');
  assert.deepEqual((await env.call('GET', '/marksheet', { token: t, query: { class: '7-A', exam: 'Nothing' } })).body.rows, []);
  assert.deepEqual((await env.call('GET', '/tests', { token: t, query: { class: '7-A' } })).body.tests, []);
});

test('teacher can read back saved marks for a test; parents cannot', async () => {
  const env = await setup(); const { call, login, info } = env;
  const t = await login('T01'); const a = info.students.filter((s) => s.class === '7-A');
  const tid = (await call('POST', '/tests', { token: t, body: { class: '7-A', subject: 'Maths', type: 'WEEKLY', exam: 'Weekly 1', max: 25, date: '2026-12-15' } })).body.test.id;
  await call('POST', '/tests/' + tid + '/marks', { token: t, body: { marks: { [a[0].id]: 20, [a[1].id]: 0 } } });
  const r = await call('GET', '/tests/' + tid + '/marks', { token: t });
  assert.equal(r.status, 200);
  assert.deepEqual(r.body.marks, { [a[0].id]: 20, [a[1].id]: 0 });
  assert.equal(r.body.test.max, 25);
  assert.equal((await call('GET', '/tests/' + tid + '/marks', { token: await login(a[0].admNo) })).status, 403);
  assert.equal((await call('GET', '/tests/nope/marks', { token: t })).status, 404);
});
