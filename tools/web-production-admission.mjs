// Read-only exact protected-main CI admission, using the existing native preflight.
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { requireScaffold } from './check-admitted-scaffold.mjs';
const repo='Mohan-Pednekar-Studio/panchatarka',repoId=1516889559;
const prefix='/repos/'+repo;
function check(ok,reason){if(!ok)throw Error(reason)}
export async function admit(env,request){
  const sha=env.GITHUB_SHA;
  check(env.GITHUB_REPOSITORY===repo&&env.GITHUB_REPOSITORY_ID===String(repoId)&&env.GITHUB_REF==='refs/heads/main'&&['push','workflow_dispatch'].includes(env.GITHUB_EVENT_NAME)&&/^[a-f0-9]{40}$/.test(sha),'Not the canonical production main context');
  const protectedCurrent=async()=>{
    const branch=await request(prefix+'/branches/main');
    check(branch.protected===true&&branch.commit?.sha===sha,'Protected main has moved or is not protected');
  };
  await protectedCurrent();
  await requireScaffold({repository:repo,repositoryId:repoId,sha,expectedSHA:sha,ref:env.GITHUB_REF,request});
  await protectedCurrent();
  return true;
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  const token=process.env.GITHUB_TOKEN;check(token,'Missing read-only GitHub token');
  await admit(process.env,async path=>{
    const r=await fetch('https://api.github.com'+path,{headers:{authorization:'Bearer '+token,accept:'application/vnd.github+json','X-GitHub-Api-Version':'2022-11-28'},redirect:'error',signal:AbortSignal.timeout(15000)});
    check(r.ok,'GitHub verification failed '+r.status);
    return r.json();
  });
  console.log('Exact protected main CI admitted.');
}
