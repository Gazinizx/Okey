const http = require('http');
const path = require('path');
const fs = require('fs');
const express = require('express');
const cors = require('cors');
const { Server } = require('socket.io');

const { Store } = require('./store');
const { signToken, verifyToken } = require('./auth');
const { RoomManager } = require('./roomManager');

const PORT = Number(process.env.PORT || 3000);

const app = express();
app.use(cors());
app.use(express.json());

const server = http.createServer(app);
const io = new Server(server, {
  cors: { origin: '*', methods: ['GET', 'POST', 'PUT'] },
  pingTimeout: 20000,
  pingInterval: 10000
});

const store = new Store();
const roomManager = new RoomManager(io, store);
const onlineUsers = new Set();

function requireAuth(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : '';
  const decoded = verifyToken(token);
  if (!decoded) {
    return res.status(401).json({ error: 'Oturum geçersiz veya süresi dolmuş.' });
  }
  const user = store.getUserById(decoded.userId);
  if (!user) {
    return res.status(401).json({ error: 'Kullanıcı bulunamadı.' });
  }
  req.user = user;
  next();
}

function requireAdmin(req, res, next) {
  if (!req.user || req.user.role !== 'admin') {
    return res.status(403).json({ error: 'Bu alan sadece yetkili Admin içindir.' });
  }
  next();
}

function publicSettings() {
  const s = store.getSettings();
  return {
    feePercent: s.feePercent,
    botTablesEnabled: s.botTablesEnabled,
    tableTiers: s.tableTiers.filter((t) => t.enabled)
  };
}

app.get('/api/health', (_req, res) => {
  res.json({ ok: true, serverTime: Date.now() });
});

app.post('/api/auth/register', (req, res) => {
  try {
    const { username, password } = req.body || {};
    const user = store.createUser(username, password);
    const token = signToken({ userId: user.id, role: user.role });
    res.json({
      token,
      user: store.sanitizeUser(user),
      settings: publicSettings()
    });
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

app.post('/api/auth/login', (req, res) => {
  const { username, password } = req.body || {};
  const user = store.authenticateUser(username, password);
  if (!user) {
    return res.status(401).json({ error: 'Kullanıcı adı veya şifre hatalı.' });
  }
  const token = signToken({ userId: user.id, role: user.role });
  res.json({
    token,
    user: store.sanitizeUser(user),
    settings: publicSettings()
  });
});

app.get('/api/me', requireAuth, (req, res) => {
  res.json({
    user: store.sanitizeUser(req.user),
    settings: publicSettings()
  });
});

app.get('/api/admin/overview', requireAuth, requireAdmin, (_req, res) => {
  const settings = store.getSettings();
  const users = store.db.users.map((u) => ({
    ...store.sanitizeUser(u),
    online: onlineUsers.has(u.id)
  }));
  res.json({
    users,
    settings,
    transactions: store.db.transactions.slice(0, 80),
    matchHistory: store.db.matchHistory.slice(0, 40),
    activeRoomsCount: roomManager.rooms.size
  });
});

app.post('/api/admin/chips', requireAuth, requireAdmin, (req, res) => {
  try {
    const { targetUserId, amount, note } = req.body || {};
    const result = store.adminLoadChips(req.user, targetUserId, amount, note);
    io.to(`user:${result.target.id}`).emit('user:balance', {
      chips: result.target.chips,
      notice:
        result.tx.amount > 0
          ? `Admin hesabından +${result.tx.amount.toLocaleString('tr-TR')} çip yüklendi!`
          : `Admin tarafından ${result.tx.amount.toLocaleString('tr-TR')} çip güncellendi.`
    });
    res.json(result);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

app.put('/api/admin/settings', requireAuth, requireAdmin, (req, res) => {
  try {
    const updated = store.updateAdminSettings(req.user, req.body || {});
    io.emit('settings:updated', publicSettings());
    res.json({ settings: updated });
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

// Serve web client assets if present locally (useful for browser testing or web mirror)
const webAssetsDir = path.join(__dirname, '..', '..', 'android', 'app', 'src', 'main', 'assets', 'www');
if (fs.existsSync(webAssetsDir)) {
  app.use(express.static(webAssetsDir));
}

io.use((socket, next) => {
  const token = socket.handshake.auth && socket.handshake.auth.token;
  const decoded = verifyToken(token);
  if (!decoded) {
    return next(new Error('AUTH_REQUIRED'));
  }
  const user = store.getUserById(decoded.userId);
  if (!user) {
    return next(new Error('USER_NOT_FOUND'));
  }
  socket.userId = user.id;
  next();
});

io.on('connection', (socket) => {
  const userId = socket.userId;
  onlineUsers.add(userId);
  socket.join(`user:${userId}`);
  socket.join('lobby');

  const user = store.getUserById(userId);
  socket.emit('user:balance', { chips: user ? user.chips : 0 });
  socket.emit('settings:updated', publicSettings());
  socket.emit('lobby:rooms', roomManager.getPublicLobbyList());

  // Re-attach if user was inside an active room
  const existingRoom = roomManager.getRoomForUser(userId);
  if (existingRoom) {
    socket.join(`room:${existingRoom.id}`);
    const seat = existingRoom.seats.find((s) => s && s.userId === userId);
    if (seat) seat.connected = true;
    roomManager.emitRoomState(existingRoom);
  }

  socket.on('lobby:refresh', (cb) => {
    const rooms = roomManager.getPublicLobbyList();
    socket.emit('lobby:rooms', rooms);
    if (typeof cb === 'function') cb({ ok: true, rooms });
  });

  socket.on('room:create', (payload, cb) => {
    try {
      const currentUser = store.getUserById(userId);
      const room = roomManager.createRoom(currentUser, payload || {});
      socket.join(`room:${room.id}`);
      const state = roomManager.serializeRoomForSeat(room, userId);
      if (typeof cb === 'function') cb({ ok: true, room: state });
    } catch (err) {
      if (typeof cb === 'function') cb({ ok: false, error: err.message });
    }
  });

  socket.on('room:join', (payload, cb) => {
    try {
      const currentUser = store.getUserById(userId);
      const room = roomManager.joinRoom(currentUser, payload && payload.roomId);
      socket.join(`room:${room.id}`);
      const state = roomManager.serializeRoomForSeat(room, userId);
      if (typeof cb === 'function') cb({ ok: true, room: state });
    } catch (err) {
      if (typeof cb === 'function') cb({ ok: false, error: err.message });
    }
  });

  socket.on('room:leave', (cb) => {
    try {
      const room = roomManager.getRoomForUser(userId);
      if (room) socket.leave(`room:${room.id}`);
      roomManager.leaveRoom(userId);
      if (typeof cb === 'function') cb({ ok: true });
    } catch (err) {
      if (typeof cb === 'function') cb({ ok: false, error: err.message });
    }
  });

  socket.on('room:chat', (payload) => {
    const room = roomManager.getRoomForUser(userId);
    const u = store.getUserById(userId);
    if (!room || !u || !payload || !payload.message) return;
    const text = String(payload.message).trim().slice(0, 140);
    if (!text) return;
    io.to(`room:${room.id}`).emit('room:chat', {
      username: u.username,
      message: text,
      ts: Date.now()
    });
  });

  socket.on('game:draw', (payload, cb) => {
    try {
      const res = roomManager.playerDraw(userId, payload && payload.source);
      if (typeof cb === 'function') cb({ ok: true, ...res });
    } catch (err) {
      if (typeof cb === 'function') cb({ ok: false, error: err.message });
    }
  });

  socket.on('game:open101', (payload, cb) => {
    try {
      roomManager.playerOpen101(userId, (payload && payload.groups) || []);
      if (typeof cb === 'function') cb({ ok: true });
    } catch (err) {
      if (typeof cb === 'function') cb({ ok: false, error: err.message });
    }
  });

  socket.on('game:layoff101', (payload, cb) => {
    try {
      roomManager.playerLayoff101(userId, payload && payload.meldId, payload && payload.tileId);
      if (typeof cb === 'function') cb({ ok: true });
    } catch (err) {
      if (typeof cb === 'function') cb({ ok: false, error: err.message });
    }
  });

  socket.on('game:discard', (payload, cb) => {
    try {
      roomManager.playerDiscard(
        userId,
        payload && payload.tileId,
        Boolean(payload && payload.finishClassic)
      );
      if (typeof cb === 'function') cb({ ok: true });
    } catch (err) {
      if (typeof cb === 'function') cb({ ok: false, error: err.message });
    }
  });

  socket.on('disconnect', () => {
    // Check if user still has another socket open
    const socketsInRoom = io.sockets.adapter.rooms.get(`user:${userId}`);
    if (!socketsInRoom || socketsInRoom.size === 0) {
      onlineUsers.delete(userId);
      roomManager.handleDisconnect(userId);
    }
  });
});

server.listen(PORT, '0.0.0.0', () => {
  console.log(`Okey 3D Server listening on port ${PORT}`);
});
