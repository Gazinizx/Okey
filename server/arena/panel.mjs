export const html=`<!doctype html><html lang="tr"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Sedir Okey · Yönetim</title>
<style nonce="NONCE">
*{box-sizing:border-box}body{margin:auto;background:radial-gradient(ellipse at top left,#144642,#081722 58%) fixed;color:#f4faf6;font:16px/1.5 system-ui;max-width:1100px;padding:3vw 5vw;min-height:100vh}
header,article,.row{display:flex;align-items:center;gap:12px;flex-wrap:wrap}header{justify-content:space-between;border-bottom:1px solid #ffffff20;padding-bottom:16px}b,small{color:#f6cf8d}header b{letter-spacing:4px}section{padding:24px;margin:20px 0;border:1px solid #ffffff24;background:#0e2430ed;border-radius:20px}
button,input{border:1px solid #ffffff32;color:#fff;background:#081d26;font:inherit;border-radius:10px;padding:10px 14px;max-width:100%}button{cursor:pointer;background:#f5cd89;color:#132632;font-weight:700}button:hover{filter:brightness(1.15)}button.alt{background:#1f3c47;color:white}button:disabled{opacity:.55}h2{margin:0 0 14px;font-size:21px}p,label{color:#c6d8db}article{padding:12px 0;border-top:1px solid #ffffff20}article span,.grow{flex:1;min-width:166px}label input{display:block;width:145px}#login{max-width:480px;margin:12vh auto}#login input{display:block;width:100%;margin:16px 0}#message{color:#ffd192;overflow-wrap:anywhere}#summary{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin:22px 0}#summary div{background:#ffffff0c;padding:16px;border-radius:15px}#summary strong{display:block;font-size:26px}code{user-select:all;overflow-wrap:anywhere;color:#9eeed1}small{display:block} [hidden]{display:none!important}
</style>
<header><b>♠ SEDİR OKEY</b><span>Yönetim paneli</span><button class="alt" id="exit" hidden>Çıkış</button></header>
<div id="message" role="status"></div>
<section id="login"><h2>Yönetici girişi</h2><label>Yönetici veya ilk kurulum anahtarı<input type="password" id="key" autocomplete="off"></label><button id="enter">Giriş yap</button>
<div id="setup" hidden><p>Yeni yönetici anahtarını güvenli bir yere kaydet. Bu ekran kapandığında tekrar gösterilmez.</p><code id="newkey"></code><p><button id="activate">Kaydettim, etkinleştir</button></p></div></section>
<main hidden id="main"><div id="summary"></div>
<section><div class="row"><h2 class="grow">Çip talepleri</h2><button class="alt" id="refresh">Yenile</button></div><div id="list"></div></section>
<section><h2>Masa ayarları</h2><div class="row"><label>Giriş çipi<input id="entry" type="number" min="1" max="1000000"></label><label>Masa %<input id="table" type="number" min="0" max="99"></label><label>Kazanan %<input id="winner" type="number" min="0" max="99"></label></div>
<p id="preview"></p><button id="save">Ayarları kaydet</button><p>Değişiklik yeni masalara uygulanır. Kesintiler tam çipe aşağı yuvarlanır. Beraberlikte girişler iade edilir.</p></section>
<section><h2>Son işlemler</h2><div id="log"></div></section></main>
<script nonce="NONCE">
const $=id=>document.getElementById(id);
let key='',version=0,working=false;
function node(type,text){const el=document.createElement(type);el.textContent=text;return el}
const values=()=>({entry:+$('entry').value,table:+$('table').value,winner:+$('winner').value});
function preview(){const c=values(),p=c.entry*4,a=Math.floor(p*c.table/100),b=Math.floor((p-a)*c.winner/100);$('preview').textContent='Havuz '+p+'  ·  Masa kesintisi '+a+'  ·  Kazanan kesintisi '+b+'  ·  Net ödül '+(p-a-b)}
function render(d,init){
 $('login').hidden=true;$('main').hidden=$('exit').hidden=false;
 $('key').value='';$('newkey').textContent='';
 if(init||version!==d.config.version){version=d.config.version;for(const k of ['entry','table','winner'])$(k).value=d.config[k];preview()}
 $('summary').replaceChildren();
 for(const [label,k] of [['Tamamlanan el','games'],['Masa geliri','table'],['Kazanan kesintisi','winner'],['Onaylanan çip','issued']]){
 const box=node('div',label);box.append(node('strong',d.totals[k].toLocaleString('tr-TR')));$('summary').append(box)}
 $('list').replaceChildren();if(!d.pending.length)$('list').append(node('p','Bekleyen talep yok.'));
 for(const t of d.pending){
 const row=node('article',''),name=node('span',t.name+' · '+t.amount+' çip');name.append(node('small',new Date(t.time).toLocaleString('tr-TR')+' · '+t.id.slice(0,8)));row.append(name);
 for(const yes of [true,false]){
 const btn=node('button',yes?'Onayla':'Reddet');if(!yes)btn.className='alt';
 btn.onclick=()=>{if(confirm(t.name+' · '+t.amount+' çip talebini '+(yes?'onaylıyor':'reddediyor')+' musun?'))send('decide',{ticket:t.ticket,approve:yes})};row.append(btn)}$('list').append(row)}
 $('log').replaceChildren();for(const r of d.history){
 const row=node('article','');row.append(node('small',new Date(r.time).toLocaleString('tr-TR')),node('span',r.type+' · '+(r.name||'')+' '+(r.amount??(r.entry+' çip, %'+r.table+' / %'+r.winner))));$('log').append(row)}
}
async function send(op,extra={}){
 if(working)return;working=true;$('message').textContent='';
 try{
 const res=await fetch('/admin?request='+crypto.randomUUID(),{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({op,key,...extra})});
 const d=await res.json();if(!res.ok)throw Error(d.error||'İşlem tamamlanamadı');
 if(d.setup){$('setup').hidden=false;$('newkey').textContent=Array.from(crypto.getRandomValues(new Uint8Array(32)),b=>b.toString(16).padStart(2,'0')).join('');return}
 if(d.active){key=extra.next;working=false;return send('dashboard')}
 render(d,op==='settings');
 }catch(e){$('message').textContent=e.message}finally{working=false}
}
$('enter').onclick=()=>{key=$('key').value.trim();send('dashboard')};
$('key').onkeydown=e=>{if(e.key==='Enter')$('enter').click()};
$('activate').onclick=()=>send('activate',{next:$('newkey').textContent});
$('exit').onclick=()=>location.reload();$('refresh').onclick=()=>send('dashboard');
$('save').onclick=()=>{if(['entry','winner','table'].every(k=>$(k).value!==''&&$(k).checkValidity()))send('settings',{...values(),version});else $('message').textContent='Geçerli tam sayı gir.'};
for(const id of ['entry','table','winner'])$(id).oninput=preview;
setInterval(()=>{if(!document.hidden&&!$('main').hidden)send('dashboard')},20000);
</script></html>`;
