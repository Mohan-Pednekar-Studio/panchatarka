import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync,mkdirSync,writeFileSync,readFileSync,rmSync,symlinkSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join,dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync,spawnSync } from 'node:child_process';
import { seal,verify } from './web-production-receipt.mjs';
import { admit } from './web-production-admission.mjs';
import { packWasm } from '../web/pack-wasm.mjs';
const script=fileURLToPath(new URL('./publish-web-production.sh',import.meta.url));
const profile=JSON.parse(readFileSync(new URL('../config/release-profiles.json',import.meta.url)));
const sampleSha='a'.repeat(40);
const temp=()=>mkdtempSync(join(tmpdir(),'pancha-web-production-'));
function artifact(root){
  mkdirSync(root,{recursive:true});
  for(const path of ['index.html','style.css','app.js','worker.js','wasm-payload.js','engine/index.js','engine/vendor/browser_wasi_shim/dist/index.js']){
    mkdirSync(dirname(join(root,path)),{recursive:true});writeFileSync(join(root,path),'fixture '+path)
  }
  writeFileSync(join(root,'engine/PanchaWeb.wasm'),Buffer.from([0,97,115,109,1,0,0,0]));
  packWasm(join(root,'engine'));
  writeFileSync(join(root,'release-profile.js'),'export const publicPractice='+JSON.stringify(profile.publicPractice)+';\n');
}
test('receipt binds exact source, run attempt, public profile and each static byte',()=>{
 const dir=temp();try{
   artifact(dir);const m=seal(dir,sampleSha,'123','1');assert.equal(m.profile,'production');assert.deepEqual(verify(dir,sampleSha,'123','1'),m);
   assert.throws(()=>verify(dir,'b'.repeat(40)),/Wrong source/);assert.throws(()=>verify(dir,sampleSha,'124','1'),/Wrong proof run/);assert.throws(()=>verify(dir,sampleSha,'123','2'),/Wrong proof attempt/);
   assert.throws(()=>seal(dir,sampleSha,'123','2'),/EEXIST/);
   writeFileSync(join(dir,'app.js'),'changed');assert.throws(()=>verify(dir),/does not match receipt/);
 }finally{rmSync(dir,{recursive:true,force:true})}
});
test('fails closed on mixed profile, missing executable, oversize, hidden and symlink assets',()=>{
 const dir=temp();try{
  for(const [name,mutation,expected] of [
    ['profile',d=>writeFileSync(join(d,'release-profile.js'),'bad'),/profile does not match/],
    ['missing',d=>rmSync(join(d,'engine/wasm-payload.json')),/Missing static/],
    ['oversized',d=>writeFileSync(join(d,'engine/oversized.bin'),Buffer.alloc(25*1024*1024)),/oversized/],
    ['hidden',d=>writeFileSync(join(d,'engine/.token'),'not allowed'),/Unexpected artifact path/],
    ['symlink',d=>symlinkSync(join(d,'app.js'),join(d,'engine/link.js')),/Invalid or oversized/],
    ['raw-wasm',d=>writeFileSync(join(d,'engine/PanchaWeb.wasm'),'not wasm'),/Invalid or oversized/],
    ['tampered-payload',d=>writeFileSync(join(d,'engine/payload-000.bin'),'invalid'),/does not match manifest/],
    ['unexpected-part',d=>writeFileSync(join(d,'engine/payload-001.bin'),'unexpected'),/Unexpected\/missing/],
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
   writeFileSync(join(site,'app.js'),'mutated');r=run(second);assert.notEqual(r.status,0);
   assert.match(git('ls-remote','origin','refs/heads/web-production'),new RegExp(secondDeploy));
   git('checkout','--detach',secondDeploy);writeFileSync(join(repo,'unrelated'),'must retain');git('add','.');git('commit','-m','unexpected root');git('push','origin','HEAD:refs/heads/web-production');const unrelated=git('rev-parse','HEAD');git('checkout','main');
   setup(second);r=run(second);assert.notEqual(r.status,0);assert.match(r.stderr,/Unrecognized hosting branch root/);assert.match(git('ls-remote','origin','refs/heads/web-production'),new RegExp(unrelated));
 }finally{rmSync(dir,{recursive:true,force:true})}
});
