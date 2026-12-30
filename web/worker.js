import { init } from './engine/index.js';
const engine = (async()=>{
  const response=await fetch(new URL('./engine/PanchaWeb.wasm',import.meta.url));
  if(!response.ok) throw Error('Puzzle engine unavailable');
  const module=WebAssembly.compile(await response.arrayBuffer());
  return (await init({module,getImports:()=>({})})).exports;
})();
self.onmessage=async({data})=>{
  const {id,request}=data;
  try {const api=await engine;self.postMessage({id,result:JSON.parse(api.panchaWebRequest(JSON.stringify(request)))})}
  catch {self.postMessage({id,result:{error:'Puzzle engine unavailable. Reload this page.'}})}
};
engine.then(()=>self.postMessage({ready:true}),()=>self.postMessage({ready:false}));
