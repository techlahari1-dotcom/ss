import test from 'node:test';
import assert from 'node:assert/strict';
import { hashPassword, verifyPassword, signToken, verifyToken, checkPasswordPolicy, randomPassword } from '../src/security.js';

test('hashPassword never stores plaintext and uses a fresh salt each time', async () => {
  const a = await hashPassword('Secret@123', 1024);
  const b = await hashPassword('Secret@123', 1024);
  assert.notEqual(a, b);
  assert.ok(!a.includes('Secret@123'));
  assert.match(a, /^scrypt\$/);
});
test('verifyPassword accepts right and rejects wrong password', async () => {
  const h = await hashPassword('Secret@123', 1024);
  assert.equal(await verifyPassword('Secret@123', h), true);
  assert.equal(await verifyPassword('secret@123', h), false);
  assert.equal(await verifyPassword('x', 'garbage'), false);
});
test('token round trip keeps claims', () => {
  const t = signToken({ sub: 'u1', role: 'TEACHER' }, 'k', 1000, 5000);
  const c = verifyToken(t, 'k', 2000);
  assert.equal(c.sub, 'u1'); assert.equal(c.role, 'TEACHER');
});
test('token rejects tampering, wrong key and expiry', () => {
  const t = signToken({ sub: 'u1', role: 'TEACHER' }, 'k', 1000, 5000);
  const [p, s] = t.split('.');
  const forged = Buffer.from(JSON.stringify({ sub: 'u1', role: 'PRINCIPAL', exp: 9e9 })).toString('base64url') + '.' + s;
  assert.equal(verifyToken(forged, 'k', 2000), null);
  assert.equal(verifyToken(t, 'other', 2000), null);
  assert.equal(verifyToken(t, 'k', 7000), null);
  assert.equal(verifyToken('abc', 'k', 2000), null);
});
test('password policy needs 8+ chars with letter and digit', () => {
  assert.equal(checkPasswordPolicy('short1'), false);
  assert.equal(checkPasswordPolicy('allletters'), false);
  assert.equal(checkPasswordPolicy('12345678'), false);
  assert.equal(checkPasswordPolicy('Good1234'), true);
});
test('randomPassword passes the policy and differs each call', () => {
  const a = randomPassword(), b = randomPassword();
  assert.notEqual(a, b); assert.ok(checkPasswordPolicy(a));
});
