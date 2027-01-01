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
});
test('reject missing/duplicate/unknown family, altered platform target, bad bands or internal profile leakage',()=>{
 for(const make of [
  x=>x.families.pop(),x=>x.families[0].id='unknown',x=>x.families[0].id=x.families[1].id,
  x=>x.targetPlatforms.pop(),x=>x.families[0].publicBands=['expert','beginner'],
  x=>x.families[7].publicBands=['beginner','easy'],x=>x.families[0].publicBands=['beginner','beginner'],
 ]){const bad=structuredClone(manifest);make(bad);assert.throws(()=>deriveCatalogue(bad,native));}
});
