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
 assert.match(capture,/b\.pits\(\)\[i\]/);assert.match(read(src+'LeapBoardGuide.java'),/board\.pits\(\)\[point\]/);assert.match(capture,/for\(String band:family\.bands\(\)\)/);
 assert.match(regional,/b\.lines\(\)/);assert.match(regional,/Show maze guide: 61 cells/);assert.match(regional,/cellName\(passages\[cell\]\[i\]\)/);assert.match(regional,/b\.legal\(\)/);
 assert.match(regional,/visible\.canPlay\(point\)/);assert.match(regional,/MotionEvent.ACTION_UP/);
 assert.match(regional,/ExtraPracticeAtomicFile.openPrivate\(getNoBackupFilesDir\(\),family,wire\)/);
 assert.doesNotMatch(regional,/SharedPreferences|firebase|GameCenter|http:/);
});
test('maze remembers the path, keeps entrance separate, and backtracking replays a shortened trail',()=>{
 const wire=read(src+'ExtraPracticeWire.java'),record=read(src+'ExtraPracticeRecord.java'),session=read(src+'ExtraPracticeSession.java');
 assert.match(wire,/this==RING_MAZE\?60:leap\(\)\?27:maxTurns\(band\)/);
 assert.match(read(src+'ProductPracticeBands.java'),/case "chakravyuha": return new String\[\]\{"beginner"\};/);
 assert.match(wire,/input==0\|\|!seen.add\(input\)/);
 assert.match(record,/family.requireInputs\(band,inputs\)/);
 assert.match(session,/path\[path.length-2\]==point\)return replaceInputs\(Arrays.copyOf\(inputs,inputs.length-1\)\)/);
 assert.match(session,/root.requireSamePuzzle\(accepted\)/);
});


test('regional rules appear on first encounter, remain visible and separate from confirmed restart',()=>{
 for(const file of ['LeapPracticeActivity.java','RegionalPracticeActivity.java']){
  const activity=read(src+file);assert.match(activity,/button\("How to play",\(\)->RegionalPracticeRuleDialog\.show\(this,family\)\)/);assert.match(activity,/RegionalPracticeRuleDialog\.firstEncounter\(this,family\)/);
  assert.match(activity,/button\("Restart",this::confirmRestart\)/);assert.match(activity,/setTitle\("Restart this puzzle\?"\)/);assert.match(activity,/setNegativeButton\("Keep playing",null\)\.setPositiveButton\("Restart"/);assert.match(activity,/coordinator\.restart\(true\)/);assert.match(activity,/Untimed local practice/);
 }
 const rules=read(src+'RegionalPracticeRules.java'),dialog=read(src+'RegionalPracticeRuleDialog.java'),session=read(src+'ExtraPracticeSession.java');
 assert.match(rules,/your pits 1 to 6, then opponent pits 1 to 6/);assert.match(rules,/one tiger automatically replies/);assert.match(rules,/regional-practice\.rules-seen\.v1\."\+family.wire/);
 assert.match(dialog,/!preferences\(activity\)\.getBoolean\(RegionalPracticeRules\.seenKey\(family\),false\)/);assert.match(dialog,/setOnShowListener/);
 assert.match(session,/root\.sameVisibleState\(reset.board\)/);assert.match(session,/replaceMoves\(new ExtraPracticeWire.Move\[0\]\):replaceInputs\(new int\[0\]\)/);
 for(const file of ['LeapPracticeCoordinator.java','TacticalPracticeCoordinator.java']){const c=read(src+file);assert.match(c,/!confirmed\|\|!RegionalPracticeRules\.supports\(family\)/);assert.match(c,/commit\(before.session.restartRegional\(\)\)/);}
});
