import {test,expect} from '@playwright/test';
import {readFileSync} from 'node:fs';
const manifest=JSON.parse(readFileSync(new URL('../../config/puzzle-catalogue.json',import.meta.url),'utf8'));
const families=manifest.families.map(f=>f.id);

async function enter(page){
  await page.goto('/play/');
  await page.getByRole('dialog',{name:'Internal web test'}).getByRole('button',{name:'Continue'}).click();
  await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled({timeout:120000});
}
async function editVisible(page,family){
  const board=page.getByRole('region',{name:'Puzzle',exact:true}).locator('#board');
  const controls=page.getByRole('region',{name:'Puzzle',exact:true}).locator('#inputs');
  if(['magic','pandiagonal','knight','meru'].includes(family)){
    await board.getByRole('button',{name:/empty/}).first().click();
    await controls.getByRole('button',{name:/^Enter /}).first().click();
  }else if(family==='loop'){
    await controls.getByRole('button',{name:/Edge .*unknown/}).first().click();
  }else if(family==='hunt'){
    await controls.getByRole('button',{name:/Select tiger/}).first().click();
    await controls.getByRole('button',{name:/Move to point/}).first().click();
  }else if(['pretwa','dashGuti','terhuchu','baghBandi'].includes(family)){
    await controls.getByRole('button',{name:/Select point/}).first().click();
    await controls.getByRole('button',{name:/Move to point/}).first().click();
  }else if(family==='mill'){
    await controls.getByRole('button',{name:/Place at point/}).first().click();
  }else if(family==='chakravyuha'){
    await controls.getByRole('button',{name:/Move to /}).first().click();
  }else{
    await board.locator('button:enabled').first().click();
  }
  await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled();
  const undo=page.getByRole('button',{name:'Undo'});
  await expect(undo.or(page.getByText('Solved!',{exact:true})).first()).toBeVisible();
  if(await undo.isEnabled())await expect(undo).toBeEnabled();
  else await expect(page.getByText('Solved!',{exact:true})).toBeVisible();
}
test('all fourteen families are offered through the actual internal engine and have visible playable controls',async({page})=>{
  await enter(page);
  const chooser=page.getByRole('combobox',{name:'Puzzle',exact:true});
  await expect(chooser.locator('option')).toHaveCount(14);
  expect(await chooser.locator('option').evaluateAll(options=>options.map(o=>o.value))).toEqual(families);
  const search=page.getByRole('searchbox',{name:'Search puzzles'});
  for(const [query,family] of [['Bihar','pretwa'],['बिहार','pretwa'],['Varanasi','dashGuti'],['वाराणसी','dashGuti']]){
    await search.fill(query);
    await expect(page.getByText('1 matching puzzle family',{exact:true})).toBeVisible();
    await page.getByRole('button',{name:/^Choose (Pretwa|Dash Guti)/}).click();
    await expect(chooser).toHaveValue(family);
    await expect(search).toHaveValue('');
  }
  await search.fill('bihar dash guti');
  await expect(page.getByText('No matching puzzles',{exact:true})).toBeVisible();
  await page.getByRole('button',{name:'Clear search'}).click();
  const bands=page.getByRole('combobox',{name:'Difficulty',exact:true});let total=0;
  for(const family of families){
    await chooser.selectOption(family);
    const chosenName=(await chooser.locator('option:checked').textContent()).split(' · ')[0];
    const options=await bands.locator('option').count();total+=options;expect(options).toBeGreaterThan(0);
    await bands.selectOption({index:0});
    const selectedBand=await bands.locator('option:checked').textContent();
    await page.getByRole('button',{name:'Play / resume'}).click();
    await expect(page.getByRole('region',{name:'Puzzle',exact:true})).toBeVisible({timeout:30000});
    await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled();
    await expect(page.locator('#title'),`actual selected family and band: ${family}`).toHaveText(`${chosenName} · ${selectedBand}`);
    await editVisible(page,family);
    const layout=await page.evaluate(()=>({
      width:window.innerWidth,scrollWidth:document.documentElement.scrollWidth,
      overflows:[...document.querySelectorAll('main *')].filter(e=>e.getBoundingClientRect().right>window.innerWidth+1).map(e=>e.id||e.className||e.tagName).slice(0,15)
    }));
    expect(layout.scrollWidth,`${family}: overflowing visible regions ${JSON.stringify(layout.overflows)}`).toBeLessThanOrEqual(layout.width);
  }
  expect(total).toBe(41);
});
test('the isolated preview can reload a real edit without touching a released save',async({page})=>{
  await enter(page);
  const chooser=page.getByRole('combobox',{name:'Puzzle',exact:true});
  await chooser.selectOption('meru');
  await page.getByRole('combobox',{name:'Difficulty',exact:true}).selectOption({index:0});
  await page.getByRole('button',{name:'Play / resume'}).click();
  await expect(page.getByRole('region',{name:'Puzzle',exact:true})).toBeVisible();
  await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled();
  const initial=await page.locator('#board button').allTextContents();
  await editVisible(page,'meru');
  const values=await page.locator('#board button').allTextContents();
  await page.reload();
  await page.getByRole('dialog',{name:'Internal web test'}).getByRole('button',{name:'Continue'}).click();
  await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled({timeout:120000});
  await chooser.selectOption('meru');
  await page.getByRole('combobox',{name:'Difficulty',exact:true}).selectOption({index:0});
  await page.getByRole('button',{name:'Play / resume'}).click();
  await expect(page.locator('#board button').first()).toBeVisible();
  expect(await page.locator('#board button').allTextContents()).toEqual(values);
  expect(await page.evaluate(()=>Object.keys(localStorage).every(k=>k.startsWith('panchatarka.web.internal.practice.v1.')))).toBeTruthy();
  const restart=page.getByRole('button',{name:'Restart',exact:true});
  const confirm=page.waitForEvent('dialog').then(async d=>{expect(d.message()).toContain('same puzzle will remain');await d.accept()});
  await restart.click();await confirm;
  await expect(page.getByRole('button',{name:'Play / resume'})).toBeEnabled();
  await expect.poll(()=>page.locator('#board button').allTextContents()).toEqual(initial);
  const undo=page.getByRole('button',{name:'Undo',exact:true});
  const open=page.getByRole('button',{name:'Play / resume'});
  await expect(undo).toBeDisabled();
  async function confirmRestart(){
    const confirmation=page.waitForEvent('dialog').then(async d=>{expect(d.message()).toContain('same puzzle will remain');await d.accept()});
    await restart.click();await confirmation;
    await expect(open).toBeEnabled();
    await expect(page.locator('#status')).toHaveText('');
    await expect.poll(()=>page.locator('#board button').allTextContents()).toEqual(initial);
    await expect(undo).toBeDisabled();
  }
  // A fresh, already-reset board must not yield Move unavailable.
  await confirmRestart();
  // An edit followed by erasing it returns to the same visible puzzle but
  // leaves Undo available. Restart must clear that actual old history too.
  await editVisible(page,'meru');
  await expect(undo).toBeEnabled();
  await page.getByRole('button',{name:'Erase selected stone',exact:true}).click();
  await expect(open).toBeEnabled();
  await expect.poll(()=>page.locator('#board button').allTextContents()).toEqual(initial);
  await expect(undo).toBeEnabled();
  await confirmRestart();
});
