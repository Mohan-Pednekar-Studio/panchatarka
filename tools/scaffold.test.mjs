import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import test from 'node:test';
const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const product = JSON.parse(read('config/product.json'));
test('Worldwide India-focused product has its own namespaces', () => {
  assert.equal(product.id, 'panchatarka');
  assert.equal(product.availability, 'worldwide');
  assert.equal(product.dailyPuzzleCount, 5);
  assert.equal(product.saveNamespace, product.id);
  assert.deepEqual(product.platforms, ['ios', 'android']);
  assert.match(read('ios/project.yml'), new RegExp(product.bundleIdentifier.replaceAll('.', '\\.')));
  assert.match(read('android/app/build.gradle.kts'), new RegExp(product.bundleIdentifier.replaceAll('.', '\\.')));
});
test('Unreleased shell has no live dependencies or promotion', () => {
  assert.equal(product.engine.revision, null);
  assert.equal(product.engine.status, 'awaiting-neutral-engine');
  assert.ok(Object.values(product.release).every(value => value === false));
  assert.equal(product.crossPromotion.enabled, false);
  assert.equal(product.crossPromotion.optInNavigation, true);
  assert.equal(product.crossPromotion.sisterProduct, 'pentastellar');
  assert.doesNotMatch(read('android/app/src/main/AndroidManifest.xml'), /uses-permission|provider/);
});
test('first signed shell has an opaque full-size icon',()=>{
  const icon=readFileSync(new URL('../ios/PanchaTarka/Assets.xcassets/AppIcon.appiconset/AppIcon.png',import.meta.url));
  assert.equal(icon.subarray(0,8).toString('hex'),'89504e470d0a1a0a');
  assert.equal(icon.readUInt32BE(16),1024);
  assert.equal(icon.readUInt32BE(20),1024);
  assert.equal(icon[25],2);
  assert.match(read('ios/project.yml'), /ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon/);
});
test('first internal archive is only centrally admitted, exact, latest-green and non-public',()=>{
  const source=read('.github/workflows/testflight.yml');
  assert.match(source,/on:\s+workflow_dispatch:/);
  assert.doesNotMatch(source,/^  (?:push|schedule|pull_request):/m);
  for(const fence of ['mohanpednekar/panchatarka|Mohan-Pednekar-Studio/panchatarka','test "$GITHUB_REPOSITORY_ID" = \'1516889559\'','test "$INTERNAL_ONLY" = true','node tools/check-admitted-scaffold.mjs','final-dev-recheck: true','internal-only: true','pinned-sha: ${{ inputs.expected_sha }}','central-queue-id: ${{ inputs.queue_id }}','admitted-attempt: ${{ needs.admission.outputs.attempt }}'])assert.ok(source.includes(fence),fence);
  assert.doesNotMatch(source,/nightly-group:|submit-for-review|external-testing/);
  assert.match(source,/ios-testflight\.yml@[0-9a-f]{40}/,'Require exact shared workflow before marking this source ready');
});

test('internal iOS preview is honest and allows large-text overflow', () => {
  const source = read('ios/PanchaTarka/PanchaTarkaApp.swift');
  assert.ok(source.includes('Development preview. Puzzles are not available yet.'));
  assert.ok(source.includes('ViewThatFits(in: .vertical)'));
  assert.match(source, /ScrollView\s*\{\s*PreviewContent\(\)/);
  assert.ok(source.includes('.accessibilityAddTraits(.isHeader)'));
  assert.doesNotMatch(source, /UIScreen\.main|\.lineLimit\(1\)|\.minimumScaleFactor\(/);
});
