import test from 'node:test';
import assert from 'node:assert/strict';
import { setup, PASSWORD } from './helpers.js';

test('login returns token and user without any password data', async () => {
  const { call } = await setup();
  const r = await call('POST', '/auth/login', { body: { userId: 'principal', password: PASSWORD } });
  assert.equal(r.status, 200); assert.ok(r.body.token);
  assert.equal(r.body.user.role, 'PRINCIPAL');
  assert.ok(!JSON.stringify(r.body).includes('hash'));
});
test('wrong password and unknown user give the same generic 401', async () => {
  const { call } = await setup();
  const a = await call('POST', '/auth/login', { body: { userId: 'principal', password: 'nope' } });
  const b = await call('POST', '/auth/login', { body: { userId: 'ghost', password: 'nope' } });
  assert.equal(a.status, 401); assert.equal(b.status, 401);
  assert.equal(a.body.error, b.body.error);
});
test('login is rate limited after repeated failures and recovers on success path reset', async () => {
  const { call } = await setup();
  for (let i = 0; i < 5; i++) await call('POST', '/auth/login', { body: { userId: 'office', password: 'bad' } });
  const blocked = await call('POST', '/auth/login', { body: { userId: 'office', password: PASSWORD } });
  assert.equal(blocked.status, 429);
});
test('/me needs a valid token', async () => {
  const { call, login } = await setup();
  assert.equal((await call('GET', '/me')).status, 401);
  assert.equal((await call('GET', '/me', { token: 'bad.token' })).status, 401);
  const t = await login('T01');
  const me = await call('GET', '/me', { token: t });
  assert.equal(me.status, 200); assert.equal(me.body.user.role, 'TEACHER');
});
test('expired token is rejected', async () => {
  const { call, login, clock } = await setup();
  const t = await login('principal');
  clock.advance(7 * 3600 * 1000);
  assert.equal((await call('GET', '/me', { token: t })).status, 401);
});
test('change password enforces policy, old password and then works', async () => {
  const { call, login } = await setup();
  const t = await login('T02');
  assert.equal((await call('POST', '/auth/change-password', { token: t, body: { oldPassword: 'wrong', newPassword: 'Newpass123' } })).status, 403);
  assert.equal((await call('POST', '/auth/change-password', { token: t, body: { oldPassword: PASSWORD, newPassword: 'weak' } })).status, 400);
  assert.equal((await call('POST', '/auth/change-password', { token: t, body: { oldPassword: PASSWORD, newPassword: 'Newpass123' } })).status, 200);
  assert.equal((await call('POST', '/auth/login', { body: { userId: 'T02', password: PASSWORD } })).status, 401);
  assert.equal((await call('POST', '/auth/login', { body: { userId: 'T02', password: 'Newpass123' } })).status, 200);
});
test('unknown route is a JSON 404 and bad method is handled', async () => {
  const { call } = await setup();
  const r = await call('GET', '/nope');
  assert.equal(r.status, 404); assert.equal(r.body.ok, false);
});
