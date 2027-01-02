import { readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
const root=fileURLToPath(new URL('..',import.meta.url));
const manifestPath=resolve(root,'config/puzzle-catalogue.json'), catalogPath=resolve(root,'ios/PanchaTarka/PracticeCatalog.swift'), profilePath=resolve(root,'config/release-profiles.json'),androidPath=resolve(root,'android/app/src/main/java/com/mohanpednekar/panchatarka/ProductPracticeBands.java');
const targets=['ios','ipados','android','macos','watchos','tvos','visionos','web'];
const bands=['beginner','easy','medium','hard','expert'];
const fields=(x,keys)=>x&&typeof x==='object'&&!Array.isArray(x)&&Object.keys(x).sort().join(',')===keys.sort().join(',');
const previewLine=/^    static let internalPreview: Set<Self> = \[[^\]]*\]$/m;
const publicLine=/^    static let cataloguePublicBands: \[Self: \[Difficulty\]\] = .*$/m;
const previewBandsLine=/^    static let cataloguePreviewBands: \[Self: \[Difficulty\]\] = .*$/m;
export function deriveCatalogue(manifest,catalog){
 if(!fields(manifest,['schemaVersion','product','targetPlatforms','families'])||manifest.schemaVersion!==1||manifest.product!=='panchatarka')throw Error('Invalid product catalogue');
 if(!Array.isArray(manifest.targetPlatforms)||manifest.targetPlatforms.length!==targets.length||new Set(manifest.targetPlatforms).size!==targets.length||targets.some(p=>!manifest.targetPlatforms.includes(p)))throw Error('Platform target set changed; review parity policy');
 const decl=catalog.match(/enum PracticeFamily:[^{]+\{\s*case ([A-Za-z][\w, ]*)\s*\n/);
 if(!decl)throw Error('PracticeFamily declaration missing');
 const ids=decl[1].split(',').map(s=>s.trim());
 if(!Array.isArray(manifest.families)||manifest.families.length!==ids.length)throw Error('Catalogue and native routes differ');
 const seen=new Set(), preview=[], publicPractice={}, previewPractice={};
 const validBands=(b,min)=>Array.isArray(b)&&b.length>=min&&new Set(b).size===b.length&&b.every(v=>bands.includes(v))&&JSON.stringify(b)===JSON.stringify(bands.filter(v=>b.includes(v)));
 for(const item of manifest.families){
   if(!item||typeof item.id!=='string'||!ids.includes(item.id)||seen.has(item.id))throw Error('Unknown or duplicate family');
   seen.add(item.id);
   if(item.profile==='internalPreview'&&fields(item,['id','profile','internalBands'])){
     if(!validBands(item.internalBands,1))throw Error('Invalid or unordered preview difficulty bands');
     preview.push(item.id);previewPractice[item.id]=item.internalBands;
   }
   else if(item.profile==='released'&&fields(item,['id','profile','publicBands'])){
     const b=item.publicBands;
     if(!validBands(b,2))throw Error('Invalid or unordered public difficulty bands');
     publicPractice[item.id]=b;
   }else throw Error('Invalid family profile');
 }
 if(!Object.keys(publicPractice).length)throw Error('Empty public profile');
 const line='    static let internalPreview: Set<Self> = ['+preview.map(k=>'.'+k).join(', ')+']';
 if(!previewLine.test(catalog)||!publicLine.test(catalog)||!previewBandsLine.test(catalog))throw Error('Generated native catalogue line missing');
 const publicLineText='    static let cataloguePublicBands: [Self: [Difficulty]] = ['+Object.entries(publicPractice).map(([id,bs])=>'.'+id+': ['+bs.map(b=>'.'+b).join(', ')+']').join(', ')+']';
 const internalLineText='    static let cataloguePreviewBands: [Self: [Difficulty]] = ['+Object.entries(previewPractice).map(([id,bs])=>'.'+id+': ['+bs.map(b=>'.'+b).join(', ')+']').join(', ')+']';
 return {preview,publicPractice,previewPractice,catalog:catalog.replace(previewLine,line).replace(publicLine,publicLineText).replace(previewBandsLine,internalLineText)};
}
function renderAndroid(expected){
 const cases=items=>Object.entries(items).map(([id,bands])=>'        case '+JSON.stringify(id)+': return new String[]{'+bands.map(b=>JSON.stringify(b)).join(',')+'};').join('\n');
 return '// Generated from config/puzzle-catalogue.json; do not hand-edit.\npackage com.mohanpednekar.panchatarka;\nfinal class ProductPracticeBands {\n    static String[] bands(String family){switch(family){\n'+cases(expected.publicPractice)+'\n        default:return new String[0];\n    }}\n    static String[] internalBands(String family){switch(family){\n'+cases(expected.previewPractice)+'\n        default:return bands(family);\n    }}\n    static boolean supports(String family,String band){return java.util.Arrays.asList(bands(family)).contains(band);}\n    static String title(String band){return band.substring(0,1).toUpperCase(java.util.Locale.ROOT)+band.substring(1);}\n}\n';
}
export function checkCatalogue(){
 const config=JSON.parse(readFileSync(manifestPath,'utf8')), catalog=readFileSync(catalogPath,'utf8'),profile=JSON.parse(readFileSync(profilePath,'utf8'));
 const expected=deriveCatalogue(config,catalog);
 if(expected.catalog!==catalog||JSON.stringify(profile.publicPractice)!==JSON.stringify(expected.publicPractice)||readFileSync(androidPath,'utf8')!==renderAndroid(expected))throw Error('Generated native or web public catalogue is stale');
 return expected;
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 if(process.argv.includes('--check'))checkCatalogue();
 else {
  const config=JSON.parse(readFileSync(manifestPath,'utf8')),catalog=readFileSync(catalogPath,'utf8'),profile=JSON.parse(readFileSync(profilePath,'utf8'));
  const expected=deriveCatalogue(config,catalog);
  writeFileSync(catalogPath,expected.catalog);
  writeFileSync(androidPath,renderAndroid(expected));
  profile.publicPractice=expected.publicPractice;
  writeFileSync(profilePath,JSON.stringify(profile,null,2)+'\n');
 }
}
