// Usage: SEED_PASSWORD=... MONGODB_URI=... node src/seed-cli.js [--reset]
import { MongoRepo } from './repo/mongo.js';
import { seedDemo, seedHistory } from './seed.js';

const uri = process.env.MONGODB_URI; const password = process.env.SEED_PASSWORD;
if (!uri || !password) { console.error('Set MONGODB_URI and SEED_PASSWORD (8+ chars with a letter and a number) first.'); process.exit(1); }
const repo = await MongoRepo.connect(uri, process.env.MONGODB_DB || 'sunrise');
if (await repo.count('users', {})) {
  if (!process.argv.includes('--reset')) { console.error('Database already has users. Re-run with --reset to wipe and reseed.'); await repo.close(); process.exit(1); }
  await repo.db.dropDatabase(); await repo.ensureIndexes();
}
const info = await seedDemo(repo, { password });
await seedHistory(repo, info);
console.log(`Seeded ${info.classes.length} sections, ${info.students.length} students, ${info.teachers.length} teachers.`);
console.log('Logins: principal, office, T01..T20, and ADM-2301.. for parents. All use the SEED_PASSWORD you set.');
await repo.close();
