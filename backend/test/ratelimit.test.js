import test from 'node:test';
import assert from 'node:assert/strict';
import { RateLimiter } from '../src/ratelimit.js';

test('blocks after max failures and unblocks after the window', () => {
  let t = 0; const r = new RateLimiter({ max: 3, windowMs: 1000, now: () => t });
  for (let i = 0; i < 3; i++) { assert.equal(r.blocked('k'), false); r.fail('k'); }
  assert.equal(r.blocked('k'), true);
  t = 1001; assert.equal(r.blocked('k'), false);
});
test('reset clears the counter and keys are independent', () => {
  const r = new RateLimiter({ max: 2, windowMs: 1000, now: () => 0 });
  r.fail('a'); r.fail('a'); assert.equal(r.blocked('a'), true);
  assert.equal(r.blocked('b'), false);
  r.reset('a'); assert.equal(r.blocked('a'), false);
});
