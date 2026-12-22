import test from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';

test('staff can list teachers, with no password data', async () => {
  const { call, login } = await setup();
  const r = await call('GET', '/teachers', { token: await login('principal') });
  assert.equal(r.status, 200);
  assert.deepEqual(r.body.teachers.map((t) => t.id), ['T01', 'T02', 'T03']);
  assert.ok(r.body.teachers.every((t) => t.name && t.subject));
  assert.ok(!JSON.stringify(r.body).includes('hash'));
});
test('parents cannot list teachers', async () => {
  const { call, login, info } = await setup();
  assert.equal((await call('GET', '/teachers', { token: await login(info.students[0].admNo) })).status, 403);
});
test('parent contacts are school staff only', async () => {
  const { call, login, info } = await setup();
  const r = await call('GET', '/contacts', { token: await login(info.students[0].admNo) });
  assert.equal(r.status, 200);
  assert.ok(r.body.contacts.length >= 5);
  assert.ok(r.body.contacts.every((c) => c.role !== 'PARENT'));
});
test('staff contacts exclude self, support search and never expose hashes', async () => {
  const { call, login, info } = await setup();
  const t = await login('T01');
  const all = await call('GET', '/contacts', { token: t });
  assert.ok(all.body.contacts.every((c) => c.id !== 'T01'));
  const one = await call('GET', '/contacts', { token: t, query: { q: info.students[2].admNo.toLowerCase() } });
  assert.equal(one.body.contacts.length, 1); assert.equal(one.body.contacts[0].id, info.students[2].admNo);
  assert.ok(!JSON.stringify(all.body).includes('hash'));
});
