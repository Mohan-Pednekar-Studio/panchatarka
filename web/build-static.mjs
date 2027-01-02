import { cpSync, mkdirSync, readdirSync, readFileSync, writeFileSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { packWasm } from './pack-wasm.mjs';
import { assembleShell } from './assemble-static-shell.mjs';
const web=path.dirname(fileURLToPath(import.meta.url));
const internal=process.argv[2]==='--internal';
if(process.argv.length>2&&!internal)throw Error('Unknown static build profile');
const generated=path.join(web,`.build-work/${internal?'internal-wasm':'wasm'}/.build/plugins/PackageToJS/outputs/Package`);
const dist=path.join(web,internal?'.build-work/internal-dist':'dist'),game=path.join(dist,'play'),engine=path.join(game,'engine');
const wasmName=internal?'PanchaInternalWeb.wasm':'PanchaWeb.wasm';
if(existsSync(dist))throw Error('Use a fresh build directory; do not mix old artifacts');
mkdirSync(engine,{recursive:true});
assembleShell(dist,{internal});
cpSync(generated,engine,{recursive:true});
for(const name of ['index.js',wasmName,'package.json'])if(!existsSync(path.join(engine,name)))throw Error(`Missing engine ${name}`);
// Same generated Swift WASI shim as the existing game. Ship it locally,
// because import maps do not apply to modules loaded inside a web worker.
execFileSync('npm',['install','--prefix',engine,'--ignore-scripts','--omit=dev','--no-audit','--no-fund'],{stdio:'inherit'});
const vendor=path.join(engine,'vendor/browser_wasi_shim/dist');mkdirSync(vendor,{recursive:true});
cpSync(path.join(engine,'node_modules/@bjorn3/browser_wasi_shim/dist'),vendor,{recursive:true});
const shim=path.join(vendor,'index.js');if(!existsSync(shim))throw Error('Missing WASI shim');
function rewrite(dir){for(const e of readdirSync(dir,{withFileTypes:true})){if(['node_modules','vendor'].includes(e.name))continue;const file=path.join(dir,e.name);if(e.isDirectory())rewrite(file);else if(/\.(m?js)$/.test(e.name)){let text=readFileSync(file,'utf8');let rel=path.relative(path.dirname(file),shim).replaceAll('\\','/');if(!rel.startsWith('.'))rel='./'+rel;text=text.replace(/(['"])@bjorn3\/browser_wasi_shim\1/g,(_,q)=>q+rel+q);if(/['"]@bjorn3\/browser_wasi_shim(?:\/|['"])/.test(text))throw Error('Unresolved bare WASI import');writeFileSync(file,text)}}}
rewrite(engine);
// Keep build dependencies outside the release artifact.
import { rmSync } from 'node:fs';
rmSync(path.join(engine,'node_modules'),{recursive:true,force:true});
for(const name of ['package.json','package-lock.json'])rmSync(path.join(engine,name),{force:true});
const payload=packWasm(engine,wasmName);
console.log('Exact native WASM '+payload.sourceBytes+' bytes · SHA256 '+payload.sourceSha256+'; gzip '+payload.compressedBytes+' bytes in '+payload.parts.length+' static asset(s)');
console.log('Static solo artifact:',dist);
