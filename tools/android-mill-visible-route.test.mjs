import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=name=>readFileSync(new URL('../'+name,import.meta.url),'utf8');
const prefix='android/app/src/main/java/com/mohanpednekar/panchatarka/';
const manifest=read('android/app/src/main/AndroidManifest.xml'),main=read(prefix+'MainActivity.java'),mill=read(prefix+'MillPracticeActivity.java'),geometry=read(prefix+'MillBoardGeometry.java');
test('Navakankari is a visible ordinary internal route, retaining all six earlier families',()=>{
  assert.match(main,/content\.addView\(relay\);\s*Button mill = button\("Navakankari · ಸಾಲು ಮನೆ ಆಟ · Nine Men’s Morris placement tactics", this::openMill\);\s*mill\.setAllCaps\(false\);\s*content\.addView\(mill\);/);
  assert.match(main,/private void openMill\(\) \{\s*startActivity\(new android\.content\.Intent\(this, MillPracticeActivity\.class\)\);\s*\}/);
  assert.match(manifest,/<activity android:name="\.MillPracticeActivity" android:exported="false" \/>/);
  assert.doesNotMatch(manifest,/uses-permission|<provider|android:allowBackup="true"/);
});
test('Mill board uses the existing own-family coordinator and committed engine lines/outcome',()=>{
  assert.match(mill,/new TacticalPracticeCoordinator\(ExtraPracticeWire\.Family\.MILL,wire,\s*ExtraPracticeAtomicFile\.openPrivate\(getNoBackupFilesDir\(\),ExtraPracticeWire\.Family\.MILL,wire\)\)/);
  assert.match(mill,/visible\.canPlay\(point\)/);
  assert.match(mill,/coordinator\.play\(point\)/);assert.match(mill,/coordinator::undo/);assert.match(mill,/coordinator::reload/);
  assert.match(mill,/visible\.needsReplacementConfirmation\(\)/);
  assert.match(mill,/coordinator\.startNew\(band,seed,confirmed\)/);
  assert.match(mill,/board\.lines\(\)/);assert.match(mill,/board\.completed\(\)/);
  assert.match(mill,/board\.player\(\)/);assert.match(mill,/board\.defender\(\)/);assert.match(mill,/board\.remaining/);
  assert.match(mill,/board\.solved\(\)/);assert.match(mill,/isDestroyed\(\)\|\|isFinishing\(\)/);
  assert.doesNotMatch(mill,/getIntent\(\)|SharedPreferences|URL|provider|startActivity\(/);
});
test('actual fixed non-overlapping point targets and normal alternative legal selection are wired',()=>{
  assert.match(geometry,/BOARD_DP=384,TARGET_DP=48,POINTS=24/);
  assert.match(mill,/new HorizontalScrollView\(this\)/);
  assert.match(mill,/holder\.setMinimumWidth\(boardSize\)/);
  assert.match(mill,/new FrameLayout\.LayoutParams\(targetSize,targetSize,Gravity\.TOP\|Gravity\.LEFT\)/);
  assert.match(mill,/board\.setLayoutDirection\(View\.LAYOUT_DIRECTION_LTR\)/);
  assert.match(mill,/points\[i\]=button\("·",\(\)->play\(point\)\)/);
  assert.match(mill,/MillBoardGeometry\.name\(i\)/);
  assert.match(mill,/button\("Select intersection",this::choosePoint\)/);
  assert.match(mill,/int\[\] legal=visible\.session\.board\.legal\(\)/);
  assert.match(mill,/setItems\(choices,\(dialog,index\)->play\(legal\[index\]\)\)/);
  assert.match(mill,/for\(int\[\] line:topology\) drawLine\(canvas,line\)/);
  assert.match(mill,/drawLine\(canvas,completed\)/);
});
