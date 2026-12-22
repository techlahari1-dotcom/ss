// Same interface as MemoryRepo, backed by MongoDB Atlas.
export class MongoRepo {
  constructor(db, client) { this.db = db; this.client = client; }
  static async connect(uri, dbName = 'sunrise') {
    const { MongoClient } = await import('mongodb');
    const client = new MongoClient(uri, { maxPoolSize: 10, serverSelectionTimeoutMS: 8000 });
    await client.connect();
    const repo = new MongoRepo(client.db(dbName), client);
    await repo.ensureIndexes();
    return repo;
  }
  async ensureIndexes() {
    const d = this.db;
    await Promise.all([
      d.collection('users').createIndex({ id: 1 }, { unique: true }),
      d.collection('students').createIndex({ id: 1 }, { unique: true }),
      d.collection('students').createIndex({ class: 1 }),
      d.collection('fees').createIndex({ studentId: 1, month: 1 }),
      d.collection('fees').createIndex({ status: 1, class: 1 }),
      d.collection('attendance').createIndex({ class: 1, date: 1 }, { unique: true }),
      d.collection('marks').createIndex({ testId: 1, studentId: 1 }, { unique: true }),
      d.collection('timetable').createIndex({ class: 1, day: 1, period: 1 }),
      d.collection('messages').createIndex({ pair: 1, seq: 1 }),
    ]);
  }
  async insert(col, doc) { const d = { ...doc }; await this.db.collection(col).insertOne(d); delete d._id; return d; }
  async insertMany(col, docs) { if (!docs.length) return 0; await this.db.collection(col).insertMany(docs.map((d) => ({ ...d }))); return docs.length; }
  async find(col, filter = {}) { return this.db.collection(col).find(filter, { projection: { _id: 0 } }).toArray(); }
  async findOne(col, filter = {}) { return this.db.collection(col).findOne(filter, { projection: { _id: 0 } }); }
  async update(col, filter, patch) { return (await this.db.collection(col).updateMany(filter, { $set: patch })).modifiedCount; }
  async remove(col, filter) { return (await this.db.collection(col).deleteMany(filter)).deletedCount; }
  async count(col, filter = {}) { return this.db.collection(col).countDocuments(filter); }
  async next(name, start = 0) {
    const r = await this.db.collection('counters').findOneAndUpdate(
      { _id: name }, { $inc: { v: 1 }, $setOnInsert: {} }, { upsert: true, returnDocument: 'after' });
    const doc = r && r.value !== undefined ? r.value : r;
    return start + doc.v;
  }
  async close() { await this.client.close(); }
}
