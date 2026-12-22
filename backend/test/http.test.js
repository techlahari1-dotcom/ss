import test from 'node:test';
import assert from 'node:assert/strict';
import { createApp } from '../src/app.js';
import { MemoryRepo } from '../src/repo/memory.js';
import { seedDemo } from '../src/seed.js';
import { startServer } from '../src/server.js';

async function boot() {
  const repo = new MemoryRepo();
  await seedDemo(repo, { password: 'Test@1234', classes: ['7-A'], studentsPerClass: 2, kdfCost: 1024 });
  const app = createApp({ repo, secret: 's', kdfCost: 1024 });
  const srv = await startServer(app, { port: 0, corsOrigin: 'https://school.example.com' });
  return { srv, base: 'http://127.0.0.1:' + srv.address().port };
}
test('real http: login then /me, with CORS and security headers', async () => {
  const { srv, base } = await boot();
  try {
    const l = await fetch(base + '/auth/login', { method: 'POST', headers: { 'content-type': 'application/json', origin: 'https://school.example.com' }, body: JSON.stringify({ userId: 'principal', password: 'Test@1234' }) });
    assert.equal(l.status, 200);
    assert.equal(l.headers.get('access-control-allow-origin'), 'https://school.example.com');
    assert.equal(l.headers.get('x-content-type-options'), 'nosniff');
    const { token } = await l.json();
    const me = await fetch(base + '/me', { headers: { authorization: 'Bearer ' + token } });
    assert.equal((await me.json()).user.role, 'PRINCIPAL');
    const pre = await fetch(base + '/me', { method: 'OPTIONS', headers: { origin: 'https://school.example.com' } });
    assert.equal(pre.status, 204);
  } finally { srv.close(); }
});
test('real http: broken json is 400 and oversized body is 413', async () => {
  const { srv, base } = await boot();
  try {
    const bad = await fetch(base + '/auth/login', { method: 'POST', headers: { 'content-type': 'application/json' }, body: '{oops' });
    assert.equal(bad.status, 400);
    const big = await fetch(base + '/auth/login', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ x: 'a'.repeat(300_000) }) });
    assert.equal(big.status, 413);
  } finally { srv.close(); }
});
test('real http: health endpoint is public', async () => {
  const { srv, base } = await boot();
  try { const r = await fetch(base + '/health'); assert.equal(r.status, 200); assert.equal((await r.json()).ok, true); }
  finally { srv.close(); }
});
