import test from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';

const inClass = (info, c) => info.students.filter((s) => s.class === c);

test('teacher marks attendance and totals are right', async () => {
  const { call, login, info } = await setup();
  const t = await login('T01'); const st = inClass(info, '7-A');
  const r = await call('POST', '/attendance', { token: t, body: { class: '7-A', date: '2026-12-22', absent: [st[0].id] } });
  assert.equal(r.status, 200); assert.equal(r.body.present, 3); assert.equal(r.body.absent, 1);
  const g = await call('GET', '/attendance', { token: t, query: { class: '7-A', date: '2026-12-22' } });
  assert.deepEqual(g.body.record.absent, [st[0].id]);
});
test('saving again for the same day replaces, never duplicates', async () => {
  const { call, login, info, repo } = await setup();
  const t = await login('T01'); const st = inClass(info, '7-A');
  await call('POST', '/attendance', { token: t, body: { class: '7-A', date: '2026-12-22', absent: [st[0].id] } });
  await call('POST', '/attendance', { token: t, body: { class: '7-A', date: '2026-12-22', absent: [] } });
  assert.equal((await repo.find('attendance', { class: '7-A', date: '2026-12-22' })).length, 1);
  assert.equal((await call('GET', '/attendance', { token: t, query: { class: '7-A', date: '2026-12-22' } })).body.record.absent.length, 0);
});
test('rejects future dates, bad dates, unknown class and foreign students', async () => {
  const { call, login, info } = await setup();
  const t = await login('T01'); const b = inClass(info, '7-B');
  const send = (body) => call('POST', '/attendance', { token: t, body });
  assert.equal((await send({ class: '7-A', date: '2026-12-30', absent: [] })).status, 400);
  assert.equal((await send({ class: '7-A', date: 'yesterday', absent: [] })).status, 400);
  assert.equal((await send({ class: '9-Z', date: '2026-12-22', absent: [] })).status, 400);
  assert.equal((await send({ class: '7-A', date: '2026-12-22', absent: [b[0].id] })).status, 400);
});
test('parent cannot mark attendance but can read own child percentage', async () => {
  const { call, login, info } = await setup();
  const tt = await login('T01'); const s = inClass(info, '7-A');
  for (const [d, abs] of [['2026-12-20', [s[0].id]], ['2026-12-21', []], ['2026-12-22', []], ['2026-12-19', [s[0].id]]])
    await call('POST', '/attendance', { token: tt, body: { class: '7-A', date: d, absent: abs } });
  const p = await login(s[0].admNo);
  assert.equal((await call('POST', '/attendance', { token: p, body: { class: '7-A', date: '2026-12-22', absent: [] } })).status, 403);
  const r = await call('GET', '/attendance/student/' + s[0].id, { token: p });
  assert.equal(r.body.total, 4); assert.equal(r.body.present, 2); assert.equal(r.body.percent, 50);
  assert.deepEqual(r.body.absentDates, ['2026-12-19', '2026-12-20']);
  assert.equal((await call('GET', '/attendance/student/' + s[1].id, { token: p })).status, 403);
});
test('student with no records has zero percent, not NaN', async () => {
  const { call, login, info } = await setup();
  const t = await login('principal');
  const r = await call('GET', '/attendance/student/' + info.students[0].id, { token: t });
  assert.equal(r.body.total, 0); assert.equal(r.body.percent, 0);
});
