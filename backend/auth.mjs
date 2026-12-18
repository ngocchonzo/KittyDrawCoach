import { randomBytes, randomUUID, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import { readJSON, RequestError } from './http.mjs';

const derive = promisify(scrypt);
const secret = () => randomBytes(32).toString('hex');
const lifetime = 30 * 86400000;

export function createAuth(db, hash) {
  db.exec(`
    CREATE TABLE IF NOT EXISTS credentials (
      account_id TEXT PRIMARY KEY REFERENCES accounts(id) ON DELETE CASCADE,
      email TEXT NOT NULL UNIQUE, salt BLOB NOT NULL, digest BLOB NOT NULL
    ) STRICT;
    CREATE TABLE IF NOT EXISTS sessions (
      token_hash TEXT PRIMARY KEY, account_id TEXT NOT NULL REFERENCES credentials(account_id) ON DELETE CASCADE,
      expires INTEGER NOT NULL
    ) STRICT;
  `);
  const lookup = db.prepare('SELECT * FROM credentials WHERE email = ?');
  const profile = db.prepare(`SELECT account_id AS id, email, expires FROM sessions
    JOIN credentials USING(account_id) WHERE token_hash = ? AND expires > ?`);
  const attempts = new Map();
  let pending = 0;

  async function authenticate(request, mode, existingID) {
    const body = await readJSON(request, 2048);
    const email = typeof body?.email === 'string' ? body.email.trim().toLowerCase() : '';
    const password = body?.password;
    if (email.length > 254 || !/^[a-z0-9_+'%.-]+@[a-z0-9.-]+\.[a-z]{2,}$/.test(email)
        || email.includes('..') || email.startsWith('.') || email.includes('.@')
        || email.split('@')[1].split('.').some(part => !part || part.startsWith('-') || part.endsWith('-'))) {
      throw new RequestError(400, 'Enter a valid email address.');
    }
    if (typeof password !== 'string' || [...password].length < 12 || [...password].length > 128 || !password.trim()) {
      throw new RequestError(400, 'Use a password with 12 to 128 characters.');
    }
    const now = Date.now();
    for (const [key, entry] of attempts) if (entry.until <= now) attempts.delete(key);
    const limit = (key, max) => {
      const entry = attempts.get(key) ?? { count: 0, until: now + 60000 };
      attempts.set(key, entry);
      if (++entry.count > max) throw new RequestError(429, 'Too many attempts. Try again in a minute.');
    };
    limit('ip:' + request.socket?.remoteAddress, 30);
    limit('email:' + email, 8);
    if (pending >= 2) throw new RequestError(503, 'Please try again in a moment.');
    const login = mode === 'login';
    const record = lookup.get(email);
    const salt = login && record ? record.salt : randomBytes(16);
    let digest;
    pending++;
    try {
      digest = await derive(password, salt, 64, { N: 131072, r: 8, p: 1, maxmem: 192 * 1024 * 1024 });
    } finally { pending--; }
    if (login && (!record || !timingSafeEqual(record.digest, digest))) {
      throw new RequestError(401, 'Incorrect email or password.');
    }
    const id = login ? record.account_id : existingID ?? randomUUID();
    const key = secret();
    const expires = Date.now() + lifetime;
    db.exec('BEGIN IMMEDIATE');
    try {
      if (!login) {
        if (lookup.get(email) || db.prepare('SELECT 1 FROM credentials WHERE account_id = ?').get(id)) {
          throw new RequestError(409, 'Unable to register. Try signing in instead.');
        }
        // Discard the old bearer key when converting a legacy account.
        if (existingID) db.prepare('UPDATE accounts SET key_hash = ? WHERE id = ?').run(hash(secret()), id);
        else db.prepare('INSERT INTO accounts (id,key_hash) VALUES (?,?)').run(id, hash(secret()));
        db.prepare('INSERT INTO credentials VALUES (?,?,?,?)').run(id, email, salt, digest);
      }
      db.prepare('DELETE FROM sessions WHERE expires <= ?').run(Date.now());
      db.prepare('INSERT INTO sessions VALUES (?,?,?)').run(hash(key), id, expires);
      db.exec('COMMIT');
      attempts.delete('email:' + email);
      return { id, email, key, expires };
    } catch (error) {
      db.exec('ROLLBACK');
      throw error;
    }
  }
  return {
    authenticate,
    find: token => profile.get(hash(token), Date.now()),
    revoke: token => db.prepare('DELETE FROM sessions WHERE token_hash = ?').run(hash(token))
  };
}
