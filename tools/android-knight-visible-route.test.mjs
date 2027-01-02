import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const read=name=>readFileSync(new URL('../'+name,import.meta.url),'utf8');
const prefix='android/app/src/main/java/com/mohanpednekar/panchatarka/';
const manifest=read('android/app/src/main/AndroidManifest.xml'),main=read(prefix+'MainActivity.java'),knight=read(prefix+'KnightPracticeActivity.java');
test('Knight is a normal internal route, retaining Bhadra and all V1 menus',()=>{
  assert.match(main,/content\.addView\(magic\);\s*Button knight = button\("Turagapada · तुरगपद · Knight’s Tour", this::openKnight\);\s*knight\.setAllCaps\(false\);\s*content\.addView\(knight\);/);
  assert.match(main,/private void openKnight\(\) \{\s*startActivity\(new android\.content\.Intent\(this, KnightPracticeActivity\.class\)\);\s*\}/);
  assert.match(manifest,/<activity android:name="\.KnightPracticeActivity" android:exported="false" \/>/);
  assert.doesNotMatch(manifest,/uses-permission|<provider|android:allowBackup="true"/);
});
test('Knight controls use the verified own-family coordinator and accepted state with visible recovery',()=>{
  assert.match(knight,/new KnightPracticeCoordinator\(wire,ExtraPracticeAtomicFile\.openPrivate\(\s*getNoBackupFilesDir\(\),ExtraPracticeWire\.Family\.KNIGHT,wire\)\)/);
  for(const band of ['beginner','easy','medium','hard']) assert.match(knight,new RegExp('propose\\("'+band+'"\\)'));
  assert.match(knight,/visible\.needsReplacementConfirmation\(\)/);
  assert.match(knight,/coordinator\.startNew\(difficulty,seed,confirmed\)/);
  assert.match(knight,/coordinator\.edit\(cell,value\)/);
  assert.match(knight,/coordinator::undo/);
  assert.match(knight,/coordinator::reload/);
  assert.match(knight,/visible\.canEdit\(selected\)/);
  assert.match(knight,/visible\.canUndo\(\)/);
  assert.match(knight,/isDestroyed\(\)\|\|isFinishing\(\)/);
  assert.match(knight,/session\.board\.conflicts\(\)/);
  assert.match(knight,/session\.board\.solved\(\)/);
  assert.doesNotMatch(knight,/getIntent\(\)|SharedPreferences|URL|provider|startActivity\(/);
});
test('compact Knight surface uses scrollable fixed-width touch cells and visible selection context',()=>{
  assert.match(knight,/new HorizontalScrollView\(this\)/);
  assert.match(knight,/boardScroll\.addView\(board/);
  assert.match(knight,/p\.width=fixedWidth\?dp\(52\):0;p\.height=GridLayout\.LayoutParams\.WRAP_CONTENT;/);
  assert.match(knight,/b\.setMinHeight\(dp\(56\)\)/);
  assert.match(knight,/keypad\.setColumnCount\(4\)/);
  assert.match(knight,/addGridButton\(board,cells\[i\],i,size,true\)/);
  assert.match(knight,/addGridButton\(keypad,numbers\[i\],i,4,false\)/);
  assert.match(knight,/Selected: row /);
  assert.match(knight,/locked clue/);
  assert.match(knight,/already on board/);
});
