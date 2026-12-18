import { randomUUID } from 'node:crypto';
import { mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { createAccountStore, lessonID, uuid } from './accounts.mjs';
import { decodeJPEG, readJSON, RequestError, sendJSON } from './http.mjs';

const reportReasons = new Set(['personal_information', 'inappropriate_content', 'other']);

export function openCommunityDatabase(databasePath) {
  if (databasePath !== ':memory:') mkdirSync(dirname(databasePath), { recursive: true });
  const db = new DatabaseSync(databasePath);
  db.exec(`
    PRAGMA busy_timeout = 5000;
    PRAGMA foreign_keys = ON;
    CREATE TABLE IF NOT EXISTS drawings (
      id TEXT PRIMARY KEY, owner TEXT NOT NULL, session_id TEXT NOT NULL, lesson_id TEXT NOT NULL,
      photo BLOB NOT NULL, created_at TEXT NOT NULL, UNIQUE (owner, session_id)
    ) STRICT;
    CREATE INDEX IF NOT EXISTS drawings_created ON drawings (created_at DESC, id DESC);
    CREATE TABLE IF NOT EXISTS votes (
      post_id TEXT NOT NULL REFERENCES drawings(id) ON DELETE CASCADE, voter TEXT NOT NULL,
      PRIMARY KEY (post_id, voter)
    ) STRICT;
    CREATE TABLE IF NOT EXISTS comments (
      id TEXT PRIMARY KEY, post_id TEXT NOT NULL REFERENCES drawings(id) ON DELETE CASCADE,
      author TEXT NOT NULL, body TEXT NOT NULL, created_at TEXT NOT NULL, hidden INTEGER NOT NULL DEFAULT 0
    ) STRICT;
    CREATE INDEX IF NOT EXISTS comments_post ON comments (post_id, created_at);
    CREATE TABLE IF NOT EXISTS hidden_drawings (
      post_id TEXT PRIMARY KEY REFERENCES drawings(id) ON DELETE CASCADE
    ) STRICT;
    CREATE TABLE IF NOT EXISTS reports (
      id TEXT PRIMARY KEY, target TEXT NOT NULL CHECK (target IN ('posts', 'comments')), target_id TEXT NOT NULL,
      reporter TEXT NOT NULL, reason TEXT NOT NULL, created_at TEXT NOT NULL, resolved INTEGER NOT NULL DEFAULT 0,
      UNIQUE (target, target_id, reporter)
    ) STRICT;
  `);
  return db;
}

export function createCommunityHandler(databasePath) {
  const db = openCommunityDatabase(databasePath);
  const accounts = createAccountStore(db);
  const cards = `
    SELECT d.id, d.lesson_id AS lessonID, d.created_at AS publishedAt, d.owner IN (?, ?) AS mine,
      (SELECT COUNT(*) FROM votes v WHERE v.post_id = d.id) AS votes,
      EXISTS (SELECT 1 FROM votes v WHERE v.post_id = d.id AND v.voter IN (?, ?)) AS voted
    FROM drawings d LEFT JOIN hidden_drawings hidden ON hidden.post_id = d.id WHERE hidden.post_id IS NULL
  `;
  const list = db.prepare(cards + ' ORDER BY d.created_at DESC, d.id DESC LIMIT 30');
  const ranking = db.prepare(cards + ' AND votes > 0 ORDER BY votes DESC, d.created_at DESC, d.id DESC LIMIT 30');
  const card = db.prepare(cards + ' AND d.id = ?');
  const post = db.prepare('SELECT id, owner FROM drawings WHERE id = ? AND id NOT IN (SELECT post_id FROM hidden_drawings)');
  const status = db.prepare(`
    SELECT id FROM drawings WHERE owner IN (?, ?) AND session_id = ?
    AND id NOT IN (SELECT post_id FROM hidden_drawings) LIMIT 1
  `);
  const wasHidden = db.prepare(`
    SELECT d.id FROM drawings d JOIN hidden_drawings h ON h.post_id = d.id
    WHERE d.owner IN (?, ?) AND d.session_id = ? LIMIT 1
  `);
  const insert = db.prepare('INSERT INTO drawings (id, owner, session_id, lesson_id, photo, created_at) VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT (owner, session_id) DO NOTHING');
  const findPhoto = db.prepare('SELECT photo FROM drawings WHERE id = ? AND id NOT IN (SELECT post_id FROM hidden_drawings)');
  const removePost = db.prepare('DELETE FROM drawings WHERE id = ? AND owner IN (?, ?)');
  const vote = db.prepare('INSERT OR IGNORE INTO votes (post_id, voter) VALUES (?, ?)');
  const unvote = db.prepare('DELETE FROM votes WHERE post_id = ? AND voter IN (?, ?)');
  const addComment = db.prepare('INSERT INTO comments (id, post_id, author, body, created_at) VALUES (?, ?, ?, ?, ?) ON CONFLICT(id) DO NOTHING');
  const comment = db.prepare('SELECT id, author, post_id FROM comments WHERE id = ? AND hidden = 0');
  const comments = db.prepare(`
    SELECT id, body, created_at AS createdAt, author IN (?, ?) AS mine
    FROM comments WHERE post_id = ? AND hidden = 0 ORDER BY created_at DESC, id DESC LIMIT 50
  `);
  const deleteComment = db.prepare('DELETE FROM comments WHERE id = ? AND author IN (?, ?)');
  const report = db.prepare('INSERT OR IGNORE INTO reports (id, target, target_id, reporter, reason, created_at) VALUES (?, ?, ?, ?, ?, ?)');

  function postResponse(row) {
    return { id: row.id, lessonID: row.lessonID, publishedAt: row.publishedAt, isMine: !!row.mine, votes: row.votes, voted: !!row.voted };
  }

  return async function handleCommunity(request, response) {
    try {
      const { method, url } = request;
      if (url === '/community/account' || url?.startsWith('/community/account/')) {
        await accounts.handleAccount(request, response);
        return;
      }
      const { owner, guest } = accounts.identity(request);
      const cardArgs = [owner, guest, owner, guest];
      if ((url === '/community/posts' || url === '/community/ranking') && method === 'GET') {
        sendJSON(response, 200, (url.endsWith('ranking') ? ranking : list).all(...cardArgs).map(postResponse));
        return;
      }
      const [, section, rawID, item] = url?.match(/^\/community\/(posts|sessions|comments)\/([^/]+)(?:\/(photo|vote|comments|report))?$/) ?? [];
      if (!rawID || !uuid.test(rawID)) throw new RequestError(404, 'Route not found.');
      const id = rawID.toLowerCase();

      if (section === 'sessions' && !item && method === 'GET') {
        sendJSON(response, 200, { postID: status.get(owner, guest, id)?.id ?? null, hidden: !!wasHidden.get(owner, guest, id) });
      } else if (section === 'sessions' && !item && method === 'PUT') {
        const { lesson, photo } = (await readJSON(request)) ?? {};
        if (typeof lesson !== 'string' || !lessonID.test(lesson)) throw new RequestError(400, 'Choose a lesson from the drawing catalog.');
        if (wasHidden.get(owner, guest, id)) throw new RequestError(409, 'This drawing was removed by a moderator.');
        const existing = status.get(owner, guest, id);
        if (!existing) insert.run(randomUUID(), owner, id, lesson, decodeJPEG(photo), new Date().toISOString());
        sendJSON(response, 200, { postID: status.get(owner, guest, id).id, hidden: false });
      } else if (section === 'posts' && item === 'photo' && method === 'GET') {
        const drawing = findPhoto.get(id);
        if (!drawing) throw new RequestError(404, 'This drawing is no longer available.');
        response.writeHead(200, {
          'Content-Type': 'image/jpeg', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff',
        }).end(drawing.photo);
      } else if (section === 'posts' && !item && method === 'DELETE') {
        removePost.run(id, owner, guest);
        response.writeHead(204).end();
      } else if (section === 'posts' && item === 'vote' && (method === 'PUT' || method === 'DELETE')) {
        const drawing = post.get(id);
        if (!drawing) throw new RequestError(404, 'This drawing is no longer available.');
        if (drawing.owner === owner || drawing.owner === guest) throw new RequestError(409, 'You can like other drawings.');
        if (method === 'DELETE') {
          unvote.run(id, owner, guest);
        } else if (!card.get(...cardArgs, id).voted) {
          vote.run(id, owner);
        }
        sendJSON(response, 200, postResponse(card.get(...cardArgs, id)));
      } else if (section === 'posts' && item === 'comments' && (method === 'GET' || method === 'POST')) {
        if (!post.get(id)) throw new RequestError(404, 'This drawing is no longer available.');
        if (method === 'POST') {
          const data = await readJSON(request);
          const text = typeof data?.body === 'string' ? data.body.trim() : '';
          if (!text || Array.from(text).length > 280 || typeof data.id !== 'string' || !uuid.test(data.id)) {
            throw new RequestError(400, 'Enter a comment with up to 280 characters.');
          }
          addComment.run(data.id.toLowerCase(), id, owner, text, new Date().toISOString());
        }
        sendJSON(response, 200, comments.all(owner, guest, id).map(value => ({
          id: value.id, body: value.body, createdAt: value.createdAt, isMine: !!value.mine,
        })));
      } else if (section === 'comments' && !item && method === 'DELETE') {
        deleteComment.run(id, owner, guest);
        response.writeHead(204).end();
      } else if ((section === 'posts' || section === 'comments') && item === 'report' && method === 'POST') {
        const target = section === 'posts' ? post.get(id) : comment.get(id);
        if (!target || (section === 'comments' && !post.get(target.post_id))) throw new RequestError(404, 'This content is no longer available.');
        const data = await readJSON(request);
        if (!reportReasons.has(data?.reason)) throw new RequestError(400, 'Select a report reason.');
        report.run(randomUUID(), section, id, owner, data.reason, new Date().toISOString());
        sendJSON(response, 200, { reported: true });
      } else {
        throw new RequestError(404, 'Route not found.');
      }
    } catch (error) {
      sendJSON(response, error instanceof RequestError ? error.status : 500, {
        error: error instanceof RequestError ? error.message : 'Community is unavailable.',
      });
    }
  };
}
