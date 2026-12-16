(function () {
  let ctx = null;
  let muted = false;

  function ensureCtx() {
    if (muted) return null;
    if (!ctx) {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (AC) ctx = new AC();
    }
    if (ctx && ctx.state === 'suspended') {
      ctx.resume().catch(() => {});
    }
    return ctx;
  }

  function vibrate(ms) {
    try {
      if (window.AndroidBridge && typeof window.AndroidBridge.vibrate === 'function') {
        window.AndroidBridge.vibrate(ms);
      } else if (navigator.vibrate) {
        navigator.vibrate(ms);
      }
    } catch (_) {}
  }

  function playTileClack(pitch = 1.0) {
    const ac = ensureCtx();
    if (!ac) return;
    const now = ac.currentTime;

    // Crisp melamine click
    const osc = ac.createOscillator();
    const gain = ac.createGain();
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(1100 * pitch, now);
    osc.frequency.exponentialRampToValueAtTime(240 * pitch, now + 0.045);

    gain.gain.setValueAtTime(0.22, now);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.055);
    osc.connect(gain);
    gain.connect(ac.destination);
    osc.start(now);
    osc.stop(now + 0.06);

    // Subtle wood resonance
    const wood = ac.createOscillator();
    const wGain = ac.createGain();
    wood.type = 'sine';
    wood.frequency.setValueAtTime(190 * pitch, now);
    wood.frequency.exponentialRampToValueAtTime(95, now + 0.06);
    wGain.gain.setValueAtTime(0.14, now);
    wGain.gain.exponentialRampToValueAtTime(0.001, now + 0.065);
    wood.connect(wGain);
    wGain.connect(ac.destination);
    wood.start(now);
    wood.stop(now + 0.07);
  }

  function playDiscard() {
    playTileClack(0.92);
    setTimeout(() => playTileClack(1.15), 55);
    vibrate(18);
  }

  function playDraw() {
    playTileClack(1.22);
    vibrate(12);
  }

  function playChip() {
    const ac = ensureCtx();
    if (!ac) return;
    const now = ac.currentTime;
    [2600, 3400].forEach((freq, idx) => {
      const osc = ac.createOscillator();
      const gain = ac.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(freq, now + idx * 0.03);
      gain.gain.setValueAtTime(0.08, now + idx * 0.03);
      gain.gain.exponentialRampToValueAtTime(0.001, now + idx * 0.03 + 0.08);
      osc.connect(gain);
      gain.connect(ac.destination);
      osc.start(now + idx * 0.03);
      osc.stop(now + idx * 0.03 + 0.09);
    });
  }

  function playTurnChime() {
    const ac = ensureCtx();
    if (!ac) return;
    const now = ac.currentTime;
    const osc = ac.createOscillator();
    const gain = ac.createGain();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(660, now);
    osc.frequency.setValueAtTime(880, now + 0.09);
    gain.gain.setValueAtTime(0.08, now);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.25);
    osc.connect(gain);
    gain.connect(ac.destination);
    osc.start(now);
    osc.stop(now + 0.26);
    vibrate(25);
  }

  function playWinFanfare() {
    const ac = ensureCtx();
    if (!ac) return;
    const now = ac.currentTime;
    [523.25, 659.25, 783.99, 1046.5].forEach((freq, i) => {
      const osc = ac.createOscillator();
      const gain = ac.createGain();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(freq, now + i * 0.09);
      gain.gain.setValueAtTime(0.14, now + i * 0.09);
      gain.gain.exponentialRampToValueAtTime(0.001, now + i * 0.09 + 0.35);
      osc.connect(gain);
      gain.connect(ac.destination);
      osc.start(now + i * 0.09);
      osc.stop(now + i * 0.09 + 0.36);
    });
    vibrate(80);
  }

  function setMuted(val) {
    muted = Boolean(val);
  }

  function isMuted() {
    return muted;
  }

  window.SoundFX = {
    playTileClack,
    playDiscard,
    playDraw,
    playChip,
    playTurnChime,
    playWinFanfare,
    vibrate,
    setMuted,
    isMuted
  };
})();
