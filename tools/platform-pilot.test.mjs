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

test('both native pilots expose first-encounter rules and a confirmed same-board restart by the title', () => {
    for (const p of ['ios/PlatformPilot/PanchaPlatformApp.swift','ios/PlatformPilot/PanchaWatchPilotApp.swift']) {
        const ui=read(p);
        assert.match(ui,/Button\("How to play"/);
        assert.match(ui,/Button\("Restart"/);
        assert.match(ui,/\.sheet\(isPresented: \$showRules\)/);
        assert.match(ui,/!UserDefaults\.standard\.bool\(forKey: practice\.rulesSeenKey\)/);
        assert.match(ui,/\.onAppear \{ UserDefaults\.standard\.set\(true, forKey: practice\.rulesSeenKey\) \}/);
        assert.match(ui,/\.alert\("Restart this puzzle\?", isPresented: \$confirmRestart\)/);
        assert.match(ui,/Button\("Restart", role: .destructive\) \{ restart\(\) \}/);
        assert.match(ui,/guard !pending, practice\.restart\(\) else \{ return \}/);
        assert.match(ui,/checkReport = nil\n        persist\(\)/);
    }
    const model=read('ios/PanchaTarka/PortableSquarePractice.swift');
    assert.match(model,/updated\.restart\(\)/);
    assert.match(model,/var rulesSeenKey: String \{ saveKey \+ "/);
});
test('both pilot entrypoints fence detached work and reset retained-view loading on disappearance',()=>{
    for(const p of ['ios/PlatformPilot/PanchaPlatformApp.swift','ios/PlatformPilot/PanchaWatchPilotApp.swift']){
        const ui=read(p);
        assert.match(ui,/PortablePracticeLoading\(\)/);
        assert.match(ui,/\.onDisappear \{\s*generationTask\?\.cancel\(\)\s*generationTask = nil\s*loading\.abandonPending\(\)/);
        assert.match(ui,/guard loading\.beginOpen\(\) else \{ return \}/);
        assert.match(ui,/guard loading\.finish\(ticket\) else \{ return \}/);
        assert.match(ui,/guard !Task\.isCancelled else \{ loading\.cancel\(ticket\); return \}/);
        assert.match(ui,/withTaskCancellationHandler/);
    }
    const model=read('ios/PanchaTarka/PortableSquarePractice.swift');
    assert.match(model,/mutating func abandonPending\(\) \{\s*guard pending else \{ return \}\s*ticket = nil\s*opened = false/);
});


test('board and controls use actual viewport aspect before width-fit can choose horizontal layout',()=>{
    const ui=read('ios/PlatformPilot/PanchaPlatformApp.swift');
    const model=read('ios/PanchaTarka/PortableSquarePractice.swift');
    assert.match(ui,/GeometryReader \{ viewport in scrollContent\(viewport: viewport.size\) \}/);
    assert.match(ui,/private func scrollContent\(viewport: CGSize\) -> some View \{\s*ScrollView/);
    assert.match(ui,/if PortablePracticeLayout\.allowsSideBySide\(in: viewport, accessibilityText: dynamicTypeSize.isAccessibilitySize\) \{\s*ViewThatFits\(in: \.horizontal\) \{\s*HStack\(alignment: \.top, spacing: 32\) \{ board\(game\); playControls\(game\) \}\s*VStack\(spacing: 18\) \{ board\(game\); playControls\(game\) \}\s*\}\s*\} else \{\s*VStack\(spacing: 18\) \{ board\(game\); playControls\(game\) \}/);
    assert.match(model,/viewport.width >= 700 && viewport.width > viewport.height/);
});


test('both pilot Check actions are above the board and require an explicit removal choice',()=>{
    for(const p of ['ios/PlatformPilot/PanchaPlatformApp.swift','ios/PlatformPilot/PanchaWatchPilotApp.swift']){
        const ui=read(p);
        const checkTop=ui.indexOf(p.includes('Watch')?'Button("Check", systemImage:':'                    check\n');
        assert.ok(checkTop>=0&&checkTop<ui.indexOf('Text("Sum ='));
        assert.match(ui,/\.alert\("Check puzzle", isPresented: \$showCheck, presenting: checkReport\)/);
        assert.match(ui,/Button\("Remove wrong entries", role: \.destructive\) \{ removeWrongEntries\(report\) \}/);
        assert.match(ui,/Button\("Keep entries", role: \.cancel\) \{\}/);
        assert.match(ui,/Text\(report.summary\)/);
        assert.match(ui,/guard !pending, practice\.removeWrongEntries\(report\) else \{ return \}\s*checkReport = nil\s*persist\(\)/);
        assert.doesNotMatch(ui,/checking\.toggle|Hide checks|game\.conflicts\./);
    }
    const model=read('ios/PanchaTarka/PortableSquarePractice.swift');
    assert.match(model,/report == checkReport, report.wrongCount > 0/);
    assert.match(model,/removing them adds 0 seconds/);
    const square=read('ios/PanchaTarka/SquarePractice.swift');
    assert.match(square,/givens\[\$0\] == nil && entries\[\$0\] != nil/);
});
test('home cards use two columns at width 700 with accessible single-column fallback',()=>{
    const ui=read('ios/PlatformPilot/PanchaPlatformApp.swift'), model=read('ios/PanchaTarka/PortableSquarePractice.swift');
    assert.match(ui,/LazyVGrid\(columns: Array\(repeating: GridItem/);
    assert.match(ui,/homeColumns\(width: viewport.size.width,\s*accessibilityText: dynamicTypeSize.isAccessibilitySize\)/);
    assert.match(model,/width >= 700 \? 2 : 1/);
});
test('all four native pilot targets now share the real full catalogue, input transport and accessible controls',()=>{
 const spec=read('ios/platform-pilot.yml'),ui=read('ios/PlatformPilot/PortableCatalogueView.swift'),model=read('ios/PanchaTarka/PortableCataloguePractice.swift');
 assert.equal((spec.match(/path: PlatformPilot\/PortableCatalogueView\.swift/g)||[]).length,2);
 assert.equal((spec.match(/path: PanchaTarka\/PortableCataloguePractice\.swift/g)||[]).length,2);
 for(const path of ['ios/PlatformPilot/PanchaPlatformApp.swift','ios/PlatformPilot/PanchaWatchPilotApp.swift']){
   const root=read(path);assert.match(root,/PortableCatalogueHome\(legacy:/);
 }
 assert.match(ui,/ForEach\(PracticeFamily\.available\)/);
 assert.match(ui,/ForEach\(family\.portableBands,id:/);
 assert.match(model,/PracticeCapabilities\.snapshot\(\)/);
 assert.match(model,/Self\.cataloguePublicBands\[self\]/);
 assert.match(model,/PracticeWire\.execute/);assert.match(model,/PracticeWireV2\.execute/);
 assert.match(model,/panchatarka\.portable\.full\./);
 assert.match(model,/let \(_,view\)=Self\.response/);
 assert.match(ui,/Task\.detached\(priority:\.userInitiated,operation:operation\)/);
 assert.match(ui,/guard !Task\.isCancelled,requestID==id/);
 assert.match(ui,/UserDefaults\.standard\.set\(data,forKey:next\.saveKey\)/);
 for(const kind of ['numeric','square','pyramid','loop','hunt','leap','tiger','mill','relay','seed','maze']) assert.match(ui,new RegExp('case \\.'+kind+'\\('));
 assert.match(ui,/\.digitalCrownRotation/);assert.match(ui,/Button\(band\.rawValue\.capitalized\)\{request\(band\)\}/)
});
