import {spawn} from 'node:child_process';
import {createInterface} from 'node:readline';
import {fileURLToPath} from 'node:url';
import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
import test from 'node:test';

const binary=fileURLToPath(new URL('../.build-work/internal-host/.build/release/PanchaInternalWeb',import.meta.url));
const manifest=JSON.parse(readFileSync(new URL('../../config/puzzle-catalogue.json',import.meta.url),'utf8'));
function start(){
  const child=spawn(binary,[],{stdio:['pipe','pipe','inherit']});
  const lines=createInterface({input:child.stdout});const stream=lines[Symbol.asyncIterator]();
  return {async request(q){child.stdin.write(JSON.stringify(q)+'\n');const {done,value}=await stream.next();assert.ok(!done,'engine must answer');return JSON.parse(value)},close(){child.stdin.end();lines.close();child.kill()}};
}
function visual(b){const {snapshot,canUndo,...rest}=b;return rest}
function actionFor(b){
  if(b.entries){
    const geometry=b[b.type],index=geometry.givens.indexOf(null);
    assert.ok(index>=0);
    return {action:'enter',index,value:geometry.symbols?.[0]??1};
  }
  if(b.links){
    const index=b.loop.fixed.indexOf(null);assert.ok(index>=0);return {action:'cycle',index};
  }
  if(b.moves.length)return {action:'move',...b.moves[0]};
  assert.ok(b.legal.length);return {action:'play',index:b.legal[0]};
}

test('the isolated internal browser uses every family and band from the native portable catalogue',{timeout:180000},async()=>{
  const e=start();try{
    const {catalogue}=await e.request({action:'catalogue'});
    assert.deepEqual(catalogue.map(f=>f.id),manifest.families.map(f=>f.id));
    assert.equal(catalogue.length,14);assert.equal(catalogue.flatMap(f=>f.bands).length,41);
    assert.deepEqual(catalogue.find(f=>f.id==='pretwa').searchAliases,['Bihar']);
    assert.deepEqual(catalogue.find(f=>f.id==='dashGuti').searchAliases,['Varanasi']);
    assert.deepEqual(catalogue.find(f=>f.id==='pretwa').categories,['Strategy']);
    assert.deepEqual(catalogue.find(f=>f.id==='magic').searchAliases,[]);
    for(const f of catalogue){
      const expected=manifest.families.find(x=>x.id===f.id);
      assert.deepEqual(f.bands,expected.publicBands??expected.internalBands,`Exact product band contract: ${f.id}`);
      assert.ok(f.name&&f.regional&&f.description);
      for(const difficulty of f.bands){
        const family=f.id;let initial;
        for(const seed of [42,1,314,19,20,21,22,23,12648430]){
          const q=await e.request({action:'new',family,difficulty,seed:String(seed)});
          if(q.board){initial=q.board;break}
        }
        assert.ok(initial,`${family}/${difficulty} generated`);
        assert.equal(initial.status,'playing');assert.equal(initial.family,family);assert.equal(initial.difficulty,difficulty);
        const raw=JSON.parse(Buffer.from(initial.snapshot,'base64').toString());
        assert.deepEqual(Object.keys(raw).sort(),['difficulty','family','input','recipe','schema','seed','version']);
        assert.ok(!JSON.stringify(initial).includes('"solution"'));
        const freshReset=await e.request({action:'restart',family,difficulty});
        assert.ok(freshReset.board,`Fresh restart ${family}/${difficulty}: ${freshReset.error}`);
        assert.deepEqual(freshReset.board,initial);

        if(family==='pretwa')assert.equal(initial.leap.rings.length,3);
        if(family==='baghBandi')assert.equal(initial.tiger.goats.length,initial.tiger.points.length);
        const invalid=await e.request({action:'enter',family,difficulty,index:-1,value:999});assert.ok(invalid.error);
        const change=await e.request({family,difficulty,...actionFor(initial)});
        assert.ok(change.board,`${family}/${difficulty}: ${change.error}`);
        assert.notDeepEqual(visual(change.board),visual(initial));
        if(family==='meru'){
          const erased=await e.request({action:'enter',family,difficulty,index:actionFor(initial).index,value:null});
          assert.ok(erased.board,erased.error);
          assert.deepEqual(visual(erased.board),visual(initial));
          assert.equal(erased.board.snapshot,initial.snapshot);
          assert.equal(erased.board.canUndo,true);
          const resetAtStart=await e.request({action:'restart',family,difficulty});
          assert.deepEqual(resetAtStart.board,initial);
          assert.ok((await e.request({action:'undo',family,difficulty})).error);
        }

        const reopened=await e.request({action:'open',family,difficulty,snapshot:change.board.snapshot});
        assert.deepEqual(visual(reopened.board),visual(change.board));
        const wrong=catalogue.find(x=>x.id!==family);
        const crossed=await e.request({action:'open',family:wrong.id,difficulty:wrong.bands[0],snapshot:change.board.snapshot});
        assert.match(crossed.error,/Saved practice/);
        const corrupted=await e.request({action:'open',family,difficulty,snapshot:'Not a record'});
        assert.match(corrupted.error,/Saved practice/);
        const wrongRestart=await e.request({action:'restart',family:wrong.id,difficulty:wrong.bands[0]});assert.ok(wrongRestart.error);
        const reset=await e.request({action:'restart',family,difficulty});
        assert.ok(reset.board,`Restart ${family}/${difficulty}: ${reset.error}`);
        assert.deepEqual(visual(reset.board),visual(initial));
        assert.deepEqual(JSON.parse(Buffer.from(reset.board.snapshot,'base64')),raw);
        assert.equal(reset.board.canUndo,false);
        assert.ok((await e.request({action:'undo',family,difficulty})).error);
        const resetReplay=await e.request({action:'open',family,difficulty,snapshot:reset.board.snapshot});
        assert.deepEqual(visual(resetReplay.board),visual(initial));
        console.log(`${family}/${difficulty}: exact portable generation, edit, replay, restart and isolation`);
      }
    }
  }finally{e.close()}
});
