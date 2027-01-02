import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,readFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {assembleShell} from '../web/assemble-static-shell.mjs';
const profile=JSON.parse(readFileSync(new URL('../config/release-profiles.json',import.meta.url),'utf8'));
test('internal web assembly is distinct; public production profile remains byte-identical',()=>{
 const scratch=mkdtempSync(join(tmpdir(),'pancha-internal-web-'));
 try{
  const released=join(scratch,'public'), internal=join(scratch,'internal');assembleShell(released);assembleShell(internal,{internal:true});
  const read=(root,file)=>readFileSync(join(root,'play',file),'utf8');
  const expected='export const publicPractice='+JSON.stringify(profile.publicPractice)+';\n';
  assert.equal(read(released,'release-profile.js'),expected);
  assert.equal(read(internal,'release-profile.js'),expected+'export const internalProfile=true;\n');
  assert.match(read(internal,'index.html'),/Internal web test/);
  assert.doesNotMatch(read(released,'index.html'),/Internal web test/);
  assert.equal(read(released,'app.js'),read(internal,'app.js'));
  const source=read(released,'app.js');
  assert.match(source,/internalProfile\?\s*`panchatarka\.web\.internal\.practice\.v1\./);
  assert.match(source,/panchatarka\.web\.practice\.v1\./);
  // Production seal pins the exact released profile string, so the internal
  // marker can never be accepted as a public receipt.
  assert.match(readFileSync(new URL('./web-production-receipt.mjs',import.meta.url),'utf8'),/readFileSync\(resolve\(root,'play\/release-profile\.js'\),'utf8'\)==='export const publicPractice='/);
 }finally{rmSync(scratch,{recursive:true,force:true})}
});
test('the test-only shared engine build has an exact immutable dependency and separate outputs',()=>{
 const prepare=readFileSync(new URL('../web/prepare-internal.mjs',import.meta.url),'utf8');
 assert.match(prepare,/PortableCataloguePractice\.swift/);assert.match(prepare,/PracticeCatalog\.swift/);
 assert.match(prepare,/git\('rev-parse','HEAD'\)!==product\.engine\.revision/);
 const build=readFileSync(new URL('../web/build-static.mjs',import.meta.url),'utf8');
 assert.match(build,/internal\?'\.build-work\/internal-dist':'dist'/);
 const workflow=readFileSync(new URL('../.github/workflows/web-solo.yml',import.meta.url),'utf8');
 assert.match(workflow,/node build-static\.mjs --internal/);assert.match(workflow,/npx playwright test --config playwright\.internal\.config\.mjs/);
 assert.match(workflow,/path: web\/dist\s+if-no-files-found/);
});

test('shared catalogue sources trigger actual web proof before and after merge',()=>{
 const workflow=readFileSync(new URL('../.github/workflows/web-solo.yml',import.meta.url),'utf8');
 const triggers=workflow.slice(0,workflow.indexOf('permissions:'));
 for(const source of ['config/puzzle-catalogue.json','ios/PanchaTarka/PracticeCatalog.swift','ios/PanchaTarka/PortableCataloguePractice.swift']){
  assert.equal(triggers.split("'"+source+"'").length-1,2,source);
 }
 assert.match(workflow,/permissions:\s*contents: read/);
 assert.doesNotMatch(workflow,/runs-on: macos/);
});
