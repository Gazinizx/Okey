// One private Durable Object per normalized sign-in identifier.
// Neither the identifier nor the password is persisted. No contact is proof of ownership.
const bytes=s=>new TextEncoder().encode(s);
const hex=xs=>Array.from(xs,x=>x.toString(16).padStart(2,'0')).join('');
const random=n=>crypto.getRandomValues(new Uint8Array(n));
const digest=async s=>hex(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes(s))));
const reply=(data,status=200)=>Response.json(data,{status,headers:{'Cache-Control':'no-store'}});
export function identifier(input){
 if(typeof input!=='string'||input.length>254)return '';
 const s=input.trim().toLowerCase();
 if(/^[a-z0-9_+%-]+(?:\.[a-z0-9_+%-]+)*@[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)*\.[a-z]{2,63}$/.test(s)&&s.indexOf('@')<=64)return s;
 let t=s.replace(/[ ()-]/g,'');
 if(/^0?5\d{9}$/.test(t))t='+90'+t.slice(-10);
 if(/^905\d{9}$/.test(t))t='+'+t;
 if(t.startsWith('00'))t='+'+t.slice(2);
 if(t.startsWith('+90'))return /^\+905\d{9}$/.test(t)?t:'';
 return /^\+[1-9]\d{7,14}$/.test(t)?t:'';
}
export async function access(env,b){
 const login=identifier(b.login);
 const phone=identifier(b.phone);
 // Older installations can still authenticate previously linked phone numbers.
 if(!login||(b.op!=='signIn'&&!login.includes('@')))return reply({error:'Geçerli bir e-posta adresi gir.'},400);
 if((b.op==='register'||(b.op==='linkLogin'&&b.phone!==undefined))&&!phone.startsWith('+'))
   return reply({error:'Geçerli bir cep telefonu gir.'},400);
 if(typeof b.password!=='string'||b.password.length>128||b.password.trim().length<10)return reply({error:'Parola 10–128 karakter olmalı.'},400);
 if(b.op==='register'&&(typeof b.name!=='string'||!/^[\p{L}\p{N}][\p{L}\p{N} _.-]{1,15}$/u.test(b.name)||!Number.isInteger(b.avatar)||b.avatar<0||b.avatar>3))return reply({error:'Oyuncu adı veya avatar geçersiz.'},400);
 const scope=await digest('efsana15:'+login);
 const stub=env.ARENA.get(env.ARENA.idFromName('access:'+scope));
 return stub.fetch('https://access/session',{method:'POST',body:JSON.stringify({op:b.op,name:b.name,avatar:b.avatar,scope,login,phone,code:b.code,password:b.password,key:b.op==='linkLogin'?b.key:undefined})});
}
async function derive(password,salt){
 const source=await crypto.subtle.importKey('raw',bytes(password),'PBKDF2',false,['deriveKey']);
 return crypto.subtle.deriveKey({name:'PBKDF2',salt,iterations:100000,hash:'SHA-256'},source,{name:'AES-GCM',length:256},false,['encrypt','decrypt']);
}
async function verifyContact(db,env,b,hash,now){
 if(!env.VERIFY_URL&&!env.VERIFY_TOKEN)return;
 const unavailable=()=>reply({error:'Doğrulama hizmetine ulaşılamadı.'},503);
 if(!env.VERIFY_URL?.startsWith('https://')||!env.VERIFY_TOKEN)return unavailable();
 const state=await db.get('verification');
 const target=b.op==='register'?'register':hash;
 const challenge=error=>reply({error},428);
 if(b.code){
   if(!state||state.until<=now||state.tries>=5||state.target!==target)
     return challenge('Yeni kod almak için kod alanını boş bırakıp tekrar gönder.');
   await db.put('verification',{...state,tries:state.tries+1});
   if(typeof b.code!=='string'||!/^\d{6}$/.test(b.code)||await digest(state.salt+b.code)!==state.check)
     return challenge('Kod geçersiz. Tekrar dene.');
   await db.delete('verification');
   return;
 }
 const quota=await db.get('delivery');
 if(quota&&now-quota.last<60000)return challenge('Kodu gir veya bir dakika sonra yeniden iste.');
 const window=quota&&now-quota.start<86400000?quota:{start:now,count:0};
 if(window.count>=8)return reply({error:'Günlük kod sınırına ulaşıldı.'},429);
 await db.put('delivery',{start:window.start,last:now,count:window.count+1});
 const code=String(crypto.getRandomValues(new Uint32Array(1))[0]%1000000).padStart(6,'0');
 const salt=hex(random(16));
 try{
   const res=await fetch(env.VERIFY_URL,{method:'POST',redirect:'error',signal:AbortSignal.timeout(4500),
     headers:{Authorization:'Bearer '+env.VERIFY_TOKEN,'Content-Type':'application/json'},
     body:JSON.stringify({contact:b.login,code})});
   if(!res.ok)return unavailable();
 }catch{return unavailable()}
 await db.put('verification',{target,salt,check:await digest(salt+code),until:now+300000,tries:0});
 return challenge('Gönderilen 6 haneli kodu 5 dakika içinde gir.');
}
export async function session(db,env,b,now=Date.now()){
 const profile=async(hash,payload)=>env.PROFILE.get(env.PROFILE.idFromName(hash)).fetch('https://profile/',{method:'POST',body:JSON.stringify(payload)});
 const denied=()=>reply({error:'E-posta veya şifre hatalı.'},403);
 const row=await db.get('login');
 const counter=await db.get('attempt');
 const attempts=counter&&now-counter.time<300000?counter:{time:now,count:0};
 if(attempts.count>=6)return reply({error:'Çok fazla deneme. Beş dakika sonra tekrar dene.'},429);
 const salt=row?.salt??random(16);
 const cipher=await derive(b.password,salt);
 if(b.op==='signIn'){
   let key;
   try{
     if(!row)throw Error();
     const clear=await crypto.subtle.decrypt({name:'AES-GCM',iv:row.iv,additionalData:bytes(b.scope)},cipher,row.box);
     key=new TextDecoder().decode(clear);
   }catch{
     if(row)await db.put('attempt',{...attempts,count:attempts.count+1});
     return denied();
   }
   const res=await profile(await digest(key),{op:'login'});
   if(!res.ok)return denied();
   await db.delete('attempt');
   return reply({...await res.json(),key});
 }
 if(!['register','linkLogin'].includes(b.op))return denied();
 const key=b.op==='register'?hex(random(16)):b.key;
 if(typeof key!=='string'||!/^[a-f0-9]{32}$/.test(key))return denied();
 const hash=await digest(key);
 if(row&&row.hash!==hash){
   const existing=await profile(row.hash,{op:'login'});
   if(existing.status!==403)return reply({error:'Bu e-posta ile kayıt yapılamıyor. Giriş yapmayı dene.'},409);
 }
 if(b.op==='linkLogin'&&!(await profile(hash,{op:'login'})).ok)return denied();
 const verification=await verifyContact(db,env,b,hash,now);
 if(verification)return verification;
 const iv=random(12);
 const box=await crypto.subtle.encrypt({name:'AES-GCM',iv,additionalData:bytes(b.scope)},cipher,bytes(key));
 // Keep contact details out of public profiles, API responses and logs.
 const phoneIv=random(12);
 const contact=b.phone?{iv:phoneIv,box:await crypto.subtle.encrypt(
   {name:'AES-GCM',iv:phoneIv,additionalData:bytes('phone:'+b.scope)},cipher,bytes(b.phone))}:undefined;
 const res=await profile(hash,b.op==='register'?{op:'create',name:b.name,avatar:b.avatar}:{op:'login'});
 if(!res.ok)return denied();
 await db.put('login',{hash,salt,iv,box,...(contact?{contact}:{})});
 await db.delete('attempt');
 return reply({...await res.json(),key});
}
