import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const src = readFileSync(new URL('../ios/PanchaTarka/PanchaUI.swift', import.meta.url), 'utf8');
const section = (from, to) => src.slice(src.indexOf(from), src.indexOf(to));
const header = section('struct PanchaPuzzleHeader', 'struct PanchaHeaderTool');
const button = section('struct PanchaHeaderTool', 'struct PanchaTool');
const tool = section('struct PanchaTool', 'struct PanchaDifficultyBadge');
const difficulty = section('struct PanchaDifficultyBar', 'struct PanchaSolvedCard');

test('header only uses single row when complete names and actual tools fit', () => {
    assert.match(header, /if typeSize\.isAccessibilitySize \{\s*stacked\s*\} else \{/);
    assert.match(header, /ViewThatFits\(in: \.horizontal\) \{\s*HStack\(alignment: \.top, spacing: 8\) \{\s*names\.fixedSize\(horizontal: true, vertical: false\)[\s\S]*?toolRow\s*\}\s*stacked/);
    assert.match(header, /private var stacked: some View \{\s*VStack\(alignment: \.leading, spacing: 8\) \{\s*names\s*\.fixedSize\(horizontal: false, vertical: true\)\s*toolRow/);
    assert.match(header, /Text\(title \?\? family\.name\)/);
    assert.match(header, /Text\(family\.regionalName\)/);
    assert.match(header, /Text\(subtitle \?\? family\.description\)/);
    assert.match(header, /HStack\(spacing: 0\) \{ tools \}/);
    assert.match(button, /frame\(width: 44, height: 44\)/);
    assert.match(button, /accessibilityLabel\(label\)/);
    assert.doesNotMatch(header, /lineLimit|minimumScaleFactor/);
});

test('difficulty controls preserve selection and original actions, use readable chips or explicit menu', () => {
    assert.match(difficulty, /if typeSize\.isAccessibilitySize \{\s*menu/);
    assert.match(difficulty, /else if compactOnly \{\s*menu/);
    assert.match(difficulty, /compactOnly: Bool = false/);
    assert.match(difficulty, /else if compactOnly \{\s*PanchaDifficultyBadge\(level: selected\)/);
    assert.match(difficulty, /ViewThatFits\(in: \.horizontal\) \{\s*chips\(meter: true\)\s*chips\(meter: false\)\s*menu/);
    assert.match(difficulty, /Text\(PanchaDifficultyBadge\.title\(level\)\)\s*\.fixedSize\(horizontal: true, vertical: false\)/);
    assert.match(difficulty, /frame\(minWidth: 44, maxWidth: \.infinity, minHeight: 44\)/);
    assert.equal((difficulty.match(/Button \{ choose\(level\) \}/g) ?? []).length, 2);
    assert.match(difficulty, /if level == selected \{\s*Label\(PanchaDifficultyBadge\.title\(level\), systemImage: "checkmark"\)/);
    const menu = difficulty.slice(difficulty.indexOf("private var menu:"));
    assert.match(menu, /\.accessibilityLabel\(PanchaDifficultyBadge\.title\(level\) \+ \(level == selected \? ", selected" : ""\)\)/);
    assert.match(difficulty, /Text\("Difficulty"\)/);
    assert.match(difficulty, /Image\(systemName: "chevron.down"\)/);
    assert.match(difficulty, /accessibilityLabel\("Difficulty: " \+ PanchaDifficultyBadge\.title\(selected\)\)/);
    assert.equal((difficulty.match(/\.disabled\(disabled\)/g) ?? []).length, 2);
});

test('board action keeps same action and full-height target with wrapping visible label', () => {
    assert.match(tool, /Button\(action: action\)/);
    assert.match(tool, /Image\(systemName: symbol\)\.font\(\.title3\)\.accessibilityHidden\(true\)/);
    assert.match(tool, /Text\(title\)\.font\(\.caption\.weight\(\.medium\)\)[\s\S]*?\.fixedSize\(horizontal: false, vertical: true\)/);
    assert.match(tool, /frame\(minWidth: 44, maxWidth: \.infinity, minHeight: 44\)/);
});
