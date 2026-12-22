import { createApp } from './app.js';
import { startServer } from './server.js';
import { MongoRepo } from './repo/mongo.js';
import { seedIfEmpty } from './seed.js';

const need = (k) => { const v = process.env[k]; if (!v) { console.error(`Missing environment variable ${k}`); process.exit(1); } return v; };
const secret = need('JWT_SECRET');
if (secret.length < 24) { console.error('JWT_SECRET must be at least 24 characters'); process.exit(1); }
const repo = await MongoRepo.connect(need('MONGODB_URI'), process.env.MONGODB_DB || 'sunrise');
// Optional one-time demo data: set SEED_PASSWORD and it seeds only an empty database.
const seeded = await seedIfEmpty(repo, { password: process.env.SEED_PASSWORD });
if (seeded.seeded) console.log(`Demo data created (${seeded.students} students).`);
const app = createApp({ repo, secret });
const srv = await startServer(app, { port: Number(process.env.PORT || 3000), corsOrigin: process.env.CORS_ORIGIN || '*' });
console.log('Sunrise backend listening on', srv.address().port);
const stop = async () => { srv.close(); await repo.close(); process.exit(0); };
process.on('SIGTERM', stop); process.on('SIGINT', stop);
