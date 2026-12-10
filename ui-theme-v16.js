'use strict';
// v0.16 UI themes. Applies html[data-ui], builds the in-game menu drawer for touch
// play and turns combat events into a screen flash and a short vibration.
const UITheme = (() => {
  const KEY = 'ui-theme-v16';
  const NAMES = {stg: '原作', note: '手账', wa: '和风', classic: '经典'};
  const HINTS = {stg: '白字描边、符卡宣言与八卦炉魔法阵', note: '魔理莎的笔记本、贴纸与手写字', wa: '木牌、绘马、御札与八卦炉', classic: 'v0.15 的魔法阵图标'};
  // [original element id, icon, label]
  const PROXIES = [
    ['gameMap', 'map', '地图'], ['photoCapture', 'photo', '留影'], ['dayLabel', 'clock', '昼夜'],
    ['cameraControl', 'camera', '视角'], ['distanceControl', 'expand', '镜头远近'], ['gameSettings', 'settings', '设置'],
    ['gameHelp', 'help', '操作说明']
  ];
  let theme = read();
  let drawer, shade, menuBtn, flash;
  document.documentElement.dataset.ui = theme;

  function read() {
    try { const v = localStorage.getItem(KEY); return NAMES[v] ? v : 'stg'; } catch (e) { return 'stg'; }
  }
  function current() { return theme; }
  function apply(next) {
    if (!NAMES[next]) next = 'stg';
    theme = next;
    document.documentElement.dataset.ui = next;
    try { localStorage.setItem(KEY, next); } catch (e) {}
    paintDrawer();
  }
  function icon(name) { return 'url(assets/ui/' + (theme === 'classic' ? 'stg' : theme) + '/' + name + '.webp)'; }
  function label(id, fallback) {
    const el = document.getElementById(id);
    const text = el && el.textContent.trim();
    return text && text.length <= 6 ? text : fallback;
  }
  function paintDrawer() {
    if (!drawer) return;
    drawer.querySelector('.drawer-head small').textContent = '界面 · ' + NAMES[theme];
    drawer.querySelectorAll('[data-proxy]').forEach(b => {
      const [id, ic, fallback] = PROXIES.find(p => p[0] === b.dataset.proxy);
      b.querySelector('i').style.setProperty('--emblem', icon(ic));
      b.querySelector('span').textContent = id === 'dayLabel' || id === 'cameraControl' ? label(id, fallback) : fallback;
    });
  }
  function open(on) {
    drawer.classList.toggle('open', on);
    shade.classList.toggle('open', on);
    menuBtn.setAttribute('aria-expanded', String(on));
    if (on) paintDrawer();
  }
  function build() {
    const game = document.getElementById('game');
    const tools = document.querySelector('#worldHUD .hud-tools');
    if (!game || !tools || drawer) return;
    menuBtn = document.createElement('button');
    menuBtn.id = 'hudMenu';
    menuBtn.className = 'chip';
    menuBtn.setAttribute('aria-label', '菜单');
    menuBtn.setAttribute('aria-expanded', 'false');
    menuBtn.innerHTML = '<span>菜单</span>';
    tools.appendChild(menuBtn);
    shade = document.createElement('div');
    shade.id = 'drawerShade';
    drawer = document.createElement('aside');
    drawer.id = 'hudDrawer';
    drawer.setAttribute('aria-label', '菜单');
    drawer.innerHTML = '<div class="drawer-head"><b>幻想乡巡游</b><small></small><button type="button" aria-label="关闭菜单">✕</button></div>' +
      '<div class="drawer-grid">' + PROXIES.map(([id]) => '<button type="button" data-proxy="' + id + '"><i aria-hidden="true"></i><span></span></button>').join('') + '</div>' +
      '<div class="drawer-foot"><button type="button" class="theme-next">换界面风格</button><button type="button" class="leave">返回起点选择</button></div>';
    game.appendChild(shade);
    game.appendChild(drawer);
    flash = document.createElement('div');
    flash.id = 'hitFlash';
    game.appendChild(flash);
    menuBtn.addEventListener('click', e => { e.stopPropagation(); open(!drawer.classList.contains('open')); });
    shade.addEventListener('pointerdown', () => open(false));
    drawer.querySelector('.drawer-head button').onclick = () => open(false);
    drawer.querySelectorAll('[data-proxy]').forEach(b => b.onclick = () => {
      open(false);
      document.getElementById(b.dataset.proxy)?.click();
    });
    drawer.querySelector('.theme-next').onclick = () => {
      const order = ['stg', 'note', 'wa', 'classic'];
      apply(order[(order.indexOf(theme) + 1) % order.length]);
      toast('界面风格 · ' + NAMES[theme]);
    };
    drawer.querySelector('.leave').onclick = () => { open(false); document.getElementById('leaveGame')?.click(); };
    paintDrawer();
  }
  function toast(text) {
    const t = document.getElementById('toast');
    if (!t) return;
    t.textContent = text;
    t.classList.add('show');
    clearTimeout(toast.timer);
    toast.timer = setTimeout(() => t.classList.remove('show'), 1800);
  }
  // Settings row HTML and its binding, used by app settings().
  function settingsRow() {
    return '<div class="set-line"><div>界面风格<small id="uiThemeHint">' + HINTS[theme] + '</small></div><select id="uiTheme" aria-label="界面风格">' +
      Object.entries(NAMES).map(([k, v]) => '<option value="' + k + '">' + v + '</option>').join('') + '</select></div>';
  }
  function bindSettings() {
    const sel = document.getElementById('uiTheme');
    if (!sel) return;
    sel.value = theme;
    sel.onchange = e => { apply(e.target.value); const h = document.getElementById('uiThemeHint'); if (h) h.textContent = HINTS[theme]; };
  }
  // Combat feedback from the engine.
  function combatEvent(name) {
    if (!flash) return;
    if (name === 'pichuun') {
      flash.className = '';
      void flash.offsetWidth;
      flash.className = 'go';
      try { navigator.vibrate?.([70, 40, 120]); } catch (e) {}
    } else if (name === 'break' || name === 'defeat') {
      flash.className = '';
      void flash.offsetWidth;
      flash.className = 'soft';
      try { navigator.vibrate?.(name === 'defeat' ? [40, 30, 40, 30, 90] : 35); } catch (e) {}
    }
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', build); else build();
  return {apply, current, settingsRow, bindSettings, combatEvent, names: NAMES};
})();
