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
