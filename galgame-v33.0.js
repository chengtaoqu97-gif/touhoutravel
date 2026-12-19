/* Galgame Dual-Portrait Dialogue & Spellcard Full-Body Cut-in Controller (v0.20.0) */
(() => {
  const EXPR_LABELS = {
    normal: '平常', talk: '说话', blush: '脸红', sleep: '闭眼', serious: '认真',
    angry: '生气', sad: '悲伤', speechless: '无语', smile: '笑'
  };
  const CHAR_META = {
    marisa: { name: '雾雨魔理莎', accent: '#ffd86b', glow: 'rgba(255, 216, 107, 0.55)' },
    cirno:  { name: '琪露诺',     accent: '#7ce2ff', glow: 'rgba(124, 226, 255, 0.55)' },
    rumia:  { name: '露米娅',     accent: '#f06c9b', glow: 'rgba(240, 108, 155, 0.55)' },
    aya:    { name: '射命丸文',   accent: '#ff6b4a', glow: 'rgba(255, 107, 74, 0.55)' },
    meiling:{ name: '红美铃',     accent: '#8af4c4', glow: 'rgba(86, 238, 184, 0.48)' },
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
  let choices = [];
  let choosing = false;

  const CUTOUT_CHARS = new Set(['cirno', 'rumia', 'aya', 'meiling']);
  function portraitUrl(charId, expr) {
    if (charId === 'meiling') {
      // The supplied rueful smile is also the post-fight portrait.
      const pose = ({sad:'speechless', talk:'normal', serious:'angry'})[expr] || expr;
      return `assets/portraits/meiling/${pose || 'normal'}.webp`;
    }
    const ext = CUTOUT_CHARS.has(charId) ? 'png' : 'jpg';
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
        <div id="ggChoices" role="group" aria-label="选择回答" hidden></div>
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
      if (choosing || e.target.closest('#ggSkip, #ggChoices')) return;
      advance();
    });
    overlay.querySelector('#ggSkip').addEventListener('click', e => {
      e.stopPropagation();
      finish();
    });
    window.addEventListener('keydown', e => {
      if (!active) return;
      if (choosing) {
        const buttons = [...overlay.querySelectorAll('#ggChoices button')];
        const current = buttons.indexOf(document.activeElement);
        if (e.key === 'Tab' || e.key.startsWith('Arrow')) {
          const delta = e.shiftKey || ['ArrowUp','ArrowLeft'].includes(e.key) ? -1 : 1;
          buttons[(current + delta + buttons.length) % buttons.length].focus();
        } else if (!e.repeat) {
          if (e.key === 'Escape') buttons.at(-1).click();
          else if (e.key === ' ' || e.key === 'Enter') buttons[current]?.click();
          else if (/^[1-9]$/.test(e.key)) buttons[Number(e.key) - 1]?.click();
        }
        e.preventDefault();
        e.stopPropagation();
        return;
      }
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
      leftSlot.classList.toggle('is-cutout', CUTOUT_CHARS.has(charId));
      leftSlot.querySelector('img').src = portraitUrl(charId, expr);
      leftSlot.classList.add('is-speaking');
      leftSlot.classList.remove('is-silent');
      rightSlot.classList.remove('is-speaking');
      rightSlot.classList.add('is-silent');
    } else {
      rightSlot.hidden = false;
      rightSlot.classList.toggle('is-cutout', CUTOUT_CHARS.has(charId));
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
    overlay.querySelector('#ggFoot').textContent = i !== lines.length - 1 ? '点击或按空格继续 ▼' :
      (choices.length ? '点击选择回答 ▼' : '点击结束对话 ▶');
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
    if (!active || choosing) return;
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

  function showChoices() {
    // Skipping dialogue must never silently agree to a battle.
    choosing = true;
    if (idx !== lines.length - 1) showLine(lines.length - 1);
    stopTyping();
    overlay.querySelector('#ggText').textContent = fullText;
    overlay.querySelector('#ggSkip').hidden = true;
    overlay.querySelector('#ggFoot').textContent = '轻触选项或按数字键选择';
    const menu = overlay.querySelector('#ggChoices');
    menu.replaceChildren();
    choices.forEach(({id, text}, n) => {
      const button = document.createElement('button');
      button.type = 'button';
      button.textContent = text;
      button.dataset.number = n + 1;
      button.addEventListener('click', e => {
        e.stopPropagation();
        if (choosing) finish(id);
      });
      menu.appendChild(button);
    });
    menu.hidden = false;
    menu.firstElementChild.focus({preventScroll:true});
  }

  function finish(selectedId = '') {
    if (!active) return;
    if (choices.length && !selectedId) {
      if (!choosing) showChoices();
      return;
    }
    stopTyping();
    active = false;
    choosing = false;
    const cb = onDone;
    const id = selectedId || dlgId;
    onDone = null;
    const close = () => {
      overlay.hidden = true;
      if (typeof cb === 'function') cb(id);
    };
    if (id === 'meiling_decline' && overlay.animate && !matchMedia('(prefers-reduced-motion: reduce)').matches) {
      overlay.animate([{opacity:1}, {opacity:0}], {duration:170, easing:'ease-out'}).onfinish = close;
    } else close();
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
    choices = Array.isArray(data.choices) ? data.choices.filter(c => c?.id && c.text) : [];
    choosing = false;
    overlay.querySelector('#ggSkip').hidden = false;
    overlay.querySelector('#ggChoices').hidden = true;
    overlay.classList.toggle('is-gate', lines.some(l => l.char === 'meiling'));
    onDone = doneCb;

    // Pre-populate both sides so non-speaking character starts visible & grayed out
    const leftSlot = overlay.querySelector('#ggLeft');
    const rightSlot = overlay.querySelector('#ggRight');
    const firstLeft = lines.find(l => l.side !== 'right') || (dlgId === 'meiling_decline' ? {char:'marisa'} : null);
    const firstRight = lines.find(l => l.side === 'right');
    if (firstLeft) {
      const lc = firstLeft.char || 'marisa';
      leftSlot.hidden = false;
      leftSlot.classList.toggle('is-cutout', CUTOUT_CHARS.has(lc));
      leftSlot.querySelector('img').src = portraitUrl(lc, 'normal');
    } else {
      leftSlot.hidden = true;
    }
    if (firstRight) {
      const rc = firstRight.char || 'cirno';
      rightSlot.hidden = false;
      rightSlot.classList.toggle('is-cutout', CUTOUT_CHARS.has(rc));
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
    const fullClass = charId === 'meiling' ? ' is-fullbody is-gate' : charId === 'aya' ? ' is-fullbody' : '';
    const art = charId === 'meiling' ? portraitUrl(charId, 'serious_full') : `assets/portraits/${charId}/serious_full.jpg`;
    el.innerHTML = `
      <div class="cutin-band${fullClass}" style="--cutin-accent:${meta.accent};--cutin-glow:${meta.glow}">
        <img src="${art}" alt="${meta.name}">
        <div class="cutin-meta">
          <div class="cutin-who">SPELL CARD // ${meta.name}</div>
          <div class="cutin-title"></div>
        </div>
      </div>
    `;
    el.querySelector('.cutin-title').textContent = String(spellName || '');
    el.hidden = false;
    cutinTimer = setTimeout(() => {
      el.hidden = true;
      el.innerHTML = '';
    }, 1100);
  }

  window.GalgameUI = { open, showCutin, isActive: () => active };
})();
