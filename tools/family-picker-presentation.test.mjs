import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const hub = readFileSync(new URL('../ios/PanchaTarka/PracticeHubView.swift', import.meta.url), 'utf8');
const ui = readFileSync(new URL('../ios/PanchaTarka/PanchaUI.swift', import.meta.url), 'utf8');
const section = (start, end) => hub.slice(hub.indexOf(start), hub.indexOf(end));
const explore = section('private struct ExplorePracticeView:', 'private struct CollectionPracticeView:');
const collection = section('private struct CollectionPracticeView:', 'private struct FamilySearchField:');
const row = section('private struct FamilyRow:', 'struct BanyanLeaf:');

test('public collection and existing Explore trails share a visible family row with all three names', () => {
    assert.match(hub, /if admitted \{\s*CollectionPracticeView\(\)/);
    assert.match(collection, /ForEach\(matches\) \{ family in\s*FamilyRow\(family: family\)/);
    assert.match(explore, /ForEach\(trails\)/);
    assert.match(explore, /ForEach\(trail\.families\.filter \{ matches\.contains\(\$0\) \}\) \{ family in\s*FamilyRow\(family: family\)/);
    assert.doesNotMatch(explore, /compact: true|trail\.families\[0\]/);
    const names = row.slice(row.indexOf('private var names:'), row.indexOf('private var chevron:'));
    assert.match(names, /Text\(family\.name\)\.font\(\.headline\)/);
    assert.match(names, /Text\(family\.description\)\.font\(\.subheadline\)/);
    assert.match(names, /Text\(family\.regionalName\)\.font\(\.subheadline\)/);
    assert.doesNotMatch(names, /if |lineLimit|minimumScaleFactor/);
    assert.match(row, /accessibilityLabel\(family\.name \+ ", " \+ family\.description \+ ", " \+ family\.regionalName\)/);
});

test('accessibility rows give names full width with the same typed link and icon', () => {
    assert.equal((row.match(/NavigationLink\(value: family\)/g) ?? []).length, 1);
    assert.match(row, /PanchaCardRowLayout\(symbol: family\.symbol\) \{ names \} accessory: \{ chevron \}/);
    const shared = ui.slice(ui.indexOf('struct PanchaCardRowLayout'), ui.indexOf('struct PanchaHubHeader:'));
    assert.match(shared, /if typeSize\.isAccessibilitySize \{[\s\S]*?VStack\(alignment: \.leading, spacing: 8\) \{\s*HStack \{ PanchaCardIcon\(symbol: symbol\); Spacer\(minLength: 8\); accessory\(\) \}\s*names\(\)/);
    assert.match(shared, /else \{\s*HStack\(spacing: 10\) \{\s*PanchaCardIcon\(symbol: symbol\)\s*names\(\)\s*accessory\(\)/);
    assert.match(shared, /frame\(maxWidth: \.infinity, minHeight: 44, alignment: \.leading\)/);
    assert.match(shared, /contentShape\(Rectangle\(\)\)/);
    const icon = ui.slice(ui.indexOf('struct PanchaCardIcon:'), ui.indexOf('struct PanchaCardRowLayout'));
    assert.match(icon, /Image\(systemName: symbol\)/);
    assert.match(icon, /frame\(minWidth: 44, minHeight: 44\)/);
    assert.match(icon, /accessibilityHidden\(true\)/);
    assert.match(row, /fixedSize\(horizontal: false, vertical: true\)/);
    assert.match(row, /layoutPriority\(1\)/);
    assert.equal((row.match(/\.accessibilityHidden\(true\)/g) ?? []).length, 1); // the shared icon supplies its own hidden trait
});
