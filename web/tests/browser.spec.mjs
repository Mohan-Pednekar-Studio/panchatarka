import { test, expect } from '@playwright/test';
const names={magic:'Bhadra Ganita',pandiagonal:'Sarvatobhadra',hunt:'Aadu Puli Attam',loop:'Pulli Kolam',knight:'Turagapada',relay:'Pallanguzhi',mill:'Navakankari'};
const families=Object.keys(names);
// Do not count focus/selection or transient busy/disabled state as a gameplay move.
const movedPosition=({text,progress,controls})=>({text,progress,controls:controls.map(({label,text})=>({label,text}))});
// Compare the same visible rendering and each positional accessible button label on both launches.
// innerText uses layout line breaks; toHaveText defaults to concatenated DOM textContent.
async function boardEvidence(page){const board=page.locator('#board');return {text:await board.innerText(),progress:await page.locator('#progress').innerText(),controls:await board.getByRole('button').evaluateAll(buttons=>buttons.map(b=>({label:b.getAttribute('aria-label'),text:b.innerText,disabled:b.disabled})))};}
async function dismissLaunch(page){
  const notice=page.getByRole('dialog',{name:'Web preview'});
  await expect(notice).toBeVisible();
  await expect(notice).toContainText('This web version is for exploration and testing only. It may be discontinued after the official App Store and Google Play launch. Your progress may not transfer to the official apps.');
  await expect(notice.getByRole('button',{name:'Continue'})).toBeFocused();
  await expect(page.locator('main')).toHaveAttribute('inert','');
  await expect(page.locator('main')).not.toBeVisible();
  await expect(page.getByRole('combobox',{name:'Puzzle',exact:true})).toHaveCount(0);
  await page.keyboard.press('Tab');
  await expect(page.locator('main :focus')).toHaveCount(0);
  await notice.getByRole('button',{name:'Continue'}).click();
  await expect(notice).not.toBeVisible();
  await expect(page.locator('main')).not.toHaveAttribute('inert','');
  await expect(page.locator('main')).toBeVisible();
  await expect(page.getByRole('combobox',{name:'Puzzle',exact:true})).toBeFocused();
}
async function choose(page,family,difficulty='beginner'){
  await page.getByRole('combobox',{name:'Puzzle',exact:true}).selectOption(family);await page.getByRole('combobox',{name:'Difficulty',exact:true}).selectOption(difficulty);
  await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled({timeout:60000});
  // Generation can exhaust a seed; retry the actual visible action with a new seed.
  for(let attempt=0;attempt<4;attempt++){
    await page.getByRole('button',{name:'Play / resume'}).click();await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled({timeout:60000});
    if((await page.locator('#status').textContent()).includes('could not be prepared'))continue;
    await expect(page.getByRole('region',{name:'Puzzle',exact:true})).toBeVisible();await expect(page.locator('#title')).toHaveText(names[family]+' · '+difficulty[0].toUpperCase()+difficulty.slice(1));await expect(page.getByRole('dialog',{name:'Web preview'})).not.toBeVisible();return;
  }
  throw Error(`No qualified ${family} puzzle`);
}
test('actual static engine opens all seven families, uses visible controls, persists and reloads',async({page})=>{
 page.on('console',message=>{if(message.type()==='error'||message.type()==='warning')console.error('Browser:',message.text())});
 page.on('pageerror',error=>console.error('Page error:',error.message));
 page.on('requestfailed',request=>console.error('Failed request:',request.url(),request.failure()?.errorText));
 page.on('response',response=>{if(response.status()>=400)console.error('HTTP',response.status(),response.url())});
 await page.goto('/play/');await dismissLaunch(page);
 await expect(page.locator('#status')).toHaveText(/Choose a puzzle\.|Puzzle engine unavailable/, {timeout:60000});
 await expect(page.locator('#status')).toHaveText('Choose a puzzle.');
 await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled({timeout:60000});
 for(const family of families){await choose(page,family);const board=page.locator('#board');await expect(board.getByRole('button').first()).toBeVisible();
  const beforeMove=movedPosition(await boardEvidence(page));
  if(['magic','pandiagonal','knight'].includes(family)){
    const cell=board.getByRole('button',{name:/empty/}).first();await cell.click();await page.getByRole('button',{name:'Enter 1',exact:true}).click();
  }else if(family==='loop'){
    await page.locator('#inputs').getByRole('button',{name:/unknown/}).first().click();
  }else if(family==='hunt'){
    const t=page.locator('#inputs').getByRole('button',{name:/Select tiger at point/});let picked=false;for(let i=0;i<await t.count();i++){await t.nth(i).click();const dst=page.locator('#inputs').getByRole('button',{name:/Move to point/});if(await dst.count()){await dst.first().click();picked=true;break}}expect(picked).toBeTruthy();
  }else if(family==='relay')await page.locator('#inputs').getByRole('button',{name:/Sow from pit/}).first().click();
  else await page.locator('#inputs').getByRole('button',{name:/Place at point/}).first().click();
  await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled({timeout:60000});
  await expect(page.locator('#status')).not.toHaveText(/Move unavailable|not saved/);
  await expect.poll(async()=>movedPosition(await boardEvidence(page))).not.toEqual(beforeMove);
  const previous=await boardEvidence(page);
  await page.reload();await dismissLaunch(page);await choose(page,family);await expect.poll(()=>boardEvidence(page)).toEqual(previous);
 }
 await expect(page.getByRole('button',{name:'New puzzle'})).toBeVisible();
 await expect(page.getByRole('button',{name:/buy|purchase|subscribe|sign in|league/i})).toHaveCount(0);
});

test('landing, web information and playable routes stay distinct and normal progress survives navigation',async({page})=>{
  const gameplayRequests=[];page.on('request',request=>{if(/\/(?:app|worker|wasm-payload)\.js$|\/engine\//.test(new URL(request.url()).pathname))gameplayRequests.push(request.url())});
  await page.goto('/');await expect(page).toHaveURL(/\/$/);await expect(page.getByRole('heading',{name:'A world of Indian puzzles'})).toBeVisible();await expect(page.getByRole('dialog')).toHaveCount(0);await expect(page.getByRole('combobox')).toHaveCount(0);await expect(page.getByRole('link',{name:'Play on web'})).toBeVisible();
  for(const [platform,title] of [['ios','iPhone & iPad'],['android','Android']]){await page.getByRole('link',{name:title,exact:true}).click();await expect(page).toHaveURL(new RegExp('/'+platform+'/$'));await expect(page.getByRole('heading',{name:title,exact:true})).toBeVisible();await expect(page.getByText(/not yet announced/)).toBeVisible();await page.getByRole('link',{name:/PanchaTarka/}).click();await expect(page).toHaveURL(/\/$/);}
  expect(gameplayRequests).toEqual([]);expect(await page.evaluate(()=>navigator.serviceWorker.getRegistrations().then(r=>r.length))).toBe(0);
  await page.getByRole('link',{name:'About the web preview'}).click();await expect(page).toHaveURL(/\/web\/$/);await expect(page.getByRole('heading',{name:'Web preview',exact:true})).toBeVisible();await expect(page.getByText(/does not currently provide a dedicated installable PWA/)).toBeVisible();await expect(page.getByRole('dialog')).toHaveCount(0);expect(gameplayRequests).toEqual([]);
  await page.getByRole('link',{name:'Play on web'}).click();await expect(page).toHaveURL(/\/play\/$/);await dismissLaunch(page);await choose(page,'magic');
  const board=page.locator('#board'),before=movedPosition(await boardEvidence(page));await board.getByRole('button',{name:/empty/}).first().click();await page.getByRole('button',{name:'Enter 1',exact:true}).click();await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled({timeout:60000});await expect.poll(async()=>movedPosition(await boardEvidence(page))).not.toEqual(before);const saved=await boardEvidence(page);
  await page.getByRole('link',{name:'About PanchaTarka'}).click();await expect(page).toHaveURL(/\/$/);await expect(page.getByRole('dialog')).toHaveCount(0);
  for(const info of ['/web','/web/','/web/index.html']){await page.goto(info);await expect(page).toHaveURL(/\/web\/$/);await expect(page.getByRole('heading',{name:'Web preview',exact:true})).toBeVisible();await expect(page.getByRole('dialog')).toHaveCount(0);await page.getByRole('link',{name:'Play on web'}).click();await expect(page).toHaveURL(/\/play\/$/);await dismissLaunch(page);await choose(page,'magic');await expect.poll(()=>boardEvidence(page)).toEqual(saved);}
  await page.goto('/play');await expect(page).toHaveURL(/\/play\/$/);await dismissLaunch(page);await choose(page,'magic');await expect.poll(()=>boardEvidence(page)).toEqual(saved);
  expect(await page.evaluate(()=>navigator.serviceWorker.getRegistrations().then(r=>r.length))).toBe(0);
  expect(gameplayRequests.every(u=>new URL(u).pathname.startsWith('/play/'))).toBeTruthy();
  const missing=await page.goto('/does-not-exist');expect(missing.status()).toBe(404);
});

test('visible family search matches real multilingual names and categories without moving or replacing a board',async({page})=>{
  await page.goto('/play/');await dismissLaunch(page);await choose(page,'magic');
  const search=page.getByRole('searchbox',{name:'Search puzzles'}),results=page.locator('#search-matches');
  const board=page.locator('#board');await board.getByRole('button',{name:/empty/}).first().click();await page.getByRole('button',{name:'Enter 1',exact:true}).click();await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled({timeout:60000});const saved=await boardEvidence(page);
  await search.fill('STRATEGY');await expect(results.getByRole('button')).toHaveCount(3);await expect(results.getByRole('button',{name:/Aadu Puli Attam/})).toBeVisible();await expect(results.getByRole('button',{name:/Turagapada/})).toBeVisible();await expect(results.getByRole('button',{name:/Navakankari/})).toBeVisible();
  await search.fill('pándiagonal');await expect(results.getByRole('button')).toHaveCount(1);await expect(results.getByRole('button',{name:/Sarvatobhadra/})).toBeVisible();
  await search.fill('பல்லாங்குழி');await expect(results.getByRole('button')).toHaveCount(1);await expect(results.getByRole('button',{name:/Pallanguzhi/})).toBeVisible();
  await search.fill('no such puzzle');await expect(page.getByRole('status',{name:''}).filter({hasText:'No matching puzzles'})).toBeVisible();
  await expect(page.getByRole('combobox',{name:'Puzzle',exact:true})).toHaveValue('magic');await expect(page.getByRole('combobox',{name:'Difficulty',exact:true})).toHaveValue('beginner');await expect.poll(()=>boardEvidence(page)).toEqual(saved);
  await page.getByRole('button',{name:'Clear search'}).click();await expect(search).toHaveValue('');await expect(page.locator('#search-results')).not.toBeVisible();
  await search.fill('knights tour');await expect(results.getByRole('button')).toHaveCount(1);await results.getByRole('button',{name:/Turagapada/}).click();await expect(page.getByRole('combobox',{name:'Puzzle',exact:true})).toHaveValue('knight');await expect.poll(()=>boardEvidence(page)).toEqual(saved);
  await page.getByRole('combobox',{name:'Puzzle',exact:true}).selectOption('magic');await page.getByRole('button',{name:'Play / resume'}).click();await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled({timeout:60000});await expect.poll(()=>boardEvidence(page)).toEqual(saved);
});

test('ordinary visible solo overwrite, erase and older Undo restore exact prior positions without cost',async({page})=>{
  await page.goto('/play/');await dismissLaunch(page);await choose(page,'magic');
  const board=page.locator('#board'),open=page.getByRole('button',{name:'Play / resume'});
  const empty=board.getByRole('button',{name:/empty/}),given=board.getByRole('button',{name:/given/});
  expect(await empty.count()).toBeGreaterThan(1);
  expect(await given.count()).toBeGreaterThan(1);
  // Both numbers are already visible givens, so these chosen edits cannot
  // accidentally finish the puzzle and make undo unavailable.
  const wrongA=Number(await given.nth(0).innerText()),wrongB=Number(await given.nth(1).innerText());
  expect(wrongA).not.toBe(wrongB);
  const first=(await empty.nth(0).getAttribute('aria-label')).split(', empty')[0];
  const second=(await empty.nth(1).getAttribute('aria-label')).split(', empty')[0];
  const at=prefix=>board.getByRole('button',{name:new RegExp('^'+prefix+',')});
  const position=async()=>movedPosition(await boardEvidence(page));
  const positions=[await position()];
  async function edit(prefix,action){
    await at(prefix).click();await page.getByRole('button',{name:action,exact:true}).click();
    await expect(open).toBeEnabled({timeout:60000});
    await expect(page.locator('#status')).toHaveText('');
    await expect.poll(position).not.toEqual(positions.at(-1));
    positions.push(await position());
  }
  await edit(first,'Enter '+wrongA);
  await edit(second,'Enter '+wrongB);
  await edit(first,'Enter '+wrongB); // overwrite an earlier entry
  await edit(second,'Erase selected cell');
  const undo=page.getByRole('button',{name:'Undo',exact:true});
  for(let i=positions.length-2;i>=0;i--){
    await expect(undo).toBeEnabled();await undo.click();
    await expect(open).toBeEnabled({timeout:60000});
    await expect(page.locator('#status')).toHaveText('');
    await expect.poll(position).toEqual(positions[i]);
  }
  await expect(undo).toBeDisabled();
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(page.getByRole('button',{name:/buy|purchase|subscribe|watch video/i})).toHaveCount(0);
});

test('Restart confirms, clears the exact same local puzzle and survives reload independently of the chooser',async({page})=>{
  await page.goto('/play/');await dismissLaunch(page);await choose(page,'magic');
  const title=page.getByRole('heading',{name:'Bhadra Ganita · Beginner',exact:true});
  const restart=page.getByRole('button',{name:'Restart',exact:true});
  const undo=page.getByRole('button',{name:'Undo',exact:true});
  const open=page.getByRole('button',{name:'Play / resume'});
  const board=page.locator('#board'),original=await boardEvidence(page);
  const wrong=Number(await board.getByRole('button',{name:/given/}).first().innerText());
  await board.getByRole('button',{name:/empty/}).first().click();
  await page.getByRole('button',{name:'Enter '+wrong,exact:true}).click();
  await expect(open).toBeEnabled({timeout:60000});
  await expect(undo).toBeEnabled();
  const edited=await boardEvidence(page);
  expect(movedPosition(edited)).not.toEqual(movedPosition(original));
  // Choosing a different family does not change which actual board restarts.
  await page.getByRole('combobox',{name:'Puzzle',exact:true}).selectOption('loop');
  const cancel=page.waitForEvent('dialog').then(async d=>{expect(d.message()).toContain('The same puzzle will remain');await d.dismiss()});
  await restart.click();await cancel;
  await expect.poll(()=>boardEvidence(page)).toEqual(edited);
  await expect(undo).toBeEnabled();
  const accept=page.waitForEvent('dialog').then(async d=>{expect(d.message()).toContain('moves and undo history will be cleared');await d.accept()});
  await restart.click();await accept;
  await expect(open).toBeEnabled({timeout:60000});
  await expect.poll(()=>boardEvidence(page)).toEqual(original);
  await expect(undo).toBeDisabled();
  await expect(title).toBeVisible();
  await expect(page.getByRole('combobox',{name:'Puzzle',exact:true})).toHaveValue('loop');
  await page.reload();await dismissLaunch(page);await choose(page,'magic');
  await expect.poll(()=>boardEvidence(page)).toEqual(original);
  await expect(undo).toBeDisabled();
  await expect(page.getByRole('button',{name:'New puzzle',exact:true})).toBeVisible();
});
