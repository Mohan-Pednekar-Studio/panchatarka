import { loadWasm } from './wasm-payload.js';
const engine = (async()=>{
  // Dynamic import lets startup report module-load failures rather than silently disable play.
  const { init }=await import('./engine/index.js');
  const result=(await init({module:loadWasm(),getImports:()=>({})})).exports;
  if(typeof result?.panchaWebRequest!=='function') throw Error('Puzzle engine bridge export missing');
  return result;
})();
self.onmessage=async({data})=>{
  const {id,request}=data;
  try {const api=await engine;self.postMessage({id,result:JSON.parse(api.panchaWebRequest(JSON.stringify(request)))})}
  catch {self.postMessage({id,result:{error:'Puzzle engine unavailable. Reload this page.'}})}
};
engine.then(()=>self.postMessage({ready:true}),error=>{
  console.error('PanchaTarka engine startup failed:',error);
  self.postMessage({ready:false});
});
