export class RateLimiter {
  constructor({ max = 5, windowMs = 15 * 60_000, now = Date.now } = {}) {
    this.max = max; this.windowMs = windowMs; this.now = now; this.hits = new Map();
  }
  _live(key) {
    const list = (this.hits.get(key) || []).filter((t) => this.now() - t < this.windowMs);
    if (list.length) this.hits.set(key, list); else this.hits.delete(key);
    return list;
  }
  blocked(key) { return this._live(key).length >= this.max; }
  fail(key) { const l = this._live(key); l.push(this.now()); this.hits.set(key, l); }
  reset(key) { this.hits.delete(key); }
}
