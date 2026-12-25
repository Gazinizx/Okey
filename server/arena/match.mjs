import {quote} from './core.mjs';
const run=b=>JSON.parse(globalThis.okeyMove(JSON.stringify(b)));
const fail=message=>{throw Object.assign(Error(message),{status:409})};
const room=(env)=>env.ARENA.get(env.ARENA.idFromName('ledger-v1'));
function deal(m){
 const s=run({p:0,classic:m.classic}).state;
 s.progressive=m.options.progressive;
 const start=(m.round-1)%4;
 if(start){[s.hands[start],s.hands[0]]=[s.hands[0],s.hands[start]];s.turn=start}
 s.rev=(m.state?.rev??-1)+1;
 m.state=s;m.passes=0;m.auto=[false,false,false,false];
}
export function init(seed,now){
 const m={...seed,round:1,scores:[0,0,0,0],history:[],messages:[],deadline:now+seed.options.seconds*1000};
 delete m.password;delete m.invited;delete m.kicked;
 deal(m);return m;
}
export function endHand(m,now){
 const s=m.state,w=s.winner;
 const scores=s.scores?[...s.scores]:m.players.map((_,i)=>w===i?-1:0);
 if(m.options.teams&&w>=0&&s.hands[w].length===0)scores[(w+2)%4]=0;
 m.scores=m.scores.map((n,i)=>n+scores[i]);
 m.history.push(scores);
 if(m.round<m.options.rounds){
   m.round++;deal(m);m.deadline=now+m.options.seconds*1000;return;
 }
 const points=m.options.teams?[m.scores[0]+m.scores[2],m.scores[1]+m.scores[3]]:m.scores;
 const min=Math.min(...points),seat=points.indexOf(min);
 m.winners=seat===points.lastIndexOf(min)?(m.options.teams?[seat,seat+2]:[seat]):[];
 s.winner=m.winners[0]??-1;
}
export function step(m,p,b,now){
 const s=m.state;
 if(m.winners)return false;
 m.auto??=[false,false,false,false];
 if(now>=m.deadline){
   const seat=s.turn;
   const doMove=(action,ids=[])=>{
     const next=run({state:m.state,p:seat,action,ids});
     if(next.error)fail(next.error);
     m.state=next.state;
   };
   if(s.taken!=null)doMove('iade');
   const result=run({state:m.state,p:seat,auto:true});
   if(result.error||result.state.rev===m.state.rev)fail('Bot hamlesi tamamlanamadı');
   m.state=result.state;m.auto[seat]=true;
   m.passes++;
   if(m.passes>=4){m.state.winner=-1;m.winners=[];}
 }else if(b.op==='move'){
   if(b.rev!==s.rev||typeof b.action!=='string'||b.action.length>80||!Array.isArray(b.ids)||b.ids.length>22||
      !b.ids.every(v=>Number.isInteger(v)&&v>=0&&v<=105))fail('Hamle güncel değil');
   if(['aç','çift','işle'].includes(b.action))fail('Perleri ve hedefi kendin seç. Uygulamayı güncelle.');
   const next=run({state:s,p,action:b.action,ids:b.ids});
   if(next.error)fail(next.error);
   m.auto[p]=false;
   m.state=next.state;
   if(s.turn!==m.state.turn)m.passes=0;
 }else if(b.op==='chat'){
   const message=typeof b.message==='string'?b.message.trim().slice(0,100):'';
   if(!m.options.chat||!message||now-(m.players[p].said||0)<1200)fail('Mesaj gönderilemedi');
   m.players[p].said=now;m.messages=[...m.messages,{p,message,time:now}].slice(-30);
   return true;
 }else return false;
 if(m.state.turn!==s.turn)m.deadline=now+m.options.seconds*1000;
 if(m.state.winner!==null&&!m.winners)endHand(m,now);
 return true;
}

export class Match{
 constructor(ctx,env){this.ctx=ctx;this.env=env}
 async fetch(req){
   if(new URL(req.url).pathname==='/watch'){
     const m=await this.ctx.storage.get('match');
     if(!m)return Response.json({error:'Masa hazır değil'},{status:409});
     return Response.json({round:m.round,turn:m.state.turn,stock:m.state.deck.length,
       seats:m.players.map((u,i)=>({name:u.name,count:m.state.hands[i].length,score:m.scores[i],bot:!!m.auto?.[i]}))});
   }
   if(req.headers.get('Upgrade')==='websocket'){
     const pair=new WebSocketPair();
     this.ctx.acceptWebSocket(pair[1]);
     return new Response(null,{status:101,webSocket:pair[0]});
   }
   const input=await req.json();
   return this.ctx.blockConcurrencyWhile(async()=>{
     try{return Response.json(await this.process(input))}
     catch(e){return Response.json({error:e.status?e.message:'Masa güncellenemedi'},{status:e.status||500})}
   });
 }
 webSocketClose(ws,code){ws.close(code===1000?1000:1001,'')}
 webSocketError(ws){ws.close(1011,'')}
 webSocketMessage(ws){ws.close(1008,'')}
 async alarm(){await this.ctx.blockConcurrencyWhile(()=>this.process(null))}
 async process(input){
   const db=this.ctx.storage,now=Date.now();
   let m=await db.get('match');
   if(!m&&!input?.seed) return {message:'Masa kapandı'};
   if(!m){
     m=init(input.seed,now);
     await db.put('match',m);await db.setAlarm(m.deadline);
   }
   if(!input&&m.receipt){await db.deleteAll();return}
   const p=input?m.players.findIndex(u=>u.id===input.id):-1;
   if(input&&p<0)fail('Masa kapalı');
   if(input?.receipt&&!m.winners){m.winners=[];m.state.winner=-1;m.state.rev++}
   const changed=step(m,p,input?.b??{},now);
   if(changed||!input||m.winners&&!m.receipt){
     await db.put('match',m);
     await db.setAlarm(m.winners?now+10000:m.deadline);
   }
   if(m.winners&&!m.receipt){
     const reply=await room(this.env).fetch('https://ledger/finish',{method:'POST',body:JSON.stringify({game:m.id,winners:m.winners})});
     if(!reply.ok)fail('Ödül hesaplanıyor');
     m.receipt=await reply.json();
     if(m.receipt.refund){m.winners=[];m.state.winner=-1}
     await db.put('match',m);await db.setAlarm(now+3700000);
   }
   if(changed||m.winners)for(const ws of this.ctx.getWebSockets()){
     try{ws.send('refresh');if(m.winners)ws.close(1000,'')}catch{}
   }
   if(!input)return;
   const view=run({state:m.state,p}).view;
   const receipt=input.receipt??m.receipt;
   const payout=receipt?.payout[input.id]??0;
   if(receipt?.refund)view.winner=-1;
   return {v:2,game:m.id,p,code:m.code,classic:m.classic,options:m.options,config:m.config,...quote(m.config),
     count:4,names:m.players.map(u=>u.name),avatars:m.players.map(u=>u.avatar),players:m.players.map(u=>u.id),
     auto:m.auto,state:view,round:m.round,scores:m.scores,history:m.history,deadline:m.deadline,now,
     held:receipt?.held??false,payout,winners:receipt?.winners??m.winners,balance:input.balance+(input.receipt?0:payout),
     messages:m.messages.filter(x=>!input.blocked.includes(m.players[x.p].id))};
 }
}
