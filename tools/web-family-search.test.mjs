import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const read=name=>readFileSync(new URL('../'+name,import.meta.url),'utf8');
const html=read('web/index.html'), app=read('web/app.js'), cat=read('ios/PanchaTarka/PracticeCatalog.swift');
const fields=(text)=>Object.fromEntries([...text.matchAll(/case \.(\w+): "([^"]+)"/g)].map(m=>[m[1],m[2]]));
const decode=text=>text.replaceAll('&amp;','&');
test('web search option metadata mirrors the existing native catalogue and trail membership without invented labels',()=>{
    const regional=fields(cat.slice(cat.indexOf('var regionalName:'),cat.indexOf('var description:')));
    const descriptions=fields(cat.slice(cat.indexOf('var description:'),cat.indexOf('var symbol:')));
    const trail=cat.slice(cat.indexOf('enum PracticeTrail:'));
    const categories=fields(trail.slice(trail.indexOf('var name:'),trail.indexOf('var families:')));
    const membership={};
    for(const match of trail.matchAll(/case \.(\w+): \[([^\]]+)\]/g))for(const member of match[2].matchAll(/\.(\w+)/g))membership[member[1]]=categories[match[1]];
    const options=[...html.matchAll(/<option value="(\w+)" data-regional="([^"]+)" data-category="([^"]+)" data-alias="([^"]+)">/g)];
    // Internal-preview families are deliberately absent from the public web.
    const internal=[...cat.match(/static let internalPreview: Set<Self> = \[([^\]]*)\]/)[1].matchAll(/\.(\w+)/g)].map(m=>m[1]);
    assert.equal(options.length,Object.keys(regional).filter(family=>!internal.includes(family)).length);
    for(const [,family,script,category,alias] of options){assert.equal(script,regional[family]);assert.equal(category,membership[family]);assert.equal(decode(alias),descriptions[family]);}
});
test('filter is outside submit form and never changes current selection or board until an explicit existing family choice',()=>{
    assert.ok(html.indexOf('id="family-search"')<html.indexOf('id="chooser"'));
    assert.match(html,/<label for="puzzle-search">Search puzzles<\/label>/);
    assert.match(html,/<button id="clear-search" type="button"/);
    const search=app.slice(app.indexOf('function searchTerms('),app.indexOf('const storageKey='));
    assert.match(search,/Array\.from\(\$\('family'\)\.options\)\.filter/);
    assert.match(search,/option\.textContent,option\.dataset\.regional,option\.dataset\.alias,option\.dataset\.category/);
    assert.match(search,/if\(!launchDismissed\|\|busy\)return;\s*\$\('family'\)\.value=option\.value;\s*refreshDifficulty\(\)/);
    assert.equal((search.match(/\$\('family'\)\.value=/g)??[]).length,1);
    assert.doesNotMatch(search,/requestOpen|localStorage|worker\.postMessage|active=|board=/);
    assert.match(search,/No matching puzzles/);
});
