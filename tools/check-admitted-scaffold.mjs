import {pathToFileURL} from 'node:url';
const repositories=new Set(['mohanpednekar/panchatarka','Mohan-Pednekar-Studio/panchatarka']);
const repositoryID=1516889559, workflowID=473225668, workflowPath='.github/workflows/ci.yml';
const validSHA=s=>typeof s==='string'&&/^[a-f0-9]{40}$/.test(s);
const complete=(data,key)=>Array.isArray(data?.[key])&&data.total_count===data[key].length;
const green=r=>r.status==='completed'&&r.conclusion==='success';
const exact=(r,repo,sha)=>r?.workflow_id===workflowID&&r.path===workflowPath&&r.event==='push'&&r.head_branch==='main'&&r.head_sha===sha&&r.repository?.full_name===repo&&r.repository?.id===repositoryID&&r.head_repository?.full_name===repo&&r.head_repository?.id===repositoryID&&Number.isSafeInteger(r.id)&&r.id>0&&Number.isSafeInteger(r.run_attempt)&&r.run_attempt>0&&Number.isFinite(Date.parse(r.created_at));
export async function requireScaffold({repository,repositoryId,sha,expectedSHA,ref,request}){
  if(!repositories.has(repository)||String(repositoryId)!==String(repositoryID)||!validSHA(sha)||sha!==expectedSHA||ref!=='refs/heads/main')throw Error('Wrong exact product/source identity');
  const prefix='/repos/'+repository;
  const meta=await request(prefix);
  if(meta?.id!==repositoryID||meta?.full_name!==repository||meta?.private!==false)throw Error('Repository identity not verified');
  const currentHead=async()=> (await request(prefix+'/commits/main'))?.sha;
  if(await currentHead()!==sha)throw Error('Pinned initial Dev source is no longer current main');
  const list=await request(prefix+'/actions/workflows/'+workflowID+'/runs?head_sha='+sha+'&event=push&branch=main&per_page=100');
  if(!complete(list,'workflow_runs')||list.workflow_runs.length===0||list.workflow_runs.some(r=>!exact(r,repository,sha)))throw Error('Missing or ambiguous exact CI runs');
  const run=[...list.workflow_runs].sort((a,b)=>Date.parse(b.created_at)-Date.parse(a.created_at)||b.id-a.id)[0];
  if(!green(run))throw Error('Latest exact scaffold check not green');
  const result=await request(prefix+'/actions/runs/'+run.id+'/jobs?filter=latest&per_page=100');
  if(!complete(result,'jobs')||result.jobs.some(j=>j.run_id!==run.id||j.head_sha!==sha||j.head_branch!=='main'||!Number.isSafeInteger(j.run_attempt)||j.run_attempt<1||j.run_attempt>run.run_attempt))throw Error('Unverified exact scaffold jobs');
  for(const name of ['scaffold','engine-practice']){
    const gate=result.jobs.filter(j=>j.name===name);
    if(gate.length!==1||!green(gate[0])||!gate[0].labels?.some(l=>/^ubuntu(?:-|$)/i.test(l)))throw Error('Missing successful Linux '+name+' job');
  }
  const final=await request(prefix+'/actions/runs/'+run.id);
  if(!exact(final,repository,sha)||final.id!==run.id||final.run_attempt!==run.run_attempt||!green(final)||await currentHead()!==sha)throw Error('Proof changed during preflight');
  return true;
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
  const e=process.env;if(!e.GH_TOKEN)throw Error('Missing read-only workflow token');
  const request=async path=>{const r=await fetch('https://api.github.com'+path,{headers:{Accept:'application/vnd.github+json',Authorization:'Bearer '+e.GH_TOKEN,'X-GitHub-Api-Version':'2026-03-10'},signal:AbortSignal.timeout(15000)});if(!r.ok)throw Error('Exact CI proof unavailable: '+r.status);return r.json();};
  await requireScaffold({repository:e.GITHUB_REPOSITORY,repositoryId:e.GITHUB_REPOSITORY_ID,sha:e.GITHUB_SHA,expectedSHA:e.EXPECTED_SHA,ref:e.GITHUB_REF,request});
  console.log('Exact current main has successful Linux scaffold and engine-practice checks.');
}
