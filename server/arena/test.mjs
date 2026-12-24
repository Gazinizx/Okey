import assert from 'node:assert/strict';
globalThis.self=globalThis;
const {Arena}=await import('./worker.mjs');
const {html}=await import('./panel.mjs');
new Function(html.split('<script nonce="NONCE">')[1].split('</script>')[0]);
const data=new Map();
const db={get:k=>structuredClone(data.get(k)),put:(k,v)=>data.set(k,structuredClone(v)),delete:k=>data.delete(k),list:({prefix})=>new Map([...data].filter(([k])=>k.startsWith(prefix))),getAlarm:()=>null,setAlarm(){},transaction:f=>f(db)};
const a=new Arena({storage:db},{SETUP_HASH:'seed',SETUP_UNTIL:Date.now()+99999});
const admin={admin:true,hash:'seed'};
const players=Array.from({length:5},(_,i)=>({id:'id'+i,name:'Tester'+i,avatar:1}));
async function call(who,op,extra={},status=200){
 const res=await a.fetch(new Request('https://test',{method:'POST',body:JSON.stringify({who,b:{op,...extra}})}));
 const d=await res.json();assert.equal(res.status,status,JSON.stringify(d).slice(0,120));return d;
}
assert.equal((await call(admin,'dashboard')).setup,true);
await call(admin,'activate',{next:'9'.repeat(64)});
await call(admin,'dashboard',{},403);
admin.hash=await crypto.subtle.digest('SHA-256',new TextEncoder().encode('9'.repeat(64))).then(x=>Buffer.from(x).toString('hex'));
const match={classic:true,version:1};
await call(players[0],'settings',{admin:true},403);
await call(players[0],'match',match,409);
await call(players[0],'chips',{amount:-1},400);
for(const user of players){
 const ask=await call(user,'chips',{amount:200,requestId:'1'});
 await call(user,'chips',{amount:200,requestId:'2'},409);
 assert.equal(ask.balance,0);
 const approve={ticket:ask.ticket.ticket,approve:user!==players[4]};
 await call(user,'decide',approve,403);
 await call(admin,'decide',approve);
 await call(admin,'decide',approve,409);
 assert.equal((await call(user,'wallet')).balance,approve.approve?200:0)
}
const first=await call(players[0],'match',match);
assert.equal(first.balance,200);
assert.equal((await call(players[0],'match',match)).count,1);
await call(players[0],'cancel',{game:first.game});
const sessions=[];
for(const u of players.slice(0,4))sessions.push(await call(u,'match',match));
const game=sessions[3].game;
const seats=[];
for(const u of players.slice(0,4)){
 const x=await call(u,'poll',{game});
 assert.equal(x.balance,100);
 assert.equal(x.state.hands.filter(Array.isArray).length,1);
 seats[x.p]=u;
}
await call(players[4],'move',{game},409);
await call(admin,'settings',{entry:200,table:10,winner:20,version:1});
const m=data.get('active:'+game);
m.state.indicator=100;
const move={game,ids:[28],action:'at',rev:0};
await call(seats[1],'move',move,409);
m.state.hands[0]=[0,1,2,3,4,5,6,7,8,9,10,11,12,13,28];
const win=await call(seats[0],'move',move);
assert.equal(win.state.winner,0);
assert.equal(win.balance,461);
assert.equal((await call(seats[0],'move',move)).balance,461);
assert.deepEqual((await call(admin,'dashboard')).totals,{issued:800,games:1,table:20,winner:19});
await call(admin,'settings',{entry:100,table:5,winner:5,version:2});
const privateRoom=await call(players[0],'create',{classic:false,version:3});
for(const u of players.slice(1,4))await call(u,'join',{classic:false,version:3,code:privateRoom.code});
data.get('active:'+privateRoom.game).time-=181000;
await a.alarm();
assert.equal((await call(seats[0],'wallet')).balance,461);
assert.equal((await call(seats[1],'wallet')).balance,100);
const old=await call(players[1],'match',{classic:false,version:3});
await call(admin,'settings',{entry:90,table:5,winner:5,version:3});
assert.equal((await call(players[1],'poll',{game:old.game})).game,undefined);
assert.equal((await call(players[1],'wallet')).balance,seats[0]===players[1]?461:100);
console.log('Arena checks passed');
const modKey='8'.repeat(64);
const mod={admin:true,hash:Buffer.from(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(modKey))).toString('hex')};
await call(admin,'moderator',{next:modKey});
assert.deepEqual(Object.keys(await call(mod,'dashboard')).sort(),['moderator','reports','rooms']);
for(const op of ['settings','close','decide','hall','moderator','inspect','ban'])await call(mod,op,{},403);
await call(admin,'moderator',{next:''});
await call(mod,'dashboard',{},403);
