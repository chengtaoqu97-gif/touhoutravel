/* Galgame Dual-Portrait Dialogue & Spellcard Full-Body Cut-in Controller (v0.20.0) */
(() => {
  const EXPR_LABELS = {
    normal: '平常', talk: '说话', blush: '脸红',
    angry: '生气', sad: '悲伤', speechless: '无语', smile: '笑'
  };
  const CHAR_META = {
    marisa: { name: '雾雨魔理莎', accent: '#ffd86b', glow: 'rgba(255, 216, 107, 0.55)' },
    cirno:  { name: '琪露诺',     accent: '#7ce2ff', glow: 'rgba(124, 226, 255, 0.55)' },
    rumia:  { name: '露米娅',     accent: '#f06c9b', glow: 'rgba(240, 108, 155, 0.55)' },
    aya:    { name: '射命丸文',   accent: '#ff6b4a', glow: 'rgba(255, 107, 74, 0.55)' },
  };

  let overlay = null;
  let cutinEl = null;
  let cutinTimer = 0;
  let active = false;
  let lines = [];
  let idx = 0;
  let dlgId = '';
  let onDone = null;
  let fullText = '';
  let shown = 0;
  let typeTimer = 0;

  const PNG_CHARS = new Set(['cirno', 'rumia', 'aya']);
  function portraitUrl(charId, expr) {
    const ext = PNG_CHARS.has(charId) ? 'png' : 'jpg';
    return `assets/portraits/${charId}/${expr || 'normal'}.${ext}`;
  }

  function ensureOverlay() {
    if (overlay) return overlay;
    overlay = document.createElement('div');
    overlay.id = 'galgameOverlay';
    overlay.hidden = true;
    overlay.innerHTML = `
      <button type="button" class="gg-skip" id="ggSkip">跳过对话 ⏭</button>
      <div class="gg-stage">
        <div class="gg-slot" id="ggLeft" hidden><img alt=""></div>
        <div class="gg-slot" id="ggRight" hidden><img alt=""></div>
      </div>
      <div class="gg-box" id="ggBox" role="button" tabindex="0" aria-label="继续对话">
        <div class="gg-head">
          <span class="gg-name" id="ggName"></span>
          <span class="gg-expr" id="ggExpr"></span>
        </div>
        <p class="gg-text" id="ggText"></p>
        <div class="gg-foot" id="ggFoot">点击或按空格继续 ▼</div>
      </div>
      <div class="gg-shutter" id="ggShutter" hidden></div>
    `;
    document.body.appendChild(overlay);
    overlay.addEventListener('click', e => {
      if (e.target.closest('#ggSkip')) return;
      advance();
    });
    overlay.querySelector('#ggSkip').addEventListener('click', e => {
      e.stopPropagation();
      finish();
    });
    window.addEventListener('keydown', e => {
      if (!active) return;
      if (e.key === ' ' || e.key === 'Enter' || e.key === 'ArrowRight') {
        e.preventDefault();
        advance();
      } else if (e.key === 'Escape') {
        e.preventDefault();
        finish();
      }
    }, true);
    return overlay;
  }

  function ensureCutin() {
    if (cutinEl) return cutinEl;
    cutinEl = document.createElement('div');
    cutinEl.id = 'spellCutin';
    cutinEl.hidden = true;
    document.body.appendChild(cutinEl);
    return cutinEl;
  }

  function stopTyping() {
    if (typeTimer) {
      clearInterval(typeTimer);
      typeTimer = 0;
    }
  }

  function showLine(i) {
    stopTyping();
    idx = i;
    const line = lines[i] || {};
    const side = line.side === 'right' ? 'right' : 'left';
    const charId = line.char || 'marisa';
    const expr = line.expr || 'normal';
    const meta = CHAR_META[charId] || CHAR_META.marisa;

    const leftSlot = overlay.querySelector('#ggLeft');
    const rightSlot = overlay.querySelector('#ggRight');
    if (side === 'left') {
      leftSlot.hidden = false;
      leftSlot.classList.toggle('is-cutout', PNG_CHARS.has(charId));
      leftSlot.querySelector('img').src = portraitUrl(charId, expr);
      leftSlot.classList.add('is-speaking');
      leftSlot.classList.remove('is-silent');
      rightSlot.classList.remove('is-speaking');
      rightSlot.classList.add('is-silent');
    } else {
      rightSlot.hidden = false;
      rightSlot.classList.toggle('is-cutout', PNG_CHARS.has(charId));
      rightSlot.querySelector('img').src = portraitUrl(charId, expr);
      rightSlot.classList.add('is-speaking');
      rightSlot.classList.remove('is-silent');
      leftSlot.classList.remove('is-speaking');
      leftSlot.classList.add('is-silent');
    }

    const nameEl = overlay.querySelector('#ggName');
    nameEl.textContent = line.name || meta.name;
    nameEl.style.setProperty('--gg-accent', meta.accent);
    overlay.querySelector('#ggExpr').textContent = `· ${line.expr_label || EXPR_LABELS[expr] || '平常'}`;
    overlay.querySelector('#ggFoot').textContent = i === lines.length - 1 ? '点击结束对话 ▶' : '点击或按空格继续 ▼';
    if (line.fx === 'shutter') triggerShutter();

    fullText = String(line.text || '');
    shown = 0;
    const textEl = overlay.querySelector('#ggText');
    textEl.textContent = '';
    typeTimer = setInterval(() => {
      shown += 1;
      textEl.textContent = fullText.slice(0, shown);
      if (shown >= fullText.length) stopTyping();
    }, 24);
  }

  function triggerShutter() {
    const sh = overlay && overlay.querySelector('#ggShutter');
    if (sh) {
      sh.hidden = false;
      sh.classList.remove('is-flashing');
      void sh.offsetWidth;
      sh.classList.add('is-flashing');
      setTimeout(() => { if (sh) { sh.classList.remove('is-flashing'); sh.hidden = true; } }, 440);
    }
    try {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return;
      const ctx = new AC();
      const now = ctx.currentTime;
      [0, 0.045].forEach((offset, idx) => {
        const len = Math.floor(ctx.sampleRate * 0.022);
        const buf = ctx.createBuffer(1, len, ctx.sampleRate);
        const ch = buf.getChannelData(0);
        for (let k = 0; k < len; k++) ch[k] = (Math.random() * 2 - 1) * Math.sin((k / len) * Math.PI);
        const src = ctx.createBufferSource();
        src.buffer = buf;
        const filt = ctx.createBiquadFilter();
        filt.type = 'bandpass';
        filt.frequency.value = idx === 0 ? 2600 : 1950;
        const gain = ctx.createGain();
        gain.gain.value = 0.16;
        src.connect(filt).connect(gain).connect(ctx.destination);
        src.start(now + offset);
      });
      setTimeout(() => ctx.close().catch(() => {}), 260);
    } catch {}
  }

  function advance() {
    if (!active) return;
    if (shown < fullText.length) {
      stopTyping();
      shown = fullText.length;
      overlay.querySelector('#ggText').textContent = fullText;
      return;
    }
    if (idx < lines.length - 1) {
      showLine(idx + 1);
    } else {
      finish();
    }
  }

  function finish() {
    if (!active) return;
    stopTyping();
    active = false;
    overlay.hidden = true;
    const cb = onDone;
    const id = dlgId;
    onDone = null;
    if (typeof cb === 'function') cb(id);
  }

  function open(payloadJson, doneCb) {
    let data = null;
    try {
      data = typeof payloadJson === 'string' ? JSON.parse(payloadJson) : payloadJson;
    } catch {
      data = null;
    }
    if (!data || !Array.isArray(data.lines) || !data.lines.length) {
      if (typeof doneCb === 'function') doneCb(data?.id || '');
      return;
    }
    if (document.pointerLockElement) document.exitPointerLock();
    ensureOverlay();
    dlgId = String(data.id || '');
    lines = data.lines;
    onDone = doneCb;

    // Pre-populate both sides so non-speaking character starts visible & grayed out
    const leftSlot = overlay.querySelector('#ggLeft');
    const rightSlot = overlay.querySelector('#ggRight');
    const firstLeft = lines.find(l => l.side !== 'right');
    const firstRight = lines.find(l => l.side === 'right');
    if (firstLeft) {
      const lc = firstLeft.char || 'marisa';
      leftSlot.hidden = false;
      leftSlot.classList.toggle('is-cutout', PNG_CHARS.has(lc));
      leftSlot.querySelector('img').src = portraitUrl(lc, 'normal');
    } else {
      leftSlot.hidden = true;
    }
    if (firstRight) {
      const rc = firstRight.char || 'cirno';
      rightSlot.hidden = false;
      rightSlot.classList.toggle('is-cutout', PNG_CHARS.has(rc));
      rightSlot.querySelector('img').src = portraitUrl(rc, 'normal');
    } else {
      rightSlot.hidden = true;
    }

    active = true;
    overlay.hidden = false;
    showLine(0);
  }

  function showCutin(charId, spellName) {
    const el = ensureCutin();
    const meta = CHAR_META[charId] || CHAR_META.marisa;
    if (cutinTimer) clearTimeout(cutinTimer);
    const fullClass = charId === 'aya' ? ' is-fullbody' : '';
    el.innerHTML = `
      <div class="cutin-band${fullClass}" style="--cutin-accent:${meta.accent};--cutin-glow:${meta.glow}">
        <img src="assets/portraits/${charId}/serious_full.jpg" alt="${meta.name}">
        <div class="cutin-meta">
          <div class="cutin-who">SPELL CARD // ${meta.name}</div>
          <div class="cutin-title">${String(spellName || '')}</div>
        </div>
      </div>
    `;
    el.hidden = false;
    cutinTimer = setTimeout(() => {
      el.hidden = true;
      el.innerHTML = '';
    }, 2200);
  }

  window.GalgameUI = { open, showCutin, isActive: () => active };
})();
