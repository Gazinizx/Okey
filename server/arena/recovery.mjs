// Only a random recovery token can unwrap the login key. Tokens are single-use.
const bytes=s=>new TextEncoder().encode(s);
const random=n=>crypto.getRandomValues(new Uint8Array(n));
const hex=data=>Array.from(data,x=>x.toString(16).padStart(2,'0')).join('');
const address=async token=>'restore:'+hex(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes('lookup:'+token))));
const cipher=async token=>crypto.subtle.importKey('raw',bytes(token),'AES-GCM',false,['encrypt','decrypt']);
export async function backup(db,id,secret){
 const token=hex(random(16)),iv=random(12),key=await address(token);
 const box=await crypto.subtle.encrypt({name:'AES-GCM',iv},await cipher(token),bytes(secret));
 const old=await db.get('backup:'+id);
 if(old)await db.delete(old);
 await db.put(key,{id,iv,box});
 await db.put('backup:'+id,key);
 return {token};
}
export async function recover(db,token){
 const key=await address(token);
 const row=await db.get(key);
 if(!row||await db.get('backup:'+row.id)!==key)return {denied:true,error:'Kurtarma kodu geçersiz'};
 const data=await crypto.subtle.decrypt({name:'AES-GCM',iv:row.iv},await cipher(token),row.box);
 await db.delete(key);await db.delete('backup:'+row.id);
 return {secret:new TextDecoder().decode(data)};
}
