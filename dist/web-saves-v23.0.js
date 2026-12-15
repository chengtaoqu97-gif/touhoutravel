'use strict';
// Commit the active slot and its data atomically. Old keys are never changed,
// even after the player explicitly overwrites the migrated first slot.
const WebSaves = (() => {
 const key='gx-flight-slots-v23';
 const slotNumber=n=>Number.isInteger(n)&&n>=1&&n<=3;
 const valid=v=>v&&typeof v==='object'&&Array.isArray(v.items);
 let current=1,selected=false,lastWarning=0;
 function warning(text){
  const now=Date.now();
  if(now-lastWarning>4500){toast(text);lastWarning=now}
 }
 function readLegacy(){
  // Preserve even a damaged legacy record: don't expose it as an empty slot.
  const old=localStorage.getItem('gx-flight-save-v5');
  const bag=localStorage.getItem('gx-bag');
  try{
   const data=JSON.parse(old);
   if(data!==null)return valid(data)?data:{unreadable:true};
   const items=JSON.parse(bag);
   if(items===null||Array.isArray(items)&&!items.length)return null;
   if(Array.isArray(items))return {items};
  }catch{}
  return {unreadable:true};
 }
 function read(){
  const raw=localStorage.getItem(key);
  if(raw===null)return {active:1,slots:[readLegacy(),null,null]};
  const disk=JSON.parse(raw);
  if(!slotNumber(disk?.active)||!Array.isArray(disk.slots)||disk.slots.length!==3)
   throw SyntaxError('Invalid save data');
  return disk;
 }
 function info(){
  try{
   const disk=read();
   const slots=disk.slots.map(v=>v===null||valid(v)?v:{unreadable:true});
   return {active:selected?current:disk.active,slots};
  }catch(e){
   warning('无法读取本地存档，原有数据已保留。请检查浏览器存储权限。');
   // Browser privacy restrictions need not prevent a temporary session.
   const slots=e instanceof SyntaxError?[1,2,3].map(()=>({unreadable:true})):[null,null,null];
   return {active:current,slots};
  }
 }
 function select(slot){
  if(!slotNumber(slot))throw Error('无效的存档位置');
  const record=info().slots[slot-1];
  if(record?.unreadable)throw Error('该存档无法读取，原数据已保留');
  current=slot;
  selected=true;
  return record;
 }
 function store(data,slot=current){
  // Ignore callbacks from worlds which have already been discarded.
  if(!selected||!slotNumber(slot)||!valid(data))return false;
  try{
   const disk=read(),previous=disk.slots[slot-1];
   if(previous!==null&&!valid(previous))throw Error('Unreadable save');
   disk.active=slot;
   disk.slots[slot-1]=data;
   localStorage.setItem(key,JSON.stringify(disk));
   current=slot;
   return true;
  }catch{
   warning('存档写入失败，本次进度尚未保存。请检查存储权限或剩余空间。');
   return false;
  }
 }
 return {info,select,store,clear:()=>{selected=false},active:()=>current};
})();
