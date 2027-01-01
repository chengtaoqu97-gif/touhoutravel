// Run the exact shipped automatic canvas policy through the production sizing helper.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const {dimensions} = require('../dist/flight-controls-v39.0.js');
const source = fs.readFileSync(path.join(__dirname,'../dist/app-v55.1.js'),'utf8');
const fn = source.slice(source.indexOf('function targetPixels'),source.indexOf('function loadEngine'));
function screen(w,h,dpr,device='mobile',detail='auto',safeBoot=false,memory=8) {
 const target = vm.runInNewContext(fn+';targetPixels', {window:{devicePixelRatio:dpr},handheld:device==='mobile',navigator:{deviceMemory:memory},detail,safeBoot});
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
assert.deepEqual(screen(800,360,3,'mobile','2160'),[2400,1080]);
assert.deepEqual(screen(800,360,3,'mobile','2160',false,4),[2000,900]);
assert.deepEqual(screen(360,800,3,'mobile','1440',false,4),[900,2000]);
assert.deepEqual(screen(1920,1080,1,'desktop','2160'),[3840,2160]);
console.log('PASS mobile Web canvas: 13 DPR/aspect/manual/recovery cases');
