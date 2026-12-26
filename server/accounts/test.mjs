import worker, {Profile} from './worker.mjs';
import assert from 'node:assert/strict';
const records = new Map();
const env = {
  LIMIT:{limit:async()=>({success:true})},
  PROFILE:{idFromName:id=>id,get:id=>({
    fetch:(url,opts)=>new Profile({blockConcurrencyWhile:f=>f(),storage:{
      get:()=>records.get(id),put:(_,value)=>records.set(id,value),deleteAll:()=>records.delete(id)
    }}).fetch(new Request(url,opts))
  })}
};
const send = data => {
  const body = JSON.stringify(data);
  return worker.fetch(new Request('https://test/profile',{method:'POST',body,headers:{
    'Content-Type':'application/json','Content-Length':String(Buffer.byteLength(body)),'CF-Connecting-IP':'192.0.2.1'
  }}),env);
};
const create={op:'create',name:'Deneme',avatar:2};
assert.equal((await send({...create,avatar:10})).status,400);
assert.equal((await send(create)).status,400);
// Accounts are now created only through Arena's internal Profile binding.
const key=crypto.randomUUID().replaceAll('-','');
const hash=Buffer.from(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(key))).toString('hex');
const {id}=await (await env.PROFILE.get(hash).fetch('https://internal/',{method:'POST',body:JSON.stringify(create)})).json();
assert.equal((await send({...create,op:'update',key,avatar:10})).status,400);
assert.equal(key.length,32);
assert.equal(JSON.stringify([...records]).includes(key),false);
assert.equal((await send({op:'login',key:'0'.repeat(32)})).status,403);
assert.equal((await (await send({...create,op:'update',key,name:'Öykü'})).json()).id,id);
assert.deepEqual(await (await send({op:'login',key})).json(),{name:'Öykü',avatar:2,id});
assert.equal((await send({op:'delete',key})).status,200);
assert.equal((await send({op:'login',key})).status,403);
env.LIMIT.limit=async()=>({success:false});
assert.equal((await send(create)).status,429);
console.log('Profile checks passed');
