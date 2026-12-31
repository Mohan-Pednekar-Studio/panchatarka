// Deterministic receipt for exactly the browser-proven static artifact, never a deployment claim.
import { createHash } from 'node:crypto';
import { readFileSync, readdirSync, lstatSync, writeFileSync } from 'node:fs';
import { resolve, relative, sep } from 'node:path';
import { gunzipSync } from 'node:zlib';
import { fileURLToPath } from 'node:url';
const profilePath=fileURLToPath(new URL('../config/release-profiles.json',import.meta.url));
const receiptName='release-features.json';
const gameRequired=['index.html','style.css','app.js','worker.js','release-profile.js','wasm-payload.js','engine/index.js','engine/wasm-payload.json','engine/vendor/browser_wasi_shim/dist/index.js'];
const landingRequired=['index.html','landing.css','404.html','_redirects','web/index.html','ios/index.html','android/index.html','wordmark-roman-light.png','wordmark-roman-dark.png','wordmark-devanagari-light.png','wordmark-devanagari-dark.png'];
const aliases='/web /web/ 302\n/web/index.html /web/ 302\n/play /play/ 302\n/play/index.html /play/ 302\n/ios /ios/ 302\n/ios/index.html /ios/ 302\n/android /android/ 302\n/android/index.html /android/ 302\n';
const flags={soloPractice:true,localSaves:true,daily:false,commerce:false,advertising:false,accounts:false,cloudSync:false,multiplayer:false,liveCompetition:false};
const sourcePattern=/^[a-f0-9]{40}$/;
const sha256=bytes=>createHash('sha256').update(bytes).digest('hex');
const canonical=value=>JSON.stringify(value);
function check(condition,message){if(!condition)throw Error(message)}
function checkFlags(value){
  check(value&&Object.keys(value).length===Object.keys(flags).length&&Object.entries(flags).every(([k,v])=>value[k]===v),'Unexpected public capabilities');
}
function inspect(root,schemaVersion){
  const game=schemaVersion===1?'':'play/';
  const engine=game+'engine/';
  const required=schemaVersion===1?gameRequired:[...landingRequired,...gameRequired.map(name=>game+name)];
  check(lstatSync(root).isDirectory(),'Artifact root is not a directory');
  const files={};
  const visit=dir=>{
    for(const entry of readdirSync(dir).sort()){
      const file=resolve(dir,entry);
      const name=relative(root,file).split(sep).join('/');
      check(/^[A-Za-z0-9_-][A-Za-z0-9_.-]*(?:\/[A-Za-z0-9_-][A-Za-z0-9_.-]*)*$/.test(name)&&!/(?:^|\/)(?:node_modules|package(?:-lock)?\.json)(?:\/|$)/.test(name),'Unexpected artifact path '+name);
      if(name===receiptName)continue;
      const info=lstatSync(file);
      if(info.isDirectory()){check(name===engine.slice(0,-1)||name.startsWith(engine)||(schemaVersion===2&&['play','web','ios','android'].includes(name)),'Unexpected directory '+name);visit(file);continue}
      check(info.isFile()&&info.size>0&&info.size<25*1024*1024&&!/\.wasm(?:\.gz)?$/i.test(name),'Invalid or oversized static asset '+name);
      check(required.includes(name)||name.startsWith(engine),'Unexpected static asset '+name);
      files[name]={bytes:info.size,sha256:sha256(readFileSync(file))};
    }
  };
  visit(root);
  for(const name of required)check(files[name],'Missing static asset '+name);
  if(schemaVersion===2)check(readFileSync(resolve(root,'_redirects'),'utf8')===aliases,'Unexpected playable aliases');
  const payload=JSON.parse(readFileSync(resolve(root,engine+'wasm-payload.json')));
  const hashPattern=/^[a-f0-9]{64}$/;
  const limit=256*1024*1024;
  const positiveBounded=n=>Number.isSafeInteger(n)&&n>0&&n<=limit;
  check(payload.encoding==='gzip'&&positiveBounded(payload.sourceBytes)&&positiveBounded(payload.compressedBytes)&&hashPattern.test(payload.sourceSha256)&&Array.isArray(payload.parts)&&payload.parts.length>0&&payload.parts.length<=32,'Invalid compressed WASM manifest');
  let compressedBytes=0;
  const chunks=[];
  for(const [index,part] of payload.parts.entries()){
    const name='payload-'+String(index).padStart(3,'0')+'.bin';
    const file=engine+name;
    check(part.file===name&&positiveBounded(part.bytes)&&files[file]?.bytes===part.bytes&&files[file]?.sha256===part.sha256,'Compressed WASM part does not match manifest');
    compressedBytes+=part.bytes;
    check(compressedBytes<=limit,'Compressed WASM exceeds bound');
    chunks.push(readFileSync(resolve(root,file)));
  }
  check(compressedBytes===payload.compressedBytes&&Object.keys(files).filter(name=>name.startsWith(engine+'payload-')&&name.endsWith('.bin')).length===payload.parts.length,'Unexpected/missing compressed WASM parts');
  const gzip=Buffer.concat(chunks);
  check(gzip.length>=10&&gzip[0]===0x1f&&gzip[1]===0x8b&&gzip.readUInt32LE(4)===0&&(gzip[3]&8)===0,'Non-deterministic compressed WASM');
  const wasm=gunzipSync(gzip,{maxOutputLength:payload.sourceBytes});
  check(wasm.length===payload.sourceBytes&&wasm.subarray(0,4).equals(Buffer.from([0,97,115,109]))&&sha256(wasm)===payload.sourceSha256,'Compressed WASM does not reconstruct exact compiler artifact');
  return Object.fromEntries(Object.entries(files).sort(([a],[b])=>a.localeCompare(b,'en')));
}
export function seal(root,sourceSha,runId,attempt){
  root=resolve(root);
  check(sourcePattern.test(sourceSha),'Invalid source SHA');
  check(/^\d+$/.test(runId)&&/^[1-9]\d*$/.test(attempt),'Invalid proof run identity');
  const profile=JSON.parse(readFileSync(profilePath,'utf8'));
  check(profile.schemaVersion===1,'Unexpected profile schema');
  checkFlags(profile.public);
  check(readFileSync(resolve(root,'play/release-profile.js'),'utf8')==='export const publicPractice='+JSON.stringify(profile.publicPractice)+';\n','Static practice profile does not match source');
  const manifest={schemaVersion:2,product:'panchatarka',profile:'production',sourceSha,runId,attempt,features:{...flags},files:inspect(root,2)};
  // Exclusive create: a prior receipt must never silently be resealed.
  writeFileSync(resolve(root,receiptName),JSON.stringify(manifest,null,2)+'\n',{flag:'wx'});
  return manifest;
}
export function verify(root,sourceSha,runId,attempt){
  root=resolve(root);
  const receipt=resolve(root,receiptName);
  check(lstatSync(receipt).isFile(),'Receipt is not a regular file');
  const m=JSON.parse(readFileSync(receipt,'utf8'));
  check((m.schemaVersion===2||(m.schemaVersion===1&&!sourceSha&&!runId&&!attempt))&&m.product==='panchatarka'&&m.profile==='production'&&sourcePattern.test(m.sourceSha),'Unexpected production receipt');
  check(!sourceSha||sourceSha===m.sourceSha,'Wrong source SHA');
  check(typeof m.runId==='string'&&/^\d+$/.test(m.runId)&&typeof m.attempt==='string'&&/^[1-9]\d*$/.test(m.attempt),'Invalid proof run identity');
  check(!runId||runId===m.runId,'Wrong proof run');
  check(!attempt||attempt===m.attempt,'Wrong proof attempt');
  checkFlags(m.features);
  check(canonical(m.files)===canonical(inspect(root,m.schemaVersion)),'Static artifact does not match receipt');
  return m;
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  const [mode,dir,sha,runId,attempt]=process.argv.slice(2);
  check(dir&&['seal','verify'].includes(mode),'Usage: web-production-receipt.mjs seal|verify directory [sourceSha]');
  const result=mode==='seal'?seal(dir,sha,runId,attempt):verify(dir,sha,runId,attempt);
  console.log(result.sourceSha);
}
