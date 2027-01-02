import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { inflateSync } from 'node:zlib';
import test from 'node:test';
const root = new URL('../',import.meta.url).pathname;
const assets = join(root,'ios/PlatformPilot/Assets');
const json = dir => JSON.parse(readFileSync(join(dir,'Contents.json'),'utf8'));
const catalog = p => join(assets,'PanchaTarka'+p+'.xcassets');

function png(path,w,h,alpha=false) {
  const data = readFileSync(path);
  assert.equal(data.subarray(0,8).toString('hex'),'89504e470d0a1a0a',path);
  assert.equal(data.readUInt32BE(16),w,path); assert.equal(data.readUInt32BE(20),h,path);
  assert.equal(data[24],8,path); assert.equal(data[25],alpha?6:2,path);
  assert.equal(data[28],0,path);
  if (!alpha) return;
  // Decode real alpha, not just the advertised RGBA colour type.
  const idats=[]; let offset=8;
  while (offset+12<=data.length) {
    const len=data.readUInt32BE(offset), kind=data.subarray(offset+4,offset+8).toString();
    if (kind==='IDAT') idats.push(data.subarray(offset+8,offset+8+len));
    offset+=12+len;
  }
  const raw=inflateSync(Buffer.concat(idats)), stride=w*4;
  assert.equal(raw.length,h*(stride+1));
  let prev=Buffer.alloc(stride), pos=0, minX=w, minY=h, maxX=-1,maxY=-1, opaque=0;
  const paeth=(a,b,c)=>{let p=a+b-c,pa=Math.abs(p-a),pb=Math.abs(p-b),pc=Math.abs(p-c);return pa<=pb&&pa<=pc?a:pb<=pc?b:c;};
  for(let y=0;y<h;y++){
    const type=raw[pos++], row=Buffer.allocUnsafe(stride);
    assert.ok(type<=4,path);
    for(let x=0;x<stride;x++){
      const a=x>=4?row[x-4]:0,b=prev[x],c=x>=4?prev[x-4]:0;
      const predictor=[0,a,b,(a+b)>>1,paeth(a,b,c)][type];
      row[x]=(raw[pos++]+predictor)&255;
    }
    for(let x=0;x<w;x++){
      const a=row[x*4+3];
      if(a===255)opaque++;
      if(a>=32){minX=Math.min(minX,x);maxX=Math.max(maxX,x);minY=Math.min(minY,y);maxY=Math.max(maxY,y);}
    }
    prev=row;
  }
  assert.ok(opaque>w*h*.025,'Foreground must have real opaque art: '+path);
  // Leave room for parallax, system masks and a text-free emblem.
  assert.ok(minX>=w*.12 && maxX<w*.88 && minY>=h*.12 && maxY<h*.88,path);
}
function slots(dir,expected) {
  const images=json(dir).images;
  assert.equal(images.length,expected.length,dir);
  for(const [idiom,scale,w,h,alpha] of expected) {
    const image=images.find(i=>i.idiom===idiom&&i.scale===scale);
    assert.ok(image,dir);png(join(dir,image.filename),w,h,alpha);
  }
}
test('pilot alone selects each correct isolated asset catalog and native icon; iOS remains separate',()=>{
  const spec=readFileSync(join(root,'ios/platform-pilot.yml'),'utf8'), main=readFileSync(join(root,'ios/project.yml'),'utf8');
  for(const [name,icon,extension] of [['Mac','PanchaMacIcon','appiconset'],['TV','PanchaTVIcon','brandassets'],['Vision','PanchaVisionIcon','solidimagestack'],['Watch','PanchaWatchIcon','appiconset']]){
    const target=spec.split('\n  PanchaTarka'+name+':\n')[1].split(/\n  PanchaTarka\w+:|\nschemes:/)[0];
    assert.ok(target.includes('ASSETCATALOG_COMPILER_APPICON_NAME: '+icon));
    assert.deepEqual(readdirSync(catalog(name)).sort(),['Contents.json',icon+'.'+extension].sort());
    assert.doesNotMatch(main,new RegExp(icon+'|PlatformPilot/Assets'));
  }
  assert.ok(spec.includes('PlatformPilot/Assets/${target_name}.xcassets'));
  assert.ok(spec.includes('PlatformPilot/Assets/PanchaTarkaWatch.xcassets'));
  assert.deepEqual(json(join(root,'ios/PanchaTarka/Assets.xcassets/AppIcon.appiconset')).images,[{filename:'AppIcon.png',idiom:'universal',platform:'ios',size:'1024x1024'}]);
});
test('Mac all native sizes and Watch single universal 1024 image are opaque truecolour',()=>{
  const mac=join(catalog('Mac'),'PanchaMacIcon.appiconset');
  const images=json(mac).images;
  assert.equal(images.length,10);
  for(const size of [16,32,128,256,512])for(const s of [1,2]){
    const entry=images.find(i=>i.idiom==='mac'&&i.size===size+'x'+size&&i.scale===s+'x');
    assert.ok(entry);png(join(mac,entry.filename),size*s,size*s);
  }
  const watch=join(catalog('Watch'),'PanchaWatchIcon.appiconset');
  assert.deepEqual(json(watch).images,[{filename:'icon-1024.png',idiom:'universal',platform:'watchos',size:'1024x1024'}]);
  png(join(watch,'icon-1024.png'),1024,1024);
});
test('Vision has correctly ordered, independently rendered transparent foreground and opaque back',()=>{
  const stack=join(catalog('Vision'),'PanchaVisionIcon.solidimagestack');
  const layers=json(stack).layers.map(l=>l.filename);
  assert.deepEqual(layers,['Front.solidimagestacklayer','Back.solidimagestacklayer']);
  for(const [i,name] of layers.entries())slots(join(stack,name,'Content.imageset'),[['vision','2x',1024,1024,i===0]]);
});
test('TV brand has genuine landscape home/store layers and both full-resolution shelf sizes',()=>{
  const brand=join(catalog('TV'),'PanchaTVIcon.brandassets');
  assert.deepEqual(json(brand).assets,[
    {filename:'App Icon - App Store.imagestack',idiom:'tv',role:'primary-app-icon',size:'1280x768'},
    {filename:'App Icon.imagestack',idiom:'tv',role:'primary-app-icon',size:'400x240'},
    {filename:'Top Shelf Image Wide.imageset',idiom:'tv',role:'top-shelf-image-wide',size:'2320x720'},
    {filename:'Top Shelf Image.imageset',idiom:'tv',role:'top-shelf-image',size:'1920x720'},
  ]);
  for (const [name,sizes] of [['App Icon.imagestack',[[400,240,'1x'],[800,480,'2x']]],['App Icon - App Store.imagestack',[[1280,768,'1x']]]]){
    const stack=join(brand,name),layers=json(stack).layers.map(l=>l.filename);
    assert.deepEqual(layers,['Front.imagestacklayer','Back.imagestacklayer']);
    for(const [i,layer] of layers.entries())slots(join(stack,layer,'Content.imageset'),sizes.map(([w,h,s])=>['tv',s,w,h,i===0]));
  }
  slots(join(brand,'Top Shelf Image.imageset'),[['tv','1x',1920,720,false],['tv','2x',3840,1440,false]]);
  slots(join(brand,'Top Shelf Image Wide.imageset'),[['tv','1x',2320,720,false],['tv','2x',4640,1440,false]]);
});
