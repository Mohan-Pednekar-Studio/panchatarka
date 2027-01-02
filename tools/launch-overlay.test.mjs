import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const read=name=>readFileSync(new URL('../'+name,import.meta.url),'utf8');
const app=read('ios/PanchaTarka/PanchaTarkaApp.swift'),hub=read('ios/PanchaTarka/PracticeHubView.swift'),daily=read('ios/PanchaTarka/DailyNativeViews.swift'),view=read('ios/PanchaTarka/PanchaLaunchView.swift'),timing=read('ios/PanchaTarka/PanchaLaunchTiming.swift'),icon=read('docs/app-icon.svg');
test('launch observes the real existing internal initial terminal load, while public still creates no daily model',()=>{
    assert.match(app,/#if PANCHATARKA_PUBLIC[\s\S]*?PublicPracticeHubView\(\)\n#else\n            PracticeHubView\(\)\n#endif/);
    const internal=hub.slice(0,hub.indexOf('struct PublicPracticeHubView:'));
    const publicHub=hub.slice(hub.indexOf('struct PublicPracticeHubView:'),hub.indexOf('private struct PracticeDestination:'));
    assert.match(internal,/@StateObject private var dailyModel = DailyHubModel\(\)/);
    assert.match(internal,/PanchaLaunchContainer\(ready: dailyModel\.initialRefreshFinished\) \{ hub \}/);
    assert.match(internal,/DailyTodayView\(model: dailyModel/);
    assert.match(publicHub,/PanchaLaunchContainer\(ready: true\) \{ hub \}/);
    assert.doesNotMatch(publicHub,/DailyHubModel|dailyModel|LocalDailySlot/);
    assert.match(daily,/@Published private\(set\) var initialRefreshFinished = false/);
    const refresh=daily.slice(daily.indexOf('func refresh() async'),daily.indexOf('var secondsUntilRollover'));
    assert.match(refresh,/guard !Task\.isCancelled, refreshID == id, band == requested else \{ return \}\s*try publish\(presentation\)\s*if case \.ready = phase \{ initialRefreshFinished = true \}/);
    assert.match(refresh,/guard !Task\.isCancelled, refreshID == id, band == requested else \{ return \}\s*phase = \.unavailable\(Self\.message\(error\)\)\s*initialRefreshFinished = true/);
    assert.equal((daily.match(/initialRefreshFinished = true/g)??[]).length,2);
});
test('single mounted home remains blocked during overlay, timing and accessibility are independent of gameplay',()=>{
    assert.match(view,/ZStack \{\s*content\s*\.environment\(\\.panchaLaunchDestination, overlayVisible \? destination : nil\)\s*\.environment\(\\.panchaLaunchTitleHidden, overlayVisible\)\s*\.environment\(\\.panchaLaunchTreeHidden, overlayVisible && !treeArriving\)\s*\.disabled\(overlayVisible\)\s*\.allowsHitTesting\(!overlayVisible\)\s*\.accessibilityHidden\(overlayVisible\)\s*if overlayVisible/);
    assert.match(view,/if startedAt == nil \{ startedAt = ContinuousClock\.now \}/);
    assert.match(view,/if value \{ readyLatched = true \}/);
    assert.match(view,/while !PanchaLaunchTiming\.shouldHandoff/);
    assert.match(view,/guard !Task\.isCancelled else \{ return \}/);
    assert.match(view,/if reduceMotion \|\| !destination\.isMeasured \{\s*overlayVisible = false\s*return/);
    assert.match(view,/!destination\.isMeasured && elapsed < PanchaLaunchTiming\.maximumDuration/);
    assert.match(view,/handoffStartedAt = ContinuousClock\.now/);
    assert.match(view,/remaining \+ 0\.032/);
    assert.doesNotMatch(view,/homeTitleY|titleCenterX|titleCenterY/);
    assert.match(view,/\.accessibilityLabel\(waiting \? "PanchaTarka, पंचतर्क\. Preparing daily puzzles\."/);
    assert.doesNotMatch(view,/UserDefaults|URLSession|DailyHubModel|StoreKit|GameKit|ProgressView|\.percentage/);
    assert.match(timing,/let waiting = t >= introDuration && !ready && t < maximumDuration/);
    assert.match(timing,/elapsed >= intro && \(ready \|\| elapsed >= limit\)/);
});
test('animated banyan reuses exact icon geometry and two original wordmark assets; light/dark static launch colours agree',()=>{
    assert.match(icon,/M512 750V448 Q512 356 512 240 M512 508 Q435 380 340 310 M512 508 Q589 380 684 310/);
    assert.match(view,/path\.move\(to: p\(512,750\)\); path\.addLine\(to: p\(512,448\)\)/);
    assert.match(view,/path\.addQuadCurve\(to: p\(512,240\), control: p\(512,356\)\)/);
    assert.match(view,/\(512,240,48\),\(340,310,43\),\(684,310,43\),\(250,418,39\),\(774,418,39\)/);
    assert.match(view,/revealedWordmark\("BrandWordmarkRoman", progress: drawing\.roman, frame: roman\)/);
    assert.match(view,/revealedWordmark\("BrandWordmarkDevanagari", progress: drawing\.devanagari, frame: devanagari\)/);
    assert.match(timing,/let wide = width >= 560 && width > height \* 1\.2/);
    assert.match(view,/Color\("LaunchBackground"\)/);
    const asset=JSON.parse(read('ios/PanchaTarka/Assets.xcassets/LaunchBackground.colorset/Contents.json'));
    assert.deepEqual(asset.colors.map(x=>x.color.components),[
        {alpha:'1.000',blue:'0.890',green:'0.950',red:'0.980'},
        {alpha:'1.000',blue:'0.100',green:'0.120',red:'0.060'},
    ]);
});

test('both independently measured title images stay visible during the sweep and only the real landing title is concealed',()=>{
    const title = app.slice(app.indexOf('struct PanchaBrandTitle:'));
    assert.equal((title.match(/onGeometryChange\(for: CGRect\.self\)/g)??[]).length,2);
    assert.match(title,/destination\?\.roman = frame/);
    assert.match(title,/destination\?\.devanagari = frame/);
    assert.equal((title.match(/\.opacity\(launchDestination && launchTitleHidden \? 0 : 1\)/g)??[]).length,2);
    assert.match(view,/@Entry var panchaLaunchLanding = false/);
    const shared = read('ios/PanchaTarka/PanchaUI.swift');
    assert.match(daily,/PanchaHubHeader\(landing: true\)/);
    assert.match(shared,/var landing = false/);
    assert.match(shared,/@Environment\(\\.panchaLaunchLanding\) private var inheritedLanding/);
    assert.match(shared,/PanchaBrandTitle\(compact: true\)\s*\.environment\(\\.panchaLaunchLanding, landing \|\| inheritedLanding\)/);
    assert.match(hub,/PanchaHubHeader\(title: title, subtitle: subtitle\)/);
    assert.match(hub,/CollectionPracticeView\(\)\s*\.environment\(\\.panchaLaunchLanding, true\)/);
    assert.match(hub,/PanchaBrandTitle\(\)\.environment\(\\.panchaLaunchLanding, true\)/);
    assert.match(view,/target\.offsetBy\(dx: -origin\.x, dy: -origin\.y\)/);
    assert.match(view,/let roman = moving\(source\.roman, target: romanTarget, origin: origin\)/);
    assert.match(view,/let devanagari = moving\(source\.devanagari, target: devanagariTarget, origin: origin\)/);
    const words = view.slice(view.indexOf('private func revealedWordmark'),view.indexOf('/// Original banyan geometry'));
    assert.doesNotMatch(words,/\.opacity\(/);
    assert.match(words,/\.position\(x: frame\.midX, y: frame\.midY\)/);
});

test('Today tree has measured landing and retains actual playable controls throughout handoff',()=>{
    const today=daily.slice(daily.indexOf('@MainActor struct DailyTodayView:'),daily.indexOf('@MainActor struct DailyBoardScreen:'));
    assert.match(today,/PracticePage\(verticalPadding: 4, adapts: true, measuresViewport: !showsPageDifficulty\)/);
    assert.match(today,/if showsPageDifficulty \{\s*DailyDifficultyPicker\(model: model\)/);
    assert.match(today,/banyan\(presentation\)\.frame\(minWidth: 280\)[\s\S]*?dailyList\(presentation\)[\s\S]*?DailyGardenCard\(/);
    assert.match(today,/if typeSize\.isAccessibilitySize \{\s*dailyList\(presentation\)/);
    assert.match(today,/BanyanArtwork\(palette: palette\)\s*\.onGeometryChange\(for: CGRect\.self\) \{ \$0\.frame\(in: \.global\) \} action: \{ frame in\s*if PanchaLaunchLayout\.isValid\(frame\) \{ launchDestination\?\.tree = frame \}/);
    assert.match(today,/\.opacity\(launchHidden \? 0 : 1\)/);
    assert.match(today,/NavigationLink\(value: board\.slot\)/);
    assert.match(view,/let hasTree = PanchaLaunchLayout\.isValid\(treeTarget\)/);
    assert.match(view,/let tree = moving\(source\.emblem, target: treeTarget, origin: origin\)/);
    assert.match(view,/BanyanArtwork\(palette: PanchaPalette\(scheme\)\)\s*\.opacity\(progress\)/);
    assert.match(view,/\.frame\(width: tree\.width, height: tree\.height\)\s*\.position\(x: tree\.midX, y: tree\.midY\)/);
    assert.match(view,/withAnimation\(\.linear\(duration: PanchaLaunchTiming\.handoffDuration \* 0\.28\)\) \{\s*treeArriving = true/);
    assert.match(view,/\.opacity\(1 - PanchaLaunchTiming\.fraction\(progress, from: 0\.80, duration: 0\.20\)\)/);
});
