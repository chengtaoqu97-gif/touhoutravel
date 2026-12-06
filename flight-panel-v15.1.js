'use strict';
const FlightPanel = (() => {
 const names=[
  '米色普通蘑菇','红色帽蘑菇','蓝色帽蘑菇','彩虹色奇幻蘑菇','苹果','梨',
  '蘑菇火锅','疾风药','浮空药','虹彩药','琪露诺的冰晶','宵暗结晶','宵暗月光弹'
 ];
 const kinds=['食材','炼药材料','炼药材料','稀有炼药材料','果实','果实','料理','药剂','药剂','药剂','魔法材料','魔法材料','永久魔法'];
 const tints=['#decba1','#ed8b70','#8fc7ec','#c4a6e5','#e99b88','#c3d17f','#ffbc74','#e98b74','#80c9df','#c5a9f1','#b7edff','#bd9ce4','#a98ae5'];
 const descriptions=[
  '健康鲜美，适合炖火锅。','两朵可炼成一瓶疾风药。','两朵可炼成一瓶浮空药。',
  '一朵可炼成一瓶虹彩药。','吃下后，短时间内升降更轻盈。','吃下后，短时间内升降更轻盈。',
  '炖好后放进背包。享用后 70 秒内，扫帚升降提高 10%。',
  '饮用后 45 秒内，水平飞行速度提高 25%。','饮用后 45 秒内，升降速度提高 45%。',
  '饮用后 45 秒内，水平飞行速度提高 25%，升降提高 45%。','带到魔法森林的炼药台，可领悟冰锥攻击。','露米娅留下的结晶，可带到森林炼药台。','从八卦炉发射追踪月光弹，冷却四秒。'
 ];
 const recipeList={
  hotpot:[{item:6,ingredient:0,count:3}],
  alchemy:[{item:7,ingredient:1,count:2},{item:8,ingredient:2,count:2},{item:9,ingredient:3,count:1},{item:11,ingredient:10,count:1},{item:12,ingredient:11,count:1}]
 };
 const goals=[
  ['hotpot','炖一锅蘑菇','在魔法森林采集三朵米色蘑菇，到小屋西侧的松柴火锅制作。'],
  ['alchemy','炼一瓶药','采集带颜色的蘑菇，到小屋东侧的炼药台配药。'],
  ['ridge','飞越妖怪之山','飞向北部山脊，从南往北依次穿过三道金色航标。'],
  ['visit','拜访灵梦','飞到博丽神社，到拜殿东侧的居所缘侧拜访灵梦。']
 ];
 const first=()=>({items:names.map((_,i)=>Math.max(0,Math.floor(Number(legacy?.[i])||0))),capacity:24,goals:{},destinations:{},ridge_leg:0});
 const legacy=get('bag',[]);
 let state=get('flight-save-v5',null)||first();
 let firstPerson=get('camera-v5-first',false), tracked='hotpot', activeStation='', running=false;
 let chaseDistance=Math.min(8,Math.max(1.85,Number(get('chase-distance-v6',4.35))||4.35));
 const slotCount=()=>state.items.reduce((sum,n)=>sum+n,0);
 const available=i=>state.items[i]||0;
 const itemIcon=i=>icon(i<4?'mushroom':i<6?'apple':i===6?'pot':'vial');
 const menuButton=(label,action,i,disabled=false)=>'<button class="small-btn" data-'+action+'="'+i+'"'+(disabled?' disabled':'')+'>'+label+'</button>';
 function bindActions(selector,action,handler){
  document.querySelectorAll(selector).forEach(el=>el.onclick=()=>handler(el.dataset[action]));
 }
 function backpack() {
  const slots=slotCount(), cap=state.capacity;
  const cards=names.map((name,i)=>[name,i]).filter(([,i])=>available(i)>0);
  const contents=cards.length ? '<div class="book-grid flight-items">'+cards.map(([name,i])=>
   '<article class="book-card"><span class="book-icon" style="--tint:'+tints[i]+'">'+itemIcon(i)+'</span>'+
   '<div><b>'+name+'</b><small>'+kinds[i]+' · ×'+available(i)+'</small><p>'+descriptions[i]+'</p>'+
   (inGame&&(i<10||(i===10?state.ice_unlocked:state.moon_unlocked)||available(i)>1)?'<div class="item-actions">'+(i>=4&&i<10?menuButton(i<=6?'享用':'饮用','use',i):'')+menuButton('丢弃一件','discard',i)+'</div>':'')+
   '</div></article>').join('')+'</div>' : '<p class="flight-empty">背包是空的。低空飞进魔法森林，靠近蘑菇后采集。</p>';
  modal('backpack','BACKPACK','魔理莎的背包','<div class="capacity"><div><strong>'+slots+'</strong><span> / '+cap+' 件</span></div>'+
   '<progress value="'+Math.min(slots,cap)+'" max="'+cap+'" aria-label="背包容量"></progress></div>'+contents);
  bindActions('[data-use]','use',i=>gameBound?.('use',Number(i)));
  bindActions('[data-discard]','discard',i=>gameBound?.('discard',Number(i)));
 }
 function station(which) {
  if(!recipeList[which])return;
  activeStation=which;
  const hotpot=which==='hotpot';
  modal('flightcraft',hotpot?'CAMP COOKING':'ALCHEMY',hotpot?'松柴火锅':'森林炼药台',
   '<p>'+ (hotpot?'米色蘑菇可以炖成一份火锅，装进背包带走。':'选择配方。蘑菇可炼制药剂，首领结晶可用于领悟魔法。') +'</p>'+
   '<div class="flight-recipes">'+recipeList[which].filter(r=>r.item<11||(!(r.item===11?state.ice_unlocked:state.moon_unlocked)&&available(r.ingredient)>0)).map(({item,ingredient,count})=>{
    const enough=available(ingredient)>=count;
    return '<article class="book-card"><span class="book-icon" style="--tint:'+tints[item]+'">'+itemIcon(item)+'</span>'+
     '<div><b>'+(item===11?'冰锥攻击':names[item])+'</b><p>'+(item===11?'从八卦炉扇射五枚冰锥。':descriptions[item])+'</p>'+
     '<small class="'+(enough?'':'shortage')+'">'+names[ingredient]+' · 已有 '+available(ingredient)+' / 需要 '+count+'</small></div>'+
     menuButton(hotpot?'炖制':'炼制','craft',item,!enough)+'</article>';
   }).join('')+'</div>');
  bindActions('[data-craft]','craft',i=>gameBound?.('craft',Number(i)));
 }
 function journal(){
  const done=goals.filter(([key])=>state.goals[key]).length;
  modal('flightjournal','FLIGHT JOURNAL','飞行手记','<p>已完成 '+done+' / 4。你可以按任意顺序游览。</p>'+
   '<div class="flight-goals">'+goals.map(([key,label,text])=>
    '<article class="book-card"><span class="book-icon">'+icon(state.goals[key]?'check':'compass')+'</span>'+
    '<div><b>'+label+'</b><p>'+text+'</p>'+
    (key==='ridge'?'<small>航标 '+(state.ridge_leg||0)+' / 3</small>':'')+'</div>'+
    (inGame&&!state.goals[key]?menuButton(tracked===key?'停止追踪':'追踪','track',key):'')+'</article>').join('')+'</div>');
  bindActions('[data-track]','track',key=>{tracked=tracked===key?'':key;updateHud();close()});
 }
 function visit(cooked, brewed) {
  const response=cooked&&brewed?'你从森林带来了火锅和新配的药。放在缘侧吧，等茶泡好我们慢慢聊。':
   cooked?'路上还带了蘑菇火锅？把它放在缘侧桌上吧，我去拿茶。':
   brewed?'药先搁在靠门那张桌上。飞了一路，坐下把茶喝了再走。':'飞累了就坐会儿。茶在缘侧，天色还早呢。';
  modal('flightvisit','HAKUREI SHRINE','在缘侧拜访灵梦',
   '<div class="visit-lines"><p><b>魔理莎</b>灵梦，我来找你喝茶了。</p><p><b>灵梦</b>'+response+
   '</p></div><div class="modal-actions"><button class="primary" id="endVisit">告辞，再去飞一圈</button></div>');
  $('#endVisit').onclick=close;
 }
 function refreshBossSetting(){
  for (const [id,cap,name,region] of [['cirno','Cirno','琪露诺','雾之湖'],['rumia','Rumia','露米娅','魔法森林']]){
   const button=$('#revive'+cap), status=$('#'+id+'Rest');
   if(!button||!status)continue;
   const seconds=Math.ceil(state.rest_seconds?.[id]||0);
   button.disabled=seconds<=0;
   status.textContent=seconds?'恢复元气中 · '+Math.floor(seconds/60)+':'+String(seconds%60).padStart(2,'0'):(id==='rumia'?'白天在雾之湖南岸，夜里在森林入口前方上空':'已在'+region);
   button.onclick=()=>{
    if(gameBound)gameBound('revive',id);
    else if(seconds){delete state.rest_seconds[id];progress(JSON.stringify(state));toast(name+(id==='rumia'?'白天在雾之湖南岸，夜里在森林入口前方上空':'已在'+region)+'恢复元气')}
   };
  }
 }
 function progress(json){
  try { state=JSON.parse(json); save('flight-save-v5',state) } catch { return }
  updateHud();
  if(opened==='settings') refreshBossSetting();
  else if(opened==='backpack') backpack();
  else if(opened==='flightcraft') station(activeStation);
  else if(opened==='flightjournal') journal();
 }
 function camera(isFirst){
  firstPerson=isFirst;
  save('camera-v5-first',isFirst);
  const button=$('#cameraControl');
  button.querySelector('span').textContent=isFirst?'第一人称':'第三人称';
  button.setAttribute('aria-pressed',String(!isFirst));
  button.setAttribute('aria-label',(isFirst?'第一人称':'第三人称')+'，点击切换');
  $('#distanceControl').hidden=isFirst;
  if(isFirst)showDistance(false);
 }
 function showDistance(open){
  $('#distancePanel').hidden=!open;
  $('#distanceControl').setAttribute('aria-expanded',String(open));
 }
 function flightMode(mounted){
  const button=$('#mountControl');
  const text=mounted?'收起扫帚':'骑上扫帚';
  button.querySelector('span').textContent=text;
  button.setAttribute('aria-label',text+'，快捷键 R');
  button.setAttribute('aria-pressed',String(mounted));
  $('#flyTouch').hidden=!mounted;
  $('#walkTouch').hidden=mounted;
  $('#flightSpeed').hidden=!mounted;
  $('#game').classList.toggle('is-mounted',mounted);
  running=false;
  for(const control of ['#runTouch','#boostTouch'])$(control).setAttribute('aria-pressed','false');
 }
 function target(){
  if(!tracked||state.goals[tracked])return null;
  const key=tracked;
  const coordinates=key==='ridge'?state.ridge_target:state.destinations[key];
  if(!Array.isArray(coordinates))return null;
  return {key, label:goals.find(([id])=>id===key)[1], x:coordinates[0], y:coordinates[1], z:coordinates[2]};
 }
 function updateHud(x,z,yaw){
  const destination=target();
  const tracker=$('#flightTracker');
  $('#packCount').textContent=slotCount()+'/'+state.capacity;
  if(typeof x==='number')observer={x,z,yaw};
  tracker.hidden=!destination||!observer;
  if(tracker.hidden)return;
  const dx=destination.x-observer.x, dz=destination.z-observer.z;
  const range=Math.hypot(dx,dz);
  const bearing=Math.atan2(dx,-dz)+observer.yaw;
  tracker.querySelector('svg').style.transform='rotate('+bearing+'rad)';
  const distance=range>1000?(range/1000).toFixed(1)+' km':Math.round(range)+' m';
  tracker.querySelector('span').textContent=destination.label+' · '+distance+(destination.key==='ridge'?' · '+Math.round(destination.y)+' m 高':'');
 }
 function telemetry(y,mps,remaining,effect){
  $('#flightHeight').textContent=Math.round(y)+' m';
  $('#flightSpeedValue').textContent=Math.round(mps*3.6)+' km/h';
  const chip=$('#flightEffect');
  chip.hidden=!(remaining>0&&names[effect]);
  if(!chip.hidden)chip.textContent=names[effect]+' · '+Math.ceil(remaining)+' 秒';
 }
 function options(){
  return {flight_save:state,legacy_bag:legacy,first_person:firstPerson,chase_distance:chaseDistance};
 }
 function attach(){
  $('#cameraControl').onclick=()=>gameBound?.('camera',!firstPerson);
  $('#mountControl').onclick=()=>gameBound?.('mount',0);
  $('#jumpTouch').onpointerdown=e=>{e.preventDefault();gameBound?.('jump',0)};
  $('#jumpTouch').onclick=e=>{if(e.detail===0)gameBound?.('jump',0)};
  for(const control of ['#runTouch','#boostTouch']){
   const button=$(control);
   button.onclick=()=>{
    running=!running;
    button.setAttribute('aria-pressed',String(running));
    gameBound?.('run',running);
   };
  }
  const slider=$('#chaseDistance');
  slider.value=chaseDistance;
  const showValue=()=>{$('#chaseReadout').textContent=chaseDistance.toFixed(2)+' m'};
  showValue();
  slider.oninput=()=>{
   chaseDistance=Number(slider.value);
   save('chase-distance-v6',chaseDistance);
   showValue();
   gameBound?.('camera_distance',chaseDistance);
  };
  $('#distanceControl').onclick=()=>showDistance($('#distancePanel').hidden);
  document.addEventListener('pointerdown',e=>{
   if(!e.target.closest('#distanceControl,#distancePanel'))showDistance(false);
  });
  $('#questPanel').onclick=$('#flightTracker').onclick=journal;
  document.addEventListener('keydown',e=>{
   if(!inGame||!gameBound||e.repeat||e.altKey||e.ctrlKey||e.metaKey)return;
   if(e.code==='Escape'&&!$('#distancePanel').hidden)showDistance(false);
   if(e.code==='KeyB'&&(!dlg.open||opened==='backpack')){e.preventDefault();dlg.open?close():backpack()}
   if(e.code==='KeyJ'&&(!dlg.open||opened==='flightjournal')){e.preventDefault();dlg.open?close():journal()}
  });
  updateHud();
 }
 return {attach,options,refreshBossSetting,progress,station,visit,camera,flightMode,telemetry,target,updateHud,backpack,state:()=>state};
})();
FlightPanel.attach();
