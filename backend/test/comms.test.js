import test from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';

test('notices respect audience for every role', async () => {
  const { call, login, info } = await setup();
  const p = await login('principal');
  const post = (audience, title) => call('POST', '/notices', { token: p, body: { title, body: 'Details here', audience } });
  for (const [a, t] of [['ALL', 'for all'], ['TEACHERS', 'for teachers'], ['PARENTS', 'for parents'], ['CLASS:7-A', 'for 7-A'], ['CLASS:7-B', 'for 7-B']])
    assert.equal((await post(a, t)).status, 201);
  const titles = async (u) => (await call('GET', '/notices', { token: await login(u) })).body.notices.map((n) => n.title).sort();
  assert.deepEqual(await titles('principal'), ['for 7-A', 'for 7-B', 'for all', 'for parents', 'for teachers']);
  assert.deepEqual(await titles('T01'), ['for 7-A', 'for 7-B', 'for all', 'for teachers']);
  const a = info.students.find((s) => s.class === '7-A');
  assert.deepEqual(await titles(a.admNo), ['for 7-A', 'for all', 'for parents']);
});
test('notices validate audience and only principal or office can post', async () => {
  const { call, login } = await setup();
  const p = await login('office'); const tt = await login('T01');
  assert.equal((await call('POST', '/notices', { token: p, body: { title: 'x', body: 'y', audience: 'EVERYONE' } })).status, 400);
  assert.equal((await call('POST', '/notices', { token: p, body: { title: 'x', body: 'y', audience: 'CLASS:99-Z' } })).status, 400);
  assert.equal((await call('POST', '/notices', { token: p, body: { title: '', body: 'y', audience: 'ALL' } })).status, 400);
  assert.equal((await call('POST', '/notices', { token: tt, body: { title: 'x', body: 'y', audience: 'ALL' } })).status, 403);
});
test('notices are newest first', async () => {
  const { call, login, clock } = await setup(); const p = await login('principal');
  await call('POST', '/notices', { token: p, body: { title: 'old', body: 'b', audience: 'ALL' } });
  clock.advance(60000);
  await call('POST', '/notices', { token: p, body: { title: 'new', body: 'b', audience: 'ALL' } });
  assert.deepEqual((await call('GET', '/notices', { token: p })).body.notices.map((n) => n.title), ['new', 'old']);
});
test('parent and teacher can chat, unread counts and read marking work', async () => {
  const { call, login, info } = await setup();
  const s = info.students.find((x) => x.class === '7-A');
  const pt = await login(s.admNo); const tt = await login('T01');
  assert.equal((await call('POST', '/messages', { token: pt, body: { to: 'T01', text: 'Hello sir' } })).status, 201);
  await call('POST', '/messages', { token: pt, body: { to: 'T01', text: 'Is homework done?' } });
  let th = await call('GET', '/messages/threads', { token: tt });
  assert.equal(th.body.threads.length, 1); assert.equal(th.body.threads[0].unread, 2);
  assert.equal(th.body.threads[0].with.id, s.admNo);
  const conv = await call('GET', '/messages/thread/' + s.admNo, { token: tt });
  assert.deepEqual(conv.body.messages.map((m) => m.text), ['Hello sir', 'Is homework done?']);
  th = await call('GET', '/messages/threads', { token: tt });
  assert.equal(th.body.threads[0].unread, 0);
});
test('parents cannot message other parents; empty or unknown target is rejected', async () => {
  const { call, login, info } = await setup();
  const a = await login(info.students[0].admNo);
  assert.equal((await call('POST', '/messages', { token: a, body: { to: info.students[1].admNo, text: 'hi' } })).status, 403);
  assert.equal((await call('POST', '/messages', { token: a, body: { to: 'T01', text: '   ' } })).status, 400);
  assert.equal((await call('POST', '/messages', { token: a, body: { to: 'ghost', text: 'hi' } })).status, 404);
});
test('threads list never leaks other people\'s conversations', async () => {
  const { call, login, info } = await setup();
  const [s1, s2] = info.students;
  await call('POST', '/messages', { token: await login(s1.admNo), body: { to: 'T01', text: 'private one' } });
  const th = await call('GET', '/messages/threads', { token: await login(s2.admNo) });
  assert.equal(th.body.threads.length, 0);
});
test('homework: teacher posts, parent sees only own class', async () => {
  const { call, login, info } = await setup();
  const tt = await login('T01');
  assert.equal((await call('POST', '/homework', { token: tt, body: { class: '7-A', subject: 'Maths', text: 'Ex 5.2', due: '2026-12-23' } })).status, 201);
  await call('POST', '/homework', { token: tt, body: { class: '7-B', subject: 'Maths', text: 'Ex 6.1', due: '2026-12-24' } });
  const a = info.students.find((s) => s.class === '7-A');
  const r = await call('GET', '/homework', { token: await login(a.admNo) });
  assert.deepEqual(r.body.homework.map((h) => h.text), ['Ex 5.2']);
  assert.equal((await call('POST', '/homework', { token: tt, body: { class: '7-A', subject: 'Maths', text: '', due: '2026-12-23' } })).status, 400);
});
test('teacher leave: apply, principal decides once', async () => {
  const { call, login } = await setup();
  const tt = await login('T02'); const p = await login('principal');
  const r = await call('POST', '/leaves', { token: tt, body: { from: '2026-12-26', to: '2026-12-27', reason: 'Family function' } });
  assert.equal(r.status, 201); assert.equal(r.body.leave.status, 'PENDING');
  assert.equal((await call('POST', '/leaves', { token: tt, body: { from: '2026-12-28', to: '2026-12-27', reason: 'x' } })).status, 400);
  assert.equal((await call('POST', '/leaves/' + r.body.leave.id + '/decision', { token: tt, body: { status: 'APPROVED' } })).status, 403);
  assert.equal((await call('POST', '/leaves/' + r.body.leave.id + '/decision', { token: p, body: { status: 'APPROVED' } })).status, 200);
  assert.equal((await call('POST', '/leaves/' + r.body.leave.id + '/decision', { token: p, body: { status: 'REJECTED' } })).status, 409);
  assert.equal((await call('GET', '/leaves', { token: tt })).body.leaves[0].status, 'APPROVED');
  assert.equal((await call('GET', '/leaves', { token: await login('T01') })).body.leaves.length, 0);
});
test('principal dashboard summarises students, teachers, fees, attendance', async () => {
  const { call, login, info } = await setup();
  const tt = await login('T01');
  const a = info.students.filter((s) => s.class === '7-A');
  await call('POST', '/attendance', { token: tt, body: { class: '7-A', date: '2026-12-22', absent: [a[0].id] } });
  const d = (await call('GET', '/dashboard', { token: await login('principal') })).body;
  assert.equal(d.students, 8); assert.equal(d.teachers, 3);
  assert.equal(d.attendanceToday.present, 3); assert.equal(d.attendanceToday.absent, 1);
  assert.equal(d.attendanceToday.recordedClasses, 1); assert.equal(d.attendanceToday.totalClasses, 2);
  assert.ok(d.fees.due > 0 && d.fees.collected > 0);
  assert.equal((await call('GET', '/dashboard', { token: tt })).status, 403);
});
