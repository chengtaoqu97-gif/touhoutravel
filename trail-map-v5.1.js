'use strict';

const mapNames = ['魔法森林', '雾之湖', '博丽神社'];
const mapSymbols = ['mushroom', 'waves', 'torii'];
const mapIcon = '<svg class="icon" viewBox="0 0 24 24"><path d="m2.5 5 6-2 7 2.5 6-2v15.8l-6 2-7-2.5-6 2Z"/><path d="M8.5 3v15.8m7-13.3v15.8"/></svg>';
const reliefImage = 'assets/atlas-v3.webp';
const reliefURL = 'assets/geography-v3.json';

let navigationRequest;
let mapSession;
let observer;
let tourActive = false;

function loadAtlas() {
 if (!navigationRequest) {
  navigationRequest = fetchResource(reliefURL).then(r => {
   if (!r.ok) throw Error('地图数据未能载入');
   return r.json();
  }).catch(e => {
   navigationRequest = null;
   throw e;
  });
 }
 return navigationRequest;
}

function routePath(line) {
 return 'M' + line.map(p => p.join(',')).join('L');
}

function markPlayer(x, z, yaw) {
 observer = {x, z, yaw};
 if (opened === 'map' && mapSession) mapSession.position();
}

function terrainImage(bounds) {
 const [west, north, east, south] = bounds;
 return '<image href="' + reliefImage + '" x="' + west + '" y="' + north +
  '" width="' + (east - west) + '" height="' + (south - north) + '" preserveAspectRatio="none"/>';
}

function showRoutePreview(data) {
 const preview = $('#routePreview svg');
 if (!preview) return;
 const [w,n,e,s] = data.bounds;
 preview.setAttribute('viewBox', [w,n,e-w,s-n].join(' '));
 preview.setAttribute('preserveAspectRatio','xMidYMid slice');
 preview.setAttribute('aria-hidden','true');
 preview.innerHTML = terrainImage(data.bounds) +
  '<path class="atlas-trail-shadow" d="' + routePath(data.line) + '"/>' +
  '<path class="atlas-trail" d="' + routePath(data.line) + '"/>' +
  data.origins.map(p => '<circle cx="' + p[0] + '" cy="' + p[1] + '" r="112" fill="#ffe6a5" stroke="#34483d" stroke-width="47"/>').join('');
}

function createAtlasMap(data, stage) {
 const svg = stage.querySelector('svg');
 const labels = [
  {tag:'妖怪之山', p:[-4910,-4180]},
  {tag:'中央河谷', p:[-3500,-405]}
 ];
 const [west, north, east, south] = data.bounds;
 const worldWidth = east - west, worldHeight = south - north;
 const route = routePath(data.line);
 const pinMarkup = mapNames.map((name,i) =>
  '<g class="atlas-pin" data-pin="' + i + '"><circle r="9"/><svg x="-6" y="-6" width="12" height="12" viewBox="0 0 24 24"><use href="#i-' + mapSymbols[i] + '"/></svg><text text-anchor="middle" y="' + (i === 1 ? -15 : 25) + '">' + name + '</text></g>'
 ).join('');
 svg.innerHTML =
  '<g data-relief>' + terrainImage(data.bounds) +
  '<path class="atlas-trail-shadow" d="' + route + '"/><path class="atlas-trail" d="' + route + '"/></g>' +
  labels.map(l => '<text class="atlas-region" text-anchor="middle">' + l.tag + '</text>').join('') +
  pinMarkup +
  '<g data-objective><circle class="atlas-task-ring" r="10"/><path class="atlas-task" d="M0 -6 6 0 0 6 -6 0Z"/><text class="atlas-task-label" text-anchor="middle" y="-15"></text></g>' +
  '<g data-location aria-hidden="true"><circle class="atlas-glow" r="10"/><path class="atlas-arrow" d="M0 -8 5.2 6 0 3 -5.2 6Z"/></g>';
 const relief = svg.querySelector('[data-relief]');
 const places = [...svg.querySelectorAll('[data-pin]')];
 const terrainLabels = [...svg.querySelectorAll('.atlas-region')];
 const player = svg.querySelector('[data-location]');
 const task = svg.querySelector('[data-objective]');
 const lengthBar = stage.querySelector('[data-bar]');
 const left = Math.min(...data.line.map(p => p[0]));
 const right = Math.max(...data.line.map(p => p[0]));
 const top = Math.min(...data.line.map(p => p[1]));
 const bottom = Math.max(...data.line.map(p => p[1]));
 let mode = 'region', cx, cz, width, height, fit, scale;
 let selected = 'region', offsetX = 0, offsetY = 0, pointer = null;

 function setMode(next) {
  mode = next;
  selected = next;
  updateSize();
 }
 function updateSize() {
  width = stage.clientWidth;
  height = stage.clientHeight;
  if (!width || !height) return;
  svg.setAttribute('viewBox', [0,0,width,height].join(' '));
  fit = Math.min(width/worldWidth,height/worldHeight);
  if (mode === 'region') {
   scale = fit;
   cx = (west+east)/2;
   cz = (north+south)/2;
  } else if (mode === 'trail') {
   // Leave room for full labels around the trail entrances, even on narrow screens.
   scale = Math.min((width-72)/(right-left), (height-76)/Math.max(300,bottom-top));
   cx = (left+right)/2;
   cz = (top+bottom)/2;
  } else if (mode === 'target' && FlightPanel.target()) {
   const target=FlightPanel.target();
   scale=Math.min(width,height)/(target.key==='ridge'?2050:480);
   cx=target.x;
   cz=target.z;
  } else if (mode === 'player' && observer) {
   scale = Math.min(width,height)/1550;
   cx = observer.x;
   cz = observer.z;
  } else {
   scale = Math.max(scale||fit,fit);
  }
  draw();
 }
 function placeAt(node,p) {
  node.setAttribute('transform','translate(' + (offsetX+p[0]*scale) + ' ' + (offsetY+p[1]*scale) + ')');
 }
 function position() {
  const target=inGame?FlightPanel.target():null;
  task.style.display=target?'':'none';
  if(target&&width){
   placeAt(task,[target.x,target.z]);
   task.lastElementChild.textContent=target.label;
  }
  if (!inGame || !observer || !width) {
   player.style.display='none';
   return;
  }
  player.style.display='';
  placeAt(player,[observer.x,observer.z]);
  player.lastElementChild.setAttribute('transform','rotate(' + (-observer.yaw*180/Math.PI) + ')');
 }
 function draw() {
  if (!width || !scale) return;
  const halfX=width/(2*scale), halfZ=height/(2*scale);
  cx = halfX*2 >= worldWidth ? (west+east)/2 : Math.min(east-halfX,Math.max(west+halfX,cx));
  cz = halfZ*2 >= worldHeight ? (north+south)/2 : Math.min(south-halfZ,Math.max(north+halfZ,cz));
  offsetX=width/2-cx*scale;
  offsetY=height/2-cz*scale;
  relief.setAttribute('transform','translate('+offsetX+' '+offsetY+') scale('+scale+')');
  places.forEach((node,i)=>placeAt(node,data.origins[i]));
  terrainLabels.forEach((node,i)=>placeAt(node,labels[i].p));
  position();
  const target=width*.19/scale;
  const step=Math.pow(10,Math.floor(Math.log10(target)));
  const distance=step*(target/step>=5?5:target/step>=2?2:1);
  lengthBar.style.width=(distance*scale)+'px';
  lengthBar.textContent=distance>=1000?(distance/1000)+' km':distance+' m';
  for (const button of stage.parentElement.querySelectorAll('[data-view]')) {
   button.setAttribute('aria-pressed',String(button.dataset.view===selected));
  }
 }
 function zoom(factor,x,y) {
  if (!scale) return;
  const anchorX=(x-offsetX)/scale, anchorZ=(y-offsetY)/scale;
  scale=Math.max(fit,Math.min(fit*28,factor*scale));
  cx=anchorX+(width*.5-x)/scale;
  cz=anchorZ+(height*.5-y)/scale;
  mode='manual';
  selected='';
  draw();
 }
 const parent=stage.parentElement;
 parent.querySelectorAll('[data-view]').forEach(b=>b.onclick=()=>setMode(b.dataset.view));
 stage.querySelectorAll('[data-zoom]').forEach(b=>b.onclick=()=>zoom(+b.dataset.zoom,width/2,height/2));
 svg.onpointerdown=e=>{
  if(pointer || e.button!==0)return;
  pointer={id:e.pointerId,x:e.clientX,y:e.clientY};
  svg.setPointerCapture(e.pointerId);
 };
 svg.onpointermove=e=>{
  if(e.pointerId!==pointer?.id)return;
  const dx=e.clientX-pointer.x,dy=e.clientY-pointer.y;
  if(!dx&&!dy)return;
  mode='manual'; selected='';
  cx-=dx/scale; cz-=dy/scale;
  pointer.x=e.clientX; pointer.y=e.clientY;
  draw();
 };
 svg.onpointerup=svg.onpointercancel=svg.onlostpointercapture=e=>{
  if(e.pointerId===pointer?.id)pointer=null;
 };
 svg.addEventListener('wheel', e=>{
  e.preventDefault();
  const rect=svg.getBoundingClientRect();
  zoom(e.deltaY<0?1.18:1/1.18,e.clientX-rect.left,e.clientY-rect.top);
 }, {passive:false});
 const resize=new ResizeObserver(updateSize);
 resize.observe(stage);
 updateSize();
 return {position, destroy:()=>resize.disconnect()};
}

function closeAtlas() {
 if(mapSession) mapSession.destroy();
 mapSession=null;
}

async function showTrailMap() {
 closeAtlas();
 const playerButton=inGame&&observer?'<button data-view="player">我的位置</button>'+ (FlightPanel.target()?'<button data-view="target">追踪目标</button>':''):'';
 const entrances=mapNames.map((name,index)=>'<button data-origin="'+index+'">'+name+'</button>').join('');
 const actions=inGame?'<button class="small-btn" id="overview">'+icon('layers')+'全境俯瞰</button><button class="primary" id="mapTour">'+icon('compass')+(tourActive?'结束巡游':'沿路巡游')+'</button>':entrances;
 modal('map','GENSOKYO ATLAS','幻想乡地形图',
  '<div class="atlas-layout"><div class="atlas-stage" id="trailCanvas"><svg role="img" aria-label="可缩放的幻想乡地形与游览路线"></svg>' +
  '<span class="atlas-north" aria-label="北">N<i></i></span><span class="atlas-scale" data-bar></span>' +
  '<span class="atlas-zoom"><button aria-label="放大地图" data-zoom="1.65">＋</button><button aria-label="缩小地图" data-zoom="0.60606">－</button></span>' +
  '</div><div class="atlas-toolbar" aria-label="地图范围"><button data-view="region" aria-pressed="true">全境</button><button data-view="trail">游览路线</button>'+playerButton+'</div></div>' +
  '<div class="atlas-legend"><span><i></i>步行小径 <b id="walkLength"></b></span>'+(inGame?'<span><em></em>当前位置</span>':'')+'<span>12 × 10 km</span></div>' +
  '<p class="modal-small">露米娅白天在雾之湖南岸看湖。入夜后，从魔法森林起点沿小径向前抬头，就能看到她。</p>'+
  '<div class="atlas-actions">'+(inGame?'':'<span>选择起点</span>')+actions+'</div>');
 const stage=$('#trailCanvas');
 $('#overview')?.addEventListener('click',()=>{close();gameBound?.('overview',0)});
 $('#mapTour')?.addEventListener('click',()=>{close();gameBound?.('tour',0)});
 document.querySelectorAll('[data-origin]').forEach(b=>b.onclick=()=>{closeAtlas();select(+b.dataset.origin);deviceDialog()});
 try {
  const data=await loadAtlas();
  if(opened!=='map'||!stage.isConnected)return;
  mapSession=createAtlasMap(data,stage);
  $('#walkLength').textContent=(data.length/1000).toFixed(2)+' km';
 } catch {
  if(stage.isConnected)stage.textContent='地形图载入失败，请重新打开。';
 }
}

function showTourState(on) {
 tourActive=on;
 const b=$('#tourControl');
 b.innerHTML=icon(on?'x':'compass')+(on?'结束巡游':'沿路巡游');
 b.setAttribute('aria-pressed',String(on));
}

$('#mapHome').innerHTML=mapIcon+'<span>游览地图</span>';
$('#gameMap').innerHTML=mapIcon;
$('#mapHome').onclick=$('#gameMap').onclick=$('#routePreview').onclick=showTrailMap;
$('#tourControl').onclick=()=>gameBound?.('tour',0);
$('#modal').addEventListener('close',closeAtlas);
showTourState(false);
loadAtlas().then(showRoutePreview).catch(()=>{});
