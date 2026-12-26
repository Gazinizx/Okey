import assert from 'node:assert/strict';
globalThis.self=globalThis;
await import('../engine.js');
const {init,step}=await import('./match.mjs');
const {club,settle}=await import('./club.mjs');
const seed={players:[0,1,2,3].map(id=>({id:String(id)})),options:{seconds:15,rounds:1},classic:false};
const m=init(seed,10000);
step(m,0,{},m.deadline);
assert.equal(m.auto[0],true);
assert.equal(m.state.turn,1);
for(let i=1;i<4;i++)step(m,i,{},m.deadline);
assert.deepEqual(m.winners,[]);
const map=new Map();
const db={get:k=>structuredClone(map.get(k)),put:(k,v)=>map.set(k,structuredClone(v)),delete:k=>map.delete(k),list:({prefix,limit,startAfter})=>new Map([...map].filter(([k])=>k.startsWith(prefix)&&(!startAfter||k>startAfter)).sort(([a],[b])=>a<b?-1:1).slice(0,limit))};
const act=(id,op,x={})=>club(db,{id,name:id,avatar:0},{op,hall:0,version:1,classic:false,...x},1700000000000);
for(let i=0;i<610;i++)await act(String(i),'wallet');
assert.equal((await act('1','social',{query:'609'})).results[0].id,'609');
const before=await act('1','daily');
assert.equal((await act('1','daily')).me.xp,before.me.xp);
await act('1','block',{target:'2'});
for(let i=1;i<=5;i++)map.set('cash:'+i,500);
const first=await act('1','match');
assert.notEqual((await act('2','match')).game,first.game);
await assert.rejects(act('2','move',{game:first.game}));
console.log('Timeout bot, payout safety, directory over 500, daily rewards and blocking OK');
const {backup,recover}=await import('./recovery.mjs');
const login=crypto.randomUUID().replaceAll('-','');
const a=await backup(db,'7',login),b=await backup(db,'7',login);
assert.ok((await recover(db,a.token)).denied);
assert.equal((await recover(db,b.token)).secret,login);
assert.ok((await recover(db,b.token)).denied);
console.log('Single-use recovery and revocation OK');
// A repeated settlement must not inflate XP, daily tasks, or the weekly cup.
for(let i=0;i<6;i++){
 const game='career'+i;
 const players=[10,11,12,13].map(id=>({id:String(id),name:String(id)}));
 map.set('club:'+game,{id:game,started:true,config:{entry:100,table:5,winner:5,id:0},title:'Test',players,options:{teams:false}});
 for(let j=0;j<2;j++)await settle(db,game,[0],1700000000000+i);
}
const admin={admin:true};
assert.equal(map.get('cash:10'),361*3);
assert.equal((await club(db,admin,{op:'dashboard'},1700000000010)).holds.length,3);
map.set('clubseat:10','next');
for(let i=3;i<6;i++){
 const op={op:'review',game:'career'+i,approve:true};
 await club(db,admin,op,1700000000010+i);
 await assert.rejects(club(db,admin,op,1700000000010+i));
}
assert.equal(map.get('clubseat:10'),'next');
map.delete('clubseat:10');
const profile=(await act('10','wallet')).me;
assert.equal(profile.xp,180);
assert.equal(profile.cup.games,5);
assert.equal(profile.cup.wins,5);
assert.equal(profile.recent.length,6);
assert.equal(profile.recent[0].delta,261);
assert.equal((await club(db,{admin:true},{op:'dashboard'},1700000000010)).reports.length,1);
assert.equal((await club(db,{admin:true},{op:'inspect',target:'10'},1700000000010)).snapshots[0].value,361*6);
console.log('XP, weekly cup, match history, repeated victories and wallet snapshots OK');
const pending={id:'review-test',started:true,config:{entry:100,table:5,winner:5,id:0},title:'Review',players:[10,11,12,13].map(id=>({id:String(id),name:String(id)})),options:{teams:false}};
map.set('club:'+pending.id,pending);
await assert.rejects(settle(db,pending.id,[0,0],1700000000030));
await assert.rejects(settle(db,pending.id,[8],1700000000030));
const balances=pending.players.map(u=>map.get('cash:'+u.id)??0);
assert.equal((await settle(db,pending.id,[0],1700000000030)).held,true);
assert.equal((await act('10','wallet')).reviews,1);
await club(db,admin,{op:'review',game:pending.id,approve:false},1700000000040);
await assert.rejects(club(db,admin,{op:'review',game:pending.id,approve:true},1700000000040));
assert.equal((await act('10','wallet')).reviews,0);
assert.deepEqual(pending.players.map(u=>map.get('cash:'+u.id)),balances.map(v=>v+100));
console.log('Held award, review notice, duplicate denial and exact refunds OK');
for(let i=0;i<8;i++){
 const game='rotate'+i;
 const players=[210,211,212,220+i].map(id=>({id:String(id),name:String(id)}));
 map.set('club:'+game,{id:game,started:true,config:{entry:100,table:5,winner:5,id:0},title:'Test',players,options:{teams:false}});
 await settle(db,game,[i%2],1700000000000+i);
 assert.equal(map.has('hold:'+game),i===7);
}
assert.match(map.get('hold:rotate7').reason,/sekiz/);
