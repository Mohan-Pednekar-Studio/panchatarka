import { publicPractice } from './release-profile.js';
const $=id=>document.getElementById(id);
const catalog={magic:['Bhadra Ganita','Use each number once; every row, column and both diagonals must reach the target.'],pandiagonal:['Sarvatobhadra','Use 1–16 once; each row, column and wrapping diagonal must total 34.'],knight:['Turagapada','Fill each number once. Consecutive numbers must be a knight’s move apart (two squares and one at right angles).'],loop:['Pulli Kolam','Join every dot into one connected network without a cycle. A clue tells how many joins touch its dot. Tap an edge to cycle joined, separated, unknown.'],hunt:['Aadu Puli Attam','Select a tiger, then a legal destination. Jump over a goat to capture it; the defender responds automatically. Capture one more goat within the remaining turns.'],relay:['Pallanguzhi','Choose a highlighted pit in your row. Seeds relay around the board and the opponent responds automatically. Reach the additional seed target.'],mill:['Navakankari','Place one stone at a legal intersection. Form three along one completed marked line; diagonal lines do not count.']};
// One notice per page launch; no save, session flag, or internal route state.
const launchNotice=$('launch-notice');
let launchDismissed=false;
launchNotice.addEventListener('close',()=>{
  launchDismissed=true;
  document.querySelector('main').hidden=false;
  document.querySelector('main').inert=false;
  $('family').focus();
});
launchNotice.showModal();
const worker=new Worker(new URL('./worker.js',import.meta.url),{type:'module'});
let ready=false,busy=false,board=null,selected=null,seq=0,active=null,pending=null;
function refreshDifficulty(){const chosen=$('difficulty').value;$('difficulty').replaceChildren();for(const band of publicPractice[$('family').value]||[]){const option=document.createElement('option');option.value=band;option.textContent=band[0].toUpperCase()+band.slice(1);$('difficulty').append(option)}if(publicPractice[$('family').value]?.includes(chosen))$('difficulty').value=chosen}
$('family').addEventListener('change',refreshDifficulty);refreshDifficulty();
// Search existing catalogue labels locally. A query never changes the selected
// family, active board, difficulty or save; choosing a result is an explicit
// equivalent of selecting that same existing family in the chooser.
function searchTerms(value){
  return value.normalize('NFKD').toLocaleLowerCase(navigator.language||document.documentElement.lang)
    .replace(/\p{M}/gu,'').replace(/['’]/g,'').split(/[\s\p{P}\p{S}]+/u).filter(Boolean);
}
function renderFamilySearch(){
  const query=$('puzzle-search').value,terms=searchTerms(query),results=$('search-matches');
  $('clear-search').disabled=query.length===0;
  $('search-results').hidden=terms.length===0;
  results.replaceChildren();
  if(!terms.length){$('search-count').textContent='';return}
  const matches=Array.from($('family').options).filter(option=>{
    const haystack=searchTerms([option.textContent,option.dataset.regional,option.dataset.alias,option.dataset.category].join(' ')).join(' ');
    return terms.every(term=>haystack.includes(term));
  });
  $('search-count').textContent=matches.length?`${matches.length} matching puzzle ${matches.length===1?'family':'families'}`:'No matching puzzles';
  for(const option of matches){
    const item=document.createElement('li');
    const name=`${option.textContent} · ${option.dataset.regional}`;
    item.append(button(name,`Choose ${name}`,()=>{
      if(!launchDismissed||busy)return;
      $('family').value=option.value;
      refreshDifficulty();
      $('puzzle-search').value='';renderFamilySearch();$('family').focus();
    },busy));
    results.append(item);
  }
}
$('puzzle-search').addEventListener('input',renderFamilySearch);
$('clear-search').addEventListener('click',()=>{$('puzzle-search').value='';renderFamilySearch();$('puzzle-search').focus()});
renderFamilySearch();

const storageKey=(family,band)=>`panchatarka.web.practice.v1.${family}.${band}`;
function setStatus(text){$('status').textContent=text}
function button(text,label,click,disabled=false){const b=document.createElement('button');b.type='button';b.textContent=text;if(label)b.setAttribute('aria-label',label);b.disabled=disabled;b.addEventListener('click',click);return b}
function newSeed(){const words=crypto.getRandomValues(new Uint32Array(2));return ((BigInt(words[0])<<32n)|BigInt(words[1])).toString()}
function send(request,opening=false){if(!launchDismissed||!ready||busy)return;busy=true;pending={id:++seq,request,opening};worker.postMessage({id:seq,request});setStatus(opening?'Preparing puzzle…':'Applying move…');render()}
function requestOpen(family,difficulty,fresh=false){if(!launchDismissed||!ready||busy)return;let snapshot=null;try{snapshot=localStorage.getItem(storageKey(family,difficulty))}catch{setStatus('Local storage is unavailable. Practice was not replaced.');return}
  if(fresh&&snapshot!==null&&!confirm('Replace this saved practice with a new puzzle?'))return;
  send({action:fresh?'new':'open',family,difficulty,seed:newSeed(),snapshot:fresh?null:snapshot},true);
}
function action(action,fields={}){if(!board||!active)return;send({action,family:active.family,difficulty:active.difficulty,...fields})}
worker.addEventListener('message',({data})=>{
  if('ready' in data){ready=data.ready;setStatus(ready?'Choose a puzzle.':'Puzzle engine unavailable. Reload this page.');render();return}
  if(!pending||pending.id!==data.id)return;
  const operation=pending;pending=null;busy=false;
  if(data.result.error||!data.result.board){setStatus(data.result.error||'Puzzle unavailable');render();return}
  const next=data.result.board;
  if(next.family!==operation.request.family||next.difficulty!==operation.request.difficulty){setStatus('Puzzle identity changed. Reload before continuing.');ready=false;render();return}
  // A failed browser save is never represented as durable. The in-memory board
  // remains playable and may be saved on a later successful edit.
  let saved=true;try{localStorage.setItem(storageKey(next.family,next.difficulty),next.snapshot)}catch{saved=false}
  if(operation.opening)selected=null;
  board=next;active={family:next.family,difficulty:next.difficulty};
  if(board.status!=='playing')selected=null;
  setStatus(saved?(board.status==='won'?'Solved!':board.status==='failed'?'Try Undo or start a new puzzle.':''):'Progress is not saved. Browser storage is unavailable.');render();
});
worker.addEventListener('error',event=>{console.error('PanchaTarka worker failed:',event.message);ready=false;busy=false;setStatus('Puzzle engine unavailable. Reload this page.');render()});
$('chooser').addEventListener('submit',e=>{e.preventDefault();requestOpen($('family').value,$('difficulty').value)});
$('new').addEventListener('click',()=>requestOpen($('family').value,$('difficulty').value,true));
$('undo').addEventListener('click',()=>action('undo'));

function render(){
  $('open').disabled=!ready||busy; $('new').disabled=!ready||busy; $('family').disabled=busy; $('difficulty').disabled=busy;
  for(const result of $('search-matches').querySelectorAll('button'))result.disabled=busy;
  $('game').hidden=!board;if(!board)return;
  $('title').textContent=`${catalog[board.family][0]} · ${board.difficulty[0].toUpperCase()+board.difficulty.slice(1)}`;
  $('rules').textContent=catalog[board.family][1];$('board').replaceChildren();$('inputs').replaceChildren();
  $('undo').disabled=!ready||busy||!board.canUndo;
  const locked=!ready||busy||board.status!=='playing';
  if(board.entries)numberBoard(locked);else if(board.family==='loop')loopBoard(locked);else if(board.family==='relay')relayBoard(locked);else graphBoard(locked);
}
function numberBoard(locked){
  const container=$('board');container.className='number-board';container.style.setProperty('--columns',board.size);
  $('progress').textContent=(board.target?`Target ${board.target} · `:'')+`${board.entries.filter(v=>v!==null).length}/${board.entries.length} filled`;
  board.entries.forEach((entry,i)=>{const given=board.givens[i]!==null;const b=button(entry??' ',`Row ${Math.floor(i/board.size)+1}, column ${i%board.size+1}, ${entry??'empty'}${given?', given':''}`,()=>{selected=i;render()},locked||given);b.className='cell';if(given)b.classList.add('given');if(i===selected){b.classList.add('selected');b.setAttribute('aria-pressed','true')}if(board.conflicts.includes(i)){b.classList.add('conflict');b.setAttribute('aria-label',`${b.getAttribute('aria-label')}, conflict`)}container.append(b)});
  for(const value of board.symbols)$('inputs').append(button(value,`Enter ${value}`,()=>action('enter',{index:selected,value}),locked||selected===null));
  $('inputs').append(button('Erase','Erase selected cell',()=>action('enter',{index:selected,value:null}),locked||selected===null));
}
const svgNS='http://www.w3.org/2000/svg';
function graph(){const c=$('board');c.className='graph';const svg=document.createElementNS(svgNS,'svg');svg.setAttribute('viewBox','0 0 100 100');svg.setAttribute('aria-hidden','true');c.append(svg);return [c,svg]}
function line(svg,a,b,color='currentColor',dash=''){const l=document.createElementNS(svgNS,'line');for(const [k,v] of Object.entries({x1:a[0],y1:a[1],x2:b[0],y2:b[1],stroke:color,'stroke-width':.7,'stroke-dasharray':dash}))l.setAttribute(k,v);svg.append(l)}
function place(c,el,pt){el.style.left=`${pt[0]}%`;el.style.top=`${pt[1]}%`;c.append(el)}
function loopBoard(locked){
  const [c,svg]=graph();const points=board.clues.map((_,i)=>[12+(i%board.size)*76/(board.size-1),12+Math.floor(i/board.size)*76/(board.size-1)]);
  $('progress').textContent=`${board.links.filter(x=>x!==null).length}/${board.links.length} gaps decided`;
  board.edges.forEach((e,i)=>{const a=points[e.from],b=points[e.to],v=board.links[i];line(svg,a,b,v===true?'var(--accent)':'currentColor',v===null?'2 2':'');const title=`Edge ${e.from+1}–${e.to+1}, ${v===null?'unknown':v?'joined':'separated'}`;const control=button(v===null?'?':v?'✓':'×',title,()=>action('cycle',{index:i}),locked||board.fixed[i]!==null);control.className='edge';place(c,control,[(a[0]+b[0])/2,(a[1]+b[1])/2]);$('inputs').append(button(`${e.from+1}–${e.to+1} ${v===null?'?':v?'✓':'×'}`,title,()=>action('cycle',{index:i}),locked||board.fixed[i]!==null))});
  points.forEach((pt,i)=>{const dot=document.createElement('span');dot.className='node';dot.textContent=board.clues[i]??'·';dot.setAttribute('aria-label',`Dot ${i+1}, ${board.clues[i]===null?'no clue':board.clues[i]+' joins'}`);place(c,dot,pt)});
}
function huntPoints(){const out=[[50,7]];for(const [f,outer] of [[.57,true],[.72,true],[.86,true],[1,false]]){const y=7+86*f;const ray=[.08,.36,.64,.92].map(x=>50+(7+86*x-50)*f);for(const x of outer?[7,...ray,93]:ray)out.push([x,y])}return out}
function millPoints(){const pts=[];for(const r of [43,28,14])for(const [x,y] of [[-1,-1],[0,-1],[1,-1],[1,0],[1,1],[0,1],[-1,1],[-1,0]])pts.push([50+x*r,50+y*r]);return pts}
function graphBoard(locked){const hunt=board.family==='hunt';const points=hunt?huntPoints():millPoints();const [c,svg]=graph();for(const e of board.edges)line(svg,points[e.from],points[e.to]);
  $('progress').textContent=`${board.remaining} ${hunt?'hunter turns':'placements'} remaining`;
  const legal=hunt?board.moves.filter(m=>m.from===selected).map(m=>m.to):board.legal;
  const selectPoint=i=>{if(hunt&&board.player.includes(i)){selected=i;render()}else if(hunt&&legal.includes(i)){action('move',{from:selected,to:i});selected=null}else if(!hunt&&legal.includes(i))action('play',{index:i})};
  points.forEach((pt,i)=>{const player=board.player.includes(i),opponent=board.opponent.includes(i),allowed=legal.includes(i)||(hunt&&player),label=`Point ${i+1}, ${player?(hunt?'tiger':'your stone'):opponent?(hunt?'goat':'opponent stone'):'empty'}`;const b=button(player?(hunt?'T':'●'):opponent?(hunt?'G':'◆'):'·',label,()=>selectPoint(i),locked||!allowed);b.className=`point${player?' player':opponent?' opponent':''}${legal.includes(i)?' legal':''}${selected===i?' selected':''}`;place(c,b,pt)});
  if(hunt){for(const i of board.player)$('inputs').append(button(`Tiger ${i+1}`,`Select tiger at point ${i+1}`,()=>selectPoint(i),locked));for(const i of legal)$('inputs').append(button(`To ${i+1}`,`Move to point ${i+1}`,()=>selectPoint(i),locked))}else for(const i of legal)$('inputs').append(button(`Point ${i+1}`,`Place at point ${i+1}`,()=>selectPoint(i),locked));
}
function relayBoard(locked){const c=$('board');c.className='pits';c.style.setProperty('--columns',7);$('progress').textContent=`${board.collected}/${board.target} seeds · ${board.remaining} turns remaining`;for(const i of [13,12,11,10,9,8,7,0,1,2,3,4,5,6]){const b=button(board.pits[i],`${i<7?'Your':'Opponent'} pit ${i+1}, ${board.pits[i]} seeds`,()=>action('play',{index:i}),locked||!board.legal.includes(i));c.append(b)}for(const i of board.legal)$('inputs').append(button(`Pit ${i+1}`,`Sow from pit ${i+1}, ${board.pits[i]} seeds`,()=>action('play',{index:i}),locked));}
render();
