import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import test from 'node:test';

const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const hub = read('ios/PanchaTarka/PracticeHubView.swift');
const native = hub.slice(hub.indexOf('@ViewBuilder private var nativeTabs:'), hub.indexOf('/// The public product'));

test('Today, Explore and Collection use one native platform tab structure for iOS/iPadOS 26+', () => {
  assert.match(hub, /private enum HubTab: Hashable \{ case today, explore, collection \}/);
  assert.match(hub, /@State private var tab: HubTab = \.today/);
  assert.deepEqual([...native.matchAll(/Tab\(value: HubTab\.(\w+)\)/g)].map(match => match[1]),
    ['today', 'explore', 'collection']);
  assert.match(native, /\.tabViewStyle\(\.sidebarAdaptable\)/);
  assert.equal((native.match(/TabView\(selection: \$tab\)/g) || []).length, 1);
  assert.doesNotMatch(native, /#available|\.tabItem\s*\{|\.tag\(HubTab\./);
  const project = read('ios/project.yml');
  assert.match(project, /deploymentTarget:\s*\n\s+iOS: "26\.0"/);
  assert.equal((project.match(/deploymentTarget:/g) || []).length, 1);
  assert.doesNotMatch(project, /IPHONEOS_DEPLOYMENT_TARGET|MinimumOSVersion/);
  assert.match(hub, /nativeTabs\s*\.tint\(PanchaPalette\(scheme\)\.accent\)/);
  assert.doesNotMatch(native, /safeAreaInset|GameNavigationStyle|CosmicTabBar|NavigationAccessory|\.overlay\(/);
});

test('The native labels have distinct single-color vector assets that the system can tint', () => {
  const names = ['Today', 'Explore', 'Collection'];
  assert.deepEqual([...native.matchAll(/Label\("(\w+)", image: "Nav\w+"\)/g)].map(match => match[1]), names);
  const glyphs = names.map(name => {
    assert.ok(native.includes('Label("' + name + '", image: "Nav' + name + '")'));
    const path = 'ios/PanchaTarka/Assets.xcassets/Nav' + name + '.imageset/';
    const contents = JSON.parse(read(path + 'Contents.json'));
    assert.deepEqual(contents.images, [{ filename: 'Glyph.svg', idiom: 'universal' }]);
    assert.equal(contents.properties['template-rendering-intent'], 'template');
    assert.equal(contents.properties['preserves-vector-representation'], true);
    const glyph = read(path + contents.images[0].filename);
    assert.match(glyph, /<svg[^>]+width="26" height="26" viewBox="0 0 26 26"/);
    assert.match(glyph, /stroke="#000000"/);
    assert.match(glyph, /<path d="M/);
    assert.doesNotMatch(glyph, /<image|<text|<script|linearGradient|radialGradient|href=/);
    return glyph;
  });
  assert.equal(new Set(glyphs).size, 3);
});

test('Native navigation retains existing typed boards and keeps the production-only collection separate', () => {
  assert.equal((hub.match(/DailyTodayView\(model: dailyModel, showCollection: \{ tab = \.collection \}\)/g) || []).length, 1);
  assert.match(hub, /\.navigationDestination\(for: LocalDailySlot\.self\) \{ slot in\s*DailyBoardScreen\(slot: slot, model: dailyModel\)/);
  assert.match(hub, /\.navigationDestination\(for: PracticeFamily\.self\) \{ family in\s*PracticeDestination\(family: family\)/);
  assert.equal((hub.slice(0, hub.indexOf('/// The public product')).match(/\.toolbar\(\.hidden, for: \.tabBar\)/g) || []).length, 2);
  const publicHub = hub.slice(hub.indexOf('@MainActor struct PublicPracticeHubView'), hub.indexOf('private struct PracticeDestination'));
  assert.match(publicHub, /if admitted \{\s*CollectionPracticeView\(\)/);
  assert.doesNotMatch(publicHub, /TabView|DailyHubModel|LocalDailySlot|League|Friends/);
  assert.match(read('ios/PanchaTarka/PanchaTarkaApp.swift'), /#if PANCHATARKA_PUBLIC[\s\S]*?PublicPracticeHubView\(\)\s*#else\s*PracticeHubView\(\)\s*#endif/);
});

test('The deployment minimum changes the app, not the independent portable practice package', () => {
  const packageManifest = read('Package.swift');
  assert.match(packageManifest, /platforms: \[\.iOS\(\.v17\)\]/);
  assert.match(packageManifest, /exclude: \[[^\]]*"PanchaTarkaApp\.swift"[^\]]*"PracticeHubView\.swift"/);
  const project = read('ios/project.yml');
  assert.match(project, /Debug: debug\s+Release: release\s+Public: release/);
  assert.match(project, /PanchaTarka:\s*\n\s+type: application\s*\n\s+platform: iOS/);
  assert.match(project, /TARGETED_DEVICE_FAMILY: "1,2"/);
  assert.match(read('.github/workflows/testflight.yml'), /runner: xcode-27\s*\n\s+min-sdk: '27'/);
});
