// Presentation only. Commands, keys and pointer capture stay in the existing handlers.
(() => {
  const game = document.getElementById('game');
  const query = ':is(.hud-tools,.flight-shortcuts,.vertical,#combatHUD,#hudDrawer) button, #mountControl,#sideSeat,#mmToggle,#mmZoom,#mmQuestBar,#interact';
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  const pressed = new Map();
  game.addEventListener('pointerdown', e => {
    const button = e.target.closest(query);
    if (!button || button.disabled || reduced.matches) return;
    pressed.set(e.pointerId,button);
    button.classList.add('orbit-down');
  }, true);

  function release(e) {
    const button = pressed.get(e.pointerId);
    if (!button) return;
    pressed.delete(e.pointerId);
    button.classList.remove('orbit-down');
    if (e.type !== 'pointerup' || reduced.matches || !button.offsetWidth) return;
    const box = button.getBoundingClientRect();
    const bounds = game.getBoundingClientRect();
    const size = Math.min(box.width,box.height);
    const ring = document.createElement('i');
    ring.className = 'orbit-wave';
    ring.setAttribute('aria-hidden','true');
    Object.assign(ring.style, {width:size+'px',height:size+'px',
      left:box.left-bounds.left+(box.width-size)/2+'px',top:box.top-bounds.top+(box.height-size)/2+'px'});
    game.append(ring);
    ring.addEventListener('animationend', () => ring.remove(), {once:true});
    setTimeout(() => ring.remove(), 650);
  }
  for (const type of ['pointerup','pointercancel']) window.addEventListener(type,release,true);
  window.addEventListener('blur', () => {
    pressed.forEach(button => button.classList.remove('orbit-down'));
    pressed.clear();
  });

  // The HUD may be built lazily after loading a save. Do not depend on callback order.
  function mount() {
    const actions = game.querySelector('.combat-actions');
    if (!actions) return false;
    const buttons = [...actions.querySelectorAll('[data-cast]')];
    for (const b of buttons) b.setAttribute('aria-label', b.title);
    const place = () => {
      let i = 0;
      for (const b of buttons) {
        if (b.dataset.cast !== 'press' && !b.hidden) b.dataset.orbit = ++i;
      }
    };
    place();
    new MutationObserver(place).observe(actions,{attributes:true,subtree:true,attributeFilter:['hidden']});
    return true;
  }
  if (!mount()) {
    const observer = new MutationObserver(() => { if (mount()) observer.disconnect(); });
    observer.observe(game,{childList:true});
  }
})();
