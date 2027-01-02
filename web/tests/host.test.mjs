import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import { fileURLToPath } from 'node:url';
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import test from 'node:test';
const binary=fileURLToPath(new URL('../.build-work/host/.build/release/PanchaWeb',import.meta.url));
function start(){const child=spawn(binary,[],{stdio:['pipe','pipe','inherit']});const lines=createInterface({input:child.stdout});const it=lines[Symbol.asyncIterator]();return {async request(q){child.stdin.write(JSON.stringify(q)+'\n');const {done,value}=await it.next();assert.ok(!done,'engine must answer');return JSON.parse(value)},close(){child.stdin.end();lines.close();child.kill()}}}
const families=['magic','pandiagonal','hunt','loop','knight','relay','mill'];
const bandsFor=family=>JSON.parse(readFileSync(new URL('../../config/release-profiles.json',import.meta.url),'utf8')).publicPractice[family];
function comparable(b){const {canUndo,snapshot,...visible}=b;return visible}
// Snapshot seeds are UInt64 JSON numbers, which JSON.parse cannot compare
// exactly above 2^53. Compare canonical raw integer lexemes independently.
function exactIdentity(b){
  const raw=Buffer.from(b.snapshot,'base64').toString('utf8');
  function integer(key){
    const keys=[...raw.matchAll(new RegExp('"'+key+'"\\s*:', 'g'))];
    const values=[...raw.matchAll(new RegExp('"'+key+'"\\s*:\\s*(0|[1-9][0-9]*)(?=\\s*[,}])','g'))];
    assert.equal(keys.length,1);assert.equal(values.length,1);
    const value=values[0][1];assert.ok(BigInt(value)<=18446744073709551615n);
    return value;
  }
  return {seed:integer('seed'),recipe:integer('recipeVersion')};
}

function actionFor(b){if(b.entries){const index=b.givens.findIndex(v=>v===null);assert.ok(index>=0);return {action:'enter',index,value:b.symbols.find(v=>b.givens.includes(v))??b.symbols[0]}}
if(b.family==='loop'){const index=b.fixed.findIndex(v=>v===null);assert.ok(index>=0);return {action:'cycle',index}}
if(b.family==='hunt'){assert.ok(b.moves.length);return {action:'move',...b.moves[0]}}
assert.ok(b.legal.length);return {action:'play',index:b.legal[0]}}
async function generate(e,family,difficulty){for(const seed of [42,1,314,19,20,21,22,23]){const q=await e.request({action:'new',family,difficulty,seed:String(seed)});if(q.board)return q.board}throw Error(`No qualified board for ${family}/${difficulty}`)}

test('all seven real practice families in every supported public band accepts visible moves and replay input-only local saves', {timeout:180000},async()=>{const e=start();try{for(const family of families)for(const difficulty of bandsFor(family)){const b=await generate(e,family,difficulty);assert.equal(b.family,family);assert.equal(b.difficulty,difficulty);assert.equal(b.status,'playing');assert.ok(b.snapshot);assert.doesNotMatch(Buffer.from(b.snapshot,'base64').toString(),/"solution"|"reward"|"account"/);
 const wrong=await e.request({family,difficulty,action:'enter',index:-1,value:99});assert.ok(wrong.error);
 const a=actionFor(b),m=await e.request({family,difficulty,...a});assert.ok(m.board,`${family}/${difficulty}: ${m.error}`);assert.notDeepEqual(comparable(m.board),comparable(b));
 const replay=await e.request({action:'open',family,difficulty,snapshot:m.board.snapshot});assert.ok(replay.board);assert.deepEqual(comparable(replay.board),comparable(m.board));
 const mismatch=await e.request({action:'open',family,difficulty:difficulty==='easy'?'beginner':'easy',snapshot:m.board.snapshot});assert.match(mismatch.error,/Saved practice/);
 const corrupt=await e.request({action:'open',family,difficulty,snapshot:'unreadable'});assert.match(corrupt.error,/Saved practice/);
 // Even after replay, Restart restores the exact accepted seed/recipe and
 // original visible board, resets all inputs and makes the old move non-undoable.
 const other=families.find(f=>f!==family);
 const wrongRestart=await e.request({action:'restart',family:other,difficulty});assert.ok(wrongRestart.error);
 const reset=await e.request({action:'restart',family,difficulty});assert.ok(reset.board,reset.error);
 assert.deepEqual(comparable(reset.board),comparable(b));
 assert.deepEqual(JSON.parse(Buffer.from(reset.board.snapshot,'base64')),JSON.parse(Buffer.from(b.snapshot,'base64')));
 assert.deepEqual(exactIdentity(reset.board),exactIdentity(b));
 assert.equal(reset.board.canUndo,false);
 assert.ok((await e.request({action:'undo',family,difficulty})).error);
 const resetReplay=await e.request({action:'open',family,difficulty,snapshot:reset.board.snapshot});assert.ok(resetReplay.board);
 assert.deepEqual(comparable(resetReplay.board),comparable(b));
 assert.deepEqual(exactIdentity(resetReplay.board),exactIdentity(b));
 console.log(`${family}/${difficulty}: generate → legal move → replay → same-puzzle restart verified`);
}}finally{e.close()}});

test('visible 3×3 magic clues permit an actual solved state without hidden answer', {timeout:60000},async()=>{const e=start();try{const family='magic',difficulty='beginner',b=await generate(e,family,difficulty);assert.equal(b.size,3);const square=[8,1,6,3,5,7,4,9,2];const candidates=[];for(let reflect=0;reflect<2;reflect++)for(let rotation=0;rotation<4;rotation++){const values=Array(9);for(let i=0;i<9;i++){let r=Math.floor(i/3),c=i%3;if(reflect)c=2-c;for(let t=0;t<rotation;t++)[r,c]=[c,2-r];values[r*3+c]=square[i]}candidates.push(values)}const solutions=candidates.filter(values=>b.givens.every((v,i)=>v===null||v===values[i]));assert.equal(solutions.length,1);let current=b;for(let i=0;i<9;i++)if(b.givens[i]===null){const next=await e.request({action:'enter',family,difficulty,index:i,value:solutions[0][i]});assert.ok(next.board);current=next.board}assert.equal(current.status,'won');assert.equal(current.canUndo,false);const replay=await e.request({action:'open',family,difficulty,snapshot:current.snapshot});assert.equal(replay.board.status,'won');const reset=await e.request({action:'restart',family,difficulty});assert.equal(reset.board.status,'playing');assert.deepEqual(comparable(reset.board),comparable(b));assert.equal(reset.board.canUndo,false)}finally{e.close()}});

test('public restart preserves an accepted UInt64 seed above JS integer precision exactly',async()=>{
 const e=start();try{
  const family='magic',difficulty='beginner',seed='9007199254740993';
  const generated=await e.request({action:'new',family,difficulty,seed});
  assert.ok(generated.board,generated.error);
  const b=generated.board;
  assert.deepEqual(exactIdentity(b),{seed,recipe:'2'});
  const changed=await e.request({family,difficulty,...actionFor(b)});assert.ok(changed.board,changed.error);
  assert.deepEqual(exactIdentity(changed.board),exactIdentity(b));
  const restarted=await e.request({action:'restart',family,difficulty});assert.ok(restarted.board,restarted.error);
  assert.deepEqual(exactIdentity(restarted.board),exactIdentity(b));
  assert.deepEqual(comparable(restarted.board),comparable(b));
  assert.equal(restarted.board.canUndo,false);
  const reopened=await e.request({action:'open',family,difficulty,snapshot:restarted.board.snapshot});assert.ok(reopened.board,reopened.error);
  assert.deepEqual(exactIdentity(reopened.board),exactIdentity(b));
 }finally{e.close()}
});
