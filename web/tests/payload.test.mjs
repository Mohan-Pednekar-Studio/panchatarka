import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync,writeFileSync,readFileSync,existsSync,rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { packWasm,splitPayload,stride,maxAsset } from '../pack-wasm.mjs';
import { loadWasm } from '../wasm-payload.js';
const wasm=Buffer.from([0,97,115,109,1,0,0,0]);
test('deterministic exact WASM gzip packaging, raw removal and hosting part bounds',()=>{
 const a=mkdtempSync(join(tmpdir(),'pancha-payload-')),b=mkdtempSync(join(tmpdir(),'pancha-payload-'));
 try {
   for(const root of [a,b])writeFileSync(join(root,'PanchaWeb.wasm'),wasm);
   assert.deepEqual(packWasm(a),packWasm(b));
   assert.equal(existsSync(join(a,'PanchaWeb.wasm')),false);
   assert.deepEqual(readFileSync(join(a,'payload-000.bin')),readFileSync(join(b,'payload-000.bin')));
   const parts=splitPayload(Buffer.alloc(stride*2+1));
   assert.deepEqual(parts.map(p=>p.bytes),[stride,stride,1]);assert.ok(parts.every(p=>p.bytes<maxAsset));
 }finally{for(const root of [a,b])rmSync(root,{recursive:true,force:true})}
});
test('loader returns a real WASM Response and fails closed for malformed or tampered parts',async()=>{
 const root=mkdtempSync(join(tmpdir(),'pancha-payload-loader-'));const previous=globalThis.fetch;
 try{
   writeFileSync(join(root,'PanchaWeb.wasm'),wasm);packWasm(root);
   let mutate=false;
   globalThis.fetch=async url=>{const name=new URL(url).pathname.split('/').at(-1);const bytes=readFileSync(join(root,name));if(mutate&&name.endsWith('.bin'))bytes[0]^=1;return new Response(bytes)};
   const response=await loadWasm();assert.equal(response.headers.get('content-type'),'application/wasm');
   assert.deepEqual(Buffer.from(await response.arrayBuffer()),wasm);
   const compiled=await WebAssembly.compileStreaming(loadWasm());assert.ok(compiled instanceof WebAssembly.Module);
   mutate=true;await assert.rejects(async()=>{await (await loadWasm()).arrayBuffer()},/integrity check/);
   mutate=false;const manifestPath=join(root,'wasm-payload.json');const m=JSON.parse(readFileSync(manifestPath));m.parts[0].file='other.bin';writeFileSync(manifestPath,JSON.stringify(m));await assert.rejects(loadWasm(),/Invalid .*payload inventory/);
 }finally{globalThis.fetch=previous;rmSync(root,{recursive:true,force:true})}
});
