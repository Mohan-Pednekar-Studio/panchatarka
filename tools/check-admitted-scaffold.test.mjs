import test from 'node:test';import assert from 'node:assert/strict';import {requireScaffold} from './check-admitted-scaffold.mjs';
const sha='a'.repeat(40),id=1516889559;
function fixture(repository='mohanpednekar/panchatarka'){
  const repo={id,full_name:repository,private:false};
  const run={workflow_id:473225668,path:'.github/workflows/ci.yml',event:'push',head_branch:'main',head_sha:sha,repository:repo,head_repository:repo,id:22,run_attempt:2,status:'completed',conclusion:'success',created_at:'2026-12-29T20:00:00Z'};
  const jobs=[{name:'scaffold',run_id:22,head_sha:sha,head_branch:'main',run_attempt:2,status:'completed',conclusion:'success',labels:['ubuntu-latest']},{name:'engine-practice',run_id:22,head_sha:sha,head_branch:'main',run_attempt:2,status:'completed',conclusion:'success',labels:['ubuntu-latest']}];
  let current=sha,reads=0;const runs=[run];
  const o={repository,repositoryId:id,sha,expectedSHA:sha,ref:'refs/heads/main',request:async path=>{
    if(path==='/repos/'+repository)return repo;
    if(path.endsWith('/commits/main')){reads++;return {sha:current};}
    if(path.includes('/actions/workflows/'))return {total_count:runs.length,workflow_runs:runs};
    if(path.endsWith('/jobs?filter=latest&per_page=100'))return {total_count:jobs.length,jobs};
    if(path.endsWith('/actions/runs/22'))return run;
    throw Error('unexpected path '+path);
  }};return {o,repo,run,jobs,runs,set current(x){current=x;},get reads(){return reads;}};
}
test('personal and confirmed Studio identities use identical stable proof',async()=>{for(const repo of ['mohanpednekar/panchatarka','Mohan-Pednekar-Studio/panchatarka']){const f=fixture(repo);assert.equal(await requireScaffold(f.o),true);assert.equal(f.reads,2);}});
test('wrong owner, numeric identity, redirected metadata and older source fail closed',async()=>{for(const mutate of [f=>f.o.repository='other/panchatarka',f=>f.o.repositoryId=1,f=>f.repo.full_name='other/panchatarka',f=>f.repo.private=true,f=>f.current='b'.repeat(40),f=>f.o.expectedSHA='b'.repeat(40)]){const f=fixture();mutate(f);await assert.rejects(requireScaffold(f.o));}});
test('stale or ambiguous runs, jobs and latest-attempt evidence never pass',async()=>{for(const mutate of [f=>f.runs.push({...f.run,id:23,created_at:'2026-12-29T20:01:00Z',status:'queued',conclusion:null}),f=>f.run.workflow_id=1,f=>f.run.head_sha='b'.repeat(40),f=>f.jobs[0].labels=['macos-26'],f=>f.jobs.push({...f.jobs[0]}),f=>f.jobs[0].conclusion='skipped']){const f=fixture();mutate(f);await assert.rejects(requireScaffold(f.o));}});

test('missing, failed or skipped playable-engine job fails closed',async()=>{for(const mutate of [f=>f.jobs.pop(),f=>f.jobs[1].conclusion='failure',f=>f.jobs[1].conclusion='skipped',f=>f.jobs[1].head_sha='b'.repeat(40)]){const f=fixture();mutate(f);await assert.rejects(requireScaffold(f.o));}});
