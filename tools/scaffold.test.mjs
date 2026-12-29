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
