(function () {
  const COLORS = ['red', 'black', 'blue', 'yellow'];
  const BOT_NAMES = ['Bot Kemal', 'Bot Zeynep', 'Bot Demir'];

  function createDeck() {
    const deck = [];
    let idx = 0;
    for (let copy = 0; copy < 2; copy++) {
      for (const color of COLORS) {
        for (let number = 1; number <= 13; number++) {
          deck.push({ id: `lt_${idx++}`, color, number, isFakeOkey: false });
        }
      }
    }
    deck.push({ id: `lt_${idx++}`, color: 'fake', number: 0, isFakeOkey: true });
    deck.push({ id: `lt_${idx++}`, color: 'fake', number: 0, isFakeOkey: true });
    for (let i = deck.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [deck[i], deck[j]] = [deck[j], deck[i]];
    }
    return deck;
  }

  function isOkeyTile(tile, okeyDef) {
    if (!tile || !okeyDef || tile.isFakeOkey) return false;
    return tile.color === okeyDef.color && tile.number === okeyDef.number;
  }

  function effTile(tile, okeyDef) {
    if (isOkeyTile(tile, okeyDef)) return { wildcard: true, color: null, number: 0, tile };
    if (tile.isFakeOkey) return { wildcard: false, color: okeyDef.color, number: okeyDef.number, tile };
    return { wildcard: false, color: tile.color, number: tile.number, tile };
  }

  function evalSet(tiles, okeyDef) {
    if (!tiles || tiles.length < 3 || tiles.length > 4) return null;
    const eff = tiles.map((t) => effTile(t, okeyDef));
    const conc = eff.filter((e) => !e.wildcard);
    if (conc.length === 0) return null;
    const num = conc[0].number;
    const seen = new Set();
    for (const c of conc) {
      if (c.number !== num || seen.has(c.color)) return null;
      seen.add(c.color);
    }
    return { type: 'set', points: num * tiles.length, tiles };
  }

  function evalRun(tiles, okeyDef, allowWrap) {
    if (!tiles || tiles.length < 3 || tiles.length > 13) return null;
    const eff = tiles.map((t) => effTile(t, okeyDef));
    const wilds = eff.filter((e) => e.wildcard).map((e) => e.tile);
    const conc = eff.filter((e) => !e.wildcard);
    if (conc.length === 0) return null;
    const color = conc[0].color;
    if (conc.some((c) => c.color !== color)) return null;
    const nums = conc.map((c) => c.number);
    if (new Set(nums).size !== nums.length) return null;

    const len = tiles.length;
    const maxStart = allowWrap ? 14 - len + 1 : 13 - len + 1;
    for (let start = 1; start <= maxStart; start++) {
      const seq = [];
      for (let k = 0; k < len; k++) {
        const v = start + k;
        seq.push(v === 14 ? 1 : v);
      }
      const set = new Set(seq);
      if (nums.every((n) => set.has(n)) && seq.length - conc.length === wilds.length) {
        const byNum = new Map(conc.map((c) => [c.number, c.tile]));
        const ordered = [];
        let w = 0;
        for (const n of seq) ordered.push(byNum.has(n) ? byNum.get(n) : wilds[w++]);
        return { type: 'run', points: seq.reduce((a, b) => a + b, 0), tiles: ordered };
      }
    }
    return null;
  }

  function evalPair(tiles, okeyDef) {
    if (!tiles || tiles.length !== 2) return null;
    const a = effTile(tiles[0], okeyDef);
    const b = effTile(tiles[1], okeyDef);
    if (a.wildcard || b.wildcard) return { type: 'pair', points: 0, tiles };
    if (a.color === b.color && a.number === b.number) return { type: 'pair', points: 0, tiles };
    return null;
  }

  function evalMeld(tiles, okeyDef, allowWrap) {
    return evalSet(tiles, okeyDef) || evalRun(tiles, okeyDef, allowWrap);
  }

  function checkSevenPairs(hand14, okeyDef) {
    if (hand14.length !== 14) return false;
    const eff = hand14.map((t) => effTile(t, okeyDef));
    let w = eff.filter((e) => e.wildcard).length;
    const conc = eff.filter((e) => !e.wildcard);
    const counts = new Map();
    for (const c of conc) {
      const k = `${c.color}:${c.number}`;
      counts.set(k, (counts.get(k) || 0) + 1);
    }
    let singles = 0;
    for (const cnt of counts.values()) {
      if (cnt % 2 === 1) singles++;
    }
    if (w < singles) return false;
    return (w - singles) % 2 === 0;
  }

  function validateClassicWin(hand14, okeyDef) {
    if (hand14.length !== 14) return { valid: false };
    if (checkSevenPairs(hand14, okeyDef)) return { valid: true, winType: 'pairs' };

    const eff = hand14.map((t) => effTile(t, okeyDef));
    const wildCount = eff.filter((e) => e.wildcard).length;
    const conc = eff
      .filter((e) => !e.wildcard)
      .sort((a, b) => (a.color === b.color ? a.number - b.number : a.color.localeCompare(b.color)));
    const used = new Array(conc.length).fill(false);

    function solve(wLeft) {
      const firstIdx = used.findIndex((u) => !u);
      if (firstIdx === -1) return wLeft === 0;
      const first = conc[firstIdx];

      // Sets
      const byCol = new Map();
      for (let i = firstIdx + 1; i < conc.length; i++) {
        if (!used[i] && conc[i].number === first.number && conc[i].color !== first.color && !byCol.has(conc[i].color)) {
          byCol.set(conc[i].color, i);
        }
      }
      const cols = Array.from(byCol.values());
      const subs = [[]];
      for (const idx of cols) {
        const curLen = subs.length;
        for (let s = 0; s < curLen; s++) {
          if (subs[s].length < 3) subs.push([...subs[s], idx]);
        }
      }
      for (const sub of subs) {
        const cCount = 1 + sub.length;
        for (let aw = 0; aw <= wLeft; aw++) {
          if (cCount + aw < 3 || cCount + aw > 4) continue;
          used[firstIdx] = true;
          sub.forEach((i) => (used[i] = true));
          if (solve(wLeft - aw)) return true;
          used[firstIdx] = false;
          sub.forEach((i) => (used[i] = false));
        }
      }

      // Runs
      const byNum = new Map();
      for (let i = firstIdx + 1; i < conc.length; i++) {
        if (!used[i] && conc[i].color === first.color && !byNum.has(conc[i].number)) {
          byNum.set(conc[i].number, i);
        }
      }
      for (let len = 3; len <= 13; len++) {
        for (let start = 1; start <= 14 - len + 1; start++) {
          const seq = [];
          for (let k = 0; k < len; k++) {
            const v = start + k;
            seq.push(v === 14 ? 1 : v);
          }
          if (!seq.includes(first.number)) continue;
          let miss = 0;
          const picked = [];
          for (const n of seq) {
            if (n === first.number) continue;
            if (byNum.has(n)) picked.push(byNum.get(n));
            else miss++;
          }
          if (miss > wLeft) continue;
          used[firstIdx] = true;
          picked.forEach((i) => (used[i] = true));
          if (solve(wLeft - miss)) return true;
          used[firstIdx] = false;
          picked.forEach((i) => (used[i] = false));
        }
      }
      return false;
    }

    return { valid: solve(wildCount), winType: 'standard' };
  }

  function scoreSynergy(tile, hand, okeyDef) {
    if (isOkeyTile(tile, okeyDef)) return 1000;
    const e = effTile(tile, okeyDef);
    let s = 0;
    for (const o of hand) {
      if (o.id === tile.id) continue;
      const oe = effTile(o, okeyDef);
      if (oe.wildcard) { s += 8; continue; }
      if (oe.number === e.number && oe.color !== e.color) s += 18;
      if (oe.color === e.color) {
        const d = Math.abs(oe.number - e.number);
        if (d === 1) s += 20;
        else if (d === 2) s += 7;
        else if (d === 0) s += 5;
      }
    }
    return s;
  }

  function findBestMelds101(hand, okeyDef) {
    const eff = hand.map((t) => effTile(t, okeyDef));
    const wilds = eff.filter((e) => e.wildcard).map((e) => e.tile);
    const conc = eff.filter((e) => !e.wildcard);
    const cands = [];

    const byNum = new Map();
    for (const c of conc) {
      if (!byNum.has(c.number)) byNum.set(c.number, new Map());
      if (!byNum.get(c.number).has(c.color)) byNum.get(c.number).set(c.color, c.tile);
    }
    for (const [num, cm] of byNum.entries()) {
      const ts = Array.from(cm.values());
      if (ts.length >= 3) cands.push({ tiles: ts.slice(0, 4), points: num * Math.min(4, ts.length) });
      if (ts.length === 2 && wilds.length > 0) cands.push({ tiles: [...ts, wilds[0]], points: num * 3 });
    }

    const byCol = new Map();
    for (const c of conc) {
      if (!byCol.has(c.color)) byCol.set(c.color, new Map());
      if (!byCol.get(c.color).has(c.number)) byCol.get(c.color).set(c.number, c.tile);
    }
    for (const [, nm] of byCol.entries()) {
      for (let start = 1; start <= 11; start++) {
        const seq = [];
        let pts = 0;
        for (let n = start; n <= 13; n++) {
          if (!nm.has(n)) break;
          seq.push(nm.get(n));
          pts += n;
          if (seq.length >= 3) cands.push({ tiles: [...seq], points: pts });
        }
      }
    }

    cands.sort((a, b) => b.points - a.points);
    const used = new Set();
    const picked = [];
    for (const c of cands) {
      if (c.tiles.some((t) => used.has(t.id))) continue;
      if (evalMeld(c.tiles, okeyDef, false)) {
        picked.push(c);
        c.tiles.forEach((t) => used.add(t.id));
      }
    }
    return { picked, used };
  }

  class LocalOkeyEngine {
    constructor(emitFn) {
      this.emit = emitFn;
      this.room = null;
      this.botTimer = null;
    }

    startPractice(mode) {
      this.stop();
      const deck = createDeck();
      const gIdx = deck.findIndex((t) => !t.isFakeOkey);
      const [gosterge] = deck.splice(gIdx, 1);
      const okeyDef = { color: gosterge.color, number: (gosterge.number % 13) + 1 };
      const is101 = mode === 'okey101';
      const base = is101 ? 21 : 14;

      const seats = [
        {
          seatIndex: 0,
          username: 'Siz (Pratik)',
          isBot: false,
          connected: true,
          hand: deck.splice(0, base + 1),
          discards: [],
          opened: false,
          openedType: null
        }
      ];
      for (let i = 1; i <= 3; i++) {
        seats.push({
          seatIndex: i,
          username: BOT_NAMES[i - 1],
          isBot: true,
          connected: true,
          hand: deck.splice(0, base),
          discards: [],
          opened: false,
          openedType: null
        });
      }

      this.room = {
        id: 'practice_local',
        title: is101 ? '101 Okey (Çipsiz Pratik)' : 'Klasik Okey (Çipsiz Pratik)',
        mode: is101 ? 'okey101' : 'classic',
        isBotMatch: true,
        isPractice: true,
        katlamali: false,
        partnerMode: false,
        tier: { id: 'practice', name: 'Çipsiz Pratik', minChips: 0, entryStake: 0 },
        status: 'playing',
        mySeat: 0,
        turnSeat: 0,
        turnPhase: 'discard',
        turnDeadline: Date.now() + 45000,
        deck,
        gosterge,
        okeyDef,
        seats,
        tableMelds: [],
        maxOpenPoints: 0,
        maxOpenPairs: 0,
        totalPot: 0,
        feePercent: 0,
        lastEvent: { type: 'match_started', seatIndex: 0, ts: Date.now() }
      };
      return this.serialize();
    }

    stop() {
      if (this.botTimer) {
        clearTimeout(this.botTimer);
        this.botTimer = null;
      }
      this.room = null;
    }

    handleAction(event, payload = {}) {
      if (event === 'room:create') {
        const state = this.startPractice(payload.mode);
        return { ok: true, room: state };
      }
      if (event === 'room:leave') {
        this.stop();
        return { ok: true };
      }
      if (!this.room || this.room.status !== 'playing') {
        throw new Error('Aktif pratik oyun yok.');
      }

      const r = this.room;
      const seat = r.seats[r.turnSeat];
      if (seat.seatIndex !== 0) throw new Error('Sıra sizde değil.');

      if (event === 'game:draw') {
        if (r.turnPhase !== 'draw') throw new Error('Önce taş atmalısınız.');
        if (payload.source === 'discard') {
          if (r.mode === 'okey101' && !seat.opened) {
            throw new Error('101 Okey\'de soldan taş almak için önce el açmalısınız.');
          }
          const leftPile = r.seats[3].discards;
          if (leftPile.length === 0) throw new Error('Solunuzda taş yok.');
          const tile = leftPile.pop();
          seat.hand.push(tile);
          r.turnPhase = 'discard';
          r.lastEvent = { type: 'draw_discard', seatIndex: 0, fromSeat: 3, tile, ts: Date.now() };
        } else {
          if (r.deck.length === 0) {
            this.finishDeckOut();
            return { ok: true };
          }
          const tile = r.deck.pop();
          seat.hand.push(tile);
          r.turnPhase = 'discard';
          r.lastEvent = { type: 'draw_deck', seatIndex: 0, ts: Date.now() };
        }
        this.emitState();
        return { ok: true };
      }

      if (event === 'game:open101') {
        if (r.mode !== 'okey101' || r.turnPhase !== 'discard') throw new Error('Şu an el açamazsınız.');
        const groups = (payload.groups || []).map((ids) =>
          ids.map((id) => {
            const t = seat.hand.find((x) => x.id === id);
            if (!t) throw new Error('Taş elinizde bulunamadı.');
            return t;
          })
        );
        const flat = groups.flat().map((t) => t.id);
        if (seat.hand.length - flat.length < 1) {
          throw new Error('Bitmek için atılacak en az 1 taş kalmalıdır.');
        }
        this.apply101Open(seat, groups);
        this.emitState();
        return { ok: true };
      }

      if (event === 'game:layoff101') {
        if (r.mode !== 'okey101' || !seat.opened || seat.hand.length <= 1) {
          throw new Error('Bu taş işlenemez.');
        }
        this.apply101Layoff(seat, payload.meldId, payload.tileId);
        this.emitState();
        return { ok: true };
      }

      if (event === 'game:discard') {
        if (r.turnPhase !== 'discard') throw new Error('Önce taş çekin.');
        const idx = seat.hand.findIndex((t) => t.id === payload.tileId);
        if (idx === -1) throw new Error('Taş bulunamadı.');
        if (payload.finishClassic && r.mode === 'classic') {
          const rem = seat.hand.filter((t) => t.id !== payload.tileId);
          const chk = validateClassicWin(rem, r.okeyDef);
          if (!chk.valid) throw new Error('Eliniz henüz bitmeye uygun değil.');
          const [disc] = seat.hand.splice(idx, 1);
          seat.discards.push(disc);
          this.finishMatch([0], chk.winType === 'pairs' ? 'Çifte Bitirdiniz!' : 'Tebrikler, Klasik Okey Bitirdiniz!');
          return { ok: true };
        }
        this.discardFromSeat(0, payload.tileId);
        return { ok: true };
      }
      return { ok: true };
    }

    apply101Open(seat, groups) {
      const r = this.room;
      const allLen2 = groups.every((g) => g.length === 2);
      if (!seat.opened) {
        if (allLen2) {
          if (groups.length < 5 || !groups.every((g) => evalPair(g, r.okeyDef))) {
            throw new Error('Çift açmak için en az 5 geçerli çift gerekli.');
          }
          seat.opened = true;
          groups.forEach((g) => r.tableMelds.push({ id: `m_${Math.random()}`, type: 'pair', tiles: g }));
        } else {
          let pts = 0;
          const melds = groups.map((g) => {
            const m = evalMeld(g, r.okeyDef, false);
            if (!m) throw new Error('Geçersiz per veya seri.');
            pts += m.points;
            return m;
          });
          if (pts < 101) throw new Error(`En az 101 puan gerekli (mevcut: ${pts}).`);
          seat.opened = true;
          melds.forEach((m) => r.tableMelds.push({ id: `m_${Math.random()}`, type: m.type, tiles: m.tiles }));
        }
      } else {
        groups.forEach((g) => {
          const m = evalMeld(g, r.okeyDef, false);
          if (!m) throw new Error('Geçersiz ek grup.');
          r.tableMelds.push({ id: `m_${Math.random()}`, type: m.type, tiles: m.tiles });
        });
      }
      const used = new Set(groups.flat().map((t) => t.id));
      seat.hand = seat.hand.filter((t) => !used.has(t.id));
      r.lastEvent = { type: 'open_101', seatIndex: seat.seatIndex, ts: Date.now() };
    }

    apply101Layoff(seat, meldId, tileId) {
      const r = this.room;
      const tIdx = seat.hand.findIndex((t) => t.id === tileId);
      const meld = r.tableMelds.find((m) => m.id === meldId);
      if (tIdx === -1 || !meld || meld.type === 'pair') throw new Error('İşlenemez.');
      const cand = [...meld.tiles, seat.hand[tIdx]];
      const upd = meld.type === 'set' ? evalSet(cand, r.okeyDef) : evalRun(cand, r.okeyDef, false);
      if (!upd) throw new Error('Bu taş seçilen sıraya uymuyor.');
      seat.hand.splice(tIdx, 1);
      meld.tiles = upd.tiles;
    }

    discardFromSeat(seatIdx, tileId) {
      const r = this.room;
      const seat = r.seats[seatIdx];
      const idx = seat.hand.findIndex((t) => t.id === tileId);
      if (idx === -1) return;
      const [tile] = seat.hand.splice(idx, 1);
      seat.discards.push(tile);

      if (r.mode === 'okey101' && seat.hand.length === 0) {
        this.finishMatch([seatIdx], `${seat.username} 101 Okey'de El Bitirdi!`);
        return;
      }

      r.turnSeat = (seatIdx + 1) % 4;
      r.turnPhase = 'draw';
      r.turnDeadline = Date.now() + 45000;
      r.lastEvent = { type: 'discard', seatIndex: seatIdx, tile, ts: Date.now() };
      this.emitState();

      if (r.seats[r.turnSeat].isBot) {
        this.botTimer = setTimeout(() => this.runBotStep(), 850);
      }
    }

    runBotStep() {
      const r = this.room;
      if (!r || r.status !== 'playing') return;
      const seat = r.seats[r.turnSeat];
      if (!seat.isBot) return;

      if (r.turnPhase === 'draw') {
        const leftIdx = (seat.seatIndex + 3) % 4;
        const leftTop = r.seats[leftIdx].discards.slice(-1)[0] || null;
        let takeLeft = false;
        if (leftTop && (r.mode !== 'okey101' || seat.opened)) {
          if (isOkeyTile(leftTop, r.okeyDef) || scoreSynergy(leftTop, seat.hand, r.okeyDef) >= 36) {
            takeLeft = true;
          }
        }
        if (takeLeft) {
          const taken = r.seats[leftIdx].discards.pop();
          seat.hand.push(taken);
          r.lastEvent = { type: 'draw_discard', seatIndex: seat.seatIndex, fromSeat: leftIdx, tile: taken, ts: Date.now() };
        } else {
          if (r.deck.length === 0) {
            this.finishDeckOut();
            return;
          }
          seat.hand.push(r.deck.pop());
          r.lastEvent = { type: 'draw_deck', seatIndex: seat.seatIndex, ts: Date.now() };
        }
        r.turnPhase = 'discard';
        this.emitState();
        this.botTimer = setTimeout(() => this.runBotAction(), 750);
      }
    }

    runBotAction() {
      const r = this.room;
      if (!r || r.status !== 'playing') return;
      const seat = r.seats[r.turnSeat];

      if (r.mode === 'classic') {
        for (const cand of seat.hand) {
          const rem = seat.hand.filter((t) => t.id !== cand.id);
          if (validateClassicWin(rem, r.okeyDef).valid) {
            seat.hand = rem;
            seat.discards.push(cand);
            this.finishMatch([seat.seatIndex], `${seat.username} Klasik Okey Bitirdi!`);
            return;
          }
        }
      } else {
        // 101 Bot open/layoff
        if (!seat.opened) {
          const { picked, used } = findBestMelds101(seat.hand, r.okeyDef);
          let chosen = used.size === seat.hand.length ? picked.slice(0, -1) : picked;
          const pts = chosen.reduce((a, m) => a + m.points, 0);
          if (pts >= 101 && chosen.length > 0) {
            this.apply101Open(seat, chosen.map((m) => m.tiles));
          }
        } else if (seat.hand.length > 1) {
          for (const tm of r.tableMelds) {
            if (seat.hand.length <= 1) break;
            for (const t of [...seat.hand]) {
              if (seat.hand.length <= 1) break;
              try {
                this.apply101Layoff(seat, tm.id, t.id);
              } catch (_) {}
            }
          }
        }
      }

      let worst = seat.hand[0];
      let worstScore = Infinity;
      for (const t of seat.hand) {
        const sc = scoreSynergy(t, seat.hand, r.okeyDef);
        if (sc < worstScore) {
          worstScore = sc;
          worst = t;
        }
      }
      this.discardFromSeat(seat.seatIndex, worst.id);
    }

    finishDeckOut() {
      const r = this.room;
      if (r.mode === 'classic') {
        this.finishMatch([], 'Deste Bitti — Berabere (Pratik Mod)');
        return;
      }
      const scores = r.seats.map((s) => ({
        seatIndex: s.seatIndex,
        username: s.username,
        penalty: s.opened
          ? s.hand.reduce((a, t) => a + (isOkeyTile(t, r.okeyDef) ? 25 : t.isFakeOkey ? r.okeyDef.number : t.number), 0)
          : 202
      }));
      scores.sort((a, b) => a.penalty - b.penalty);
      this.finishMatch([scores[0].seatIndex], 'Deste Bitti — En Düşük Ceza Kazandı!');
    }

    finishMatch(winnerSeats, reason) {
      const r = this.room;
      r.status = 'finished';
      this.emitState();
      const scores = r.seats.map((s) => ({
        seatIndex: s.seatIndex,
        username: s.username,
        penalty: r.mode === 'okey101'
          ? (winnerSeats.includes(s.seatIndex) ? 0 : (s.opened ? s.hand.reduce((a, t) => a + t.number, 0) : 202))
          : (winnerSeats.includes(s.seatIndex) ? 0 : s.hand.length),
        payout: 0
      }));
      this.emit('game:finished', {
        winnerSeats,
        winners: winnerSeats.map((i) => r.seats[i].username),
        reason,
        totalPot: 0,
        feePercent: 0,
        commission: 0,
        netPrize: 0,
        scores
      });
    }

    emitState() {
      if (this.room) this.emit('room:state', this.serialize());
    }

    serialize() {
      const r = this.room;
      return {
        id: r.id,
        title: r.title,
        mode: r.mode,
        isBotMatch: true,
        isPractice: true,
        katlamali: false,
        partnerMode: false,
        tier: r.tier,
        status: r.status,
        mySeat: 0,
        turnSeat: r.turnSeat,
        turnPhase: r.turnPhase,
        turnDeadline: r.turnDeadline,
        deckCount: r.deck.length,
        gosterge: r.gosterge,
        okeyDef: r.okeyDef,
        totalPot: 0,
        feePercent: 0,
        maxOpenPoints: 0,
        maxOpenPairs: 0,
        tableMelds: r.tableMelds,
        lastEvent: r.lastEvent,
        seats: r.seats.map((s, idx) => ({
          seatIndex: s.seatIndex,
          username: s.username,
          isBot: s.isBot,
          connected: true,
          tileCount: s.hand.length,
          hand: idx === 0 || r.status === 'finished' ? s.hand : null,
          discards: s.discards,
          opened: s.opened,
          openedType: s.openedType
        }))
      };
    }
  }

  window.LocalOkeyEngine = LocalOkeyEngine;
})();
