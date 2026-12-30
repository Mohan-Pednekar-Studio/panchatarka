import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import test from 'node:test';
const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');

test('existing TestFlight entry point remains internal; only opt-in local Public configuration selects public UI', () => {
  const spec = read('ios/project.yml');
  const app = read('ios/PanchaTarka/PanchaTarkaApp.swift');
  const hub = read('ios/PanchaTarka/PracticeHubView.swift');
  const internal = read('.github/workflows/testflight.yml');
  assert.match(spec, /configs:\n  Debug: debug\n  Release: release\n  Public: release/);
  assert.match(spec, /- path: \.\.\/config\/release-profiles\.json\n        buildPhase: resources/);
  assert.match(spec, /      configs:\n        Public:\n          SWIFT_ACTIVE_COMPILATION_CONDITIONS: "\$\(inherited\) PANCHATARKA_PUBLIC"/);
  assert.equal(spec.match(/PANCHATARKA_PUBLIC/g)?.length, 1);
  assert.match(spec, /schemes:\n  PanchaTarka:\n    build:\n      targets:\n        PanchaTarka: all\n    run:\n      config: Debug\n    archive:\n      config: Release/);
  assert.match(spec, /  PanchaTarka Public:\n    build:\n      targets:\n        PanchaTarka: all\n    run:\n      config: Public\n    archive:\n      config: Public/);
  assert.match(internal, /scheme: PanchaTarka\n/);
  assert.match(internal, /internal-only: true/);
  assert.doesNotMatch(internal,/PanchaTarka Public|PANCHATARKA_PUBLIC/);
  assert.match(app, /#if PANCHATARKA_PUBLIC[\s\S]*?PublicPracticeHubView\(\)\n#else\n            PracticeHubView\(\)\n#endif/);
  const publicHub = hub.split('struct PublicPracticeHubView: View {')[1].split('private struct PracticeDestination: View {')[0];
  assert.match(publicHub,/NativePublicProfile\.isAdmitted\(bundle: \.main\)/);
  assert.match(publicHub,/if admitted \{\s*CollectionPracticeView\(\)/);
  assert.match(publicHub,/\.navigationDestination\(for: PracticeFamily\.self/);
  assert.doesNotMatch(publicHub,/DailyHubModel|DailyBoardScreen|LocalDailySlot|TabView|UserDefaults|URLSession/);
  assert.match(hub,/PracticeHubView: View[\s\S]*?@StateObject private var dailyModel = DailyHubModel\(\)/);
});

test('public and internal product contracts are explicit and deployment stays disabled', () => {
  const r = JSON.parse(read('config/release-profiles.json'));
  const product = JSON.parse(read('config/product.json'));
  assert.equal(r.public.daily, false);
  assert.equal(r.internalDev.daily, true);
  assert.equal(product.release.publicDistribution, false);
  assert.equal(product.crossPromotion.enabled, false);
  assert.ok(Object.entries(r.public).every(([k,v]) => ['soloPractice','localSaves'].includes(k) ? v === true : v === false));
  assert.doesNotMatch(read('android/app/src/main/AndroidManifest.xml'), /uses-permission|provider/);
});
