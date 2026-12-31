import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
import test from 'node:test';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const src='android/app/src/main/java/com/mohanpednekar/panchatarka/';
test('native Android graph routes remain local and separate from existing square storage',()=>{
  const manifest=read('android/app/src/main/AndroidManifest.xml');
  const main=read(src+'MainActivity.java');
  const store=read(src+'GraphPracticeStore.java');
  const activity=read(src+'GraphPracticeActivity.java');
  assert.match(manifest,/android:name="\.GraphPracticeActivity" android:exported="false"/);
  assert.doesNotMatch(manifest,/uses-permission|provider/);
  assert.match(main,/openGraph\("loop"\)/); assert.match(main,/openGraph\("hunt"\)/);
  assert.match(main,/new PracticeStore\(getNoBackupFilesDir\(\)\)/);
  assert.match(store,/new AtomicFile\(new File\(directory, GraphPracticeRecord\.storageName\(family\)\)\)/);
  assert.match(store,/Objects\.equals\(expected, read\(\)\)/);
  assert.match(store,/getFD\(\)\.sync\(\)/);
  assert.match(store,/file\.finishWrite\(stream\);\s*if \(!next\.equals\(read\(\)\)\)/);
  assert.match(activity,/GraphPracticeSession candidate = previous\.candidate\(record\);\s*GraphPracticeStore\.Snapshot saved = commit\(expected, candidate\.record\);\s*if \(saved != null\) publish/);
  assert.match(activity,/GraphPracticeSession next = GraphPracticeSession.generate[\s\S]*?if \(saved != null\) publish/);
  assert.match(activity,/recovery\.requireReload\(\)/);
  assert.match(activity,/return to Sarvatobhadra/i);
  assert.match(activity,/புள்ளிக் கோலம்/); assert.match(activity,/ஆடு புலி ஆட்டம்/);
  assert.match(activity,/Connect every dot into one network without any cycles\. Each number tells you how many links touch that dot\./);
  assert.doesNotMatch(activity,/required closed pattern/);
  for(const word of ['Legal destinations','Select a tiger','Tap a link','Undo','Reload saved practice']) assert.ok(activity.includes(word));
  assert.doesNotMatch(activity+store, /SharedPreferences|File\([^\n]*sarvatobhadra|URLSession|firebase|GameCenter/i);
});

test('Android package proof naturally runs for Android application and host proof changes only',()=>{
  const proof=read('.github/workflows/android-consumer-proof.yml');
  const trigger=proof.slice(0,proof.indexOf('permissions:'));
  const paths=[...trigger.matchAll(/^      - '([^']+)'$/gm)].map(m=>m[1]);
  assert.deepEqual(paths,[
    '.github/workflows/android-consumer-proof.yml','android/app/src/main/**',
    'android/app/build.gradle.kts','android/build.gradle.kts','android/settings.gradle.kts',
    'android/tools/**','tools/android-graph-host.test.mjs','!android/**/*.md'
  ]);
  assert.match(trigger,/^  pull_request:$/m);
  assert.match(trigger,/^  workflow_dispatch:$/m);
  assert.doesNotMatch(trigger,/^  (push|schedule):/m);
  assert.match(proof,/runs-on: ubuntu-24.04/);
  assert.match(proof,/github.event.pull_request.head.repo.full_name == github.repository/);
  assert.match(proof,/test "\$\(git rev-parse HEAD\)" = "\$EXPECTED_SHA"/);
  assert.match(proof,/-PunsignedConsumerProof=true :app:assembleDebug/);
  assert.match(proof,/app-debug-unsigned\.apk/);
  assert.match(proof,/check-consumer-apk\.py/);
  assert.doesNotMatch(proof,/runs-on: macos|secrets: inherit|id-token: write|actions: write/);
  assert.equal((proof.match(/uses: actions\/upload-artifact@/g)||[]).length,1);
  assert.match(proof,/if: github.event_name == 'workflow_dispatch' && inputs.encrypted-device-apk\n        uses: actions\/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02/);
  assert.match(proof,/path: \$\{\{ runner.temp \}\}\/panchatarka-device-test.cms\n          retention-days: 1/);
  assert.match(proof,/encrypted-device-apk:[\s\S]*?type: boolean\n        default: false/);
  assert.equal((proof.match(/if: github.event_name == 'workflow_dispatch' && inputs.encrypted-device-apk/g)||[]).length,3);
});
