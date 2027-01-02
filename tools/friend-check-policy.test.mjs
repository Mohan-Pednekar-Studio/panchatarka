import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const read = name => readFileSync(new URL('../ios/PanchaTarka/' + name, import.meta.url), 'utf8');
const friend = read('FriendViews.swift');
const renderer = read('DailyBoardRenderers.swift');
const solo = read('DailyNativeViews.swift');
const board = friend.slice(friend.indexOf('private func board(_ run: FriendRun)'), friend.indexOf('private func finished('));
const numbers = renderer.slice(renderer.indexOf('private struct DailyNumbers'), renderer.indexOf('private struct DailyHuntBoard'));

test('real timed friend board explicitly withholds Check; solo defaults to normal tools', () => {
  assert.match(friend, /fullScreenCover\(item: \$attempt\) \{ FriendRunScreen\(attempt: \$0\) \}/);
  assert.match(friend, /One attempt, no hints/);
  assert.match(board, /DailyBoardRenderer\(state: run\.state,[\s\S]*?disabled: false, allowsCheck: false, perform: perform\)/);
  assert.match(board, /PanchaTool\(title: "Undo"/);
  assert.match(renderer, /var allowsCheck: Bool = true/);
  assert.match(solo, /DailyBoardRenderer\(/);
  assert.doesNotMatch(solo, /allowsCheck: false/);
});

test('all shared numeric family routes forward Check permission to actual visual and accessibility feedback', () => {
  for (const kind of ['magic', 'pandiagonal', 'knight']) {
    assert.match(renderer, new RegExp('kind: \\.' + kind + ',[\\s\\S]*?allowsCheck: allowsCheck, perform: perform\\)'));
  }
  assert.equal((renderer.match(/conflicts: allowsCheck \? x\.conflicts : \[\]/g) ?? []).length, 3);
  assert.match(numbers, /if allowsCheck \{\s*ToolbarItem\(placement: \.topBarTrailing\) \{\s*PanchaToolbarCheck\(isOn: checking\)/);
  assert.equal((numbers.match(/PanchaToolbarCheck\(/g) ?? []).length, 1);
  assert.doesNotMatch(numbers, /PanchaHeaderTool\(symbol: "checkmark.circle", label: "Check"/);
  assert.match(numbers, /if allowsCheck && checking \{\s*Text\(conflicts\.isEmpty/);
  assert.match(numbers, /let marked = allowsCheck && checking && conflicts\.contains\(i\)/);
  assert.match(numbers, /if marked \{ Image\(systemName: "exclamationmark.circle.fill"/);
  assert.match(numbers, /accessibilityHint\(given \? "Given" : marked \? "Rule conflict"/);
  assert.match(numbers, /PanchaTool\(title: "Notes"/);
  assert.match(numbers, /PanchaTool\(title: "Erase"/);
});
