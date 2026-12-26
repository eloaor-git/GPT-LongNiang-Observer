import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {pluginVersion} from './metadata.mjs';
import {atomicJson,resolveCodexExecutable} from './usage.mjs';
import {readJson} from './worker-state.mjs';

const root=fileURLToPath(new URL('../',import.meta.url));

// The marketplace cache is replaceable. Never put paths, credentials or state
// there, or change the content users reviewed when trusting the session hook.
export function pluginRuntime({env=process.env,appDir=path.resolve(root)}={}){
  const local=env.LOCALAPPDATA || env.LocalAppData;
  if(!local || !path.isAbsolute(local))throw new Error('Windows LocalAppData is unavailable');
  const base=path.join(local,'GPTLongNiangObserver');
  const dataDir=path.join(base,'state');
  // The ZIP installer registers the same plugin and owns the Windows startup
  // task. A disabled installation keeps its binding for later reinstallation.
  const binding=readJson(path.join(base,'update-agent','binding.json'));
  if(typeof binding?.appDir==='string' && path.isAbsolute(binding.appDir)){
    const configPath=path.join(binding.appDir,'installation.json');
    const config=readJson(configPath);
    if(config && !config.disabledAt && config.appDir===binding.appDir && config.dataDir===binding.dataDir &&
       typeof config.dataDir==='string' && path.isAbsolute(config.dataDir) && fs.existsSync(path.join(binding.appDir,'widget.ps1'))){
      return {mode:'zip',config,configPath};
    }
  }
  const codexHome=path.resolve(env.CODEX_HOME || path.join(os.homedir(),'.codex'));
  const codexPath=resolveCodexExecutable(env.CODEX_CLI_PATH,{env});
  if(!codexPath || !path.isAbsolute(codexPath) || !fs.existsSync(codexPath))throw new Error('Codex CLI not found');
  const key=createHash('sha256').update(JSON.stringify([appDir,codexHome])).digest('hex').slice(0,16);
  const configPath=path.join(base,'plugin',key,'installation.json');
  const config={version:pluginVersion,appDir,dataDir,nodePath:process.execPath,codexPath,codexHome};
  fs.mkdirSync(dataDir,{recursive:true});
  if(JSON.stringify(readJson(configPath))!==JSON.stringify(config))atomicJson(configPath,config);
  return {mode:'marketplace',config,configPath};
}

if(process.argv[2]==='--config-path' && path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  if(Number(process.versions.node.split('.')[0])<20)throw new Error('Node.js 20+ required');
  const {mode,configPath}=pluginRuntime();
  console.log(mode==='zip' ? mode : configPath);
}
