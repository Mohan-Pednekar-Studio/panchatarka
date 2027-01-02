import { cpSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
const web=path.dirname(fileURLToPath(import.meta.url));
// The same shell assembly is exercised by cheap route tests and full WASM CI.
export function assembleShell(dist,{internal=false}={}){
const game=path.join(dist,'play');
mkdirSync(game,{recursive:true});
for(const name of ['index.html','style.css','app.js','worker.js','wasm-payload.js'])cpSync(path.join(web,name),path.join(game,name));
cpSync(path.join(web,'landing.html'),path.join(dist,'index.html'));
for(const platform of ['web','ios','android']){
  mkdirSync(path.join(dist,platform),{recursive:true});
  cpSync(path.join(web,`${platform}-info.html`),path.join(dist,platform,'index.html'));
}
for(const name of ['landing.css','404.html','_redirects'])cpSync(path.join(web,name),path.join(dist,name));
// Reuse the approved existing native wordmark variants; do not duplicate assets in source.
const assets=path.join(web,'../ios/PanchaTarka/Assets.xcassets');
for(const [script,asset] of [['roman','Roman'],['devanagari','Devanagari']])for(const [theme,variant] of [['light','Light'],['dark','Dark']])cpSync(path.join(assets,`BrandWordmark${asset}.imageset`,`${variant}.png`),path.join(dist,`wordmark-${script}-${theme}.png`));
const profile=JSON.parse(readFileSync(path.join(web,'../config/release-profiles.json'),'utf8'));
writeFileSync(path.join(game,'release-profile.js'),'export const publicPractice='+JSON.stringify(profile.publicPractice)+';\n'+(internal?'export const internalProfile=true;\n':''));
if(internal){
  const file=path.join(game,'index.html');
  writeFileSync(file,readFileSync(file,'utf8').replace('Indian Puzzles · Solo practice','Indian Puzzles · Internal test practice').replace('Web preview</h2>','Internal web test</h2>'));
}
}
