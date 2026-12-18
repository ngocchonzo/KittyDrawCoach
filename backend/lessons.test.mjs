import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { Readable } from 'node:stream';
import { readFileSync } from 'node:fs';
import { createCommunityHandler } from './community.mjs';
import { handleFeedback } from './server.mjs';

test('children’s lessons, example tips, journal, gallery and hearts', async () => {
  const community = createCommunityHandler(':memory:');
  const photo = Buffer.from([255,216,255,217]).toString('base64');
  async function call(method, url, body, token) {
    const req = Readable.from([Buffer.from(JSON.stringify(body ?? {}))]);
    Object.assign(req, {method, url, headers:{'content-type':'application/json', authorization:'Bearer '+token}});
    let status, data;
    const res = {once(){},writeHead(code){status=code;return this},end(value){if(value)data=JSON.parse(value)}};
    if(url === '/feedback') await handleFeedback(req,res,{sample:true});
    else await community(req,res);
    assert.ok(status >= 200 && status < 300, url+' '+status);
    return data;
  }
  const register = async () => (await call('POST','/community/account/register',
    {email:randomUUID()+'@example.org',password:randomUUID()})).key;
  const artist = await register(), friend = await register();
  const source = readFileSync(new URL('../KittyDrawCoach/Lessons.swift',import.meta.url),'utf8');
  const lessons = [...source.split('private static let archive')[0].matchAll(/Lesson\(id: "([^"]+)", skill: \.\w+, title: "([^"]+)"/g)];
  assert.equal(lessons.length,20);
  assert.equal(new Set(lessons.map(match => match[1])).size, lessons.length);
  const guides = source.split('private func marks(for id: String)')[1];
  const ideas = source.split('var ideas: [String]')[1].split('static let catalog')[0];
  const tips = new Set();
  for(const [,lesson,title] of lessons) {
    assert.ok(guides.includes('case "' + lesson + '":'), 'Guide missing for '+lesson);
    assert.ok(ideas.includes('case "' + lesson + '":'), 'Ideas missing for '+lesson);
    const id = randomUUID();
    const feedback = await call('POST','/feedback',{photo,title,checkpoint:'Test'});
    assert.equal(feedback.isSample,true);
    assert.ok(feedback.nextStep.split(' ').length <= 10);
    tips.add(feedback.nextStep);
    await call('PUT','/community/account/journal/'+id,{entry:{id,lessonID:lesson,date:1,metGoal:true},photo},artist);
    const {postID} = await call('PUT','/community/sessions/'+id,{lesson,photo},artist);
    const path = '/community/posts/'+postID+'/vote';
    assert.equal((await call('PUT',path,null,friend)).votes,1);
    assert.equal((await call('DELETE',path,null,friend)).votes,0);
  }
  assert.equal(tips.size,lessons.length);
  assert.equal((await call('GET','/community/account/journal',null,artist)).entries.length,lessons.length);
  await call('PUT','/community/sessions/'+randomUUID(),{lesson:'shading-2',photo},artist);
  assert.equal((await call('GET','/community/posts',null,friend)).length,lessons.length+1);
});
