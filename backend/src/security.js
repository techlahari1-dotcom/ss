import { randomBytes, scrypt, timingSafeEqual, createHmac } from 'node:crypto';

const KEYLEN = 32;
const DEFAULT_COST = 16384;

function kdf(password, salt, N) {
  return new Promise((resolve, reject) => {
    scrypt(password, salt, KEYLEN, { N, r: 8, p: 1, maxmem: 128 * 1024 * 1024 }, (e, k) => (e ? reject(e) : resolve(k)));
  });
}

export async function hashPassword(password, cost = DEFAULT_COST) {
  const salt = randomBytes(16);
  const key = await kdf(String(password), salt, cost);
  return `scrypt$${cost}$${salt.toString('base64url')}$${key.toString('base64url')}`;
}

export async function verifyPassword(password, stored) {
  try {
    const [alg, cost, salt, key] = String(stored).split('$');
    if (alg !== 'scrypt') return false;
    const want = Buffer.from(key, 'base64url');
    const got = await kdf(String(password), Buffer.from(salt, 'base64url'), Number(cost));
    return want.length === got.length && timingSafeEqual(want, got);
  } catch { return false; }
}

export function signToken(claims, secret, nowMs, ttlMs) {
  const body = Buffer.from(JSON.stringify({ ...claims, exp: nowMs + ttlMs })).toString('base64url');
  const sig = createHmac('sha256', secret).update(body).digest('base64url');
  return `${body}.${sig}`;
}

export function verifyToken(token, secret, nowMs) {
  try {
    const [body, sig] = String(token).split('.');
    if (!body || !sig) return null;
    const want = createHmac('sha256', secret).update(body).digest();
    const got = Buffer.from(sig, 'base64url');
    if (want.length !== got.length || !timingSafeEqual(want, got)) return null;
    const claims = JSON.parse(Buffer.from(body, 'base64url').toString());
    return claims.exp > nowMs ? claims : null;
  } catch { return null; }
}

export function checkPasswordPolicy(p) {
  return typeof p === 'string' && p.length >= 8 && p.length <= 100 && /[A-Za-z]/.test(p) && /\d/.test(p);
}

export function randomPassword() {
  const alphabet = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const bytes = randomBytes(10);
  let out = '';
  for (const b of bytes) out += alphabet[b % alphabet.length];
  return out.slice(0, 8) + 'a7';
}
