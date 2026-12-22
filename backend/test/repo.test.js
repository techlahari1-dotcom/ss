import test from 'node:test';
import assert from 'node:assert/strict';
import { MemoryRepo } from '../src/repo/memory.js';

test('insert, find, findOne, update, count, remove', async () => {
  const r = new MemoryRepo();
  await r.insert('s', { id: '1', cls: 'A', n: 1 });
  await r.insert('s', { id: '2', cls: 'A', n: 2 });
  await r.insert('s', { id: '3', cls: 'B', n: 3 });
  assert.equal((await r.find('s', { cls: 'A' })).length, 2);
  assert.equal((await r.findOne('s', { id: '3' })).n, 3);
  assert.equal(await r.findOne('s', { id: 'zz' }), null);
  assert.equal(await r.update('s', { cls: 'A' }, { n: 9 }), 2);
  assert.equal((await r.findOne('s', { id: '1' })).n, 9);
  assert.equal(await r.count('s', {}), 3);
  assert.equal(await r.remove('s', { cls: 'B' }), 1);
  assert.equal(await r.count('s', {}), 2);
});
test('$in filter works and returned docs are copies', async () => {
  const r = new MemoryRepo();
  await r.insert('s', { id: '1', k: 'x' }); await r.insert('s', { id: '2', k: 'y' }); await r.insert('s', { id: '3', k: 'z' });
  assert.equal((await r.find('s', { k: { $in: ['x', 'z'] } })).length, 2);
  const d = await r.findOne('s', { id: '1' }); d.k = 'changed';
  assert.equal((await r.findOne('s', { id: '1' })).k, 'x');
});
