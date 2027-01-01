import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const src='android/app/src/main/java/com/mohanpednekar/panchatarka/';
test('three normal visible capture routes share one non-exported engine-backed board',()=>{
 const main=read(src+'MainActivity.java'),manifest=read('android/app/src/main/AndroidManifest.xml');
 const activity=read(src+'LeapPracticeActivity.java');
 for(const family of ['pretwa','dashGuti','terhuchu'])assert.ok(main.includes('"'+family+'"'));
 assert.match(manifest,/android:name="\.LeapPracticeActivity" android:exported="false"/);
 assert.match(main,/new android\.content\.Intent\(this,LeapPracticeActivity\.class\)/);
 assert.match(activity,/p\.segments\(\)/);assert.match(activity,/p\.rings\(\)/);assert.match(activity,/p\.points\(\)/);
 assert.match(activity,/MotionEvent.ACTION_UP/);assert.match(activity,/visible.canPlay\(from,to\)/);
 assert.match(activity,/Legal destinations/);assert.match(activity,/Choose another stone/);
 assert.match(activity,/ExtraPracticeAtomicFile.openPrivate\(getNoBackupFilesDir\(\),family,wire\)/);
 assert.doesNotMatch(activity,/SharedPreferences|firebase|GameCenter|URLSession/);
});
test('typed capture input retains bounded moves and existing durable verification',()=>{
 const wire=read(src+'ExtraPracticeWire.java'),record=read(src+'ExtraPracticeRecord.java'),session=read(src+'ExtraPracticeSession.java');
 const store=read(src+'ExtraPracticeStore.java'),coordinator=read(src+'LeapPracticeCoordinator.java');
 assert.match(wire,/moves.length>27/);assert.match(wire,/family.pointCount\(\)/);assert.match(wire,/moveJSON\(moves\)/);
 assert.match(record,/family.wire\+"-capture-practice-v2"/);assert.match(record,/family.leap\(\)\?"moves":"inputs"/);
 assert.match(session,/root.requireSamePuzzle\(accepted\)/);assert.match(session,/board.leap.allows\(move\)/);
 assert.match(coordinator,/store.commitProgress\(expected,candidate\)/);
 assert.match(store,/Arrays.equals\(expected.bytes,readBounded\(\)\)/);
});
