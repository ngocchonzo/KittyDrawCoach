import { createAuth } from './auth.mjs';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { decodeJPEG, readJSON, RequestError, sendJSON } from './http.mjs';

export const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const lessonID = /^((shape|proportion|perspective|shading)-[12]|sun|kite|house|lamp|tree|flower|fish|cat|rocket|robot|cake|clock|mushroom|hills|butterfly|turtle|garden|village|ocean|space)$/;
const accessKey = /^[a-f0-9]{64}$/;
export const hash = value => createHash('sha256').update(value).digest('hex');

export function createAccountStore(db) {
  db.exec(`
    CREATE TABLE IF NOT EXISTS accounts (
      id TEXT PRIMARY KEY,
      key_hash TEXT NOT NULL UNIQUE
    ) STRICT;
    CREATE TABLE IF NOT EXISTS journal (
      account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
      id TEXT NOT NULL,
      metadata TEXT,
      photo BLOB,
      deleted INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (account_id, id)
    ) STRICT;
  `);
  const auth = createAuth(db, hash);
  const accountByKey = db.prepare('SELECT id FROM accounts WHERE key_hash = ?');
  const addAccount = db.prepare('INSERT INTO accounts (id, key_hash) VALUES (?, ?)');
  const entries = db.prepare('SELECT id, metadata, deleted FROM journal WHERE account_id = ?');
  const journalPhoto = db.prepare('SELECT photo FROM journal WHERE account_id = ? AND id = ? AND deleted = 0');
  const entryByID = db.prepare('SELECT id, deleted FROM journal WHERE account_id = ? AND id = ?');
  const count = db.prepare('SELECT COUNT(*) AS total FROM journal WHERE account_id = ? AND deleted = 0');
  const backup = db.prepare(`
    INSERT INTO journal (account_id, id, metadata, photo) VALUES (?, ?, ?, ?)
    ON CONFLICT(account_id, id) DO NOTHING
  `);
  const deleteEntry = db.prepare(`
    INSERT INTO journal (account_id, id, deleted) VALUES (?, ?, 1)
    ON CONFLICT(account_id, id) DO UPDATE SET deleted = 1, metadata = NULL, photo = NULL
  `);

  function identity(request) {
    const token = request.headers.authorization?.match(/^Bearer (.+)$/)?.[1]?.toLowerCase();
    if (!token) throw new RequestError(401, 'Sign in or open KittyDraw Coach.');
    if (accessKey.test(token)) {
      const account = auth.find(token) ?? accountByKey.get(hash(token));
      if (!account) throw new RequestError(401, 'Invalid key or expired session. Sign in again.');
      const installation = request.headers['x-installation-id'];
      const owner = 'account:' + account.id;
      return { account, owner, guest: typeof installation === 'string' && uuid.test(installation) ? hash(installation.toLowerCase()) : owner };
    }
    if (!uuid.test(token)) throw new RequestError(401, 'Open KittyDraw Coach to continue.');
    const owner = hash(token);
    return { account: null, owner, guest: owner };
  }

  async function handleAccount(request, response) {
    const route = request.url.match(/^\/community\/account\/(register|login|link|logout)$/)?.[1];
    if (route && request.method === 'POST') {
      if (route === 'logout') {
        auth.revoke(request.headers.authorization?.match(/^Bearer (.+)$/)?.[1]?.toLowerCase() ?? '');
        response.writeHead(204).end();
        return;
      }
      const legacy = route === 'link' ? identity(request).account : null;
      if (route === 'link' && (!legacy || legacy.email)) throw new RequestError(403, 'A legacy account key is required.');
      const session = await auth.authenticate(request, route, legacy?.id);
      sendJSON(response, route === 'login' ? 200 : 201, session);
      return;
    }
    if (request.url === '/community/account' && request.method === 'POST') {
      const key = randomBytes(32).toString('hex');
      const id = randomUUID();
      addAccount.run(id, hash(key));
      sendJSON(response, 201, { id, key });
      return;
    }
    const { account } = identity(request);
    if (!account) throw new RequestError(401, 'Sign in to sync your journal.');
    if (request.url === '/community/account' && request.method === 'GET') {
      sendJSON(response, 200, account);
      return;
    }
    if (request.url === '/community/account/journal' && request.method === 'GET') {
      const rows = entries.all(account.id);
      sendJSON(response, 200, {
        entries: rows.filter(row => !row.deleted).map(row => JSON.parse(row.metadata)),
        deleted: rows.filter(row => row.deleted).map(row => row.id),
      });
      return;
    }
    const [, rawID, photo] = request.url.match(/^\/community\/account\/journal\/([^/]+)(?:\/(photo))?$/) ?? [];
    if (!rawID || !uuid.test(rawID)) throw new RequestError(404, 'Journal item not found.');
    const id = rawID.toLowerCase();
    if (photo && request.method === 'GET') {
      const row = journalPhoto.get(account.id, id);
      if (!row) throw new RequestError(404, 'Journal photo not found.');
      response.writeHead(200, { 'Content-Type': 'image/jpeg', 'Cache-Control': 'no-store' }).end(row.photo);
    } else if (!photo && request.method === 'PUT') {
      const data = await readJSON(request);
      const entry = data?.entry;
      const metadata = JSON.stringify(entry ?? null);
      if (typeof entry?.id !== 'string' || entry.id.toLowerCase() !== id ||
          !lessonID.test(entry.lessonID) || !Number.isFinite(entry.date) ||
          typeof entry.metGoal !== 'boolean' || metadata.length > 16_384) {
        throw new RequestError(400, 'This journal entry is incomplete.');
      }
      const existing = entryByID.get(account.id, id);
      if (!existing && count.get(account.id).total >= 500) throw new RequestError(409, 'This account has reached its journal limit.');
      if (!existing) backup.run(account.id, id, metadata, decodeJPEG(data.photo));
      sendJSON(response, 200, { deleted: existing?.deleted === 1 });
    } else if (!photo && request.method === 'DELETE') {
      deleteEntry.run(account.id, id);
      response.writeHead(204).end();
    } else {
      throw new RequestError(404, 'Route not found.');
    }
  }

  return { identity, handleAccount };
}
