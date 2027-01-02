import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const read = name => readFileSync(new URL('../ios/PanchaTarka/' + name + '.swift', import.meta.url), 'utf8');

test('all local timed practices use a single principal clock and native trailing Hint, never below board', () => {
  for (const name of ['PanchaTarkaApp', 'HuntPracticeView', 'KnightPracticeView', 'LoopPracticeView', 'RelayPracticeView', 'MillPracticeView', 'MeruPracticeView', 'PracticeShell']) {
    const view = read(name);
    assert.equal((view.match(/PanchaClockBar\(clock: \$clock\)/g) ?? []).length, 1, name);
    assert.equal((view.match(/PanchaHintTool\(next:/g) ?? []).length, 1, name);
    assert.match(view, /ToolbarItem\(placement: \.principal\) \{\s*PanchaClockBar\(clock: \$clock\)/, name);
    assert.match(view, /ToolbarItemGroup\(placement: \.topBarTrailing\) \{[\s\S]*?if PanchaHintTool\.isAvailable \{\s*PanchaHintTool\(next:[\s\S]*?\.disabled\(/, name);
    assert.match(view, /PanchaTool\(title: "Undo"/, name);
    assert.match(view, /PanchaHeaderTool\(symbol: "questionmark", label: "How to play"\)/, name);
    assert.match(view, /PanchaRestartTool \{/);
  }
  for (const name of ['PanchaTarkaApp', 'KnightPracticeView']) {
    const view = read(name);
    assert.match(view, /ToolbarItemGroup\(placement: \.topBarTrailing\) \{[\s\S]*?PanchaToolbarCheck\(isOn: checking\)/);
    assert.doesNotMatch(view, /PanchaHeaderTool\(symbol: "checkmark.circle", label: "Check"/);
    assert.match(view, /if checking, clock\.paused \{ clock\.play\(at: Date\(\)\) \}/);
  }
});

test('daily help is native without changing its untimed status or introducing competitive hints', () => {
  const daily = read('DailyNativeViews').split('@MainActor struct DailyBoardScreen')[1];
  assert.match(daily, /ToolbarItem\(placement: \.topBarTrailing\) \{\s*PanchaHintTool\(next:/);
  assert.match(daily, /DailyBoardRenderer\(/);
  assert.doesNotMatch(daily, /allowsCheck: false/);
  assert.doesNotMatch(daily, /PanchaClockBar\(/);
  const numbers = read('DailyBoardRenderers');
  assert.match(numbers, /if allowsCheck \{\s*ToolbarItem\(placement: \.topBarTrailing\) \{\s*PanchaToolbarCheck\(isOn: checking\)/);
  assert.doesNotMatch(read('FriendViews'), /PanchaHintTool\(/);
  const hint = read('PanchaHintTool');
  assert.match(hint, /static var isAvailable: Bool \{ PanchaAds.enabled \}/);
  assert.match(hint, /Label\(title, systemImage: "lightbulb"\)/);
  assert.match(hint, /\.accessibilityLabel\(store.status == .owned \? "Hint"/);
});

test('search is immediately below the catalogue heading, before Friends', () => {
  const hub = read('PracticeHubView');
  assert.match(hub, /HubHeading\(title: "The collection", subtitle: subtitle\)\s*FamilySearchField\(query: \$query\)[^\n]*\s*FriendsEntryRow\(\)/);
  assert.match(hub, /HubHeading\(title: "Explore", subtitle: "Discover India’s puzzle traditions"\)\s*FamilySearchField\(query: \$query\)/);
});
