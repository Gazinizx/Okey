const crypto = require('crypto');
const {
  createDeck,
  shuffleDeck,
  determineOkey,
  isOkeyTile,
  evaluateMeld,
  validateClassicWin,
  validate101Opening,
  tryLayoffTile101,
  score101HandPenalty
} = require('./okeyRules');
const {
  chooseClassicDraw,
  chooseClassicTurnAction,
  choose101Draw,
  choose101TurnAction
} = require('./botAI');

const BOT_NAMES = ['Bot Kemal', 'Bot Zeynep', 'Bot Demir'];
const TURN_DURATION_MS = 35000;

class RoomManager {
  constructor(io, store) {
    this.io = io;
    this.store = store;
    this.rooms = new Map();
    this.userRoomMap = new Map(); // userId -> roomId
  }

  getPublicLobbyList() {
    const list = [];
    for (const room of this.rooms.values()) {
      if (room.isBotMatch) continue;
      list.push(this.serializeLobbyRoom(room));
    }
    return list;
  }

  serializeLobbyRoom(room) {
    return {
      id: room.id,
      title: room.title,
      mode: room.mode,
      katlamali: room.katlamali,
      partnerMode: room.partnerMode,
      tierId: room.tier.id,
      tierName: room.tier.name,
      minChips: room.tier.minChips,
      entryStake: room.tier.entryStake,
      status: room.status,
      playerCount: room.seats.filter((s) => s !== null).length,
      maxPlayers: 4,
      seats: room.seats.map((s) =>
        s ? { username: s.username, isBot: s.isBot, connected: s.connected } : null
      ),
      createdAt: room.createdAt
    };
  }

  broadcastLobby() {
    this.io.to('lobby').emit('lobby:rooms', this.getPublicLobbyList());
  }

  getRoomForUser(userId) {
    const rid = this.userRoomMap.get(userId);
    if (!rid) return null;
    return this.rooms.get(rid) || null;
  }

  createRoom(user, options = {}) {
    if (this.userRoomMap.has(user.id)) {
      const existing = this.getRoomForUser(user.id);
      if (existing && existing.status !== 'finished') {
        throw new Error('Zaten başka bir masadasınız.');
      }
      this.userRoomMap.delete(user.id);
    }

    const mode = options.mode === 'okey101' ? 'okey101' : 'classic';
    const isBotMatch = Boolean(options.isBotMatch);
    const katlamali = mode === 'okey101' ? Boolean(options.katlamali) : false;
    const partnerMode = mode === 'okey101' ? Boolean(options.partnerMode) : false;

    const settings = this.store.getSettings();
    if (isBotMatch && !settings.botTablesEnabled) {
      throw new Error('Bot masaları şu an admin tarafından kapatılmıştır.');
    }

    const tier = this.store.getTierById(options.tierId);
    if (!tier) {
      throw new Error('Geçersiz veya kapalı masa seviyesi.');
    }

    const freshUser = this.store.getUserById(user.id);
    if (!freshUser || freshUser.chips < tier.minChips || freshUser.chips < tier.entryStake) {
      throw new Error(
        `Yetersiz çip! Bu masaya giriş için en az ${tier.minChips.toLocaleString('tr-TR')} çip gereklidir. Admin hesabından çip yüklenmelidir.`
      );
    }

    const roomId = 'masa_' + crypto.randomBytes(3).toString('hex');
    const modeLabel = mode === 'okey101' ? '101 Okey' : 'Klasik Okey';
    const defaultTitle = `${freshUser.username} - ${modeLabel}`;

    const room = {
      id: roomId,
      title: String(options.title || defaultTitle).slice(0, 36),
      mode,
      isBotMatch,
      katlamali,
      partnerMode,
      tier: { ...tier },
      status: 'waiting', // waiting | playing | finished
      seats: [
        {
          seatIndex: 0,
          userId: freshUser.id,
          username: freshUser.username,
          isBot: false,
          connected: true,
          hand: [],
          discards: [],
          opened: false,
          openedType: null,
          penaltyExtra: 0
        },
        null,
        null,
        null
      ],
      deck: [],
      gosterge: null,
      okeyDef: null,
      turnSeat: 0,
      turnPhase: 'discard', // draw | discard
      turnDeadline: 0,
      turnTimer: null,
      botTimer: null,
      tableMelds: [],
      maxOpenPoints: 0,
      maxOpenPairs: 0,
      totalPot: 0,
      feePercent: settings.feePercent,
      lastEvent: null,
      createdAt: Date.now()
    };

    this.rooms.set(roomId, room);
    this.userRoomMap.set(freshUser.id, roomId);

    if (isBotMatch) {
      for (let i = 1; i <= 3; i++) {
        room.seats[i] = {
          seatIndex: i,
          userId: `bot_${roomId}_${i}`,
          username: BOT_NAMES[i - 1],
          isBot: true,
          connected: true,
          hand: [],
          discards: [],
          opened: false,
          openedType: null,
          penaltyExtra: 0
        };
      }
      this.startMatch(room);
    } else {
      this.broadcastLobby();
    }

    return room;
  }

  joinRoom(user, roomId) {
    const room = this.rooms.get(roomId);
    if (!room) throw new Error('Masa bulunamadı.');
    if (room.isBotMatch) throw new Error('Bot masasına dışarıdan katılınamaz.');

    const existingSeat = room.seats.find((s) => s && s.userId === user.id);
    if (existingSeat) {
      existingSeat.connected = true;
      this.userRoomMap.set(user.id, room.id);
      return room;
    }

    if (this.userRoomMap.has(user.id)) {
      const other = this.getRoomForUser(user.id);
      if (other && other.id !== room.id && other.status !== 'finished') {
        throw new Error('Zaten başka bir masada bulunuyorsunuz.');
      }
    }

    if (room.status !== 'waiting') {
      throw new Error('Bu masa zaten oyuna başlamış.');
    }

    const freshUser = this.store.getUserById(user.id);
    if (!freshUser || freshUser.chips < room.tier.minChips || freshUser.chips < room.tier.entryStake) {
      throw new Error(
        `Yetersiz çip! Bu masaya giriş için en az ${room.tier.minChips.toLocaleString('tr-TR')} çip gereklidir.`
      );
    }

    const freeIdx = room.seats.findIndex((s) => s === null);
    if (freeIdx === -1) {
      throw new Error('Masa dolu (4/4).');
    }

    room.seats[freeIdx] = {
      seatIndex: freeIdx,
      userId: freshUser.id,
      username: freshUser.username,
      isBot: false,
      connected: true,
      hand: [],
      discards: [],
      opened: false,
      openedType: null,
      penaltyExtra: 0
    };
    this.userRoomMap.set(freshUser.id, room.id);

    // Çok oyunculuda 4 oyuncu tamamlanmadan oda ASLA başlamaz!
    const seatedCount = room.seats.filter((s) => s !== null).length;
    if (seatedCount === 4) {
      this.startMatch(room);
    } else {
      this.emitRoomState(room);
      this.broadcastLobby();
    }
    return room;
  }

  leaveRoom(userId) {
    const room = this.getRoomForUser(userId);
    if (!room) return;
    const seatIdx = room.seats.findIndex((s) => s && s.userId === userId);
    if (seatIdx === -1) {
      this.userRoomMap.delete(userId);
      return;
    }

    if (room.status === 'waiting') {
      room.seats[seatIdx] = null;
      this.userRoomMap.delete(userId);
      const remainingHumans = room.seats.filter((s) => s && !s.isBot).length;
      if (remainingHumans === 0) {
        this.cleanupRoom(room);
      } else {
        this.emitRoomState(room);
      }
      this.broadcastLobby();
      return;
    }

    if (room.status === 'finished') {
      this.userRoomMap.delete(userId);
      room.seats[seatIdx].connected = false;
      const anyConnected = room.seats.some((s) => s && !s.isBot && s.connected);
      if (!anyConnected) {
        this.cleanupRoom(room);
      }
      return;
    }

    // Active match: mark disconnected (if bot match and human leaves -> forfeit/cleanup)
    if (room.isBotMatch) {
      this.clearTimers(room);
      room.status = 'finished';
      this.userRoomMap.delete(userId);
      this.cleanupRoom(room);
      return;
    }

    room.seats[seatIdx].connected = false;
    this.emitRoomState(room);
  }

  handleDisconnect(userId) {
    const room = this.getRoomForUser(userId);
    if (!room) return;
    if (room.status === 'waiting') {
      this.leaveRoom(userId);
      return;
    }
    const seat = room.seats.find((s) => s && s.userId === userId);
    if (seat) {
      seat.connected = false;
      this.emitRoomState(room);
    }
  }

  startMatch(room) {
    // Verify all 4 seats exist
    if (room.seats.some((s) => s === null)) {
      throw new Error('4 oyuncu tamamlanmadan oyun başlayamaz.');
    }

    // Verify and deduct entry stakes for all real players
    const realSeats = room.seats.filter((s) => !s.isBot);
    for (const s of realSeats) {
      const u = this.store.getUserById(s.userId);
      if (!u || u.chips < room.tier.minChips || u.chips < room.tier.entryStake) {
        // Kick insufficient player from waiting room before start
        if (!room.isBotMatch) {
          room.seats[s.seatIndex] = null;
          this.userRoomMap.delete(s.userId);
          this.io.to(`user:${s.userId}`).emit('room:kicked', {
            reason: 'Çipiniz yetersiz olduğu için masadan çıkarıldınız.'
          });
          this.emitRoomState(room);
          this.broadcastLobby();
          return;
        }
        throw new Error('Yetersiz çip nedeniyle oyun başlatılamadı.');
      }
    }

    for (const s of realSeats) {
      const ok = this.store.deductStake(s.userId, room.tier.entryStake, room.id);
      if (!ok) {
        throw new Error('Bahis kesimi sırasında hata oluştu.');
      }
      this.emitBalanceUpdate(s.userId);
    }

    const settings = this.store.getSettings();
    room.feePercent = settings.feePercent;
    room.totalPot = room.tier.entryStake * 4;
    room.status = 'playing';
    room.tableMelds = [];
    room.maxOpenPoints = 0;
    room.maxOpenPairs = 0;

    // Prepare deck & gosterge
    const deck = shuffleDeck(createDeck());
    const gostergeIdx = deck.findIndex((t) => !t.isFakeOkey);
    const [gosterge] = deck.splice(gostergeIdx, 1);
    room.gosterge = gosterge;
    room.okeyDef = determineOkey(gosterge);

    const baseTiles = room.mode === 'okey101' ? 21 : 14;
    for (let i = 0; i < 4; i++) {
      const count = i === 0 ? baseTiles + 1 : baseTiles;
      room.seats[i].hand = deck.splice(0, count);
      room.seats[i].discards = [];
      room.seats[i].opened = false;
      room.seats[i].openedType = null;
      room.seats[i].penaltyExtra = 0;
    }

    room.deck = deck;
    room.turnSeat = 0;
    room.turnPhase = 'discard';
    room.lastEvent = {
      type: 'match_started',
      seatIndex: 0,
      ts: Date.now()
    };

    this.emitRoomState(room);
    this.broadcastLobby();
    this.scheduleTurn(room);
  }

  scheduleTurn(room) {
    this.clearTimers(room);
    if (room.status !== 'playing') return;

    const currentSeat = room.seats[room.turnSeat];
    room.turnDeadline = Date.now() + TURN_DURATION_MS;

    if (currentSeat.isBot) {
      const delay = 850 + Math.floor(Math.random() * 650);
      room.botTimer = setTimeout(() => this.runBotTurn(room), delay);
      return;
    }

    // Human turn timer
    room.turnTimer = setTimeout(() => this.handleTurnTimeout(room), TURN_DURATION_MS + 300);
  }

  clearTimers(room) {
    if (room.turnTimer) {
      clearTimeout(room.turnTimer);
      room.turnTimer = null;
    }
    if (room.botTimer) {
      clearTimeout(room.botTimer);
      room.botTimer = null;
    }
  }

  handleTurnTimeout(room) {
    if (room.status !== 'playing') return;
    const seat = room.seats[room.turnSeat];
    if (!seat || seat.isBot) return;

    try {
      if (room.turnPhase === 'draw') {
        if (room.deck.length === 0) {
          this.finishByDeckExhausted(room);
          return;
        }
        const drawn = room.deck.pop();
        seat.hand.push(drawn);
        room.turnPhase = 'discard';
      }
      // Auto discard a non-okey tile if possible
      const candidate =
        seat.hand.find((t) => !isOkeyTile(t, room.okeyDef)) || seat.hand[seat.hand.length - 1];
      if (candidate) {
        this.performDiscard(room, seat.seatIndex, candidate.id, true);
      }
    } catch (err) {
      console.error('Turn timeout error:', err);
    }
  }

  runBotTurn(room) {
    if (room.status !== 'playing') return;
    const seat = room.seats[room.turnSeat];
    if (!seat || !seat.isBot) return;

    const leftIdx = (seat.seatIndex + 3) % 4;
    const leftPile = room.seats[leftIdx].discards;
    const leftTop = leftPile.length > 0 ? leftPile[leftPile.length - 1] : null;

    if (room.turnPhase === 'draw') {
      let drawSource =
        room.mode === 'classic'
          ? chooseClassicDraw(seat.hand, leftTop, room.okeyDef)
          : choose101Draw(seat.hand, leftTop, seat.opened, room.okeyDef);

      if (drawSource === 'discard' && leftTop) {
        const taken = leftPile.pop();
        seat.hand.push(taken);
        room.turnPhase = 'discard';
        room.lastEvent = {
          type: 'draw_discard',
          seatIndex: seat.seatIndex,
          fromSeat: leftIdx,
          tile: taken,
          ts: Date.now()
        };
      } else {
        if (room.deck.length === 0) {
          this.finishByDeckExhausted(room);
          return;
        }
        const drawn = room.deck.pop();
        seat.hand.push(drawn);
        room.turnPhase = 'discard';
        room.lastEvent = {
          type: 'draw_deck',
          seatIndex: seat.seatIndex,
          ts: Date.now()
        };
      }
      this.emitRoomState(room);
      // Pause briefly before bot discards for smooth animation
      room.botTimer = setTimeout(() => this.runBotActionPhase(room), 750);
      return;
    }

    this.runBotActionPhase(room);
  }

  runBotActionPhase(room) {
    if (room.status !== 'playing') return;
    const seat = room.seats[room.turnSeat];
    if (!seat || !seat.isBot) return;

    if (room.mode === 'classic') {
      const decision = chooseClassicTurnAction(seat.hand, room.okeyDef);
      if (decision.action === 'finish') {
        this.performClassicFinish(room, seat.seatIndex, decision.discardTileId);
        return;
      }
      this.performDiscard(room, seat.seatIndex, decision.discardTileId);
      return;
    }

    // 101 Okey bot action
    const decision = choose101TurnAction(seat.hand, seat, room, room.okeyDef);
    if (decision.openGroups && decision.openGroups.length > 0) {
      if (!seat.opened) {
        this.apply101Open(room, seat.seatIndex, decision.openGroups);
      } else {
        this.apply101AddMelds(room, seat.seatIndex, decision.openGroups);
      }
    }
    if (decision.layoffs && decision.layoffs.length > 0 && seat.opened) {
      for (const lo of decision.layoffs) {
        try {
          this.apply101Layoff(room, seat.seatIndex, lo.meldId, lo.tileId);
        } catch {
          // ignore if invalid
        }
      }
    }
    this.performDiscard(room, seat.seatIndex, decision.discardTileId);
  }

  playerDraw(userId, source) {
    const room = this.getRoomForUser(userId);
    if (!room || room.status !== 'playing') throw new Error('Aktif oyun bulunamadı.');
    const seat = room.seats[room.turnSeat];
    if (!seat || seat.userId !== userId) throw new Error('Sıra sizde değil.');
    if (room.turnPhase !== 'draw') throw new Error('Önce taş atmalısınız.');

    if (source === 'discard') {
      if (room.mode === 'okey101' && !seat.opened) {
        throw new Error('101 Okey\'de soldaki taşı almak için önce elinizi açmalısınız.');
      }
      const leftIdx = (seat.seatIndex + 3) % 4;
      const leftPile = room.seats[leftIdx].discards;
      if (leftPile.length === 0) {
        throw new Error('Solunuzdaki oyuncuda atılmış taş yok.');
      }
      const tile = leftPile.pop();
      seat.hand.push(tile);
      room.turnPhase = 'discard';
      room.lastEvent = {
        type: 'draw_discard',
        seatIndex: seat.seatIndex,
        fromSeat: leftIdx,
        tile,
        ts: Date.now()
      };
      this.emitRoomState(room);
      return { drawnTile: tile };
    }

    if (room.deck.length === 0) {
      this.finishByDeckExhausted(room);
      return { deckExhausted: true };
    }

    const tile = room.deck.pop();
    seat.hand.push(tile);
    room.turnPhase = 'discard';
    room.lastEvent = {
      type: 'draw_deck',
      seatIndex: seat.seatIndex,
      ts: Date.now()
    };
    this.emitRoomState(room);
    return { drawnTile: tile };
  }

  playerOpen101(userId, groupTileIdArrays) {
    const room = this.getRoomForUser(userId);
    if (!room || room.status !== 'playing') throw new Error('Aktif oyun bulunamadı.');
    if (room.mode !== 'okey101') throw new Error('El açma sadece 101 Okey modunda vardır.');
    const seat = room.seats[room.turnSeat];
    if (!seat || seat.userId !== userId) throw new Error('Sıra sizde değil.');
    if (room.turnPhase !== 'discard') throw new Error('Önce yerden taş çekmelisiniz.');

    const groups = groupTileIdArrays.map((idList) =>
      idList.map((tid) => {
        const found = seat.hand.find((t) => t.id === tid);
        if (!found) throw new Error('Seçilen taş elinizde bulunamadı.');
        return found;
      })
    );

    // Ensure no duplicate tile IDs across groups
    const flatIds = groups.flat().map((t) => t.id);
    if (new Set(flatIds).size !== flatIds.length) {
      throw new Error('Aynı taşı birden fazla grupta kullanamazsınız.');
    }
    if (seat.hand.length - flatIds.length < 1) {
      throw new Error('Bitmek için elinizde atılacak en az 1 taş kalmalıdır.');
    }

    if (!seat.opened) {
      this.apply101Open(room, seat.seatIndex, groups);
    } else {
      this.apply101AddMelds(room, seat.seatIndex, groups);
    }
    this.emitRoomState(room);
  }

  apply101Open(room, seatIndex, groups) {
    const seat = room.seats[seatIndex];
    const check = validate101Opening(
      groups,
      room.okeyDef,
      room.katlamali,
      room.maxOpenPoints,
      room.maxOpenPairs
    );
    if (!check.valid) throw new Error(check.error);

    const usedIds = new Set(groups.flat().map((t) => t.id));
    seat.hand = seat.hand.filter((t) => !usedIds.has(t.id));
    seat.opened = true;
    seat.openedType = check.openType;

    if (check.openType === 'melds') {
      room.maxOpenPoints = Math.max(room.maxOpenPoints, check.points);
    } else {
      room.maxOpenPairs = Math.max(room.maxOpenPairs, check.pairCount);
    }

    for (const m of check.melds) {
      room.tableMelds.push({
        id: 'm_' + crypto.randomBytes(4).toString('hex'),
        ownerSeat: seatIndex,
        ownerName: seat.username,
        type: m.type,
        tiles: m.tiles,
        points: m.points
      });
    }

    room.lastEvent = {
      type: 'open_101',
      seatIndex,
      points: check.points,
      openType: check.openType,
      ts: Date.now()
    };
  }

  apply101AddMelds(room, seatIndex, groups) {
    const seat = room.seats[seatIndex];
    const meldsToAdd = [];
    for (const g of groups) {
      const m = evaluateMeld(g, room.okeyDef);
      if (!m) throw new Error('Açılan ek grup geçerli per veya seri değil.');
      meldsToAdd.push(m);
    }
    const usedIds = new Set(groups.flat().map((t) => t.id));
    seat.hand = seat.hand.filter((t) => !usedIds.has(t.id));

    for (const m of meldsToAdd) {
      room.tableMelds.push({
        id: 'm_' + crypto.randomBytes(4).toString('hex'),
        ownerSeat: seatIndex,
        ownerName: seat.username,
        type: m.type,
        tiles: m.tiles,
        points: m.points
      });
    }
    room.lastEvent = {
      type: 'add_meld_101',
      seatIndex,
      ts: Date.now()
    };
  }

  playerLayoff101(userId, meldId, tileId) {
    const room = this.getRoomForUser(userId);
    if (!room || room.status !== 'playing') throw new Error('Aktif oyun bulunamadı.');
    if (room.mode !== 'okey101') throw new Error('Bu işlem sadece 101 Okey modundadır.');
    const seat = room.seats[room.turnSeat];
    if (!seat || seat.userId !== userId) throw new Error('Sıra sizde değil.');
    if (room.turnPhase !== 'discard') throw new Error('Önce yerden taş çekmelisiniz.');
    if (!seat.opened) throw new Error('İşlek taş eklemek için önce elinizi açmalısınız.');
    if (seat.hand.length <= 1) throw new Error('Atmak için elinizde son 1 taş kalmalıdır.');

    this.apply101Layoff(room, seat.seatIndex, meldId, tileId);
    this.emitRoomState(room);
  }

  apply101Layoff(room, seatIndex, meldId, tileId) {
    const seat = room.seats[seatIndex];
    const tileIdx = seat.hand.findIndex((t) => t.id === tileId);
    if (tileIdx === -1) throw new Error('Taş elinizde bulunamadı.');
    const meld = room.tableMelds.find((m) => m.id === meldId);
    if (!meld) throw new Error('Hedef masa eli bulunamadı.');

    const updated = tryLayoffTile101(meld, seat.hand[tileIdx], room.okeyDef);
    if (!updated) throw new Error('Bu taş seçilen sıraya/pere işlenemez.');

    seat.hand.splice(tileIdx, 1);
    meld.tiles = updated.tiles;
    meld.points = updated.points;
    room.lastEvent = {
      type: 'layoff_101',
      seatIndex,
      meldId,
      ts: Date.now()
    };
  }

  playerDiscard(userId, tileId, finishClassic = false) {
    const room = this.getRoomForUser(userId);
    if (!room || room.status !== 'playing') throw new Error('Aktif oyun bulunamadı.');
    const seat = room.seats[room.turnSeat];
    if (!seat || seat.userId !== userId) throw new Error('Sıra sizde değil.');
    if (room.turnPhase !== 'discard') throw new Error('Önce yerden veya yandan taş çekin.');

    if (finishClassic && room.mode === 'classic') {
      this.performClassicFinish(room, seat.seatIndex, tileId);
      return;
    }
    this.performDiscard(room, seat.seatIndex, tileId, false);
  }

  performClassicFinish(room, seatIndex, discardTileId) {
    const seat = room.seats[seatIndex];
    const tileIdx = seat.hand.findIndex((t) => t.id === discardTileId);
    if (tileIdx === -1) throw new Error('Atılacak taş elinizde bulunamadı.');

    const remaining = seat.hand.filter((t) => t.id !== discardTileId);
    const check = validateClassicWin(remaining, room.okeyDef);
    if (!check.valid) {
      throw new Error('Eliniz henüz bitmeye uygun değil (14 taş tam per/seri veya 7 çift olmalı).');
    }

    const [discarded] = seat.hand.splice(tileIdx, 1);
    seat.discards.push(discarded);

    this.settleMatch(room, {
      winnerSeats: [seatIndex],
      reason: check.winType === 'pairs' ? 'Çifte Bitirme!' : isOkeyTile(discarded, room.okeyDef) ? 'Okey Atarak Bitirme!' : 'Klasik Okey Bitirme!',
      groupsByWinner: check.groups
    });
  }

  performDiscard(room, seatIndex, tileId, isTimeout = false) {
    const seat = room.seats[seatIndex];
    const idx = seat.hand.findIndex((t) => t.id === tileId);
    if (idx === -1) throw new Error('Atılacak taş bulunamadı.');

    const [tile] = seat.hand.splice(idx, 1);
    seat.discards.push(tile);

    // In 101 Okey, if player now has 0 tiles in hand, they win immediately!
    if (room.mode === 'okey101' && seat.hand.length === 0) {
      const winnerSeats = room.partnerMode ? [seatIndex, (seatIndex + 2) % 4] : [seatIndex];
      const reason = isOkeyTile(tile, room.okeyDef)
        ? '101 Okey - Okey Atarak Bitirdi!'
        : '101 Okey - El Bitirdi!';
      this.settleMatch(room, { winnerSeats, reason });
      return;
    }

    // Advance turn
    room.turnSeat = (seatIndex + 1) % 4;
    room.turnPhase = 'draw';
    room.lastEvent = {
      type: 'discard',
      seatIndex,
      tile,
      isTimeout,
      ts: Date.now()
    };

    this.emitRoomState(room);
    this.scheduleTurn(room);
  }

  finishByDeckExhausted(room) {
    if (room.mode === 'classic') {
      // Refund stakes on deck-out draw in Classic Okey
      this.clearTimers(room);
      room.status = 'finished';
      for (const s of room.seats) {
        if (s && !s.isBot) {
          this.store.creditPayout(s.userId, room.tier.entryStake, room.id, 'DRAW_REFUND');
          this.emitBalanceUpdate(s.userId);
        }
      }
      const result = {
        winnerSeats: [],
        reason: 'Ortadaki taşlar bitti — Berabere (Bahisler iade edildi)',
        totalPot: room.totalPot,
        commission: 0,
        netPrize: 0,
        feePercent: room.feePercent,
        scores: room.seats.map((s) => ({
          seatIndex: s.seatIndex,
          username: s.username,
          penalty: 0,
          payout: room.tier.entryStake
        }))
      };
      room.lastResult = result;
      this.emitRoomState(room);
      this.io.to(`room:${room.id}`).emit('game:finished', result);
      return;
    }

    // 101 Okey: lowest remaining penalty wins!
    const scores = room.seats.map((s) => ({
      seatIndex: s.seatIndex,
      username: s.username,
      penalty: score101HandPenalty(s.hand, s.opened, room.okeyDef) + (s.penaltyExtra || 0)
    }));

    if (room.partnerMode) {
      const team0 = scores[0].penalty + scores[2].penalty;
      const team1 = scores[1].penalty + scores[3].penalty;
      const winnerSeats = team0 <= team1 ? [0, 2] : [1, 3];
      this.settleMatch(room, {
        winnerSeats,
        reason: 'Deste Bitti — En Düşük Ceza Puanlı Eş Kazandı!',
        customScores: scores
      });
    } else {
      scores.sort((a, b) => a.penalty - b.penalty);
      this.settleMatch(room, {
        winnerSeats: [scores[0].seatIndex],
        reason: 'Deste Bitti — En Düşük Ceza Puanı Kazandı!',
        customScores: scores
      });
    }
  }

  settleMatch(room, { winnerSeats, reason, customScores = null }) {
    this.clearTimers(room);
    room.status = 'finished';

    const commission = Math.floor(room.totalPot * (room.feePercent / 100));
    const netPrize = Math.max(0, room.totalPot - commission);
    const perWinner = winnerSeats.length > 0 ? Math.floor(netPrize / winnerSeats.length) : 0;

    for (const wSeatIdx of winnerSeats) {
      const s = room.seats[wSeatIdx];
      if (s && !s.isBot && perWinner > 0) {
        this.store.creditPayout(s.userId, perWinner, room.id, 'MATCH_WIN');
        this.emitBalanceUpdate(s.userId);
      }
    }

    const participantIds = room.seats.filter((s) => !s.isBot).map((s) => s.userId);
    const winnerUserIds = winnerSeats
      .map((idx) => room.seats[idx])
      .filter((s) => s && !s.isBot)
      .map((s) => s.userId);

    this.store.recordMatchStats(participantIds, winnerUserIds, {
      roomId: room.id,
      mode: room.mode,
      isBotMatch: room.isBotMatch,
      tierName: room.tier.name,
      totalPot: room.totalPot,
      feePercent: room.feePercent,
      commission,
      netPrize,
      winners: winnerSeats.map((i) => room.seats[i].username),
      reason
    });

    const rawScores =
      customScores ||
      room.seats.map((s) => ({
        seatIndex: s.seatIndex,
        username: s.username,
        penalty:
          room.mode === 'okey101'
            ? winnerSeats.includes(s.seatIndex)
              ? 0
              : score101HandPenalty(s.hand, s.opened, room.okeyDef)
            : winnerSeats.includes(s.seatIndex)
            ? 0
            : s.hand.length
      }));

    const scores = rawScores.map((sc) => ({
      ...sc,
      payout: winnerSeats.includes(sc.seatIndex) ? perWinner : 0,
      hand: room.seats[sc.seatIndex].hand
    }));

    const result = {
      winnerSeats,
      winners: winnerSeats.map((i) => room.seats[i].username),
      reason,
      totalPot: room.totalPot,
      feePercent: room.feePercent,
      commission,
      netPrize,
      perWinner,
      scores,
      revealedHands: room.seats.map((s) => ({
        seatIndex: s.seatIndex,
        username: s.username,
        hand: s.hand
      }))
    };

    room.lastResult = result;
    this.emitRoomState(room);
    this.io.to(`room:${room.id}`).emit('game:finished', result);
    this.broadcastLobby();
  }

  cleanupRoom(room) {
    this.clearTimers(room);
    for (const s of room.seats) {
      if (s && !s.isBot && this.userRoomMap.get(s.userId) === room.id) {
        this.userRoomMap.delete(s.userId);
      }
    }
    this.rooms.delete(room.id);
    this.broadcastLobby();
  }

  emitBalanceUpdate(userId) {
    const u = this.store.getUserById(userId);
    if (u) {
      this.io.to(`user:${userId}`).emit('user:balance', { chips: u.chips });
    }
  }

  serializeRoomForSeat(room, viewerUserId) {
    const viewerSeatIdx = room.seats.findIndex((s) => s && s.userId === viewerUserId);
    return {
      id: room.id,
      title: room.title,
      mode: room.mode,
      isBotMatch: room.isBotMatch,
      katlamali: room.katlamali,
      partnerMode: room.partnerMode,
      tier: room.tier,
      status: room.status,
      mySeat: viewerSeatIdx,
      turnSeat: room.turnSeat,
      turnPhase: room.turnPhase,
      turnDeadline: room.turnDeadline,
      serverNow: Date.now(),
      deckCount: room.deck.length,
      gosterge: room.gosterge,
      okeyDef: room.okeyDef,
      totalPot: room.totalPot,
      feePercent: room.feePercent,
      maxOpenPoints: room.maxOpenPoints,
      maxOpenPairs: room.maxOpenPairs,
      tableMelds: room.tableMelds,
      lastEvent: room.lastEvent,
      lastResult: room.lastResult || null,
      seats: room.seats.map((s, idx) => {
        if (!s) return null;
        const isViewer = idx === viewerSeatIdx || room.status === 'finished';
        return {
          seatIndex: s.seatIndex,
          username: s.username,
          isBot: s.isBot,
          connected: s.connected,
          tileCount: s.hand.length,
          hand: isViewer ? s.hand : null,
          discards: s.discards,
          opened: s.opened,
          openedType: s.openedType
        };
      })
    };
  }

  emitRoomState(room) {
    for (const s of room.seats) {
      if (s && !s.isBot) {
        this.io.to(`user:${s.userId}`).emit('room:state', this.serializeRoomForSeat(room, s.userId));
      }
    }
  }
}

module.exports = { RoomManager };
