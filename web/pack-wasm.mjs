// Exact deterministic compiler artifact packaging for static hosts with a 25 MiB file limit.
import {readFileSync,writeFileSync,unlinkSync} from 'node:fs';
import {resolve} from 'node:path';
import {createHash} from 'node:crypto';
import {gzipSync,gunzipSync} from 'node:zlib';
export const maxAsset=25*1024*1024, stride=16*1024*1024, maxPayload=256*1024*1024;
const sha=bytes=>createHash('sha256').update(bytes).digest('hex');
export function splitPayload(gzip){
  const parts=[];
  for(let offset=0;offset<gzip.length;offset+=stride){
    const bytes=gzip.subarray(offset,Math.min(offset+stride,gzip.length));
    if(bytes.length>=maxAsset)throw Error('Static WASM asset exceeds hosting limit');
    parts.push({file:'payload-'+String(parts.length).padStart(3,'0')+'.bin',bytes:bytes.length,sha256:sha(bytes)});
  }
  if(parts.length<1||parts.length>32)throw Error('WASM payload part count unsupported');
  return parts;
}
export function packWasm(root,fileName='PanchaWeb.wasm'){
  if(!['PanchaWeb.wasm','PanchaInternalWeb.wasm'].includes(fileName))throw Error('Unexpected native WASM name');
  const path=resolve(root,fileName);
  const source=readFileSync(path);
  if(source.length<8||source.length>maxPayload||!source.subarray(0,4).equals(Buffer.from([0,97,115,109])))throw Error('Invalid native WASM');
  const gzip=gzipSync(source,{level:9});
  if(gzip.length>maxPayload||gzip.length<10||gzip[0]!==0x1f||gzip[1]!==0x8b||gzip.readUInt32LE(4)!==0||(gzip[3]&8)!==0)throw Error('Invalid/non-deterministic gzip WASM');
  const roundTrip=gunzipSync(gzip,{maxOutputLength:source.length});
  if(!source.equals(roundTrip))throw Error('Compressed WASM does not match compiler output');
  const parts=splitPayload(gzip);
  for(let i=0;i<parts.length;i++)writeFileSync(resolve(root,parts[i].file),gzip.subarray(i*stride,i*stride+parts[i].bytes),{flag:'wx'});
  const metadata={encoding:'gzip',sourceBytes:source.length,sourceSha256:sha(source),compressedBytes:gzip.length,parts};
  writeFileSync(resolve(root,'wasm-payload.json'),JSON.stringify(metadata,null,2)+'\n',{flag:'wx'});
  unlinkSync(path);
  return metadata;
}
