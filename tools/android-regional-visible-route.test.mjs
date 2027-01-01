import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const src='android/app/src/main/java/com/mohanpednekar/panchatarka/';
test('regional playable routes and verified input-only navigation',()=>{
 const main=read(src+'MainActivity.java'),manifest=read('android/app/src/main/AndroidManifest.xml');
 const capture=read(src+'LeapPracticeActivity.java'),regional=read(src+'RegionalPracticeActivity.java');
 for(const family of ['tigerTrap','seedCapture','ringMaze'])assert.ok(main.includes('"'+family+'"'));
 assert.match(manifest,/android:name="\.RegionalPracticeActivity" android:exported="false"/);
 assert.match(main,/new android\.content\.Intent\(this,RegionalPracticeActivity\.class\)/);
 assert.match(capture,/b\.pits\(\)\[i\]/);assert.match(read(src+'LeapBoardGuide.java'),/board\.pits\(\)\[point\]/);assert.match(capture,/family\.supports\("medium"\)/);
 assert.match(regional,/b\.lines\(\)/);assert.match(regional,/Show maze guide: 61 cells/);assert.match(regional,/cellName\(passages\[cell\]\[i\]\)/);assert.match(regional,/b\.legal\(\)/);
 assert.match(regional,/visible\.canPlay\(point\)/);assert.match(regional,/MotionEvent.ACTION_UP/);
 assert.match(regional,/ExtraPracticeAtomicFile.openPrivate\(getNoBackupFilesDir\(\),family,wire\)/);
 assert.doesNotMatch(regional,/SharedPreferences|firebase|GameCenter|http:/);
});
test('maze remembers the path, keeps entrance separate, and backtracking replays a shortened trail',()=>{
 const wire=read(src+'ExtraPracticeWire.java'),record=read(src+'ExtraPracticeRecord.java'),session=read(src+'ExtraPracticeSession.java');
 assert.match(wire,/this==RING_MAZE\?60:leap\(\)\?27:maxTurns\(band\)/);
 assert.match(wire,/if\(this==RING_MAZE\)return "beginner"\.equals\(band\)/);
 assert.match(wire,/input==0\|\|!seen.add\(input\)/);
 assert.match(record,/family.requireInputs\(band,inputs\)/);
 assert.match(session,/path\[path.length-2\]==point\)return replaceInputs\(Arrays.copyOf\(inputs,inputs.length-1\)\)/);
 assert.match(session,/root.requireSamePuzzle\(accepted\)/);
});
