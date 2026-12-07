const MODES = ["classic", "101"];
const COLORS = ["red", "blue", "black", "yellow"];
const json = (data, status = 200) => Response.json(data, { status });
function token() {
  const bytes = new Uint8Array(24);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, b => b.toString(16).padStart(2, "0")).join("");
}

function tileFace(tile,joker,assignments){if(tile.id==="false-joker-0"||tile.id==="false-joker-1")return{color:joker.color,number:joker.number};if(tile.color===joker.color&&tile.number===joker.number){const a=assignments?.[tile.id];return a&&COLORS.includes(a.color)&&Number.isInteger(a.number)&&a.number>=1&&a.number<=13?a:null;}if(tile.color&&tile.number)return{color:tile.color,number:tile.number};return null;}
function validMeld(tiles,joker,assignments={}){if(!Array.isArray(tiles)||tiles.length<3||tiles.length>13||new Set(tiles.map(t=>t.id)).size!==tiles.length)return false;const f=tiles.map(t=>tileFace(t,joker,assignments));if(f.some(x=>!x))return false;const set=f.every(x=>x.number===f[0].number)&&new Set(f.map(x=>x.color)).size===f.length&&f.length<=4;if(set)return true;if(new Set(f.map(x=>x.color)).size!==1)return false;const n=f.map(x=>x.number).sort((a,b)=>a-b);return new Set(n).size===n.length&&n.every((v,i)=>i===0||v===n[i-1]+1);}
function meldPoints(tiles,joker,assignments={}){return tiles.reduce((sum,t)=>sum+(tileFace(t,joker,assignments)?.number||0),0);}

function shuffledDeck() {
  const tiles = [];
  for (const color of COLORS) for (let number = 1; number <= 13; number++)
    for (let copy = 0; copy < 2; copy++)
      tiles.push({ id: `${color}-${number}-${copy}`, color, number, copy });
  tiles.push({ id: "false-joker-0", falseJoker: true }, { id: "false-joker-1", falseJoker: true });
  for (let i = tiles.length - 1; i > 0; i--) {
    const r = new Uint32Array(1); crypto.getRandomValues(r);
    const j = r[0] % (i + 1); [tiles[i], tiles[j]] = [tiles[j], tiles[i]];
  }
  return tiles;
}
export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/" || url.pathname === "/health")
      return json({ name: "Okey", status: "online", version: "0.2.0", modes: MODES, seats: 4 });
    const match = url.pathname.match(/^\/rooms\/([a-zA-Z0-9_-]{1,48})(?:\/(join|start|action))?$/);
    if (!match) return json({ error: "Not found" }, 404);
    return env.TABLES.get(env.TABLES.idFromName(match[1])).fetch(request);
  }
};
export class OkeyTable {
  constructor(state) {
    this.state = state;
    this.state.blockConcurrencyWhile(async () => {
      this.state.storage.sql.exec("CREATE TABLE IF NOT EXISTS players (player_id TEXT PRIMARY KEY, token TEXT NOT NULL, seat INTEGER NOT NULL, joined_at INTEGER NOT NULL)");
      this.state.storage.sql.exec("CREATE TABLE IF NOT EXISTS game (id INTEGER PRIMARY KEY, mode TEXT NOT NULL, status TEXT NOT NULL, turn INTEGER NOT NULL, dealer INTEGER NOT NULL, indicator TEXT, joker_color TEXT, joker_number INTEGER, wall TEXT NOT NULL, discards TEXT NOT NULL, hands TEXT NOT NULL, phase TEXT NOT NULL DEFAULT 'draw', melds TEXT NOT NULL DEFAULT '[]', opened TEXT NOT NULL DEFAULT '[]', scores TEXT NOT NULL DEFAULT '{}')");
      try { this.state.storage.sql.exec("ALTER TABLE game ADD COLUMN scores TEXT NOT NULL DEFAULT '{}'"); } catch {}
      try { this.state.storage.sql.exec("ALTER TABLE game ADD COLUMN phase TEXT NOT NULL DEFAULT 'draw'"); } catch {}
      try { this.state.storage.sql.exec("ALTER TABLE game ADD COLUMN melds TEXT NOT NULL DEFAULT '[]'"); } catch {}
      try { this.state.storage.sql.exec("ALTER TABLE game ADD COLUMN opened TEXT NOT NULL DEFAULT '[]'"); } catch {}
      try { this.state.storage.sql.exec("ALTER TABLE game ADD COLUMN phase TEXT NOT NULL DEFAULT 'draw'"); } catch {}
    });
  }
  players() { return this.state.storage.sql.exec("SELECT player_id,seat FROM players ORDER BY seat").toArray(); }
  game() { return this.state.storage.sql.exec("SELECT * FROM game WHERE id=1").toArray()[0] || null; }
  auth(value) { return this.state.storage.sql.exec("SELECT player_id,seat FROM players WHERE token=?", value).toArray()[0] || null; }
  snapshot(g) {
    return { status: g.status, mode: g.mode, turn: g.turn, dealer: g.dealer,
      indicator: g.indicator ? JSON.parse(g.indicator) : null,
      joker: g.joker_color ? { color: g.joker_color, number: g.joker_number } : null,
      players: this.players(), discards: JSON.parse(g.discards), melds: JSON.parse(g.melds || "[]"), openedSeats: JSON.parse(g.opened || "[]"), phase: g.phase || "draw", scores: JSON.parse(g.scores || "{}"), wallCount: JSON.parse(g.wall).length };
  }
  async fetch(request) {
    const url = new URL(request.url), path = url.pathname;
    if (path.endsWith("/join") && request.method === "POST") {
      const body = await request.json().catch(() => null);
      const playerId = String(body?.playerId || ""), mode = String(body?.mode || "classic");
      if (!/^[a-zA-Z0-9_-]{1,64}$/.test(playerId)) return json({ error: "Geçerli playerId gerekli" }, 400);
      if (!MODES.includes(mode)) return json({ error: "Geçersiz oyun modu" }, 400);
      const old = this.state.storage.sql.exec("SELECT player_id,token,seat FROM players WHERE player_id=?", playerId).toArray()[0];
      if (old) return json({ playerId, token: old.token, seat: old.seat, players: this.players() });
      const g = this.game(), players = this.players();
      if (g && g.status !== "waiting") return json({ error: "Oyun başlamış" }, 409);
      if (players.length >= 4) return json({ error: "Masa dolu" }, 409);
      if (g && g.mode !== mode) return json({ error: "Masa modu uyuşmuyor" }, 409);
      const seat = [0,1,2,3].find(n => !players.some(p => p.seat === n)), secret = token();
      this.state.storage.sql.exec("INSERT INTO players(player_id,token,seat,joined_at) VALUES(?,?,?,?)", playerId, secret, seat, Date.now());
      if (!g) this.state.storage.sql.exec("INSERT INTO game(id,mode,status,turn,dealer,wall,discards,hands) VALUES(1,?,'waiting',0,0,'[]','[]','{}')", mode);
      return json({ playerId, token: secret, seat, players: this.players(), status: "waiting" });
    }
    if (path.endsWith("/start") && request.method === "POST") {
      const body = await request.json().catch(() => null), player = this.auth(String(body?.token || "")), g = this.game();
      if (!player) return json({ error: "Yetkisiz" }, 401);
      if (!g || g.status !== "waiting" || this.players().length !== 4) return json({ error: "Başlamak için dört oyuncu gerekli" }, 409);
      const tiles = shuffledDeck(), random = new Uint32Array(1); crypto.getRandomValues(random);
      const dealer = random[0] % 4, indicator = tiles.shift();
      if (indicator.falseJoker) return json({ error: "Gösterge tekrar denenmeli" }, 503);
      const hands = {};
      for (const p of this.players()) hands[p.player_id] = tiles.splice(0, p.seat === dealer ? (g.mode === "classic" ? 15 : 22) : (g.mode === "classic" ? 14 : 21));
      this.state.storage.sql.exec("UPDATE game SET status='playing',turn=?,dealer=?,indicator=?,joker_color=?,joker_number=?,wall=?,discards='[]',hands=?,phase='discard',melds='[]',opened='[]',scores='{}' WHERE id=1",
        dealer, dealer, JSON.stringify(indicator), indicator.color, indicator.number === 13 ? 1 : indicator.number + 1, JSON.stringify(tiles), JSON.stringify(hands));
      return json({ state: this.snapshot(this.game()), hand: hands[player.player_id] });
    }
    if (path.endsWith("/action") && request.method === "POST") {
      const body = await request.json().catch(() => null), player = this.auth(String(body?.token || "")), g = this.game();
      if (!player) return json({ error: "Yetkisiz" }, 401);
      if (!g || g.status !== "playing") return json({ error: "Oyun aktif değil" }, 409);
      if (player.seat !== g.turn) return json({ error: "Sıra sende değil" }, 409);
      const hands = JSON.parse(g.hands), wall = JSON.parse(g.wall), discards = JSON.parse(g.discards), hand = hands[player.player_id];
      if (body?.type === "extend") {
        if (g.mode !== "101" || g.phase !== "discard") return json({ error: "Taş işleme bu aşamada yapılamaz" }, 409);
        const table = JSON.parse(g.melds || "[]"), opened = JSON.parse(g.opened || "[]");
        if (!opened.includes(player.seat)) return json({ error: "Önce 101 açmalısın" }, 409);
        const index = Number(body.meldIndex), ids = Array.isArray(body.tileIds) ? body.tileIds : [];
        if (!Number.isInteger(index) || index < 0 || index >= table.length || !ids.length) return json({ error: "Geçersiz per veya taş seçimi" }, 400);
        const meld = table[index], used = new Set(table.flatMap(m => m.tiles.map(t => t.id)));
        const additions = ids.map(id => hand.find(t => t.id === id));
        if (additions.some(t => !t) || ids.some(id => used.has(id)) || new Set(ids).size !== ids.length) return json({ error: "Taş elde yok veya zaten kullanılmış" }, 400);
        const assignments = { ...(meld.assignments || {}), ...(body.jokerAssignments || {}) };
        const combined = [...meld.tiles, ...additions];
        if (!validMeld(combined, { color: g.joker_color, number: g.joker_number }, assignments)) return json({ error: "Eklenen taşlar peri bozmamalı" }, 409);
        for (const id of ids) hand.splice(hand.findIndex(t => t.id === id), 1);
        table[index] = { ...meld, tiles: combined, assignments };
        this.state.storage.sql.exec("UPDATE game SET hands=?,melds=? WHERE id=1", JSON.stringify(hands), JSON.stringify(table));
      } else if (body?.type === "open") {
        if (g.mode !== "101" || g.phase !== "discard") return json({ error: "Per açma bu aşamada yapılamaz" }, 409);
        const melds = Array.isArray(body.melds) ? body.melds : [];
        if (!melds.length) return json({ error: "En az bir per gerekli" }, 400);
        const table = JSON.parse(g.melds || "[]"), opened = JSON.parse(g.opened || "[]");
        const joker = { color: g.joker_color, number: g.joker_number };
        const used = new Set(), submitted = []; let points = 0;
        for (const m of melds) {
          const ids = Array.isArray(m.tileIds) ? m.tileIds : [], tiles = ids.map(id => hand.find(t => t.id === id));
          if (tiles.some(t => !t) || ids.some(id => used.has(id))) return json({ error: "Taş elde yok veya tekrar seçildi" }, 400);
          const assignments = m.jokerAssignments || {};
          if (!validMeld(tiles, joker, assignments)) return json({ error: "Geçersiz per" }, 400);
          ids.forEach(id => used.add(id)); points += meldPoints(tiles, joker, assignments);
          submitted.push({ tiles, assignments, owner: player.seat });
        }
        if (!opened.includes(player.seat) && points < 101) return json({ error: "İlk açılış 101 puan olmalı", points }, 409);
        for (const id of used) hand.splice(hand.findIndex(t => t.id === id), 1);
        table.push(...submitted); if (!opened.includes(player.seat)) opened.push(player.seat);
        this.state.storage.sql.exec("UPDATE game SET hands=?,melds=?,opened=? WHERE id=1", JSON.stringify(hands), JSON.stringify(table), JSON.stringify(opened));
      } else if (body?.type === "draw") {
        if (g.phase !== "draw") return json({ error: "Önce elindeki taşı atmalısın" }, 409);
        if (body.source === "discard") {
          if (!discards.length) return json({ error: "Atılan taş yok" }, 409);
          hand.push(discards.pop());
        } else {
          if (!wall.length) return json({ error: "Orta taşlar bitti" }, 409);
          hand.push(wall.pop());
        }
        this.state.storage.sql.exec("UPDATE game SET wall=?,discards=?,hands=?,phase='discard' WHERE id=1", JSON.stringify(wall), JSON.stringify(discards), JSON.stringify(hands));
      } else if (body?.type === "discard") {
        if (g.phase !== "discard") return json({ error: "Önce taş çekmelisin" }, 409);
        const index = hand.findIndex(t => t.id === body.tileId);
        if (index < 0) return json({ error: "Bu taş elinde değil" }, 400);
        discards.push(hand.splice(index, 1)[0]);
        if (g.mode === "101" && hand.length === 0) {
          const opened = JSON.parse(g.opened || "[]");
          if (!opened.includes(player.seat)) return json({ error: "Bitirmek için önce açmış olmalısın" }, 409);
          const scores = {};
          for (const p of this.players()) {
            if (p.seat === player.seat) scores[p.seat] = -101;
            else {
              const remaining = hands[p.player_id] || [];
              const value = remaining.reduce((sum,t) => sum + (t.id.startsWith("false-joker") ? g.joker_number : t.number), 0);
              scores[p.seat] = value * (opened.includes(p.seat) ? 1 : 2);
            }
          }
          this.state.storage.sql.exec("UPDATE game SET status='finished',discards=?,hands=?,scores=?,phase='finished' WHERE id=1", JSON.stringify(discards), JSON.stringify(hands), JSON.stringify(scores));
        } else {
          this.state.storage.sql.exec("UPDATE game SET turn=?,wall=?,discards=?,hands=?,phase='draw' WHERE id=1", (g.turn + 1) % 4, JSON.stringify(wall), JSON.stringify(discards), JSON.stringify(hands));
        }
      } else return json({ error: "Geçersiz hamle" }, 400);
      const next = this.game(), state = this.snapshot(next);
      for (const socket of this.state.getWebSockets()) {
        const attachment = socket.deserializeAttachment();
        socket.send(JSON.stringify({ type: "state", state, hand: hands[attachment.playerId] || [] }));
      }
      return json({ state, hand });
    }
    if (request.headers.get("Upgrade") === "websocket") {
      const player = this.auth(url.searchParams.get("token") || "");
      if (!player) return json({ error: "Yetkisiz" }, 401);
      const pair = new WebSocketPair(), client = pair[0], server = pair[1];
      this.state.acceptWebSocket(server); server.serializeAttachment({ playerId: player.player_id });
      const g = this.game();
      server.send(JSON.stringify({ type: "snapshot", state: g ? this.snapshot(g) : { status: "waiting" },
        hand: g ? (JSON.parse(g.hands)[player.player_id] || []) : [] }));
      return new Response(null, { status: 101, webSocket: client });
    }
    if (request.method === "GET") { const g = this.game(); return json({ state: g ? this.snapshot(g) : { status: "waiting" }, players: this.players() }); }
    return json({ error: "Method not allowed" }, 405);
  }
  webSocketMessage(socket, message) {
    let event; try { event = JSON.parse(typeof message === "string" ? message : new TextDecoder().decode(message)); }
    catch { socket.send(JSON.stringify({ type: "error", message: "Invalid JSON" })); return; }
    if (event.type === "ping") socket.send(JSON.stringify({ type: "pong" }));
    else socket.send(JSON.stringify({ type: "error", message: "Use authenticated action endpoint" }));
  }
  webSocketClose(socket) { try { socket.close(); } catch {} }
}