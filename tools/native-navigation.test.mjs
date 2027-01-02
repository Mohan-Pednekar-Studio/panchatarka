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

test('Native tab labels use the existing heritage contours with original colour and reactive contrast fallback', () => {
  const names = ['Today', 'Explore', 'Collection'];
  assert.match(hub, /@Environment\(\\\.colorSchemeContrast\) private var contrast/);
  assert.match(hub, /if contrast == \.increased \{ return Image\(name\)\.renderingMode\(\.template\) \}/);
  assert.match(hub, /return Image\(name \+ \(selected \? "ColorSelected" : "Color"\)\)\.renderingMode\(\.original\)/);
  assert.deepEqual([...native.matchAll(/navIcon\("Nav(\w+)", selected: tab == \.(\w+)\)/g)].map(match => match.slice(1)), names.map(name => [name, name.toLowerCase()]));
  assert.deepEqual([...native.matchAll(/Text\("(Today|Explore|Collection)"\)/g)].map(match => match[1]), names);
  const palette = new Set(['#1A4236','#265E4A','#854F17','#E3EBD4','#FAF2E3','#AD5436','#FAF0D6','#F0BF66','#F2BF66','#1F3B30']);
  const geometry = svg => [...svg.matchAll(/<path d="([^"]+)"/g)].map(match => match[1]);
  const circles = svg => [...svg.matchAll(/<circle cx="([^"]+)" cy="([^"]+)" r="([^"]+)"/g)].map(match => match.slice(1));
  const detailPaths = {
    Today: ['M13 5.8 C11.4 8 11.5 10.2 12.5 12.2', 'M5.4 11.4 C7.1 13.1 9.2 14.9 11.7 16.1 M20.6 11.4 C18.9 13.1 16.8 14.9 14.3 16.1'],
    Explore: ['M4.6 7.2 L7.9 5.9 M11.2 5.7 L14.8 7 M18 7.1 L21.4 5.8', 'M4.6 18.7 L7.9 17.5 M11.2 17.4 L14.8 18.7 M18 18.7 L21.4 17.4'],
    Collection: ['M9.7 5.2 H17.2 M9.7 12.3 H17.2 M9.7 19.4 H17.2', 'M10.5 6.8 H14.8 M10.5 13.9 H14.8 M10.5 21 H14.8']
  };
  const glyphs = names.map(name => {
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
    const artwork = [];
    for (const selection of ['Color', 'ColorSelected']) {
      const colourPath = 'ios/PanchaTarka/Assets.xcassets/Nav' + name + selection + '.imageset/';
      const colourMeta = JSON.parse(read(colourPath + 'Contents.json'));
      assert.deepEqual(colourMeta.images, [
        { filename: 'Light.svg', idiom: 'universal' },
        { appearances: [{ appearance: 'luminosity', value: 'dark' }], filename: 'Dark.svg', idiom: 'universal' }
      ]);
      assert.equal(colourMeta.properties['template-rendering-intent'], 'original');
      assert.equal(colourMeta.properties['preserves-vector-representation'], true);
      for (const image of colourMeta.images) {
        const svg = read(colourPath + image.filename);
        assert.match(svg, /<svg[^>]+width="30" height="30" viewBox="0 0 26 26"/);
        assert.deepEqual(geometry(svg), [...geometry(glyph), ...detailPaths[name]]);
        if (selection === 'Color') assert.match(svg, /fill-opacity="0\.[0-9]+"/);
        assert.deepEqual(circles(svg), circles(glyph));
        assert.doesNotMatch(svg, /<image|<text|<script|linearGradient|radialGradient|href=/);
        const colours = new Set(svg.match(/#[0-9A-F]{6}/g));
        assert.ok(colours.size >= 2);
        assert.ok([...colours].every(colour => palette.has(colour)));
        artwork.push(svg);
      }
    }
    assert.equal(new Set(artwork).size, 4, name + ' light/dark and selected/unselected artwork must differ');
    return glyph;
  });
  assert.equal(new Set(glyphs).size, 3);
});

test('Native navigation retains existing typed boards and keeps the production-only collection separate', () => {
  assert.equal((hub.match(/DailyTodayView\(model: dailyModel, showCollection: \{ tab = \.collection \},\s*showsPageDifficulty: !usesDailyDifficultyAccessory\)/g) || []).length, 1);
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

test('Today difficulty has one shared selector in the native accessory or safe page fallback', () => {
  const daily = read('ios/PanchaTarka/DailyNativeViews.swift');
  const picker = daily.slice(daily.indexOf('@MainActor struct DailyDifficultyPicker'), daily.indexOf('@MainActor private struct DailyDifficultyAccessory'));
  const accessory = daily.slice(daily.indexOf('@MainActor private struct DailyDifficultyAccessory'), daily.indexOf('@MainActor struct DailyTodayView'));
  const today = daily.slice(daily.indexOf('@MainActor struct DailyTodayView'), daily.indexOf('@MainActor struct DailyBoardScreen'));
  assert.match(hub, /private var usesDailyDifficultyAccessory: Bool \{\s*if #available\(iOS 26\.1, \*\) \{\s*return UIDevice\.current\.userInterfaceIdiom == \.phone && !typeSize\.isAccessibilitySize\s*\}\s*return false/);
  assert.match(hub, /NavigationStack\(path: \$path\)/);
  assert.match(native, /enabled: usesDailyDifficultyAccessory && tab == \.today && path\.isEmpty/);
  assert.match(accessory, /if #available\(iOS 26\.1, \*\) \{\s*content\.tabViewBottomAccessory\(isEnabled: enabled\)/);
  assert.match(accessory, /\.tabViewBottomAccessoryPlacement/);
  assert.match(accessory, /DailyDifficultyPicker\(model: model, compactOnly: placement != \.expanded\)/);
  assert.match(picker, /PanchaDifficultyBar\(levels: DailyHubModel\.bands, selected: model\.band,\s*disabled: false, compactOnly: compactOnly\) \{ model\.selectBand\(\$0\) \}/);
  assert.match(today, /if showsPageDifficulty \{\s*DailyDifficultyPicker\(model: model\)/);
  assert.doesNotMatch(today, /PanchaDifficultyBar\(/);
  assert.match(daily, /static let bands: \[Difficulty\] = \[\.beginner, \.easy, \.medium\]/);
  assert.match(daily, /func selectBand\(_ next: Difficulty\) \{\s*guard Self\.bands\.contains\(next\), next != band else \{ return \}[\s\S]*?phase = \.loading\s*band = next/);
  assert.match(today, /\.task\(id: model\.band\) \{\s*let band = model\.band\s*await model\.refresh\(\)/);
});

test('Today balance measures a usable native scroll viewport and never forces extra scroll', () => {
  const daily = read('ios/PanchaTarka/DailyNativeViews.swift');
  const metrics = read('ios/PanchaTarka/PracticeGridMetrics.swift');
  const page = hub.slice(hub.indexOf('struct PracticePage<'), hub.indexOf('private struct HubHeading'));
  const today = daily.slice(daily.indexOf('@MainActor struct DailyTodayView'), daily.indexOf('@MainActor struct DailyBoardScreen'));
  const layout = daily.slice(daily.indexOf('private struct DailyTodayLayout:'), daily.indexOf('@MainActor struct DailyTodayView'));
  assert.match(page, /if measuresViewport \{[\s\S]*?GeometryReader \{ viewport in\s*scrollPage\(window: window, viewportHeight: viewport\.size\.height\)/);
  assert.match(page, /panchaViewportHeight, max\(0, viewportHeight - 2 \* verticalPadding\)/);
  assert.doesNotMatch(page, /safeAreaInsets|UIScreen\.main/);
  assert.match(today, /PracticePage\(verticalPadding: 4, adapts: true, measuresViewport: !showsPageDifficulty\)/);
  assert.match(today, /DailyTodayBalancedContent\(balancesViewport: !showsPageDifficulty\)/);
  assert.match(today, /PanchaSplit\(landscapeOnly: false, spacing: 8\)/);
  assert.match(layout, /balancesViewport && !window\.wide\s*\? AnyLayout\(DailyTodayLayout\(viewportHeight: viewportHeight\)\)\s*: AnyLayout\(VStackLayout\(alignment: \.leading, spacing: 8\)\)/);
  assert.match(layout, /subviews\[0\]\.place\(at: bounds\.origin, anchor: \.topLeading/);
  assert.match(layout, /subviews\[1\]\.place\(at: CGPoint\(x: bounds\.minX, y: bounds\.minY \+ CGFloat\(plan\.bodyOffset\)\)/);
  assert.match(metrics, /let natural = header \+ spacing \+ body\s*spare = max\(0, viewport - natural\)\s*height = natural \+ spare\s*bodyOffset = header \+ spacing \+ spare \/ 2/);
});
