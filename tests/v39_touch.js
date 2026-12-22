'use strict';
// Exercise the exact pointer handlers shipped with the Web export.
const assert = require('node:assert/strict');
const {bind} = require('../dist/flight-controls-v39.0.js');
let frame;
global.requestAnimationFrame = fn => {frame = fn; return 1};
global.cancelAnimationFrame = () => {frame=null};
function area() {
  const events = {};
  return {
    addEventListener(type, fn) {events[type]=fn},
    setPointerCapture() {},
    getBoundingClientRect(){return {left:0,top:0}},
    parentElement:{getBoundingClientRect(){return {width:960,height:540}}},
    emit(type, pointerId, clientX,clientY){
      events['pointer'+type]({pointerId,clientX,clientY,preventDefault(){}});
    }
  }
}
const movePad=area(),lookPad=area();
const stick={firstElementChild:{style:{}},style:{},classList:{add(){},remove(){}}};
let axes,zoom=0;
const reset=bind({movePad,lookPad,stick,liftButtons:[],active:()=>true,
  send:(...args)=>{axes=args},onZoom:d=>{zoom+=d}});
for(const first of [movePad,lookPad]){
  reset();
  if(first===lookPad)lookPad.emit('down',4,700,180);
  movePad.emit('down',12,240,320);
  if(first===movePad)lookPad.emit('down',4,700,180);
  lookPad.emit('move',4,730,150);
  movePad.emit('move',12,270,280);
  frame();
  assert(Math.abs(axes[0]-.6)<1e-5 && Math.abs(axes[1]+.8)<1e-5);
  assert(axes[3]>0 && axes[4]<0);
  lookPad.emit('down',8,670,310);
  lookPad.emit('move',8,620,290);
  lookPad.emit('move',4,685,150);
  frame();
  assert(axes[3]<0 && axes[0]>0 && zoom===0);
  movePad.emit('cancel',12);
  frame();
  assert(axes[0]===0 && axes[1]===0);
}
reset();
lookPad.emit('down',1,500,200);
lookPad.emit('down',2,600,200);
lookPad.emit('move',2,660,200);
assert(zoom<0);
console.log('PASS both thumb orders, diagonal travel, extra finger, cancel and intentional zoom');
