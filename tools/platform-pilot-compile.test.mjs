import assert from 'node:assert/strict';
import {readFileSync, mkdtempSync, mkdirSync, writeFileSync, copyFileSync, rmSync, chmodSync, symlinkSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {spawnSync} from 'node:child_process';
import test from 'node:test';
const read = p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const script = new URL('./validate-platform-pilot.sh',import.meta.url);
function fixture(){
  const temp=mkdtempSync(join(tmpdir(),'pancha-compile-'));
  const repo=join(temp,'source'), bin=join(temp,'bin'), out=join(temp,'output'), log=join(temp,'commands');
  mkdirSync(repo);mkdirSync(bin);mkdirSync(out);mkdirSync(join(repo,'ios'));mkdirSync(join(repo,'tools'));
  copyFileSync(script,join(repo,'tools','validate-platform-pilot.sh'));writeFileSync(join(repo,'ios','platform-pilot.yml'),'name: PanchaTarkaPlatformPilot\n');
  writeFileSync(join(repo,'.gitignore'),'*.xcodeproj\n/ios/PlatformPilot/*-Info.plist\n');
  const git=(...args)=>{const r=spawnSync('git',args,{cwd:repo,encoding:'utf8'});assert.equal(r.status,0,r.stderr);return r.stdout.trim();};
  git('init','-q');git('add','.');git('-c','user.name=Local Test','-c','user.email=local@example.invalid','commit','-qm','fixture');const sha=git('rev-parse','HEAD');
  function stub(name,body){const p=join(bin,name);writeFileSync(p,'#!/bin/bash\nset -eu\n'+body+'\n');chmodSync(p,0o755);}
  stub('uname','printf "%s\\n" "${FAKE_OS:-Darwin}"');
  stub('xcodegen','printf "xcodegen %s\\n" "$*" >> "$FAKE_LOG"; if [[ ${FAKE_NO_PROJECT:-0} != 1 ]]; then mkdir -p PanchaTarkaPlatformPilot.xcodeproj; touch PanchaTarkaPlatformPilot.xcodeproj/project.pbxproj; fi');
  stub('xcrun','printf "xcrun %s\\n" "$*" >> "$FAKE_LOG"; printf "%s\\n" "${FAKE_SDK:-27.0}"');
  stub('xcodebuild','printf "xcodebuild %s\\n" "$*" >> "$FAKE_LOG"; if [[ "$1" == -version ]]; then printf "Xcode %s\\nBuild version test\\n" "${FAKE_XCODE:-27.0}"; exit; fi; exit "${FAKE_BUILD_EXIT:-0}"');
  const env={...process.env,PATH:bin+':'+process.env.PATH,FAKE_LOG:log};
  const run=(platform,revision=sha,settings={},output=out)=>spawnSync('bash',[join(repo,'tools','validate-platform-pilot.sh'),platform,revision,output],{cwd:repo,encoding:'utf8',env:{...env,...settings}});
  const commands=()=>{try{return readFileSync(log,'utf8')}catch{return '';}};
  return {temp,repo,out,sha,run,commands,cleanup:()=>rmSync(temp,{recursive:true,force:true})};
}
test('source-only compile maps one explicit platform to exact SDK and scheme without delivery',()=>{
  for(const [platform,scheme,sdk,destination] of [
    ['macos','PanchaTarkaMac','macosx','generic/platform=macOS'],['tvos','PanchaTarkaTV','appletvsimulator','generic/platform=tvOS Simulator'],
    ['visionos','PanchaTarkaVision','xrsimulator','generic/platform=visionOS Simulator'],['watchos','PanchaTarkaWatch','watchsimulator','generic/platform=watchOS Simulator']]){
    const f=fixture();try{const result=f.run(platform);assert.equal(result.status,0,result.stderr);const command=f.commands();
      assert.ok(command.includes('xcrun --sdk '+sdk+' --show-sdk-version'));assert.ok(command.includes('-scheme '+scheme+' -configuration Release -sdk '+sdk+' -destination '+destination));
      assert.ok(command.includes('xcodegen generate --spec platform-pilot.yml'));assert.ok(command.includes('CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build'));
      assert.match(result.stdout,/No delivery or device claim/);assert.doesNotMatch(command,/archive|exportArchive|simctl|upload|signingStyle/);
      assert.equal(command.split('\n').filter(line=>line.includes('-scheme ')).length,1);
    }finally{f.cleanup();}
  }
});
test('wrong SHA, dirty checkout, unsupported platform and non-Mac fail before SDK/build',()=>{
  for(const [platform,revision,settings,dirty] of [['linux',null,{},false],['macos','a'.repeat(40),{},false],['tvos',null,{FAKE_OS:'Linux'},false],['visionos',null,{},true]]){
    const f=fixture();try{if(dirty)writeFileSync(join(f.repo,'dirty.txt'),'dirty');const result=f.run(platform,revision??f.sha,settings);assert.notEqual(result.status,0);assert.equal(f.commands(),'');}finally{f.cleanup();}
  }
});
test('wrong toolchain, SDK and failed compile never report success',()=>{
  for(const settings of [{FAKE_XCODE:'26.5'},{FAKE_SDK:'26.5'},{FAKE_BUILD_EXIT:'42'},{FAKE_NO_PROJECT:'1'}]){
    const f=fixture();try{const result=f.run('watchos',f.sha,settings);assert.notEqual(result.status,0);assert.doesNotMatch(result.stdout,/compile only:/);if(settings.FAKE_XCODE||settings.FAKE_SDK||settings.FAKE_NO_PROJECT)assert.doesNotMatch(f.commands(),/-scheme /);}finally{f.cleanup();}
  }
});
test('active Dev/Nightly and cheap PR CI do not invoke native pilot probe',()=>{
 for(const workflow of ['testflight.yml','native-validation.yml','ci.yml'])assert.doesNotMatch(read('.github/workflows/'+workflow),/validate-platform-pilot/);
});


test('reject nonempty, relative and source-contained output before SDK checks',()=>{
  const f=fixture();try{
    writeFileSync(join(f.out,'.existing'),'must not overwrite');
    assert.notEqual(f.run('macos').status,0);
    assert.notEqual(f.run('macos',f.sha,{},'relative').status,0);
    const inner=join(f.repo,'empty');mkdirSync(inner);
    assert.notEqual(f.run('macos',f.sha,{},inner).status,0);
    assert.equal(f.commands(),'');
  }finally{f.cleanup();}
});


test('ignored pre-existing project and generated plists fail before SDK/build',()=>{
  for(const kind of ['project','plist','project-link','plist-link']){
    const f=fixture();try{
      if(kind.startsWith('project')){
        const project=join(f.repo,'ios','PanchaTarkaPlatformPilot.xcodeproj');
        if(kind.endsWith('link'))symlinkSync(join(f.temp,'missing'),project);else{mkdirSync(project);writeFileSync(join(project,'project.pbxproj'),'stale');}
      }else{
        const generated=join(f.repo,'ios','PlatformPilot');mkdirSync(generated);const plist=join(generated,'PanchaTarkaMac-Info.plist');
        if(kind.endsWith('link'))symlinkSync(join(f.temp,'missing'),plist);else writeFileSync(plist,'stale');
      }
      const status=spawnSync('git',['status','--porcelain'],{cwd:f.repo,encoding:'utf8'});assert.equal(status.status,0);assert.equal(status.stdout,'');
      const result=f.run('macos');assert.notEqual(result.status,0);assert.match(result.stderr,/Disposable checkout/);assert.equal(f.commands(),'');
    }finally{f.cleanup();}
  }
});
