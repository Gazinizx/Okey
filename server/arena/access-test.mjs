import assert from 'node:assert/strict';
import {identifier,access} from './access.mjs';
import {Profile} from '../accounts/worker.mjs';
globalThis.self=globalThis;
const {Arena}=await import('./worker.mjs');
const stores=new Map(),env={};
for(const [kind,Class] of [['ARENA',Arena],['PROFILE',Profile]]){
 env[kind]={idFromName:n=>n,get:id=>{
 const rows=stores.get(id)??new Map();
 stores.set(id,rows);
 const storage={get:k=>rows.get(k),put:(k,v)=>rows.set(k,v),delete:k=>rows.delete(k)};
 const obj=new Class({storage,blockConcurrencyWhile:f=>f()},env);
 return {fetch:(u,r)=>obj.fetch(new Request(u,r))};
 }};
}
assert.equal(identifier('0532 000 00 00'),'+905320000000');
assert.equal(identifier('x@bad'),'');
assert.equal(identifier('1@hello.example'),'1@hello.example');
const b={op:'register',phone:'05320000000',name:'Öykü',avatar:1,login:'ADA@example.org',password:crypto.randomUUID()};
for(const phone of [undefined,'','bad','a@a.org','+905'])assert.equal((await access(env,{...b,phone})).status,400);
assert.equal((await access(env,{...b,login:b.phone})).status,400);
const account=await (await access(env,b)).json();
assert.ok(account.key);
assert.ok(!('phone' in account));
assert.ok([...stores.values()].some(s=>s.get('login')?.contact?.box));
assert.equal((await access(env,{...b,op:'signIn',login:b.phone})).status,403);
assert.equal((await access(env,b)).status,409);
const signin={...b,op:'signIn',login:'ada@example.org'};
assert.equal((await (await access(env,signin)).json()).key,account.key);
const linked={...b,op:'linkLogin',key:account.key,login:'old@example.org'};
assert.equal((await (await access(env,linked)).json()).id,account.id);
assert.equal((await (await access(env,{...b,op:'signIn',login:'old@example.org'})).json()).id,account.id);
for(let i=0;i<6;i++)assert.equal((await access(env,{...signin,password:crypto.randomUUID()})).status,403);
assert.equal((await access(env,signin)).status,429);
for(const v of stores.values()){
 const all=JSON.stringify([...v]);
 for(const s of [account.key,b.password,b.login,b.phone,identifier(b.phone),linked.login])assert.ok(!all.includes(s));
}
console.log('Email, phone, binding, private storage and throttling OK');
const oldFetch=globalThis.fetch;
let sent;
globalThis.fetch=async (_,opts)=>{
 sent=JSON.parse(opts.body);
 return new Response(null,{status:204});
};
env.VERIFY_URL='https://example.invalid/otp';
const test={...b,login:'verify@example.org'};
assert.equal((await access(env,test)).status,503);
env.VERIFY_TOKEN='fixture';
assert.equal((await access(env,test)).status,428);
assert.equal(sent.contact,test.login);
assert.match(sent.code,/^\d{6}$/);
const first=sent;
assert.equal((await access(env,test)).status,428);
assert.equal(sent,first);
assert.equal((await access(env,{...test,code:'bad'})).status,428);
assert.equal((await access(env,{...linked,login:test.login,code:sent.code})).status,428);
assert.equal((await access(env,{...test,code:sent.code})).status,200);
assert.equal((await access(env,{...test,op:'signIn'})).status,200);
const phone={...linked,login:'new@example.org'};
assert.equal((await access(env,phone)).status,428);
assert.equal((await access(env,{...phone,code:sent.code})).status,200);
assert.equal((await access(env,{...phone,code:sent.code})).status,428);
const limited={...test,login:'limit@example.org'};
await access(env,limited);
for(let i=0;i<5;i++)await access(env,{...limited,code:'invalid'});
assert.equal((await access(env,{...limited,code:sent.code})).status,428);
globalThis.fetch=oldFetch;
console.log('Conditional OTP, scope, rate limits and single use OK');
