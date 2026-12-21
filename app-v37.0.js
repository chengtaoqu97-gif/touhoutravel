'use strict';
const $ = (s) => document.querySelector(s);
const glyphs = {
 bag:'<path d="M8 7V5a4 4 0 0 1 8 0v2M6 7h12l2 14H4L6 7Zm2 7h8v4H8z"/>',
 camera:'<path d="M4 7h5l1-2h4l1 2h5v12H4Z"/><circle cx="12" cy="13" r="3"/>',
 bearing:'<path d="m12 3 5 15-5-3-5 3 5-15Z"/>',
 pot:'<path d="M4 12h16c0 5-2 7-8 7s-8-2-8-7Zm2-2h12M8 7c2-2-2-3 0-5m4 5c2-2-2-3 0-5m4 5c2-2-2-3 0-5"/>',
 vial:'<path d="M9 3h6m-5 0v6l-5 8q-1 4 3 4h8q4 0 3-4l-5-8V3M7 14h10"/>',
 compass:'<circle cx="12" cy="12" r="9"/><path d="m16.1 7.9-2.6 5.6-5.6 2.6 2.6-5.6Z"/>',
 book:'<path d="M3 4.5q5-1.8 9 1 4-2.8 9-1v14q-5-1.6-9 1.4-4-3-9-1.4Z"/><path d="M12 5.5v14"/>',
 volume:'<path d="m3 9 4.2.1L12 5v14l-4.8-4.1L3 15Z"/><path d="M16 8c2.3 2 2.3 6 0 8m3-11c4 4 4 10 0 14"/>',
 muted:'<path d="m3 9 4.2.1L12 5v14l-4.8-4.1L3 15Z"/><path d="m17 9 5 6m0-6-5 6"/>',
 settings:'<path d="m9.5 3-.6 2.2-2 .9-2.1-.6-2.1 3.6 1.6 1.7v2.3l-1.6 1.7 2.1 3.6 2.1-.6 2 .9.6 2.2h4.8l.7-2.2 2-.9 2.1.6 2.1-3.6-1.6-1.7v-2.3l1.6-1.7-2.1-3.6-2.1.6-2-.9-.7-2.2Z"/><circle cx="12" cy="12" r="3.1"/>',
 expand:'<path d="M4 9V4h5m6 0h5v5M4 15v5h5m6 0h5v-5"/>',sun:'<circle cx="12" cy="12" r="4"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.5 1.5m11 11L19 19M5 19l1.5-1.5m11-11L19 5"/>',moon:'<path d="M20 14A8.9 8.9 0 0 1 10 3a9 9 0 1 0 10 11Z"/>',
 play:'<path d="M6.5 4.3q0-.9.9-.4l12 7.1q1.5 1 0 2l-12 7q-.9.5-.9-.5Z"/>',scroll:'<path d="M5 4h13a2 2 0 0 1 2 2v11m-15-13a2 2 0 1 0 0 4h2V6a2 2 0 1 0-4 0m4 1v11a2.5 2.5 0 0 0 2.5 2.5H19a2.5 2.5 0 0 0 2.5-2.5v-1H11v1a2.5 2.5 0 0 1-2 2.4"/><path d="M10 9h6m-6 3h6"/>',layers:'<path d="m12 3 9 5-9 5-9-5Zm-9 9 9 5 9-5M3 16l9 5 9-5"/>',check:'<path d="m5 12 4.5 4.5L19 7"/>', mushroom:'<path d="M2 13.2C2 7.5 6.8 3.7 12 3.7S22 8 22 13.2q-4 2.7-10 2.7T2 13.2Z"/><path d="m10.2 15.8-.8 5h5.2l-.8-5m-7.5-5.4 1-.9m4.3-2 .7.3m3.4 2.5.8.5"/>', waves:'<path d="M2 7q2.5 2.6 5 0t5 0t5 0t5 0M2 12q2.5 2.6 5 0t5 0t5 0t5 0M2 17q2.5 2.6 5 0t5 0t5 0t5 0"/>',torii:'<path d="M2 4q10 3.6 20 0l-.8 2q-9.2 3.3-18.4 0ZM3 11h18M7 7l-1 14m11-14 1 14M12 8v3"/>', x:'<path d="m6 6 12 12M18 6 6 18"/>',pc:'<rect x="2" y="3" width="20" height="14" rx="2"/><path d="M12 17v4m-4 0h8"/>',phone:'<rect x="6" y="2" width="12" height="20" rx="2"/><path d="M10 5h4m-3 14h2"/>',apple:'<path d="M12 8q-5-4-8 1c-3 7 3.5 15 8 12 5 3 11-6 8-12-2-4-5-4-8-1Zm0 0q-1-4 3-6m-3 5q-4 0-5-4 4-.6 5 4Z"/>',back:'<path d="m14.5 5-7 7 7 7"/>',help:'<circle cx="12" cy="12" r="9"/><path d="M9.3 9q0-3 3-3c3.5 0 3.5 3.7 1 5.2-1 .7-1.3 1-1.3 2.5m0 3h.01"/>',download:'<path d="M12 3v12m-5-5 5 5 5-5M4 16v4h16v-4"/>'
};
$('#symbols').innerHTML=Object.entries(glyphs).map(([key,path])=>'<symbol id="i-'+key+'" viewBox="0 0 24 24">'+path+'</symbol>').join('');
const icon=(name)=>'<svg class="icon" aria-hidden="true" viewBox="0 0 24 24"><use href="#i-'+name+'"/></svg>';
document.querySelectorAll('i[data-icon]').forEach(el=>{el.outerHTML=icon(el.dataset.icon)});
const scenes=[
 {id:'forest',name:'魔法森林',en:'Forest of Magic',symbol:'mushroom',desc:'树影深处浮着孢子与紫阳花，暖光从古木之间洒进湿润的林径。',note:'枝叶遮蔽天日，孢子在湿润的空气中飘浮。《东方求闻史纪》记载，魔法使会利用林中生长的蘑菇。顺着林径向湖边走，即可前往雾之湖。',game:'林间材料会重新生长。材料中有 70% 是蘑菇，米色、红色、蓝色和彩虹色的权重依次为 40%、25%、25%、10%。树枝上也能找到苹果与梨。',size:'森林腹地位于湖西南，属于全境 12 × 10 公里的连续地形。小径、植被和建筑尺寸为本作估算。',links:[['《东方求闻史纪》魔法森林','https://thwiki.cc/东方求闻史纪/魔法森林/中日对照']]},
 {id:'lake',name:'雾之湖',en:'Misty Lake',symbol:'waves',desc:'金色芦滩围着澄蓝的双叶湖。傍晚的群山与流云倒映在水面上。',note:'妖怪之山脚下的溪流注入湖中，白日的湖面常有雾气。《东方求闻史纪》以绕湖步行约一小时以内描述湖的规模。《妖精大战争》中也能见到森林与湖之间的往返路线。',game:'在左岸寻找木制告示牌，与它互动可看见湖心的巨蛙。平时每次青蛙出现，也有 0.5% 的机会由一只三米巨蛙代替。沿南岸小径向西进入魔法森林，向东经山道和石阶可达博丽神社。',size:'湖区由起伏岸线、浅滩与林木小岛构成，水面约占湖区的 70%，岸地约占 30%。湖岸线与山体高度均为本作估算。',links:[['《东方求闻史纪》雾之湖','https://thwiki.cc/东方求闻史纪/雾之湖/中日对照'],['《妖精大战争》路线','https://thwiki.cc/妖精大战争#BOSS']]},
 {id:'shrine',name:'博丽神社',en:'Hakurei Shrine',symbol:'torii',desc:'穿过朱红鸟居，敲响参道右侧的太鼓，开启弹幕音游「神乐之夜」。',note:'博丽神社位于幻想乡极东，坐落在与外界相接的边界。自山坡拾级而上，穿过鸟居和参道，木造拜殿与赛钱箱出现在视野中。',game:'从湖畔向东登上石阶，可抵达参道。走近拜殿前的铃绳可摇铃，移近赛钱箱可投入赛钱。沿横向石径可前往手水舍、仓院和茶亭。绕到拜殿东侧可走进居所的缘侧与连廊。',size:'采用 1 单位＝1 米。庭院台地约 98 × 114 米。参照《东方三月精》《东方茨歌仙》和东方 MMD 舞台对神社境内的演绎，按人体尺度设计生活院落。',links:[['一迅社 · 世界设定','https://www.ichijinsha.co.jp/special/toho/world/index.html'],['《东方求闻史纪》博丽神社','https://thwiki.cc/东方求闻史纪/博丽神社/中日对照'],['原作建筑图像索引','https://thwiki.cc/博丽神社#结构与造型'],['NuKasa · 博麗神社 mk2','https://seiga.nicovideo.jp/seiga/im6465125']]}
];
const materials=[
 ['米色普通蘑菇','食材','健康鲜美，适合炖火锅。','#decba1'],['红色帽蘑菇','炼药材料','赤红的菌盖，常用于调制药剂。','#ed8b70'],['蓝色帽蘑菇','炼药材料','湖蓝色菌盖，可用作炼药原料。','#8fc7ec'],['彩虹色奇幻蘑菇','稀有炼药材料','菌盖闪着虹光的珍稀蘑菇。','#c4a6e5'],['苹果','林间果实','枝头成熟的夏日苹果。','#e99b88'],['梨','林间果实','清甜多汁的树生果实。','#c3d17f']];
const androidApp = /TouhouTravelAndroid\//.test(navigator.userAgent);
let chosen=0,device=(androidApp||matchMedia('(pointer:coarse)').matches)?'mobile':'desktop',opened='',inGame=false,gameBound=null,engine=null,cacheReady=androidApp;
const get=(k,f)=>{try{return JSON.parse(localStorage.getItem('gx-'+k))??f}catch{return f}};
const save=(k,v)=>{try{localStorage.setItem('gx-'+k,JSON.stringify(v))}catch{}};
const normalizeQuality=value=>['auto','high','balanced','low'].includes(value)?value:'auto';
let rasterSize='';
let quality=normalizeQuality(get('quality','auto')),sensitivity=get('sensitivity',1),actualGraphicsTier=null;
device=get('controls-v23',device);
function picture(i,full=false){return 'assets/'+scenes[i].id+(full&&i!==1?'-full':'')+'.webp'}
const dlg=$('#modal');
function modal(kind,tag,title,body){
 if(inGame)resetDrive();
 opened=kind;
 $('#modalContent').innerHTML='<span class="modal-tag">'+tag+'</span><h2>'+title+'</h2>'+body;
 if(!dlg.open){
  if(document.pointerLockElement)document.exitPointerLock();
  dlg.showModal();
  syncPause();
 }
 dlg.scrollTop=0;
}
const close=()=>{if(dlg.open)dlg.close()};
dlg.addEventListener('close',()=>{
 if(dlg.open)return;
 opened='';
 syncPause();
 if(!prologueActive)$('#canvas').focus({preventScroll:true});
});
$('.close-modal').onclick=close;dlg.onclick=e=>{if(e.target===dlg)close()};
let toastTimer;function toast(t){$('#toast').textContent=t;$('#toast').classList.add('show');clearTimeout(toastTimer);toastTimer=setTimeout(()=>$('#toast').classList.remove('show'),3200)}
function notes(){const s=scenes[chosen];modal('notes','FIELD NOTES','场景手记 · '+s.name,'<img class="modal-photo" src="'+picture(chosen)+'" alt="'+s.name+'"><p>'+s.note+'</p><h3>探索线索</h3><p>'+s.game+'</p><h3>尺度与原作参考</h3><p>'+s.size+'</p><div class="source-links">'+s.links.map(([t,u])=>'<a target="_blank" rel="noopener" href="'+u+'">'+t+'</a>').join('')+'</div>')}
function guide(){modal('guide','FIELD GUIDE','采集图鉴','<p>魔法森林的菌菇与枝头果实。</p><div class="book-grid">'+materials.map(([n,t,d,c],i)=>'<article class="book-card"><span class="book-icon" style="--tint:'+c+'">'+icon(i<4?'mushroom':'apple')+'</span><div><b>'+n+'</b><small>'+t+'</small><p>'+d+'</p></div></article>').join('')+'</div>')}
const AMBIENT_GAIN=0.030;
let rhythmActive=false;
let audioCtx,ambientGain,soundOn=get('audio-v8',true);
function updateAmbient(){
 if(ambientGain)ambientGain.gain.setTargetAtTime(soundOn&&playing()&&!document.hidden&&!document.getElementById('game').classList.contains('scarlet-library')?AMBIENT_GAIN:0,audioCtx.currentTime,.3);
}
function unlockAudio(){
 if(!soundOn)return;
 try{
  if(!audioCtx){
   audioCtx=new AudioContext();
   ambientGain=audioCtx.createGain();
   ambientGain.gain.value=0;
   ambientGain.connect(audioCtx.destination);
   const len=audioCtx.sampleRate*5,buffer=audioCtx.createBuffer(1,len,audioCtx.sampleRate);
   const samples=buffer.getChannelData(0);
   let value=0;
   for(let i=0;i<len;i++)samples[i]=value=(value+.045*(Math.random()*2-1))/1.06;
   const edge=Math.min(Math.round(audioCtx.sampleRate*.04),len>>1);
   for(let i=0;i<edge;i++){
    const fade=i/edge;
    samples[i]*=fade;
    samples[len-1-i]*=fade;
   }
   const source=audioCtx.createBufferSource(),filter=audioCtx.createBiquadFilter();
   source.buffer=buffer;
   source.loop=true;
   filter.type='lowpass';
   filter.frequency.value=540;
   source.connect(filter).connect(ambientGain);
   source.start();
   setInterval(()=>{if(playing()&&soundOn&&!document.hidden&&!$('#game').classList.contains('scarlet-library')&&Math.random()>.58)tone(1400+Math.random()*760,.18,.006,true)},5200);
  }
  if(audioCtx.state!=='running')audioCtx.resume().catch(()=>{});
 }catch{/* Godot music remains independently available. */}
}
function setAudio(){
 soundOn=!soundOn;
 save('audio-v8',soundOn);
 if(soundOn)unlockAudio();
 updateAmbient();
 gameBound?.('audio',soundOn);CombatHUD.event('audio',soundOn);
 toast(soundOn?'游戏声音已开启':'游戏声音已关闭');
}
function tone(freq,dur,volume,bird=false){if(!audioCtx||!soundOn)return;const t=audioCtx.currentTime,o=audioCtx.createOscillator(),g=audioCtx.createGain();o.frequency.setValueAtTime(freq,t);if(bird)o.frequency.exponentialRampToValueAtTime(freq*1.45,t+dur*.5);g.gain.setValueAtTime(.0001,t);g.gain.exponentialRampToValueAtTime(volume,t+.03);g.gain.exponentialRampToValueAtTime(.0001,t+dur);o.connect(g);g.connect(audioCtx.destination);o.start(t);o.stop(t+dur+.02)}
// The first gesture unlocks Web Audio. Canvas buttons play through Godot.
document.addEventListener('pointerdown',()=>{unlockAudio();updateAmbient()},{capture:true,once:true});
document.addEventListener('keydown',()=>{unlockAudio();updateAmbient()},{capture:true,once:true});
document.addEventListener('click',e=>{
 if(!e.isTrusted||!e.target.closest?.('button:not(:disabled)')||!soundOn)return;
 unlockAudio();
 tone(930,.082,.036);
},true);
async function toggleFullscreen(){
 try{
  if(document.fullscreenElement)await document.exitFullscreen();
  else await document.documentElement.requestFullscreen();
 }catch{
  const b=$('#fullscreen');
  if(b)b.textContent='浏览器不支持';
 }
}
document.addEventListener('fullscreenchange',()=>{
 const b=$('#fullscreen');
 if(b)b.textContent=document.fullscreenElement?'退出全屏':'进入全屏';
 scheduleSize();
});
const cacheName='gensokyo-summer-v37.0';
const safeBoot=new URLSearchParams(location.search).get('safe')==='1';
const bootPath='world/boot-v37.0.json';
let partsPromise,inflatePromise,bootFailure,bootTimer;
function withRepair(path){
 const url=new URL(path,document.baseURI);
 url.searchParams.set('repair',Date.now().toString(36));
 return url.href;
}
async function cachedFiles(){
 try {return await caches.open(cacheName)} catch {return null}
}
async function fetchResource(path){
 const cache=await cachedFiles();
 const hit=await cache?.match(path).catch(()=>null);
 if(hit?.ok)return hit;
 return fetch(path);
}
async function readPart(path,decode){
 const cache=await cachedFiles();
 const hit=await cache?.match(path).catch(()=>null);
 if(hit?.ok&&!safeBoot){
  try{return await decode(hit)}catch{await cache.delete(path).catch(()=>{})}
 }
 let last;
 for(let i=0;i<3;i++){
  const ctrl=new AbortController(),timeout=setTimeout(()=>ctrl.abort(),45000);
  try{
   const retry=safeBoot||i>0||!!hit;
   const r=await fetch(retry?withRepair(path):path,{signal:ctrl.signal,cache:retry?'no-store':'default'});
   if(!r.ok)throw Error('HTTP '+r.status);
   const value=await decode(r);
   if(hit&&cache&&value.raw){
    try{await cache.put(path,new Response(value.raw))}catch{}
   }
   return value;
  }catch(err){
   last=err;
   if(i<2){
    $('#loadText').textContent='正在重试下载 · '+(i+1)+'/2';
    await new Promise(done=>setTimeout(done,350*(i+1)));
   }
  }finally{clearTimeout(timeout)}
 }
 throw Error('资源下载失败 '+path.split('/').pop()+' · '+last.message);
}
function parts(){
 if(!partsPromise)partsPromise=readPart(bootPath,async r=>{
  const list=await r.json();
  for(const name of ['world/game-v26.0.wasm','world/summer-v37.0.pck']){
   const items=list[name];
   if(!Array.isArray(items)||!items.length||!items.every(p=>/^world\/[a-z0-9.-]+\.bin$/.test(p.url)&&p.plain>0&&p.size>0&&p.hash?.length===64))throw Error('资源清单损坏');
  }
  return list;
 }).catch(e=>{partsPromise=null;throw e});
 return partsPromise;
}
async function inflate(raw){
 if(!safeBoot&&typeof DecompressionStream==='function'){
  const stream=new Blob([raw]).stream().pipeThrough(new DecompressionStream('gzip'));
  return new Uint8Array(await new Response(stream).arrayBuffer());
 }
 if(!inflatePromise)inflatePromise=new Promise((ok,no)=>{
  const s=document.createElement('script');
  s.onload=ok;s.onerror=()=>{inflatePromise=null;no(Error('无法载入兼容解压组件'))};
  s.src='vendor/fflate-0.8.2.js';document.head.append(s);
 });
 await inflatePromise;
 return window.fflate.gunzipSync(raw);
}
function loadPart(part){
 return readPart(part.url,async r=>{
  const raw=new Uint8Array(await r.arrayBuffer());
  if(raw.byteLength!==part.size)throw Error('分片不完整');
  if(globalThis.crypto?.subtle){
   const digest=new Uint8Array(await crypto.subtle.digest('SHA-256',raw));
   if(Array.from(digest,b=>b.toString(16).padStart(2,'0')).join('')!==part.hash)throw Error('分片校验失败');
  }
  const bytes=await inflate(raw);
  if(bytes.byteLength!==part.plain)throw Error('解压大小不匹配');
  return {bytes,raw};
 });
}
window.gensoAsset=async path=>{
 const list=(await parts())[path];
 if(!list)return fetchResource(path);
 let index=0;
 const stream=new ReadableStream({
  async pull(controller){
   try{
    const part=await loadPart(list[index++]);
    controller.enqueue(part.bytes);
    if(index===list.length)controller.close();
   }catch(err){controller.error(err);bootFailure?.(err)}
  }
 });
 return new Response(stream,{headers:{'Content-Type':path.endsWith('.wasm')?'application/wasm':'application/octet-stream'}});
};
async function cacheGame(){const b=$('#cacheButton'),status=$('#cacheStatus');b.disabled=true;try{const c=await caches.open(cacheName),list=await (await fetch('assets/resources-v37.0.json')).json();for(const [i,p] of list.entries()){if(status)status.textContent='正在下载 '+(i+1)+' / '+list.length;if(!await c.match(new URL(p,document.baseURI).href)){const r=await fetch(p);if(!r.ok)throw Error('资源下载失败');await c.put(new URL(p,document.baseURI).href,r)}}cacheReady=true;if(status)status.textContent='资源已保存在此浏览器';b.textContent='检查缓存';toast('游览资源已缓存')}catch{if(status)status.textContent='缓存未完成，请检查网络与浏览器存储空间。'}finally{b.disabled=false}}
function settings(){
 const saves=inGame?'<div class="set-line"><div>存档 · 当前档位 '+WebSaves.active()+'<small>三个档位，进度保存在当前浏览器</small></div><button class="small-btn" id="saveSlot">选择档位</button></div>':'';
 const encounters=inGame?['琪露诺 · 雾之湖','露米娅 · 宵暗的妖怪','射命丸文 · 传统的幻想记者'].map((label,i)=>{
  const name=['Cirno','Rumia','Aya'][i];
  return '<div class="set-line"><div>'+label+'<small id="'+name.toLowerCase()+'Rest"></small></div><button class="small-btn" id="revive'+name+'">立即复活</button></div>';
 }).join('')+'<p class="modal-small">室外首领战败后须先结束休养，再按各自的游戏内日程返回。</p>':'';
 modal('settings','EXPLORER SETTINGS · 0.37.0','探索设置',saves+
  '<div class="set-line"><div>游戏声音<small>原创夏日配乐、环境音与按键音</small></div><button class="small-btn" id="snd">'+(soundOn?'已开启':'已关闭')+'</button></div>'+
  '<div class="set-line"><div>全屏显示</div><button class="small-btn" id="fullscreen">'+(document.fullscreenElement?'退出全屏':'进入全屏')+'</button></div>'+
  '<div class="set-line"><div>操作方式<small>下次进入场景时应用</small></div><select aria-label="操作方式" id="device"><option value="desktop">键盘和鼠标</option><option value="mobile">触屏摇杆</option></select></div>'+
  '<div class="set-line"><div>渲染质量<small>'+(safeBoot?'兼容模式固定使用流畅画质，原偏好仍保留。':'电脑选择精致并手动选 2160p 可开启 4K。手机自动画布最高 1080p，帧率吃紧时会降低 3D 画质。')+'</small><small id="graphicsTier" hidden></small></div><select aria-label="渲染质量" id="quality"'+(safeBoot?' disabled':'')+'><option value="auto">自动</option><option value="high">精致</option><option value="balanced">均衡</option><option value="low">流畅</option></select></div>'+
  '<div class="set-line"><div>渲染分辨率<small id="renderPixels"></small></div><select aria-label="渲染分辨率" id="resolution"><option value="auto">随设备 · 720p / 1080p</option><option value="720">720p（极速流畅）</option><option value="1080">1080p</option><option value="1440">1440p</option><option value="2160">2160p</option></select></div>'+
  UITheme.settingsRow()+
  '<div class="set-line"><div>观察灵敏度</div><input aria-label="观察灵敏度" type="range" id="sens" min="0.4" max="2" step="0.1" value="'+sensitivity+'"></div>'+
  '<div class="set-line"><div>序幕漫画剧情</div><button class="small-btn" id="replayPrologue">重温序幕</button></div>'+
  '<div class="set-line"><div>探索手册</div><button class="small-btn" id="notes">场景手记</button><button class="small-btn" id="guide">采集图鉴</button></div>'+
  encounters+'<p class="modal-small">东方 Project 非商业同人游戏（非官方） · 原作：ZUN／上海アリス幻樂団 · 红美铃模型：<a href="https://bowlroll.net/file/90489" target="_blank" rel="noopener">アールビット／Greer</a> · 红美铃立绘：本项目作者</p>'+
  '<div class="set-line"><div>下载游览资源<small id="cacheStatus">'+(cacheReady?'资源已保存在此浏览器':'缓存引擎与场景，加快再次进入')+'</small></div><button id="cacheButton" class="small-btn">'+(cacheReady?'检查缓存':'下载资源')+'</button></div>'+
  '<p class="modal-small">《东方Project》原作属上海爱丽丝幻乐团。角色配布为 Tman-217 的《217式雾雨魔理沙 v1.2》。头发部件署名为 Tda、TechArts3D、saler1、RageXYZ、Smol-Hooman。<a target="_blank" rel="noopener" href="https://www.aplaybox.com/details/model/w38X9Trpspe8">模型配布页</a></p>');
 UITheme.bindSettings();
 $('#guide').onclick=guide;
 $('#notes').onclick=notes;
 if(inGame)$('#saveSlot').onclick=()=>{close();syncPause();gameBound?.('save',0)};
 $('#replayPrologue').onclick=()=>{close();openPrologue()};
 $('#fullscreen').onclick=toggleFullscreen;
 $('#resolution').value=detail;
 $('#resolution').onchange=e=>{detail=e.target.value;save('resolution-v3',detail);sizeCanvas()};
 sizeCanvas();
 $('#device').value=get('controls-v23',device);
 $('#device').onchange=e=>{save('controls-v23',e.target.value);if(!inGame)device=e.target.value};
 const qualitySelect=$('#quality');
 qualitySelect.value=safeBoot?'low':quality;
 refreshGraphicsTier();
 qualitySelect.onchange=e=>{
  if(safeBoot){e.target.value='low';return}
  quality=normalizeQuality(e.target.value);
  e.target.value=quality;
  save('quality',quality);
  gameBound?.('quality',quality);
 };
 $('#sens').oninput=e=>{sensitivity=+e.target.value;save('sensitivity',sensitivity);gameBound?.('sensitivity',sensitivity)};
 $('#snd').onclick=()=>{setAudio();$('#snd').textContent=soundOn?'已开启':'已关闭'};
 if(inGame)FlightPanel.refreshBossSetting();
 $('#cacheButton').onclick=cacheGame;
 if('caches'in window)caches.open(cacheName).then(async c=>{
  const list=await (await fetch('assets/resources-v37.0.json')).json();
  cacheReady=(await Promise.all(list.map(p=>c.match(new URL(p,document.baseURI).href)))).every(Boolean);
  if(cacheReady&&$('#cacheStatus')){$('#cacheStatus').textContent='资源已保存在此浏览器';$('#cacheButton').textContent='检查缓存'}
 }).catch(()=>{});
}

window.addEventListener('pagehide',()=>gameBound?.('save_rest',0));
document.addEventListener('visibilitychange',()=>{if(document.hidden)gameBound?.('save_rest',0)});
$('#gameSettings').onclick=settings;
function help(){modal('help','FREE CAMERA','步行与扫帚操作',device==='mobile'?'<p>左侧按下即为摇杆中心，右侧滑动观察；两指可以同时移动和转向。步行时用右侧按钮跑步和跳跃。骑上扫帚后用 ＋ / － 升降，贴近地面或水面可以收起扫帚。游泳时用 ＋ 上浮、－ 下潜。氧气耗尽会自动上浮。</p>':'<div class="meta-line"><span>移动</span><kbd>W A S D / 方向键</kbd></div><div class="meta-line"><span>观察方向</span><span>按住拖动鼠标</span></div><div class="meta-line"><span>跳跃 / 飞行升降</span><kbd>Space / Q</kbd></div><div class="meta-line"><span>游泳上浮 / 下潜</span><kbd>Space / Shift</kbd></div><div class="meta-line"><span>跑步 / 飞行加速</span><kbd>Shift</kbd></div><div class="meta-line"><span>上 / 下扫帚</span><kbd>R</kbd></div><div class="meta-line"><span>附近交互</span><kbd>E</kbd></div>');$('#modalContent').insertAdjacentHTML('beforeend','<p>八卦炉可在地面和空中使用。左键连射三枚星弹，达到 200 P 时改为五枚；成功擦弹额外回复 1 P。右键开关激光，轻点 Q 释放极限火花（100 P），按 H 施放星光治愈（50 P 恢复 1 点生命），按 M 收起/展开左上角小地图。生命值共 3 点且脱战不自动恢复，需通过食物、魔药、神社参拜或回复魔法恢复。</p><p>从白昼开始，每十分钟完成一次昼夜循环。用速度按钮切换悬停、巡航与疾飞。电脑按 V 切换人称，B 打开背包，J 打开飞行手记。第三人称可点视角旁的按钮调节镜头距离。沿小径即可游遍三地。</p>')}
$('#gameHelp').onclick=help;
let lightPreview=-1, clockPhase=1, roomName='outside', roomMode='outside', parkedTelemetry=null;
const phaseNames=['凌晨','大白天','黄昏','午夜'];
const lightPresets=[
 [-1,'compass','随时间','每十分钟完成一个昼夜'],
 [3,'sun','凌晨','东方初亮与浅蓝晨雾'],
 [0,'sun','大白天','晴空与清晰的移动树影'],
 [1,'sun','黄昏','金橙斜照与西侧火烧云'],
 [2,'moon','午夜','明月与柔和的蓝色阴影']
];
function updateLightButton(){
 const name=(roomName!=='outside'||lightPreview<0)?phaseNames[clockPhase]:lightPresets.find(p=>p[0]===lightPreview)[2];
 const label=$('#dayLabel');
 label.innerHTML=icon(name==='午夜'?'moon':'sun')+'<span>'+name+'</span>';
 label.setAttribute('aria-label',roomName==='outside'?'光影预览，当前'+name:'馆内时段，当前'+name);
}
function chooseLighting(){
 modal('lighting','LIGHTING','光影预览','<div class="light-options">'+
   lightPresets.map(([id,glyph,name,detail])=>
    '<button class="device '+(lightPreview===id?'selected':'')+'" data-light="'+id+
    '" aria-pressed="'+(lightPreview===id)+'">'+icon(glyph)+'<b>'+name+'</b><span>'+detail+'</span></button>'
   ).join('')+'</div>');
 document.querySelectorAll('[data-light]').forEach(el=>el.onclick=()=>{
   lightPreview=Number(el.dataset.light);
   gameBound?.('lighting',lightPreview);
   updateLightButton();
   close();
 });
}
$('#dayLabel').onclick=()=>roomName==='outside'?chooseLighting():toast('馆内与外界同步 · '+phaseNames[clockPhase]);
$('#photoCapture').onclick=()=>gameBound?.('photo',0);
function gameOptions(){return {scene:scenes[chosen].id,device,quality:safeBoot?'low':quality,low:safeBoot||quality==='low'||(quality==='auto'&&device==='mobile'),sensitivity,audio:soundOn,...FlightPanel.options()}}
function refreshGraphicsTier(){
 const el=$('#graphicsTier');
 if(!el)return;
 const names=['精致','均衡','流畅'];
 el.hidden=actualGraphicsTier===null;
 el.textContent=el.hidden?'':'当前渲染档位：'+names[actualGraphicsTier]+rasterSize;
}
function graphicsTier(tier,width,height){
 rasterSize=width&&height?' · 3D '+width+' × '+height:'';
 actualGraphicsTier=Number.isInteger(tier)&&tier>=0&&tier<3?tier:null;
 refreshGraphicsTier();
}
// Keep the outdoor controls mounted. Only the input destination, local radar
// and abilities change. Do not write room coordinates into the atlas or saves.
const roomTitles={library:'红魔馆 · 不动的大图书馆',feast:'红魔馆 · 宴会礼厅',mansion:'红魔馆 · 馆内'};
function scarletRoom(room){
 if(roomName===room)return;
 const game=$('#game'), inside=room!=='outside';
 roomName=room;
 game.classList.toggle('scarlet-library',room==='library');
 game.classList.toggle('scarlet-interior',inside);
 $('#gameLocation').textContent=roomTitles[room]||scenes[chosen].name;
 updateLightButton();
 $('#runTouch').disabled=false;
 resetDrive();
 UITheme.close();
 if(inside){
  $('#distancePanel').hidden=true;
  $('#distanceControl').setAttribute('aria-expanded','false');
 }
 updateAmbient();
}
function indoorHud(mode,json='{}'){
 let data;
 try{data=JSON.parse(json)||{}}catch{return}
 const active=mode!=='outside';
 if(active&&roomTitles[data.room])scarletRoom(data.room);
 if(!active)scarletRoom('outside');
 if(mode!==roomMode){
  roomMode=mode;
  $('#game').classList.toggle('scarlet-modal',mode==='modal');
  if(mode==='modal'){resetDrive();UITheme.close();FlightPanel.flightMode(false)}
 }
 CombatHUD.indoor(mode,data);
 if(active&&Number.isFinite(data.x)&&Number.isFinite(data.z)){
  MiniMapHUD.setIndoor(data);
  if(phaseNames[data.phase]&&clockPhase!==data.phase){
   clockPhase=data.phase;
   updateLightButton();
  }
  const readouts=$('.flight-readouts');
  const labels=readouts.querySelectorAll('small');
  if(!parkedTelemetry){
   parkedTelemetry=[labels[0].textContent,labels[1].textContent,$('#flightHeight').textContent,$('#flightSpeedValue').textContent];
   labels[0].textContent='高度';
   labels[1].textContent='移速';
  }
  $('#flightHeight').textContent=Math.round(data.y||0)+' m';
  $('#flightSpeedValue').textContent=Math.round((data.speed||0)*3.6)+' km/h';
 }else if(!active){
  MiniMapHUD.setIndoor(null);
  if(parkedTelemetry){
   const labels=$('.flight-readouts').querySelectorAll('small');
   [labels[0].textContent,labels[1].textContent,$('#flightHeight').textContent,$('#flightSpeedValue').textContent]=parkedTelemetry;
   parkedTelemetry=null;
  }
 }
}
window.Genso={
 scarletRoom,indoorHud,
 interior_mode(active){window.Genso.scarletRoom(active?'mansion':'outside')},

 graphicsTier,
 titleReady,startWorld,titleSettings:settings,exitGame,photoMode,ready:worldReady,
 slotInfo:()=>JSON.stringify(WebSaves.info()),
 last_save_ok:true,
 saveSlot:(slot,json)=>window.Genso.last_save_ok=FlightPanel.progress(json,slot),
 rhythmMode(active) {
  rhythmActive=active;
  $('#game').classList.toggle('rhythm-mode',active);
  setScreen(active?'rhythm':'play');
 },
 position:(x,z,yaw)=>{markPlayer(x,z,yaw);FlightPanel.updateHud(x,z,yaw);window.MiniMapHUD?.setPosition(x,z,yaw)},radar:data=>window.MiniMapHUD?.setRadar(data),dialogue(json){
  if(!window.GalgameUI){gameBound?.('dialogue_done','');return}
  setScreen('dialogue');
  GalgameUI.open(json,id=>{
   if(inGame)setScreen('play');
   gameBound?.('dialogue_done',id);
  });
 },
 spellCutin:(charId,spellName)=>window.GalgameUI?.showCutin(charId,spellName),touring:on=>showTourState(on),options:()=>JSON.stringify(gameOptions()),bind:cb=>{gameBound=cb;CombatHUD.bind(cb)},bossState:(...state)=>CombatHUD.bossState(...state),combatState:(...state)=>CombatHUD.state(...state),combatEvent:(...event)=>CombatHUD.event(...event),location:s=>{const i=scenes.findIndex(o=>o.id===s);if(i>=0){chosen=i;$('#gameLocation').textContent=scenes[i].name;window.MiniMapHUD?.setRegion(scenes[i].name)}else{const name=s==='ridge'?'妖怪之山':'河谷原野';$('#gameLocation').textContent=name;window.MiniMapHUD?.setRegion(name)}},hint:t=>{const b=$('#interact');b.hidden=!t;b.textContent=(device==='desktop'?'E · ':'')+t},message:toast,photo:data=>{
 const link=document.createElement('a');link.href='data:image/jpeg;base64,'+data;
 link.download='幻想乡留影-'+Date.now()+'.jpg';link.click();
 },
 progress:json=>{
  const ok=FlightPanel.progress(json);
  $('#game').classList.toggle('scarlet-studied',!!FlightPanel.state()?.patchouli_study?.learned);
  return window.Genso.last_save_ok=ok;
 },
 station:id=>FlightPanel.station(id),visit:(food,meds)=>FlightPanel.visit(food,meds),
 camera:first=>FlightPanel.camera(first),
 flightMode:mounted=>FlightPanel.flightMode(mounted),
 swimMode:active=>FlightPanel.swimMode(active),
 seatMode:side=>{
  const seat=$('#sideSeat');
  if(seat){seat.textContent=side?'跨坐':'横坐';seat.setAttribute('aria-pressed',String(side))}
  $('#flightSpeed').disabled=side;
  $('#boostTouch').disabled=side;
  $('#flightSpeed').textContent=side?'慢飞':['悬停','巡航','迅飞'][speedMode];
 },
 telemetry:(height,speed,remaining,effect,extra)=>FlightPanel.telemetry(height,speed,remaining,effect,extra),
 sfx:k=>{if(k==='bell'){[540,810,1360].forEach((n,i)=>tone(n,1.8-i*.3,.08/(i+1)))}else tone(1250,.3,.07)},
 clockPhase:phase=>{clockPhase=phase;updateLightButton()}
};
let scriptLoad;
let detail=get('resolution-v3','auto'), speedMode=0;
function targetPixels(width, height) {
 if(!safeBoot&&['720','1080','1440','2160'].includes(String(detail)))return Number(detail);
 // Respect the physical display and a fixed pixel budget on ultrawide and foldable screens.
 const short=Math.max(1,Math.min(width,height)),long=Math.max(1,Math.max(width,height));
 // The game budgets 3D rendering separately. Never put a 720p ceiling
 // beneath it. In particular 20:9 should yield 2400 x 1080, not 2147 x 966.
 const cap=safeBoot?Math.sqrt(960*540/(short*long)):
   device==='mobile'?Math.min(1080/short,2560/long):Math.sqrt(1920*1080/(short*long));
 const scale=Math.min(window.devicePixelRatio||1,cap);
 return scale*Math.min(short,long*9/16);
}
function loadEngine(){if(!scriptLoad)scriptLoad=new Promise((ok,no)=>{const s=document.createElement('script');s.src='world/game-v26.0.js';s.onload=ok;s.onerror=()=>{s.remove();scriptLoad=null;no(Error('无法载入 Godot 引擎'))};document.head.append(s)});return scriptLoad}
function recover(){
 const link=new URL(location.href);
 link.searchParams.set('safe','1');
 link.searchParams.set('repair',Date.now().toString(36));
 location.replace(link);
}
$('#recoverLoad').onclick=recover;
function failed(e){
 clearTimeout(bootTimer);
 setScreen('loading');
 $('#retryLoad').hidden=false;
 $('#loadText').textContent=(e?.message||'无法初始化三维场景')+'，可尝试兼容模式。';
 $('#recoverLoad').hidden=false;
 $('#progress').value=0;
}
async function boot(){
 const canvas=$('#canvas');
 const failedDownload=new Promise((_,reject)=>{bootFailure=reject});
 const preparing=(async()=>{
  const [,manifest]=await Promise.all([loadEngine(),parts()]);
  const fileSizes={};
  for(const [key,items] of Object.entries(manifest))fileSizes[key]=items.reduce((n,p)=>n+p.plain,0);
  engine=new Engine({
   fileSizes,executable:'world/game-v26.0',mainPack:'world/summer-v37.0.pck',
   canvas,canvasResizePolicy:0,focusCanvas:false,unloadAfterInit:true,
   onProgress:(v,t)=>{
    if(t>0&&bootFailure){
     $('#progress').value=Math.min(94,v/t*94);
     $('#loadText').textContent=v>=t?'正在构建森林与光影…':'载入连续地图 · '+Math.round(v/t*100)+'%';
    }
   },
   onExit:()=>{engine=null;gameBound=null},
   onAbort:()=>failed(Error('三维渲染已中断'))
  });
  sizeCanvas();
  await engine.startGame();
 })();
 try{await Promise.race([preparing,failedDownload])}finally{bootFailure=null}
}
$('#canvas').addEventListener('webglcontextlost',()=>failed(Error('图形资源不足或已中断')));
function sizeCanvas(){
 const rect=$('#game').getBoundingClientRect();
 if(!rect.width||!rect.height)return;
 const canvas=$('#canvas'),[w,h]=FlightInput.dimensions(rect.width,rect.height,targetPixels(rect.width,rect.height));
 if(canvas.width!==w)canvas.width=w;
 if(canvas.height!==h)canvas.height=h;
 const readout=$('#renderPixels');
 if(readout)readout.textContent=(inGame?'当前画布 ':'目标画布 ')+w+' × '+h;
}
let resizeFrame=0;
function scheduleSize(){
 if(!resizeFrame)resizeFrame=requestAnimationFrame(()=>{resizeFrame=0;sizeCanvas()});
}
window.addEventListener('resize',scheduleSize);
if(window.ResizeObserver)new ResizeObserver(scheduleSize).observe($('#game'));
// The Godot title and photo/save dialogs share a canvas with the world.
// Only a live, unobscured world may receive DOM gameplay input.
let slotIsNew=false,prologueActive=false,nativePaused=false,hintTimer;
function playing(){return inGame&&roomMode!=='modal'&&$('#game').dataset.screen==='play'}
function setScreen(name){
 const game=$('#game');
 game.dataset.screen=name;
 if(name!=='play'){
  if(document.pointerLockElement)document.exitPointerLock();
  UITheme.close();
  resetDrive();
  CombatHUD.reset();
 }
 window.MiniMapHUD?.setVisible(name==='play');
 $('#loading').hidden=name!=='loading';
 if(!dlg.open&&name!=='loading')$('#canvas').focus({preventScroll:true});
 updateAmbient();
}
function syncPause(){
 if(inGame&&['play','prologue','rhythm'].includes($('#game').dataset.screen))
  gameBound?.('pause',nativePaused||document.hidden||dlg.open||prologueActive);
}
function openPrologue(){
 prologueActive=true;
 setScreen('prologue');
 syncPause();
 window.PrologueManga.open(()=>{
  prologueActive=false;
  setScreen(inGame?'play':'title');
  syncPause();
 });
}
function titleReady(){
 FlightPanel.swimMode(false);
 if(roomName!=='outside'||roomMode!=='outside')indoorHud('outside');
 $('#game').classList.remove('scarlet-interior','scarlet-library','scarlet-studied');
 graphicsTier(null);
 clearTimeout(bootTimer);
 clearTimeout(hintTimer);
 gameBound=null;
 inGame=false;
 WebSaves.clear();
 close();
 rhythmActive=false;
 $('#game').classList.remove('rhythm-mode');
 $('#interact').hidden=true;
 $('#flightEffect').hidden=true;
 $('#distancePanel').hidden=true;
 chosen=0;
 device=get('controls-v23',device);
 setScreen('title');
}
function startWorld(slot){
 graphicsTier(null);
 try{
  device=get('controls-v23',device);
  chosen=0;
  speedMode=0;
  lightPreview=-1;
  clockPhase=1;
  showTourState(false);
  updateLightButton();
  slotIsNew=FlightPanel.selectSlot(slot);
  window.Genso.last_save_ok=true;
  $('#touchDrive').hidden=device!=='mobile';
  $('#game').classList.toggle('touch-mode',device==='mobile');
  $('#gameLocation').textContent=scenes[chosen].name;
  $('#interact').hidden=true;
  beginLoading('正在布置幻想乡…');
  $('#progress').removeAttribute('value');
  sizeCanvas();
 }catch(e){failed(e)}
}
function worldReady(){
 clearTimeout(bootTimer);
 inGame=true;
 $('#controlHint').textContent=device==='mobile'?'左手移动 · 右手转向 · 右侧跳跃和跑步':'WASD 移动 · R 骑扫帚 · 左键射击 · 右键激光 · 轻点 Q 极限火花';
 $('#controlHint').hidden=false;
 clearTimeout(hintTimer);
 hintTimer=setTimeout(()=>{$('#controlHint').hidden=true},10000);
 if(!safeBoot&&slotIsNew&&window.PrologueManga&&!PrologueManga.hasSeen())openPrologue();
 else{setScreen('play');if(document.hidden)syncPause()}
 slotIsNew=false;
}
function photoMode(active){
 if(!inGame)return;
 close();
 setScreen(active?'canvas-dialog':'play');
 if(!active&&document.hidden)syncPause();
}
function exitGame(){
 if(document.fullscreenElement)document.exitFullscreen().catch(()=>{});
 window.close();
 setTimeout(()=>{if(!window.closed)toast('浏览器不允许自动关闭，请手动关闭此标签页。')},180);
}
function beginLoading(label){
 clearTimeout(bootTimer);
 $('#loadText').textContent=label;
 $('#progress').value=0;
 $('#recoverLoad').hidden=$('#retryLoad').hidden=true;
 setScreen('loading');
 bootTimer=setTimeout(()=>{
  if(!$('#loading').hidden)$('#recoverLoad').hidden=$('#retryLoad').hidden=false;
 },25000);
}
async function launch(){
 beginLoading('准备三维场景资源…');
 try{await boot()}catch(e){failed(e);console.error(e)}
}
function leave(){
 if(!playing())return;
 close();
 gameBound?.('title',0);
}
document.addEventListener('DOMContentLoaded',launch,{once:true});

$('#packQuick').onclick=()=>FlightPanel.backpack();
$('#leaveGame').onclick=leave;$('#retryLoad').onclick=()=>location.reload();$('#interact').onclick=()=>gameBound?.('interact',0);
const resetDrive=FlightInput.bind({
 movePad:$('#movePad'),lookPad:$('#lookPad'),stick:$('#stick'),
 liftButtons:document.querySelectorAll('[data-rise]'),
 active:()=>playing()&&device==='mobile'&&!dlg.open&&$('#loading').hidden&&!(window.GalgameUI&&window.GalgameUI.isActive()),
 send:(...values)=>gameBound?.('touch',...values),
 onZoom:delta=>gameBound?.('camera_zoom',delta)
});
$('#canvas').addEventListener('wheel',e=>{
 if(!playing()||dlg.open||!$('#loading').hidden||(window.GalgameUI&&window.GalgameUI.isActive()))return;
 e.preventDefault();
 gameBound?.('camera_zoom',e.deltaY>0?0.45:-0.45);
},{passive:false});
// Return PC key focus to the same canvas after using a touch-style button.
$('#game').addEventListener('click',e=>{
 if(roomName!=='outside'&&playing()&&!dlg.open&&e.target.closest('button')&&!$('#hudDrawer')?.classList.contains('open'))
  $('#canvas').focus({preventScroll:true});
});
window.addEventListener('blur',resetDrive);
window.addEventListener('orientationchange',resetDrive);
$('#flightSpeed').onclick=()=>{
 speedMode=(speedMode+1)%3;
 $('#flightSpeed').textContent=['悬停','巡航','迅飞'][speedMode];
 gameBound?.('speed',speedMode);
};
document.addEventListener('visibilitychange',()=>{if(document.hidden)resetDrive();syncPause();updateAmbient()});
if (androidApp) {
 window.touhouNativePause = paused => {
  nativePaused = paused;
  if (paused) { resetDrive(); CombatHUD.reset(); }
  syncPause();
 };
 window.touhouNativeBack = () => {
  if (rhythmActive) { gameBound?.('rhythm_back',0); return true; }
  if (dlg.open) { close(); return true; }
  if (playing()) { leave(); return true; }
  return false;
 };
}
try {if (!androidApp && 'serviceWorker' in navigator) navigator.serviceWorker.register('sw.js',{updateViaCache:'none'}).catch(()=>{});} catch {}
