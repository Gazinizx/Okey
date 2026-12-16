(function () {
  const DEFAULT_SERVER_KEY = 'okey3d_server_url';
  const TOKEN_KEY = 'okey3d_auth_token';

  function getDefaultServerUrl() {
    const saved = localStorage.getItem(DEFAULT_SERVER_KEY);
    if (saved) return saved;
    if (window.location.protocol === 'http:' || window.location.protocol === 'https:') {
      if (!window.location.hostname.includes('appassets.androidplatform.net')) {
        return window.location.origin;
      }
    }
    return 'http://10.0.2.2:3000';
  }

  class NetworkClient {
    constructor() {
      this.serverUrl = getDefaultServerUrl().replace(/\/+$/, '');
      this.token = localStorage.getItem(TOKEN_KEY) || '';
      this.socket = null;
      this.handlers = {};
      this.localMode = false;
      this.localEngine = null;
    }

    startLocalPractice(mode) {
      this.localMode = true;
      if (!this.localEngine) {
        this.localEngine = new window.LocalOkeyEngine((ev, data) => this._trigger(ev, data));
      }
      return this.localEngine.startPractice(mode);
    }

    stopLocalPractice() {
      this.localMode = false;
      if (this.localEngine) this.localEngine.stop();
    }

    setServerUrl(url) {
      this.serverUrl = String(url || '').trim().replace(/\/+$/, '');
      localStorage.setItem(DEFAULT_SERVER_KEY, this.serverUrl);
    }

    getServerUrl() {
      return this.serverUrl;
    }

    setToken(token) {
      this.token = token || '';
      if (this.token) {
        localStorage.setItem(TOKEN_KEY, this.token);
      } else {
        localStorage.removeItem(TOKEN_KEY);
      }
    }

    on(event, fn) {
      if (!this.handlers[event]) this.handlers[event] = [];
      this.handlers[event].push(fn);
    }

    _trigger(event, data) {
      const list = this.handlers[event] || [];
      list.forEach((fn) => fn(data));
    }

    async api(path, method = 'GET', body = null) {
      const headers = { 'Content-Type': 'application/json' };
      if (this.token) headers.Authorization = `Bearer ${this.token}`;
      const res = await fetch(`${this.serverUrl}${path}`, {
        method,
        headers,
        body: body ? JSON.stringify(body) : undefined
      });
      const json = await res.json().catch(() => ({}));
      if (!res.ok) {
        throw new Error(json.error || `Sunucu hatası (${res.status})`);
      }
      return json;
    }

    connectSocket() {
      if (this.socket) {
        this.socket.disconnect();
        this.socket = null;
      }
      if (!this.token || typeof window.io !== 'function') return;

      this.socket = window.io(this.serverUrl, {
        auth: { token: this.token },
        transports: ['websocket', 'polling'],
        reconnection: true,
        reconnectionDelay: 1200
      });

      this.socket.on('connect', () => this._trigger('connect'));
      this.socket.on('disconnect', (r) => this._trigger('disconnect', r));
      this.socket.on('connect_error', (err) => this._trigger('connect_error', err));

      const forwardEvents = [
        'user:balance',
        'settings:updated',
        'lobby:rooms',
        'room:state',
        'room:kicked',
        'room:chat',
        'game:finished'
      ];
      forwardEvents.forEach((ev) => {
        this.socket.on(ev, (payload) => this._trigger(ev, payload));
      });
    }

    disconnectSocket() {
      if (this.socket) {
        this.socket.disconnect();
        this.socket = null;
      }
    }

    emitAck(event, payload = {}) {
      if (this.localMode && this.localEngine) {
        return new Promise((resolve, reject) => {
          try {
            const res = this.localEngine.handleAction(event, payload);
            resolve(res);
          } catch (err) {
            reject(err);
          }
        });
      }
      return new Promise((resolve, reject) => {
        if (!this.socket || !this.socket.connected) {
          return reject(new Error('Sunucu bağlantısı aktif değil.'));
        }
        this.socket.emit(event, payload, (res) => {
          if (res && res.ok) resolve(res);
          else reject(new Error((res && res.error) || 'İşlem başarısız.'));
        });
      });
    }
  }

  window.NetClient = new NetworkClient();
})();
