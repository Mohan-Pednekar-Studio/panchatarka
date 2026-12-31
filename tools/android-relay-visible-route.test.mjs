import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=name=>readFileSync(new URL('../'+name,import.meta.url),'utf8');
const prefix='android/app/src/main/java/com/mohanpednekar/panchatarka/';
const manifest=read('android/app/src/main/AndroidManifest.xml'),main=read(prefix+'MainActivity.java'),relay=read(prefix+'RelayPracticeActivity.java'),coordinator=read(prefix+'TacticalPracticeCoordinator.java');
test('Pallanguzhi normal route retains prior menu without exporting new Activity',()=>{
  assert.match(main,/content\.addView\(knight\);\s*Button relay = button\("Pallanguzhi · பல்லாங்குழி · Seed-sowing tactics", this::openRelay\);\s*relay\.setAllCaps\(false\);\s*content\.addView\(relay\);/);
  assert.match(main,/private void openRelay\(\) \{\s*startActivity\(new android\.content\.Intent\(this, RelayPracticeActivity\.class\)\);\s*\}/);
  assert.match(manifest,/<activity android:name="\.RelayPracticeActivity" android:exported="false" \/>/);
  assert.doesNotMatch(manifest,/MillPracticeActivity|uses-permission|<provider|android:allowBackup="true"/);
});
test('real legal relay pits and recovery controls use committed engine projection, not local rules',()=>{
  assert.match(relay,/new TacticalPracticeCoordinator\(ExtraPracticeWire\.Family\.RELAY,wire,\s*ExtraPracticeAtomicFile\.openPrivate\(getNoBackupFilesDir\(\),ExtraPracticeWire\.Family\.RELAY,wire\)\)/);
  for(const method of ['play\\(pit\\)','startNew\\(band,seed,confirmed\\)']) assert.match(relay,new RegExp('coordinator\\.'+method));
  assert.match(relay,/coordinator::undo/);assert.match(relay,/coordinator::reload/);
  assert.match(relay,/visible\.canPlay\(pit\)/);assert.match(relay,/visible\.canUndo\(\)/);
  assert.match(relay,/visible\.needsReplacementConfirmation\(\)/);
  assert.match(relay,/board\.collected\+" \/ "\+board\.target/);
  assert.match(relay,/board\.held\(\)/);assert.match(relay,/board\.remaining/);
  assert.match(relay,/visible\.session\.board\.solved\(\)/);
  assert.match(relay,/isDestroyed\(\)\|\|isFinishing\(\)/);
  assert.match(coordinator,/store\.commitProgress\(expected,candidate\)/);
  assert.match(coordinator,/committed=null;\s*adopt\(store\.commitProgress/);
  assert.doesNotMatch(relay,/getIntent\(\)|SharedPreferences|URL|provider|startActivity\(/);
});
test('two aligned seven-pit rows scroll together and alternative real legal choice aids accessibility',()=>{
  assert.match(relay,/boardScroll\.addView\(woodenBoard/);
  assert.match(relay,/woodenBoard\.addView\(opponentRow\)/);assert.match(relay,/woodenBoard\.addView\(playerRow\)/);
  assert.match(relay,/new LinearLayout\.LayoutParams\(dp\(56\),-2\)/);
  assert.match(relay,/int opponentIndex=13-i/);
  assert.match(relay,/playerPits\[i\]\.setText\("Pit "\+\(i\+1\)\+"\\n"\+pits\[i\]\+\(available\?"\\nSow":""\)\)/);
  assert.match(relay,/button\("Choose pit",this::choosePit\)/);
  assert.match(relay,/int\[\] legal=visible\.session\.board\.legal\(\)/);
  assert.match(relay,/setItems\(choices,\(dialog,index\)->play\(legal\[index\]\)\)/);
  assert.match(relay,/Opponent pit /);assert.match(relay,/Your pit /);
});
