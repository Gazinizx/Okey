const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { hashPassword, verifyPassword } = require('./auth');

const DATA_DIR = process.env.DATA_DIR || path.join(__dirname, '..', 'data');
const DB_PATH = path.join(DATA_DIR, 'db.json');

const DEFAULT_TIERS = [
  {
    id: 'tier_bronze',
    name: 'Kahve Masası',
    minChips: 1000,
    entryStake: 500,
    enabled: true
  },
  {
    id: 'tier_silver',
    name: 'Usta Salonu',
    minChips: 5000,
    entryStake: 2500,
    enabled: true
  },
  {
    id: 'tier_gold',
    name: 'Altın Köşe',
    minChips: 25000,
    entryStake: 10000,
    enabled: true
  },
  {
    id: 'tier_vip',
    name: 'VIP Şampiyonlar',
    minChips: 100000,
    entryStake: 50000,
    enabled: true
  }
];

function createInitialDb() {
  const adminUsername = (process.env.ADMIN_USERNAME || 'admin').trim();
  const adminPassword = process.env.ADMIN_PASSWORD || 'OkeyAdmin2026!';
  const now = Date.now();
  return {
    users: [
      {
        id: 'usr_admin',
        username: adminUsername,
        usernameLower: adminUsername.toLowerCase(),
        passwordHash: hashPassword(adminPassword),
        role: 'admin',
        chips: 10000000,
        wins: 0,
        gamesPlayed: 0,
        createdAt: now
      }
    ],
    settings: {
      feePercent: 10,
      houseTreasury: 0,
      botTablesEnabled: true,
      tableTiers: DEFAULT_TIERS
    },
    transactions: [],
    matchHistory: []
  };
}

class Store {
  constructor() {
    if (!fs.existsSync(DATA_DIR)) {
      fs.mkdirSync(DATA_DIR, { recursive: true });
    }
    this.db = this._load();
    this._saveTimer = null;
    this._ensureAdminExists();
  }

  _load() {
    if (!fs.existsSync(DB_PATH)) {
      const init = createInitialDb();
      this._writeSync(init);
      return init;
    }
    try {
      const raw = fs.readFileSync(DB_PATH, 'utf8');
      const parsed = JSON.parse(raw);
      if (!parsed.users) parsed.users = [];
      if (!parsed.settings) {
        parsed.settings = {
          feePercent: 10,
          houseTreasury: 0,
          botTablesEnabled: true,
          tableTiers: DEFAULT_TIERS
        };
      }
      if (!Array.isArray(parsed.settings.tableTiers) || parsed.settings.tableTiers.length === 0) {
        parsed.settings.tableTiers = DEFAULT_TIERS;
      }
      if (!Array.isArray(parsed.transactions)) parsed.transactions = [];
      if (!Array.isArray(parsed.matchHistory)) parsed.matchHistory = [];
      return parsed;
    } catch (err) {
      console.error('Failed to read db.json, resetting:', err);
      const init = createInitialDb();
      this._writeSync(init);
      return init;
    }
  }

  _ensureAdminExists() {
    const adminUsername = (process.env.ADMIN_USERNAME || 'admin').trim();
    const hasAdmin = this.db.users.some((u) => u.role === 'admin');
    if (!hasAdmin) {
      const adminPassword = process.env.ADMIN_PASSWORD || 'OkeyAdmin2026!';
      this.db.users.unshift({
        id: 'usr_admin',
        username: adminUsername,
        usernameLower: adminUsername.toLowerCase(),
        passwordHash: hashPassword(adminPassword),
        role: 'admin',
        chips: 10000000,
        wins: 0,
        gamesPlayed: 0,
        createdAt: Date.now()
      });
      this.saveNow();
    }
  }

  _writeSync(data) {
    const tmpPath = `${DB_PATH}.${process.pid}.tmp`;
    fs.writeFileSync(tmpPath, JSON.stringify(data, null, 2), 'utf8');
    fs.renameSync(tmpPath, DB_PATH);
  }

  scheduleSave() {
    if (this._saveTimer) return;
    this._saveTimer = setTimeout(() => {
      this._saveTimer = null;
      try {
        this._writeSync(this.db);
      } catch (err) {
        console.error('Error saving db:', err);
      }
    }, 150);
  }

  saveNow() {
    if (this._saveTimer) {
      clearTimeout(this._saveTimer);
      this._saveTimer = null;
    }
    this._writeSync(this.db);
  }

  sanitizeUser(user) {
    if (!user) return null;
    return {
      id: user.id,
      username: user.username,
      role: user.role,
      chips: user.chips,
      wins: user.wins || 0,
      gamesPlayed: user.gamesPlayed || 0,
      createdAt: user.createdAt
    };
  }

  getUserById(id) {
    return this.db.users.find((u) => u.id === id) || null;
  }

  getUserByUsername(username) {
    if (!username) return null;
    const lower = String(username).trim().toLowerCase();
    return this.db.users.find((u) => u.usernameLower === lower) || null;
  }

  createUser(username, password) {
    const clean = String(username || '').trim();
    if (!/^[a-zA-Z0-9_çğıöşüÇĞİÖŞÜ]{3,20}$/.test(clean)) {
      throw new Error('Kullanıcı adı 3-20 karakter arası harf, rakam veya alt çizgi olmalıdır.');
    }
    if (!password || String(password).length < 4) {
      throw new Error('Şifre en az 4 karakter olmalıdır.');
    }
    if (this.getUserByUsername(clean)) {
      throw new Error('Bu kullanıcı adı zaten kayıtlı.');
    }
    const user = {
      id: 'usr_' + crypto.randomBytes(6).toString('hex'),
      username: clean,
      usernameLower: clean.toLowerCase(),
      passwordHash: hashPassword(password),
      role: 'player',
      chips: 0, // Çip sadece yetkili admin hesabından yüklenir!
      wins: 0,
      gamesPlayed: 0,
      createdAt: Date.now()
    };
    this.db.users.push(user);
    this.saveNow();
    return user;
  }

  authenticateUser(username, password) {
    const user = this.getUserByUsername(username);
    if (!user) return null;
    if (!verifyPassword(password, user.passwordHash)) return null;
    return user;
  }

  adminLoadChips(adminUser, targetUserId, amount, note = '') {
    if (!adminUser || adminUser.role !== 'admin') {
      throw new Error('Bu işlem için admin yetkisi gerekir.');
    }
    const numericAmount = Math.trunc(Number(amount));
    if (!Number.isFinite(numericAmount) || numericAmount === 0) {
      throw new Error('Geçerli bir çip miktarı girin.');
    }
    const target = this.getUserById(targetUserId);
    if (!target) {
      throw new Error('Kullanıcı bulunamadı.');
    }
    const nextBalance = target.chips + numericAmount;
    if (nextBalance < 0) {
      throw new Error('Kullanıcı bakiyesi 0 altına düşürülemez.');
    }
    target.chips = nextBalance;

    const tx = {
      id: 'tx_' + crypto.randomBytes(6).toString('hex'),
      type: numericAmount > 0 ? 'ADMIN_LOAD' : 'ADMIN_DEDUCT',
      adminId: adminUser.id,
      adminUsername: adminUser.username,
      targetUserId: target.id,
      targetUsername: target.username,
      amount: numericAmount,
      balanceAfter: target.chips,
      note: String(note || '').slice(0, 120),
      createdAt: Date.now()
    };
    this.db.transactions.unshift(tx);
    if (this.db.transactions.length > 500) {
      this.db.transactions.length = 500;
    }
    this.saveNow();
    return { target: this.sanitizeUser(target), tx };
  }

  deductStake(userId, amount, roomId, reason = 'TABLE_STAKE') {
    const user = this.getUserById(userId);
    if (!user) return false;
    const val = Math.trunc(Number(amount));
    if (val < 0 || user.chips < val) return false;
    user.chips -= val;
    this.db.transactions.unshift({
      id: 'tx_' + crypto.randomBytes(6).toString('hex'),
      type: reason,
      targetUserId: user.id,
      targetUsername: user.username,
      amount: -val,
      balanceAfter: user.chips,
      note: `Masa: ${roomId}`,
      createdAt: Date.now()
    });
    if (this.db.transactions.length > 500) this.db.transactions.length = 500;
    this.scheduleSave();
    return true;
  }

  creditPayout(userId, amount, roomId, reason = 'MATCH_WIN') {
    const user = this.getUserById(userId);
    if (!user) return false;
    const val = Math.trunc(Number(amount));
    if (val <= 0) return false;
    user.chips += val;
    this.db.transactions.unshift({
      id: 'tx_' + crypto.randomBytes(6).toString('hex'),
      type: reason,
      targetUserId: user.id,
      targetUsername: user.username,
      amount: val,
      balanceAfter: user.chips,
      note: `Masa: ${roomId}`,
      createdAt: Date.now()
    });
    if (this.db.transactions.length > 500) this.db.transactions.length = 500;
    this.scheduleSave();
    return true;
  }

  recordMatchStats(participantIds, winnerIds, matchSummary) {
    for (const uid of participantIds) {
      const u = this.getUserById(uid);
      if (u) {
        u.gamesPlayed = (u.gamesPlayed || 0) + 1;
        if (winnerIds.includes(uid)) {
          u.wins = (u.wins || 0) + 1;
        }
      }
    }
    if (matchSummary.commission > 0) {
      this.db.settings.houseTreasury =
        (this.db.settings.houseTreasury || 0) + matchSummary.commission;
    }
    this.db.matchHistory.unshift({
      ...matchSummary,
      createdAt: Date.now()
    });
    if (this.db.matchHistory.length > 200) {
      this.db.matchHistory.length = 200;
    }
    this.saveNow();
  }

  getSettings() {
    return this.db.settings;
  }

  getTierById(tierId) {
    return this.db.settings.tableTiers.find((t) => t.id === tierId && t.enabled) || null;
  }

  updateAdminSettings(adminUser, payload) {
    if (!adminUser || adminUser.role !== 'admin') {
      throw new Error('Admin yetkisi gerekiyor.');
    }
    if (payload.feePercent !== undefined) {
      const fee = Number(payload.feePercent);
      if (!Number.isFinite(fee) || fee < 0 || fee > 50) {
        throw new Error('Masa ücreti (komisyon) oranı %0 ile %50 arasında olmalıdır.');
      }
      this.db.settings.feePercent = Math.round(fee * 10) / 10;
    }
    if (payload.botTablesEnabled !== undefined) {
      this.db.settings.botTablesEnabled = Boolean(payload.botTablesEnabled);
    }
    if (Array.isArray(payload.tableTiers)) {
      const cleaned = [];
      for (const t of payload.tableTiers) {
        const minChips = Math.max(100, Math.trunc(Number(t.minChips) || 1000));
        const entryStake = Math.max(50, Math.trunc(Number(t.entryStake) || 500));
        if (entryStake > minChips) {
          throw new Error(`"${t.name}" masasında giriş bahsi minimum çipten büyük olamaz.`);
        }
        cleaned.push({
          id: String(t.id || 'tier_' + crypto.randomBytes(3).toString('hex')),
          name: String(t.name || 'Masa').slice(0, 32),
          minChips,
          entryStake,
          enabled: t.enabled !== false
        });
      }
      if (cleaned.length === 0) {
        throw new Error('En az bir masa seviyesi bulunmalıdır.');
      }
      this.db.settings.tableTiers = cleaned;
    }
    this.saveNow();
    return this.db.settings;
  }
}

module.exports = { Store };
