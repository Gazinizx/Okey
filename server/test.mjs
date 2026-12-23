import assert from 'node:assert/strict';
globalThis.self=globalThis;
const {Table}=await import('./worker.js');
let data;
const table=new Table({blockConcurrencyWhile:f=>f(),storage:{get:()=>structuredClone(data),put:(_,v)=>data=structuredClone(v),setAlarm:()=>{},deleteAll:()=>data=null}});
async function send(b,expected=200){
 const r=await table.fetch(new Request('https://example.org',{method:'POST',body:JSON.stringify(b)}));
 assert.equal(r.status,expected);return r.json();
}
for(const classic of [true,false]){
 const players=[];
 for(let p=0;p<4;p++)players.push(await send({op:p?'join':'create',classic}));
 await send({op:'join'},409);
 await send({op:'poll',token:'fake'},403);
 const {state}=await send({op:'poll',token:players[0].token});
 assert.equal(state.hands[0].length,classic?15:22);
 assert.equal(typeof state.deck,'number');
 assert.equal(typeof state.hands[1],'number');
 const move={op:'move',token:players[0].token,action:'at',ids:[state.hands[0][0]],rev:0};
 assert.ok((await send({...move,token:players[1].token})).error);
 assert.ok((await send({...move,ids:[data.state.hands[1][0]]})).error);
 assert.equal((await send(move)).state.turn,1);
 await send(move,409);
 for(let i=1;i<=4;i++){
 const token=players[i%4].token;
 const r=await send({op:'move',token,action:'çek',rev:data.state.rev,ids:[]});
 assert.ok(!r.error);
 assert.ok(!(await send({op:'move',token,action:'at',rev:data.state.rev,ids:[r.state.hands[i%4][0]]})).error);
 }
 if(!classic){
  data.state.deck=[];
  data.state.drawn=true;
  const active=data.state.turn;
  const last=await send({op:"move",token:players[active].token,action:"at",rev:data.state.rev,ids:[data.state.hands[active][0]]});
  assert.deepEqual(last.state.scores,[202,202,202,202]);
  assert.equal(last.state.winner,-1);
 }
 await table.alarm();
}
console.log('OK');
const state=JSON.parse(okeyMove(JSON.stringify({classic:false,p:0}))).state;
state.indicator=102;
const ids=[0,2,4,6,8,10,18,20,22,24,44,46,48,50];
state.hands[0]=[...ids,8+52];
function custom(action,tiles=ids){
 return JSON.parse(okeyMove(JSON.stringify({state,p:0,action,ids:tiles})));
}
for(const invalid of [custom('aç:3,3,4'),custom('aç:3,3,4,4',[0,...ids.slice(0,-1)]),custom('aç:3,3',ids.slice(0,6)),custom('aç:2,4,4,4')]){
 assert.ok(invalid.error);
 assert.deepEqual(invalid.state.hands,state.hands);
 assert.deepEqual(invalid.view.groups,[]);
}
const opened=custom('aç:3,3,4,4');
assert.equal(opened.error,null);
assert.deepEqual(opened.view.groups.map(g=>g.length),[3,3,4,4]);
console.log('Manual opening verified');

// Same physical-copy regression as test/rules_test.dart, using legacy auto-open.
state.indicator=41;
const tied = [71,74,42,69,28,33,30,34,37,39,85,87,88,86,9,61,52,54,56];
state.hands[0]=[...tied,0];
assert.deepEqual(custom('aç',tied).view.groups, [
  [71,74,42,69],[28,33,30,34,37,39],[85,87,88],[86,9,61],[52,54,56]
]);
