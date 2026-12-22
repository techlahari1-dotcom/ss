import test from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';

const slot = { class: '7-A', day: 'Mon', period: 1, subject: 'Maths', teacherId: 'T01' };

test('add and read a period', async () => {
  const { call, login } = await setup(); const t = await login('principal');
  const r = await call('POST', '/timetable', { token: t, body: slot });
  assert.equal(r.status, 201);
  const g = await call('GET', '/timetable', { token: t, query: { class: '7-A' } });
  assert.equal(g.body.periods.length, 1); assert.equal(g.body.periods[0].subject, 'Maths');
});
test('same teacher in two classes at the same time is a clash', async () => {
  const { call, login } = await setup(); const t = await login('principal');
  await call('POST', '/timetable', { token: t, body: slot });
  const r = await call('POST', '/timetable', { token: t, body: { ...slot, class: '7-B' } });
  assert.equal(r.status, 409); assert.match(r.body.error, /already/i);
});
test('one class cannot have two subjects in one slot', async () => {
  const { call, login } = await setup(); const t = await login('principal');
  await call('POST', '/timetable', { token: t, body: slot });
  assert.equal((await call('POST', '/timetable', { token: t, body: { ...slot, subject: 'Hindi', teacherId: 'T02' } })).status, 409);
});
test('validates day, period and teacher', async () => {
  const { call, login } = await setup(); const t = await login('principal');
  for (const bad of [{ day: 'Sun' }, { period: 0 }, { period: 9 }, { teacherId: 'T99' }, { class: 'zz' }])
    assert.equal((await call('POST', '/timetable', { token: t, body: { ...slot, ...bad } })).status, 400);
});
test('teacher view by teacherId and delete frees the slot', async () => {
  const { call, login } = await setup(); const t = await login('principal');
  const id = (await call('POST', '/timetable', { token: t, body: slot })).body.period.id;
  const tt = await login('T01');
  assert.equal((await call('GET', '/timetable', { token: tt, query: { teacherId: 'T01' } })).body.periods.length, 1);
  assert.equal((await call('DELETE', '/timetable/' + id, { token: t })).status, 200);
  assert.equal((await call('POST', '/timetable', { token: t, body: { ...slot, class: '7-B' } })).status, 201);
});
test('teacher cannot edit the timetable', async () => {
  const { call, login } = await setup(); const t = await login('T01');
  assert.equal((await call('POST', '/timetable', { token: t, body: slot })).status, 403);
});
