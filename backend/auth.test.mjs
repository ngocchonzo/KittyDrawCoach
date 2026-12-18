import test from 'node:test';
import { DatabaseSync } from 'node:sqlite';
import assert from 'node:assert/strict';
import { Readable } from 'node:stream';
import { randomUUID } from 'node:crypto';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createCommunityHandler } from './community.mjs';

test('email sessions, isolation, persistence and account conversion', async t => {
  const dir = mkdtempSync(join(tmpdir(), 'kitty-auth-'));
  t.after(() => rmSync(dir, {recursive:true, force:true}));
  const file = join(dir, 'test.sqlite');
  let handle = createCommunityHandler(file);
  async function call(path, status, body, key, method = body ? 'POST' : 'GET') {
    const req = Readable.from([Buffer.from(JSON.stringify(body ?? {}))]);
    Object.assign(req, { method, url:'/community/account'+path, headers:{
      'content-type':'application/json', authorization:'Bearer '+(key ?? randomUUID())
    }});
    let code, result;
    await handle(req, {writeHead(c){code=c;return this},end(data){if(data)result=JSON.parse(data)}});
    assert.equal(code,status,path+' '+(result?.error ?? ''));
    return result;
  }
  const user = { email:'Test@Example.org ', password:randomUUID() };
  await call('/register',400,{...user,email:'invalid'});
  await call('/register',400,{...user,password:'short'});
  const a = await call('/register',201,user);
  assert.equal(a.email,'test@example.org');
  user.email=a.email;
  await call('/register',409,user);
  await call('/login',401,{...user,password:randomUUID()});
  await call('/login',401,{...user,email:'missing@example.org'});
  const entry = randomUUID();
  await call('/journal/'+entry,204,null,a.key,'DELETE');
  handle = createCommunityHandler(file);
  const b = await call('/login',200,user);
  assert.equal(a.id,b.id);
  assert.notEqual(a.key,b.key);
  assert.deepEqual((await call('/journal',200,null,b.key)).deleted,[entry]);
  await call('/logout',204,{},a.key);
  await call('/journal',401,null,a.key);
  await call('',200,null,b.key);
  const db = new DatabaseSync(file);
  db.prepare('UPDATE sessions SET expires = 0 WHERE account_id = ?').run(a.id);
  db.close();
  await call('/journal',401,null,b.key);
  const old = await call('',201,{});
  const other = {...user,email:'other@example.org'};
  await call('/link',403,other);
  const linked = await call('/link',201,other,old.key);
  assert.equal(linked.id,old.id);
  await call('',401,null,old.key);
  assert.deepEqual((await call('/journal',200,null,linked.key)).deleted,[]);
  assert.equal((await call('/login',200,other)).id,old.id);
  for(let i=0;i<8;i++)await call('/login',401,{...user,password:randomUUID()});
  await call('/login',429,user);
});
