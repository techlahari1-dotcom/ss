import test from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';

test('fee list filters by status and class with totals', async () => {
  const { call, login } = await setup();
  const t = await login('office');
  const due = await call('GET', '/fees', { token: t, query: { status: 'DUE', month: '2026-12' } });
  assert.ok(due.body.fees.length > 0);
  assert.ok(due.body.fees.every((f) => f.status === 'DUE'));
  const cls = await call('GET', '/fees', { token: t, query: { class: '7-A' } });
  assert.ok(cls.body.fees.every((f) => f.class === '7-A'));
  assert.equal(typeof cls.body.totals.paid, 'number');
});
test('collect turns DUE into PAID with sequential receipt numbers', async () => {
  const { call, login } = await setup();
  const t = await login('office');
  const due = (await call('GET', '/fees', { token: t, query: { status: 'DUE' } })).body.fees;
  const r1 = await call('POST', '/fees/' + due[0].id + '/collect', { token: t });
  const r2 = await call('POST', '/fees/' + due[1].id + '/collect', { token: t });
  assert.equal(r1.status, 200); assert.equal(r1.body.fee.status, 'PAID');
  assert.equal(r2.body.receipt.no, r1.body.receipt.no + 1);
  assert.equal(r1.body.receipt.amount, due[0].amount);
});
test('collecting twice is a 409 and does not burn a receipt number', async () => {
  const { call, login } = await setup();
  const t = await login('office');
  const due = (await call('GET', '/fees', { token: t, query: { status: 'DUE' } })).body.fees;
  const a = await call('POST', '/fees/' + due[0].id + '/collect', { token: t });
  assert.equal((await call('POST', '/fees/' + due[0].id + '/collect', { token: t })).status, 409);
  const b = await call('POST', '/fees/' + due[1].id + '/collect', { token: t });
  assert.equal(b.body.receipt.no, a.body.receipt.no + 1);
});
test('upcoming fees can be collected in advance; unknown id is 404', async () => {
  const { call, login } = await setup();
  const t = await login('office');
  const up = (await call('GET', '/fees', { token: t, query: { status: 'UPCOMING' } })).body.fees;
  assert.equal((await call('POST', '/fees/' + up[0].id + '/collect', { token: t })).status, 200);
  assert.equal((await call('POST', '/fees/nope/collect', { token: t })).status, 404);
});
test('teacher and parent cannot collect; parent sees only own child fees', async () => {
  const { call, login, info } = await setup();
  const o = await login('office');
  const due = (await call('GET', '/fees', { token: o, query: { status: 'DUE' } })).body.fees;
  const tt = await login('T01');
  assert.equal((await call('POST', '/fees/' + due[0].id + '/collect', { token: tt })).status, 403);
  const me = info.students[0];
  const p = await login(me.admNo);
  assert.equal((await call('POST', '/fees/' + due[0].id + '/collect', { token: p })).status, 403);
  const list = await call('GET', '/fees', { token: p });
  assert.equal(list.status, 200);
  assert.ok(list.body.fees.length > 0 && list.body.fees.every((f) => f.studentId === me.id));
});
