export const html=`<!doctype html><html lang="tr"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Efsane101 · Yönetim</title>
<style nonce="NONCE">
*{box-sizing:border-box}body{margin:auto;background:radial-gradient(ellipse at top left,#144642,#081722 58%) fixed;color:#f4faf6;font:16px/1.5 system-ui;max-width:1100px;padding:3vw 5vw;min-height:100vh}
header,article,.row{display:flex;align-items:center;gap:12px;flex-wrap:wrap}header{justify-content:space-between;border-bottom:1px solid #ffffff20;padding-bottom:16px}b,small{color:#f6cf8d}header b{letter-spacing:4px}section{padding:24px;margin:20px 0;border:1px solid #ffffff24;background:#0e2430ed;border-radius:20px}
button,input{border:1px solid #ffffff32;color:#fff;background:#081d26;font:inherit;border-radius:10px;padding:10px 14px;max-width:100%}button{cursor:pointer;background:#f5cd89;color:#132632;font-weight:700}button:hover{filter:brightness(1.15)}button.alt{background:#1f3c47;color:white}button:disabled{opacity:.55}h2{margin:0 0 14px;font-size:21px}p,label{color:#c6d8db}article{padding:12px 0;border-top:1px solid #ffffff20}article span,.grow{flex:1;min-width:166px}label input{display:block;width:145px}#login{max-width:480px;margin:12vh auto}#login input{display:block;width:100%;margin:16px 0}#message{color:#ffd192;overflow-wrap:anywhere}#summary{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin:22px 0}#summary div{background:#ffffff0c;padding:16px;border-radius:15px}#summary strong{display:block;font-size:26px}code{user-select:all;overflow-wrap:anywhere;color:#9eeed1}small{display:block} [hidden]{display:none!important}
#account button{width:100%}details{margin-top:20px}summary{cursor:pointer;color:#bad0d7}#login input{margin:6px 0 16px}#login{margin:8vh auto}#error{color:#ffd192}
</style>
<header><b>♛ Efsane101</b><span>Yönetim paneli</span><button class="alt" id="exit" hidden>Çıkış</button></header>
<div id="message" role="status"></div>
<section id="login"><h2>Yönetici girişi</h2><form id="account"><label>E-posta adresi<input id="email" type="email" autocomplete="username" required maxlength="254"></label>
<label>Şifre<input id="password" type="password" autocomplete="current-password" required maxlength="128"></label>
<button type="submit">Giriş yap</button><p id="error" role="alert"></p></form>
<details id="legacy"><summary>Anahtarla giriş</summary><label>Yönetici veya moderatör anahtarı<input type="password" id="key" autocomplete="off"></label><button id="enter">Anahtarla gir</button></details>
<div id="setup" hidden><p>Yeni yönetici anahtarını güvenli bir yere kaydet. Bu ekran kapandığında tekrar gösterilmez.</p><code id="newkey"></code><p><button id="activate">Kaydettim, etkinleştir</button></p></div></section>
<main hidden id="main"><div id="summary"></div>
<section><h2>Çip yükleme limiti</h2><label>En düşük talep (çip)<input id="minimum" type="number" step="1" min="1" max="1000000" required></label><button id="setMinimum">Limiti kaydet</button><p id="limitNote"></p></section>
<section><div class="row"><h2 class="grow">Çip talepleri</h2><button class="alt" id="refresh">Yenile</button></div><div id="list"></div></section>
<section><h2>İncelemedeki maçlar</h2><div id="holds"></div></section>
<section><h2>Salonlar</h2><p id="income"></p><div id="graph"></div><div id="halls"></div></section>
<section><h2>Moderatör erişimi</h2><p>Tek anahtar ile yalnızca masa izleme ve şikâyet inceleme. Yeni anahtar eskisini iptal eder.</p>
<button id="grant">Anahtar oluştur</button><button id="revoke" class="alt">İptal et</button><code id="grantKey"></code></section>
<section id="live"><h2>Canlı masalar</h2><div id="watch"></div><div id="rooms"></div></section>
<section><h2>Oyuncular</h2><input id="search" placeholder="Ad veya oyuncu kodu"><div id="users"></div><div id="rows"></div></section>
<section id="cases"><h2>Şikâyetler</h2><div id="reports"></div></section>
<section><h2>Lobi duyurusu</h2><input maxlength="180" id="notice"><button id="publish">Yayınla</button></section>
<section><h2>Önceki sürüm için masa ayarları</h2><div class="row"><label>Giriş çipi<input id="entry" type="number" min="1" max="1000000"></label><label>Masa %<input id="table" type="number" min="0" max="99"></label><label>Kazanan %<input id="winner" type="number" min="0" max="99"></label></div>
<p id="preview"></p><button id="save">Ayarları kaydet</button><p>Değişiklik yeni masalara uygulanır. Kesintiler tam çipe aşağı yuvarlanır. Beraberlikte girişler iade edilir.</p></section>
<section><h2>Son işlemler</h2><div id="log"></div></section></main>
<script nonce="NONCE">
const $=id=>document.getElementById(id);
let accountSession=false;
let key='',revision=0,version=0,working=false;
function node(type,text){const el=document.createElement(type);el.textContent=text;return el}
const values=()=>({entry:+$('entry').value,table:+$('table').value,winner:+$('winner').value});
function preview(){const c=values(),p=c.entry*4,a=Math.floor(p*c.table/100),b=Math.floor((p-a)*c.winner/100);$('preview').textContent='Havuz '+p+'  ·  Masa kesintisi '+a+'  ·  Kazanan kesintisi '+b+'  ·  Net ödül '+(p-a-b)}

function action(label,fn){const el=node('button',label);el.onclick=fn;return el}
function line(parent,label,...items){
 const row=node('article',''),title=node('span',label);title.className='grow';row.append(title,...items);$(parent).append(row)
}
let watching='',lastHalls='',lastNotice;
function renderClub(d){
 for(const k of ['rooms','reports'])$(k).replaceChildren();
 for(const r of d.rooms){
 const buttons=[];
 if(r.started)buttons.push(action('İzle',()=>{watching=r.game;send('watch',{game:r.game})}));
 if(!d.moderator)buttons.push(action('Kapat',()=>{if(confirm('Masa kapatılsın ve alınan girişler iade edilsin mi?'))send('close',{game:r.game})}));
 line('rooms',[r.title,r.code,r.started?'Oyunda':'Bekliyor',r.count+'/4',r.config.name,r.names.filter(Boolean).join(', ')].join(' · '),...buttons)
 }
 for(const r of d.reports)line('reports',r.name+' ('+r.target+') · '+r.message+' · Bildiren '+r.from,action('İncelendi',()=>send('resolve',{ticket:r.ticket})));
 if(d.moderator)return;
 $('graph').replaceChildren();
 for(const p of d.trend){
 const meter=document.createElement('meter');meter.max=Math.max(1,...d.trend.map(t=>t.value));meter.value=p.value;line('graph',p.label+' · '+p.value+' çip',meter)
 }
 $('grant').onclick=()=>{if(confirm('Mevcut moderatör anahtarı geçersiz olacak. Devam edilsin mi?'))send('moderator',{next:Array.from(crypto.getRandomValues(new Uint8Array(32)),b=>b.toString(16).padStart(2,'0')).join('')})};
 $('revoke').onclick=()=>{if(confirm('Erişim iptal edilsin mi?'))send('moderator',{next:''})};
 $('income').textContent='Komisyon geliri (UTC) · '+['Bugün','Bu hafta','Bu ay'].map((label,i)=>label+' '+d.income[i]).join(' · ');
 if(lastNotice!==d.notice){lastNotice=d.notice;$('notice').value=d.notice||''}
 $('publish').onclick=()=>send('announce',{message:$('notice').value});
 if(lastHalls!==JSON.stringify(d.halls)){
 lastHalls=JSON.stringify(d.halls);$('halls').replaceChildren();
 for(const h of [...d.halls,{id:-1,name:'',entry:100,table:5,winner:5,version:0,enabled:true}]){
 const fields={},labels=[];
 for(const [key,title] of Object.entries({name:'Salon',entry:'Giriş',table:'Masa %',winner:'Kazanan %',enabled:'Açık'})){
 const label=node('label',title),e=document.createElement('input');fields[key]=e;
 e.type=key==='name'?'text':key==='enabled'?'checkbox':'number';e.value=h[key];e.checked=!!h[key];e.style.width=key==='name'?'140px':'85px';label.append(e);labels.push(label)}
 line('halls','',...labels,action(h.id<0?'Ekle':'Kaydet',()=>send('hall',{id:h.id,version:h.version,name:fields.name.value,entry:+fields.entry.value,table:+fields.table.value,winner:+fields.winner.value,enabled:fields.enabled.checked})))
 }}

 $('search').oninput=()=>{
 $('users').replaceChildren();
 for(const u of d.users.filter(u=>(u.name+' '+u.id).toLocaleLowerCase('tr').includes($('search').value.toLocaleLowerCase('tr'))).slice(0,25))
 line('users',(u.online?'● ':'')+u.name+' · '+u.id+' · '+u.wins+'/'+u.games,action('Hareketler',()=>send('inspect',{target:u.id})),action(u.banned?'Engeli kaldır':'Engelle',()=>{if(confirm(u.name+' için değişikliği onaylıyor musun?'))send('ban',{target:u.id,value:!u.banned})}))
 };$('search').oninput()
}
function render(d,init){
 renderClub(d);
 $('login').hidden=true;$('main').hidden=$('exit').hidden=false;
 $('key').value='';$('newkey').textContent='';
 for(const section of $('main').children)section.hidden=!!d.moderator&&!['live','cases'].includes(section.id);
 if(d.moderator)return;
 if(revision!==d.revision){
 revision=d.revision;$('minimum').value=d.minimum;
 $('limitNote').textContent='Alt sınır '+d.minimum+' çip. Üst sınır 1.000.000 çip. Değişiklik yeni taleplere uygulanır.'}
 if(init||version!==d.config.version){version=d.config.version;for(const k of ['entry','table','winner'])$(k).value=d.config[k];preview()}
 $('holds').replaceChildren();
 if(!d.holds.length)$('holds').append(node('p','İnceleme bekleyen maç yok.'));
 for(const h of d.holds){
 const info=[new Date(h.time).toLocaleString('tr-TR'),h.room.title,h.reason,h.room.players.map((p,i)=>(h.winners.includes(i)?'★ ':'')+p.name+' '+p.id.slice(0,8)).join(', '),'Ödül '+h.prize].join(' · ');
 line('holds',info,...[true,false].map(approve=>action(approve?'Ödülü aktar':'Girişleri iade et',()=>{if(confirm(info+' — '+(approve?'Ödül aktarılsın mı?':'Dört giriş iade edilsin mi?')))send('review',{game:h.room.id,approve})})))
 }
 $('summary').replaceChildren();
 for(const [label,k] of [['Tamamlanan el','games'],['Masa geliri','table'],['Kazanan kesintisi','winner'],['Onaylanan çip','issued']]){
 const box=node('div',label);box.append(node('strong',d.totals[k].toLocaleString('tr-TR')));$('summary').append(box)}
 $('list').replaceChildren();if(!d.pending.length)$('list').append(node('p','Bekleyen talep yok.'));
 for(const t of d.pending){
 const row=node('article',''),name=node('span',t.name+' · '+t.amount+' çip');name.append(node('small',new Date(t.time).toLocaleString('tr-TR')+' · '+t.id+' · Talep '+t.ticket.slice(-8)));row.append(name);
 for(const yes of [true,false]){
 const btn=node('button',yes?'Onayla':'Reddet');if(!yes)btn.className='alt';
 btn.onclick=()=>{if(confirm(t.name+' · '+t.amount+' çip talebini '+(yes?'onaylıyor':'reddediyor')+' musun?'))send('decide',{ticket:t.ticket,approve:yes})};row.append(btn)}$('list').append(row)}
 $('log').replaceChildren();for(const r of d.history){
 const row=node('article','');row.append(node('small',new Date(r.time).toLocaleString('tr-TR')),node('span',r.type+' · '+(r.name||'')+' '+(r.amount??(r.entry+' çip, %'+r.table+' / %'+r.winner))));$('log').append(row)}
}
async function send(op,extra={}){
 if(working)return;working=true;$('message').textContent=$('error').textContent='';
 try{
 const res=await fetch('/admin?request='+crypto.randomUUID(),{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({op,key,...extra})});
 const d=await res.json();
 if(res.status===403&&accountSession&&op==='dashboard'){location.reload();return}
 if(!res.ok)throw Error(d.error||'İşlem tamamlanamadı');
 if(d.token){
   accountSession=true;key=d.token;$('password').value='';working=false;
   setTimeout(()=>location.reload(),d.ttl);
   return send('dashboard')
 }
 if(d.setup){$('setup').hidden=false;$('newkey').textContent=Array.from(crypto.getRandomValues(new Uint8Array(32)),b=>b.toString(16).padStart(2,'0')).join('');return}
 if(d.active){key=extra.next;working=false;return send('dashboard')}
 if(d.roleUpdated){$('grantKey').textContent=extra.next||'Erişim iptal edildi';return}
 if(op==='watch'){
 if(watching!==extra.game)return;
 $('watch').replaceChildren(node('b','El '+d.round+' · Kalan taş '+d.stock),action('İzlemeyi bitir',()=>{watching='';$('watch').replaceChildren()}));
 d.seats.forEach((p,i)=>line('watch',(i===d.turn?'▶ ':'')+p.name+(p.bot?' · Bot':'')+' · '+p.count+' taş · '+p.score+' puan'));return}
 if(op==='inspect'){
 $('rows').replaceChildren(node('h2',extra.target+' · '+d.balance+' çip'));
 for(const s of d.snapshots)line('rows',new Date(s.day*86400000).toISOString().slice(0,10)+' · Günlük kayıt '+s.value);
 for(const r of d.rows)line('rows',new Date(r.time).toLocaleString('tr-TR')+' · '+r.reason+' · '+r.delta+' → '+r.value);return}
 render(d,op==='settings');
 }catch(e){if(op==='watch'){watching='';$('watch').replaceChildren()}$( $('main').hidden?'error':'message').textContent=e.message}finally{working=false}
}
$('account').onsubmit=e=>{e.preventDefault();key='';send('login',{email:$('email').value.trim(),password:$('password').value})};
$('enter').onclick=()=>{key=$('key').value.trim();send('dashboard')};
$('key').onkeydown=e=>{if(e.key==='Enter')$('enter').click()};
$('activate').onclick=()=>send('activate',{next:$('newkey').textContent});
$('exit').onclick=async()=>{
 $('main').hidden=true;
 try{if(accountSession)await fetch('/admin?request='+crypto.randomUUID(),{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({op:'logout',key}),keepalive:true})}
 finally{key='';location.reload()}
};$('refresh').onclick=()=>send('dashboard');
$('setMinimum').onclick=()=>{if($('minimum').reportValidity())send('minimum',{value:$('minimum').valueAsNumber,revision})};
$('save').onclick=()=>{if(['entry','winner','table'].every(k=>$(k).value!==''&&$(k).checkValidity()))send('settings',{...values(),version});else $('message').textContent='Geçerli tam sayı gir.'};
for(const id of ['entry','table','winner'])$(id).oninput=preview;
setInterval(()=>{if(watching&&!document.hidden)send('watch',{game:watching})},4000);
setInterval(()=>{if(!document.hidden&&!$('main').hidden)send('dashboard')},20000);
</script></html>`;
