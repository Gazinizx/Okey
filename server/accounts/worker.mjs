const reply = (data, status = 200) => Response.json(data, {
  status, headers: {'Cache-Control':'no-store', 'X-Content-Type-Options':'nosniff'}
});

export default {
  async fetch(req, env) {
    if (req.method !== 'POST' || new URL(req.url).pathname !== '/profile') return reply({},404);
    if (req.headers.get('content-type')?.split(';')[0] !== 'application/json') return reply({},415);
    const length = Number(req.headers.get('content-length'));
    if (!length || length > 512) return reply({},413);
    const ip = req.headers.get('CF-Connecting-IP');
    if (!ip || !(await env.LIMIT.limit({key:ip})).success) return reply({},429);
    const body = await req.json().catch(()=>null);
    if (!['create','login','update','delete'].includes(body?.op)) return reply({},400);
    const {op, name, avatar} = body;
    if (op==='create' || op==='update') {
      if (typeof name !== 'string' || !/^[\p{L}\p{N}][\p{L}\p{N} _.-]{1,15}$/u.test(name) ||
          !Number.isInteger(avatar) || avatar < 0 || avatar > 3) return reply({},400);
    }
    const key = op==='create' ? crypto.randomUUID().replaceAll('-','') : body.key;
    if (typeof key !== 'string' || !/^[a-f0-9]{32}$/.test(key)) return reply({},403);
    const digest = await crypto.subtle.digest('SHA-256',new TextEncoder().encode(key));
    const id = Array.from(new Uint8Array(digest),x=>x.toString(16).padStart(2,'0')).join('');
    const store = env.PROFILE.get(env.PROFILE.idFromName(id));
    const res = await store.fetch('https://internal/',{method:'POST',body:JSON.stringify({op,name,avatar})});
    if (!res.ok) return reply({},res.status);
    const profile = await res.json();
    return reply(op==='create' ? {...profile,key} : profile);
  }
};

export class Profile {
  constructor(ctx) { this.ctx = ctx; }
  async fetch(req) {
    const {op,name,avatar} = await req.json();
    return this.ctx.blockConcurrencyWhile(async()=>{
      const db = this.ctx.storage;
      const saved = await db.get('player');
      if (op==='create' && saved) return reply({},409);
      if (op!=='create' && !saved) return reply({},403);
      if (op==='login') return reply(saved);
      if (op==='delete') {
        await db.deleteAll();
        return reply({});
      }
      const player = {id:saved?.id ?? crypto.randomUUID(), name, avatar};
      await db.put('player',player);
      return reply(player);
    });
  }
}
