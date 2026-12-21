'use strict';
const FlightPanel = (() => {
 // Items 12-16 drop from wild yokai; 17-19 are tonics brewed from them. Craft ids 11 and 12
 // are the boss-crystal spells, listed separately in `spells`.
 const names=[
  '米色普通蘑菇','红色帽蘑菇','蓝色帽蘑菇','彩虹色奇幻蘑菇','苹果','梨',
  '蘑菇火锅','疾风药','浮空药','虹彩药','琪露诺的冰晶','宵暗结晶',
  '自然灵露','亮晶晶的文钱','软绵魔力绒球','日向花蜜','冰冷灵质','星辉回灵药','疾风轻身药','日影护身药','天狗疾风羽',
  '星屑矿砂','红魔胡椒粉','霜华冰魄','天狗雷羽屑','蓬莱玉露珠','幻想星辉核',
  '爆裂星火药','极寒冰爆瓶','疾雷连锁瓶','八卦星陨瓶','天狗的相机'
 ];
 const kinds=['食材','炼药材料','炼药材料','稀有炼药材料','果实','果实','料理','药剂','药剂','药剂','魔法材料','魔法材料',
  '炼药材料','稀有珍品','炼药材料','食材 · 炼药材料','炼药材料','实用魔药','实用魔药','实用魔药','魔法材料',
  '宝箱原材','宝箱原材','宝箱原材','宝箱原材','珍稀灵材','核心灵材',
  '攻击魔药','攻击魔药','攻击魔药','攻击魔药','重要道具'];
 const tints=['#decba1','#ed8b70','#8fc7ec','#c4a6e5','#e99b88','#c3d17f','#ffbc74','#e98b74','#80c9df','#c5a9f1','#b7edff','#bd9ce4',
  '#8fe3a8','#d9a36b','#f2e6d2','#f2b44b','#a8dcef','#9fc0ff','#9fe0c0','#f5c97a','#79e9d2',
  '#f6d878','#ff6658','#7ce8ff','#ffe252','#86ffcf','#ff88ea',
  '#ff7a48','#5ee2ff','#ffea4a','#ff6ee0','#f8c579'];
 const descriptions=[
  '健康鲜美，适合炖火锅。','两朵可炼成一瓶疾风药。','两朵可炼成一瓶浮空药。',
  '一朵可炼成一瓶虹彩药。','吃下后恢复 1 点生命，并使短时间内升降更轻盈。','吃下后恢复 1 点生命，并使短时间内升降更轻盈。',
  '炖好后放进背包。享用后恢复 2 点生命，70 秒内扫帚升降提高 10%。',
  '饮用后 45 秒内，水平飞行速度提高 25%。','饮用后 45 秒内，升降速度提高 45%。',
  '饮用后恢复 1 点生命，45 秒内水平飞行速度提高 25%，升降提高 45%。','带到魔法森林的炼药台，可领悟冰锥攻击。','露米娅留下的结晶，可带到森林炼药台。',
  '清早挂在妖精翅膀上的露水，凝着一点自然的灵气。配一朵蓝蘑菇就能熬成回灵药。别直接喝，上回我喝完打了一下午喷嚏。',
  '妖精不知从哪儿捡来的古铜钱，方孔里还透着光。灵梦看见它眼睛会发亮，去神社摇摇铃，投进赛钱箱试试吧。',
  '毛玉掉下来的一团绒毛，软乎乎的还带点静电。跟红蘑菇一起炼，扫帚快得像被风推着走。',
  '向日葵妖精的花心里滴下来的蜜，琥珀色，甜得过头。直接享用可恢复 1 点生命并提神。',
  '幽灵蹭过的地方结出的冷雾晶，握久了手指发麻。跟日向花蜜一冷一热，正好拿来炼护身药。',
  '自然灵露加蓝蘑菇。30 秒内每秒回复 5 P（共 150 P），喝起来像星星在舌头上蹦。',
  '绒球加红蘑菇。45 秒内扫帚最高航速 +25%，转向也更灵敏。小心别一头撞上鸟居。',
  '花蜜、灵质和彩虹蘑菇。立刻恢复 2 点生命，30 秒内还能挡下一次被弹。这瓶我可舍不得随便喝。',
  '幻想乡最快鸦天狗掉下的黑羽，拿在手里都感觉轻飘飘的，炼成魔法肯定快得离谱！',
  '从末吉与中吉宝箱里摸出的发光星砂，轻轻摇晃会发出星铃声，是炼制攻击魔药的基础原料。',
  '辛辣扑鼻的赤红香料，哪怕只是洒进坩埚一撮，也能让药水沸腾爆炸。宝箱怪身上也常粘着它。',
  '雾之湖严冬凝结的六角霜核，冰凉沉手，可把极寒之力封入投掷玻璃瓶中。',
  '妖怪之山雷云与鸦羽摩擦脱落的晶粉，碰一下手指就会噼啪作响。',
  '中吉与大吉宝箱才偶见的莹绿宝珠，含一口可恢复 1 点生命并回复 50 点灵力，亦是顶阶魔药主材。',
  '被红魔妖精严密守护的大吉结晶核，内蕴浓缩星辉，可炼出连发八卦星陨瓶。',
  '【攻击魔药 · Z 键快捷投掷】爆裂星火范围轰击，对 10.5 米内敌人造成 65 点高额伤害。',
  '【攻击魔药 · Z 键快捷投掷】极寒冰爆对 11.5 米内敌人造成 55 点伤害，清散 12 米弹幕并震慑周围小怪 4 秒！',
  '【攻击魔药 · Z 键快捷投掷】引动最多 4 道 75 伤金青连锁天雷跳劈敌群，同时回复 15 点灵力！',
  '【攻击魔药 · Z 键快捷投掷】大吉珍藏！连续引爆 3 波八卦星陨冲击（合计 180 伤），清场弹幕并回复 30 点灵力！','射命丸文匆忙飞走时落下的相机。打开拍照，可以取景，也可以换个表情、比个剪刀手自拍。'
 ];
 const spells={
  11:['冰锥攻击','从八卦炉扇射五枚冰锥。','#b7edff'],
  21:['风符「疾风红叶刃」','魔法阵炼制 · 高速贯穿，冷却 4 秒，消耗 10 P。','#79e9d2'],
  12:['宵暗月光弹','从八卦炉发射追踪月光弹，冷却四秒。','#a98ae5']
 };
 const recipeList={
  hotpot:[{item:6,parts:[[0,3]]}],
  alchemy:[{item:7,parts:[[1,2]]},{item:8,parts:[[2,2]]},{item:9,parts:[[3,1]]},
   {item:17,parts:[[12,1],[2,1]]},{item:18,parts:[[14,1],[1,1]]},{item:19,parts:[[15,1],[16,1],[3,1]]}],
  attack_potions:[{item:27,parts:[[21,2],[22,1]]},{item:28,parts:[[23,2],[12,1]]},{item:29,parts:[[24,2],[14,1]]},{item:30,parts:[[26,1],[25,1],[22,1]]}],
  spells:[{item:11,parts:[[10,1]]},{item:12,parts:[[11,1]]},{item:21,parts:[[20,1]]}]
 };
 const usable=i=>(i>=4&&i<10)||i===15||(i>=17&&i<=19)||i===25||(i>=27&&i<=30);
 const food=i=>(i>=4&&i<=6)||i===15||i===25;
 const attackPotion=i=>i>=27&&i<=30;
 const itemCat=i=>(i===10||i===11||i===20||i===26||i===31)?'key':(usable(i)?'consumable':'daily');
 const packCats=[['all','全部','all'],['daily','日常道具','日常'],['key','重要线索','线索'],['consumable','消耗道具','消耗']];
 const species=[['fairy','妖精'],['kedama','毛玉'],['sunflower','向日葵妖精'],['phantom','幽灵']];
 const wildGlyphs={
  feather:'<path d="M2 22L15 9M5 19C3 10 11 2 21 3Q22 11 17 15L12 15L14 17Q10 20 5 19Z"/>',
  drop:'<path d="M12 3c3.5 4.6 6 8 6 11a6 6 0 0 1-12 0c0-3 2.5-6.4 6-11Z"/><path d="M9.5 15.5a2.6 2.6 0 0 0 2.4 2.4"/>',
  coin:'<circle cx="12" cy="12" r="8.5"/><path d="M10 10h4v4h-4z"/>',
  fluff:'<path d="M7 9.5a3 3 0 0 1 4-3.4 3.2 3.2 0 0 1 5.6 1.5A3 3 0 0 1 18 13a3 3 0 0 1-2.6 4.4A3.2 3.2 0 0 1 10 18a3 3 0 0 1-4-3.5 3 3 0 0 1 1-5Z"/>',
  gem:'<path d="m12 2.5 5 7-5 12-5-12Z"/><path d="M7 9.5h10"/>'
 };
 $('#symbols')?.insertAdjacentHTML('beforeend',Object.entries(wildGlyphs).map(([key,path])=>'<symbol id="i-'+key+'" viewBox="0 0 24 24">'+path+'</symbol>').join(''));
 const first=()=>({items:names.map(()=>0),capacity:0,goals:{},destinations:{},ridge_leg:0,quest_state:{tracked:'main_anomaly_cirno',main_done:0,main_total:2,quests:[],active:null}});
 let selectedSave=null;
 let state=first();
 let firstPerson=get('camera-v5-first',false), questFilter='all', questSelected='', packTab='all', activeStation='', running=false;
 let chaseDistance=Math.min(8,Math.max(1.85,Number(get('chase-distance-v6',4.35))||4.35));
 const slotCount=()=>state.items.reduce((sum,n)=>sum+n,0);
 const available=i=>state.items[i]||0;
 const itemIcon=i=>icon(i===31?'camera':i===20?'feather':i<4?'mushroom':i<6?'apple':i===6?'pot':i===12||i===15||i===25?'drop':i===13?'coin':i===14||i===24?'fluff':i===16||i===23||i===26?'gem':'vial');
 const menuButton=(label,action,i,disabled=false)=>'<button class="small-btn" data-'+action+'="'+i+'"'+(disabled?' disabled':'')+'>'+label+'</button>';
 function bindActions(selector,action,handler){
  document.querySelectorAll(selector).forEach(el=>el.onclick=()=>handler(el.dataset[action]));
 }
 function backpack(tabSwap=false) {
  const slots=slotCount();
  const owned=names.map((name,i)=>[name,i]).filter(([,i])=>available(i)>0);
  const catSums={all:slots,daily:0,key:0,consumable:0};
  for(const [,i] of owned)catSums[itemCat(i)]+=available(i);
  const tally=state.wild||{};
  const defeats=(tally.fairy||0)+(tally.kedama||0)+(tally.sunflower||0)+(tally.phantom||0);
  const spellBadges=['八卦炉',state.ice_unlocked?'冰锥攻击':'',state.moon_unlocked?'宵暗月光弹':'',state.wind_unlocked?'疾风红叶刃':'',state.rainbow_unlocked?'华彩乱战':''].filter(Boolean)
   .map(s=>'<span class="marisa-badge">'+s+'</span>').join('');
  const hero='<div class="marisa-profile">'+
   '<figure class="marisa-portrait"><img src="assets/portraits/marisa.jpg" alt="雾雨魔理沙立绘" loading="eager"></figure>'+
   '<div class="marisa-stats"><div class="marisa-name"><b>雾雨魔理沙</b><small>普通的魔法使 · 魔法森林</small></div>'+
   '<div class="marisa-badges">'+spellBadges+'</div>'+
   '<div class="marisa-meta"><span>退治妖怪 <b>'+defeats+'</b></span><span>蓝[点] <b>'+(tally.points||0)+'</b></span><span>赛钱 <b>'+(tally.offerings||0)+'</b></span></div>'+
   '<div class="capacity pack-unlimited"><span class="pack-cap-pill">∞ 无限行囊</span><span>已收纳 <strong>'+slots+'</strong> 件（'+owned.length+' 种）</span></div></div></div>';
  const tabs='<div class="pack-tabs" role="tablist" aria-label="背包道具分类">'+packCats.map(([cid,label])=>
   '<button class="pack-tab'+(packTab===cid?' active':'')+'" role="tab" aria-selected="'+(packTab===cid)+'" data-pack-tab="'+cid+'"><span>'+label+'</span><em>'+catSums[cid]+'</em></button>').join('')+'</div>';
  const cards=owned.filter(([,i])=>packTab==='all'||itemCat(i)===packTab);
  const catNames={daily:'日常',key:'线索',consumable:'消耗'};
  const emptyHints={
   all:'背包是空的。低空飞进魔法森林，采集蘑菇、开启宝箱或讨伐妖怪即可收纳。',
   daily:'暂无日常道具。采集蘑菇、打开宝箱或击退野外妖怪即可获得素材。',
   key:'暂无重要线索。击败区域首领或开启大吉宝箱后，信物与线索会收录于此。',
   consumable:'暂无消耗道具。在火锅台烹制料理，或在炼药台炼制增益与攻击魔药吧。'
  };
  const gridBody=cards.length ? '<div class="book-grid flight-items pack-grid'+(tabSwap?' pack-panel-fade':'')+'">'+cards.map(([name,i],idx)=>{
   const cat=itemCat(i);
   const canDrop=inGame&&i!==31&&(i===20?state.wind_unlocked||available(i)>1:i<10||i>11||(i===10?state.ice_unlocked:state.moon_unlocked)||available(i)>1);
   return '<article class="book-card" style="--i:'+idx+'"><span class="book-icon" style="--tint:'+tints[i]+'">'+itemIcon(i)+'</span>'+
   '<div class="pack-card-body"><div class="pack-card-head"><b>'+name+'</b><span class="pack-qty">×'+available(i)+'</span></div>'+
   '<div class="pack-card-meta"><span class="pack-cat-pill" data-cat="'+cat+'">'+catNames[cat]+'</span><span class="pack-cat-kind">'+kinds[i]+'</span></div>'+
   '<p>'+descriptions[i]+'</p>'+
   (canDrop?'<div class="item-actions">'+(usable(i)?menuButton(attackPotion(i)?'投掷':(food(i)?'享用':'饮用'),'use',i):'')+menuButton('丢弃一件','discard',i)+'</div>':'')+
   '</div></article>';
  }).join('')+'</div>' : '<p class="flight-empty'+(tabSwap?' pack-panel-fade':'')+'">'+emptyHints[packTab]+'</p>';
  if(tabSwap&&opened==='backpack'&&dlg.open){
   const box=$('#modalContent');
   if(box)box.innerHTML='<span class="modal-tag">BACKPACK</span><h2>魔理莎的背包</h2>'+hero+tabs+gridBody;
  }else{
   modal('backpack','BACKPACK','魔理莎的背包',hero+tabs+gridBody);
  }
  bindActions('[data-pack-tab]','packTab',cid=>{packTab=cid;backpack(true);});
  bindActions('[data-use]','use',i=>{const n=Number(i);if(attackPotion(n))close();gameBound?.('use',n);});
  bindActions('[data-discard]','discard',i=>gameBound?.('discard',Number(i)));
 }
 function recipeCard({item,parts},verb,spell){
  const enough=parts.every(([id,count])=>available(id)>=count);
  const [label,text,tint]=spell?spells[item]:[names[item],descriptions[item],tints[item]];
  return '<article class="book-card"><span class="book-icon" style="--tint:'+tint+'">'+(spell?icon('vial'):itemIcon(item))+'</span>'+
   '<div><b>'+label+'</b><p>'+text+'</p>'+parts.map(([id,count])=>
    '<small class="'+(available(id)>=count?'':'shortage')+'">'+names[id]+' · 已有 '+available(id)+' / 需要 '+count+'</small>').join('')+'</div>'+
   menuButton(verb,'craft',item,!enough)+'</article>';
 }
 function circlePanel(cid) {
  activeStation = 'circle:' + cid;
  const circles = Array.isArray(state.circles) ? state.circles : [];
  const cur = circles.find(c => c.id === cid) || {id: cid, name: '魔法阵'};
  const MAX_SKILLS = 4;
  const eq = state.equipped_skills || {laser: true, spark: true, ice: false, moon: false, wind: false, rainbow: false};
  const skillDefs = [
    ['laser', '激光魔法', '右键 / E · 持续贯通光束 · 10 P', true],
    ['spark', '恋符「极限火花」', 'Q · 消耗 100 P 的强力符卡', true],
    ['ice', '冰锥攻击', 'F · 扇形五连冰锥 · 10 P', !!state.ice_unlocked],
    ['moon', '宵暗月光弹', 'G · 追踪月光弹 · 10 P', !!state.moon_unlocked],
    ['wind','风符「疾风红叶刃」','X · 高速贯穿 · 冷却 4 秒 · 10 P',!!state.wind_unlocked],
    ['rainbow','华彩乱战','N · 扇形七彩星弹 · 冷却 4.5 秒 · 10 P',!!state.rainbow_unlocked]
  ];
  const restBlock = '<div class="book-grid" style="margin-bottom:12px">' +
    '<article class="book-card"><span class="book-icon" style="--tint:#7ef0b5">' + icon('sun') + '</span>' +
    '<div><b>① 休息</b><small>恢复全部生命值 (3/3)</small><p>在温暖的魔法阵中稍作休整，瞬间回复所有生命。</p></div>' +
    '<button class="primary" id="circleRestBtn">立即休息</button></article>' +
    '<article class="book-card"><span class="book-icon" style="--tint:#d7b4ff">' + icon('vial') + '</span>' +
    '<div><b>④ 炼药</b><small>调制药剂与领悟魔法</small><p>借用魔法阵魔力炼制回血药、增益药或首领结晶魔法。</p></div>' +
    '<button class="small-btn" id="circleAlchemyBtn">打开炼药</button></article></div>';
  const eqCount = skillDefs.filter(([id, , , u]) => u && eq[id] === true).length;
  const equipBlock = '<h3>② 整备 · 技能与符卡（已携带 ' + eqCount + '/' + MAX_SKILLS + '，超出需在此更换）</h3><div class="book-grid" style="margin-bottom:12px">' +
    skillDefs.map(([id, name, desc, unlocked]) => {
      const on = eq[id] === true;
      const full = unlocked && !on && eqCount >= MAX_SKILLS;
      const emblem = id === 'rainbow' && document.documentElement.dataset.ui === 'classic' ? '<img src="assets/rainbow.svg" width="34" height="34" alt="">' : icon(id === 'spark' ? 'sun' : 'vial');
      return '<article class="book-card"><span class="book-icon" style="--tint:' + (unlocked && on ? '#ffd97a' : '#7b878c') + '">' + emblem + '</span>' +
        '<div><b>' + name + '</b><small>' + (unlocked ? (on ? '已装备' : (full ? '已满 4/4' : '未装备')) : '尚未领悟') + '</small><p>' + desc + '</p></div>' +
        (unlocked ? '<button class="small-btn" data-toggle-skill="' + id + '"' + (full ? ' disabled' : '') + '>' + (on ? '卸下' : (full ? '已满' : '装备')) + '</button>' : '<button class="small-btn" disabled>未解锁</button>') +
        '</article>';
    }).join('') + '</div>';
  const areas = new Map();
  for (const c of circles) {
    const area = c.region || c.name.split(' · ')[0];
    if (!areas.has(area)) areas.set(area, []);
    areas.get(area).push(c);
  }
  const tpBlock = '<h3>③ 传送 · 选择区域（传送后自动设为复活点）</h3>' +
    Array.from(areas, ([area, stops]) => {
      const current = stops.some(c => c.id === cid);
      const count = stops.filter(c => c.active).length;
      return '<details' + (current ? ' open' : '') + '><summary style="cursor:pointer;padding:12px 4px;font-weight:bold">' +
        area + '　' + count + ' / ' + stops.length + ' 已激活' + (current ? ' · 当前区域' : '') +
        '</summary><div class="book-grid">' + stops.map(c => {
          const isHere = c.id === cid;
          const isRespawn = c.id === state.last_circle;
          return '<article class="book-card"><span class="book-icon" style="--tint:' + (c.active ? '#ffd966' : '#5ad6ff') + '">' + icon('compass') + '</span>' +
            '<div><b>' + c.name + '</b><small>' + (c.active ? (isHere ? '当前所在' : '已激活') + (isRespawn ? ' · 复活点' : '') : '未激活（需靠近探索激活）') + '</small>' +
            '<p>坐标 X ' + c.x + ' · Z ' + c.z + '</p></div>' +
            '<button class="small-btn" data-teleport="' + c.id + '"' + (!c.active || isHere ? ' disabled' : '') + '>' + (isHere ? '当前位置' : (c.active ? '传送' : '未激活')) + '</button></article>';
        }).join('') + '</div></details>';
    }).join('');
  modal('flightcircle', 'MAGIC CIRCLE', '✦ ' + cur.name, restBlock + equipBlock + tpBlock);
  $('#circleRestBtn').onclick = () => gameBound?.('circle_rest', 0);
  $('#circleAlchemyBtn').onclick = () => station('alchemy');
  document.querySelectorAll('[data-toggle-skill]').forEach(b => b.onclick = () => gameBound?.('toggle_skill', b.dataset.toggleSkill));
  document.querySelectorAll('[data-teleport]').forEach(b => b.onclick = () => { close(); gameBound?.('teleport', b.dataset.teleport); });
 }
 function station(which) {
  if (typeof which === 'string' && which.startsWith('circle:')) {
   circlePanel(which.slice(7));
   return;
  }
  if(!recipeList[which])return;
  activeStation=which;
  const hotpot=which==='hotpot';
  const verb=hotpot?'炖制':'炼制';
  const learnable=hotpot?[]:recipeList.spells.filter(r=>!(r.item===21?state.wind_unlocked:r.item===11?state.ice_unlocked:state.moon_unlocked)&&available(r.parts[0][0])>0);
  modal('flightcraft',hotpot?'CAMP COOKING':'ALCHEMY',hotpot?'松柴火锅':'炼药台',
   '<p>'+ (hotpot?'米色蘑菇可以炖成一份火锅，装进背包带走。':'蘑菇、野外掉落物与大世界宝箱材料可炼成增益/攻击魔药；首领材料用于永久领悟魔法。') +'</p>'+
   (hotpot?'':'<h3>实用魔药</h3>')+
   '<div class="flight-recipes">'+recipeList[which].map(r=>recipeCard(r,verb,false)).join('')+'</div>'+
   (hotpot?'':'<h3>攻击魔药 · 宝箱炼金（快捷键 Z 快捷投掷）</h3><div class="flight-recipes">'+recipeList.attack_potions.map(r=>recipeCard(r,'炼制',false)).join('')+'</div>')+
   (learnable.length?'<h3>永久魔法 · 首领材料</h3><div class="flight-recipes">'+learnable.map(r=>recipeCard(r,'领悟',true)).join('')+'</div>':''));
  bindActions('[data-craft]','craft',i=>gameBound?.('craft',Number(i)));
 }
 function fieldNotes(){
  const tally=state.wild||{};
  const cs=state.chest_stats||{};
  const seen=new Set(state.seen||[]);
  const notes=[20,...Array.from({length:19},(_,k)=>k+12).filter(i=>i!==20)].filter(i=>seen.has(i)||available(i)>0);
  const chestLine='<h3>幻想乡寻宝记录</h3><p>已开启宝箱 <b>'+(cs.opened_total||0)+' / '+(cs.total||150)+'</b>（魔法森林 '+(cs.forest_opened||0)+'/50 · 雾之湖 '+(cs.lake_opened||0)+'/50 · 妖怪之山 '+(cs.mountain_opened||0)+'/50 · 识破宝箱怪 '+(cs.mimics_opened||0)+'/15）</p>';
  return chestLine+'<h3>野外与宝箱见闻</h3><p>蓝色[点] '+(tally.points||0)+' 枚 · '+species.map(([key,label])=>label+' '+(tally[key]||0)).join(' · ')+
   ' · 赛钱 '+(tally.offerings||0)+' 次</p>'+
   (notes.length?'<div class="book-grid flight-items">'+notes.map(i=>'<article class="book-card"><span class="book-icon" style="--tint:'+tints[i]+'">'+itemIcon(i)+
    '</span><div><b>'+names[i]+'</b><small>'+kinds[i]+'</small><p>'+descriptions[i]+'</p></div></article>').join('')+'</div>':
    '<p class="flight-empty">妖精、毛玉、向日葵妖精、幽灵与各地宝箱都藏着奇特素材。击退或寻宝即可记入手记。</p>');
 }
 function bearingInfo(tgt){
  if(!Array.isArray(tgt)||tgt.length<3||!observer)return '';
  const dx=tgt[0]-observer.x, dz=tgt[2]-observer.z;
  const dist=Math.hypot(dx,dz);
  const dStr=dist>=1000?(dist/1000).toFixed(1)+' km':Math.round(dist)+' m';
  const rel=((Math.atan2(dx,-dz)+observer.yaw+Math.PI/8)%(Math.PI*2)+Math.PI*2)%(Math.PI*2);
  const arrows=['↑','↗','→','↘','↓','↙','←','↖'];
  return arrows[Math.min(7,Math.floor(rel/(Math.PI/4)))]+' '+dStr;
 }
 function journal(filter=questFilter, selectedId=questSelected){
  questFilter=filter;
  questSelected=selectedId;
  const qs=state.quest_state||{tracked:'main_anomaly_cirno',main_done:0,main_total:2,quests:[],active:null};
  const all=Array.isArray(qs.quests)?qs.quests:[];
  const trackedId=qs.tracked||'';
  if(selectedId){
   const q=all.find(x=>x.id===selectedId);
   if(q){
    const done=q.status==='completed';
    const badge=done?'✓ 已完成':(q.id===trackedId?'★ 当前追踪中':'进行中');
    const locDist=bearingInfo(q.target);
    const stepsHtml=(q.steps||[]).map(st=>'<li class="'+(st.done?'is-done':'')+'">'+(st.done?'✓ ':'▶ ')+st.text+'</li>').join('');
    modal('flightjournal',q.chapter||'QUEST DETAIL',q.title,'<p><b>状态：</b>'+badge+'</p><p>'+q.description+'</p>'+
     '<div class="quest-detail-meta"><div><b>目标地点：</b>'+q.location+(locDist?'（'+locDist+'）':'')+'</div>'+
     '<div><b>触发条件：</b>'+q.time_hint+'</div><div><b>完成奖励：</b>'+q.reward+'</div></div>'+
     '<h3>任务步骤</h3><ul class="quest-steps">'+stepsHtml+'</ul>'+
     '<div class="modal-actions">'+
     (!done?menuButton(q.id===trackedId?'★ 已在追踪中':'★ 设为当前任务指引','trackquest',q.id,q.id===trackedId):'')+
     '<button class="small-btn" id="questBackBtn">← 返回任务列表</button></div>');
    $('#questBackBtn').onclick=()=>journal(questFilter,'');
    bindActions('[data-trackquest]','trackquest',qid=>{gameBound?.('track_quest',qid);journal(questFilter,qid)});
    return;
   }
  }
  const tabsHtml='<div class="quest-tabs">'+[['all','全部任务'],['main','主线 · 调查异变'],['side','支线委托']].map(([id,label])=>
   '<button type="button" class="quest-tab'+(filter===id?' is-active':'')+'" data-qtab="'+id+'">'+label+'</button>').join('')+'</div>';
  const filtered=all.filter(q=>filter==='all'||q.category===filter);
  const cardsHtml=filtered.length?('<div class="flight-goals">'+filtered.map(q=>{
   const done=q.status==='completed';
   const locDist=!done?bearingInfo(q.target):'';
   const badge=done?'✓ 已完成':(q.id===trackedId?'★ 追踪中':'进行中');
   return '<article class="book-card"><span class="book-icon">'+icon(done?'check':'compass')+'</span>'+
    '<div><small>'+q.chapter+' · '+badge+(locDist?' · '+locDist:'')+'</small><b>'+q.title+'</b><p>'+q.summary+'</p></div>'+
    menuButton('查看详情','qdetail',q.id)+'</article>';
  }).join('')+'</div>'):'<p class="flight-empty">暂无支线委托 · 后续版本将在幻想乡各地陆续开放更多主线章节与支线任务！</p>';
  modal('flightjournal','QUEST LOG','幻想乡任务志','<p>主线「调查异变」进度：<b>'+(qs.main_done||0)+' / '+(qs.main_total||2)+'</b> · 点击任意任务查看详情与具体地点指引。</p>'+tabsHtml+cardsHtml+fieldNotes());
  bindActions('[data-qtab]','qtab',id=>journal(id,''));
  bindActions('[data-qdetail]','qdetail',id=>journal(filter,id));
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
  for (const [id,cap,name,region] of [['cirno','Cirno','琪露诺','雾之湖'],['rumia','Rumia','露米娅','魔法森林'],['aya','Aya','射命丸文','妖怪之山北岭']]){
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
 function selectSlot(slot){
  selectedSave=WebSaves.select(slot);
  state=selectedSave||first();
  running=false;questFilter='all';questSelected='';packTab='all';activeStation='';
  for(const id of ['#boostTouch','#runTouch'])$(id).setAttribute('aria-pressed','false');
  showDistance(false);
  updateHud();
  return selectedSave===null;
 }
 function progress(json,slot){
  let next;
  try{next=JSON.parse(json)}catch{return false}
  if(!Array.isArray(next?.items))return false;
  const ok=WebSaves.store(next,slot);
  if(!ok&&slot!==undefined)return false;
  selectedSave=state=next;
  window.CombatHUD?.setEquipped?.(state.equipped_skills);
  updateHud();
  if(opened==='settings') refreshBossSetting();
  else if(opened==='backpack') backpack();
  else if(opened==='flightcraft') station(activeStation);
  else if(opened==='flightcircle' && activeStation.startsWith('circle:')) circlePanel(activeStation.slice(7));
  else if(opened==='flightjournal') journal();
  return ok;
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
 function placeSeat(){
  const seat=$('#sideSeat'), mount=$('#mountControl');
  if(!seat||seat.hidden)return;
  const left=mount.offsetLeft, top=mount.offsetTop;
  seat.style.left=(left>innerWidth/2?left-57:left)+'px';
  seat.style.top=(left>innerWidth/2?top+(mount.offsetHeight-42)/2:top+mount.offsetHeight+5)+'px';
 }
 function swimMode(active){
  const mounted=$('#game').classList.contains('is-mounted');
  $('#game').classList.toggle('is-swimming',active);
  $('#flyTouch').hidden=!(mounted||active);
  $('#walkTouch').hidden=mounted||active;
  $('#boostTouch').hidden=active;
  $('[data-rise="1"]').setAttribute('aria-label',active?'上浮':'上升');
  $('[data-rise="-1"]').setAttribute('aria-label',active?'下潜':'下降');
  running=false;
  for(const control of ['#runTouch','#boostTouch'])$(control).setAttribute('aria-pressed','false');
 }
 function flightMode(mounted){
  $('#sideSeat').hidden=!mounted||!$('#game').classList.contains('touch-mode');
  if(mounted)requestAnimationFrame(placeSeat);
  const button=$('#mountControl');
  const text=mounted?'收起扫帚':'骑上扫帚';
  button.querySelector('span').textContent=text;
  button.setAttribute('aria-label',text+'，快捷键 R');
  button.setAttribute('aria-pressed',String(mounted));
  $('#flightSpeed').hidden=!mounted;
  $('#game').classList.toggle('is-mounted',mounted);
  swimMode(!mounted&&$('#game').classList.contains('is-swimming'));
 }
 function target(){
  const q=state.quest_state?.active;
  if(!q||q.status==='completed'||!Array.isArray(q.target))return null;
  return {key:q.id, label:q.short_title||q.title, location:q.location||'', summary:q.summary||'', x:q.target[0], y:q.target[1], z:q.target[2]};
 }
 function updateHud(x,z,yaw){
  const destination=target();
  const tracker=$('#flightTracker');
  $('#packCount').textContent=slotCount()+' 件';
  if(typeof x==='number')observer={x,z,yaw};
  if(tracker)tracker.hidden=true;
  const qs=state.quest_state;
  const active=qs?.active;
  if(window.MiniMapHUD?.setQuestCard){
   if(!active){
    window.MiniMapHUD.setQuestCard('★ 主线 · 调查异变','点击查看任务详情与指引');
   }else if(active.status==='completed'){
    window.MiniMapHUD.setQuestCard('✓ 主线 · 调查异变已查明','琪露诺与露米娅线索已全部完成');
   }else{
    const dir=bearingInfo(active.target);
    window.MiniMapHUD.setQuestCard('★ '+(active.short_title||active.title),(dir?dir+' · ':'')+(active.location||'')+' · '+(active.summary||''));
   }
  }
 }
 function telemetry(y,mps,remaining,effect,extra=''){
  $('#flightHeight').textContent=Math.round(y)+' m';
  $('#flightSpeedValue').textContent=Math.round(mps*3.6)+' km/h';
  const chip=$('#flightEffect');
  const parts=[];
  if(remaining>0&&names[effect])parts.push(names[effect]+' · '+Math.ceil(remaining)+' 秒');
  if(extra)parts.push(extra);
  chip.hidden=!parts.length;
  if(!chip.hidden)chip.textContent=parts.join(' · ');
 }
 function options(){
  return {flight_save:selectedSave,first_person:firstPerson,chase_distance:chaseDistance};
 }
 function attach(){
  $('#cameraControl').onclick=()=>gameBound?.('camera',!firstPerson);
  $('#mountControl').onclick=()=>gameBound?.('mount',0);
  const seat=document.createElement('button');
  seat.id='sideSeat';seat.type='button';seat.textContent='横坐';seat.hidden=true;
  seat.setAttribute('aria-label','切换横坐，快捷键 C');
  seat.style.cssText='position:absolute;z-index:3;min-width:52px;height:42px;color:#ffebba;border:1px solid #dab574aa;background:#14182cd9;border-radius:22px;touch-action:manipulation;font-size:13px';
  seat.onclick=()=>gameBound?.('seat',0);
  $('#mountControl').after(seat);
  new ResizeObserver(placeSeat).observe($('#mountControl'));
  window.addEventListener('resize',placeSeat);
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
   if(!playing()||!gameBound||e.repeat||e.altKey||e.ctrlKey||e.metaKey)return;
   if(e.code==='Escape'&&!$('#distancePanel').hidden)showDistance(false);
   if(e.code==='KeyB'&&(!dlg.open||opened==='backpack')){e.preventDefault();dlg.open?close():backpack()}
   if(e.code==='KeyJ'&&(!dlg.open||opened==='flightjournal')){e.preventDefault();dlg.open?close():journal()}
  });
  updateHud();
 }
 return {attach,options,selectSlot,refreshBossSetting,progress,station,visit,camera,flightMode,swimMode,telemetry,target,updateHud,backpack,state:()=>state};
})();
FlightPanel.attach();
