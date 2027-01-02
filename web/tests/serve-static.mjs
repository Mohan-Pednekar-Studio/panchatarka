// Test-only loopback static server; no Python or added dependencies.
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { dirname, resolve, sep, extname } from 'node:path';
import { fileURLToPath } from 'node:url';
const root=resolve(dirname(fileURLToPath(import.meta.url)),process.argv[2]==='--internal'?'../.build-work/internal-dist':'../dist');
const mime={'.html':'text/html; charset=utf-8','.css':'text/css; charset=utf-8','.js':'text/javascript; charset=utf-8','.mjs':'text/javascript; charset=utf-8','.wasm':'application/wasm','.json':'application/json','.png':'image/png'};
createServer(async(req,res)=>{
  try {
    if(req.method!=='GET'&&req.method!=='HEAD'){res.writeHead(405).end();return}
    const pathname=decodeURIComponent(new URL(req.url,'http://127.0.0.1').pathname);
    if(['/web','/play','/ios','/android','/web/index.html','/play/index.html','/ios/index.html','/android/index.html'].includes(pathname)){res.writeHead(302,{location:pathname.split('/').slice(0,2).join('/')+'/'}).end();return}
    const file=resolve(root,'.'+(pathname==='/'?'/index.html':['/play/','/web/','/ios/','/android/'].includes(pathname)?pathname+'index.html':pathname));
    if(!file.startsWith(root+sep)){res.writeHead(404).end();return}
    const body=await readFile(file);
    res.writeHead(200,{'content-type':mime[extname(file)]||'application/octet-stream','cache-control':'no-store'});
    res.end(req.method==='HEAD'?undefined:body);
  } catch {res.writeHead(404).end()}
}).listen(8812,'127.0.0.1');
