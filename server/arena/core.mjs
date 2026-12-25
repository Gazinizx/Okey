const defaults={entry:100,table:5,winner:5,version:1};
const fail=(error,status=400)=>{throw Object.assign(new Error(error),{status})};
const valid=(n,min,max)=>Number.isSafeInteger(n)&&n>=min&&n<=max;
const uid=()=>crypto.randomUUID();
const random=n=>Math.floor(crypto.getRandomValues(new Uint32Array(1))[0]/4294967296*n);
const shuffle=a=>{for(let i=a.length-1;i>0;i--){const j=random(i+1);[a[i],a[j]]=[a[j],a[i]]}};
const engine=data=>JSON.parse(globalThis.okeyMove(JSON.stringify(data)));
// Keep the last seven daily closing balances for every changed wallet.
export async function saveCash(db,id,value,now){
 const day=Math.floor(now/86400000);
 await db.put('snapshot:'+id+':'+day%7,{day,value});
 await db.put('cash:'+id,value);
}
export function quote(c){
  const pot=c.entry*4;
  const tableFee=Math.floor(pot*c.table/100);
  const winFee=Math.floor((pot-tableFee)*c.winner/100);
  return {pot,tableFee,winFee,prize:pot-tableFee-winFee};
}

// Each operation (including every wallet entry) runs in one storage transaction.
export async function dispatch(db,who,b,now=Date.now()){
 const get=k=>db.get(k),put=(k,v)=>db.put(k,v),del=k=>db.delete(k);
 const config=await get('config')??defaults;
 const totals=await get('totals')??{table:0,winner:0,games:0,issued:0};
 const balance=async id=>(await get('cash:'+id))??0;
 async function credit(id,amount){
   const value=(await balance(id))+amount;
   if(!valid(value,0,Number.MAX_SAFE_INTEGER))fail('Yetersiz çip',409);
   await saveCash(db,id,value,now);
 }
 let {minimum,revision}=await get('chipPolicy')??{minimum:100,revision:1};
 const result=async()=>({minimum,revision,config,...quote(config),totals,
   pending:[...(await db.list({prefix:'pending:',limit:100})).values()],
   history:[...(await db.list({prefix:'log:',limit:25,reverse:true})).values()]});
 const log=row=>put('log:'+now+':'+uid(),{...row,time:now});
 if(who.admin===true){
   if(b.op==='minimum'){
     if(!valid(b.value,1,1000000))fail('1 ile 1.000.000 arasında tam sayı gir');
     if(b.revision!==revision)fail('Limit değişti. Paneli yenile.',409);
     minimum=b.value;revision++;
     await put('chipPolicy',{minimum,revision});
     await log({type:'En düşük yükleme',amount:minimum});
   }else if(b.op==='settings'){
     const {entry,table,winner,version}=b;
     if(version!==config.version)fail('Ayarlar değişti. Yenile.',409);
     if(!valid(entry,1,1000000)||!valid(table,0,99)||!valid(winner,0,99))fail('Geçersiz değer');
     Object.assign(config,{entry,table,winner,version:version+1});
     await put('config',config);
     await log({type:'Ayarlar',entry,table,winner});
   }else if(b.op==='decide'){
     if(typeof b.approve!=='boolean'||typeof b.ticket!=='string')fail('Geçersiz istek');
     const k='pending:'+b.ticket;
     const row=await get(k);
     if(!row)fail('Talep zaten işlendi',409);
     const latest=await get('last:'+row.id);
     if(latest?.ticket!==row.ticket||row.status!=='Bekliyor'||!valid(row.amount,1,1000000))fail('Talep tutarsız',409);
     if(b.approve&&(await get('user:'+row.id))?.banned)fail('Engellenen hesaba çip aktarılamaz',409);
     row.status=b.approve?'Onaylandı':'Reddedildi';
     if(b.approve){
       await credit(row.id,row.amount);
       await put('movement:'+row.id+':'+now+':'+uid(),{time:now,delta:row.amount,value:await balance(row.id),reason:'Onay'});
       totals.issued+=row.amount;
       await put('totals',totals);
     }
     await put('last:'+row.id,row);
     await del(k);
     await log({...row,type:row.status});
   }else if(b.op!=='dashboard')fail('Geçersiz işlem');
   return result();
 }
 const {id,name,avatar}=who;
 if(!id)fail('Giriş gerekli',403);
 const seat='seat:'+id;
 async function finish(m,w){
   if(m.done)return;
   m.done=true;
   const fees=quote(m.config);
   if(w===-1){
     for(const user of m.players)await credit(user.id,m.config.entry);
     await log({type:'İade',code:m.code,amount:fees.pot});
   }else{
     const user=m.players[w];
     await credit(user.id,fees.prize);
     totals.table+=fees.tableFee;
     totals.winner+=fees.winFee;
     totals.games++;
     await put('totals',totals);
     await log({type:'Kazanan',name:user.name,code:m.code,amount:fees.prize,...fees});
   }
   for(const user of m.players){
     await del('seat:'+user.id);
     await put('recent:'+user.id,m.id);
   }
   if(await get(m.bucket)===m.id)await del(m.bucket);
   await del('active:'+m.id);
   await put('end:'+m.id,m);
 }
 const info=async()=>({minimum,balance:await balance(id),config,...quote(config),ticket:await get('last:'+id)});
 if(b.op==='chips'){
   if(!valid(b.amount,minimum,1000000))fail('En az '+minimum+', en çok 1.000.000 çip gir');
   if(typeof b.requestId!=='string'||!/^[a-zA-Z0-9_-]{1,64}$/.test(b.requestId))fail('İstek kodu gerekli');
   const old=await get('last:'+id);
   if(old?.requestId===b.requestId){
     if(old.amount!==b.amount)fail('İstek tutarı değişti',409);
     return info();
   }
   if(old?.status==='Bekliyor')fail('Bekleyen talebin var',409);
   const unique='chipRequest:'+id+':'+b.requestId;
   if(await get(unique))fail('Bu istek daha önce işlendi',409);
   await put(unique,now);
   const row={id,name,amount:b.amount,minimum,time:now,status:'Bekliyor',ticket:now+'-'+uid(),requestId:b.requestId};
   await put('pending:'+row.ticket,row);
   await put('last:'+id,row);
   return info();
 }
 const start=['create','join','match'].includes(b.op);
 if(!start&&!['wallet','poll','cancel','move'].includes(b.op))fail('Yetkisiz işlem',403);
 let ref=await get(seat);
 let m=ref&&await get('active:'+ref);
 const stale=async game=>{
   if(game.state||game.done)return;
   const alive=[];
   for(const u of game.players){
     if(now-u.seen>35000||game.config.version!==config.version){
       if(await get('seat:'+u.id)===game.id)await del('seat:'+u.id);
     }else alive.push(u);
   }
   game.players=alive;
   if(alive.length)await put('active:'+game.id,game);
   else {
     await del('active:'+game.id);
     if(await get(game.bucket)===game.id)await del(game.bucket);
   }
 };
 if(m&&!m.state){
   await stale(m);
   if(!m.players.some(u=>u.id===id))m=null;
 }
 if(m?.state&&now-m.time>=180000){
   m.state.winner=-1;m.state.rev++;
   await finish(m,-1);
 }
 if(b.op==='wallet')return {...await info(),active:m&&!m.done?m.id:null};
 if(b.op==='cancel'&&m&&!m.state&&m.id===b.game){
   m.players=m.players.filter(x=>x.id!==id);
   await del(seat);
   if(m.players.length)await put('active:'+m.id,m);
   else {await del('active:'+m.id);await del(m.bucket);}
   return info();
 }
 if(!m&&start){
   if(b.version!==config.version)fail('Masa ücretleri değişti. Yenile.',409);
   if(typeof b.classic!=='boolean')fail('Oyun türü gerekli');
   if(await balance(id)<config.entry)fail('Yetersiz çip',409);
   if(b.op==='join'&&!/^\d{8}$/.test(b.code))fail('8 haneli kod gir');
   const randomMatch=b.op==='match';
   const code=b.op==='create'?String(10000000+random(90000000)):b.code;
   const bucket=randomMatch?'queue:'+b.classic+':'+config.version:'code:'+code;
   const existing=await get(bucket);
   let waiting=existing&&await get('active:'+existing);
   if(waiting&&!waiting.state){await stale(waiting);if(!waiting.players.length)waiting=null;}
   if(b.op==='create'&&waiting)fail('Tekrar dene',409);
   if(b.op==='join'&&(!waiting||waiting.state||waiting.config.version!==config.version))fail('Masa bulunamadı veya ücret değişti',404);
   if(!waiting||waiting.state){
     waiting={id:uid(),code:randomMatch?'':code,classic:b.classic,players:[],config,bucket};
     await put(bucket,waiting.id);
   }
   m=waiting;
   m.players.push({id,name,avatar,seen:now});
   await put(seat,m.id);
   if(m.players.length===4){
     shuffle(m.players);
     for(const u of m.players)await credit(u.id,-m.config.entry);
     m.state=engine({p:0,classic:m.classic}).state;
     m.time=now;
     if(randomMatch)await del(bucket);
   }
   await put('active:'+m.id,m);
 }
 if(!m&&b.game&&b.game===await get('recent:'+id))m=await get('end:'+b.game);
 if(!m&&b.op==='move'&&b.game!==await get('recent:'+id))fail('Masa bulunamadı',409);
 if(!m)return info();
 const p=m.players.findIndex(u=>u.id===id);
 if(p<0)fail('Masaya erişilemedi',403);
 if(!m.state){
   m.players[p].seen=now;
   await put('active:'+m.id,m);
 }else if(b.op==='move'&&!m.done){
   if(b.game!==m.id||b.rev!==m.state.rev||typeof b.action!=='string'||b.action.length>80||
     !Array.isArray(b.ids)||b.ids.length>22||!b.ids.every(v=>valid(v,0,105)))fail('Hamle güncel değil',409);
   if(['aç','çift','işle'].includes(b.action))fail('Perleri ve hedefi kendin seç. Uygulamayı güncelle.',409);
   const next=engine({state:m.state,p,action:b.action,ids:b.ids});
   if(next.error)fail(next.error,409);
   m.state=next.state;
   m.time=now;
   if(m.state.winner!==null)await finish(m,m.state.winner);
   else await put('active:'+m.id,m);
 }
 return {...await info(),game:m.id,code:m.code,classic:m.classic,p,count:m.players.length,
   names:m.players.map(x=>x.name),avatars:m.players.map(x=>x.avatar),
   config:m.config,...quote(m.config),state:m.state?engine({state:m.state,p}).view:null};
}
