// Isolated internal proof only. Never writes public .build-work/host,
// .build-work/wasm or web/dist (the deployed public artifact).
import {mkdirSync, readFileSync, writeFileSync, copyFileSync, existsSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {execFileSync} from 'node:child_process';
import path from 'node:path';
const web=path.dirname(fileURLToPath(import.meta.url)), root=path.dirname(web);
const product=JSON.parse(readFileSync(path.join(root,'config/product.json'),'utf8'));
if (product.engine.repository!=='https://github.com/Mohan-Pednekar-Studio/puzzlecore'||!(/^[a-f0-9]{40}$/).test(product.engine.revision)) throw Error('Invalid engine pin');
const target=process.argv[2];
if (!['host','wasm'].includes(target)) throw Error('Expected host or wasm');
const host=target==='host', local=process.env.PANCHA_TEST_ENGINE_PATH;
if(local){
  if(!host) throw Error('Local engine allowed only for isolated host proof');
  const git=(...args)=>execFileSync('git',['-C',local,...args],{encoding:'utf8'}).trim();
  if(git('rev-parse','HEAD')!==product.engine.revision||git('status','--porcelain','--untracked-files=all')) throw Error('Expected exact clean engine checkout');
}
const pkg=path.join(web,'.build-work','internal-'+target);
if(existsSync(pkg)) throw Error('Use a fresh internal build directory');
const sources=path.join(pkg,'Sources','PanchaInternalWeb');mkdirSync(sources,{recursive:true});
for(const name of ['PracticeCatalog.swift','PortableCataloguePractice.swift'])copyFileSync(path.join(root,'ios','PanchaTarka',name),path.join(sources,name));
copyFileSync(path.join(web,'InternalCatalogueBridge.swift'),path.join(sources,'InternalCatalogueBridge.swift'));
const dependency=local ? `.package(path: ${JSON.stringify(local)})` : `.package(url: ${JSON.stringify(product.engine.repository+'.git')}, revision: ${JSON.stringify(product.engine.revision)})`;
writeFileSync(path.join(pkg,'Package.swift'),`// swift-tools-version:${host?'5.9':'6.3'}\nimport PackageDescription\nlet package = Package(name:"PanchaInternalWeb", dependencies:[${dependency}${host?'':', .package(url:"https://github.com/swiftwasm/JavaScriptKit.git", exact:"0.65.0")'}], targets:[.executableTarget(name:"PanchaInternalWeb",dependencies:[.product(name:"PuzzleMechanics",package:"puzzlecore")${host?'':', .product(name:"JavaScriptKit",package:"JavaScriptKit")'}]${host?'':',swiftSettings:[.enableExperimentalFeature("Extern"),.swiftLanguageMode(.v5)],plugins:[.plugin(name:"BridgeJS",package:"JavaScriptKit")]'})])\n`);
writeFileSync(path.join(sources,'main.swift'),host?'import Foundation\nlet engine = InternalCatalogueEngine()\nwhile let line=readLine(){print(engine.handle(line));fflush(stdout)}\n':'import JavaScriptKit\nprivate let engine = InternalCatalogueEngine()\n@JS func panchaWebRequest(_ request: String) -> String { engine.handle(request) }\n');
if (!host) writeFileSync(path.join(sources,'bridge-js.config.json'),'{}\n');
console.log(pkg);
