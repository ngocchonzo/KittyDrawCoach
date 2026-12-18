import { fileURLToPath } from 'node:url';
import { openCommunityDatabase } from './community.mjs';
import { uuid } from './accounts.mjs';

const [action = 'list', id] = process.argv.slice(2);
if (!['list', 'photo', 'hide', 'dismiss'].includes(action) || (action !== 'list' && (!id || !uuid.test(id)))) {
  console.error('Usage: node backend/moderate.mjs list | photo <report-id> | hide <report-id> | dismiss <report-id>');
  process.exit(1);
}
const path = process.env.COMMUNITY_DATABASE ?? fileURLToPath(new URL('./data/community.sqlite', import.meta.url));
const db = openCommunityDatabase(path);
if (action === 'list') {
  console.table(db.prepare(`
    SELECT r.id, r.target, r.target_id AS contentID, r.reason, r.created_at AS reportedAt,
           CASE r.target WHEN 'comments' THEN c.body ELSE d.lesson_id END AS content
    FROM reports r LEFT JOIN comments c ON r.target = 'comments' AND c.id = r.target_id
    LEFT JOIN drawings d ON r.target = 'posts' AND d.id = r.target_id
    WHERE r.resolved = 0 ORDER BY r.created_at
  `).all());
} else if (action === 'photo') {
  const row = db.prepare("SELECT d.photo FROM reports r JOIN drawings d ON d.id = r.target_id WHERE r.id = ? AND r.target = 'posts'").get(id.toLowerCase());
  if (row) {
    process.stdout.write(row.photo);
  } else {
    console.error('No drawing photo found for this report.');
    process.exitCode = 1;
  }
} else {
  db.exec('BEGIN IMMEDIATE');
  try {
    const item = db.prepare('SELECT * FROM reports WHERE id = ? AND resolved = 0').get(id.toLowerCase());
    if (!item) throw new Error('Open report not found.');
    if (action === 'hide' && item.target === 'posts') {
      db.prepare('INSERT OR IGNORE INTO hidden_drawings SELECT id FROM drawings WHERE id = ?').run(item.target_id);
    } else if (action === 'hide') {
      db.prepare('UPDATE comments SET hidden = 1 WHERE id = ?').run(item.target_id);
    }
    if (action === 'hide') {
      db.prepare('UPDATE reports SET resolved = 1 WHERE target = ? AND target_id = ?').run(item.target, item.target_id);
    } else {
      db.prepare('UPDATE reports SET resolved = 1 WHERE id = ?').run(item.id);
    }
    db.exec('COMMIT');
    console.log(action === 'hide' ? 'Content hidden.' : 'Report dismissed.');
  } catch (error) {
    db.exec('ROLLBACK');
    console.error(error.message);
    process.exitCode = 1;
  }
}
