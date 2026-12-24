import '../engine.js';
import {access,session} from './access.mjs';
import {backup,recover} from './recovery.mjs';
import {club,expire,settle} from './club.mjs';
export {Match} from './match.mjs';
import {dispatch} from './core.mjs';
import {html} from './panel.mjs';
const headers={'cache-control':'no-store','x-content-type-options':'nosniff','referrer-policy':'no-referrer','x-frame-options':'DENY'};
const reply=(data,status=200)=>Response.json(data,{status,headers});
const digest=async text=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(text))),x=>x.toString(16).padStart(2,'0')).join('');
const encode=value=>new TextEncoder().encode(value);
async function panelLogin(db,auth,body,now){
 const invalid={denied:true,error:'E-posta veya şifre hatalı.'};
 if(!auth||typeof body.email!=='string'||typeof body.password!=='string'||body.password.length>128)return invalid;
 const {salt,proof,emailHash}=JSON.parse(auth);
 const email=body.email.trim().toLowerCase();
 if(await digest(email)!==emailHash)return invalid;
 const previous=await db.get('panelFailures');
 const attempts=previous?.until>now?previous:{count:0,until:now+900000};
 if(attempts.count>=5)return {limited:true,error:'Çok fazla deneme. 15 dakika sonra tekrar dene.'};
 const base=await crypto.subtle.importKey('raw',encode(body.password),'PBKDF2',false,['deriveKey']);
 const key=await crypto.subtle.deriveKey({name:'PBKDF2',salt:encode(salt),iterations:100000,hash:'SHA-256'},base,{name:'HMAC',hash:'SHA-256',length:256},false,['verify']);
 const signature=Uint8Array.from(proof.match(/../g),x=>parseInt(x,16));
 if(!await crypto.subtle.verify('HMAC',key,signature,encode(email))){
   await db.put('panelFailures',{...attempts,count:attempts.count+1});
   return invalid;
 }
 await db.delete('panelFailures');
 const token=Array.from(crypto.getRandomValues(new Uint8Array(32)),v=>v.toString(16).padStart(2,'0')).join('');
 const ttl=30*60*1000;
 await db.put('panelSession',{hash:await digest(token),until:now+ttl,salt});
 return {token,ttl};
}
export default {
 async fetch(req,env){
   const path=new URL(req.url).pathname;
   if(path==='/'&&req.method==='GET'){
     const nonce=crypto.randomUUID();
     return new Response(html.replaceAll('NONCE',nonce),{headers:{...headers,'content-type':'text/html;charset=UTF-8','content-security-policy':"default-src 'none'; style-src 'nonce-"+nonce+"'; script-src 'nonce-"+nonce+"'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"}});
   }
   const socket=path==='/events'&&req.headers.get('Upgrade')==='websocket';
   if(!socket){
   if(!['/api','/admin'].includes(path)||req.method!=='POST')return reply({},404);
   const n=Number(req.headers.get('content-length'));
   if(!n||n>2048||req.headers.get('content-type')?.split(';')[0]!=='application/json')return reply({},400);
   }
   const ip=req.headers.get('cf-connecting-ip');
   if(!ip||!(await env.LIMIT.limit({key:ip+path})).success)return reply({error:'Biraz bekle'},429);
   const b=socket?{op:'connect',v:2,key:req.headers.get('authorization')?.replace(/^Bearer /,''),game:new URL(req.url).searchParams.get('game')}:await req.json().catch(()=>null);
   if(path==='/admin'&&b?.op==='login'){
     return env.ARENA.get(env.ARENA.idFromName('ledger-v1')).fetch('https://ledger/panel-login',{method:'POST',body:JSON.stringify({email:b.email,password:b.password})});
   }
   if(path==='/api'&&['register','signIn','linkLogin'].includes(b?.op))return access(env,b);
   if(path==='/api'&&['create','join','match'].includes(b?.op)&&b.v!==2)return reply({error:'Güvenli eşleşme için uygulamayı güncelle.'},409);
   if(typeof b?.key!=='string'||!/^[a-f0-9]{32,64}$/.test(b.key))return reply({error:'Giriş gerekli'},403);
   const secret=b.key;
   const hash=await digest(b.key);
   delete b.key;
   if(b.v===2){
     if(b.passcode){
       if(typeof b.passcode!=='string'||!/^\d{4,8}$/.test(b.passcode))return reply({error:'Şifre 4–8 rakam olmalı'},400);
       b.password=await digest(b.passcode);
     }else delete b.password;
     delete b.passcode;
   }
   let who;
   if(path==='/admin'){
     who={admin:true,hash};
   }else if(b.op==='recover'){
     who={recovery:secret};
   }else{
     const res=await env.PROFILE.get(env.PROFILE.idFromName(hash)).fetch('https://profile/',{method:'POST',body:'{"op":"login"}'});
     if(!res.ok)return reply({error:'Hesaba giriş yap'},403);
     const {id,name,avatar}=await res.json();
     who={id,name,avatar,...(b.op==='backup'?{secret}:{})};
   }
   const ledger=await env.ARENA.get(env.ARENA.idFromName('ledger-v1')).fetch('https://ledger/',{method:'POST',body:JSON.stringify({who,b})});
   if(ledger.ok&&who.admin&&b.op==='watch'){
     const result=await ledger.json();
     if(!result.watch)return reply({error:'Oyun başlamadı'},409);
     return env.MATCH.get(env.MATCH.idFromName(result.watch)).fetch('https://game/watch');
   }
   if(!ledger.ok||who.admin||b.v!==2)return ledger;
   const data=await ledger.json();
   if(!data.route)return socket?reply({},403):reply(data);
   const stub=env.MATCH.get(env.MATCH.idFromName(data.route));
   if(socket){
     if(data.route!==b.game||data.receipt)return reply({},403);
     return stub.fetch('https://game/events',{headers:{Upgrade:'websocket'}});
   }
   return stub.fetch('https://game/play',{method:'POST',body:JSON.stringify({...data,id:who.id,b})});
 }
};
export class Arena{
 constructor(ctx,env){this.ctx=ctx;this.env=env}
 async fetch(req){
   if(new URL(req.url).pathname==='/panel-login'){
     const body=await req.json();
     const result=await this.ctx.storage.transaction(db=>panelLogin(db,this.env.ADMIN_AUTH,body,Date.now()));
     return reply(result,result.limited?429:result.denied?403:200);
   }
   if(new URL(req.url).pathname==='/session'){
     const body=await req.json();
     return this.ctx.blockConcurrencyWhile(()=>session(this.ctx.storage,this.env,body));
   }
   if(new URL(req.url).pathname==='/finish'){
     const {game,winners}=await req.json();
     const result=await this.ctx.storage.transaction(db=>settle(db,game,winners,Date.now()));
     return reply(result??{},result?200:409);
   }
   const {who,b}=await req.json();
   const storage=this.ctx.storage;
   const now=Date.now();
   try{
     const nextHash=who.admin&&b.op==='activate'&&typeof b.next==='string'&&/^[0-9a-f]{64}$/.test(b.next)?await digest(b.next):null;
     const output=await storage.transaction(async db=>{
       if(who.recovery)return recover(db,who.recovery);
       if(who.secret)return backup(db,who.id,who.secret);
       if(who.admin){
         const active=await db.get('admin');
         const login=await db.get('panelSession');
         const signed=login?.hash===who.hash&&login?.until>now&&this.env.ADMIN_AUTH&&login.salt===JSON.parse(this.env.ADMIN_AUTH).salt;
         if(signed&&b.op==='logout'){await db.delete('panelSession');return {loggedOut:true}}
         if(!this.env.ADMIN_AUTH&&!active&&who.hash===this.env.SETUP_HASH&&now<Number(this.env.SETUP_UNTIL)){
           if(nextHash&&nextHash!==who.hash){
             await db.put('admin',nextHash);
             return {active:true};
           }
           return {setup:true};
         }
         const mod=(active||this.env.ADMIN_AUTH)&&!signed&&active!==who.hash&&who.hash===await db.get('moderator');
         if((signed||active&&active===who.hash||mod)&&b.op==='watch'){
           const r=await db.get('club:'+b.game);return {watch:r?.started?r.id:null};
         }
         if(mod){
           if(!['dashboard','resolve'].includes(b.op))return {denied:true,error:'Yönetici yetkisi gerekli'};
           const {rooms,reports}=await club(db,who,b,now);
           return {moderator:true,rooms,reports};
         }
         if(!signed&&(!active||active!==who.hash))return {error:'Yönetici anahtarı geçersiz',denied:true};
       }
       if(who.admin){
         if(b.op==='moderator'){
           if(b.next==='')await db.delete('moderator');
           else if(typeof b.next==='string'&&/^[a-f0-9]{64}$/.test(b.next))await db.put('moderator',await digest(b.next));
           else return {denied:true,error:'Anahtar geçersiz'};
           await db.put('log:'+now+':role',{time:now,type:'Moderatör',name:b.next?'Yeni erişim':'İptal',amount:''});
           return {roleUpdated:true};
         }
         if(['review','hall','close','ban','announce','resolve','inspect'].includes(b.op)){
           const details=await club(db,who,b,now);
           if(b.op==='inspect')return details;
           return {...await dispatch(db,who,{op:'dashboard'},now),...details};
         }
         return {...await dispatch(db,who,b,now),...await club(db,who,b,now)};
       }
       if((await db.get('user:'+who.id))?.banned)return {denied:true,error:'Hesap erişime kapalı'};
       if(b.v===2&&b.op!=='chips'&&!await db.get('seat:'+who.id)){
         const result=await club(db,who,b,now);
         if(result.game&&!result.route&&(await db.getAlarm()??Infinity)>now+40000)await db.setAlarm(now+40000);
         return result;
       }
       if(['create','join','match'].includes(b.op)&&await db.get('clubseat:'+who.id))return {denied:true,error:'Aktif masan var'};
       const data=await dispatch(db,who,b,now);
       if(b.v===2&&b.op==='chips')return club(db,who,{op:'wallet',hall:b.hall},now);
       if(data.game&&(!data.state||data.state.winner===null)&&(await db.getAlarm()??Infinity)>now+40000)await db.setAlarm(now+40000);
       return data;
     });
     return reply(output,output.denied?403:200);
   }catch(e){return reply({error:e.status?e.message:'İşlem tamamlanamadı'},e.status||500)}
 }
 async alarm(){
   const db=this.ctx.storage,now=Date.now();
   const clubs=await db.list({prefix:'club:'});
   for(const [key,old] of clubs){
     if(old.started&&now-old.started<86400000)continue;
     await db.transaction(async tx=>{
       const r=await tx.get(key);
       if(!r)return;
       if(!r.started)await expire(tx,r,now);
       else if(now-r.started>=86400000)await settle(tx,r.id,[],now);
     });
   }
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
   if(clubs.size||rooms.size||(await db.list({prefix:'end:',limit:1})).size)await db.setAlarm(now+(rooms.size||clubs.size?40000:3600000));
 }
}
