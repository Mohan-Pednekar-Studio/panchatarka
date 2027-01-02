import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';
import {checkCatalogue,deriveCatalogue} from './generate-puzzle-catalogue.mjs';
const manifest=JSON.parse(readFileSync(new URL('../config/puzzle-catalogue.json',import.meta.url),'utf8'));
const native=readFileSync(new URL('../ios/PanchaTarka/PracticeCatalog.swift',import.meta.url),'utf8');
test('one manifest generates the exact existing native and web selection',()=>{
 const x=checkCatalogue();
 assert.deepEqual(Object.keys(x.publicPractice),['magic','pandiagonal','hunt','loop','knight','relay','mill']);
 assert.deepEqual(x.preview,['meru','pretwa','dashGuti','terhuchu','baghBandi','vaiLungThlan','chakravyuha']);
 assert.equal(Object.values(x.publicPractice).reduce((n,b)=>n+b.length,0),24);
 assert.equal(Object.values(x.previewPractice).reduce((n,b)=>n+b.length,0),17);
 assert.deepEqual(x.previewPractice.chakravyuha,['beginner']);
 assert.deepEqual(Object.keys(x.previewPractice),x.preview);
 assert.equal(Object.keys(x.publicPractice).some(k=>k in x.previewPractice),false);
});
test('reject missing/duplicate/unknown family, altered platform target, bad bands or internal profile leakage',()=>{
 for(const make of [
  x=>x.families.pop(),x=>x.families[0].id='unknown',x=>x.families[0].id=x.families[1].id,
  x=>x.targetPlatforms.pop(),x=>x.families[0].publicBands=['expert','beginner'],
  x=>x.families[7].publicBands=['beginner','easy'],x=>x.families[0].publicBands=['beginner','beginner'],
  x=>delete x.families[7].internalBands,x=>x.families[7].internalBands=[],x=>x.families[7].internalBands=['easy','beginner'],
 ]){const bad=structuredClone(manifest);make(bad);assert.throws(()=>deriveCatalogue(bad,native));}
});

test('Android preview routes enumerate the generated catalogue instead of maintaining their own band table',()=>{
 const src='android/app/src/main/java/com/mohanpednekar/panchatarka/';
 const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
 const wire=read(src+'ExtraPracticeWire.java');
 for(const id of checkCatalogue().preview)assert.ok(wire.includes('return "'+id+'"'));
 assert.match(wire,/String\[\] bands\(\) \{ return ProductPracticeBands\.internalBands\(productFamily\(\)\); \}/);
 assert.match(wire,/boolean supports\(String band\) \{ return Arrays\.asList\(bands\(\)\)\.contains\(band\); \}/);
 for(const name of ['PyramidPracticeActivity','LeapPracticeActivity','RegionalPracticeActivity']){
   const ui=read(src+name+'.java');
   assert.match(ui,/for\(String band:(?:family|ExtraPracticeWire\.Family\.PYRAMID)\.bands\(\)\)\{/);
   assert.match(ui,/Button level=button\(ProductPracticeBands\.title\(band\),\(\)->propose\(band\)\);/);
   assert.match(ui,/levelButtons\.add\(level\);levels\.addView\(level/);
   assert.match(ui,/for\(Button level:levelButtons\)level\.setEnabled\(/);
   assert.doesNotMatch(ui,/button\("(?:Beginner|Easy|Medium)"|setVisibility\(family\.supports/);
 }
});

test('preview phone and portable level controls fail closed to manifest-qualified routes',()=>{
 const portable=readFileSync(new URL('../ios/PanchaTarka/PortableCataloguePractice.swift',import.meta.url),'utf8');
 const shell=readFileSync(new URL('../ios/PanchaTarka/PracticeShell.swift',import.meta.url),'utf8');
 const meru=readFileSync(new URL('../ios/PanchaTarka/MeruPracticeView.swift',import.meta.url),'utf8');
 assert.match(portable,/Self\.cataloguePublicBands\[self\] \?\? Self\.cataloguePreviewBands\[self\] \?\? \[\]/);
 assert.match(portable,/declaredPracticeBands\.filter/);
 assert.match(portable,/guard declaredPracticeBands\.contains\(band\)/);
 assert.match(portable,/portableBands\(in: snapshot\)\.filter\(nativeBands\.contains\)/);
 for(const ui of [shell,meru]){
  assert.match(ui,/phonePreviewBands\(nativeBands:/);
  assert.match(ui,/PanchaDifficultyBar\(levels: admittedLevels/);
  assert.match(ui,/guard !pending, admittedLevels\.contains\(difficulty\) else/);
  assert.match(ui,/guard admittedLevels\.contains\(difficulty\) else/);
  assert.match(ui,/guard let first = admittedLevels\.first else/);
  assert.match(ui,/if admittedLevels\.isEmpty \{[\s\S]*No new difficulties are currently available\.[\s\S]*else \{\s*PanchaDifficultyBar\(levels: admittedLevels/);
  assert.match(ui,/This saved difficulty is unavailable for new puzzles\. Keep playing or choose an available difficulty\./);
  assert.match(ui,/if admittedLevels\.contains\(level\) \{\s*Button\("Try another"\)/);
  assert.match(ui,/Button\("Start new puzzle", role: \.destructive\) \{ load\(level\) \}\s*\.disabled\(pending \|\| !admittedLevels\.contains\(level\)\)/);
  assert.match(ui,/PanchaHeaderTool\(symbol: "plus", label: "New puzzle"\) \{[\s\S]*?\}\.disabled\(pending \|\| !admittedLevels\.contains\(game\.(?:level|puzzle\.difficulty)\)\)/);
  assert.match(ui,/if admittedLevels\.contains\((?:state\.level|game\.puzzle\.difficulty)\) && !pending \{\s*PanchaSolvedCard\(next:[\s\S]*?else \{\s*PanchaSolvedCard\(\)/);
  assert.match(ui,/PanchaRestartTool \{ restart\(\) \}/);
  assert.match(ui,/PanchaHintTool\(/);
 }
});
