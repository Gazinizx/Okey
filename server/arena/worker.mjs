import '../engine.js';
import {dispatch} from './core.mjs';
import {html} from './panel.mjs';
const headers={'cache-control':'no-store','x-content-type-options':'nosniff','referrer-policy':'no-referrer','x-frame-options':'DENY'};
const reply=(data,status=200)=>Response.json(data,{status,headers});
const digest=async text=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(text))),x=>x.toString(16).padStart(2,'0')).join('');
export default {
 async fetch(req,env){
   const path=new URL(req.url).pathname;
   if(path==='/'&&req.method==='GET'){
     const nonce=crypto.randomUUID();
     return new Response(html.replaceAll('NONCE',nonce),{headers:{...headers,'content-type':'text/html;charset=UTF-8','content-security-policy':"default-src 'none'; style-src 'nonce-"+nonce+"'; script-src 'nonce-"+nonce+"'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"}});
   }
   if(!['/api','/admin'].includes(path)||req.method!=='POST')return reply({},404);
   const n=Number(req.headers.get('content-length'));
   if(!n||n>2048||req.headers.get('content-type')?.split(';')[0]!=='application/json')return reply({},400);
   const ip=req.headers.get('cf-connecting-ip');
   if(!ip||!(await env.LIMIT.limit({key:ip+path})).success)return reply({error:'Biraz bekle'},429);
   const b=await req.json().catch(()=>null);
   if(typeof b?.key!=='string'||!/^[a-f0-9]{32,64}$/.test(b.key))return reply({error:'Giriş gerekli'},403);
   const hash=await digest(b.key);
   delete b.key;
   let who;
   if(path==='/admin'){
     who={admin:true,hash};
   }else{
     const res=await env.PROFILE.get(env.PROFILE.idFromName(hash)).fetch('https://profile/',{method:'POST',body:'{"op":"login"}'});
     if(!res.ok)return reply({error:'Hesaba giriş yap'},403);
     const {id,name,avatar}=await res.json();
     who={id,name,avatar};
   }
   return env.ARENA.get(env.ARENA.idFromName('ledger-v1')).fetch('https://ledger/',{method:'POST',body:JSON.stringify({who,b})});
 }
};
export class Arena{
 constructor(ctx,env){this.ctx=ctx;this.env=env}
 async fetch(req){
   const {who,b}=await req.json();
   const storage=this.ctx.storage;
   const now=Date.now();
   try{
     const nextHash=who.admin&&b.op==='activate'&&typeof b.next==='string'&&/^[0-9a-f]{64}$/.test(b.next)?await digest(b.next):null;
     const output=await storage.transaction(async db=>{
       if(who.admin){
         const active=await db.get('admin');
         if(!active&&who.hash===this.env.SETUP_HASH&&now<Number(this.env.SETUP_UNTIL)){
           if(nextHash&&nextHash!==who.hash){
             await db.put('admin',nextHash);
             return {active:true};
           }
           return {setup:true};
         }
         if(!active||active!==who.hash)return {error:'Yönetici anahtarı geçersiz',denied:true};
       }
       const data=await dispatch(db,who,b,now);
       if(data.game&&(!data.state||data.state.winner===null)&&(await db.getAlarm()??Infinity)>now+40000)await db.setAlarm(now+40000);
       return data;
     });
     return reply(output,output.denied?403:200);
   }catch(e){return reply({error:e.status?e.message:'İşlem tamamlanamadı'},e.status||500)}
 }
 async alarm(){
   const db=this.ctx.storage,now=Date.now();
   const rooms=await db.list({prefix:'active:'});
   for(const [key,m] of rooms){
     if(m.state&&now-m.time<180000)continue;
     await db.transaction(async tx=>{
       const game=await tx.get(key);
       if(game?.players.length)await dispatch(tx,game.players[0],{op:'wallet'},now);
     });
   }
   for(const [key,m] of await db.list({prefix:'end:'})){
     if(now-m.time>3600000)await db.delete(key);
   }
   if(rooms.size||(await db.list({prefix:'end:',limit:1})).size)await db.setAlarm(now+(rooms.size?40000:3600000));
 }
}
