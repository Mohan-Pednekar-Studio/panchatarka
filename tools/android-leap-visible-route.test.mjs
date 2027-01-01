import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const src='android/app/src/main/java/com/mohanpednekar/panchatarka/';
test('four normal visible capture routes share one non-exported engine-backed board',()=>{
 const main=read(src+'MainActivity.java'),manifest=read('android/app/src/main/AndroidManifest.xml');
 const activity=read(src+'LeapPracticeActivity.java');
 for(const family of ['pretwa','dashGuti','terhuchu','tigerTrap'])assert.ok(main.includes('"'+family+'"'));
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
 assert.match(wire,/moves.length>family.historyLimit\(band\)/);assert.match(wire,/family.pointCount\(\)/);assert.match(wire,/moveJSON\(moves\)/);
 assert.match(record,/family.wire\+"-capture-practice-v2"/);assert.match(record,/family.typedMoves\(\)\?"moves":"inputs"/);
 assert.match(session,/root.requireSamePuzzle\(accepted\)/);assert.match(session,/board.leap.allows\(move\)/);
 assert.match(coordinator,/store.commitProgress\(expected,candidate\)/);
 assert.match(store,/Arrays.equals\(expected.bytes,readBounded\(\)\)/);
});

test('numbered canvas and visible board guide expose per-point spatial location, occupancy and drawn connections',()=>{
 const activity=read(src+'LeapPracticeActivity.java'),guide=read(src+'LeapBoardGuide.java');
 assert.match(activity,/canvas\.drawText\(Integer\.toString\(i\+1\)/);
 assert.match(activity,/Show board guide/);
 assert.match(activity,/guide\.describe\(point\)/);
 assert.match(activity,/description\.setImportantForAccessibility\(View\.IMPORTANT_FOR_ACCESSIBILITY_YES\)/);
 assert.match(activity,/button\(guide\.pointAndOccupant\(point\),\(\)->tap\(current\)\)/);
 assert.match(activity,/ACCESSIBILITY_LIVE_REGION_POLITE/);
 assert.match(activity,/TYPE_WINDOW_CONTENT_CHANGED/);
 assert.match(guide,/board\.player\(\)/);assert.match(guide,/board\.defender\(\)/);
 assert.match(guide,/p\.segments\(\)/);assert.match(guide,/p\.rings\(\)/);
 assert.doesNotMatch(guide,/\.hint\(|\.solution\(|\.play\(/);
 const smoke=read('android/tools/NativeLeapPracticeSmoke.java');
 assert.match(smoke,/verifyGuide\(initial.session.board\)/);
 assert.match(smoke,/verifyGuide\(changed.session.board\)/);
 assert.match(smoke,/verifyGuide\(coordinator.snapshot\(\).session.board\)/);
});
