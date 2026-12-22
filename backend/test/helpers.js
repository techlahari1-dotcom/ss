import { createApp } from '../src/app.js';
import { MemoryRepo } from '../src/repo/memory.js';
import { seedDemo } from '../src/seed.js';

export const PASSWORD = 'Test@1234';

export async function setup(opts = {}) {
  const repo = new MemoryRepo();
  let t = Date.parse('2026-12-22T10:00:00Z');
  const clock = { now: () => t, advance: (ms) => { t += ms; } };
  const info = await seedDemo(repo, {
    password: PASSWORD, classes: ['7-A', '7-B'], studentsPerClass: 4,
    kdfCost: 1024, now: clock.now,
  });
  const app = createApp({
    repo, secret: 'test-secret', now: clock.now, kdfCost: 1024,
    rateLimit: opts.rateLimit || { max: 5, windowMs: 60_000 },
  });
  const call = (method, path, o = {}) => app.handle({
    method, path, query: o.query || {}, body: o.body,
    headers: o.token ? { authorization: 'Bearer ' + o.token } : {}, ip: o.ip || '9.9.9.9',
  });
  const login = async (userId, password = PASSWORD) => {
    const r = await call('POST', '/auth/login', { body: { userId, password } });
    if (r.status !== 200) throw new Error('login failed for ' + userId + ' ' + JSON.stringify(r.body));
    return r.body.token;
  };
  return { repo, app, call, login, clock, info };
}
