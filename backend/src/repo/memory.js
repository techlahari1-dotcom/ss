function match(doc, filter) {
  for (const [k, v] of Object.entries(filter || {})) {
    if (v && typeof v === 'object' && !Array.isArray(v) && '$in' in v) { if (!v.$in.includes(doc[k])) return false; }
    else if (doc[k] !== v) return false;
  }
  return true;
}
export class MemoryRepo {
  constructor() { this.cols = new Map(); this.counters = new Map(); }
  _c(name) { if (!this.cols.has(name)) this.cols.set(name, []); return this.cols.get(name); }
  async insert(col, doc) { this._c(col).push(structuredClone(doc)); return structuredClone(doc); }
  async insertMany(col, docs) { for (const d of docs) this._c(col).push(structuredClone(d)); return docs.length; }
  async find(col, filter = {}) { return this._c(col).filter((d) => match(d, filter)).map((d) => structuredClone(d)); }
  async findOne(col, filter = {}) { const d = this._c(col).find((x) => match(x, filter)); return d ? structuredClone(d) : null; }
  async update(col, filter, patch) { let n = 0; for (const d of this._c(col)) if (match(d, filter)) { Object.assign(d, structuredClone(patch)); n++; } return n; }
  async remove(col, filter) { const a = this._c(col); const keep = a.filter((d) => !match(d, filter)); const n = a.length - keep.length; this.cols.set(col, keep); return n; }
  async count(col, filter = {}) { return this._c(col).filter((d) => match(d, filter)).length; }
  async next(name, start = 0) { const v = (this.counters.has(name) ? this.counters.get(name) : start) + 1; this.counters.set(name, v); return v; }
}
