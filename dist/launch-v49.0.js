'use strict';
(() => {
 const game = $('#game'), loading = $('#loading'), box = loading.querySelector('.loading-box');
 const credits = $('#releaseCredits');
 if(credits && window.ResizeObserver){
  new ResizeObserver(()=>loading.style.setProperty('--credits-height',credits.offsetHeight+'px')).observe(credits);
 }
 const notes = [
  ['prologue/p6.jpg','乘风而行','骑扫帚时切换横坐，可以放慢飞行速度，欣赏沿途的风景。'],
  ['portraits/cirno/serious_full.jpg','破冰之法','被琪露诺冻住时，连续点按挣脱，尽快恢复行动。'],
  ['portraits/aya/serious_full.jpg','擦弹的时机','让弹幕掠过淡蓝色的擦弹范围，避开中心判定点，就能回复 P 点。'],
  ['portraits/rumia/serious_full.jpg','夜间索敌','在自动射击旁开启自动锁定。多个目标在视野内时，点按切换即可换敌。']
 ];
 const still = document.createElement('div'), tip = document.createElement('div');
 still.className = 'travel-still';
 tip.className = 'travel-note';
 loading.prepend(still);
 box.prepend(tip);
 tip.innerHTML = '<small></small><strong></strong><span></span>';
 let pick = Math.floor(Math.random()*notes.length), timer;
 function paint(){
  const card = notes[pick];
  still.style.backgroundImage = 'url("assets/'+card[0]+'")';
  tip.children[0].textContent = 'TRAVEL    /    0'+(pick+1);
  tip.children[1].textContent = card[1];
  tip.children[2].textContent = card[2];
  pick = (pick+1)%notes.length;
  loading.classList.add('show-note');
  timer = setTimeout(()=>{
   loading.classList.remove('show-note');
   timer = setTimeout(paint,410);
  },5400);
 }
 function loadingChanged(){
  clearTimeout(timer);
  if (loading.hidden){
   loading.classList.remove('show-note');
   still.style.backgroundImage = '';
  } else paint();
 }
 new MutationObserver(loadingChanged).observe(loading,{attributeFilter:['hidden']});
 loadingChanged();

 // Keep the primary touch gesture available to the canvas. Browsers gate fullscreen
 // and the orientation lock behind activation, even in a standalone web app.
 let trying = false;
 async function landscape(){
  if(trying || !matchMedia('(pointer:coarse)').matches || dlg.open) return;
  trying = true;
  try {
   if(!document.fullscreenElement && document.documentElement.requestFullscreen)
    await document.documentElement.requestFullscreen({navigationUI:'hide'});
   await screen.orientation?.lock?.('landscape');
  } catch {
   try { await screen.orientation?.lock?.('landscape'); } catch {}
  } finally {trying=false}
 }
 const rotate = document.createElement('button');
 rotate.id = 'rotateHint';
 rotate.textContent = '请将手机横放  ·  点此尝试横屏';
 document.body.append(rotate);
 rotate.onclick = landscape;
 document.addEventListener('pointerup',landscape,{capture:true,once:true});
 if(matchMedia('(pointer:coarse)').matches) screen.orientation?.lock?.('landscape')?.catch(()=>{});

 // Use a separate modal so cancelling exit preserves any open inventory or settings.
 const exit = document.createElement('dialog');
 exit.id = 'confirmExit';
 exit.setAttribute('aria-labelledby','exitTitle');
 exit.innerHTML = '<h2 id="exitTitle">真的要退出游戏吗？</h2><button autofocus>继续游戏</button><button>确认退出</button>';
 document.body.append(exit);
 const [stay,quit] = exit.querySelectorAll('button');
 stay.onclick = () => exit.close();
 exit.addEventListener('close',()=>{
  syncPause();
  if(!dlg.open) $('#canvas').focus({preventScroll:true});
 });
 function promptExit(){
  if($('#game').hasAttribute('data-atlas')){gameBound?.('atlas_close',0);return true}
  if(exit.open){exit.close();return true}
  resetDrive();
  CombatHUD.reset();
  if(document.pointerLockElement) document.exitPointerLock();
  $('#exitTitle').textContent = '真的要退出游戏吗？';
  exit.showModal();
  syncPause();
  return true;
 }
 window.touhouNativeBack = window.Genso.exitGame = promptExit;
 const arm = () => {
  if(!history.state?.travelGuard) {
   try {history.pushState({travelGuard:true},'',location.href)} catch {}
  }
 };
 let leaving = false;
 addEventListener('pointerdown',arm,{once:true,capture:true});
 addEventListener('keydown',arm,{once:true,capture:true});
 addEventListener('popstate',()=>{
  if(leaving)return;
  arm();
  promptExit();
 });
 quit.onclick = () => {
  if(inGame && gameBound){
   gameBound('exit_save',0);
   if(!Genso.last_save_ok){$('#exitTitle').textContent='存档失败，请返回重试';return}
  }
  leaving = true;
  exit.close();
  if(document.fullscreenElement)document.exitFullscreen().catch(()=>{});
  // Return to a referring page when available. Regular tabs cannot close themselves.
  if(history.state?.travelGuard && history.length>2) history.go(-2);
  else if(window.opener) window.close();
  setTimeout(()=>{
   leaving = false;
   if(inGame && playing()) leave();
   else if(inGame || !loading.hidden) location.reload();
   else toast('请关闭当前标签页退出游戏。');
  },300);
 };

 let toggle,cycle,auto;
 function command(action){
  if(playing() && !dlg.open && !exit.open && !auto?.disabled) gameBound?.('combat',action);
 }
 function button(name,action,hint){
  const b = document.createElement('button');
  b.type = 'button';
  b.className = name;
  b.title = hint;
  b.setAttribute('aria-label',hint);
  b.onclick = () => {command(action);$('#canvas').focus({preventScroll:true})};
  auto.parentNode.append(b);
  return b;
 }
 function controls(on=true,count=0,index=0){
  if(!toggle?.isConnected){
   auto = $('.combat-auto-btn');
   if(!auto) return;
   auto.title = '自动射击 (T)';
   toggle = button('lock-toggle','autolock','自动锁定 (I)');
   toggle.innerHTML = '<svg viewBox="0 0 96 96" aria-hidden="true"><circle cx="48" cy="41" r="28" fill="#15203366"/><path d="M48 6v11M48 65v11M13 41h11M72 41h11M39 39V33a9 9 0 0 1 18 0v6" fill="none"/><path fill="white" stroke="none" fill-rule="evenodd" d="M34 37h28v19H34zM48 40a4 4 0 0 0-2 7.5V52h4v-4.5a4 4 0 0 0-2-7.5"/></svg>';
   cycle = button('lock-cycle','switch_lock','切换锁定目标 (Tab)');
   cycle.innerHTML = '<svg viewBox="0 0 96 96" aria-hidden="true"><circle cx="48" cy="41" r="30" fill="#15203366"/><path d="M30 34h34l-9-9M66 48H32l9 9" fill="none"/></svg>';
  }
  toggle.setAttribute('aria-pressed',String(!!on));
  toggle.dataset.label = on?'锁定·开':'锁定·关';
  toggle.disabled = auto.disabled;
  cycle.hidden = !(on && count>1 && index>0);
  cycle.dataset.label = '切换 '+index+'/'+count;
 }
 Genso.lockState = controls;
 const bind = Genso.bind;
 Genso.bind = cb => {bind(cb);controls()};
 window.addEventListener('keydown',e=>{
  if(e.key==='Escape' && (!dlg.open || exit.open)){
   e.preventDefault();e.stopImmediatePropagation();
   if(!e.repeat) promptExit();
  } else if(playing() && !dlg.open && !exit.open && !e.ctrlKey && !e.altKey && !e.metaKey && ['KeyI','Tab'].includes(e.code)){
   e.preventDefault();e.stopImmediatePropagation();
   if(!e.repeat) command(e.code==='Tab'?'switch_lock':'autolock');
  }
 },true);
})();
