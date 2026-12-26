import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {fileURLToPath} from 'node:url';
import {pluginRuntime} from '../runtime/plugin-runtime.mjs';
import {atomicJson} from '../runtime/usage.mjs';
import {readJson,acquireWorkerLock} from '../runtime/worker-state.mjs';
import {createPipeRefreshHandler} from '../runtime/worker-ipc.mjs';

const root=fileURLToPath(new URL('../',import.meta.url));
function localProfile(t){
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'observer 安装 '));
  t.after(()=>fs.rmSync(dir,{recursive:true,force:true}));
  return {LOCALAPPDATA:dir,CODEX_HOME:path.join(dir,'home'),CODEX_CLI_PATH:process.execPath};
}

test('marketplace entries use packaged paths and no user-specific MCP settings',()=>{
  const manifest=readJson(path.join(root,'.codex-plugin/plugin.json'));
  assert.equal(manifest.version,readJson(path.join(root,'package.json')).version);
  const server=readJson(path.join(root,manifest.mcpServers)).mcpServers[manifest.name];
  assert.equal(server.cwd,'.');
  assert.equal(server.command,'node');
  assert.deepEqual(server.args,['./runtime/mcp.mjs']);
  const hook=readJson(path.join(root,manifest.hooks)).hooks.SessionStart[0].hooks[0];
  assert.ok(hook.command.includes('"${PLUGIN_ROOT}/runtime/open-widget.ps1"'));
  const required=readJson(path.join(root,'runtime/install-files.json'));
  for(const file of [manifest.mcpServers,manifest.hooks,manifest.extensions['com.openai'].onboardingSkill,
      ...server.args,'runtime/open-widget.ps1','runtime/plugin-runtime.mjs']){
    assert.ok(required.includes(file.replace(/^\.\//,'')),file);
    assert.ok(fs.existsSync(path.join(root,file)),file);
  }
  assert.ok(!fs.readFileSync(path.join(root,'Install.ps1'),'utf8').includes("'.mcp.json'"));
});

test('ZIP owns startup only while active, marketplace upgrades keep state outside the cache',t=>{
  const env=localProfile(t);
  const appDir=path.join(env.LOCALAPPDATA,'cache','v1');
  const market=pluginRuntime({env,appDir});
  assert.deepEqual(readJson(market.configPath),market.config);
  assert.equal(fs.existsSync(appDir),false);
  const zipDir=path.join(env.LOCALAPPDATA,'zip');
  const base=path.join(env.LOCALAPPDATA,'GPTLongNiangObserver');
  const binding={appDir:zipDir,dataDir:market.config.dataDir};
  const zipFile=path.join(zipDir,'installation.json');
  atomicJson(path.join(base,'update-agent','binding.json'),binding);
  atomicJson(zipFile,binding);
  fs.writeFileSync(path.join(zipDir,'widget.ps1'),'');
  assert.equal(pluginRuntime({env,appDir}).mode,'zip');
  atomicJson(zipFile,{...binding,disabledAt:'2026-01-01'});
  const next=pluginRuntime({env,appDir:appDir+'-v2'});
  assert.equal(next.mode,'marketplace');
  assert.notEqual(market.configPath,next.configPath);
  assert.equal(market.config.dataDir,next.config.dataDir);
  assert.equal(fs.existsSync(path.join(base,'update-agent','update-agent.ps1')),false);
});

test('marketplace MCP serves an isolated quota read before the GUI opens',{skip:process.platform!=='win32'},async t=>{
  const env=localProfile(t);
  const dataDir=path.join(env.LOCALAPPDATA,'GPTLongNiangObserver','state');
  const ipc=createPipeRefreshHandler(()=>ipc.complete(ipc.takeBatch(),{
    ok:true,queryOk:true,windows:[{remaining:68}],observedAt:Date.now(),accountKey:'private'
  }));
  const lock=await acquireWorkerLock(dataDir,0,{onConnection:ipc.onConnection});
  const child=spawn(process.execPath,['./runtime/mcp.mjs'],{cwd:root,windowsHide:true,timeout:7000,
    env:{...env,SystemRoot:process.env.SystemRoot,TEMP:env.LOCALAPPDATA,TMP:env.LOCALAPPDATA}});
  try{
    let output='';
    child.stdout.on('data',b=>output+=b.toString());
    child.stdin.end(JSON.stringify({jsonrpc:'2.0',id:1,method:'tools/call',params:{name:'get_codex_usage'}})+'\n');
    const [code]=await once(child,'close');
    assert.equal(code,0);
    const response=JSON.parse(output).result;
    assert.equal(response.isError,false);
    assert.equal(JSON.parse(response.content[0].text).windows[0].remaining,68);
    assert.doesNotMatch(output,/private|installation\.json/);
    assert.equal(fs.existsSync(path.join(dataDir,'supervisor-status.json')),false);
  }finally{await lock.release();}
});
