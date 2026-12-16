(function () {
  const Net = window.NetClient;
  const Rules = window.OkeyClientRules;

  let currentUser = null;
  let publicSettings = { feePercent: 10, botTablesEnabled: true, tableTiers: [] };
  let lobbyRooms = [];
  let activeRoom = null;
  let scene3d = null;
  let selectedTile = null;
  let timerInterval = null;
  let adminData = null;

  const $ = (id) => document.getElementById(id);

  function showToast(msg, type = 'info') {
    const box = $('toastBox');
    const el = document.createElement('div');
    el.className = `toast toast-${type}`;
    el.textContent = msg;
    box.appendChild(el);
    setTimeout(() => {
      el.classList.add('fade-out');
      setTimeout(() => el.remove(), 300);
    }, 3200);
  }

  function fmt(num) {
    return Number(num || 0).toLocaleString('tr-TR');
  }

  function showScreen(screenId) {
    document.querySelectorAll('.screen').forEach((s) => s.classList.remove('active'));
    $(screenId).classList.add('active');
  }

  function updateBalanceUI() {
    if (!currentUser) return;
    $('lobbyUsername').textContent = currentUser.username;
    $('lobbyChips').textContent = fmt(currentUser.chips);
    $('lobbyRoleBadge').style.display = currentUser.role === 'admin' ? 'inline-flex' : 'none';
    $('btnOpenAdmin').style.display = currentUser.role === 'admin' ? 'inline-flex' : 'none';
    renderTiersSelect();
    renderLobbyRooms();
  }

  function renderTiersSelect() {
    const tiers = publicSettings.tableTiers || [];
    const botTierSel = $('botTierSelect');
    const mpTierSel = $('mpTierSelect');
    const prevBot = botTierSel.value;
    const prevMp = mpTierSel.value;

    const optsHtml = tiers
      .map((t) => {
        const affordable = currentUser && currentUser.chips >= t.minChips;
        const lockText = affordable ? '' : ' [Yetersiz Çip]';
        return `<option value="${t.id}">${t.name} — Min: ${fmt(t.minChips)} | Bahis: ${fmt(t.entryStake)}${lockText}</option>`;
      })
      .join('');

    botTierSel.innerHTML = optsHtml;
    mpTierSel.innerHTML = optsHtml;
    if (prevBot && tiers.some((t) => t.id === prevBot)) botTierSel.value = prevBot;
    if (prevMp && tiers.some((t) => t.id === prevMp)) mpTierSel.value = prevMp;

    $('lobbyFeeBadge').textContent = `Masa Komisyonu: %${publicSettings.feePercent}`;
    $('btnStartBot').disabled = !publicSettings.botTablesEnabled;
    $('btnStartBot').textContent = publicSettings.botTablesEnabled
      ? 'Botlara Karşı Başlat'
      : 'Bot Masaları Kapalı (Admin)';
  }

  function renderLobbyRooms() {
    const container = $('roomsList');
    if (!lobbyRooms || lobbyRooms.length === 0) {
      container.innerHTML = `<div class="empty-state">Şu an açık çok oyunculu masa yok. Yeni bir masa kurabilirsiniz.</div>`;
      return;
    }

    container.innerHTML = lobbyRooms
      .map((r) => {
        const modeText = r.mode === 'okey101' ? '101 Okey' : 'Klasik Okey';
        const tags = [modeText];
        if (r.katlamali) tags.push('Katlamalı');
        if (r.partnerMode) tags.push('Eşli 2v2');
        const hasChips = currentUser && currentUser.chips >= r.minChips;
        const canJoin = r.status === 'waiting' && r.playerCount < 4 && hasChips;
        let btnLabel = 'Masaya Otur';
        if (r.status !== 'waiting') btnLabel = 'Oyunda';
        else if (r.playerCount >= 4) btnLabel = 'Dolu';
        else if (!hasChips) btnLabel = `Yetersiz Çip (${fmt(r.minChips)})`;

        return `
          <div class="room-card">
            <div class="room-meta">
              <div class="room-title">${escapeHtml(r.title)}</div>
              <div class="room-tags">
                ${tags.map((t) => `<span class="tag">${t}</span>`).join('')}
                <span class="tag tag-gold">${escapeHtml(r.tierName)}</span>
              </div>
              <div class="room-sub">Min Çip: ${fmt(r.minChips)} · Bahis: ${fmt(r.entryStake)} · Oyuncu: <b>${r.playerCount}/4</b></div>
            </div>
            <button class="btn ${canJoin ? 'btn-primary' : 'btn-muted'}" data-join-room="${r.id}" ${canJoin ? '' : 'disabled'}>
              ${btnLabel}
            </button>
          </div>
        `;
      })
      .join('');

    container.querySelectorAll('[data-join-room]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        try {
          const res = await Net.emitAck('room:join', { roomId: btn.dataset.joinRoom });
          enterRoomView(res.room);
        } catch (err) {
          showToast(err.message, 'error');
        }
      });
    });
  }

  function escapeHtml(str) {
    return String(str || '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function ensureScene3D() {
    if (scene3d) return scene3d;
    scene3d = new window.OkeyScene3D($('canvasHost'), {
      onDraw: (source) => handleDraw(source),
      onQuickDiscard: (tile, finishClassic) => handleDiscard(tile, finishClassic),
      onLayoff: (meldId, tileId) => handleLayoff(meldId, tileId),
      onSelectionChanged: (tile) => {
        selectedTile = tile;
        updateActionButtons();
      },
      onSlotsChanged: () => {
        update101LiveBadge();
      }
    });
    return scene3d;
  }

  function enterRoomView(roomState) {
    activeRoom = roomState;
    selectedTile = null;
    showScreen('gameScreen');
    const sc = ensureScene3D();
    sc.syncRoomState(roomState);
    updateRoomHUD();
  }

  function updateRoomHUD() {
    if (!activeRoom) return;
    const modeLabel = activeRoom.mode === 'okey101' ? '101 Okey' : 'Klasik Okey';
    const extra = activeRoom.katlamali ? ' (Katlamalı)' : '';
    $('hudModeTitle').textContent = `${modeLabel}${extra}${activeRoom.partnerMode ? ' · Eşli' : ''}`;
    $('hudPot').textContent = `Pot: ${fmt(activeRoom.totalPot)} · %${activeRoom.feePercent}`;
    $('hudDeckCount').textContent = `Deste: ${activeRoom.deckCount || 0}`;

    // Okey pill
    if (activeRoom.okeyDef) {
      const colNames = { red: 'Kırmızı', black: 'Siyah', blue: 'Mavi', yellow: 'Sarı' };
      $('hudOkeyInfo').textContent = `Okey: ${colNames[activeRoom.okeyDef.color]} ${activeRoom.okeyDef.number}`;
      $('hudOkeyInfo').style.display = 'inline-flex';
    } else {
      $('hudOkeyInfo').style.display = 'none';
    }

    // Waiting overlay (Multiplayer strict 4-player rule)
    if (activeRoom.status === 'waiting') {
      $('waitingOverlay').classList.add('visible');
      const count = activeRoom.seats.filter(Boolean).length;
      $('waitingSeatsGrid').innerHTML = activeRoom.seats
        .map((s, idx) => {
          if (!s) {
            return `<div class="seat-box empty">Koltuk ${idx + 1}<br><small>Bekleniyor...</small></div>`;
          }
          return `<div class="seat-box filled">${escapeHtml(s.username)}<br><small>Hazır ✓</small></div>`;
        })
        .join('');
      $('waitingCountLabel').textContent = `${count}/4 Oyuncu — Tüm oyuncular katılmadan oda başlamaz`;
    } else {
      $('waitingOverlay').classList.remove('visible');
    }

    // Opponent badges
    const mySeatIdx = activeRoom.mySeat >= 0 ? activeRoom.mySeat : 0;
    const badgeIds = ['seatBadgeBottom', 'seatBadgeRight', 'seatBadgeTop', 'seatBadgeLeft'];
    for (let rel = 0; rel < 4; rel++) {
      const abs = (mySeatIdx + rel) % 4;
      const seat = activeRoom.seats[abs];
      const el = $(badgeIds[rel]);
      if (!seat) {
        el.style.display = 'none';
        continue;
      }
      el.style.display = 'flex';
      const isTurn = activeRoom.status === 'playing' && activeRoom.turnSeat === abs;
      el.classList.toggle('active-turn', isTurn);
      const openBadge =
        activeRoom.mode === 'okey101' && seat.opened ? ' <span class="open-tag">Açtı</span>' : '';
      el.innerHTML = `<span>${escapeHtml(seat.username)}${openBadge}</span><small>${seat.tileCount} taş</small><div class="turn-bar-track"><div class="turn-bar-fill"></div></div>`;
    }

    update101LiveBadge();
    updateActionButtons();
  }

  function update101LiveBadge() {
    const el = $('hud101Preview');
    if (!activeRoom || activeRoom.mode !== 'okey101' || activeRoom.status !== 'playing' || !scene3d) {
      el.style.display = 'none';
      return;
    }
    const mySeat = activeRoom.seats[activeRoom.mySeat];
    if (!mySeat) return;

    const allowWrap = activeRoom.mode === 'classic';
    const analysis = Rules.analyzeIstakaMelds(scene3d.getSlots(), activeRoom.okeyDef, allowWrap);
    el.style.display = 'inline-flex';
    if (!mySeat.opened) {
      const reqPts =
        activeRoom.katlamali && activeRoom.maxOpenPoints >= 101
          ? activeRoom.maxOpenPoints + 1
          : 101;
      const reqPairs =
        activeRoom.katlamali && activeRoom.maxOpenPairs >= 5
          ? activeRoom.maxOpenPairs + 1
          : 5;
      if (analysis.validPairs.length >= reqPairs) {
        el.textContent = `Çift Açmaya Hazır (${analysis.validPairs.length} Çift ✓)`;
        el.className = 'hud-pill ok';
      } else {
        const ok = analysis.meldPoints >= reqPts;
        el.textContent = `Açma Puanı: ${analysis.meldPoints} / ${reqPts} ${ok ? '✓' : ''}`;
        el.className = `hud-pill ${ok ? 'ok' : ''}`;
      }
    } else {
      el.textContent = `El Açıldı (${analysis.validMelds.length} yeni grup hazır)`;
      el.className = 'hud-pill ok';
    }
  }

  function updateActionButtons() {
    if (!activeRoom || activeRoom.status !== 'playing') {
      $('actionBar').style.display = 'none';
      return;
    }
    $('actionBar').style.display = 'flex';
    const isMyTurn = activeRoom.turnSeat === activeRoom.mySeat;
    const isDraw = isMyTurn && activeRoom.turnPhase === 'draw';
    const isDiscard = isMyTurn && activeRoom.turnPhase === 'discard';

    const leftIdx = (activeRoom.mySeat + 3) % 4;
    const leftSeat = activeRoom.seats[leftIdx];
    const hasLeftDiscard = leftSeat && leftSeat.discards && leftSeat.discards.length > 0;

    const mySeat = activeRoom.seats[activeRoom.mySeat];
    const allowDrawLeft = activeRoom.mode !== 'okey101' || (mySeat && mySeat.opened);

    $('btnDrawDeck').style.display = isDraw ? 'inline-flex' : 'none';
    $('btnDrawLeft').style.display = isDraw && hasLeftDiscard && allowDrawLeft ? 'inline-flex' : 'none';

    $('btnDiscardTile').style.display = isDiscard && selectedTile ? 'inline-flex' : 'none';
    $('btnFinishClassic').style.display =
      isDiscard && selectedTile && activeRoom.mode === 'classic' ? 'inline-flex' : 'none';
    $('btnOpen101').style.display =
      isDiscard && activeRoom.mode === 'okey101' ? 'inline-flex' : 'none';

    const playableMeld =
      isDiscard &&
      activeRoom.mode === 'okey101' &&
      mySeat &&
      mySeat.opened &&
      selectedTile &&
      (activeRoom.tableMelds || []).find((m) => Rules.canLayoffTile(m, selectedTile, activeRoom.okeyDef));
    $('btnLayoff101').style.display = playableMeld ? 'inline-flex' : 'none';

    if (mySeat) {
      $('btnOpen101').textContent = mySeat.opened ? 'Ek Per Aç' : 'El Aç (101)';
    }
  }

  async function handleDraw(source) {
    if (!activeRoom || activeRoom.status !== 'playing') return;
    if (activeRoom.turnSeat !== activeRoom.mySeat || activeRoom.turnPhase !== 'draw') return;
    try {
      await Net.emitAck('game:draw', { source });
      if (window.SoundFX) window.SoundFX.playDraw();
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  async function handleDiscard(tile, finishClassic) {
    if (!activeRoom || activeRoom.status !== 'playing') return;
    if (activeRoom.turnSeat !== activeRoom.mySeat || activeRoom.turnPhase !== 'discard') {
      showToast('Şu an taş atamazsınız.', 'error');
      return;
    }
    try {
      await Net.emitAck('game:discard', { tileId: tile.id, finishClassic: Boolean(finishClassic) });
      selectedTile = null;
      if (window.SoundFX) window.SoundFX.playDiscard();
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  async function handleOpen101() {
    if (!activeRoom || !scene3d) return;
    const mySeat = activeRoom.seats[activeRoom.mySeat];
    const allowWrap = activeRoom.mode === 'classic';
    const analysis = Rules.analyzeIstakaMelds(scene3d.getSlots(), activeRoom.okeyDef, allowWrap);

    let groupsToSubmit = [];
    if (!mySeat.opened) {
      const reqPairs =
        activeRoom.katlamali && activeRoom.maxOpenPairs >= 5 ? activeRoom.maxOpenPairs + 1 : 5;
      if (analysis.validPairs.length >= reqPairs && analysis.meldPoints < 101) {
        groupsToSubmit = analysis.validPairs.map((p) => p.tiles.map((t) => t.id));
      } else {
        groupsToSubmit = analysis.validMelds.map((m) => m.tiles.map((t) => t.id));
      }
    } else {
      groupsToSubmit = analysis.validMelds.map((m) => m.tiles.map((t) => t.id));
    }

    if (groupsToSubmit.length === 0) {
      showToast('Istakada boşluklarla ayrılmış geçerli per/seri oluşturun.', 'error');
      return;
    }

    try {
      await Net.emitAck('game:open101', { groups: groupsToSubmit });
      if (window.SoundFX) window.SoundFX.playChip();
      showToast('El masaya açıldı!', 'success');
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  async function handleLayoff(meldId, tileId) {
    if (!activeRoom || activeRoom.mode !== 'okey101') return;
    try {
      await Net.emitAck('game:layoff101', { meldId, tileId });
      selectedTile = null;
      if (window.SoundFX) window.SoundFX.playTileClack(1.25);
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  function showFinishModal(result) {
    if (window.SoundFX) window.SoundFX.playWinFanfare();
    $('finishReason').textContent = result.reason || 'Oyun Bitti';
    $('finishWinners').textContent =
      result.winners && result.winners.length > 0
        ? `Kazanan: ${result.winners.join(' & ')}`
        : 'Berabere';
    $('finishPotInfo').textContent = `Toplam Pot: ${fmt(result.totalPot)} · Masa Ücreti (%${result.feePercent}): -${fmt(result.commission)} · Net Ödül: ${fmt(result.netPrize)} Çip`;

    $('finishScoresBody').innerHTML = (result.scores || [])
      .map(
        (sc) => `
      <tr>
        <td>${escapeHtml(sc.username)}</td>
        <td>${sc.penalty ?? 0}</td>
        <td class="${sc.payout > 0 ? 'win-text' : ''}">${sc.payout > 0 ? '+' + fmt(sc.payout) : '0'}</td>
      </tr>`
      )
      .join('');

    $('btnReplayBot').style.display = activeRoom && activeRoom.isBotMatch ? 'inline-flex' : 'none';
    $('finishModal').classList.add('visible');
  }

  // ---- ADMIN PANEL ----
  async function loadAdminOverview() {
    try {
      adminData = await Net.api('/api/admin/overview');
      renderAdminPanel();
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  function renderAdminPanel() {
    if (!adminData) return;
    const s = adminData.settings;
    $('adminStatUsers').textContent = adminData.users.length;
    $('adminStatRooms').textContent = adminData.activeRoomsCount;
    $('adminStatTreasury').textContent = `${fmt(s.houseTreasury)} Çip`;
    $('adminFeeInput').value = s.feePercent;
    $('adminBotToggle').checked = Boolean(s.botTablesEnabled);

    const search = ($('adminUserSearch').value || '').trim().toLowerCase();
    const filteredUsers = adminData.users.filter((u) =>
      u.username.toLowerCase().includes(search)
    );

    $('adminUsersList').innerHTML = filteredUsers
      .map(
        (u) => `
      <div class="admin-user-row">
        <div>
          <strong>${escapeHtml(u.username)}</strong>
          <span class="dot ${u.online ? 'online' : ''}"></span>
          <small>${u.role === 'admin' ? 'ADMIN' : 'Oyuncu'} · ${u.wins}G / ${u.gamesPlayed}O</small>
        </div>
        <div class="admin-user-actions">
          <span class="chip-pill">${fmt(u.chips)} Çip</span>
          <button class="btn btn-sm btn-primary" data-pick-user="${u.id}" data-pick-name="${escapeHtml(u.username)}">Seç</button>
        </div>
      </div>`
      )
      .join('');

    $('adminUsersList')
      .querySelectorAll('[data-pick-user]')
      .forEach((b) => {
        b.addEventListener('click', () => {
          $('adminTargetUserId').value = b.dataset.pickUser;
          $('adminTargetUserLabel').textContent = `Seçili Oyuncu: ${b.dataset.pickName}`;
        });
      });

    $('adminTiersEditor').innerHTML = s.tableTiers
      .map(
        (t, idx) => `
      <div class="tier-edit-row" data-tier-idx="${idx}" data-tier-id="${t.id}">
        <input type="text" class="tier-name" value="${escapeHtml(t.name)}" placeholder="Masa Adı" />
        <input type="number" class="tier-min" value="${t.minChips}" placeholder="Min Çip" />
        <input type="number" class="tier-stake" value="${t.entryStake}" placeholder="Bahis" />
        <label class="chk"><input type="checkbox" class="tier-enabled" ${t.enabled ? 'checked' : ''} /> Aktif</label>
      </div>`
      )
      .join('');

    $('adminTxLog').innerHTML = (adminData.transactions || [])
      .slice(0, 25)
      .map(
        (tx) => `
      <div class="tx-row">
        <span><b>${escapeHtml(tx.targetUsername)}</b> · ${tx.type}</span>
        <span class="${tx.amount >= 0 ? 'win-text' : 'loss-text'}">${tx.amount >= 0 ? '+' : ''}${fmt(tx.amount)}</span>
      </div>`
      )
      .join('');
  }

  function bindUI() {
    // Turn timer ticker
    timerInterval = setInterval(() => {
      if (!activeRoom || activeRoom.status !== 'playing') {
        $('hudTimer').textContent = '--';
        return;
      }
      const leftMs = Math.max(0, activeRoom.turnDeadline - Date.now());
      const leftSec = Math.ceil(leftMs / 1000);
      $('hudTimer').textContent = `${leftSec}s`;
      const pct = Math.max(0, Math.min(100, (leftMs / 35000) * 100));
      document.querySelectorAll('.seat-badge.active-turn .turn-bar-fill').forEach((bar) => {
        bar.style.width = `${pct}%`;
        bar.style.background =
          leftSec <= 8 ? '#ef4444' : 'linear-gradient(90deg, #10b981, #eab308)';
      });
    }, 500);

    // Server URL input
    $('serverUrlInput').value = Net.getServerUrl();
    $('btnToggleServerBox').addEventListener('click', () => {
      $('serverConfigBox').classList.toggle('open');
    });
    $('btnTestServerUrl').addEventListener('click', async () => {
      Net.setServerUrl($('serverUrlInput').value);
      try {
        await Net.api('/api/health');
        showToast('Sunucu bağlantısı başarılı!', 'success');
      } catch (err) {
        showToast('Sunucuya ulaşılamadı: ' + err.message, 'error');
      }
    });
    $('btnSaveServerUrl').addEventListener('click', () => {
      Net.setServerUrl($('serverUrlInput').value);
      showToast('Sunucu adresi kaydedildi.', 'success');
    });

    $('btnPracticeClassic').addEventListener('click', () => {
      const room = Net.startLocalPractice('classic');
      enterRoomView(room);
    });
    $('btnPractice101').addEventListener('click', () => {
      const room = Net.startLocalPractice('okey101');
      enterRoomView(room);
    });

    // Auth tabs & forms
    let authMode = 'login';
    $('tabLogin').addEventListener('click', () => {
      authMode = 'login';
      $('tabLogin').classList.add('active');
      $('tabRegister').classList.remove('active');
      $('btnAuthSubmit').textContent = 'Giriş Yap';
    });
    $('tabRegister').addEventListener('click', () => {
      authMode = 'register';
      $('tabRegister').classList.add('active');
      $('tabLogin').classList.remove('active');
      $('btnAuthSubmit').textContent = 'Kayıt Ol';
    });

    $('authForm').addEventListener('submit', async (e) => {
      e.preventDefault();
      Net.setServerUrl($('serverUrlInput').value);
      const username = $('authUsername').value.trim();
      const password = $('authPassword').value;
      try {
        const endpoint = authMode === 'login' ? '/api/auth/login' : '/api/auth/register';
        const res = await Net.api(endpoint, 'POST', { username, password });
        Net.setToken(res.token);
        currentUser = res.user;
        publicSettings = res.settings;
        Net.connectSocket();
        updateBalanceUI();
        showScreen('lobbyScreen');
        showToast(`Hoş geldiniz, ${currentUser.username}!`, 'success');
      } catch (err) {
        showToast(err.message, 'error');
      }
    });

    $('btnLogout').addEventListener('click', () => {
      Net.setToken('');
      Net.disconnectSocket();
      currentUser = null;
      activeRoom = null;
      showScreen('authScreen');
    });

    $('btnRefreshLobby').addEventListener('click', async () => {
      try {
        await Net.emitAck('lobby:refresh');
        showToast('Masalar güncellendi.', 'info');
      } catch (err) {
        showToast(err.message, 'error');
      }
    });

    // Mode toggle for 101 extra options
    const sync101OptionsVis = () => {
      $('bot101Options').style.display = $('botModeSelect').value === 'okey101' ? 'flex' : 'none';
      $('mp101Options').style.display = $('mpModeSelect').value === 'okey101' ? 'flex' : 'none';
    };
    $('botModeSelect').addEventListener('change', sync101OptionsVis);
    $('mpModeSelect').addEventListener('change', sync101OptionsVis);
    sync101OptionsVis();

    $('btnStartBot').addEventListener('click', async () => {
      try {
        const res = await Net.emitAck('room:create', {
          isBotMatch: true,
          mode: $('botModeSelect').value,
          tierId: $('botTierSelect').value,
          katlamali: $('botKatlamali').checked,
          partnerMode: $('botPartner').checked
        });
        enterRoomView(res.room);
      } catch (err) {
        showToast(err.message, 'error');
      }
    });

    $('btnCreateMpRoom').addEventListener('click', async () => {
      try {
        const res = await Net.emitAck('room:create', {
          isBotMatch: false,
          title: $('mpRoomTitle').value.trim(),
          mode: $('mpModeSelect').value,
          tierId: $('mpTierSelect').value,
          katlamali: $('mpKatlamali').checked,
          partnerMode: $('mpPartner').checked
        });
        enterRoomView(res.room);
      } catch (err) {
        showToast(err.message, 'error');
      }
    });

    // Game Controls
    $('btnLeaveRoom').addEventListener('click', async () => {
      const wasPractice = Net.localMode;
      try {
        await Net.emitAck('room:leave');
      } catch (_) {}
      Net.stopLocalPractice();
      activeRoom = null;
      $('finishModal').classList.remove('visible');
      showScreen(wasPractice ? 'authScreen' : 'lobbyScreen');
    });
    $('btnWaitLeave').addEventListener('click', () => $('btnLeaveRoom').click());
    $('btnFinishToLobby').addEventListener('click', () => $('btnLeaveRoom').click());
    $('btnReplayBot').addEventListener('click', async () => {
      if (!activeRoom) return;
      const prev = activeRoom;
      $('finishModal').classList.remove('visible');
      if (Net.localMode) {
        const room = Net.startLocalPractice(prev.mode);
        enterRoomView(room);
        return;
      }
      try {
        await Net.emitAck('room:leave');
        const res = await Net.emitAck('room:create', {
          isBotMatch: true,
          mode: prev.mode,
          tierId: prev.tier.id,
          katlamali: prev.katlamali,
          partnerMode: prev.partnerMode
        });
        enterRoomView(res.room);
      } catch (err) {
        showToast(err.message, 'error');
        showScreen('lobbyScreen');
      }
    });

    $('btnCameraToggle').addEventListener('click', () => {
      if (!scene3d) return;
      const next = scene3d.cameraMode === '3d' ? 'top' : '3d';
      scene3d.setCameraMode(next);
      $('btnCameraToggle').textContent = next === 'top' ? '3D Açı' : 'Üst Açı';
    });

    $('btnSoundToggle').addEventListener('click', () => {
      const m = !window.SoundFX.isMuted();
      window.SoundFX.setMuted(m);
      $('btnSoundToggle').textContent = m ? '🔇' : '🔊';
    });

    $('btnSortRuns').addEventListener('click', () => {
      if (!scene3d || !activeRoom) return;
      const hand = scene3d.getSlots().filter(Boolean);
      const sorted = Rules.smartSortRunsSets(hand, activeRoom.okeyDef, activeRoom.mode === 'classic');
      scene3d.applyCustomSlots(sorted);
      if (window.SoundFX) window.SoundFX.playTileClack(1.05);
    });

    $('btnSortPairs').addEventListener('click', () => {
      if (!scene3d || !activeRoom) return;
      const hand = scene3d.getSlots().filter(Boolean);
      const sorted = Rules.smartSortPairs(hand, activeRoom.okeyDef);
      scene3d.applyCustomSlots(sorted);
      if (window.SoundFX) window.SoundFX.playTileClack(1.1);
    });

    $('btnDrawDeck').addEventListener('click', () => handleDraw('deck'));
    $('btnDrawLeft').addEventListener('click', () => handleDraw('discard'));
    $('btnDiscardTile').addEventListener('click', () => selectedTile && handleDiscard(selectedTile, false));
    $('btnFinishClassic').addEventListener('click', () => selectedTile && handleDiscard(selectedTile, true));
    $('btnOpen101').addEventListener('click', handleOpen101);
    $('btnLayoff101').addEventListener('click', () => {
      if (!activeRoom || !selectedTile) return;
      const m = (activeRoom.tableMelds || []).find((x) =>
        Rules.canLayoffTile(x, selectedTile, activeRoom.okeyDef)
      );
      if (m) handleLayoff(m.id, selectedTile.id);
    });

    // Chat
    $('chatSendBtn').addEventListener('click', () => {
      const txt = $('chatInput').value.trim();
      if (!txt || !Net.socket) return;
      Net.socket.emit('room:chat', { message: txt });
      $('chatInput').value = '';
    });

    // Admin Modal
    $('btnOpenAdmin').addEventListener('click', () => {
      showScreen('adminScreen');
      loadAdminOverview();
    });
    $('btnAdminBack').addEventListener('click', () => showScreen('lobbyScreen'));
    $('adminUserSearch').addEventListener('input', renderAdminPanel);

    document.querySelectorAll('[data-chip-quick]').forEach((b) => {
      b.addEventListener('click', () => {
        $('adminChipAmount').value = b.dataset.chipQuick;
      });
    });

    $('btnAdminLoadChips').addEventListener('click', async () => {
      const targetUserId = $('adminTargetUserId').value;
      const amount = Number($('adminChipAmount').value);
      const note = $('adminChipNote').value.trim();
      if (!targetUserId) return showToast('Önce listeden bir kullanıcı seçin.', 'error');
      try {
        await Net.api('/api/admin/chips', 'POST', { targetUserId, amount, note });
        showToast('Çip işlemi başarıyla uygulandı!', 'success');
        loadAdminOverview();
      } catch (err) {
        showToast(err.message, 'error');
      }
    });

    $('btnAdminSaveSettings').addEventListener('click', async () => {
      const feePercent = Number($('adminFeeInput').value);
      const botTablesEnabled = $('adminBotToggle').checked;
      const tiers = [];
      document.querySelectorAll('.tier-edit-row').forEach((row) => {
        tiers.push({
          id: row.dataset.tierId,
          name: row.querySelector('.tier-name').value.trim(),
          minChips: Number(row.querySelector('.tier-min').value),
          entryStake: Number(row.querySelector('.tier-stake').value),
          enabled: row.querySelector('.tier-enabled').checked
        });
      });
      try {
        await Net.api('/api/admin/settings', 'PUT', {
          feePercent,
          botTablesEnabled,
          tableTiers: tiers
        });
        showToast('Masa ücreti ve limit ayarları kaydedildi.', 'success');
        loadAdminOverview();
      } catch (err) {
        showToast(err.message, 'error');
      }
    });

    // Socket events
    Net.on('user:balance', (data) => {
      if (currentUser) {
        currentUser.chips = data.chips;
        updateBalanceUI();
      }
      if (data.notice) {
        if (window.SoundFX) window.SoundFX.playChip();
        showToast(data.notice, 'success');
      }
    });

    Net.on('settings:updated', (s) => {
      publicSettings = s;
      renderTiersSelect();
    });

    Net.on('lobby:rooms', (rooms) => {
      lobbyRooms = rooms || [];
      renderLobbyRooms();
    });

    Net.on('room:state', (state) => {
      const prevTurn = activeRoom ? activeRoom.turnSeat : -1;
      activeRoom = state;
      if ($('gameScreen').classList.contains('active')) {
        ensureScene3D().syncRoomState(state);
        updateRoomHUD();
        if (
          state.status === 'playing' &&
          state.turnSeat === state.mySeat &&
          prevTurn !== state.mySeat &&
          window.SoundFX
        ) {
          window.SoundFX.playTurnChime();
        }
      }
    });

    Net.on('room:kicked', (d) => {
      showToast((d && d.reason) || 'Masadan çıkarıldınız.', 'error');
      activeRoom = null;
      showScreen('lobbyScreen');
    });

    Net.on('room:chat', (msg) => {
      const log = $('chatMessages');
      const div = document.createElement('div');
      div.innerHTML = `<b>${escapeHtml(msg.username)}:</b> ${escapeHtml(msg.message)}`;
      log.appendChild(div);
      log.scrollTop = log.scrollHeight;
    });

    Net.on('game:finished', (res) => {
      if (scene3d) scene3d.triggerWinCelebration();
      setTimeout(() => showFinishModal(res), 1200);
    });
  }

  async function tryAutoLogin() {
    if (!Net.token) return;
    try {
      const res = await Net.api('/api/me');
      currentUser = res.user;
      publicSettings = res.settings;
      Net.connectSocket();
      updateBalanceUI();
      showScreen('lobbyScreen');
    } catch (_) {
      Net.setToken('');
    }
  }

  document.addEventListener('DOMContentLoaded', () => {
    bindUI();
    tryAutoLogin();
  });
})();
