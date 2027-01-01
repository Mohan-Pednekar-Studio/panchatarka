import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
import test from 'node:test';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const src='android/app/src/main/java/com/mohanpednekar/panchatarka/';
test('visible native Meru route uses actual triangle geometry and separate durable record',()=>{
 const main=read(src+'MainActivity.java'),activity=read(src+'PyramidPracticeActivity.java'),manifest=read('android/app/src/main/AndroidManifest.xml');
 assert.match(main,/Meru Prastara · मेरु प्रस्तार/);
 assert.match(main,/startActivity\(new android\.content\.Intent\(this, PyramidPracticeActivity\.class\)\)/);
 assert.match(manifest,/android:name="\.PyramidPracticeActivity" android:exported="false"/);
 assert.match(activity,/rows\*\(rows\+1\)\/2/);assert.match(activity,/col<=row/);
 assert.match(activity,/new InputFilter.LengthFilter\(3\)/);assert.match(activity,/value>=1&&value<=144/);
 assert.match(activity,/coordinator::undo/);assert.match(activity,/coordinator.edit\(cell,value\)/);
 assert.match(activity,/ExtraPracticeAtomicFile.openPrivate\(/);
 assert.match(activity,/new AlertDialog.Builder\(this\)/);assert.match(activity,/number.setContentDescription/);
 assert.match(read(src+'ExtraPracticeRecord.java'),/number-pyramid-practice-v2/);
 assert.match(read(src+'PyramidPracticeCoordinator.java'),/ExtraPracticeWire.Family.PYRAMID/);
 assert.doesNotMatch(activity,/SharedPreferences|firebase|GameCenter|URLSession/);
});
test('pyramid response and inputs are bounded and distinct from square geometry',()=>{
 const wire=read(src+'ExtraPracticeWire.java'),board=read(src+'ExtraPracticeBoard.java'),record=read(src+'ExtraPracticeRecord.java');
 assert.match(wire,/PYRAMID\("numberPyramid", 1, true\)/);
 assert.match(wire,/family == Family.PYRAMID && entries.length != 15/);
 assert.match(wire,/entry > family.maxEntry\(\)/);
 assert.match(board,/keys\(b,"rows","maximumValue","givens","sums","conflicts","solved"\)/);
 assert.match(board,/int\[\]\{top,top\+row\+1,top\+row\+2\}/);
 assert.match(board,/clueCount!=5/);assert.match(record,/entry > family.maxEntry\(\)/);
 assert.match(read('android/tools/NativeExtraPracticeSmoke.java'),/Independent base-digit proof produced one solution/);
});
