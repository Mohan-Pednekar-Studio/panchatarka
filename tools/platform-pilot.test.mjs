import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
const read = p => readFileSync(new URL('../'+p,import.meta.url),'utf8');
test('platform pilot reuses canonical engine and identity, without signing or release-path mutation', () => {
    const spec = read('ios/platform-pilot.yml');
    const main = read('ios/project.yml');
    const product = JSON.parse(read('config/product.json'));
    assert.ok(spec.includes('revision: '+product.engine.revision));
    assert.ok(spec.includes('PRODUCT_BUNDLE_IDENTIFIER: '+product.bundleIdentifier));
    for (const [name,platform] of [['Mac','macOS'],['TV','tvOS'],['Vision','visionOS']]) {
        assert.match(spec,new RegExp('PanchaTarka'+name+':\\n    templates: \\[localPractice\\]\\n    platform: '+platform));
        assert.ok(spec.includes(platform+': "26.0"'));
    }
    assert.match(spec,/product: PuzzleMechanics/);
    assert.match(spec,/platform: watchOS/);
    assert.match(spec,/WKCompanionAppBundleIdentifier: com\.mohanpednekar\.panchatarka/);
    assert.doesNotMatch(spec,/GoogleMobileAds|GameCenter|CloudKit|StoreKit|\.entitlements/);
    assert.doesNotMatch(main,/PlatformPilot|PanchaTarkaMac|PanchaTarkaTV|PanchaTarkaVision/);
    assert.doesNotMatch(read('.github/workflows/testflight.yml'),/platform-pilot|PanchaTarkaMac|PanchaTarkaTV|PanchaTarkaVision/);
    assert.deepEqual(product.platforms,['ios','android']);
});
test('the native pilot exposes real moves through standard accessible buttons', () => {
    const ui=read('ios/PlatformPilot/PanchaPlatformApp.swift');
    const model=read('ios/PanchaTarka/PortableSquarePractice.swift');
    assert.match(ui,/ForEach\(SquareFamily\.allCases\)/);
    assert.match(ui,/SquarePractice\.generate\(/);
    assert.match(ui,/practice\.select\(i\)/);
    assert.match(ui,/Button\(String\(value\)\) \{ commit\(value\) \}/);
    assert.match(ui,/Button\("Undo"\)/);
    assert.match(ui,/Button\("Clear"\)/);
    assert.match(ui,/\.accessibilityLabel\(spoken/);
    assert.match(ui,/UserDefaults\.standard\.set\(data, forKey: practice\.saveKey\)/);
    assert.match(model,/panchatarka\.platform-practice\.v1\./);
    assert.match(model,/SquarePractice\.restore\(family: family, data: saved\)/);
    assert.doesNotMatch(ui+model,/\.solution|import UIKit|import AppKit|import GameKit|import StoreKit/);
});

test('wrist pilot does not claim phone progression and uses accessible local controls', () => {
    const watch=read('ios/PlatformPilot/PanchaWatchPilotApp.swift');
    assert.match(watch,/scope: \.watch/);
    assert.match(watch,/\.digitalCrownRotation/);
    assert.match(watch,/practice\.select\(i\)/);
    assert.match(watch,/practice\.enter\(value\)/);
    assert.match(watch,/\.beginner/);
    assert.match(watch,/accessibilityLabel\("Undo"\)/);
    assert.doesNotMatch(watch,/\.solution|GameKit|StoreKit|WatchConnectivity/);
});
