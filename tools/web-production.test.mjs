import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync,mkdirSync,writeFileSync,readFileSync,rmSync,symlinkSync,cpSync,readdirSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { createHash } from 'node:crypto';
import { join,dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync,spawnSync } from 'node:child_process';
import { seal,verify } from './web-production-receipt.mjs';
import { admit } from './web-production-admission.mjs';
import { packWasm } from '../web/pack-wasm.mjs';
import { assembleShell } from '../web/assemble-static-shell.mjs';
const sourceRoot=fileURLToPath(new URL('../',import.meta.url));
const script=fileURLToPath(new URL('./publish-web-production.sh',import.meta.url));
const profile=JSON.parse(readFileSync(new URL('../config/release-profiles.json',import.meta.url)));
const sampleSha='a'.repeat(40);
const temp=()=>mkdtempSync(join(tmpdir(),'pancha-web-production-'));
function artifact(root,legacy=false){
  mkdirSync(root,{recursive:true});
  const game=legacy?root:join(root,'play');
  if(!legacy){
    for(const platform of ['web','ios','android']){mkdirSync(join(root,platform));writeFileSync(join(root,platform,'index.html'),'fixture '+platform+' info')}
    for(const name of ['index.html','landing.css','404.html','wordmark-roman-light.png','wordmark-roman-dark.png','wordmark-devanagari-light.png','wordmark-devanagari-dark.png'])writeFileSync(join(root,name),'fixture '+name);
    writeFileSync(join(root,'_redirects'),'/web /web/ 302\n/web/index.html /web/ 302\n/play /play/ 302\n/play/index.html /play/ 302\n/ios /ios/ 302\n/ios/index.html /ios/ 302\n/android /android/ 302\n/android/index.html /android/ 302\n');
  }
  for(const path of ['index.html','style.css','app.js','worker.js','wasm-payload.js','engine/index.js','engine/vendor/browser_wasi_shim/dist/index.js']){
    mkdirSync(dirname(join(game,path)),{recursive:true});writeFileSync(join(game,path),'fixture '+path)
  }
  writeFileSync(join(game,'engine/PanchaWeb.wasm'),Buffer.from([0,97,115,109,1,0,0,0]));
  packWasm(join(game,'engine'));
  writeFileSync(join(game,'release-profile.js'),'export const publicPractice='+JSON.stringify(profile.publicPractice)+';\n');
}
test('receipt binds exact source, run attempt, public profile and each static byte',()=>{
 const dir=temp();try{
   artifact(dir);const m=seal(dir,sampleSha,'123','1');assert.equal(m.profile,'production');assert.equal(m.schemaVersion,2);assert.deepEqual(verify(dir,sampleSha,'123','1'),m);
   assert.throws(()=>verify(dir,'b'.repeat(40)),/Wrong source/);assert.throws(()=>verify(dir,sampleSha,'124','1'),/Wrong proof run/);assert.throws(()=>verify(dir,sampleSha,'123','2'),/Wrong proof attempt/);
   assert.throws(()=>seal(dir,sampleSha,'123','2'),/EEXIST/);
   writeFileSync(join(dir,'play/app.js'),'changed');assert.throws(()=>verify(dir),/does not match receipt/);
 }finally{rmSync(dir,{recursive:true,force:true})}
});
test('fails closed on mixed profile, missing executable, oversize, hidden and symlink assets',()=>{
 const dir=temp();try{
  for(const [name,mutation,expected] of [
    ['profile',d=>writeFileSync(join(d,'play/release-profile.js'),'bad'),/profile does not match/],
    ['missing',d=>rmSync(join(d,'play/engine/wasm-payload.json')),/Missing static/],
    ['oversized',d=>writeFileSync(join(d,'play/engine/oversized.bin'),Buffer.alloc(25*1024*1024)),/oversized/],
    ['hidden',d=>writeFileSync(join(d,'play/engine/.token'),'not allowed'),/Unexpected artifact path/],
    ['symlink',d=>symlinkSync(join(d,'play/app.js'),join(d,'play/engine/link.js')),/Invalid or oversized/],
    ['raw-wasm',d=>writeFileSync(join(d,'play/engine/PanchaWeb.wasm'),'not wasm'),/Invalid or oversized/],
    ['tampered-payload',d=>writeFileSync(join(d,'play/engine/payload-000.bin'),'invalid'),/does not match manifest/],
    ['root-copy',d=>writeFileSync(join(d,'app.js'),'unexpected'),/Unexpected static asset/],
    ['bad-alias',d=>writeFileSync(join(d,'_redirects'),'/ /play/ 302\n'),/Unexpected playable aliases/],
    ['missing-landing',d=>rmSync(join(d,'landing.css')),/Missing static/],
    ['unexpected-part',d=>writeFileSync(join(d,'play/engine/payload-001.bin'),'unexpected'),/Unexpected\/missing/],
  ]){const d=join(dir,name);artifact(d);mutation(d);assert.throws(()=>seal(d,sampleSha,'123','1'),expected)}
 }finally{rmSync(dir,{recursive:true,force:true})}
});
test('admission requires canonical protected exact source and actual required CI jobs',async()=>{
 const env={GITHUB_REPOSITORY:'Mohan-Pednekar-Studio/panchatarka',GITHUB_REPOSITORY_ID:'1516889559',GITHUB_REF:'refs/heads/main',GITHUB_EVENT_NAME:'push',GITHUB_SHA:sampleSha};
 const repo={id:1516889559,full_name:'Mohan-Pednekar-Studio/panchatarka',private:false};
 const fixture=()=>({branch:{protected:true,commit:{sha:sampleSha}},run:{id:12,run_attempt:1,workflow_id:473225668,path:'.github/workflows/ci.yml',repository:repo,head_repository:repo,head_sha:sampleSha,head_branch:'main',event:'push',status:'completed',conclusion:'success',created_at:'2026-12-30T12:00:00Z'},jobs:['scaffold','engine-practice'].map(name=>({name,status:'completed',conclusion:'success',head_sha:sampleSha,head_branch:'main',run_id:12,run_attempt:1,labels:['ubuntu-latest']}))});
 const get=f=>async url=>url.endsWith('/branches/main')?f.branch:url.endsWith('/commits/main')?{sha:f.branch.commit.sha}:url.includes('/actions/workflows/473225668/runs?')?{total_count:1,workflow_runs:[f.run]}:url.endsWith('/actions/runs/12/jobs?filter=latest&per_page=100')?{total_count:f.jobs.length,jobs:f.jobs}:url.endsWith('/actions/runs/12')?f.run:url.endsWith('/panchatarka')?repo:assert.fail(url);
 assert.equal(await admit(env,get(fixture())),true);
 for(const bad of [{GITHUB_EVENT_NAME:'pull_request'},{GITHUB_REF:'refs/heads/other'},{GITHUB_REPOSITORY_ID:'1'}])await assert.rejects(admit({...env,...bad},get(fixture())),/canonical/);
 for(const mutation of [f=>f.branch.protected=false,f=>f.branch.commit.sha='b'.repeat(40),f=>f.run.workflow_id=4,f=>f.run.conclusion='failure',f=>f.run.status='in_progress',f=>f.run.head_repository={id:1},f=>f.run.event='pull_request',f=>f.jobs.pop(),f=>f.jobs[0].conclusion='skipped']){const f=fixture();mutation(f);await assert.rejects(admit(env,get(f)))}
});
test('generated branch publishes only exact current main, preserves legacy and rejects unrelated or modified artifacts',()=>{
 const dir=temp(),repo=join(dir,'repo'),origin=join(dir,'origin.git'),site=join(dir,'site');
 try {
   mkdirSync(repo);execFileSync('git',['init','--bare',origin],{stdio:'ignore'});
   const git=(...args)=>execFileSync('git',args,{cwd:repo,encoding:'utf8',stdio:['ignore','pipe','pipe']}).trim();
   git('init','-b','main');git('config','user.name','Test');git('config','user.email','test@example.com');git('remote','add','origin',origin);
   writeFileSync(join(repo,'source'),'one');git('add','.');git('commit','-m','one');const first=git('rev-parse','HEAD');git('push','origin','main');git('push','origin','HEAD:refs/heads/legacy-web');
   const legacy=git('ls-remote','origin','refs/heads/legacy-web');
   const setup=(sha,attempt='1')=>{rmSync(site,{recursive:true,force:true});artifact(site);seal(site,sha,'123',attempt)};
   const run=(sha,attempt='1')=>{const r=spawnSync('bash',[script,site,sha,'123',attempt],{cwd:repo,encoding:'utf8'});assert.equal(git('ls-remote','origin','refs/heads/legacy-web'),legacy);return r};
   setup(first);let r=run(first);assert.equal(r.status,0,r.stderr+r.stdout);git('fetch','origin','web-production');const firstDeploy=git('rev-parse','FETCH_HEAD');assert.equal(git('ls-tree','--name-only','FETCH_HEAD'),'public');assert.equal(git('rev-parse','HEAD'),first);
   setup(first,'2');r=run(first,'2');assert.equal(r.status,0,r.stderr+r.stdout);assert.match(r.stdout,/Already published/);
   writeFileSync(join(repo,'source'),'two');git('add','.');git('commit','-m','two');const second=git('rev-parse','HEAD');git('push','origin','main');
   git('checkout','--detach',first);setup(first);r=run(first);assert.equal(r.status,0,r.stderr+r.stdout);assert.match(r.stdout,/Superseded/);
   git('checkout','main');setup(second);r=run(second);assert.equal(r.status,0,r.stderr+r.stdout);git('fetch','origin','web-production');assert.equal(git('rev-parse','FETCH_HEAD^'),firstDeploy);const secondDeploy=git('rev-parse','FETCH_HEAD');
   writeFileSync(join(site,'play/app.js'),'mutated');r=run(second);assert.notEqual(r.status,0);
   assert.match(git('ls-remote','origin','refs/heads/web-production'),new RegExp(secondDeploy));
   git('checkout','--detach',secondDeploy);writeFileSync(join(repo,'unrelated'),'must retain');git('add','.');git('commit','-m','unexpected root');git('push','origin','HEAD:refs/heads/web-production');const unrelated=git('rev-parse','HEAD');git('checkout','main');
   setup(second);r=run(second);assert.notEqual(r.status,0);assert.match(r.stderr,/Unrecognized hosting branch root/);assert.match(git('ls-remote','origin','refs/heads/web-production'),new RegExp(unrelated));
 }finally{rmSync(dir,{recursive:true,force:true})}
});

function legacyReceipt(root,sourceSha){
  artifact(root,true);
  const files={};const visit=(dir,prefix='')=>{for(const item of readdirSync(dir,{withFileTypes:true})){const name=prefix+item.name;const file=join(dir,item.name);if(item.isDirectory())visit(file,name+'/');else{const bytes=readFileSync(file);files[name]={bytes:bytes.length,sha256:createHash('sha256').update(bytes).digest('hex')}}}};visit(root);
  const manifest={schemaVersion:1,product:'panchatarka',profile:'production',sourceSha,runId:'123',attempt:'1',features:profile.public,files:Object.fromEntries(Object.entries(files).sort(([a],[b])=>a.localeCompare(b,'en')))};
  writeFileSync(join(root,'release-features.json'),JSON.stringify(manifest,null,2)+'\n');return manifest;
}
test('legacy root receipt is accepted only for prior deployment and migration replaces the root game',()=>{
  const dir=temp(),repo=join(dir,'repo'),origin=join(dir,'origin.git'),site=join(dir,'site');
  try{
    mkdirSync(repo);execFileSync('git',['init','--bare',origin],{stdio:'ignore'});
    const git=(...args)=>execFileSync('git',args,{cwd:repo,encoding:'utf8',stdio:['ignore','pipe','pipe']}).trim();
    git('init','-b','main');git('config','user.name','Test');git('config','user.email','test@example.com');git('remote','add','origin',origin);
    writeFileSync(join(repo,'source'),'old');git('add','.');git('commit','-m','old');const first=git('rev-parse','HEAD');git('push','origin','main');
    git('switch','--orphan','web-production');legacyReceipt(join(repo,'public'),first);assert.equal(verify(join(repo,'public')).schemaVersion,1);assert.throws(()=>verify(join(repo,'public'),first,'123','1'),/Unexpected production receipt/);git('add','.');git('commit','-m','legacy generated artifact');const oldDeploy=git('rev-parse','HEAD');git('push','origin','web-production');
    git('switch','main');writeFileSync(join(repo,'source'),'new');git('add','.');git('commit','-m','new');const next=git('rev-parse','HEAD');git('push','origin','main');artifact(site);seal(site,next,'124','1');
    const r=spawnSync('bash',[script,site,next,'124','1'],{cwd:repo,encoding:'utf8'});assert.equal(r.status,0,r.stderr+r.stdout);git('fetch','origin','web-production');assert.equal(git('rev-parse','FETCH_HEAD^'),oldDeploy);const paths=git('ls-tree','-r','--name-only','FETCH_HEAD').split('\n');assert.ok(paths.includes('public/index.html'));assert.ok(paths.includes('public/play/index.html'));assert.ok(paths.includes('public/web/index.html'));assert.ok(!paths.includes('public/app.js'));assert.ok(paths.includes('public/_redirects'));
  }finally{rmSync(dir,{recursive:true,force:true})}
});

test('actual assembled landing and information pages never boot the game; play has sole executable and exact existing wordmarks',()=>{
  const dir=temp();try{assembleShell(dir);const read=name=>readFileSync(join(dir,name),'utf8');
    assert.match(read('index.html'),/href="\/play\/"/);assert.match(read('index.html'),/href="\/web\/"/);assert.doesNotMatch(read('index.html'),/<script|<dialog|<select/);
    assert.match(read('web/index.html'),/does not currently provide a dedicated installable PWA/);assert.match(read('web/index.html'),/Your progress may not transfer/);assert.match(read('web/index.html'),/href="\/play\/"/);assert.doesNotMatch(read('web/index.html'),/<script|<dialog|<select/);
    assert.match(read('index.html'),/href="\/ios\/"/);assert.match(read('index.html'),/href="\/android\/"/);for(const platform of ['ios','android']){assert.match(read(platform+'/index.html'),/not yet announced/);assert.doesNotMatch(read(platform+'/index.html'),/<script|<dialog|https:\/\//)}
    assert.match(read('play/index.html'),/id="launch-notice"/);assert.match(read('play/index.html'),/src="\/play\/app.js"/);assert.match(read('play/app.js'),/panchatarka\.web\.practice\.v1/);assert.doesNotMatch(read('play/app.js'),/serviceWorker/);
    assert.equal(read('_redirects'),'/web /web/ 302\n/web/index.html /web/ 302\n/play /play/ 302\n/play/index.html /play/ 302\n/ios /ios/ 302\n/ios/index.html /ios/ 302\n/android /android/ 302\n/android/index.html /android/ 302\n');
    for(const [script,asset] of [['roman','Roman'],['devanagari','Devanagari']])for(const [theme,variant] of [['light','Light'],['dark','Dark']])assert.deepEqual(readFileSync(join(dir,`wordmark-${script}-${theme}.png`)),readFileSync(join(sourceRoot,'ios/PanchaTarka/Assets.xcassets',`BrandWordmark${asset}.imageset`,`${variant}.png`)));
  }finally{rmSync(dir,{recursive:true,force:true})}
});
