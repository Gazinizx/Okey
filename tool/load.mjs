// Repeatable local workload. In-memory storage, no production traffic.
import assert from 'node:assert/strict';
import {performance} from 'node:perf_hooks';
globalThis.self=globalThis;
await import('../server/engine.js');
const {club,settle}=await import('../server/arena/club.mjs');
const {init,step}=await import('../server/arena/match.mjs');
const store=new Map();
const db={get:k=>structuredClone(store.get(k)),put:(k,v)=>store.set(k,structuredClone(v)),delete:k=>store.delete(k),
 list:({prefix,limit,startAfter,start})=>new Map([...store].filter(([k])=>k.startsWith(prefix)&&(!startAfter||k>startAfter)&&(!start||k>=start)).sort(([a],[b])=>a<b?-1:1).slice(0,limit))};
let time=Date.now();
const users=Array.from({length:400},(_,i)=>({id:'test'+i,name:'Test '+i,avatar:i%4}));
const call=(u,op,params={})=>club(db,u,{op,version:1,hall:0,classic:false,...params},time);
const start=performance.now();
const games=new Map();
for(const u of users){
  store.set('cash:'+u.id,500);
  const room=await call(u,'match');
  u.game=room.game;
  await call(u,'ready',{game:u.game,ready:true});
}
time+=5500;
for(const u of users){
 const r=await call(u,'poll',{game:u.game});
 assert.equal(r.balance,400);
 if(!games.has(u.game))games.set(u.game,init(r.seed,time));
}
assert.equal(games.size,100);
let actions=0;
for(let i=0;i<10;i++){
 await Promise.all([...games.values()].map(async m=>{
   const seat=m.state.turn;
   const play=(action,ids=[])=>{assert.ok(step(m,seat,{op:'move',action,ids,rev:m.state.rev},time));actions++};
   if(!m.state.drawn)play('çek');
   play('at',[m.state.hands[seat].at(-1)]);
   for(let j=0;j<4;j++){
     const {view}=JSON.parse(globalThis.okeyMove(JSON.stringify({state:m.state,p:j})));
     assert.deepEqual(view.hands.map(h=>Array.isArray(h)),[0,1,2,3].map(n=>n===j));
   }
 }));
 time+=1000;
}
for(const [key] of games){
 await settle(db,key,[],time);await settle(db,key,[],time);
}
for(const u of users){
 assert.equal(store.get('cash:'+u.id),500);
 assert.ok(!store.has('clubseat:'+u.id));
}
console.log('Local workload: 400 players / 100 tables / '+actions+' moves / 4000 private views / 400 refunds in '+Math.round(performance.now()-start)+' ms');
