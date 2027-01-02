import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import test from 'node:test';
const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const hub = read('ios/PanchaTarka/PracticeHubView.swift');
const daily = read('ios/PanchaTarka/DailyNativeViews.swift');
const feel = read('ios/PanchaTarka/PanchaFeel.swift');
const ui = read('ios/PanchaTarka/PanchaUI.swift');
const smoke = read('ios/PanchaTarkaUITests/NightlySmokeTests.swift');

test('Settings is a single typed destination from root headings without a new tab or bottom rows', () => {
  const internal = hub.slice(0, hub.indexOf('/// The public product'));
  const publicHub = hub.slice(hub.indexOf('struct PublicPracticeHubView:'), hub.indexOf('private struct PracticeDestination'));
  const heading = hub.slice(hub.indexOf('private struct HubHeading'), hub.indexOf('private struct TodayPracticeView'));
  const today = daily.slice(daily.indexOf('@MainActor struct DailyTodayView:'), daily.indexOf('@MainActor struct DailyBoardScreen:'));
  assert.match(feel, /enum PanchaSettingsRoute: Hashable \{ case settings \}/);
  assert.match(feel, /NavigationLink\(value: PanchaSettingsRoute\.settings\)/);
  assert.match(feel, /Label\("Settings", systemImage: "gearshape"\)/);
  assert.match(feel, /frame\(width: 44, height: 44\)/);
  assert.match(feel, /\.glassEffect\(\.regular\.interactive\(\), in: \.circle\)/);
  assert.match(internal, /\.navigationDestination\(for: PanchaSettingsRoute\.self\) \{ _ in\s*PanchaSettingsView\(\)\s*\.toolbar\(\.visible, for: \.navigationBar\)\s*\.toolbar\(\.hidden, for: \.tabBar\)/);
  assert.match(publicHub, /if admitted \{[\s\S]*?\.navigationDestination\(for: PanchaSettingsRoute\.self\) \{ _ in\s*PanchaSettingsView\(\)\s*\.toolbar\(\.visible, for: \.navigationBar\)/);
  assert.match(today, /PanchaHubHeader\(landing: true\)/);
  assert.match(heading, /PanchaHubHeader\(title: title, subtitle: subtitle\)/);
  const shared = ui.slice(ui.indexOf('struct PanchaHubHeader:'), ui.indexOf('struct PanchaRulesSheet:'));
  assert.match(shared, /HStack\(alignment: \.top, spacing: 8\) \{\s*PanchaBrandTitle\(compact: true\)\s*\.environment\(\\\.panchaLaunchLanding, landing \|\| inheritedLanding\)\s*\.frame\(maxWidth: \.infinity\)\s*PanchaSettingsGear\(\)/);
  assert.equal((shared.match(/PanchaSettingsGear\(\)/g) ?? []).length, 1);
  assert.match(shared, /if let title, let subtitle \{/);
  assert.doesNotMatch(hub + daily + feel, /PanchaSettingsRow|case today, explore, collection, settings/);
  assert.doesNotMatch(feel, /presentationDetents/);
  assert.match(internal, /enabled: usesDailyDifficultyAccessory && tab == \.today && path\.isEmpty/);
  assert.match(today, /PanchaRemoveAdsRow\(\)/);
  assert.match(hub, /FriendsEntryRow\(\)[\s\S]*?PanchaRemoveAdsRow\(\)/);
});

test('the actual shared sound and haptic preference keys keep their existing defaults and behavior', () => {
  assert.match(feel, /static let hapticsKey = "panchatarka\.settings\.haptics\.v1"/);
  assert.match(feel, /static let soundKey = "panchatarka\.settings\.sound\.v1"/);
  assert.match(feel, /FeelPlayer\(isHapticsOn: \{ isOn\(hapticsKey\) \}, isSoundOn: \{ isOn\(soundKey\) \}\)/);
  assert.match(feel, /@AppStorage\(PanchaFeel\.hapticsKey\) private var haptics = true/);
  assert.match(feel, /@AppStorage\(PanchaFeel\.soundKey\) private var sound = true/);
  assert.match(feel, /Form \{\s*Section\("Feedback"\) \{\s*Toggle\("Haptic feedback", isOn: \$haptics\)\.panchaListRow\(\)\s*Toggle\("Sound effects", isOn: \$sound\)\.panchaListRow\(\)/);
  assert.match(feel, /\.navigationTitle\("Settings"\)/);
  assert.doesNotMatch(feel.slice(feel.indexOf('struct PanchaSettingsView')), /NavigationStack|\.sheet|GameKit|StoreKit|URLSession/);
});

test('native Nightly verifies visible root navigation, real switch changes, relaunch and restoration', () => {
  const settings = smoke.slice(smoke.indexOf('func testSettingsFromEveryRootAndPreferencesPersist'), smoke.indexOf('private func prefix'));
  assert.match(settings, /app\.switches\["Haptic feedback"\]/);
  assert.match(settings, /app\.switches\["Sound effects"\]/);
  assert.match(settings, /tap\(haptics, in: app\)\s*tap\(sound, in: app\)/);
  assert.match(settings, /for \(tab, title\) in \[\("Explore", "Discover India’s puzzle traditions"\), \("Collection", "The collection"\)\]/);
  assert.match(settings, /app\.terminate\(\)\s*app\.launch\(\)[\s\S]*?XCTAssertEqual\(haptics\.value as\? String, changedHaptics\)[\s\S]*?XCTAssertEqual\(sound\.value as\? String, initialSound\)/);
  assert.match(settings, /filter\(\\\.isHittable\)\.count == 1/);
  assert.match(settings, /XCTAssertLessThan\(gear\.frame\.midY, app\.frame\.midY/);
  assert.match(settings, /tap\(app\.navigationBars\["Settings"\]\.buttons\.firstMatch, in: app\)/);
  assert.doesNotMatch(settings, /launchArguments|launchEnvironment|UserDefaults|coordinate\(/);
});
