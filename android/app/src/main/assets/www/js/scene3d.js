(function () {
  const SLOT_COLS = 15;
  const SLOT_ROWS = 2;
  const TOTAL_SLOTS = SLOT_COLS * SLOT_ROWS;

  const RACK_POS = { x: 0, y: 0.25, z: 4.35 };
  const RACK_ROT_X = -0.34;
  const SLOT_DX = 0.65;

  const COLOR_HEX = {
    red: '#c81e1e',
    black: '#18181b',
    blue: '#155eef',
    yellow: '#d97706'
  };

  class OkeyScene3D {
    constructor(container, callbacks) {
      this.container = container;
      this.cb = callbacks || {};
      this.slots = new Array(TOTAL_SLOTS).fill(null);
      this.slotMeshes = new Array(TOTAL_SLOTS).fill(null);
      this.textureCache = new Map();
      this.animations = [];
      this.flyingEffects = [];
      this.confetti = [];
      this.selectedSlot = -1;
      this.cameraMode = '3d';
      this.roomState = null;
      this.lastEventTs = 0;

      this.pointer = new THREE.Vector2();
      this.raycaster = new THREE.Raycaster();

      // Exact tilted drag plane matching the 3D wooden istaka
      const rackNormal = new THREE.Vector3(0, 1, 0).applyAxisAngle(
        new THREE.Vector3(1, 0, 0),
        RACK_ROT_X
      );
      const rackAnchor = new THREE.Vector3(RACK_POS.x, RACK_POS.y + 0.55, RACK_POS.z);
      this.dragPlane = new THREE.Plane().setFromNormalAndCoplanarPoint(rackNormal, rackAnchor);
      this.tableFlatPlane = new THREE.Plane(new THREE.Vector3(0, 1, 0), -0.45);
      this.dragState = null;
      this.lastTapInfo = { slot: -1, time: 0 };

      this._initScene();
      this._buildEnvironment();
      this._buildTableAndRacks();
      this._buildCenterProps();
      this._bindEvents();
      this._animate();
    }

    _initScene() {
      const w = this.container.clientWidth || window.innerWidth;
      const h = this.container.clientHeight || window.innerHeight;

      this.scene = new THREE.Scene();
      this.scene.background = new THREE.Color(0x091310);
      this.scene.fog = new THREE.FogExp2(0x091310, 0.02);

      this.camera = new THREE.PerspectiveCamera(42, w / h, 0.1, 80);
      this.camTarget = new THREE.Vector3(0, 0.35, 1.35);
      this.camDesiredPos = new THREE.Vector3(0, 10.6, 8.8);
      this.camera.position.copy(this.camDesiredPos);
      this.camera.lookAt(this.camTarget);

      this.renderer = new THREE.WebGLRenderer({
        antialias: true,
        powerPreference: 'high-performance'
      });
      this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
      this.renderer.setSize(w, h);
      this.renderer.shadowMap.enabled = true;
      this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
      if (THREE.sRGBEncoding) this.renderer.outputEncoding = THREE.sRGBEncoding;
      if (THREE.ACESFilmicToneMapping) {
        this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
        this.renderer.toneMappingExposure = 1.1;
      }

      this.container.appendChild(this.renderer.domElement);
    }

    _buildEnvironment() {
      const hemi = new THREE.HemisphereLight(0xfff5e4, 0x15261e, 0.76);
      this.scene.add(hemi);

      const keyLight = new THREE.DirectionalLight(0xfff7ea, 0.96);
      keyLight.position.set(4.5, 13.5, 6.5);
      keyLight.castShadow = true;
      keyLight.shadow.mapSize.width = 1024;
      keyLight.shadow.mapSize.height = 1024;
      keyLight.shadow.camera.near = 2;
      keyLight.shadow.camera.far = 30;
      keyLight.shadow.camera.left = -10;
      keyLight.shadow.camera.right = 10;
      keyLight.shadow.camera.top = 8;
      keyLight.shadow.camera.bottom = -8;
      keyLight.shadow.bias = -0.0008;
      this.scene.add(keyLight);

      const rimLight = new THREE.PointLight(0xffcf87, 0.55, 25);
      rimLight.position.set(-6, 7, -4);
      this.scene.add(rimLight);
    }

    _createWoodTexture() {
      const canvas = document.createElement('canvas');
      canvas.width = 512;
      canvas.height = 512;
      const ctx = canvas.getContext('2d');
      ctx.fillStyle = '#4e2a17';
      ctx.fillRect(0, 0, 512, 512);

      for (let i = 0; i < 160; i++) {
        const y = Math.random() * 512;
        const h = 1 + Math.random() * 6;
        ctx.fillStyle = i % 2 === 0 ? 'rgba(28, 12, 5, 0.28)' : 'rgba(118, 66, 34, 0.2)';
        ctx.fillRect(0, y, 512, h);
      }
      ctx.strokeStyle = 'rgba(24, 10, 4, 0.24)';
      ctx.lineWidth = 1.5;
      for (let i = 0; i < 36; i++) {
        ctx.beginPath();
        const base = (i / 36) * 512;
        ctx.moveTo(0, base);
        for (let x = 0; x <= 512; x += 32) {
          ctx.lineTo(x, base + Math.sin(x * 0.02 + i) * 5);
        }
        ctx.stroke();
      }
      const tex = new THREE.CanvasTexture(canvas);
      tex.wrapS = THREE.RepeatWrapping;
      tex.wrapT = THREE.RepeatWrapping;
      return tex;
    }

    _createFeltTexture() {
      const canvas = document.createElement('canvas');
      canvas.width = 512;
      canvas.height = 512;
      const ctx = canvas.getContext('2d');

      const grad = ctx.createRadialGradient(256, 256, 40, 256, 256, 360);
      grad.addColorStop(0, '#166c48');
      grad.addColorStop(0.7, '#0e5235');
      grad.addColorStop(1, '#083724');
      ctx.fillStyle = grad;
      ctx.fillRect(0, 0, 512, 512);

      for (let i = 0; i < 6000; i++) {
        const x = Math.random() * 512;
        const y = Math.random() * 512;
        ctx.fillStyle = i % 2 === 0 ? 'rgba(255,255,255,0.03)' : 'rgba(0,0,0,0.06)';
        ctx.fillRect(x, y, 2, 2);
      }

      ctx.strokeStyle = 'rgba(234, 179, 8, 0.30)';
      ctx.lineWidth = 4;
      ctx.strokeRect(18, 18, 476, 476);

      return new THREE.CanvasTexture(canvas);
    }

    _createBeveledTileGeo() {
      if (this._tileGeo) return this._tileGeo;
      const w = 0.56;
      const h = 0.78;
      const r = 0.05;
      const shape = new THREE.Shape();
      const hw = w / 2 - r;
      const hh = h / 2 - r;
      shape.moveTo(-hw, -h / 2);
      shape.lineTo(hw, -h / 2);
      shape.quadraticCurveTo(w / 2, -h / 2, w / 2, -hh);
      shape.lineTo(w / 2, hh);
      shape.quadraticCurveTo(w / 2, h / 2, hw, h / 2);
      shape.lineTo(-hw, h / 2);
      shape.quadraticCurveTo(-w / 2, h / 2, -w / 2, hh);
      shape.lineTo(-w / 2, -hh);
      shape.quadraticCurveTo(-w / 2, -h / 2, -hw, -h / 2);

      const geo = new THREE.ExtrudeGeometry(shape, {
        depth: 0.16,
        bevelEnabled: true,
        bevelSegments: 3,
        steps: 1,
        bevelSize: 0.022,
        bevelThickness: 0.022
      });
      geo.center();
      this._tileGeo = geo;
      return geo;
    }

    _getTileFaceTexture(tile, okeyDef) {
      const isOkey = window.OkeyClientRules.isOkey(tile, okeyDef);
      const key = tile.isFakeOkey
        ? 'fake'
        : `${tile.color}_${tile.number}_${isOkey ? 'okey' : 'norm'}`;
      if (this.textureCache.has(key)) return this.textureCache.get(key);

      const c = document.createElement('canvas');
      c.width = 256;
      c.height = 360;
      const ctx = c.getContext('2d');

      const bg = ctx.createLinearGradient(0, 0, 256, 360);
      bg.addColorStop(0, '#fcf8ed');
      bg.addColorStop(1, '#ede3cc');
      ctx.fillStyle = bg;
      ctx.fillRect(0, 0, 256, 360);

      ctx.strokeStyle = isOkey ? '#eab308' : 'rgba(160, 140, 110, 0.35)';
      ctx.lineWidth = isOkey ? 12 : 5;
      ctx.strokeRect(10, 10, 236, 340);

      if (tile.isFakeOkey) {
        ctx.fillStyle = '#0f766e';
        ctx.font = 'bold 54px sans-serif';
        ctx.textAlign = 'center';
        ctx.fillText('★', 128, 128);
        ctx.fillStyle = '#b45309';
        ctx.font = 'bold 34px sans-serif';
        ctx.fillText('SAHTE', 128, 200);
        ctx.fillText('OKEY', 128, 245);
      } else {
        const hex = COLOR_HEX[tile.color] || '#18181b';
        ctx.fillStyle = hex;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.font = '900 134px "Segoe UI", Roboto, sans-serif';
        ctx.fillText(String(tile.number), 128, 138);

        ctx.beginPath();
        ctx.arc(128, 282, 26, 0, Math.PI * 2);
        ctx.fillStyle = isOkey ? '#eab308' : hex;
        ctx.fill();

        ctx.beginPath();
        ctx.arc(128, 282, 16, 0, Math.PI * 2);
        ctx.fillStyle = '#f8f2e4';
        ctx.fill();

        if (isOkey) {
          ctx.fillStyle = '#b45309';
          ctx.font = 'bold 26px sans-serif';
          ctx.fillText('★ OKEY', 128, 48);
        }
      }

      const tex = new THREE.CanvasTexture(c);
      if (THREE.sRGBEncoding) tex.encoding = THREE.sRGBEncoding;
      tex.anisotropy = 4;
      this.textureCache.set(key, tex);
      return tex;
    }

    _createTileMesh(tile, okeyDef, faceUp = true) {
      const group = new THREE.Group();
      const bodyGeo = this._createBeveledTileGeo();
      if (!this._ivoryMat) {
        this._ivoryMat = new THREE.MeshStandardMaterial({
          color: 0xf4ecd8,
          roughness: 0.22,
          metalness: 0.05
        });
      }
      const body = new THREE.Mesh(bodyGeo, this._ivoryMat);
      body.castShadow = true;
      body.receiveShadow = true;
      group.add(body);

      if (faceUp && tile) {
        const faceGeo = new THREE.PlaneGeometry(0.51, 0.73);
        const faceMat = new THREE.MeshStandardMaterial({
          map: this._getTileFaceTexture(tile, okeyDef),
          roughness: 0.2,
          metalness: 0.02
        });
        const face = new THREE.Mesh(faceGeo, faceMat);
        face.position.z = 0.103;
        group.add(face);
      }

      const glowGeo = new THREE.PlaneGeometry(0.61, 0.83);
      const glowMat = new THREE.MeshBasicMaterial({
        color: 0xfacc15,
        transparent: true,
        opacity: 0
      });
      const glow = new THREE.Mesh(glowGeo, glowMat);
      glow.position.z = -0.105;
      group.add(glow);

      group.userData = { tile, body, glowMat };
      return group;
    }

    _buildTableAndRacks() {
      const woodTex = this._createWoodTexture();
      const feltTex = this._createFeltTexture();

      this.woodMat = new THREE.MeshStandardMaterial({
        map: woodTex,
        roughness: 0.34,
        metalness: 0.08
      });
      this.brassMat = new THREE.MeshStandardMaterial({
        color: 0xd4a446,
        roughness: 0.26,
        metalness: 0.75
      });

      const felt = new THREE.Mesh(
        new THREE.BoxGeometry(16.6, 0.24, 11.2),
        new THREE.MeshStandardMaterial({ map: feltTex, roughness: 0.86, metalness: 0.02 })
      );
      felt.position.y = -0.12;
      felt.receiveShadow = true;
      this.scene.add(felt);

      const rimThickness = 0.55;
      const rimHeight = 0.44;
      const rimPositions = [
        [17.7, rimHeight, rimThickness, 0, 0.07, -5.85],
        [17.7, rimHeight, rimThickness, 0, 0.07, 5.85],
        [rimThickness, rimHeight, 11.2, -8.55, 0.07, 0],
        [rimThickness, rimHeight, 11.2, 8.55, 0.07, 0]
      ];
      for (const [w, h, d, x, y, z] of rimPositions) {
        const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), this.woodMat);
        m.position.set(x, y, z);
        m.receiveShadow = true;
        m.castShadow = true;
        this.scene.add(m);
      }

      // Player's 2-tier Sloped Wooden Istaka
      this.myRackGroup = new THREE.Group();
      this.myRackGroup.position.set(RACK_POS.x, RACK_POS.y, RACK_POS.z);
      this.myRackGroup.rotation.x = RACK_ROT_X;
      this.scene.add(this.myRackGroup);

      const rackWidth = 10.3;
      const rackBase = new THREE.Mesh(new THREE.BoxGeometry(rackWidth, 0.16, 1.35), this.woodMat);
      rackBase.position.set(0, -0.08, 0.05);
      rackBase.castShadow = true;
      rackBase.receiveShadow = true;
      this.myRackGroup.add(rackBase);

      const upperStep = new THREE.Mesh(new THREE.BoxGeometry(rackWidth, 0.42, 0.56), this.woodMat);
      upperStep.position.set(0, 0.18, -0.32);
      upperStep.castShadow = true;
      upperStep.receiveShadow = true;
      this.myRackGroup.add(upperStep);

      const lowerLip = new THREE.Mesh(new THREE.BoxGeometry(rackWidth, 0.16, 0.10), this.brassMat);
      lowerLip.position.set(0, 0.06, 0.68);
      this.myRackGroup.add(lowerLip);

      const upperLip = new THREE.Mesh(new THREE.BoxGeometry(rackWidth, 0.14, 0.08), this.brassMat);
      upperLip.position.set(0, 0.42, -0.02);
      this.myRackGroup.add(upperLip);

      this.meldBracketsGroup = new THREE.Group();
      this.myRackGroup.add(this.meldBracketsGroup);

      this.slotHighlightMeshes = [];
      for (let i = 0; i < TOTAL_SLOTS; i++) {
        const pos = this._getSlotLocalPos(i);
        const marker = new THREE.Mesh(
          new THREE.PlaneGeometry(0.58, 0.80),
          new THREE.MeshBasicMaterial({ color: 0x34d399, transparent: true, opacity: 0 })
        );
        marker.position.set(pos.x, pos.y + 0.02, pos.z - 0.10);
        this.myRackGroup.add(marker);
        this.slotHighlightMeshes.push(marker);
      }

      // 3 Opponent Wooden Racks + Turn Beacons
      this.opponentRackConfigs = [
        null,
        { x: 6.75, y: 0.28, z: -0.2, rotY: -Math.PI / 2 },
        { x: 0, y: 0.28, z: -4.55, rotY: Math.PI },
        { x: -6.75, y: 0.28, z: -0.2, rotY: Math.PI / 2 }
      ];
      this.opponentRackGroups = [null, null, null, null];
      this.turnBeacons = [null, null, null, null];

      for (let rel = 0; rel < 4; rel++) {
        const beacon = new THREE.Mesh(
          new THREE.RingGeometry(0.32, 0.46, 24),
          new THREE.MeshBasicMaterial({
            color: 0xfacc15,
            side: THREE.DoubleSide,
            transparent: true,
            opacity: 0
          })
        );
        beacon.rotation.x = -Math.PI / 2;
        if (rel === 0) beacon.position.set(-5.6, 0.03, 4.3);
        if (rel === 1) beacon.position.set(6.75, 0.03, -3.5);
        if (rel === 2) beacon.position.set(-4.5, 0.03, -4.5);
        if (rel === 3) beacon.position.set(-6.75, 0.03, -3.5);
        this.scene.add(beacon);
        this.turnBeacons[rel] = beacon;

        if (rel === 0) continue;
        const cfg = this.opponentRackConfigs[rel];
        const rg = new THREE.Group();
        rg.position.set(cfg.x, cfg.y, cfg.z);
        rg.rotation.y = cfg.rotY;

        const rBar = new THREE.Mesh(new THREE.BoxGeometry(6.8, 0.28, 0.52), this.woodMat);
        rBar.castShadow = true;
        rBar.receiveShadow = true;
        rg.add(rBar);

        const tilesHolder = new THREE.Group();
        rg.add(tilesHolder);
        rg.userData.tilesHolder = tilesHolder;
        this.scene.add(rg);
        this.opponentRackGroups[rel] = rg;
      }

      // 4 Discard Pads at corners
      this.discardPads = [];
      const padPositions = [
        { x: 5.7, z: 3.15 },
        { x: 5.5, z: -3.2 },
        { x: -5.5, z: -3.2 },
        { x: -5.5, z: 2.85 }
      ];
      for (let i = 0; i < 4; i++) {
        const padGroup = new THREE.Group();
        padGroup.position.set(padPositions[i].x, 0.02, padPositions[i].z);

        const ring = new THREE.Mesh(
          new THREE.PlaneGeometry(1.02, 1.22),
          new THREE.MeshBasicMaterial({
            color: i === 0 ? 0xf59e0b : 0xd4a446,
            transparent: true,
            opacity: i === 0 ? 0.18 : 0.10,
            side: THREE.DoubleSide
          })
        );
        ring.rotation.x = -Math.PI / 2;
        padGroup.add(ring);

        const pileHolder = new THREE.Group();
        padGroup.add(pileHolder);
        padGroup.userData = { ring, pileHolder, relIdx: i };
        this.scene.add(padGroup);
        this.discardPads.push(padGroup);
      }
    }

    _buildCenterProps() {
      this.deckGroup = new THREE.Group();
      this.deckGroup.position.set(-0.7, 0.02, -0.5);
      this.scene.add(this.deckGroup);

      this.deckHitBox = new THREE.Mesh(
        new THREE.BoxGeometry(0.95, 0.95, 1.15),
        new THREE.MeshBasicMaterial({ visible: false })
      );
      this.deckHitBox.position.y = 0.45;
      this.deckHitBox.userData.interact = 'draw_deck';
      this.deckGroup.add(this.deckHitBox);

      this.deckVisual = new THREE.Group();
      this.deckGroup.add(this.deckVisual);

      this.gostergeHolder = new THREE.Group();
      this.gostergeHolder.position.set(0.55, 0.12, -0.5);
      this.scene.add(this.gostergeHolder);

      // Classic Okey Finish Pad (drag 15th tile here to finish!)
      this.finishPad = new THREE.Mesh(
        new THREE.RingGeometry(0.46, 0.62, 28),
        new THREE.MeshBasicMaterial({
          color: 0xfacc15,
          transparent: true,
          opacity: 0,
          side: THREE.DoubleSide
        })
      );
      this.finishPad.rotation.x = -Math.PI / 2;
      this.finishPad.position.set(1.85, 0.03, -0.5);
      this.scene.add(this.finishPad);

      this.potChipGroup = new THREE.Group();
      this.potChipGroup.position.set(-2.1, 0.02, -0.5);
      this.scene.add(this.potChipGroup);
      this._buildChipStack(this.potChipGroup, 10);

      this.tableMeldsGroup = new THREE.Group();
      this.tableMeldsGroup.position.set(0, 0.03, 0.95);
      this.scene.add(this.tableMeldsGroup);
    }

    _buildChipStack(group, count) {
      while (group.children.length > 0) group.remove(group.children[0]);
      const chipGeo = new THREE.CylinderGeometry(0.24, 0.24, 0.055, 20);
      const colors = [0xdc2626, 0x2563eb, 0xf59e0b, 0x10b981];
      for (let i = 0; i < count; i++) {
        const mat = new THREE.MeshStandardMaterial({
          color: colors[i % colors.length],
          roughness: 0.34,
          metalness: 0.28
        });
        const chip = new THREE.Mesh(chipGeo, mat);
        chip.position.set((Math.floor(i / 6) - 0.5) * 0.52, 0.03 + (i % 6) * 0.058, 0);
        chip.castShadow = true;
        group.add(chip);
      }
    }

    _getSlotLocalPos(slotIndex) {
      const row = Math.floor(slotIndex / SLOT_COLS);
      const col = slotIndex % SLOT_COLS;
      const x = (col - (SLOT_COLS - 1) / 2) * SLOT_DX;
      const y = row === 0 ? 0.72 : 0.35;
      const z = row === 0 ? -0.22 : 0.34;
      return new THREE.Vector3(x, y, z);
    }

    setCameraMode(mode) {
      this.cameraMode = mode === 'top' ? 'top' : '3d';
      if (this.cameraMode === 'top') {
        this.camDesiredPos.set(0, 14.4, 4.3);
        this.camTarget.set(0, 0.2, 0.7);
      } else {
        this.camDesiredPos.set(0, 10.6, 8.8);
        this.camTarget.set(0, 0.35, 1.35);
      }
    }

    syncRoomState(state) {
      const prevPositions = this._captureTileLocalPositions();
      this.roomState = state;
      const mySeatIdx = state.mySeat >= 0 ? state.mySeat : 0;
      const mySeat = state.seats[mySeatIdx];
      const serverHand = (mySeat && mySeat.hand) || [];

      const serverById = new Map(serverHand.map((t) => [t.id, t]));
      const presentIds = new Set();

      for (let i = 0; i < TOTAL_SLOTS; i++) {
        if (this.slots[i] && serverById.has(this.slots[i].id)) {
          this.slots[i] = serverById.get(this.slots[i].id);
          presentIds.add(this.slots[i].id);
        } else {
          this.slots[i] = null;
        }
      }

      if (this.selectedSlot >= 0 && !this.slots[this.selectedSlot]) {
        this.selectedSlot = -1;
      }

      const newlyAdded = [];
      for (const t of serverHand) {
        if (!presentIds.has(t.id)) {
          let freeIdx = -1;
          for (let i = 15; i < TOTAL_SLOTS; i++) {
            if (!this.slots[i]) {
              freeIdx = i;
              break;
            }
          }
          if (freeIdx === -1) freeIdx = this.slots.findIndex((s) => s === null);
          if (freeIdx !== -1) {
            this.slots[freeIdx] = t;
            newlyAdded.push({ slot: freeIdx, tile: t });
          }
        }
      }

      this._triggerEventFlight(state, mySeatIdx, prevPositions);
      this._rebuildPlayerTiles(state.okeyDef, newlyAdded, prevPositions);
      this._rebuildOpponents(state, mySeatIdx);
      this._rebuildDiscards(state, mySeatIdx);
      this._rebuildDeckAndGosterge(state);
      this._rebuildTableMelds101(state);
      this._updateTurnBeacons(state, mySeatIdx);
      this._refreshMeldBrackets();

      if (this.cb.onSlotsChanged) this.cb.onSlotsChanged(this.slots);
    }

    applyCustomSlots(newSlots) {
      const prevPositions = this._captureTileLocalPositions();
      this.slots = newSlots.slice(0, TOTAL_SLOTS);
      while (this.slots.length < TOTAL_SLOTS) this.slots.push(null);
      this.selectedSlot = -1;
      this._rebuildPlayerTiles(
        this.roomState ? this.roomState.okeyDef : null,
        [],
        prevPositions
      );
      this._refreshMeldBrackets();
      if (this.cb.onSlotsChanged) this.cb.onSlotsChanged(this.slots);
    }

    getSlots() {
      return this.slots;
    }

    triggerWinCelebration() {
      const colors = [0xfacc15, 0x10b981, 0xef4444, 0x3b82f6];
      const geo = new THREE.CylinderGeometry(0.14, 0.14, 0.04, 12);
      for (let i = 0; i < 42; i++) {
        const mat = new THREE.MeshStandardMaterial({
          color: colors[i % colors.length],
          roughness: 0.25,
          metalness: 0.65
        });
        const p = new THREE.Mesh(geo, mat);
        p.position.set((Math.random() - 0.5) * 4, 0.8 + Math.random() * 1.5, (Math.random() - 0.5) * 3);
        const vx = (Math.random() - 0.5) * 7;
        const vy = 5 + Math.random() * 5;
        const vz = (Math.random() - 0.5) * 6;
        this.scene.add(p);
        this.confetti.push({ mesh: p, vx, vy, vz, life: 0 });
      }
    }

    _captureTileLocalPositions() {
      const map = new Map();
      for (let i = 0; i < TOTAL_SLOTS; i++) {
        const m = this.slotMeshes[i];
        const t = this.slots[i];
        if (m && t) {
          map.set(t.id, m.position.clone());
        }
      }
      return map;
    }

    _triggerEventFlight(state, mySeatIdx, prevPositions) {
      const ev = state.lastEvent;
      if (!ev || !ev.ts || ev.ts === this.lastEventTs) return;
      this.lastEventTs = ev.ts;

      if (ev.type === 'discard' && ev.tile) {
        const rel = (ev.seatIndex - mySeatIdx + 4) % 4;
        const padPos = this.discardPads[rel].position.clone();
        padPos.y = 0.25;

        let fromWorld = new THREE.Vector3(0, 1.4, -3);
        if (rel === 0) {
          const local = prevPositions.get(ev.tile.id) || new THREE.Vector3(0, 0.5, 0);
          fromWorld = this.myRackGroup.localToWorld(local.clone());
        } else if (this.opponentRackGroups[rel]) {
          fromWorld = this.opponentRackGroups[rel].position.clone();
          fromWorld.y = 0.8;
        }

        const flyMesh = this._createTileMesh(ev.tile, state.okeyDef, true);
        flyMesh.position.copy(fromWorld);
        flyMesh.rotation.set(0, 0, 0);
        this.scene.add(flyMesh);
        this.flyingEffects.push({
          mesh: flyMesh,
          fromPos: fromWorld,
          toPos: padPos,
          fromRotX: 0,
          toRotX: -Math.PI / 2,
          progress: 0,
          speed: 3.6
        });
      } else if (ev.type === 'draw_deck' && ev.seatIndex !== mySeatIdx) {
        const rel = (ev.seatIndex - mySeatIdx + 4) % 4;
        if (this.opponentRackGroups[rel]) {
          const fromWorld = this.deckGroup.position.clone();
          fromWorld.y = 0.8;
          const toWorld = this.opponentRackGroups[rel].position.clone();
          toWorld.y = 0.7;
          const flyMesh = this._createTileMesh(null, null, false);
          flyMesh.position.copy(fromWorld);
          this.scene.add(flyMesh);
          this.flyingEffects.push({
            mesh: flyMesh,
            fromPos: fromWorld,
            toPos: toWorld,
            fromRotX: -Math.PI / 2,
            toRotX: 0,
            progress: 0,
            speed: 3.8
          });
        }
      }
    }

    _rebuildPlayerTiles(okeyDef, newlyAdded, prevPositions) {
      const newSourceMap = new Map();
      const ev = this.roomState && this.roomState.lastEvent;
      for (const item of newlyAdded) {
        if (ev && ev.type === 'draw_discard') {
          const worldLeft = this.discardPads[3].position.clone();
          worldLeft.y = 0.4;
          newSourceMap.set(item.tile.id, this.myRackGroup.worldToLocal(worldLeft));
        } else {
          newSourceMap.set(item.tile.id, new THREE.Vector3(-0.7, 1.8, -4.6));
        }
      }

      for (let i = 0; i < TOTAL_SLOTS; i++) {
        if (this.slotMeshes[i]) {
          this.myRackGroup.remove(this.slotMeshes[i]);
          this.slotMeshes[i] = null;
        }
        const tile = this.slots[i];
        if (!tile) continue;

        const mesh = this._createTileMesh(tile, okeyDef, true);
        const targetPos = this._getSlotLocalPos(i);
        mesh.userData.slotIndex = i;
        mesh.userData.interact = 'my_tile';
        this.myRackGroup.add(mesh);
        this.slotMeshes[i] = mesh;

        if (newSourceMap.has(tile.id)) {
          const startPos = newSourceMap.get(tile.id);
          mesh.position.copy(startPos);
          mesh.rotation.y = Math.PI;
          this.animations.push({
            mesh,
            fromPos: startPos.clone(),
            toPos: targetPos,
            fromRotY: Math.PI,
            toRotY: 0,
            arcHeight: 0.65,
            progress: 0,
            speed: 3.2
          });
        } else if (prevPositions && prevPositions.has(tile.id)) {
          const oldPos = prevPositions.get(tile.id);
          if (oldPos.distanceTo(targetPos) > 0.03) {
            mesh.position.copy(oldPos);
            this.animations.push({
              mesh,
              fromPos: oldPos.clone(),
              toPos: targetPos,
              fromRotY: 0,
              toRotY: 0,
              arcHeight: 0.22,
              progress: 0,
              speed: 5.5
            });
          } else {
            mesh.position.copy(targetPos);
          }
        } else {
          mesh.position.copy(targetPos);
        }
      }
      this._refreshSelectedVisual();
    }

    _refreshMeldBrackets() {
      while (this.meldBracketsGroup.children.length > 0) {
        this.meldBracketsGroup.remove(this.meldBracketsGroup.children[0]);
      }
      if (!this.roomState || this.roomState.status !== 'playing') return;
      const allowWrap = this.roomState.mode === 'classic';
      const analysis = window.OkeyClientRules.analyzeIstakaMelds(
        this.slots,
        this.roomState.okeyDef,
        allowWrap
      );
      for (const r of analysis.validRanges) {
        const p1 = this._getSlotLocalPos(r.startSlot);
        const p2 = this._getSlotLocalPos(r.endSlot);
        const width = Math.max(0.5, p2.x - p1.x + 0.56);
        const bar = new THREE.Mesh(
          new THREE.PlaneGeometry(width, 0.07),
          new THREE.MeshBasicMaterial({
            color: r.kind === 'pair' ? 0xfacc15 : 0x34d399,
            transparent: true,
            opacity: 0.85
          })
        );
        bar.position.set((p1.x + p2.x) / 2, p1.y - 0.37, p1.z + 0.13);
        this.meldBracketsGroup.add(bar);
      }
    }

    _rebuildOpponents(state, mySeatIdx) {
      const revealed = state.status === 'finished';
      for (let rel = 1; rel <= 3; rel++) {
        const absIdx = (mySeatIdx + rel) % 4;
        const seat = state.seats[absIdx];
        const rg = this.opponentRackGroups[rel];
        if (!rg) continue;
        const holder = rg.userData.tilesHolder;
        while (holder.children.length > 0) holder.remove(holder.children[0]);
        if (!seat || state.status === 'waiting') continue;

        if (revealed && Array.isArray(seat.hand) && seat.hand.length > 0) {
          const count = seat.hand.length;
          const spacing = count > 15 ? 0.30 : 0.42;
          const tileScale = count > 15 ? 0.56 : 0.72;
          seat.hand.forEach((tile, i) => {
            const m = this._createTileMesh(tile, state.okeyDef, true);
            m.scale.setScalar(tileScale);
            m.position.set((i - (count - 1) / 2) * spacing, 0.38, 0);
            holder.add(m);
          });
        } else {
          const count = Math.min(seat.tileCount || 0, 22);
          const spacing = count > 15 ? 0.30 : 0.42;
          const tileScale = count > 15 ? 0.56 : 0.72;
          for (let i = 0; i < count; i++) {
            const m = this._createTileMesh(null, null, false);
            m.scale.setScalar(tileScale);
            m.position.set((i - (count - 1) / 2) * spacing, 0.34, 0);
            holder.add(m);
          }
        }
      }
    }

    _rebuildDiscards(state, mySeatIdx) {
      for (let rel = 0; rel < 4; rel++) {
        const absIdx = (mySeatIdx + rel) % 4;
        const seat = state.seats[absIdx];
        const pad = this.discardPads[rel];
        const holder = pad.userData.pileHolder;
        while (holder.children.length > 0) holder.remove(holder.children[0]);

        const canTakeLeft =
          rel === 3 &&
          state.status === 'playing' &&
          state.turnSeat === mySeatIdx &&
          state.turnPhase === 'draw' &&
          seat &&
          seat.discards &&
          seat.discards.length > 0 &&
          (state.mode !== 'okey101' || (state.seats[mySeatIdx] && state.seats[mySeatIdx].opened));

        pad.userData.ring.material.color.setHex(
          canTakeLeft ? 0x34d399 : rel === 0 ? 0xf59e0b : 0xd4a446
        );
        pad.userData.ring.material.opacity = canTakeLeft ? 0.5 : rel === 0 ? 0.2 : 0.1;

        if (!seat || !seat.discards || seat.discards.length === 0) continue;
        const visibleCount = Math.min(seat.discards.length, 3);
        const start = seat.discards.length - visibleCount;
        for (let i = start; i < seat.discards.length; i++) {
          const tile = seat.discards[i];
          const isTop = i === seat.discards.length - 1;
          const m = this._createTileMesh(tile, state.okeyDef, true);
          m.scale.setScalar(0.95);
          m.rotation.x = -Math.PI / 2;
          m.rotation.z = ((i % 3) - 1) * 0.05;
          m.position.set((i - start) * 0.04, 0.12 + (i - start) * 0.18, (i - start) * 0.03);
          if (isTop && canTakeLeft) {
            m.userData.interact = 'draw_discard';
            m.userData.body.material = m.userData.body.material.clone();
            m.userData.body.material.emissive = new THREE.Color(0x065f46);
            m.userData.body.material.emissiveIntensity = 0.35;
          }
          holder.add(m);
        }
      }
    }

    _rebuildDeckAndGosterge(state) {
      while (this.deckVisual.children.length > 0) {
        this.deckVisual.remove(this.deckVisual.children[0]);
      }
      while (this.gostergeHolder.children.length > 0) {
        this.gostergeHolder.remove(this.gostergeHolder.children[0]);
      }
      if (state.status === 'waiting') return;

      const layers = Math.max(1, Math.min(8, Math.ceil((state.deckCount || 0) / 7)));
      for (let i = 0; i < layers; i++) {
        const m = this._createTileMesh(null, null, false);
        m.rotation.x = -Math.PI / 2;
        m.position.set(0, 0.11 + i * 0.18, 0);
        this.deckVisual.add(m);
      }

      if (state.gosterge) {
        const gMesh = this._createTileMesh(state.gosterge, state.okeyDef, true);
        gMesh.rotation.x = -Math.PI / 2;
        gMesh.position.set(0, 0.02, 0);
        this.gostergeHolder.add(gMesh);
      }
    }

    _rebuildTableMelds101(state) {
      while (this.tableMeldsGroup.children.length > 0) {
        this.tableMeldsGroup.remove(this.tableMeldsGroup.children[0]);
      }
      if (!state.tableMelds || state.tableMelds.length === 0) return;

      const selTile = this.selectedSlot >= 0 ? this.slots[this.selectedSlot] : null;
      const mySeat = state.mySeat >= 0 ? state.seats[state.mySeat] : null;
      const canLayoff = Boolean(
        state.mode === 'okey101' &&
          state.status === 'playing' &&
          state.turnSeat === state.mySeat &&
          state.turnPhase === 'discard' &&
          mySeat &&
          mySeat.opened &&
          selTile
      );

      const maxPerRow = 4;
      let cursorX = -5.2;
      let cursorZ = -0.2;
      let colCount = 0;

      for (const meld of state.tableMelds) {
        const meldGroup = new THREE.Group();
        const tileW = 0.35;
        const isPlayable =
          canLayoff && window.OkeyClientRules.canLayoffTile(meld, selTile, state.okeyDef);

        meld.tiles.forEach((tile, idx) => {
          const tm = this._createTileMesh(tile, state.okeyDef, true);
          tm.scale.setScalar(0.60);
          tm.rotation.x = -Math.PI / 2;
          tm.position.set(idx * tileW, 0.08, 0);
          tm.userData.interact = 'table_meld';
          tm.userData.meldId = meld.id;
          if (isPlayable) {
            tm.userData.body.material = tm.userData.body.material.clone();
            tm.userData.body.material.emissive = new THREE.Color(0x059669);
            tm.userData.body.material.emissiveIntensity = 0.45;
          }
          meldGroup.add(tm);
        });

        const width = meld.tiles.length * tileW + 0.35;
        if (cursorX + width > 5.4 || colCount >= maxPerRow) {
          cursorX = -5.2;
          cursorZ += 0.65;
          colCount = 0;
        }
        meldGroup.position.set(cursorX, 0, cursorZ);
        this.tableMeldsGroup.add(meldGroup);
        cursorX += width;
        colCount++;
      }
    }

    _updateTurnBeacons(state, mySeatIdx) {
      for (let rel = 0; rel < 4; rel++) {
        const abs = (mySeatIdx + rel) % 4;
        const active = state.status === 'playing' && state.turnSeat === abs;
        this.turnBeacons[rel].material.opacity = active ? 0.85 : 0;
      }

      const showClassicFinish =
        state.mode === 'classic' &&
        state.status === 'playing' &&
        state.turnSeat === mySeatIdx &&
        state.turnPhase === 'discard';
      this.finishPad.material.opacity = showClassicFinish ? 0.55 : 0;
    }

    _refreshSelectedVisual() {
      for (let i = 0; i < TOTAL_SLOTS; i++) {
        const m = this.slotMeshes[i];
        if (!m) continue;
        const isSel = i === this.selectedSlot;
        const base = this._getSlotLocalPos(i);
        if (!this.dragState || this.dragState.slot !== i) {
          m.position.y = base.y + (isSel ? 0.16 : 0);
        }
        m.userData.glowMat.opacity = isSel ? 0.72 : 0;
      }
      if (this.roomState && this.roomState.mode === 'okey101') {
        this._rebuildTableMelds101(this.roomState);
      }
    }

    _updatePointer(e) {
      const rect = this.renderer.domElement.getBoundingClientRect();
      const clientX = e.touches ? e.touches[0].clientX : e.clientX;
      const clientY = e.touches ? e.touches[0].clientY : e.clientY;
      this.pointer.x = ((clientX - rect.left) / rect.width) * 2 - 1;
      this.pointer.y = -((clientY - rect.top) / rect.height) * 2 + 1;
      return { clientX, clientY };
    }

    // Dynamic Okey Plus style push-shift when dropping onto occupied rack slot
    _placeTileWithPushShift(fromSlot, toSlot) {
      const moving = this.slots[fromSlot];
      if (!moving) return;

      if (!this.slots[toSlot]) {
        this.slots[toSlot] = moving;
        this.slots[fromSlot] = null;
        return;
      }

      const rowStart = Math.floor(toSlot / SLOT_COLS) * SLOT_COLS;
      const rowEnd = rowStart + SLOT_COLS - 1;

      // Try shifting right on same row
      let emptyRight = -1;
      for (let i = toSlot + 1; i <= rowEnd; i++) {
        if (!this.slots[i] || i === fromSlot) {
          emptyRight = i;
          break;
        }
      }
      if (emptyRight !== -1) {
        this.slots[fromSlot] = null;
        for (let i = emptyRight; i > toSlot; i--) {
          this.slots[i] = this.slots[i - 1];
        }
        this.slots[toSlot] = moving;
        return;
      }

      // Try shifting left on same row
      let emptyLeft = -1;
      for (let i = toSlot - 1; i >= rowStart; i--) {
        if (!this.slots[i] || i === fromSlot) {
          emptyLeft = i;
          break;
        }
      }
      if (emptyLeft !== -1) {
        this.slots[fromSlot] = null;
        for (let i = emptyLeft; i < toSlot; i++) {
          this.slots[i] = this.slots[i + 1];
        }
        this.slots[toSlot] = moving;
        return;
      }

      // Fallback swap if row completely full
      const temp = this.slots[toSlot];
      this.slots[toSlot] = moving;
      this.slots[fromSlot] = temp;
    }

    _bindEvents() {
      const dom = this.renderer.domElement;

      const onDown = (e) => {
        if (!this.roomState || this.roomState.status !== 'playing') return;
        const pt = this._updatePointer(e);
        this.raycaster.setFromCamera(this.pointer, this.camera);

        const targets = [];
        this.slotMeshes.forEach((m) => m && targets.push(m));
        targets.push(this.deckHitBox);
        this.discardPads[3].userData.pileHolder.children.forEach((m) => targets.push(m));
        this.tableMeldsGroup.children.forEach((grp) => grp.children.forEach((m) => targets.push(m)));

        const hits = this.raycaster.intersectObjects(targets, true);
        if (hits.length === 0) {
          this.selectedSlot = -1;
          this._refreshSelectedVisual();
          if (this.cb.onSelectionChanged) this.cb.onSelectionChanged(null);
          return;
        }

        let obj = hits[0].object;
        while (obj && !obj.userData.interact) obj = obj.parent;
        if (!obj) return;

        const kind = obj.userData.interact;
        if (kind === 'draw_deck') {
          if (this.cb.onDraw) this.cb.onDraw('deck');
          return;
        }
        if (kind === 'draw_discard') {
          if (this.cb.onDraw) this.cb.onDraw('discard');
          return;
        }
        if (kind === 'table_meld') {
          if (this.selectedSlot >= 0 && this.slots[this.selectedSlot]) {
            if (this.cb.onLayoff) {
              this.cb.onLayoff(obj.userData.meldId, this.slots[this.selectedSlot].id);
            }
          }
          return;
        }
        if (kind === 'my_tile') {
          const slotIdx = obj.userData.slotIndex;
          this.dragState = {
            slot: slotIdx,
            mesh: obj,
            startX: pt.clientX,
            startY: pt.clientY,
            moved: false
          };
          if (window.SoundFX) window.SoundFX.playTileClack(1.1);
        }
      };

      const onMove = (e) => {
        if (!this.dragState) return;
        const pt = this._updatePointer(e);
        const dist = Math.hypot(pt.clientX - this.dragState.startX, pt.clientY - this.dragState.startY);
        if (dist > 8) this.dragState.moved = true;
        if (!this.dragState.moved) return;

        e.preventDefault();
        this.raycaster.setFromCamera(this.pointer, this.camera);

        // Intersect flat table plane when dragging high onto the felt, tilted rack plane over the rack
        const flatHit = new THREE.Vector3();
        const rackHit = new THREE.Vector3();
        const hasFlat = this.raycaster.ray.intersectPlane(this.tableFlatPlane, flatHit);
        const hasRack = this.raycaster.ray.intersectPlane(this.dragPlane, rackHit);

        if (hasFlat && flatHit.z < 2.8) {
          const localHit = this.myRackGroup.worldToLocal(flatHit.clone());
          this.dragState.mesh.position.set(localHit.x, localHit.y + 0.3, localHit.z);
          this.dragState.worldHit = flatHit;
          this.slotHighlightMeshes.forEach((m) => (m.material.opacity = 0));
        } else if (hasRack) {
          const localHit = this.myRackGroup.worldToLocal(rackHit.clone());
          this.dragState.mesh.position.set(localHit.x, localHit.y + 0.32, localHit.z);
          this.dragState.worldHit = rackHit;

          const targetSlot = this._findNearestSlot(localHit);
          this.slotHighlightMeshes.forEach((m, idx) => {
            m.material.opacity = idx === targetSlot ? 0.38 : 0;
          });
        }
      };

      const onUp = () => {
        if (!this.dragState) return;
        const ds = this.dragState;
        this.dragState = null;
        this.slotHighlightMeshes.forEach((m) => (m.material.opacity = 0));

        if (!ds.moved) {
          const now = Date.now();
          if (this.lastTapInfo.slot === ds.slot && now - this.lastTapInfo.time < 340) {
            this.lastTapInfo = { slot: -1, time: 0 };
            if (this.cb.onQuickDiscard && this.slots[ds.slot]) {
              this.cb.onQuickDiscard(this.slots[ds.slot], false);
              return;
            }
          }
          this.lastTapInfo = { slot: ds.slot, time: now };
          this.selectedSlot = this.selectedSlot === ds.slot ? -1 : ds.slot;
          this._refreshSelectedVisual();
          if (this.cb.onSelectionChanged) {
            this.cb.onSelectionChanged(
              this.selectedSlot >= 0 ? this.slots[this.selectedSlot] : null
            );
          }
          return;
        }

        if (ds.worldHit) {
          // Check bottom-right discard zone
          const dPad = this.discardPads[0].position;
          if (Math.hypot(ds.worldHit.x - dPad.x, ds.worldHit.z - dPad.z) < 1.55) {
            if (this.cb.onQuickDiscard && this.slots[ds.slot]) {
              this.cb.onQuickDiscard(this.slots[ds.slot], false);
              return;
            }
          }
          // Check Classic Okey center finish pad
          if (
            this.roomState &&
            this.roomState.mode === 'classic' &&
            Math.hypot(ds.worldHit.x - this.finishPad.position.x, ds.worldHit.z - this.finishPad.position.z) < 1.15
          ) {
            if (this.cb.onQuickDiscard && this.slots[ds.slot]) {
              this.cb.onQuickDiscard(this.slots[ds.slot], true);
              return;
            }
          }
        }

        const targetSlot = this._findNearestSlot(ds.mesh.position);
        if (targetSlot !== -1 && targetSlot !== ds.slot) {
          const prevPositions = this._captureTileLocalPositions();
          this._placeTileWithPushShift(ds.slot, targetSlot);
          if (window.SoundFX) window.SoundFX.playTileClack(0.95);
          this.selectedSlot = targetSlot;
          this._rebuildPlayerTiles(
            this.roomState ? this.roomState.okeyDef : null,
            [],
            prevPositions
          );
          this._refreshMeldBrackets();
          if (this.cb.onSlotsChanged) this.cb.onSlotsChanged(this.slots);
        } else {
          ds.mesh.position.copy(this._getSlotLocalPos(ds.slot));
          this._refreshSelectedVisual();
        }
      };

      dom.addEventListener('pointerdown', onDown);
      window.addEventListener('pointermove', onMove, { passive: false });
      window.addEventListener('pointerup', onUp);

      this._resizeHandler = () => {
        const w = this.container.clientWidth || window.innerWidth;
        const h = this.container.clientHeight || window.innerHeight;
        this.camera.aspect = w / h;
        this.camera.updateProjectionMatrix();
        this.renderer.setSize(w, h);
      };
      window.addEventListener('resize', this._resizeHandler);
    }

    _findNearestSlot(localPos) {
      let best = -1;
      let bestDist = Infinity;
      for (let i = 0; i < TOTAL_SLOTS; i++) {
        const sp = this._getSlotLocalPos(i);
        const d = Math.hypot(localPos.x - sp.x, (localPos.z - sp.z) * 1.4);
        if (d < bestDist) {
          bestDist = d;
          best = i;
        }
      }
      return bestDist < 1.3 ? best : -1;
    }

    _animate() {
      requestAnimationFrame(() => this._animate());

      this.camera.position.lerp(this.camDesiredPos, 0.08);
      this.camera.lookAt(this.camTarget);

      const pulse = 0.65 + 0.25 * Math.sin(Date.now() * 0.006);
      for (const b of this.turnBeacons) {
        if (b && b.material.opacity > 0.05) {
          b.material.opacity = pulse;
        }
      }
      if (this.finishPad && this.finishPad.material.opacity > 0.05) {
        this.finishPad.material.opacity = 0.35 + 0.3 * Math.sin(Date.now() * 0.007);
      }

      // Rack tile animations (draw + smooth slide)
      for (let i = this.animations.length - 1; i >= 0; i--) {
        const a = this.animations[i];
        a.progress = Math.min(1, a.progress + 0.016 * a.speed);
        const t = 1 - Math.pow(1 - a.progress, 3);
        a.mesh.position.lerpVectors(a.fromPos, a.toPos, t);
        a.mesh.position.y += Math.sin(t * Math.PI) * (a.arcHeight || 0.4);
        a.mesh.rotation.y = a.fromRotY + (a.toRotY - a.fromRotY) * t;
        if (a.progress >= 1) {
          a.mesh.position.copy(a.toPos);
          a.mesh.rotation.y = a.toRotY;
          this.animations.splice(i, 1);
        }
      }

      // World-space flying tile arcs (discard & opponent draws)
      for (let i = this.flyingEffects.length - 1; i >= 0; i--) {
        const f = this.flyingEffects[i];
        f.progress = Math.min(1, f.progress + 0.016 * f.speed);
        const t = 1 - Math.pow(1 - f.progress, 2.5);
        f.mesh.position.lerpVectors(f.fromPos, f.toPos, t);
        f.mesh.position.y += Math.sin(t * Math.PI) * 1.1;
        f.mesh.rotation.x = f.fromRotX + (f.toRotX - f.fromRotX) * t;
        if (f.progress >= 1) {
          this.scene.remove(f.mesh);
          this.flyingEffects.splice(i, 1);
        }
      }

      // Confetti / victory gold chip burst
      for (let i = this.confetti.length - 1; i >= 0; i--) {
        const c = this.confetti[i];
        c.life += 0.016;
        c.vy -= 12 * 0.016;
        c.mesh.position.x += c.vx * 0.016;
        c.mesh.position.y += c.vy * 0.016;
        c.mesh.position.z += c.vz * 0.016;
        c.mesh.rotation.x += 0.14;
        c.mesh.rotation.z += 0.12;
        if (c.mesh.position.y < 0.05) {
          c.mesh.position.y = 0.05;
          c.vy *= -0.35;
          c.vx *= 0.7;
          c.vz *= 0.7;
        }
        if (c.life > 3.2) {
          this.scene.remove(c.mesh);
          this.confetti.splice(i, 1);
        }
      }

      this.renderer.render(this.scene, this.camera);
    }
  }

  window.OkeyScene3D = OkeyScene3D;
})();
