import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const native = name => read(`ios/PanchaTarka/${name}.swift`);
const ui = native('PanchaUI'), hub = native('PracticeHubView'), daily = native('DailyNativeViews');
const friend = native('FriendViews'), feel = native('PanchaFeel'), smoke = read('ios/PanchaTarkaUITests/NightlySmokeTests.swift');
const section = (source, from, to) => source.slice(source.indexOf(from), source.indexOf(to));

test('all hub headings and visible card rows share heritage geometry without changing native navigation', () => {
    assert.match(daily, /PanchaHubHeader\(landing: true\)/);
    assert.match(hub, /PanchaHubHeader\(title: title, subtitle: subtitle\)/);
    assert.match(hub, /HubHeading\(title: "Explore", subtitle: "Discover India’s puzzle traditions"\)/);
    assert.match(hub, /HubHeading\(title: "The collection", subtitle: subtitle\)/);
    assert.match(ui, /static let headingFont = Font\.system\(\.title2, design: \.serif\)/);
    assert.match(ui, /static let sectionHeadingFont = Font\.system\(\.headline, design: \.serif\)/);
    assert.match(hub, /Text\(trail\.name\)\s*\.font\(PanchaDesign\.sectionHeadingFont\)/);
    assert.match(hub, /NavigationLink\(value: family\) \{\s*PanchaCardRowLayout\(symbol: family\.symbol\)/);
    assert.match(daily, /NavigationLink\(value: board\.slot\) \{\s*PanchaCardRowLayout\(symbol: board\.slot\.family\.symbol\)/);
    assert.match(friend, /Button \{ open = true \} label: \{\s*PanchaCardRowLayout\(symbol: "person\.2\.fill"\)/);
    assert.match(ui, /shape\.strokeBorder\(palette\.line\)\.allowsHitTesting\(false\)\.accessibilityHidden\(true\)/);
    assert.match(native('DailyGardenViews'), /\.padding\(PanchaDesign\.cardInset\)\s*\.panchaCardSurface\(\)/);
    assert.match(native('PanchaPad'), /\.panchaCardSurface\(compact: true\)/);
    assert.match(ui, /struct PanchaSolvedCard[\s\S]*?\.panchaCardSurface\(\)/);
    assert.match(hub, /\.tabViewStyle\(\.sidebarAdaptable\)/);
    assert.match(daily, /DailyTodayBalancedContent\(balancesViewport: !showsPageDifficulty\)/);
    assert.match(daily, /if showsPageDifficulty \{\s*DailyDifficultyPicker\(model: model\)/);
});

test('native Settings, Friends and challenge setup share heritage surfaces but retain actual system controls and gating', () => {
    const listStyle = section(ui, 'private struct PanchaListTheme', 'private struct PanchaListRow');
    assert.match(listStyle, /\.scrollContentBackground\(\.hidden\)/);
    assert.match(listStyle, /\.background\(palette\.surface\.ignoresSafeArea\(\)\)/);
    assert.match(listStyle, /\.foregroundStyle\(palette\.ink\)\s*\.tint\(palette\.accent\)/);
    assert.match(ui, /content\.listRowBackground\(PanchaPalette\(scheme\)\.tint\)/);
    assert.match(feel, /Form \{[\s\S]*?Toggle\("Haptic feedback", isOn: \$haptics\)\.panchaListRow\(\)[\s\S]*?Toggle\("Sound effects", isOn: \$sound\)\.panchaListRow\(\)[\s\S]*?\.panchaListTheme\(\)/);
    assert.match(friend, /List \{[\s\S]*?if !center\.isSignedIn[\s\S]*?else if center\.isRestricted[\s\S]*?\.panchaListTheme\(\)/);
    assert.match(friend, /ChallengeRow\(item: item, name: center\.opponentName\(item\), verified: verified\) \{ attempt = \.match\(item\) \}\s*\.panchaListRow\(\)\s*\.swipeActions/);
    const setup = section(friend, 'struct ChallengeSetup:', 'struct FriendRunScreen:');
    assert.match(setup, /Form \{[\s\S]*?Picker\("Puzzle", selection: \$family\)[\s\S]*?Picker\("Level", selection: \$difficulty\)[\s\S]*?Button\("Choose this puzzle"\) \{ start\(family, difficulty\) \}\.panchaListRow\(\)[\s\S]*?\.panchaListTheme\(\)/);
    assert.match(friend, /disabled: false, allowsCheck: false, perform: perform/);
    assert.doesNotMatch(friend, /PanchaHintTool\(/);
});

test('every existing native rules sheet resolves through one heritage layout with its actual family-specific copy', () => {
    const expected = ['PanchaTarkaApp','HuntPracticeView','KnightPracticeView','LoopPracticeView','RelayPracticeView','MillPracticeView','MeruPracticeView','PracticeShell','DailyNativeViews','FriendViews'];
    for (const file of expected) {
        assert.equal((native(file).match(/PanchaRulesSheet\(/g) ?? []).length, 1, file);
        assert.doesNotMatch(native(file), /\.navigationTitle\("How to play"\)/, file);
    }
    const ruleSites = readdirSync(new URL('../ios/PanchaTarka', import.meta.url)).filter(name => name.endsWith('.swift'))
        .filter(name => read('ios/PanchaTarka/' + name).includes('.navigationTitle("How to play")'));
    assert.deepEqual(ruleSites, ['PanchaUI.swift']);
    const rules = section(ui, 'struct PanchaRulesSheet:', 'struct PanchaPuzzleHeader');
    assert.match(rules, /PracticePage \{[\s\S]*?Text\(title \?\? family\.name\)\.font\(PanchaDesign\.headingFont\)/);
    assert.match(rules, /Text\(family\.regionalName\)\.font\(\.headline\)\.foregroundStyle\(palette\.gold\)/);
    assert.match(rules, /ForEach\(paragraphs, id: \\.self\) \{ paragraph in\s*Text\(paragraph\)\.font\(\.body\)/);
    assert.match(rules, /ToolbarItem\(placement: \.confirmationAction\) \{ Button\("Done", action: done\) \}/);
    assert.match(native('PanchaTarkaApp'), /PanchaRulesSheet\(family: entry, paragraphs: \[rulesText\]\) \{ showRules = false \}/);
    assert.match(native('PracticeShell'), /PanchaRulesSheet\(family: family, paragraphs: howToPlay\)/);
    assert.match(daily, /PanchaRulesSheet\(family: slot\.family, paragraphs: \[slot\.family\.boardRules\]\)/);
    assert.match(friend, /PanchaRulesSheet\(family: family, paragraphs: \[family\.boardRules\]\)/);
    assert.match(native('KnightPracticeView'), /Rudraṭa’s ninth-century work on poetics/);
    assert.match(native('HuntPracticeView'), /The defender will refute a poor move when possible/);
    assert.match(native('MeruPracticeView'), /It is not a historical puzzle/);
});

test('actual light/dark heritage text and control colors have adequate contrast on both shared backgrounds', () => {
    // Read the existing RGB tokens, not independent approximations. Only text,
    // accent and selection colors are required here, not decorative card lines.
    const token = key => {
        const match = hub.match(new RegExp(`var ${key}: Color \\{ dark \\? Color\\(red: ([\\d.]+), green: ([\\d.]+), blue: ([\\d.]+)\\) : Color\\(red: ([\\d.]+), green: ([\\d.]+), blue: ([\\d.]+)\\)`));
        assert.ok(match, key);
        return [match.slice(1,4).map(Number), match.slice(4,7).map(Number)];
    };
    const luminance = rgb => rgb.map(v => v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4)
        .reduce((sum, value, i) => sum + [0.2126, 0.7152, 0.0722][i] * value, 0);
    const ratio = (a,b) => (Math.max(luminance(a),luminance(b)) + .05) / (Math.min(luminance(a),luminance(b)) + .05);
    assert.match(hub, /var muted: Color \{ ink\.opacity\(0\.80\) \}/);
    for (let i = 0; i < 2; i++) {
        const ink = token('ink')[i], accent = token('accent')[i], gold = token('gold')[i];
        for (const backdrop of [token('surface')[i], token('tint')[i]]) {
            const muted = ink.map((v,j) => .80*v + .20*backdrop[j]);
            for (const foreground of [ink, muted, accent, gold]) {
                assert.ok(ratio(foreground, backdrop) >= 4.5, `text contrast ${ratio(foreground, backdrop)}`);
            }
        }
    }
});

test('existing native validation uses genuine visible gear, Friends entry, rules and board rather than hidden state', () => {
    assert.match(smoke, /friends\.isHittable/);
    assert.match(smoke, /ruleTitle\.allElementsBoundByIndex\.contains\(where: \\.isHittable\)/);
    assert.match(smoke, /regionalTitle\.allElementsBoundByIndex\.contains\(where: \\.isHittable\)/);
    assert.match(smoke, /ruleCopy\.allElementsBoundByIndex\.contains\(where: \\.isHittable\)/);
    assert.match(smoke, /XCTAssertEqual\(rootGearY, todayGearY, accuracy: 24/);
    assert.match(smoke, /XCTAssertGreaterThanOrEqual\(gear\.frame\.width, 44\)/);
    assert.match(smoke, /XCTAssertGreaterThanOrEqual\(gear\.frame\.height, 44\)/);
    assert.match(smoke, /tap\(app\.buttons\["Done"\], in: app\)[\s\S]*?let total = app\.staticTexts\["Sum = 15"\]/);
});
