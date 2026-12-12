'use strict';

window.PrologueManga = (() => {
  const SEEN_KEY = 'gx-prologue-v19-seen';
  const PANELS = [
    {
      act: '01 / 06',
      img: 'assets/prologue/p1.jpg',
      cornerTitle: '幻想乡的一天',
      speaker: '',
      text: '晨曦洒进魔法森林，林间的鸟儿欢快地歌唱着，幻想乡迎来了宁静而明媚的一天……',
      fx: '',
      sfx: ''
    },
    {
      act: '02 / 06',
      img: 'assets/prologue/p2.jpg',
      cornerTitle: '',
      speaker: '雾雨魔理莎',
      text: '「马上就要成功了……」',
      fx: '',
      sfx: ''
    },
    {
      act: '03 / 06',
      img: 'assets/prologue/p3a.jpg',
      cornerTitle: '',
      speaker: '雾雨魔理莎',
      text: '（山林猛地剧烈震动，魔理莎手一滑，整瓶魔药试管径直掉进了坩埚！）「呜哇！」',
      fx: 'fx-shake fx-speed',
      sfx: '轰隆——！'
    },
    {
      act: '03 / 06',
      img: 'assets/prologue/p3b.jpg',
      cornerTitle: '',
      speaker: '雾雨魔理莎',
      text: '（坩埚轰然爆炸，魔理莎被炸得一身黑灰，无奈地叹了口气）「这到底什么情况……」',
      fx: 'fx-boom fx-shake',
      sfx: 'BOOM!!'
    },
    {
      act: '04 / 06',
      img: 'assets/prologue/p4.jpg',
      cornerTitle: '',
      speaker: '雾雨魔理莎 · 思索',
      text: '（空气中有混乱的魔力流动！）',
      thought: true,
      fx: '',
      sfx: ''
    },
    {
      act: '05 / 06',
      img: 'assets/prologue/p5.jpg',
      cornerTitle: '',
      speaker: '雾雨魔理莎',
      text: '（魔理莎坚定地握紧了木扫把）「一定是异变发生了！」',
      fx: 'fx-speed',
      sfx: '刷——！'
    },
    {
      act: '06 / 06',
      img: 'assets/prologue/p6.jpg',
      cornerTitle: '',
      speaker: '雾雨魔理莎',
      text: '（魔理莎骑着扫把高飞在魔法森林上空，露出自信的笑容）「我不能落在灵梦后面Daze ☆」',
      fx: '',
      sfx: 'Daze ☆'
    }
  ];

  let overlay, frameEl, imgEl, cornerEl, sfxEl, actEl, speakerEl, dlgEl, textEl, dotsEl, prevBtn, nextBtn, cueEl;
  let index = 0;
  let fullText = '';
  let typed = 0;
  let typeTimer = 0;
  let onDone = null;
  let active = false;

  function hasSeen() {
    try { return localStorage.getItem(SEEN_KEY) === '1'; } catch { return false; }
  }
  function markSeen() {
    try { localStorage.setItem(SEEN_KEY, '1'); } catch {}
  }

  function ensureUI() {
    if (overlay) return;
    overlay = document.createElement('div');
    overlay.id = 'prologueOverlay';
    overlay.hidden = true;
    overlay.setAttribute('role', 'dialog');
    overlay.setAttribute('aria-modal', 'true');
    overlay.setAttribute('aria-label', '序幕漫画剧情');
    overlay.innerHTML =
      '<div class="manga-page">' +
        '<div class="manga-topbar">' +
          '<span class="manga-chapter"><b>序幕 · PROLOGUE</b><span id="pgAct">01 / 06</span></span>' +
          '<button type="button" class="manga-skip" id="pgSkip">跳过剧情 ⏭</button>' +
        '</div>' +
        '<div class="manga-frame" id="pgFrame">' +
          '<img class="manga-img" id="pgImg" alt="序幕分镜" draggable="false">' +
          '<div class="manga-speedlines" aria-hidden="true"></div>' +
          '<div class="manga-flash" aria-hidden="true"></div>' +
          '<div class="manga-corner-title" id="pgCorner" hidden></div>' +
          '<div class="manga-sfx" id="pgSfx" hidden></div>' +
        '</div>' +
        '<div class="manga-dialogue" id="pgDlg">' +
          '<span class="manga-speaker" id="pgSpeaker"></span>' +
          '<p class="manga-text" id="pgText"></p>' +
          '<span class="manga-cue" id="pgCue">点击继续 ▼</span>' +
        '</div>' +
        '<div class="manga-controls">' +
          '<div class="manga-dots" id="pgDots">' + '<i></i>'.repeat(PANELS.length) + '</div>' +
          '<div class="manga-nav">' +
            '<button type="button" class="manga-btn" id="pgPrev">上一格</button>' +
            '<button type="button" class="manga-btn is-primary" id="pgNext">下一格 ▶</button>' +
          '</div>' +
        '</div>' +
      '</div>';
    document.body.appendChild(overlay);

    frameEl = overlay.querySelector('#pgFrame');
    imgEl = overlay.querySelector('#pgImg');
    cornerEl = overlay.querySelector('#pgCorner');
    sfxEl = overlay.querySelector('#pgSfx');
    actEl = overlay.querySelector('#pgAct');
    speakerEl = overlay.querySelector('#pgSpeaker');
    dlgEl = overlay.querySelector('#pgDlg');
    textEl = overlay.querySelector('#pgText');
    dotsEl = [...overlay.querySelectorAll('#pgDots i')];
    prevBtn = overlay.querySelector('#pgPrev');
    nextBtn = overlay.querySelector('#pgNext');
    cueEl = overlay.querySelector('#pgCue');

    const advance = () => {
      if (!active) return;
      if (typed < fullText.length) {
        clearInterval(typeTimer);
        typed = fullText.length;
        textEl.textContent = fullText;
        return;
      }
      if (index < PANELS.length - 1) show(index + 1);
      else finish();
    };

    frameEl.addEventListener('click', advance);
    dlgEl.addEventListener('click', advance);
    nextBtn.addEventListener('click', advance);
    prevBtn.addEventListener('click', () => { if (index > 0) show(index - 1); });
    overlay.querySelector('#pgSkip').addEventListener('click', finish);

    window.addEventListener('keydown', e => {
      if (!active) return;
      if (e.code === 'Space' || e.code === 'Enter' || e.code === 'ArrowRight') {
        e.preventDefault();
        advance();
      } else if (e.code === 'ArrowLeft') {
        e.preventDefault();
        if (index > 0) show(index - 1);
      } else if (e.code === 'Escape') {
        e.preventDefault();
        finish();
      }
    });
  }

  function show(i) {
    index = i;
    const p = PANELS[i];
    actEl.textContent = '分镜 ' + p.act;
    frameEl.className = 'manga-frame ' + (p.fx || '');
    // Trigger crisp re-animation per panel
    imgEl.style.animation = 'none';
    void imgEl.offsetWidth;
    imgEl.style.animation = '';
    imgEl.src = p.img;

    cornerEl.hidden = !p.cornerTitle;
    if (p.cornerTitle) cornerEl.textContent = p.cornerTitle;
    sfxEl.hidden = !p.sfx;
    if (p.sfx) sfxEl.textContent = p.sfx;

    speakerEl.hidden = !p.speaker;
    if (p.speaker) speakerEl.textContent = p.speaker;
    dlgEl.classList.toggle('is-thought', !!p.thought);

    clearInterval(typeTimer);
    fullText = p.text;
    typed = 0;
    textEl.textContent = '';
    typeTimer = setInterval(() => {
      typed = Math.min(fullText.length, typed + 2);
      textEl.textContent = fullText.slice(0, typed);
      if (typed >= fullText.length) clearInterval(typeTimer);
    }, 26);

    dotsEl.forEach((d, idx) => {
      d.classList.toggle('is-active', idx === i);
      d.classList.toggle('is-done', idx < i);
    });
    prevBtn.disabled = i === 0;
    const last = i === PANELS.length - 1;
    nextBtn.textContent = last ? '骑上扫把 · 启程幻想乡 ☆' : '下一格 ▶';
    cueEl.textContent = last ? '点击启程幻想乡 ☆' : '点击继续 ▼';

    // Preload next panel
    if (i + 1 < PANELS.length) {
      const preload = new Image();
      preload.src = PANELS[i + 1].img;
    }
  }

  function finish() {
    if (!active) return;
    active = false;
    clearInterval(typeTimer);
    markSeen();
    overlay.hidden = true;
    const cb = onDone;
    onDone = null;
    if (typeof cb === 'function') cb();
  }

  function open(callback) {
    ensureUI();
    onDone = callback || null;
    active = true;
    overlay.hidden = false;
    show(0);
  }

  function playIfFirst(callback) {
    if (hasSeen()) {
      if (typeof callback === 'function') callback();
      return false;
    }
    open(callback);
    return true;
  }

  return { open, playIfFirst, hasSeen };
})();
