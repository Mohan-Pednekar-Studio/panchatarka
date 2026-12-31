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
    assert.match(view,/ZStack \{\s*content\s*\.disabled\(overlayVisible\)\s*\.allowsHitTesting\(!overlayVisible\)\s*\.accessibilityHidden\(overlayVisible\)\s*if overlayVisible/);
    assert.match(view,/if startedAt == nil \{ startedAt = ContinuousClock\.now \}/);
    assert.match(view,/if value \{ readyLatched = true \}/);
    assert.match(view,/while !PanchaLaunchTiming\.shouldHandoff/);
    assert.match(view,/guard !Task\.isCancelled else \{ return \}/);
    assert.match(view,/if reduceMotion \{\s*overlayVisible = false\s*return/);
    assert.match(view,/let homeTitleY: CGFloat = width >= 360 \? 39 : 59/);
    assert.match(view,/\.offset\(x: handingOff \? -titleCenterX : 0,\s*y: handingOff \? homeTitleY - titleCenterY : 0\)/);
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
    assert.match(view,/revealedWordmark\("BrandWordmarkRoman", progress: drawing\.roman\)/);
    assert.match(view,/revealedWordmark\("BrandWordmarkDevanagari", progress: drawing\.devanagari\)/);
    assert.match(view,/AnyLayout\(HStackLayout\(spacing: 24\)\).*AnyLayout\(VStackLayout\(spacing: 10\)\)/);
    assert.match(view,/Color\("LaunchBackground"\)/);
    const asset=JSON.parse(read('ios/PanchaTarka/Assets.xcassets/LaunchBackground.colorset/Contents.json'));
    assert.deepEqual(asset.colors.map(x=>x.color.components),[
        {alpha:'1.000',blue:'0.890',green:'0.950',red:'0.980'},
        {alpha:'1.000',blue:'0.100',green:'0.120',red:'0.060'},
    ]);
});
