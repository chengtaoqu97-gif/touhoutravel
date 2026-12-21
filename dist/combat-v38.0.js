'use strict';

window.CombatHUD = (() => {
  const $ = id => document.getElementById(id);
  const clamp = (x, max = 1) => Math.max(0, Math.min(max, Number(x) || 0));
  const MAX_P = 200;
  const SKILL_COST = 10;
  const SPARK_COST = 100;
  const HEAL_COST = 50;
  const RAINBOW_COST = SKILL_COST;
  const SEGMENT = MAX_P / 2;
  let iceWait = 0, moonWait = 0;
  const names = {press: '射击', laser: '激光', spark: '极限火花', ice: '冰锥', moon: '宵暗月光弹', wind: '疾风刃', rainbow:'华彩乱战'};
  const keys = {press: '左键', laser: '右键 / E', spark: '轻点 Q', ice: 'F', moon: 'G', wind: 'X', rainbow:'N'};
  const tips = {
    rainbow: 'N · 华彩乱战 · '+RAINBOW_COST+' P 扇形七彩星弹，冷却 4.5 秒',
    wind: 'X · 风符「疾风红叶刃」 · 消耗 10 P 贯穿敌人，冷却 4 秒',
    moon: '消耗 10 P 释放追踪月光弹，冷却 4 秒',
    ice: '消耗 10 P 扇形齐射五枚冰锥，冷却 3.5 秒',
    press: '点按射出 3 枚星弹，满 200 P 时射出 5 枚；长按连射',
    laser: '右键或 E 消耗 10 P 开启激光，再按一次中断。有互动提示时 E 优先互动',
    spark: '轻点 Q 释放恋符，长按 Q 骑扫帚下降。消耗 '+SPARK_COST+' P'
  };
  const icons = {
    rainbow: '<image href="assets/rainbow.svg" width="24" height="24"/>',
    wind: '<path d="M2 16Q12 19 22 4Q18 21 2 16ZM9 7l3-5 1 5 4-1-4 6-6-1-2-5Z"/>',
    moon: '<path d="M18 3a9 9 0 1 0 3 13A9 9 0 0 1 18 3Z"/>',
    ice: '<path d="m18 2 2 5-14 14 5-13zM12 8l6-6M6 21 16 7"/>',
    press: '<path d="M3 21l6-4m-2 6 5-6"/><path d="m16.8 4 1.1 4.1L22 9.2l-4.1 1.1-1.1 4.2-1.2-4.2-4.1-1.1 4.1-1.1z"/><circle cx="10.2" cy="14.5" r="2.2"/>',
    laser: '<path d="m3.3 20.7 3-6.7L20.8 3.3l-10.7 14.5z"/><path d="m6.3 18 10.5-10.8M17.7 3l1-1m2.4 5.1 1.4-.5"/>',
    spark: '<path d="m12 1.6 1.9 6.7 6.2-2.8-3.5 5.6 6 1.6-6.5 1.1 3.4 6-5.9-3.2-2.3 6.1-1.2-6.8-6.7 2.6 4.2-5.7-6.4-1.5L8 10.2 5 4.5l5.1 3.3z"/><path d="m9.4 14.7 5.4-5.4"/>'
  };
  const starHeartSvg = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 2.4 14.9 8.3 21.4 9.2 16.7 13.8 17.8 20.3 12 17.2 6.2 20.3 7.3 13.8 2.6 9.2 9.1 8.3Z"/></svg>';

  let send, root, controls, fill, tracksEls, gauge, number, banner, hpStars, hpNum, healBtn, autoBtn, lockTag, lockStatus, freezeVeil, freezePrompt, freezeFill, freezeTime;
  let enabled = false, sound = true, mode = 'idle', buttonHold = null, qDown = null;
  let laserCD = 0, sparkCD = 0, amount = MAX_P, curHp = 3, maxHp = 3, autoOn = true, frozenLeft = 0, mimicActive = false, announcementTimer = 0;
  let announcementStart = -Infinity;
  let roomMode = 'outside', roomData = {}, folio, bookBtn, cycleBtn, potionBtn;
  const inside = () => roomMode !== 'outside';
  const pressed = new Set();
  const tracks = {
    '琪露诺': {local:'冰湖追逐', title:'おてんば恋娘', video:'BV18N4y157eF'},
    '露米娅': {local:'宵暗回旋', title:'妖魔夜行', video:'BV1uE411k7mS'}
  };
  let activeTrack, trackCredit, trackButton, trackPlayer, trackTimer, trackFrame;

  function closeOriginalTrack() {
    if (!trackFrame) return;
    trackFrame.remove();
    trackFrame = null;
    trackPlayer.hidden = true;
    trackButton.textContent = 'B 站原曲';
    trackButton.setAttribute('aria-expanded','false');
    send?.('web_boss_music', false);
  }

  function syncBattleMusic() {
    if (!sound || document.hidden || $('game').dataset.screen!=='play' || $('game').hidden || $('modal').open) closeOriginalTrack();
  }

  function openOriginalTrack() {
    if (!activeTrack) return;
    if (trackFrame) { closeOriginalTrack(); return; }
    if (!sound) { $('sound').click(); }
    if (document.pointerLockElement) document.exitPointerLock();
    trackFrame = document.createElement('iframe');
    trackFrame.title = activeTrack.title + ' · 哔哩哔哩播放器';
    trackFrame.allow = 'autoplay; fullscreen';
    trackFrame.src = 'https://player.bilibili.com/player.html?bvid='+activeTrack.video+'&autoplay=1&danmaku=0&muted=0';
    trackPlayer.appendChild(trackFrame);
    trackPlayer.hidden = false;
    trackButton.textContent = '返回游戏配乐';
    trackButton.setAttribute('aria-expanded','true');
    const hint = trackPlayer.querySelector('a');
    hint.href = 'https://www.bilibili.com/video/'+activeTrack.video+'/';
    hint.textContent = activeTrack.title+' · ZUN《东方红魔乡》';
    send?.('web_boss_music', true);
  }

  function setBattleTrack(track) {
    if (track === activeTrack) return;
    closeOriginalTrack();
    activeTrack = track;
    clearTimeout(trackTimer);
    trackCredit.hidden = !track;
    trackButton.hidden = !track;
    if (track) {
      trackCredit.textContent = '♪ '+track.local+' · 幻想乡巡游';
      trackTimer = setTimeout(() => { trackCredit.hidden = true; }, 5500);
    }
  }

  const audio = (() => {
    let ctx, output, noise, sustained = '', group = null;
    const voices = new Set();
    const recent = new Map();
    function attach() {
      // v0.38.0: Godot TouhouSfx plays all combat SFX natively in WebGL.
      return false;
      if (!sound || typeof audioCtx === 'undefined' || !audioCtx || audioCtx.state !== 'running') return false;
      if (ctx === audioCtx) return true;
      ctx = audioCtx;
      output = ctx.createGain();
      output.gain.value = .58;
      output.connect(ctx.destination);
      return true;
    }
    function noiseBuffer() {
      if (noise) return noise;
      const length = Math.round(ctx.sampleRate * .58);
      noise = ctx.createBuffer(1, length, ctx.sampleRate);
      const data = noise.getChannelData(0);
      let seed = 729605;
      for (let i = 0; i < length; ++i) {
        seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
        data[i] = seed / 2147483648 - 1;
      }
      return noise;
    }
    function voice(source, gain, tail, dest, filter) {
      if (voices.size >= 22) { source.disconnect(); gain.disconnect(); filter?.disconnect(); return; }
      const record = {source, gain};
      voices.add(record);
      source.connect(filter || gain);
      if (filter) filter.connect(gain);
      gain.connect(dest);
      source.onended = () => {
        voices.delete(record);
        source.disconnect(); gain.disconnect(); filter?.disconnect();
      };
      source.start(ctx.currentTime);
      source.stop(ctx.currentTime + tail);
      return record;
    }
    function pitched(type, from, to, length, vol, dest = output, delay = 0, attack = .008) {
      const osc = ctx.createOscillator(), envelope = ctx.createGain(), start = ctx.currentTime + delay;
      osc.type = type;
      osc.frequency.setValueAtTime(from, start);
      osc.frequency.exponentialRampToValueAtTime(Math.max(10, to), start + length);
      envelope.gain.value = .0001;
      envelope.gain.setValueAtTime(.0001, start);
      envelope.gain.linearRampToValueAtTime(vol, start + attack);
      envelope.gain.exponentialRampToValueAtTime(.0001, start + length);
      return voice(osc, envelope, delay + length + .025, dest);
    }
    function rush(freq, length, volume, dest, swell = .035) {
      const source = ctx.createBufferSource(), filter = ctx.createBiquadFilter(), envelope = ctx.createGain();
      const t = ctx.currentTime;
      source.buffer = noiseBuffer();
      source.loop = true;
      filter.type = 'bandpass'; filter.Q.value = .82;
      filter.frequency.setValueAtTime(freq, t);
      filter.frequency.exponentialRampToValueAtTime(freq * .48, t + length);
      envelope.gain.setValueAtTime(.0001, t);
      envelope.gain.linearRampToValueAtTime(volume, t + swell);
      envelope.gain.exponentialRampToValueAtTime(.0001, t + length);
      return voice(source, envelope, length + .025, dest, filter);
    }
    function stopGroup() {
      sustained = '';
      if (!group || !ctx) return;
      const old = group;
      group = null;
      const t = ctx.currentTime;
      old.bus.gain.cancelScheduledValues(t);
      old.bus.gain.setTargetAtTime(.0001, t, .018);
      for (const v of old.voices) if (v && voices.has(v)) v.source.stop(t + .11);
      setTimeout(() => old.bus.disconnect(), 160);
    }
    function hold(name) {
      if (!['charge', 'spark', 'laser'].includes(name)) { stopGroup(); return; }
      if (sustained === name || !attach()) return;
      stopGroup();
      const bus = ctx.createGain(), t = ctx.currentTime;
      bus.gain.setValueAtTime(.0001, t);
      bus.gain.linearRampToValueAtTime(1, t + .026);
      bus.connect(output);
      group = {bus, voices: []};
      sustained = name;
      const add = v => group.voices.push(v);
      if (name === 'charge') {
        add(pitched('sine', 178, 1340, .80, .15, bus, 0, .50));
        add(pitched('triangle', 268, 2010, .77, .07, bus, .015, .42));
        add(rush(2600, .78, .12, bus, .54));
      } else if (name === 'spark') {
        add(pitched('sine', 146, 52, .47, .31, bus));
        add(pitched('triangle', 104, 73, 3.21, .21, bus, 0, .11));
        add(pitched('sine', 164, 131, 3.14, .14, bus, .02, .20));
        add(rush(1450, 3.2, .28, bus, .12));
        add(rush(380, 2.9, .26, bus, .16));
      } else {
        for (const [f, amp] of [[261.63,.066],[395,.037],[789,.021]]) {
          const osc = ctx.createOscillator(), envelope = ctx.createGain();
          osc.type = 'sine'; osc.frequency.setValueAtTime(f * 1.6, t);
          osc.frequency.exponentialRampToValueAtTime(f, t + .12);
          const curve = new Float32Array(192);
          for (let i = 0; i < curve.length; i++) curve[i] = amp * (.84 + .16 * Math.sin(i*1.07));
          envelope.gain.setValueCurveAtTime(curve, t, 5.04);
          add(voice(osc, envelope, 5.06, bus));
        }
        add(rush(1470, .32, .075, bus));
      }
    }
    function event(name) {
      if (!attach()) return;
      const t = ctx.currentTime;
      const gaps = {shoot:.065, hit:.09, pickup:.045, water:.16,graze:.09,shatter:.08,retreat:.13};
      if (name === 'defeat') name = 'retreat';
      if (t - (recent.get(name) ?? -10) < (gaps[name] || 0)) return;
      recent.set(name, t);
      if (name === 'graze') {
        pitched('sine', 1450, 2280, .085, .083);
      } else if (name === 'ice' || name === 'shatter') {
        pitched('triangle', 1870, 710, .13, .072);
        pitched('sine', 2330, 1330, .09, .04, output, .025);
      } else if (name === 'pichuun') {
        pitched('square', 1180, 120, .38, .055);
        pitched('sine', 760, 95, .42, .07, output, .02);
      } else if (name === 'retreat') {
        pitched('sine', 880, 832, .17, .062);
        pitched('sine', 1175, 1109, .18, .039, output, .046);
      } else if (name === 'break') {
        pitched('sine', 520, 1560, .26, .06);
        pitched('triangle', 1040, 2600, .22, .035, output, .04);
      } else if (name === 'shoot') {
        pitched('triangle', 1110, 368, .11, .067);
        pitched('sine', 1661, 1120, .075, .037);
      } else if (name === 'hit') {
        pitched('triangle', 619, 247, .085, .059);
        rush(1900, .073, .061, output, .004);
      } else if (name === 'pickup') {
        pitched('sine', 1046.5, 1052, .14, .10);
        pitched('sine', 1568, 1574, .21, .088, output, .05);
      } else if (name === 'water') {
        rush(2400, .16, .064, output);
      }
    }
    function silence() {
      stopGroup();
      if (!ctx) return;
      const t = ctx.currentTime;
      for (const {source,gain} of voices) {
        gain.gain.cancelScheduledValues(0);
        gain.gain.setTargetAtTime(.0001, t, .009);
        source.stop(t + .055);
      }
    }
    return {hold, event, silence};
  })();

  function available() {
    return !!send && enabled && roomMode !== 'modal' && roomMode !== 'peace' && $('game').dataset.screen==='play' && !$('game').hidden && $('loading').hidden && !document.hidden && !$('modal').open;
  }
  function aimInput(action) {
    const button = action === 'heal' ? healBtn : action === 'autofire' ? autoBtn : controls?.[action];
    if (available() && !button?.disabled && !button?.hidden) send('combat', action);
  }
  function release() {
    const wasPressed = pressed.size > 0;
    pressed.clear();
    buttonHold = null;
    controls?.press.classList.remove('is-held');
    if (wasPressed) send?.('combat', 'release');
  }
  function stopPress(id) {
    if (!pressed.delete(id)) return;
    if (buttonHold === id) buttonHold = null;
    if (!pressed.size) {
      controls.press.classList.remove('is-held');
      send?.('combat', 'release');
    }
  }
  function startPress(id) {
    if (!available() || pressed.has(id)) return;
    if (!pressed.size) {
      controls.press.classList.add('is-held');
      aimInput('press');
    }
    pressed.add(id);
  }
  function reset() {
    qDown = null;
    release();
    audio.silence();
    if (banner) {
      clearTimeout(announcementTimer);
      banner.classList.remove('is-declared');
      banner.hidden = true;
    }
  }
  function announce() {
    const now = performance.now();
    if (!available() || !banner || now - announcementStart < 700) return;
    announcementStart = now;
    clearTimeout(announcementTimer);
    banner.hidden = false;
    banner.classList.add('is-declared');
    announcementTimer = setTimeout(() => {
      banner.hidden = true;
      banner.classList.remove('is-declared');
    }, 1800);
  }
  function event(name, value) {
    window.UITheme?.combatEvent(name);
    if (name === 'audio') {
      sound = !!value;
      syncBattleMusic();
      if (!sound) audio.silence();
      else if (available()) audio.hold(mode);
      return;
    }
    if (name === 'stop') { audio.hold('idle'); return; }
    if (!available()) return;
    if (name === 'charge') announce();
    if (['laser','spark','charge'].includes(name)) audio.hold(name);
    else audio.event(name);
  }

  function setAction(button, remaining, total, label, disabled, active) {
    button.disabled = disabled;
    button.setAttribute('aria-pressed', String(active));
    button.classList.toggle('is-cooling', !active && remaining > 0);
    button.style.setProperty('--arc', (clamp(remaining / total) * 360).toFixed(1) + 'deg');
    const clock = button.querySelector('.combat-time');
    const value = remaining > .001 ? (remaining > 1 ? Math.ceil(remaining) : remaining.toFixed(1)) : '';
    if (clock.textContent !== value) clock.textContent = value;
    button.setAttribute('aria-label', remaining > 0 ? label+'，剩余 '+value+' 秒' : label);
  }

  function updateHpUI(hp, maxVal) {
    const prevHp = curHp;
    curHp = Math.max(0, Math.min(maxVal, Math.round(Number(hp ?? curHp))));
    maxHp = Math.max(1, Math.round(Number(maxVal ?? maxHp)));
    if (hpStars) {
      hpStars.forEach((el, idx) => el.classList.toggle('is-empty', idx >= curHp));
    }
    if (hpNum) hpNum.textContent = curHp + '/' + maxHp;
    if (healBtn) {
      healBtn.hidden = curHp >= maxHp;
      healBtn.disabled = amount < HEAL_COST;
    }
    if (curHp < prevHp && gauge) {
      gauge.classList.remove('hp-shake');
      void gauge.offsetWidth;
      gauge.classList.add('hp-shake');
    }
  }

  function state(power, laserRemaining, laserCooldown, sparkCooldown, newMode, on = true, hp = undefined, hpMax = undefined, autoFire = undefined, lockedName = '', freezeLeft = 0, windOn = false, windCd = 0, mimicProgress = -1, rainbowOn = false, rainbowCd = 0) {
    if (!root) return;
    amount = clamp(power, MAX_P);
    controls.ice.disabled = amount < SKILL_COST || iceWait > .001;
    controls.moon.disabled = amount < SKILL_COST || moonWait > .001;
    controls.rainbow.hidden = !rainbowOn;
    if (rainbowOn) setAction(controls.rainbow, rainbowCd, 4.5, '华彩乱战', amount < RAINBOW_COST || rainbowCd>.001 || newMode!=='idle' || freezeLeft>0 || mimicProgress>=0, false);
    controls.wind.hidden = !windOn;
    setAction(controls.wind, windCd, 4, '疾风刃', amount < SKILL_COST || !windOn || windCd>.001 || newMode!=='idle' || freezeLeft>0, false);
    laserCD = Math.max(0, Number(laserCooldown) || 0);
    sparkCD = Math.max(0, Number(sparkCooldown) || 0);
    const previous = mode;
    mode = String(newMode);
    enabled = !!on;
    // Peaceful rooms still show real HP/P and equipped skills. Never allow
    // the visible-but-parked controls to start firing.
    root.hidden = roomMode === 'modal' || (!enabled && roomMode !== 'peace');
    if (root.hidden) { reset(); return; }
    if (hp !== undefined) updateHpUI(hp, hpMax ?? 3);
    else if (healBtn) healBtn.disabled = amount < HEAL_COST;
    if (autoFire !== undefined) {
      autoOn = !!autoFire;
      if (autoBtn) {
        autoBtn.classList.toggle('is-on', autoOn);
        autoBtn.textContent = autoOn ? '自射:开 (T)' : '自射:关 (T)';
        autoBtn.setAttribute('aria-pressed', String(autoOn));
      }
    }
    const targetName = String(lockedName || '');
    if (lockTag) {
      lockTag.hidden = !targetName;
      if (targetName) lockTag.textContent = '◎ 锁定 · ' + targetName;
    }
    if (lockStatus) lockStatus.textContent = targetName ? '◎ ' + targetName : (autoOn ? '自瞄待命' : '手动瞄准');
    $('game')?.classList.toggle('has-lock', !!targetName);
    frozenLeft = Math.max(0, Number(freezeLeft) || 0);
    const mimicVal = Number(mimicProgress);
    mimicActive = Number.isFinite(mimicVal) && mimicVal >= 0;
    const isFrozen = frozenLeft > 0.02;
    const showStruggle = isFrozen || mimicActive;
    if (freezeVeil) freezeVeil.hidden = !isFrozen;
    if (freezePrompt) {
      freezePrompt.hidden = !showStruggle;
      if (mimicActive) {
        const pct = Math.min(100, Math.round(mimicVal * 100));
        const hdr = freezePrompt.querySelector('b');
        if (hdr) hdr.textContent = '💢 被宝箱怪咬住了！';
        freezeTime.textContent = '挣脱进度 ' + pct + '% · 连按任意键或狂点此框踢腿挣脱！';
        freezeFill.style.transform = 'scaleX(' + clamp(mimicVal) + ')';
      } else if (isFrozen) {
        const hdr = freezePrompt.querySelector('b');
        if (hdr) hdr.textContent = '❄ 已被冰冻！';
        freezeTime.textContent = '剩余 ' + frozenLeft.toFixed(1) + ' 秒 · 连按任意键或狂点此框加速挣脱';
        freezeFill.style.transform = 'scaleX(' + clamp(frozenLeft / 3.0) + ')';
      }
    }

    const reading = String(Math.floor(amount + 1e-5));
    if (number.textContent !== reading) {
      number.textContent = reading;
      gauge.setAttribute('aria-valuenow', reading);
      fill.forEach((bar, i) => {
        const frac = clamp((amount - i * SEGMENT) / SEGMENT);
        bar.style.transform = 'scaleX(' + frac + ')';
        tracksEls[i].classList.toggle('is-ready', frac >= 0.999);
      });
    }
    const laserOn = mode === 'laser';
    const sparkOn = mode === 'charge' || mode === 'spark';
    setAction(controls.laser, laserOn ? laserRemaining : laserCD, laserOn ? 5 : 7,
      laserOn ? '中断激光' : '激光', !laserOn && (amount < SKILL_COST || laserCD > .001 || sparkOn || freezeLeft>0), laserOn);
    setAction(controls.spark, sparkCD, 4, '恋符「极限火花」', amount < SPARK_COST || sparkCD > .001 || sparkOn || freezeLeft>0, sparkOn);
    controls.spark.classList.toggle('has-power', amount >= SPARK_COST && sparkCD <= .001 && !sparkOn);
    controls.spark.classList.toggle('is-full', amount >= MAX_P && !sparkCD && !sparkOn);
    root.dataset.spell = mode;
    if (inside()) updateRoomActions();
    if (available()) {
      if (mode === 'charge' && previous !== mode) announce();
      audio.hold(mode);
    }
  }

  function indoor(next, data) {
    if (roomMode !== next) {
      reset();
      roomMode = next;
      if (root) {
        folio.hidden = true;
        bossBar.hidden = true;
        controls.press.disabled = autoBtn.disabled = false;
        if (next === 'modal' || next === 'outside') root.hidden = true;
        if (next === 'outside') {
          enabled = false;
          setEquipped((typeof FlightPanel !== 'undefined' && FlightPanel.state()?.equipped_skills) || {});
        }
      }
    }
    roomData = data;
  }

  function updateRoomActions() {
    const {skills = {}, book = {}, prep = 0, skillCd = 0} = roomData;
    const fighting = enabled && roomMode === 'fight';
    const attack = fighting || (enabled && roomMode === 'reading');
    for (const id of ['ice','moon','wind','laser','spark','rainbow']) {
      if (typeof skills[id] === 'boolean') controls[id].hidden = !skills[id];
      if (!attack || prep > 0 || skillCd > .001) controls[id].disabled = true;
    }
    controls.press.disabled = !attack || prep > 0;
    autoBtn.disabled = !fighting;
    healBtn.disabled = !fighting || amount < HEAL_COST;
    const learned = Number(book.learned) || 0;
    const selected = book.selected >= 0 && (learned & (1 << book.selected));
    bookBtn.hidden = !selected;
    cycleBtn.hidden = !fighting || !(learned & (learned - 1));
    potionBtn.hidden = !skills.potion;
    potionBtn.disabled = !attack || prep > 0 || skillCd > .001;
    if (selected) {
      const cost = book.cost || SKILL_COST;
      bookBtn.querySelector('span').textContent = book.label;
      bookBtn.querySelector('small').textContent = book.cd > .001 ? book.cd.toFixed(1)+' 秒' : 'K 施放 · '+cost+' P';
      bookBtn.disabled = !attack || prep > 0 || book.cd > .001 || amount < cost;
    }
    folio.hidden = !attack || (bookBtn.hidden && cycleBtn.hidden && potionBtn.hidden);
  }

  function handleKey(e) {
    // In a visit Godot's encounter owns keyboard + raw mouse (including E
    // interaction and short-click vs camera drag). Sending these again would
    // double-toggle T and turn a camera drag into the opening attack.
    if (inside()) return;
    if (e.altKey || e.ctrlKey || e.metaKey || !available() || $('game').classList.contains('touch-mode')) {
      if (e.code === 'KeyQ') qDown = null;
      return;
    }
    if (/^(INPUT|SELECT|TEXTAREA)$/.test(e.target.tagName) || e.target.isContentEditable) return;
    if ((frozenLeft > 0.02 || mimicActive) && e.type === 'keydown' && !e.repeat) {
      aimInput('struggle');
      return;
    }
    if (e.code === 'KeyQ') {
      if (e.type === 'keydown' && !e.repeat) qDown = performance.now();
      if (e.type === 'keyup') {
        if (qDown !== null && performance.now() - qDown < 220) aimInput('spark');
        qDown = null;
      }
    } else if (e.type === 'keydown' && e.code === 'KeyT') {
      e.preventDefault();
      if (!e.repeat) aimInput('autofire');
    } else if (e.type === 'keydown' && e.code === 'KeyH') {
      e.preventDefault();
      if (!e.repeat) aimInput('heal');
    } else if (e.type === 'keydown' && e.code === 'KeyN' && !controls.rainbow.hidden) {
      e.preventDefault();
      if (!e.repeat && !controls.rainbow.disabled) aimInput('rainbow');
    } else if (e.type === 'keydown' && e.code === 'KeyX' && !controls.wind.hidden) {
      e.preventDefault();
      if (!e.repeat) aimInput('wind');
    } else if (e.type === 'keydown' && e.code === 'KeyG' && !controls.moon.hidden) {
      e.preventDefault();
      if (!e.repeat) aimInput('moon');
    } else if (e.type === 'keydown' && e.code === 'KeyF' && !controls.ice.hidden) {
      e.preventDefault();
      if (!e.repeat) aimInput('ice');
    } else if (e.type === 'keydown' && e.code === 'KeyE' && !$('interact').hidden && $('interact').textContent.includes('与红美铃对话')) {
      // Keep the gate interaction available even when the canvas lost keyboard focus.
      e.preventDefault();
      e.stopPropagation();
      if (!e.repeat) $('interact').click();
    } else if (e.type === 'keydown' && e.code === 'KeyE' && $('interact').hidden) {
      e.preventDefault();
      e.stopPropagation();
      if (!e.repeat) aimInput('laser');
    }
  }

  let bossBar, bossFill, bossStars, bossStatus, bossCaption, lastGraze = 0;
  function bossState(live, hp, maximum, phase, life, grazes, label, learned, cooldown, bossName='琪露诺', moonLearned=false, moonCD=0) {
    if (!bossBar) return;
    if (typeof life === 'number') updateHpUI(life, 3);
    iceWait = cooldown; moonWait = moonCD;
    controls.moon.hidden = !moonLearned;
    setAction(controls.moon, moonCD, 4, '宵暗月光弹', !moonLearned || amount < SKILL_COST || moonCD>.001, false);
    controls.ice.hidden = !learned;
    setAction(controls.ice, cooldown, 3.5, '冰锥', !learned || amount < SKILL_COST || cooldown > .001, false);
    if (inside()) updateRoomActions();
    setBattleTrack(live ? tracks[bossName] : undefined);
    bossBar.hidden = !live;
    if (!live) { lastGraze = 0; return; }
    bossBar.querySelector('strong').textContent = bossName;
    bossBar.classList.toggle('dusk',bossName==='露米娅');
    const gate = bossName === '红美铃' || roomMode === 'fight';
    bossBar.classList.toggle('gate',gate);
    bossFill.style.width = (100 * clamp(hp / maximum))+'%';
    const spent = clamp(Math.floor((phase-1)/2),3);
    bossStars.textContent = '★'.repeat(3-spent) + (gate ? '☆'.repeat(spent) : '');
    bossStatus.textContent = (gate ? phase+'/6  ' : '') + 'GRAZE '+grazes;
    if (grazes > lastGraze) bossStatus.animate?.([{color:'#fff',transform:'scale(1.09)'},{transform:'scale(1)'}],230);
    lastGraze = grazes;
    if (label && bossCaption.textContent!==label)
      bossCaption.animate?.([{transform:'translateX(18px)',opacity:0},{transform:'translateX(0)',opacity:1}],260);
    bossCaption.textContent = label;
  }

  function makeUI() {
    root = document.createElement('div');
    root.id = 'combatHUD';
    root.hidden = true;
    const buttons = Object.keys(names).map(action =>
      '<button type="button" class="combat-action combat-'+action+'" data-cast="'+action+'" title="'+tips[action]+'">'+
      '<span class="combat-ring" aria-hidden="true"></span><svg aria-hidden="true" focusable="false" viewBox="0 0 24 24">'+icons[action]+'</svg>'+
      '<span class="combat-name">'+names[action]+'</span><kbd>'+keys[action]+'</kbd><span class="combat-time" aria-hidden="true"></span></button>').join('');
    root.innerHTML =
      '<div class="combat-gauge" role="meter" aria-label="魔理莎生命值与灵力 P 点" aria-valuemin="0" aria-valuemax="200" aria-valuenow="200">' +
        '<div class="combat-hp-row">' +
          '<span class="combat-hp-tag">HP</span>' +
          '<span class="combat-hp-stars">' +
            ('<span class="combat-hp-star">' + starHeartSvg + '</span>').repeat(3) +
          '</span>' +
          '<span class="combat-hp-num">3/3</span>' +
          '<button type="button" class="combat-heal-btn" title="星光治愈魔法：消耗 '+HEAL_COST+' P 恢复 1 点生命 (快捷键 H)" hidden>治愈</button>' +
        '</div>' +
        '<div class="combat-p-read"><i aria-hidden="true">P</i><b>200</b><small>/ 200</small><span class="p-cost-note">火花 -'+SPARK_COST+'</span></div>' +
        '<div class="combat-p-track" aria-hidden="true"><span class="is-ready"><i></i></span><span class="is-ready"><i></i></span></div>' +
        '<div class="combat-auto-row"><button type="button" class="combat-auto-btn is-on" aria-pressed="true" title="开关自动瞄准与自动射击 (快捷键 T)">自射:开 (T)</button><span class="combat-lock-status">自瞄待命</span></div>' +
      '</div>' +
      '<div class="combat-lock-tag" hidden></div>' +
      '<div class="combat-freeze-veil" hidden></div>' +
      '<button type="button" class="combat-freeze-prompt" hidden><b>❄ 已被冰冻！</b><small>连按按键或点击加速挣脱</small><span class="combat-freeze-bar"><i></i></span></button>' +
      '<div class="combat-actions" role="group" aria-label="八卦炉战斗技能">'+buttons+'</div>' +
      '<div class="combat-declare" role="status" hidden><span>恋符</span><strong>「极限火花」</strong></div>';
    folio = document.createElement('div');
    folio.className = 'combat-folio';
    folio.hidden = true;
    folio.innerHTML =
      '<button type="button" data-indoor-cast="potion" title="投掷攻击魔药 (Z)">魔药</button>' +
      '<button type="button" data-indoor-cast="book"><span></span><small></small></button>' +
      '<button type="button" data-indoor-cast="cycle" title="切换藏书 (U)">U 换</button>';
    [potionBtn, bookBtn, cycleBtn] = folio.children;
    folio.addEventListener('click', e => {
      const button = e.target.closest('[data-indoor-cast]');
      if (!button || button.disabled || button.hidden || folio.hidden || !inside() || !available()) return;
      send('combat', button.dataset.indoorCast);
      $('canvas').focus({preventScroll:true});
    });
    root.appendChild(folio);
    $('game').appendChild(root);
    controls = Object.fromEntries([...root.querySelectorAll('[data-cast]')].map(b => [b.dataset.cast, b]));
    controls.rainbow.hidden = controls.wind.hidden = controls.ice.hidden = controls.moon.hidden = true;
    bossBar = document.createElement('section');
    bossBar.className = 'cirno-hud';
    bossBar.hidden = true;
    bossBar.innerHTML = '<header><strong>琪露诺</strong><span class="stars"></span><small></small></header><div class="cirno-hp"><i></i></div><div class="marisa-health"><button class="boss-track-button" type="button" aria-expanded="false" aria-label="切换 B 站原曲" hidden>B 站原曲</button></div><p aria-live="polite"></p><span class="boss-track-credit" role="status" hidden></span><div class="boss-track-player" hidden><div><a rel="noopener" target="_blank"></a><small>无声时点播放器内的播放键</small></div></div>';
    root.appendChild(bossBar);
    bossFill = bossBar.querySelector('i');
    bossStars = bossBar.querySelector('.stars');
    bossStatus = bossBar.querySelector('small');
    bossCaption = bossBar.querySelector('p');
    trackCredit = bossBar.querySelector('.boss-track-credit');
    trackButton = bossBar.querySelector('.boss-track-button');
    trackPlayer = bossBar.querySelector('.boss-track-player');
    trackButton.addEventListener('click', openOriginalTrack);
    gauge = root.querySelector('.combat-gauge');
    number = gauge.querySelector('.combat-p-read b');
    tracksEls = [...gauge.querySelectorAll('.combat-p-track span')];
    fill = [...gauge.querySelectorAll('.combat-p-track i')];
    hpStars = [...gauge.querySelectorAll('.combat-hp-star')];
    hpNum = gauge.querySelector('.combat-hp-num');
    healBtn = gauge.querySelector('.combat-heal-btn');
    healBtn.addEventListener('click', () => aimInput('heal'));
    autoBtn = gauge.querySelector('.combat-auto-btn');
    autoBtn.addEventListener('click', () => aimInput('autofire'));
    lockStatus = gauge.querySelector('.combat-lock-status');
    lockTag = root.querySelector('.combat-lock-tag');
    freezeVeil = root.querySelector('.combat-freeze-veil');
    freezePrompt = root.querySelector('.combat-freeze-prompt');
    freezeTime = freezePrompt.querySelector('small');
    freezeFill = freezePrompt.querySelector('.combat-freeze-bar i');
    freezePrompt.addEventListener('pointerdown', e => { e.preventDefault(); aimInput('struggle'); });
    banner = root.querySelector('.combat-declare');
    for (const [action, btn] of Object.entries(controls)) {
      btn.addEventListener('pointerdown', e => {
        if (e.button !== 0 || !available() || btn.disabled) return;
        e.preventDefault();
        if (action === 'press') {
          if (buttonHold !== null) return;
          buttonHold = e.pointerId;
          btn.setPointerCapture(e.pointerId);
          startPress(e.pointerId);
        } else aimInput(action);
        $('canvas').focus({preventScroll:true});
      });
      btn.addEventListener('click', e => {
        if (e.detail !== 0 || !available()) return;
        if (action === 'press') { startPress('keyboard'); stopPress('keyboard'); }
        else aimInput(action);
      });
      for (const name of ['lostpointercapture','pointercancel']) btn.addEventListener(name, e => stopPress(e.pointerId));
    }
    const canvas = $('canvas');
    canvas.addEventListener('pointerdown', e => {
      if (inside() || e.pointerType === 'touch' || $('game').classList.contains('touch-mode') || !available()) return;
      if (e.button === 0) startPress(e.pointerId);
      else if (e.button === 2) { e.preventDefault(); aimInput('laser'); }
    });
    canvas.addEventListener('contextmenu', e => { if (available()) e.preventDefault(); });
    for (const name of ['pointerup','pointercancel']) window.addEventListener(name, e => stopPress(e.pointerId), true);
    for (const name of ['keydown','keyup']) window.addEventListener(name, handleKey, true);
    for (const name of ['blur','orientationchange']) window.addEventListener(name, reset);
    document.addEventListener('visibilitychange', () => {
      if (document.hidden) reset();
      syncBattleMusic();
    });
    const watcher = new MutationObserver(() => {
      if (!available()) reset();
      syncBattleMusic();
    });
    watcher.observe($('modal'), {attributes:true, attributeFilter:['open']});
    watcher.observe($('game'), {attributes:true, attributeFilter:['hidden','data-screen']});
    watcher.observe($('loading'), {attributes:true, attributeFilter:['hidden']});
  }
  function bind(callback) {
    if (send !== callback) {
      if (root) setBattleTrack(undefined);
      reset();
    }
    send = callback;
    sound = typeof soundOn === 'undefined' ? true : !!soundOn;
    if (!root) makeUI();
  }
  function setEquipped(eq) {
    if (!controls || !eq || inside()) return;
    if (controls.laser) controls.laser.hidden = eq.laser === false;
    if (controls.spark) controls.spark.hidden = eq.spark === false;
    if (controls.rainbow && eq.rainbow === false) controls.rainbow.hidden = true;
  }
  return {bind, state, bossState, event, reset, setEquipped, indoor};
})();
