// Loop test: runs the whole suite N times, then a full-size school scenario. Fails on any flake.
import { spawnSync } from 'node:child_process';
import { readdirSync } from 'node:fs';
import { createApp } from '../src/app.js';
import { MemoryRepo } from '../src/repo/memory.js';
import { seedDemo, seedHistory } from '../src/seed.js';

const rounds = Number(process.argv[2] || 5);
const files = readdirSync('test').filter((f) => f.endsWith('.test.js')).map((f) => `test/${f}`);
let failed = 0;
for (let i = 1; i <= rounds; i++) {
  const r = spawnSync('node', ['--test', ...files], { encoding: 'utf8' });
  const m = /# pass (\d+)/.exec(r.stdout || '');
  const ok = r.status === 0;
  console.log(`round ${i}/${rounds}: ${ok ? 'PASS' : 'FAIL'} ${m ? `(${m[1]} tests)` : ''}`);
  if (!ok) { failed++; console.log((r.stdout || '').slice(-1500)); }
}

const repo = new MemoryRepo();
const t0 = Date.now();
const info = await seedDemo(repo, { password: 'Loop1234x', kdfCost: 1024 });
await seedHistory(repo, info);
const app = createApp({ repo, secret: 'x'.repeat(32), kdfCost: 1024 });
const call = (method, path, token, body) => app.handle({ method, path, query: {}, body, headers: token ? { authorization: `Bearer ${token}` } : {}, ip: '1.1.1.1' });
const login = await call('POST', '/auth/login', null, { userId: 'principal', password: 'Loop1234x' });
if (login.status !== 200) { console.log('principal login failed', login.body); process.exit(1); }
const token = login.body.token;
for (const p of ['/students', '/fees', '/dashboard', '/notices', '/timetable', '/classes', '/teachers']) {
  const t = Date.now();
  const res = await call('GET', p, token);
  const ms = Date.now() - t;
  const good = res.status === 200 && res.body.ok && ms < 1500;
  console.log(`large ${p}: ${res.status} ${ms}ms ${good ? 'OK' : 'BAD'}`);
  if (!good) failed++;
}
console.log(`seeded + queried in ${Date.now() - t0}ms`);
console.log(failed ? `LOOP TEST FAILED (${failed})` : 'LOOP TEST PASSED');
process.exit(failed ? 1 : 0);
