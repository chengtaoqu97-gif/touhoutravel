// Run the exact shipped automatic canvas policy through the production sizing helper.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const {dimensions} = require('../dist/flight-controls.js');
const source = fs.readFileSync(path.join(__dirname,'../dist/app-v28.0.js'),'utf8');
const fn = source.slice(source.indexOf('function targetPixels'),source.indexOf('function loadEngine'));
function screen(w,h,dpr,device='mobile',detail='auto',safeBoot=false) {
 const target = vm.runInNewContext(fn+';targetPixels', {window:{devicePixelRatio:dpr},device,detail,safeBoot});
 return dimensions(w,h,target(w,h));
}
assert.deepEqual(screen(800,360,3),[2400,1080]);
assert.deepEqual(screen(360,800,3),[1080,2400]);
assert.deepEqual(screen(960,540,2),[1920,1080]);
assert.deepEqual(screen(640,360,2),[1280,720]);
assert.deepEqual(screen(1000,400,4),[2560,1024]);
assert.deepEqual(screen(900,720,2),[1350,1080]);
assert.deepEqual(screen(800,360,3,'mobile','720'),[1600,720]);
assert.deepEqual(screen(1920,1080,2,'desktop'),[1920,1080]);
assert.deepEqual(screen(960,540,3,'mobile','1080',true),[960,540]);
console.log('PASS mobile Web canvas: 9 DPR/aspect/manual/recovery cases');
