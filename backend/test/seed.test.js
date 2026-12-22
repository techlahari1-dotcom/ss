import test from 'node:test';
import assert from 'node:assert/strict';
import { setup } from './helpers.js';
import { seedHistory } from '../src/seed.js';
import { MemoryRepo } from '../src/repo/memory.js';
import { seedDemo } from '../src/seed.js';

test('seed builds users, students, teachers and fee rows without plaintext passwords', async () => {
  const { repo, info } = await setup();
  assert.equal(info.students.length, 8);
  assert.equal((await repo.find('users', { role: 'PARENT' })).length, 8);
  assert.equal((await repo.find('fees', {})).length, 8 * 12);
  const users = await repo.find('users', {});
  assert.ok(users.every((u) => u.hash.startsWith('scrypt$') && !u.hash.includes('Test@1234')));
  assert.equal(new Set(users.map((u) => u.hash)).size, users.length);
  assert.equal(new Set(info.students.map((s) => s.admNo)).size, 8);
});
test('seeded timetable has no teacher clashes', async () => {
  const { repo, info } = await setup();
  await seedHistory(repo, info, { now: () => Date.parse('2026-12-22T10:00:00Z') });
  const ps = await repo.find('timetable', {});
  assert.ok(ps.length > 0);
  const seen = new Set();
  for (const p of ps) { const k = `${p.teacherId}|${p.day}|${p.period}`; assert.ok(!seen.has(k), k); seen.add(k); }
});
test('default demo size matches the old system: 20 sections, 200 students', async () => {
  const repo = new MemoryRepo();
  const info = await seedDemo(repo, { password: 'Test@1234', kdfCost: 1024, now: () => Date.parse('2026-12-22T10:00:00Z') });
  assert.equal(info.classes.length, 20);
  assert.equal(info.students.length, 200);
  assert.equal((await repo.find('users', { role: 'TEACHER' })).length, 20);
});
test('seed refuses a weak password', async () => {
  await assert.rejects(() => seedDemo(new MemoryRepo(), { password: 'abc', kdfCost: 1024 }), /password/i);
});

test('seedHistory adds attendance, one exam, notices and homework without breaking rules', async () => {
  const { repo, info, call, login } = await setup();
  await seedHistory(repo, info, { now: () => Date.parse('2026-12-22T10:00:00Z') });
  assert.ok((await repo.count('attendance', {})) >= 2 * 10);
  assert.ok((await repo.count('notices', {})) >= 3);
  const p = await login('principal');
  const ms = await call('GET', '/marksheet', { token: p, query: { class: '7-A', exam: 'Half Yearly' } });
  assert.equal(ms.body.rows.length, 4);
  assert.ok(ms.body.rows.every((r) => r.rank >= 1 && r.percent >= 0 && r.percent <= 100));
  const sundays = (await repo.find('attendance', {})).filter((r) => new Date(r.date + 'T00:00:00Z').getUTCDay() === 0);
  assert.equal(sundays.length, 0);
});

import { seedIfEmpty } from '../src/seed.js';
test('seedIfEmpty seeds an empty database once and never touches existing data', async () => {
  const repo = new MemoryRepo();
  const first = await seedIfEmpty(repo, { password: 'Test@1234', kdfCost: 1024, classes: ['7-A'], studentsPerClass: 2 });
  assert.equal(first.seeded, true);
  const users = (await repo.find('users', {})).length;
  assert.ok(users > 0);
  const second = await seedIfEmpty(repo, { password: 'Other@1234', kdfCost: 1024 });
  assert.equal(second.seeded, false);
  assert.equal((await repo.find('users', {})).length, users);
});
test('seedIfEmpty does nothing without a password', async () => {
  const repo = new MemoryRepo();
  const r = await seedIfEmpty(repo, { password: '' });
  assert.equal(r.seeded, false);
  assert.equal(await repo.count('users', {}), 0);
});
