import {quote,saveCash} from './core.mjs';
const fail=(message,status=409)=>{throw Object.assign(Error(message),{status})};
const check=(v,min,max)=>Number.isSafeInteger(v)&&v>=min&&v<=max;
const uuid=()=>crypto.randomUUID();
const random=n=>crypto.getRandomValues(new Uint32Array(1))[0]%n;
const text=(x,n)=>typeof x==='string'?x.replace(/[\u0000-\u001f\u007f-\u009f\u202a-\u202e]/g,'').trim().slice(0,n):'';
const names=['Başlangıç','Çay Bahçesi','Zümrüt','Safir','Yakut','Elmas','Efsane','VIP'];
const prices=[100,500,1000,5000,10000,50000,100000,500000];
const day=86400000;
function period(now){
 const d=new Date(now);
 return [Math.floor(now/day),Math.floor((now+3*day)/(7*day)),d.toISOString().slice(0,7)];
}
const list=async(db,prefix,limit=500)=>[...(await db.list({prefix,limit,reverse:true})).values()];
async function directory(db){
 const users=[];
 let startAfter;
 for(;;){
   const page=await db.list({prefix:'user:',limit:256,...(startAfter?{startAfter}:{})});
   users.push(...page.values());
   if(page.size<256)return users;
   startAfter=[...page.keys()].at(-1);
 }
}
const seats=r=>r.players.filter(Boolean);
const publicRoom=r=>({game:r.id,code:r.code,title:r.title,classic:r.classic,count:seats(r).length,owner:r.owner,
  config:r.config,...quote(r.config),options:r.options,started:r.started,names:r.players.map(p=>p?.name??''),avatars:r.players.map(p=>p?.avatar??0),
  ready:r.players.map(p=>!!p?.ready),players:r.players.map(p=>p?.id??''),startAt:r.startAt||0});
async function record(db,id,delta,reason,game,now){
 const value=(await db.get('cash:'+id)??0)+delta;
 if(!Number.isSafeInteger(value)||value<0)fail('Yetersiz çip');
 await saveCash(db,id,value,now);
 await db.put('movement:'+id+':'+now+':'+uuid(),{time:now,delta,reason,game,value});
}
export async function settle(db,game,winners,now,review=null){
 const r=review?.room??await db.get('club:'+game);
 if(!r)return await db.get('receipt:'+game);
 const fees=quote(r.config), payout={};
 const totals=await db.get('totals')??{games:0,issued:0,winner:0,table:0};
 let held=false;
 if(!Array.isArray(winners)||winners.some(i=>!check(i,0,3)))fail('Geçersiz sonuç');
 const refund=!winners.length;
 if(r.started&&(seats(r).length!==4||new Set(seats(r).map(u=>u.id)).size!==4))fail('Oyuncu kayıtları tutarsız');
 if(!refund&&(r.options.teams? winners.length!==2||winners[1]!==winners[0]+2 : winners.length!==1))fail('Kazanan listesi geçersiz');
 if(!refund&&!r.started)fail('El başlamadı');
 if(r.started){
   if(!refund&&!review){
     const pattern='series:'+r.players.map(u=>u.id).sort().join('.');
     const winnerIds=winners.map(i=>r.players[i].id).sort().join('.');
     const prior=await db.get(pattern);
     const count=prior?.winnerIds===winnerIds&&now-prior.time<3600000?prior.count+1:1;
     await db.put(pattern,{winnerIds,count,time:now});
     let reason=count>=4?'Aynı dört kişiyle art arda '+count+' galibiyet':'';
     // Eight consecutive losses to a small rotating pool, even across tables.
     for(const [i,player] of r.players.entries()){
       const k='lossRisk:'+player.id;
       if(winners.includes(i)){await db.delete(k);continue}
       const history=(await db.get(k)??[]).filter(x=>now-x.time<3600000).slice(-7);
       history.push({time:now,winnerIds});
       await db.put(k,history);
       if(!reason&&history.length===8&&new Set(history.map(x=>x.winnerIds)).size<=2)
         reason='Bir saat içinde en fazla iki kazanan gruba sekiz ardışık kayıp';
     }
     for(const w of winners){
       const winner=r.players[w];
       if((await db.get('user:'+winner.id))?.banned)reason='Engelli kazanan';
       for(const [j,loser] of r.players.entries()){
         if(winners.includes(j))continue;
         const k='pairRisk:'+winner.id+':'+loser.id;
         const recent=(await db.get(k)??[]).filter(t=>now-t<3600000).slice(-5);
         recent.push(now);await db.put(k,recent);
         if(!reason&&recent.length>=6)reason='Bir saatte aynı rakibe karşı en az altı galibiyet';
       }
     }
     if(reason){
       held=true;
       const room={id:r.id,title:r.title,classic:r.classic,config:r.config,players:r.players.map(({id,name})=>({id,name})),options:r.options,started:r.started};
       await db.put('hold:'+game,{room,winners,reason,time:now,prize:fees.prize});
     }
     if(count===4){
       const ticket=uuid(),u=r.players[winners[0]];
       await db.put('report:'+ticket,{ticket,from:'Sistem',target:u.id,name:u.name,message:'Aynı dört oyuncuyla art arda dört galibiyet. İnceleme önerilir.',time:now});
     }
   }
   if(!refund&&!held){
     totals.games++;totals.table+=fees.tableFee;totals.winner+=fees.winFee;
     await db.put('totals',totals);
     for(const [i,key] of period(now).entries()){
       const k='income:'+i+':'+key;
       await db.put(k,(await db.get(k)??0)+fees.tableFee+fees.winFee);
     }
   }
   if(!held)for(const [i,u] of r.players.entries()){
     const rank=refund?-1:winners.indexOf(i);
     const share=refund?r.config.entry:rank<0?0:Math.floor(fees.prize/winners.length)+(rank<fees.prize%winners.length?1:0);
     payout[u.id]=share;
     if(share)await record(db,u.id,share,refund?'İade':'Ödül',game,now);
     if(!refund){
       const key='user:'+u.id,profile=await db.get(key);
       const today=period(now)[0],week=period(now)[1];
       if(profile.mission?.day!==today)profile.mission={day:today,games:0};
       if(++profile.mission.games===3)profile.xp+=30;
       if(profile.cup?.week!==week)profile.cup={week,games:0,wins:0};
       if(profile.cup.games<5){profile.cup.games++;profile.cup.wins+=Number(rank>=0)}
       profile.recent=[{time:now,title:r.title,classic:r.classic,teams:r.options.teams,won:rank>=0,delta:share-r.config.entry},...(profile.recent??[])].slice(0,30);
       profile.games++;profile.wins+=Number(rank>=0);profile.xp+=rank>=0?25:5;
       for(const [j,t] of period(now).entries()){
         profile.ranks[j]={t,w:(profile.ranks[j]?.t===t?profile.ranks[j].w:0)+Number(rank>=0)};
       }
       await db.put(key,profile);
     }
   }
 }
 if(!review)for(const u of seats(r)){
   await db.delete('clubseat:'+u.id);
   await db.put('recentClub:'+u.id,r.id);
 }
 if(held||review)for(const u of seats(r)){
   const key='reviews:'+u.id;
   await db.put(key,Math.max(0,(await db.get(key)??0)+(held?1:-1)));
 }
 const receipt={payout,held,refund,time:now,winners:winners??[],game};
 if(r.started)receipt.rematch={members:r.players.map(u=>u.id),hall:r.config.id,options:r.options,title:r.title,classic:r.classic};
 await db.put('receipt:'+game,receipt);
 if(!review){await db.delete('club:'+game);await db.delete('pin:'+r.code)}else await db.delete('hold:'+game);
 await db.put('log:'+now+':'+uuid(),{time:now,type:held?'İncelemede':refund?'İade':'Ödül',name:r.title,amount:r.started?(refund?fees.pot:fees.prize):0,game});
 return receipt;
}
export async function expire(db,r,now){
 if(r.started)return;
 for(const [i,u] of r.players.entries()){
   if(u&&now-u.seen>35000){await db.delete('clubseat:'+u.id);r.players[i]=null;r.startAt=0}
 }
 if(!seats(r).length){await settle(db,r.id,[],now);return false}
 if(!seats(r).some(u=>u.id===r.owner))r.owner=seats(r)[0].id;
 await db.put('club:'+r.id,r);
 return true;
}
export async function club(db,who,b,now){
 const get=k=>db.get(k),put=(k,v)=>db.put(k,v),del=k=>db.delete(k);
 const base=await get('config')??{entry:100,table:5,winner:5,version:1};
 let halls=await get('halls')??names.map((name,id)=>({...base,id,name,entry:id?prices[id]:base.entry,enabled:true}));
 const log=(type,name,amount='')=>put('log:'+now+':'+uuid(),{time:now,type,name,amount});
 const find=async id=>typeof id==='string'&&id.length<=64&&await get('user:'+id);
 const {id,name,avatar}=who,op=b.op;
 const roomFor=async pid=>{const key=await get('clubseat:'+pid);return key?get('club:'+key):null};
 if(who.admin){
   if(op==='review'){
     const pending=await get('hold:'+b.game);
     if(!pending||typeof b.approve!=='boolean')fail('İnceleme bulunamadı');
     if(b.approve)for(const i of pending.winners)if((await find(pending.room.players[i].id))?.banned)fail('Engelli hesaba ödül verilemez');
     await settle(db,b.game,b.approve?pending.winners:[],now,pending);
     await log(b.approve?'Ödül serbest bırakıldı':'Girişler iade edildi',b.game,pending.prize);
   }else if(op==='hall'){
     if(!check(b.entry,1,1000000)||!check(b.table,0,99)||!check(b.winner,0,99)||!text(b.name,22)||typeof b.enabled!=='boolean')fail('Geçersiz salon');
     const index=b.id===-1?halls.length:b.id;
     if(!check(index,0,31)||index>halls.length||(halls[index]?.version??0)!==b.version)fail('Salonu yenile');
     if((await list(db,'club:')).some(r=>r.config.id===index&&!r.started))fail('Önce bekleyen masaları kapat');
     halls[index]={id:index,name:text(b.name,22),entry:b.entry,table:b.table,winner:b.winner,enabled:b.enabled,version:b.version+1};
     await put('halls',halls);await log('Salon',b.name,b.entry);
   }else if(op==='close'){
     if(!await get('club:'+b.game))fail('Masa kapalı');
     await settle(db,b.game,[],now);
   }else if(op==='ban'){
     const u=await find(b.target);if(!u)fail('Oyuncu bulunamadı');
     u.banned=!!b.value;await put('user:'+u.id,u);await log(u.banned?'Engel':'Engel kaldırıldı',u.name,u.id);
   }else if(op==='announce'){
     await put('notice',text(b.message,180));await log('Duyuru',text(b.message,180));
   }else if(op==='resolve'){
     if(!await get('report:'+b.ticket))fail('Kayıt bulunamadı');
     await del('report:'+b.ticket);await log('İncelendi',b.ticket);
   }else if(op==='inspect'){
     const u=await find(b.target);if(!u)fail('Oyuncu bulunamadı');
     return {snapshots:(await list(db,'snapshot:'+u.id+':',7)).sort((a,b)=>b.day-a.day),rows:await list(db,'movement:'+u.id+':',100),balance:await get('cash:'+u.id)??0};
   }
   const users=await directory(db);
   const trend=await Promise.all(Array.from({length:7},async(_,i)=>{const t=now-(6-i)*day;return {label:new Date(t).toISOString().slice(5,10),value:await get('income:0:'+period(t)[0])??0}}));
   return {holds:await list(db,'hold:',100),trend,halls,rooms:(await list(db,'club:')).map(publicRoom),reports:await list(db,'report:',100),
     users:users.map(({id,name,banned,games,wins,seen})=>({id,name,banned,games,wins,online:now-seen<45000})),
     notice:await get('notice'),income:await Promise.all(period(now).map(async(t,j)=>await get('income:'+j+':'+t)??0))};
 }
 const me=await find(id)??{id,name,avatar,games:0,wins:0,xp:0,ranks:[],friends:[],incoming:[],blocked:[],invites:[]};
 if(me.banned)fail('Hesap erişime kapalı',403);
 if(!me.seen||now-me.seen>10000||me.name!==name||me.avatar!==avatar){
   if(me.seen)await del('online:'+me.seen+':'+id);
   await put('online:'+now+':'+id,true);
   Object.assign(me,{seen:now,name,avatar});await put('user:'+id,me);
 }
 if(op==='presence')return {unread:me.incoming.length+me.invites.filter(i=>now-i.time<300000).length};
 const cash=async()=>await get('cash:'+id)??0;
 const userView=u=>({id:u.id,name:u.name,avatar:u.avatar,xp:u.xp,wins:u.wins,games:u.games,online:now-u.seen<45000});
 const personal=()=>({...userView(me),daily:me.daily===period(now)[0],played:me.mission?.day===period(now)[0]?me.mission.games:0,
   recent:me.recent??[],cup:me.cup?.week===period(now)[1]?me.cup:{wins:0,games:0}});
 const network=async()=>{
   const users=(await directory(db)).filter(u=>!u.banned&&!me.blocked.includes(u.id)&&!u.blocked.includes(id));
   const ranks=period(now).slice(1).map((t,i)=>users.map(u=>({...userView(u),score:u.ranks[i+1]?.t===t?u.ranks[i+1].w:0})).sort((a,b)=>b.score-a.score).slice(0,20));
   ranks.push(users.filter(u=>u.cup?.week===period(now)[1]&&u.cup.games===5).map(u=>({...userView(u),score:u.cup.wins})).sort((a,b)=>b.score-a.score).slice(0,20));
   const friends=users.filter(u=>me.friends.includes(u.id)).map(userView);
   for(const f of friends){const room=await roomFor(f.id);if(room&&!room.started&&(room.options.access==='public'||room.invited.includes(id)))f.code=room.code}
   friends.sort((a,b)=>Number(b.online)-Number(a.online)||a.name.localeCompare(b.name,'tr'));
   const sent=users.filter(u=>u.incoming.includes(id)).map(userView);
   const term=text(b.query,36).toLocaleLowerCase('tr');
   return {me:personal(),friends,ranks,sent,requests:users.filter(u=>me.incoming.includes(u.id)).map(userView),
     invites:me.invites.filter(i=>now-i.time<300000&&!me.blocked.includes(i.from)),blocked:me.blocked,
     results:term?users.filter(u=>u.id!==id&&!me.friends.includes(u.id)&&!me.incoming.includes(u.id)&&!u.incoming.includes(id)&&
       (u.name.toLocaleLowerCase('tr').includes(term)||u.id.startsWith(term))).slice(0,15).map(userView):[]};
 };
 if(op==='social')return network();
 if(op==='dismissInvite'){
   me.invites=me.invites.filter(i=>i.code!==b.code);
   await put('user:'+id,me);return network();
 }
 if(['friend','accept','decline','withdraw','remove','block','unblock','invite','report'].includes(op)){
   const u=await find(b.target);
   if(!u||u.id===id)fail('Oyuncu bulunamadı');
   const add=(a,v)=>{if(!a.includes(v))a.push(v)};
   const drop=(a,v)=>{const i=a.indexOf(v);if(i>=0)a.splice(i,1)};
   if(op==='report'){
     if(now-(me.reported||0)<30000)fail('Biraz bekle');
     const ticket=uuid();me.reported=now;
     await put('report:'+ticket,{ticket,from:id,target:u.id,name:u.name,message:text(b.message,160),time:now});
   }else if(op==='unblock')drop(me.blocked,u.id);
   else if(op==='decline')drop(me.incoming,u.id);
   else if(op==='withdraw')drop(u.incoming,id);
   else if(['remove','block'].includes(op)){
     for(const k of ['friends','incoming']){drop(me[k],u.id);drop(u[k],id)}
     if(op==='block'){
       add(me.blocked,u.id);
       me.invites=me.invites.filter(x=>x.from!==u.id);
       u.invites=u.invites.filter(x=>x.from!==id);
     }
   }else{
     if(me.blocked.includes(u.id)||u.blocked.includes(id)||u.banned)fail('Kullanıcıya ulaşılamadı');
     if(op==='friend'){
       if(u.incoming.length>=80||me.incoming.includes(u.id)||me.friends.includes(u.id))fail('İstek gönderilemedi');
       add(u.incoming,id);
     }
     if(op==='accept'){
       if(!me.incoming.includes(u.id))fail('İstek bulunamadı');
       drop(me.incoming,u.id);drop(u.incoming,id);add(me.friends,u.id);add(u.friends,id);
     }
     if(op==='invite'){
       const room=await roomFor(id);
       if(!room||room.started||!me.friends.includes(u.id)||room.owner!==id)fail('Davet için masa sahibi olmalısın');
       add(room.invited,u.id);await put('club:'+room.id,room);
       u.invites=[{from:id,name,code:room.code,time:now},...u.invites.filter(i=>i.code!==room.code)].slice(0,10);
     }
   }
   await put('user:'+u.id,u);await put('user:'+id,me);return network();
 }
 const preview=async()=>{
   if(!/^\d{8}$/.test(b.code))fail('8 haneli kod gir');
   const r=await get('club:'+await get('pin:'+b.code));
   if(!r||r.started||r.kicked.includes(id)||r.options.access==='invite'&&!r.invited.includes(id))fail('Masa kapalı veya davet gerekiyor');
   if(!await expire(db,r,now))fail('Masa kapandı');
   if(seats(r).length===4)fail('Masa dolu');
   return r;
 };
 if(op==='preview'){const r=await preview();return {...publicRoom(r),invited:r.invited.includes(id)}}
 const lobby=async()=>{
   const a=await roomFor(id);
   const users=[...(await db.list({prefix:'online:',start:'online:'+String(now-45000)})).values()];
   const rooms=await list(db,'club:');
   const hall=halls.find(h=>h.id===b.hall&&h.enabled)??halls.find(h=>h.enabled);
   return {v:2,reviews:await get('reviews:'+id)??0,minimum:(await get("chipPolicy"))?.minimum??100,active:a?.id,balance:await cash(),ticket:await get('last:'+id),halls:halls.filter(h=>h.enabled),
     config:hall??{entry:0},...(hall?quote(hall):{}),notice:await get('notice'),online:users.length,
     roomCount:rooms.length,rooms:rooms.filter(r=>!r.started&&r.options.access!=='invite'&&!r.kicked.includes(id)).map(publicRoom),
     me:personal(),unread:me.incoming.length+me.invites.filter(i=>now-i.time<300000).length};
 };
 if(op==='daily'){
   const date=period(now)[0];
   if(me.daily!==date){me.daily=date;me.xp+=10;await put('user:'+id,me)}
   return lobby();
 }
 if(op==='wallet')return lobby();
 if(!['create','join','again','match','ready','seat','kick','cancel','poll','move','chat','connect'].includes(op))fail('Geçersiz istek',403);
 let r=await roomFor(id);
 if(r&&['move','chat','connect'].includes(op)&&b.game!==r.id)fail('Yanlış masa');
 const compatible=async room=>{
   for(const u of seats(room)){
     if(me.blocked.includes(u.id)||(await find(u.id))?.blocked.includes(id))return false;
   }
   return true;
 };
 if(r&&!r.started&&!await expire(db,r,now))r=null;
 if(r&&!seats(r).some(u=>u.id===id))r=null;
 if(!r&&['create','match','join','again'].includes(op)){
   delete b.members;
   if(await get('seat:'+id))fail('Önce mevcut masanı tamamla');
   const hall=halls.find(x=>x.id===b.hall&&x.enabled);
   if(!hall||hall.version!==b.version)fail('Salon değişti. Yenile.');
   if(await cash()<hall.entry)fail('Yetersiz çip');
   if(typeof b.classic!=='boolean')fail('Oyun türü seç');
   if(op==='join'){
     r=await preview();
     if(r.id!==b.game||r.classic!==b.classic||r.config.id!==hall.id)fail('Masa bilgilerini tekrar onayla');
     if(r.options.access==='password'&&!r.invited.includes(id)&&r.password!==b.password)fail('Şifre hatalı');
   }
   if(op==='again'){
     const receipt=await get('receipt:'+b.game);
     if(!receipt?.rematch?.members.includes(id)||now-receipt.time>=3600000)fail('Tekrar oynanamaz');
     r=await get('club:'+receipt.rematch.next);
     if(!r&&receipt.rematch.next)fail('Tekrar masası kapandı');
     if(!r){b.options=receipt.rematch.options;b.title=receipt.rematch.title;b.classic=receipt.rematch.classic;b.members=receipt.rematch.members}
     if(receipt.rematch.hall!==hall.id||r?.started)fail('Salon değişti');
   }
   if(op==='match'){
     const candidates=(await list(db,'club:')).filter(x=>!x.started&&x.options.access==='public'&&x.classic===b.classic&&x.config.id===hall.id&&x.config.version===hall.version&&seats(x).length<4&&!x.kicked.includes(id)&&!seats(x).some(u=>me.blocked.includes(u.id)));
     candidates.sort((a,b)=>seats(b).length-seats(a).length||a.time-b.time);
     for(const candidate of candidates)if(await compatible(candidate)){r=candidate;break}
   }
   if(r&&r.kicked.includes(id))fail('Bu masaya katılamazsın');
   if(r&&!await compatible(r))fail('Masa uygun değil');
   if(r&&!await expire(db,r,now))r=null;
   if(!r){
     if(op==='join')fail('Masa kapandı');
     const o=op==='match'?{}:b.options??{};
     if(['teams','chat','progressive'].some(k=>o[k]!==undefined&&typeof o[k]!=='boolean'))fail('Masa ayarları geçersiz');
     const options={access:op==='again'?'invite':o.access??'public',teams:!!o.teams,progressive:!b.classic&&!!o.progressive,chat:o.chat!==false,rounds:o.rounds??1,seconds:o.seconds??30};
     if(!['public','password','invite'].includes(options.access)||![15,30,45].includes(options.seconds)||![1,3,5,7,11].includes(options.rounds))fail('Masa ayarları geçersiz');
     if(options.access==='password'&&!b.password)fail('Şifre gerekli');
     const code=String(10000000+random(90000000));
     if(await get('pin:'+code))fail('Tekrar dene');
     r={id:uuid(),code,config:hall,title:text(b.title,24)||name+' • '+hall.name,classic:b.classic,owner:id,players:[null,null,null,null],invited:op==='again'?b.members:[],kicked:[],options,time:now,password:b.password??null};
     if(op==='again'){
       const receipt=await get('receipt:'+b.game);receipt.rematch.next=r.id;await put('receipt:'+b.game,receipt);
       for(const pid of r.invited)if(pid!==id){const other=await find(pid);if(other){other.invites.unshift({from:id,name,code,time:now});other.invites=other.invites.slice(0,10);await put('user:'+pid,other)}}
     }
     await put('pin:'+code,r.id);
   }
   const available=r.players.map((p,i)=>p?-1:i).filter(i=>i>=0);
   if(!available.length)fail('Masa dolu');
   const index=op==='match'?available[random(available.length)]:available[0];
   if(me.invites.some(i=>i.code===r.code)){
     me.invites=me.invites.filter(i=>i.code!==r.code);
     await put('user:'+id,me);
   }
   r.players[index]={id,name,avatar,ready:false,seen:now};
   await put('clubseat:'+id,r.id);
 }
 if(!r){
   if(b.game&&await get('recentClub:'+id)===b.game){
     const receipt=await get('receipt:'+b.game);
     if(receipt?.rematch&&op==='poll'&&now-receipt.time<3600000)return {route:b.game,receipt,balance:await cash(),blocked:me.blocked};
   }
   return {...await lobby(),message:'Masa kapandı veya bekleme süresi doldu'};
 }
 if(!r.started){
   if(['move','chat','connect'].includes(op))fail('Oyun başlamadı');
   const p=r.players.findIndex(u=>u?.id===id);
   const mine=r.players[p];mine.seen=now;
   if(['cancel','ready','kick','seat'].includes(op)&&b.game!==r.id)fail('Yanlış masa');
   if(op==='ready'){
     if(typeof b.ready!=='boolean')fail('Hazır durumunu seç');
     mine.ready=b.ready;
   }
   if(op==='seat'){
     if(!check(b.place,0,3)||r.players[b.place])fail('Koltuk dolu');
     r.players[p]=null;r.players[b.place]=mine;mine.ready=false;
   }
   if(op==='cancel'||op==='kick'){
     if(op==='kick'&&(r.owner!==id||!check(b.place,0,3)||!r.players[b.place]||r.players[b.place].id!==b.target||p===b.place))fail('İzin yok');
     const index=op==='cancel'?p:b.place,depart=r.players[index].id;
     if(op==='kick')r.kicked.push(depart);
     await del('clubseat:'+depart);r.players[index]=null;
     if(depart===r.owner)r.owner=seats(r)[0]?.id;
   }
   if(!seats(r).length){await settle(db,r.id,[],now);return lobby()}
   if(r.players.every(u=>u?.ready)){
     r.startAt ||= now+5000;
     if(now>=r.startAt){
       for(const u of r.players){
         if((await find(u.id))?.banned)fail('Engelli oyuncu');
         await record(db,u.id,-r.config.entry,'Giriş',r.id,now);
       }
       r.started=now;
     }
   }else r.startAt=0;
   await put('club:'+r.id,r);
   if(op==='cancel')return lobby();
 }
 if(r.started)return {route:r.id,seed:r,balance:await cash(),blocked:me.blocked};
 return {v:2,...publicRoom(r),now,p:r.players.findIndex(u=>u?.id===id),balance:await cash()};
}
