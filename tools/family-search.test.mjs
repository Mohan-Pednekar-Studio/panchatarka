import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const hub=readFileSync(new URL('../ios/PanchaTarka/PracticeHubView.swift',import.meta.url),'utf8');
const cat=readFileSync(new URL('../ios/PanchaTarka/PracticeCatalog.swift',import.meta.url),'utf8');
const section=(a,b)=>hub.slice(hub.indexOf(a),hub.indexOf(b));
const explore=section('private struct ExplorePracticeView:', 'private struct CollectionPracticeView:');
const collection=section('private struct CollectionPracticeView:', 'private struct FamilySearchField:');
const field=section('private struct FamilySearchField:', 'private struct FamilyRow:');
test('catalogue search only considers actual existing names and descriptions, with locale folding',()=>{
    const matching=cat.slice(cat.indexOf('static func matching('),cat.indexOf('/// Five static practice shortcuts'));
    assert.match(matching,/let categories = PracticeTrail\.allCases\.filter \{ \$0\.families\.contains\(family\) \}\.map\(\\\.name\)/);
    assert.match(matching,/let names = \(\[family\.name, family\.regionalName, family\.description\] \+ family\.searchAliases \+ categories\)/);
    assert.match(matching,/guard !terms\.isEmpty else \{ return available \}/);
    assert.match(matching,/available\.filter/);
    assert.match(matching,/terms\.allSatisfy/);
    assert.match(matching,/folding\(options: \[\.caseInsensitive, \.diacriticInsensitive, \.widthInsensitive\], locale: locale\)/);
    assert.match(matching,/\.union\(\.punctuationCharacters\)\.union\(\.symbols\)/);
    assert.doesNotMatch(matching,/rawValue|UserDefaults|URLSession/);
});
test('both existing catalogue views have visible clearable search and retain real typed family rows',()=>{
    for(const view of [explore,collection]){
        assert.match(view,/@State private var query = ""/);
        assert.match(view,/@Environment\(\\\.locale\)/);
        assert.match(view,/PracticeFamily\.matching\(query, locale: locale\)/);
        assert.match(view,/FamilySearchField\(query: \$query\)/);
        assert.match(view,/Text\("No matching puzzles"\)/);
        assert.match(view,/FamilyRow\(family: family\)/);
    }
    assert.match(explore,/PracticeTrail\.allCases\.filter/);
    assert.match(explore,/trail\.families\.contains \{ matches\.contains\(\$0\) \}/);
    assert.match(explore,/ForEach\(trail\.families\.filter \{ matches\.contains\(\$0\) \}\)/);
    assert.match(collection,/ForEach\(matches\)/);
    assert.match(collection,/matches\.count == 1 \? "1 playable puzzle family"/);
    assert.match(hub,/if admitted \{\s*CollectionPracticeView\(\)/);
    assert.match(field,/TextField\("Search puzzles", text: \$query\)/);
    assert.match(field,/\.accessibilityLabel\("Search puzzles"\)/);
    assert.match(field,/Button \{ query = "" \}/);
    assert.match(field,/\.accessibilityLabel\("Clear search"\)/);
    assert.match(field,/\.frame\(width: 44, height: 44\)/);
    assert.match(hub,/private enum HubTab: Hashable \{ case today, explore, collection \}/);
});
