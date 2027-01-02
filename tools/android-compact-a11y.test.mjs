import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (name) => readFileSync(new URL('../' + name, import.meta.url), 'utf8');
const src = 'android/app/src/main/java/com/mohanpednekar/panchatarka/';

test('Sarvatobhadra avoids color-only conflict cues, alpha contrast loss and unlabeled keypad controls', () => {
  const main = read(src + 'MainActivity.java');
  assert.match(main, /numbers\[i\]\.setContentDescription\("Enter " \+ value\);/);
  assert.match(main, /b\.setAllCaps\(false\);/);
  assert.match(main, /cells\[i\]\.setText\(\(chosen \? "\[" \+ number \+ "\]" : number\) \+ \(conflicts\[i\] \? " !" : ""\) \+ \(given \? "\\nClue" : ""\)\);/);
  assert.doesNotMatch(main, /setAlpha\(\s*selected\s*==\s*i\s*\?\s*\.65f/);
  assert.match(main, /params\.height = GridLayout\.LayoutParams\.WRAP_CONTENT;/);
  assert.match(main, /params\.rowSpec = GridLayout\.spec\(GridLayout\.UNDEFINED, 1, GridLayout\.FILL\);/);
  assert.match(main, /button\.setMinHeight\(dp\(52\)\);/);
});

test('compact multi-line Android cells grow vertically under dynamic text scaling', () => {
  const magic = read(src + 'MagicPracticeActivity.java');
  const knight = read(src + 'KnightPracticeActivity.java');
  const pyramid = read(src + 'PyramidPracticeActivity.java');
  const regional = read(src + 'RegionalPracticeActivity.java');

  assert.match(magic, /GridLayout\.spec\(index\/boardSize,1,GridLayout\.FILL\)/);
  assert.match(magic, /p\.height=GridLayout\.LayoutParams\.WRAP_CONTENT;/);
  assert.match(magic, /b\.setMinHeight\(dp\(56\)\);/);

  assert.match(knight, /GridLayout\.spec\(index\/columns,1,GridLayout\.FILL\)/);
  assert.match(knight, /p\.height=GridLayout\.LayoutParams\.WRAP_CONTENT;/);
  assert.match(knight, /b\.setMinHeight\(dp\(56\)\);/);
  assert.match(knight, /used\?", already on board":", not yet used"/);

  assert.match(pyramid, /line\.setBaselineAligned\(false\);/);
  assert.match(pyramid, /new LinearLayout\.LayoutParams\(dp\(50\),LinearLayout\.LayoutParams\.WRAP_CONTENT\)/);
  assert.match(pyramid, /b\.setMinHeight\(dp\(52\)\);/);
  assert.match(pyramid, /EditorInfo\.IME_ACTION_DONE/);
  assert.match(pyramid, /KeyEvent\.KEYCODE_ENTER/);

  assert.match(regional, /b\.setMinHeight\(dp\(56\)\);/);
  assert.match(regional, /new LinearLayout\.LayoutParams\(dp\(56\),LinearLayout\.LayoutParams\.WRAP_CONTENT\)/);
});

test('LeapPracticeActivity removes default 88dp minimum button width for 320dp rows', () => {
  const leap = read(src + 'LeapPracticeActivity.java');
  assert.match(leap, /b\.setMinHeight\(dp\(48\)\);b\.setMinWidth\(0\);b\.setMinimumWidth\(0\);/);
});

test('MainActivity conflict and normal button text meet WCAG AA 4.5:1 against Material Light button fill', () => {
  const main = read(src + 'MainActivity.java');
  const match = main.match(/conflicts\[i\] \? 0xff([0-9a-f]{6}) : 0xff([0-9a-f]{6})/i);
  assert.ok(match, 'expected explicit conflict/normal text colors in MainActivity');
  const lum = (hex) => {
    const ch = [0, 2, 4].map((o) => parseInt(hex.slice(o, o + 2), 16) / 255)
      .map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
    return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2];
  };
  const ratio = (a, b) => {
    const [hi, lo] = [lum(a), lum(b)].sort((x, y) => y - x);
    return (hi + 0.05) / (lo + 0.05);
  };
  const materialLightButton = 'd6d7d7';
  assert.ok(ratio(match[1], materialLightButton) >= 4.5, 'conflict text must meet 4.5:1');
  assert.ok(ratio(match[2], materialLightButton) >= 4.5, 'normal text must meet 4.5:1');
});
