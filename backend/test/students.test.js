import test from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';

test('office lists students by class and searches by name', async () => {
  const { call, login, info } = await setup();
  const t = await login('office');
  const all = await call('GET', '/students', { token: t });
  assert.equal(all.body.students.length, 8);
  const b = await call('GET', '/students', { token: t, query: { class: '7-B' } });
  assert.equal(b.body.students.length, 4);
  assert.ok(b.body.students.every((s) => s.class === '7-B'));
  const name = info.students[0].name.split(' ')[0].toLowerCase();
  const q = await call('GET', '/students', { token: t, query: { q: name } });
  assert.ok(q.body.students.some((s) => s.id === info.students[0].id));
});
test('parent cannot list all students', async () => {
  const { call, login, info } = await setup();
  const t = await login(info.students[0].admNo);
  assert.equal((await call('GET', '/students', { token: t })).status, 403);
});
test('office creates a student, gets a one time login and fee rows', async () => {
  const { call, login, repo } = await setup();
  const t = await login('office');
  const r = await call('POST', '/students', { token: t, body: { name: 'Neha Joshi', class: '7-A', parentName: 'Ravi Joshi', parentPhone: '9876500000' } });
  assert.equal(r.status, 201);
  assert.ok(r.body.login.userId.startsWith('ADM-'));
  assert.ok(r.body.login.tempPassword.length >= 8);
  assert.equal(r.body.student.roll, 5);
  assert.equal((await repo.find('fees', { studentId: r.body.student.id })).length, 12);
  const l = await call('POST', '/auth/login', { body: { userId: r.body.login.userId, password: r.body.login.tempPassword } });
  assert.equal(l.status, 200); assert.equal(l.body.user.role, 'PARENT');
});
test('create student validates input and class', async () => {
  const { call, login } = await setup();
  const t = await login('office');
  assert.equal((await call('POST', '/students', { token: t, body: { name: '', class: '7-A' } })).status, 400);
  assert.equal((await call('POST', '/students', { token: t, body: { name: 'X Y', class: '99-Z', parentName: 'P', parentPhone: '9876500000' } })).status, 400);
  assert.equal((await call('POST', '/students', { token: t, body: { name: 'X Y', class: '7-A', parentName: 'P', parentPhone: '12' } })).status, 400);
});
test('teacher cannot create students', async () => {
  const { call, login } = await setup();
  const t = await login('T01');
  assert.equal((await call('POST', '/students', { token: t, body: { name: 'A B', class: '7-A', parentName: 'P', parentPhone: '9876500000' } })).status, 403);
});
test('parent sees own child only, with attendance and fee summary', async () => {
  const { call, login, info } = await setup();
  const [a, b] = [info.students[0], info.students[1]];
  const t = await login(a.admNo);
  const own = await call('GET', '/students/' + a.id, { token: t });
  assert.equal(own.status, 200);
  assert.ok('attendance' in own.body && 'fees' in own.body);
  assert.equal((await call('GET', '/students/' + b.id, { token: t })).status, 403);
});
test('classes endpoint lists sections with strength', async () => {
  const { call, login } = await setup();
  const t = await login('principal');
  const r = await call('GET', '/classes', { token: t });
  assert.deepEqual(r.body.classes.map((c) => [c.name, c.students]), [['7-A', 4], ['7-B', 4]]);
});
