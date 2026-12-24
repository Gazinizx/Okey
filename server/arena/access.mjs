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
 if(!login)return reply({error:'Geçerli e-posta veya cep telefonu gir.'},400);
 if(typeof b.password!=='string'||b.password.length>128||b.password.trim().length<10)return reply({error:'Parola 10–128 karakter olmalı.'},400);
 if(b.op==='register'&&(typeof b.name!=='string'||!/^[\p{L}\p{N}][\p{L}\p{N} _.-]{1,15}$/u.test(b.name)||!Number.isInteger(b.avatar)||b.avatar<0||b.avatar>3))return reply({error:'Oyuncu adı veya avatar geçersiz.'},400);
 const scope=await digest('efsana15:'+login);
 const stub=env.ARENA.get(env.ARENA.idFromName('access:'+scope));
 return stub.fetch('https://access/session',{method:'POST',body:JSON.stringify({op:b.op,name:b.name,avatar:b.avatar,scope,password:b.password,key:b.op==='linkLogin'?b.key:undefined})});
}
async function derive(password,salt){
 const source=await crypto.subtle.importKey('raw',bytes(password),'PBKDF2',false,['deriveKey']);
 return crypto.subtle.deriveKey({name:'PBKDF2',salt,iterations:100000,hash:'SHA-256'},source,{name:'AES-GCM',length:256},false,['encrypt','decrypt']);
}
export async function session(db,env,b,now=Date.now()){
 const profile=async(hash,payload)=>env.PROFILE.get(env.PROFILE.idFromName(hash)).fetch('https://profile/',{method:'POST',body:JSON.stringify(payload)});
 const denied=()=>reply({error:'Giriş bilgileri geçersiz.'},403);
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
   if(existing.status!==403)return reply({error:'Bu giriş bilgisi kullanılamıyor.'},409);
 }
 const iv=random(12);
 const box=await crypto.subtle.encrypt({name:'AES-GCM',iv,additionalData:bytes(b.scope)},cipher,bytes(key));
 const res=await profile(hash,b.op==='register'?{op:'create',name:b.name,avatar:b.avatar}:{op:'login'});
 if(!res.ok)return denied();
 await db.put('login',{hash,salt,iv,box});
 await db.delete('attempt');
 return reply({...await res.json(),key});
}
