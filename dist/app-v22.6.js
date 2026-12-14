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
let chosen=0,device=(androidApp||matchMedia('(pointer:coarse)').matches)?'mobile':'desktop',opened='',inGame=false,gameBound=null,engine=null,starting=null,intent=0,cacheReady=androidApp;
const get=(k,f)=>{try{return JSON.parse(localStorage.getItem('gx-'+k))??f}catch{return f}};
const save=(k,v)=>{try{localStorage.setItem('gx-'+k,JSON.stringify(v))}catch{}};
let quality=get('quality','auto'),sensitivity=get('sensitivity',1);
function picture(i,full=false){return 'assets/'+scenes[i].id+(full&&i!==1?'-full':'')+'.webp'}
function renderCards(){ $('#cards').innerHTML=scenes.map((s,i)=>'<button class="scene-card" aria-pressed="'+(chosen===i)+'" aria-label="选择'+s.name+'" data-i="'+i+'"><span class="card-bg" style="background-image:url('+picture(i)+')"></span><span class="card-overlay"></span><span class="card-n">0'+(i+1)+'</span><span class="card-txt"><b>'+s.name+'</b><small lang="en">'+s.en+'</small></span><span class="card-icon">'+icon(s.symbol)+'</span>'+(chosen===i?'<span class="check">'+icon('check')+'</span>':'')+'</button>').join('')}
function select(i){chosen=(i+3)%3;const s=scenes[chosen];$('#backdrop').style.backgroundImage='url('+picture(chosen,true)+'),url('+picture(chosen)+')';$('#sceneNumber').textContent='0'+(chosen+1);$('#sceneTitle').textContent=s.name;$('#englishTitle').textContent=s.en;$('#sceneDesc').textContent=s.desc;renderCards();const el=$('#introInner');el.classList.remove('switching');void el.offsetWidth;el.classList.add('switching')}
select(chosen);$('#cards').onclick=e=>{const b=e.target.closest('button');if(b)select(+b.dataset.i)};
Array.from({length:15},(_,i)=>{const b=document.createElement('b');b.style.cssText='top:'+(17+(i*13.77)%52)+'%;left:'+(4+(i*17.2)%90)+'%;animation-delay:-'+i*.93+'s';$('.motes').append(b)});
const dlg=$('#modal');
function modal(kind,tag,title,body){if(inGame)resetDrive();opened=kind;$('#modalContent').innerHTML='<span class="modal-tag">'+tag+'</span><h2>'+title+'</h2>'+body;if(!dlg.open){if(document.pointerLockElement)document.exitPointerLock();dlg.showModal();if(inGame)gameBound?.('pause',true)}$('#navGuide').classList.toggle('active',kind==='guide');$('#navScenes').classList.toggle('active',kind!=='guide'&&kind!=='map');$('#mapHome').classList.toggle('active',kind==='map')}
function close(){if(dlg.open)dlg.close()}
dlg.addEventListener('close',()=>{opened='';$('#mapHome').classList.remove('active');$('#navGuide').classList.remove('active');$('#navScenes').classList.add('active');if(inGame)gameBound?.('pause',false)});
$('.close-modal').onclick=close;dlg.onclick=e=>{if(e.target===dlg)close()};
let toastTimer;function toast(t){$('#toast').textContent=t;$('#toast').classList.add('show');clearTimeout(toastTimer);toastTimer=setTimeout(()=>$('#toast').classList.remove('show'),3200)}
function notes(){const s=scenes[chosen];modal('notes','FIELD NOTES','场景手记 · '+s.name,'<img class="modal-photo" src="'+picture(chosen)+'" alt="'+s.name+'"><p>'+s.note+'</p><h3>探索线索</h3><p>'+s.game+'</p><h3>尺度与原作参考</h3><p>'+s.size+'</p><div class="source-links">'+s.links.map(([t,u])=>'<a target="_blank" rel="noopener" href="'+u+'">'+t+'</a>').join('')+'</div>')}
function guide(){modal('guide','FIELD GUIDE','采集图鉴','<p>魔法森林的菌菇与枝头果实。</p><div class="book-grid">'+materials.map(([n,t,d,c],i)=>'<article class="book-card"><span class="book-icon" style="--tint:'+c+'">'+icon(i<4?'mushroom':'apple')+'</span><div><b>'+n+'</b><small>'+t+'</small><p>'+d+'</p></div></article>').join('')+'</div>')}
function deviceDialog(){modal('device','EXPLORATION MODE','选择游览设备','<p>从'+scenes[chosen].name+'出发，沿同一条小径游览三个地点。</p><div class="device-row">'+[['desktop','pc','电脑端','键鼠漫游 · 自动适配屏幕'],['mobile','phone','手机端','双指飞行 · 自动适配屏幕']].map(([v,ic,t,d])=>'<button class="device '+(v===device?'selected':'')+'" aria-pressed="'+(v===device)+'" data-device="'+v+'">'+icon(ic)+'<b>'+t+'</b><span>'+d+'</span></button>').join('')+'</div><div class="modal-actions"><span class="modal-small">步行或飞行 · 白昼启程</span><button class="primary" id="launch">'+icon('play')+'进入幻想乡</button></div>');document.querySelectorAll('[data-device]').forEach(b=>b.onclick=()=>{device=b.dataset.device;document.querySelectorAll('[data-device]').forEach(x=>{x.classList.toggle('selected',x===b);x.setAttribute('aria-pressed',x===b)})});$('#launch').onclick=launch}
$('#notes').onclick=notes;$('#navGuide').onclick=guide;$('#navScenes').onclick=close;$('#enter').onclick=deviceDialog;$('.brand').onclick=e=>{e.preventDefault();close();select(0)};
document.addEventListener('keydown',e=>{if(!dlg.open&&!inGame&&['ArrowLeft','ArrowRight'].includes(e.key)){e.preventDefault();select(chosen+(e.key==='ArrowRight'?1:-1))}});
const AMBIENT_GAIN=0.030;
let rhythmActive=false;
let audioCtx,ambientGain,soundOn=get('audio-v8',true);
function refreshSoundButton(){
 const button=$('#sound');
 button.innerHTML=icon(soundOn?'volume':'muted');
 button.setAttribute('aria-label',soundOn?'关闭游戏声音':'开启游戏声音');
 button.setAttribute('aria-pressed',String(soundOn));
}
function updateAmbient(){
 if(ambientGain)ambientGain.gain.setTargetAtTime(soundOn&&inGame&&!rhythmActive&&!document.hidden?AMBIENT_GAIN:0,audioCtx.currentTime,.3);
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
   setInterval(()=>{if(inGame&&soundOn&&!rhythmActive&&!document.hidden&&Math.random()>.58)tone(1400+Math.random()*760,.18,.006,true)},5200);
  }
  audioCtx.resume().catch(()=>{});
 }catch{/* Godot music remains independently available. */}
}
function setAudio(){
 soundOn=!soundOn;
 save('audio-v8',soundOn);
 if(soundOn)unlockAudio();
 updateAmbient();
 refreshSoundButton();
 gameBound?.('audio',soundOn);CombatHUD.event('audio',soundOn);
 toast(soundOn?'游戏声音已开启':'游戏声音已关闭');
}
function tone(freq,dur,volume,bird=false){if(!audioCtx||!soundOn)return;const t=audioCtx.currentTime,o=audioCtx.createOscillator(),g=audioCtx.createGain();o.frequency.setValueAtTime(freq,t);if(bird)o.frequency.exponentialRampToValueAtTime(freq*1.45,t+dur*.5);g.gain.setValueAtTime(.0001,t);g.gain.exponentialRampToValueAtTime(volume,t+.03);g.gain.exponentialRampToValueAtTime(.0001,t+dur);o.connect(g);g.connect(audioCtx.destination);o.start(t);o.stop(t+dur+.02)}
$('#sound').onclick=setAudio;
refreshSoundButton();
$('#fullscreen').onclick=async()=>{try{if(document.fullscreenElement)await document.exitFullscreen();else await document.documentElement.requestFullscreen()}catch{toast('当前浏览器未开放全屏显示')}};
const cacheName='gensokyo-summer-v22.6';
const safeBoot=new URLSearchParams(location.search).get('safe')==='1';
const bootPath='world/boot-v22.6.json';
let partsPromise,inflatePromise,bootFailure,bootTimer,prologueDone=false;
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
  for(const name of ['world/game.wasm','world/summer-v21.2.pck']){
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
async function cacheGame(){const b=$('#cacheButton'),status=$('#cacheStatus');b.disabled=true;try{const c=await caches.open(cacheName),list=await (await fetch('assets/resources-v22.6.json')).json();for(const [i,p] of list.entries()){if(status)status.textContent='正在下载 '+(i+1)+' / '+list.length;if(!await c.match(new URL(p,document.baseURI).href)){const r=await fetch(p);if(!r.ok)throw Error('资源下载失败');await c.put(new URL(p,document.baseURI).href,r)}}cacheReady=true;if(status)status.textContent='资源已保存在此浏览器';b.textContent='检查缓存';toast('游览资源已缓存')}catch{if(status)status.textContent='缓存未完成，请检查网络与浏览器存储空间。'}finally{b.disabled=false}}
function settings(){modal('settings','EXPLORER SETTINGS','探索设置','<div class="set-line"><div>渲染质量<small>下次进入场景时应用（低端机自动动态保帧）</small></div><select id="quality"><option value="auto">随设备优化</option><option value="high">高画质</option><option value="low">极速省电模式</option></select></div><div class="set-line"><div>渲染分辨率<small id="renderPixels"></small></div><select id="resolution"><option value="auto">随设备 · 720p / 1080p</option><option value="720">720p（极速流畅）</option><option value="1080">1080p</option><option value="1440">1440p</option><option value="2160">2160p</option></select></div>'+(window.UITheme?UITheme.settingsRow():'')+'<div class="set-line"><div>序幕漫画剧情<small>《东方三月精》风格漫画分镜开场</small></div><button class="small-btn" id="replayPrologue">重温序幕</button></div><div class="set-line"><div>观察灵敏度</div><input aria-label="观察灵敏度" type="range" id="sens" min="0.4" max="2" step="0.1" value="'+sensitivity+'"></div><div class="set-line"><div>游戏声音<small>原创夏日配乐与轻环境音</small></div><button class="small-btn" id="snd">'+(soundOn?'已开启':'已关闭')+'</button></div><div class="set-line"><div>琪露诺 · 雾之湖<small id="cirnoRest"></small></div><button class="small-btn" id="reviveCirno">立即复活</button></div><div class="set-line"><div>露米娅 · 宵暗的妖怪<small id="rumiaRest"></small></div><button class="small-btn" id="reviveRumia">立即复活</button></div><div class="set-line"><div>射命丸文 · 传统的幻想记者<small id="ayaRest"></small></div><button class="small-btn" id="reviveAya">立即复活</button></div><p class="modal-small">妖精与首领战败后会休养一个幻想乡昼夜（游玩 10 分钟），随后重返原地。</p><div class="set-line"><div>下载游览资源<small id="cacheStatus">'+(cacheReady?'资源已保存在此浏览器':'缓存引擎与场景，加快再次进入')+'</small></div><button id="cacheButton" class="small-btn">'+(cacheReady?'检查缓存':'下载资源')+'</button></div><p class="modal-small">《东方Project》原作属上海爱丽丝幻乐团。角色配布为 Tman-217 的《217式雾雨魔理沙 v1.2》。头发部件署名为 Tda、TechArts3D、saler1、RageXYZ、Smol-Hooman。<a target="_blank" rel="noopener" href="https://www.aplaybox.com/details/model/w38X9Trpspe8">模型配布页</a></p>');window.UITheme?.bindSettings();$('#replayPrologue').onclick=()=>{close();if(inGame)gameBound?.('pause',true);window.PrologueManga?.open(()=>{if(inGame)gameBound?.('pause',false)})};$('#resolution').value=detail;$('#resolution').onchange=e=>{detail=e.target.value;save('resolution-v3',detail);sizeCanvas()};sizeCanvas();$('#quality').value=quality;$('#quality').onchange=e=>{quality=e.target.value;save('quality',quality)};$('#sens').oninput=e=>{sensitivity=+e.target.value;save('sensitivity',sensitivity);gameBound?.('sensitivity',sensitivity)};$('#snd').onclick=()=>{setAudio();$('#snd').textContent=soundOn?'已开启':'已关闭'};FlightPanel.refreshBossSetting();$('#cacheButton').onclick=cacheGame;if('caches'in window)caches.open(cacheName).then(async c=>{const list=await (await fetch('assets/resources-v22.6.json')).json();cacheReady=(await Promise.all(list.map(p=>c.match(new URL(p,document.baseURI).href)))).every(Boolean);if(cacheReady&&$('#cacheStatus')){$('#cacheStatus').textContent='资源已保存在此浏览器';$('#cacheButton').textContent='检查缓存'}}).catch(()=>{})}
window.addEventListener('pagehide',()=>gameBound?.('save_rest',0));
document.addEventListener('visibilitychange',()=>{if(document.hidden)gameBound?.('save_rest',0)});
$('#settings').onclick=settings;$('#gameSettings').onclick=settings;
function help(){modal('help','FREE CAMERA','步行与扫帚操作',device==='mobile'?'<p>左侧按下即为摇杆中心，右侧滑动观察；两指可以同时移动和转向。步行时用右侧按钮跑步和跳跃。骑上扫帚后用 ＋ / － 升降，回到陆地附近可以收起扫帚。</p>':'<div class="meta-line"><span>移动</span><kbd>W A S D / 方向键</kbd></div><div class="meta-line"><span>观察方向</span><span>按住拖动鼠标</span></div><div class="meta-line"><span>跳跃 / 飞行升降</span><kbd>Space / Q</kbd></div><div class="meta-line"><span>跑步 / 飞行加速</span><kbd>Shift</kbd></div><div class="meta-line"><span>上 / 下扫帚</span><kbd>R</kbd></div><div class="meta-line"><span>附近交互</span><kbd>E</kbd></div>');$('#modalContent').insertAdjacentHTML('beforeend','<p>八卦炉可在地面和空中使用。左键长按连射，右键开关激光，轻点 Q 释放极限火花（消耗 100 P，上限 200 P），按 H 施放星光治愈（消耗 50 P 恢复 1 点生命），按 M 收起/展开左上角小地图。生命值共 3 点且脱战不自动恢复，需通过食物、魔药、神社参拜或回复魔法恢复。</p><p>从白昼开始，每十分钟完成一次昼夜循环。用速度按钮切换悬停、巡航与疾飞。电脑按 V 切换人称，B 打开背包，J 打开飞行手记。第三人称可点视角旁的按钮调节镜头距离。沿小径即可游遍三地。</p>')}
$('#gameHelp').onclick=help;
let lightPreview=-1, clockPhase=1;
const phaseNames=['凌晨','大白天','黄昏','午夜'];
const lightPresets=[
 [-1,'compass','随时间','每十分钟完成一个昼夜'],
 [3,'sun','凌晨','东方初亮与浅蓝晨雾'],
 [0,'sun','大白天','晴空与清晰的移动树影'],
 [1,'sun','黄昏','金橙斜照与西侧火烧云'],
 [2,'moon','午夜','明月与柔和的蓝色阴影']
];
function updateLightButton(){
 const name=lightPreview<0?phaseNames[clockPhase]:lightPresets.find(p=>p[0]===lightPreview)[2];
 const label=$('#dayLabel');
 label.innerHTML=icon(name==='午夜'?'moon':'sun')+'<span>'+name+'</span>';
 label.setAttribute('aria-label','光影预览，当前'+name);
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
$('#dayLabel').onclick=chooseLighting;
$('#photoCapture').onclick=()=>gameBound?.('photo',0);
function gameOptions(){return {scene:scenes[chosen].id,device,low:safeBoot||quality==='low'||(quality==='auto'&&device==='mobile'),sensitivity,audio:soundOn,...FlightPanel.options()}}
window.Genso={
 rhythmMode(active) {
  rhythmActive=active;
  resetDrive();
  CombatHUD.reset();
  $('#game').classList.toggle('rhythm-mode',active);
  $('#canvas').focus({preventScroll:true});
  updateAmbient();
 },
 position:(x,z,yaw)=>{markPlayer(x,z,yaw);FlightPanel.updateHud(x,z,yaw);window.MiniMapHUD?.setPosition(x,z,yaw)},radar:data=>window.MiniMapHUD?.setRadar(data),dialogue:json=>{if(window.GalgameUI){window.GalgameUI.open(json,id=>gameBound?.('dialogue_done',id))}else{gameBound?.('dialogue_done','')}},spellCutin:(charId,spellName)=>window.GalgameUI?.showCutin(charId,spellName),touring:on=>showTourState(on),options:()=>JSON.stringify(gameOptions()),bind:cb=>{gameBound=cb;CombatHUD.bind(cb)},bossState:(...state)=>CombatHUD.bossState(...state),combatState:(...state)=>CombatHUD.state(...state),combatEvent:(...event)=>CombatHUD.event(...event),ready:()=>{clearTimeout(bootTimer);if(!inGame){gameBound?.('suspend',true);return}$('#loading').hidden=true;window.MiniMapHUD?.setVisible(true);$('#canvas').focus()},location:s=>{const i=scenes.findIndex(o=>o.id===s);if(i>=0){chosen=i;$('#gameLocation').textContent=scenes[i].name;window.MiniMapHUD?.setRegion(scenes[i].name)}else{const name=s==='ridge'?'妖怪之山':'河谷原野';$('#gameLocation').textContent=name;window.MiniMapHUD?.setRegion(name)}},hint:t=>{const b=$('#interact');b.hidden=!t;b.textContent=(device==='desktop'?'E · ':'')+t},message:toast,photo:data=>{
 const link=document.createElement('a');link.href='data:image/jpeg;base64,'+data;
 link.download='幻想乡留影-'+Date.now()+'.jpg';link.click();
 },
 progress:json=>FlightPanel.progress(json),
 station:id=>FlightPanel.station(id),visit:(food,meds)=>FlightPanel.visit(food,meds),
 camera:first=>FlightPanel.camera(first),
 flightMode:mounted=>FlightPanel.flightMode(mounted),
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
 const edge=safeBoot?540:(device==='mobile'?720:1080);
 const short=Math.min(width,height),long=Math.max(width,height);
 const scale=Math.min(window.devicePixelRatio||1,Math.sqrt(edge*edge*16/9/(short*long)));
 return scale*Math.min(short,long*9/16);
}
function loadEngine(){if(!scriptLoad)scriptLoad=new Promise((ok,no)=>{const s=document.createElement('script');s.src='world/game.js?boot=2121';s.onload=ok;s.onerror=()=>{s.remove();scriptLoad=null;no(Error('无法载入 Godot 引擎'))};document.head.append(s)});return scriptLoad}
function recover(){
 const link=new URL(location.href);
 link.searchParams.set('safe','1');
 link.searchParams.set('repair',Date.now().toString(36));
 location.replace(link);
}
$('#recoverLoad').onclick=recover;
function failed(e){
 clearTimeout(bootTimer);
 if(!inGame)return;
 $('#loading').hidden=false;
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
   fileSizes,executable:'world/game',mainPack:'world/summer-v21.2.pck',
   canvas,canvasResizePolicy:0,focusCanvas:false,unloadAfterInit:true,
   onProgress:(v,t)=>{
    if(t>0&&bootFailure){
     $('#progress').value=Math.min(94,v/t*94);
     $('#loadText').textContent=v>=t?'正在构建森林与光影…':'载入连续地图 · '+Math.round(v/t*100)+'%';
    }
   },
   onExit:()=>{engine=null;gameBound=null;starting=null},
   onAbort:()=>failed(Error('三维渲染已中断'))
  });
  sizeCanvas();
  await engine.startGame();
 })();
 try{await Promise.race([preparing,failedDownload])}finally{bootFailure=null}
}
$('#canvas').addEventListener('webglcontextlost',()=>failed(Error('图形资源不足或已中断')));
function sizeCanvas(){
 const rect=(inGame?$('#game'):document.documentElement).getBoundingClientRect();
 if(!rect.width||!rect.height)return;
 const canvas=$('#canvas'),[w,h]=FlightInput.dimensions(rect.width,rect.height,targetPixels(rect.width,rect.height));
 if(inGame){
   if(canvas.width!==w)canvas.width=w;
   if(canvas.height!==h)canvas.height=h;
 }
 const readout=$('#renderPixels');
 if(readout)readout.textContent=(inGame?'当前画布 ':'目标画布 ')+w+' × '+h;
}
let resizeFrame=0;
function scheduleSize(){
 if(!resizeFrame)resizeFrame=requestAnimationFrame(()=>{resizeFrame=0;sizeCanvas()});
}
window.addEventListener('resize',scheduleSize);
if(window.ResizeObserver)new ResizeObserver(scheduleSize).observe($('#game'));
async function launch(){close();if(!safeBoot&&!prologueDone&&window.PrologueManga&&!window.PrologueManga.hasSeen()){
 prologueDone=true;
 window.PrologueManga.open(launch);
 return;
}
clearTimeout(bootTimer);
$('#recoverLoad').hidden=true;
bootTimer=setTimeout(()=>{if(inGame&&!$('#loading').hidden)$('#recoverLoad').hidden=false},25000);
const epoch=++intent;inGame=true;unlockAudio();updateAmbient();$('#game').hidden=false;$('#atlas').setAttribute('inert','');$('.topbar').setAttribute('inert','');$('#loading').hidden=false;$('#loadText').textContent='准备三维场景资源…';$('#progress').value=0;$('#touchDrive').hidden=device!=='mobile';$('#game').classList.toggle('touch-mode',device==='mobile');$('#controlHint').textContent=device==='mobile'?'左手移动 · 右手转向 · 右侧跳跃和跑步':'WASD 移动 · R 骑扫帚 · 左键射击 · 右键激光 · 轻点 Q 极限火花';$('#controlHint').hidden=false;setTimeout(()=>{$('#controlHint').hidden=true},10000);$('#gameLocation').textContent=scenes[chosen].name;window.MiniMapHUD?.setRegion(scenes[chosen].name);window.MiniMapHUD?.setVisible(false);$('#interact').hidden=true;$('#loading').style.backgroundImage='linear-gradient(#0d201cbf,#0b211cdd),url('+picture(chosen,true)+')';try{if(gameBound){sizeCanvas();gameBound('load',JSON.stringify(gameOptions()));window.MiniMapHUD?.setVisible(true)}else{if(!starting)starting=boot().catch(e=>{starting=null;throw e});await starting;if(inGame&&intent===epoch&&gameBound){$('#loading').hidden=true;window.MiniMapHUD?.setVisible(true)}}}catch(e){if(epoch===intent){failed(e);console.error(e)}}}
function leave(){clearTimeout(bootTimer);CombatHUD.reset();window.MiniMapHUD?.setVisible(false);resetDrive();intent++;if(document.pointerLockElement)document.exitPointerLock();gameBound?.('suspend',true);inGame=false;updateAmbient();$('#game').hidden=true;$('#atlas').removeAttribute('inert');$('.topbar').removeAttribute('inert');$('#interact').hidden=true;select(chosen);$('#enter').focus()}
$('#packQuick').onclick=()=>FlightPanel.backpack();
$('#leaveGame').onclick=leave;$('#cancelLoad').onclick=leave;$('#interact').onclick=()=>gameBound?.('interact',0);
const resetDrive=FlightInput.bind({
 movePad:$('#movePad'),lookPad:$('#lookPad'),stick:$('#stick'),
 liftButtons:document.querySelectorAll('[data-rise]'),
 active:()=>inGame&&!rhythmActive&&device==='mobile'&&!dlg.open&&$('#loading').hidden&&!(window.GalgameUI&&window.GalgameUI.isActive()),
 send:(...values)=>gameBound?.('touch',...values)
});
window.addEventListener('blur',resetDrive);
window.addEventListener('orientationchange',resetDrive);
$('#flightSpeed').onclick=()=>{
 speedMode=(speedMode+1)%3;
 $('#flightSpeed').textContent=['悬停','巡航','迅飞'][speedMode];
 gameBound?.('speed',speedMode);
};
document.addEventListener('visibilitychange',()=>{if(document.hidden)resetDrive();if(inGame)gameBound?.('pause',document.hidden||dlg.open);updateAmbient()});


if (androidApp) {
 let nativePaused = false;
 window.touhouNativePause = paused => {
  nativePaused = paused;
  if (paused) { resetDrive(); CombatHUD.reset(); }
  if (inGame) gameBound?.('pause', paused || document.hidden || dlg.open);
 };
 window.touhouNativeBack = () => {
  if (rhythmActive) { gameBound?.('rhythm_back',0); return true; }
  if (dlg.open) { close(); return true; }
  if (inGame) { leave(); return true; }
  return false;
 };
 document.addEventListener('visibilitychange', () => {
  if (nativePaused && inGame) gameBound?.('pause', true);
 });
}
try {if (!androidApp && 'serviceWorker' in navigator) navigator.serviceWorker.register('sw.js',{updateViaCache:'none'}).catch(()=>{});} catch {}
