import './engine.js';
const reply=(body,status=200)=>Response.json(body,{status,headers:{'Cache-Control':'no-store'}});
export default {
 async fetch(request, env){
  const code=new URL(request.url).pathname.slice(1);
  if(request.method!=='POST'||!/^\d{8}$/.test(code))return reply({},400);
  const size=Number(request.headers.get('content-length'));
  if(!size||size>1024)return reply({},413);
  return env.TABLE.get(env.TABLE.idFromName(code)).fetch(request);
 }
};
export class Table{
 constructor(ctx){this.ctx=ctx}
 async fetch(req){
  const b=await req.json().catch(()=>null);
  if(!b||!['create','join','poll','move'].includes(b.op))return reply({},400);
  return this.ctx.blockConcurrencyWhile(async()=>{
   const db=this.ctx.storage;
   let room=await db.get('room');
   if(b.op==='create'){
    if(room||typeof b.classic!=='boolean')return reply({},409);
    room={classic:b.classic,players:[],state:null};
    await db.setAlarm(Date.now()+7200000);
   }
   if(!room)return reply({},404);
   let token=b.token;
   const joining=b.op==='create'||b.op==='join';
   if(joining){
    if(room.players.length===4)return reply({},409);
    token=crypto.randomUUID();
    room.players.push(token);
   }
   const p=room.players.indexOf(token);
   if(p<0)return reply({},403);
   const result={p,count:room.players.length,token,classic:room.classic};
   if(result.count===4){
    const move=b.op==='move';
    if(move&&(!room.state||room.state.rev!==b.rev||typeof b.action!=='string'||!Array.isArray(b.ids)||b.ids.length>22||!b.ids.every(i=>Number.isInteger(i)&&i>=0&&i<106)))return reply({},409);
    const data=JSON.parse(globalThis.okeyMove(JSON.stringify({state:room.state,classic:room.classic,p,action:move?b.action:null,ids:b.ids})));
    room.state=data.state;
    result.state=data.view;
    result.error=data.error;
   }
   if(joining||b.op==='move'&&!result.error)await db.put('room',room);
   return reply(result);
  });
 }
 async alarm(){await this.ctx.storage.deleteAll()}
}
