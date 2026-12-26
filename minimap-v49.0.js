'use strict';

window.MiniMapHUD = (() => {
  const REGION_NAMES = {
    forest: '魔法森林',
    lake: '雾之湖',
    shrine: '博丽神社',
    ridge: '妖怪之山',
    valley: '河谷原野'
  };
  const SCALES = [220, 420], LOCAL_SCALES = [34, 72];
  // X/Z centres and floor footprints from scarlet_interior.tscn and feast.tscn.
  const HALL = [
    [0,-5,15,20],[-11.5,-9,8,8],[11.5,-9,8,8],[-12.8,-19,3.6,12],
    [12.8,-19,3.6,12],[-13,-29.5,6,9],[12.5,-26.5,7,3],[0,-20,4.4,10],
    [-6.1,-21.15,7.8,7.7],[6,-26.9,7.6,16.2],[12.8,-33.5,10,11],[-20.71,-28.73,9.34,8.16]
  ];
  let indoor = null, outdoorRegion = '', indoorZoom = 0;
  const range = () => indoor ? LOCAL_SCALES[indoorZoom] : SCALES[scaleIdx];
  let dock, canvas, ctx, regionEl, badgeEl, coordEl, toggleBtn, zoomBtn;
  let collapsed = false;
  let scaleIdx = 0;
  let atlasImg = null;
  let atlasReady = false;
  let geo = null;
  let player = { x: -3275, z: 1050, yaw: 0 };
  let enemies = [];
  let rafId = 0;
  let visible = false;

  function ensureUI() {
    if (dock) return;
    const game = document.getElementById('game');
    if (!game) return;
    try {
      collapsed = JSON.parse(localStorage.getItem('gx-minimap-collapsed') || 'false') === true;
    } catch { collapsed = false; }

    dock = document.createElement('aside');
    dock.id = 'miniMapDock';
    dock.setAttribute('aria-label', '实时小地图');
    dock.innerHTML =
      '<div class="mm-head">' +
        '<div class="mm-region"><span class="mm-dot-live" aria-hidden="true"></span><b id="mmRegion">魔法森林</b></div>' +
        '<span class="mm-enemy-badge" id="mmEnemyBadge" hidden>0</span>' +
        '<button type="button" class="mm-btn" id="mmToggle" title="收起或展开小地图 (Shift + M)" aria-expanded="true">收起</button>' +
      '</div>' +
      '<div class="mm-body"><div class="mm-body-inner">' +
        '<div class="mm-stage" id="mmStage" title="点击打开全境游览地图">' +
          '<canvas id="mmCanvas" width="384" height="384"></canvas>' +
          '<span class="mm-compass n">N</span><span class="mm-compass s">S</span>' +
          '<span class="mm-compass w">W</span><span class="mm-compass e">E</span>' +
          '<button type="button" class="mm-zoom" id="mmZoom" title="切换小地图视野半径">220m</button>' +
        '</div>' +
        '<div class="mm-foot"><span id="mmCoord">X 0 · Z 0</span><small id="mmStatus">周边平静</small></div>' +
      '</div></div>' +
      '<button type="button" class="mm-quest-bar" id="mmQuestBar" title="点击打开任务详情与指引">' +
        '<span class="mm-quest-head"><b id="mmQuestTitle">★ 主线 · 调查异变</b><small>详情 ▸</small></span>' +
        '<span class="mm-quest-sub" id="mmQuestSub">正在同步任务目标…</span>' +
      '</button>';
    game.appendChild(dock);

    canvas = dock.querySelector('#mmCanvas');
    ctx = canvas.getContext('2d');
    regionEl = dock.querySelector('#mmRegion');
    badgeEl = dock.querySelector('#mmEnemyBadge');
    coordEl = dock.querySelector('#mmCoord');
    toggleBtn = dock.querySelector('#mmToggle');
    zoomBtn = dock.querySelector('#mmZoom');

    applyCollapsed();

    toggleBtn.addEventListener('click', e => {
      e.stopPropagation();
      toggle();
    });
    zoomBtn.addEventListener('click', e => {
      e.stopPropagation();
      if (indoor) indoorZoom = (indoorZoom + 1) % LOCAL_SCALES.length;
      else scaleIdx = (scaleIdx + 1) % SCALES.length;
      zoomBtn.textContent = range() + 'm';
      draw();
    });
    dock.querySelector('#mmStage').addEventListener('click', () => {
      if(indoor) document.getElementById('gameMap')?.click();
      else if(playing()&&!dlg.open) gameBound?.('atlas',0);
    });
    dock.querySelector('#mmQuestBar')?.addEventListener('click', e => {
      e.stopPropagation();
      document.getElementById('questPanel')?.click();
    });

    window.addEventListener('keydown', e => {
      if (e.altKey || e.ctrlKey || e.metaKey || e.repeat) return;
      if (/^(INPUT|SELECT|TEXTAREA)$/.test(e.target?.tagName || '')) return;
      const g = document.getElementById('game');
      const dlg = document.getElementById('modal');
      if (!g || g.hidden || g.dataset.screen!=='play' || dlg?.open) return;
      if (e.code === 'KeyM' && e.shiftKey) {
        e.preventDefault();
        toggle();
      }
    });

    // Load terrain relief image and geography trail data
    atlasImg = new Image();
    atlasImg.onload = () => { atlasReady = true; draw(); };
    atlasImg.src = 'assets/atlas-v3.webp';
    if (typeof loadAtlas === 'function') {
      loadAtlas().then(data => { geo = data; draw(); }).catch(() => {});
    } else {
      fetch('assets/geography-v3.json').then(r => r.json()).then(data => { geo = data; draw(); }).catch(() => {});
    }
  }

  function applyCollapsed() {
    if (!dock) return;
    dock.classList.toggle('is-collapsed', collapsed);
    toggleBtn.textContent = collapsed ? '展开' : '收起';
    toggleBtn.setAttribute('aria-expanded', String(!collapsed));
    document.getElementById('game')?.classList.toggle('minimap-collapsed', collapsed);
  }

  function toggle() {
    collapsed = !collapsed;
    try { localStorage.setItem('gx-minimap-collapsed', JSON.stringify(collapsed)); } catch {}
    applyCollapsed();
    if (!collapsed) startLoop();
    else stopLoop();
  }

  function startLoop() {
    if (rafId || collapsed || !visible) return;
    const tick = () => {
      rafId = 0;
      if (!visible || collapsed) return;
      draw();
      if (!indoor && enemies.length > 0) rafId = requestAnimationFrame(tick);
    };
    rafId = requestAnimationFrame(tick);
  }

  function stopLoop() {
    if (rafId) {
      cancelAnimationFrame(rafId);
      rafId = 0;
    }
  }

  function setVisible(on) {
    ensureUI();
    visible = !!on;
    if (dock) dock.hidden = !visible;
    if (visible && !collapsed) startLoop();
    else stopLoop();
  }

  function setRegion(idOrName) {
    ensureUI();
    if (!regionEl) return;
    outdoorRegion = REGION_NAMES[idOrName] || idOrName || '幻想乡';
    if (!indoor) regionEl.textContent = outdoorRegion;
  }

  function setPosition(x, z, yaw) {
    ensureUI();
    player.x = Number(x) || 0;
    player.z = Number(z) || 0;
    player.yaw = Number(yaw) || 0;
    if (!indoor) {
      updateCoords(player);
      if (visible && !collapsed) draw();
    }
  }

  function updateCoords(position) {
    if (coordEl) coordEl.textContent = 'X ' + Math.round(position.x) + ' · Z ' + Math.round(position.z);
  }

  // Park the world position, enemies and zoom while the local physics scene runs.
  function setIndoor(snapshot) {
    if (!indoor && !snapshot) return;
    ensureUI();
    if (snapshot?.room !== indoor?.room) {
      stopLoop();
      regionEl.textContent = ({mansion:'红魔馆',library:'大图书馆',feast:'宴会礼厅'})[snapshot?.room] || outdoorRegion || '幻想乡';
    }
    indoor = snapshot;
    zoomBtn.textContent = range() + 'm';
    updateCoords(indoor || player);
    updateRadar(indoor ? indoor.radar || [] : enemies);
  }

  function floorPlan(cx, cy, k) {
    ctx.save();
    ctx.translate(cx - indoor.x * k, cy - indoor.z * k);
    ctx.scale(k, k);
    ctx.fillStyle = '#463745';
    ctx.strokeStyle = '#cbad86';
    ctx.lineWidth = 2 / k;
    if (indoor.room === 'library') {
      for (const radius of [34.7, 29, 17]) {
        ctx.beginPath();
        ctx.arc(0, 0, radius, 0, 2*Math.PI);
        if (radius === 34.7) ctx.fill();
        ctx.stroke();
        ctx.strokeStyle = '#825a60';
      }
    } else {
      const tiles = indoor.room === 'feast' ? [[0,0,46,94]] : HALL;
      for (const [x,z,w,h] of tiles) ctx.strokeRect(x-w/2,z-h/2,w,h);
      for (const [x,z,w,h] of tiles) ctx.fillRect(x-w/2,z-h/2,w,h);
    }
    ctx.restore();
  }

  function setRadar(data) {
    ensureUI();
    let list = data;
    if (typeof data === 'string') {
      try { list = JSON.parse(data); } catch { list = []; }
    }
    enemies = Array.isArray(list) ? list : [];
    if (!indoor) updateRadar(enemies);
  }

  function updateRadar(contacts) {
    const hostileList = contacts.filter(e => Array.isArray(e) && e.length >= 3 && e[2] <= 2);
    const count = hostileList.length;
    if (badgeEl) {
      badgeEl.hidden = count === 0;
      badgeEl.textContent = String(count);
    }
    const statusEl = dock?.querySelector('#mmStatus');
    if (statusEl) {
      const hasBoss = hostileList.some(e => e[2] === 2);
      const hasTalk = contacts.some(e => Array.isArray(e) && e[2] === 7);
      const hasCircle = contacts.some(e => Array.isArray(e) && (e[2] === 3 || e[2] === 4));
      statusEl.textContent = hasBoss ? '强敌接近！' : (count > 0 ? '敌影 ' + count + ' 处' : (hasTalk ? '附近可交谈' : (hasCircle ? '附近有魔法阵' : '周边平静')));
      statusEl.style.color = hasBoss ? '#ff8a95' : (count > 0 ? '#ffc7a8' : (hasTalk ? '#91f2b2' : (hasCircle ? '#9ee9ff' : '#9eb2a8')));
    }
    if (visible && !collapsed) {
      draw();
      if (!indoor && count > 0) startLoop();
    }
  }

  function draw() {
    if (!ctx || !canvas || collapsed) return;
    const w = canvas.width, h = canvas.height;
    const cx = w * 0.5, cy = h * 0.5;
    const radiusPx = Math.min(w, h) * 0.48;
    const observer = indoor || player;
    const viewMeters = range();
    const pxPerM = radiusPx / viewMeters;

    ctx.clearRect(0, 0, w, h);
    ctx.fillStyle = '#0b1918';
    ctx.fillRect(0, 0, w, h);

    // Terrain relief texture aligned with world coordinates
    if (indoor) floorPlan(cx, cy, pxPerM);
    else if (atlasReady && geo && Array.isArray(geo.bounds)) {
      const [west, north, east, south] = geo.bounds;
      const worldW = east - west, worldH = south - north;
      const dx = cx - (player.x - west) * pxPerM;
      const dy = cy - (player.z - north) * pxPerM;
      ctx.save();
      ctx.globalAlpha = 0.86;
      ctx.drawImage(atlasImg, dx, dy, worldW * pxPerM, worldH * pxPerM);
      ctx.restore();
      ctx.fillStyle = 'rgba(7, 18, 18, 0.14)';
      ctx.fillRect(0, 0, w, h);
    }

    // Main trail road
    if (!indoor && geo && Array.isArray(geo.line) && geo.line.length > 1) {
      ctx.save();
      ctx.beginPath();
      for (let i = 0; i < geo.line.length; i++) {
        const sx = cx + (geo.line[i][0] - player.x) * pxPerM;
        const sy = cy + (geo.line[i][1] - player.z) * pxPerM;
        if (i === 0) ctx.moveTo(sx, sy);
        else ctx.lineTo(sx, sy);
      }
      ctx.strokeStyle = 'rgba(246, 217, 146, 0.55)';
      ctx.lineWidth = 3;
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      ctx.stroke();
      ctx.restore();
    }

    // Radar concentric rings & subtle crosshairs
    ctx.save();
    ctx.strokeStyle = 'rgba(232, 206, 140, 0.24)';
    ctx.lineWidth = 1.5;
    for (const frac of [0.38, 0.72, 1.0]) {
      ctx.beginPath();
      ctx.arc(cx, cy, radiusPx * frac, 0, Math.PI * 2);
      ctx.stroke();
    }
    ctx.strokeStyle = 'rgba(255, 245, 220, 0.10)';
    ctx.beginPath();
    ctx.moveTo(cx, 12); ctx.lineTo(cx, h - 12);
    ctx.moveTo(12, cy); ctx.lineTo(w - 12, cy);
    ctx.stroke();
    ctx.restore();

    // Landmark pins from geography origins
    if (!indoor && geo && Array.isArray(geo.origins)) {
      const labels = ['森林', '雾之湖', '神社'];
      ctx.save();
      ctx.font = '600 18px sans-serif';
      ctx.textAlign = 'center';
      for (let i = 0; i < geo.origins.length; i++) {
        const [ox, oz] = geo.origins[i];
        const sx = cx + (ox - player.x) * pxPerM;
        const sy = cy + (oz - player.z) * pxPerM;
        if (sx < -24 || sx > w + 24 || sy < -24 || sy > h + 24) continue;
        ctx.fillStyle = '#ffe5a3';
        ctx.strokeStyle = '#1b2c25';
        ctx.lineWidth = 2.5;
        ctx.beginPath();
        ctx.arc(sx, sy, 5, 0, Math.PI * 2);
        ctx.fill();
        ctx.stroke();
        ctx.fillStyle = 'rgba(255, 244, 210, 0.92)';
        ctx.fillText(labels[i] || '', sx, sy - 10);
      }
      ctx.restore();
    }

    // Enemies as glowing red dots (and boss pulsing red diamonds)
    const pulse = 0.5 + 0.5 * Math.sin(performance.now() * 0.0065);
    const rim = radiusPx - 18;
    for (const e of (indoor ? indoor.radar || [] : enemies)) {
      if (!Array.isArray(e) || e.length < 3) continue;
      let rx = (e[0] - observer.x) * pxPerM;
      let ry = (e[1] - observer.z) * pxPerM;
      const distance = Math.hypot(rx, ry);
      const clamped = distance > rim;
      if (clamped) {
        const s = rim / distance;
        rx *= s;
        ry *= s;
      }
      const ex = cx + rx, ey = cy + ry;
      const kind = e[2];
      if (kind === 7) {
        // A revived boss is available to talk, not a hostile radar contact.
        const s = clamped ? 0.86 : 1;
        ctx.save(); ctx.translate(ex, ey); ctx.scale(s, s);
        ctx.beginPath();
        ctx.moveTo(-5.5, -6.3); ctx.lineTo(5.5, -6.3);
        ctx.quadraticCurveTo(8.3, -6.3, 8.3, -3.5); ctx.lineTo(8.3, 2);
        ctx.quadraticCurveTo(8.3, 4.8, 5.5, 4.8); ctx.lineTo(-1.5, 4.8);
        ctx.lineTo(-5.1, 7.7); ctx.lineTo(-4.7, 4.8); ctx.lineTo(-5.5, 4.8);
        ctx.quadraticCurveTo(-8.3, 4.8, -8.3, 2); ctx.lineTo(-8.3, -3.5);
        ctx.quadraticCurveTo(-8.3, -6.3, -5.5, -6.3); ctx.closePath();
        ctx.fillStyle='#91f2b2'; ctx.fill();
        ctx.strokeStyle='#063923'; ctx.lineWidth=1.6; ctx.stroke(); ctx.fillStyle='#063923';
        for(const x of [-4,0,4]){ctx.beginPath();ctx.arc(x,-.7,1.1,0,Math.PI*2);ctx.fill()}
        ctx.restore();
      } else if (kind === 6) {
        // World chest marker (mimics disguised identically until opened)
        ctx.save();
        ctx.fillStyle = 'rgba(255, 224, 92, 0.25)';
        ctx.beginPath();
        ctx.arc(ex, ey, 7.5, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = '#ffd54a';
        ctx.strokeStyle = '#382204';
        ctx.lineWidth = 1.6;
        ctx.beginPath();
        ctx.moveTo(ex, ey - 4.8);
        ctx.lineTo(ex + 4.8, ey);
        ctx.lineTo(ex, ey + 4.8);
        ctx.lineTo(ex - 4.8, ey);
        ctx.closePath();
        ctx.fill();
        ctx.stroke();
        ctx.restore();
      } else if (kind === 5) {
        // Tracked quest golden star beacon
        const qr = 10.5 + pulse * 2.4;
        ctx.save();
        ctx.fillStyle = 'rgba(255, 218, 74, ' + (0.30 + pulse * 0.25).toFixed(2) + ')';
        ctx.beginPath();
        ctx.arc(ex, ey, qr + 6, 0, Math.PI * 2);
        ctx.fill();
        ctx.beginPath();
        for (let k = 0; k < 8; k++) {
          const ang = -Math.PI * 0.5 + k * Math.PI * 0.25;
          const rad = k % 2 === 0 ? qr : qr * 0.42;
          const px = ex + Math.cos(ang) * rad;
          const py = ey + Math.sin(ang) * rad;
          if (k === 0) ctx.moveTo(px, py);
          else ctx.lineTo(px, py);
        }
        ctx.closePath();
        ctx.fillStyle = '#ffe055';
        ctx.fill();
        ctx.strokeStyle = '#382204';
        ctx.lineWidth = 2.2;
        ctx.stroke();
        ctx.restore();
      } else if (kind === 3 || kind === 4) {
        // Teleport magic circle (3=unactivated cyan, 4=activated golden hexagram)
        const r = kind === 4 ? 9.5 : 7.5;
        const col = kind === 4 ? '#ffd966' : '#5ad6ff';
        ctx.save();
        ctx.fillStyle = kind === 4 ? 'rgba(255, 217, 102, ' + (0.24 + pulse * 0.22).toFixed(2) + ')' : 'rgba(90, 214, 255, 0.22)';
        ctx.beginPath();
        ctx.arc(ex, ey, r + 4.5, 0, Math.PI * 2);
        ctx.fill();
        ctx.strokeStyle = col;
        ctx.lineWidth = 2.4;
        ctx.beginPath();
        ctx.arc(ex, ey, r, 0, Math.PI * 2);
        ctx.stroke();
        ctx.fillStyle = '#fff9e6';
        ctx.beginPath();
        ctx.arc(ex, ey, 3.2, 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();
      } else if (kind === 2) {
        // Boss marker: pulsing crimson diamond
        const r = 9.5 + pulse * 2.5;
        ctx.save();
        ctx.fillStyle = 'rgba(255, 32, 66, ' + (0.28 + pulse * 0.28).toFixed(2) + ')';
        ctx.beginPath();
        ctx.arc(ex, ey, r + 6, 0, Math.PI * 2);
        ctx.fill();
        ctx.beginPath();
        ctx.moveTo(ex, ey - r);
        ctx.lineTo(ex + r, ey);
        ctx.lineTo(ex, ey + r);
        ctx.lineTo(ex - r, ey);
        ctx.closePath();
        ctx.fillStyle = '#ff1f42';
        ctx.fill();
        ctx.strokeStyle = '#fff3c4';
        ctx.lineWidth = 2.2;
        ctx.stroke();
        ctx.restore();
      } else {
        const r = (kind === 1 ? 6.6 : 5.2) * (clamped ? 0.85 : 1);
        ctx.save();
        if (kind === 1) {
          ctx.fillStyle = 'rgba(255, 58, 76, ' + (0.24 + pulse * 0.28).toFixed(2) + ')';
          ctx.beginPath();
          ctx.arc(ex, ey, r + 5.5 + pulse * 2.2, 0, Math.PI * 2);
          ctx.fill();
        }
        ctx.fillStyle = '#29070d';
        ctx.beginPath();
        ctx.arc(ex, ey, r + 1.8, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = kind === 1 ? '#ff2f45' : '#ff5263';
        ctx.beginPath();
        ctx.arc(ex, ey, r, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = 'rgba(255, 224, 228, 0.85)';
        ctx.beginPath();
        ctx.arc(ex - r * 0.28, ey - r * 0.28, r * 0.28, 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();
      }
    }

    // Player vision cone & golden heading arrow at center
    const fx = -Math.sin(observer.yaw);
    const fy = -Math.cos(observer.yaw);
    const angle = Math.atan2(fy, fx);
    ctx.save();
    ctx.translate(cx, cy);
    ctx.rotate(angle + Math.PI * 0.5);
    const cone = ctx.createRadialGradient(0, 0, 2, 0, -24, 48);
    cone.addColorStop(0, 'rgba(95, 247, 255, 0.36)');
    cone.addColorStop(1, 'rgba(95, 247, 255, 0)');
    ctx.fillStyle = cone;
    ctx.beginPath();
    ctx.moveTo(0, 0);
    ctx.arc(0, 0, 78, -Math.PI * 0.5 - 0.45, -Math.PI * 0.5 + 0.45);
    ctx.closePath();
    ctx.fill();

    ctx.beginPath();
    ctx.moveTo(0, -24);
    ctx.lineTo(15.5, 14);
    ctx.lineTo(0, 6);
    ctx.lineTo(-15.5, 14);
    ctx.closePath();
    ctx.fillStyle = '#77faff';
    ctx.fill();
    ctx.strokeStyle = '#163051';
    ctx.lineWidth = 2.4;
    ctx.stroke();
    ctx.restore();

    ctx.save();
    ctx.translate(cx,cy);
    ctx.strokeStyle='rgba(255,245,209,.80)';
    ctx.lineWidth=3;
    for (let n=0; n<36; n++) {
      ctx.beginPath();
      ctx.moveTo(0,radiusPx);
      ctx.lineTo(0,radiusPx-(n%9===0 ? 16 : n%3===0 ? 9 : 4));
      ctx.stroke();
      ctx.rotate(Math.PI/18);
    }
    ctx.restore();

    // Subtle vignette frame inside canvas
    const vig = ctx.createRadialGradient(cx, cy, radiusPx * 0.72, cx, cy, Math.max(w, h) * 0.72);
    vig.addColorStop(0, 'rgba(0,0,0,0)');
    vig.addColorStop(1, 'rgba(4,10,12,0.44)');
    ctx.fillStyle = vig;
    ctx.fillRect(0, 0, w, h);
  }

  function setQuestCard(title, sub) {
    ensureUI();
    const tEl = dock?.querySelector('#mmQuestTitle');
    const sEl = dock?.querySelector('#mmQuestSub');
    // The pennant replaces the old star prefix. Keep the bearing and destination together.
    if (tEl && title) tEl.textContent = title.replace(/^★\s*/, '');
    if (sEl && sub !== undefined) {
      const parts = sub.split(' · ');
      sEl.textContent = parts.length < 3 ? sub : parts.slice(0, -1).join(' · ') + '\n' + parts.at(-1);
    }
  }

  return { setVisible, setRegion, setPosition, setRadar, setIndoor, setQuestCard, toggle };
})();
