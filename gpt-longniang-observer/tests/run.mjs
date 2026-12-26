import {spawnSync} from 'node:child_process';
import {mkdtempSync, readdirSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';

// Isolate both session scanning and marketplace-generated widget state.
const tests = fileURLToPath(new URL('.', import.meta.url));
const files = readdirSync(tests).filter(f => f.endsWith('.test.mjs')).sort();
const home = mkdtempSync(join(tmpdir(), 'longniang-codex-test-'));
try {
  const env=Object.fromEntries(Object.entries(process.env).filter(([key])=>
    !['codex_home','localappdata','codex_cli_path'].includes(key.toLowerCase())));
  const result = spawnSync(process.execPath, [
    '--test', '--test-concurrency=1', ...files.map(f => join(tests, f))
  ], {stdio: 'inherit', env: {...env, CODEX_HOME: home, LOCALAPPDATA: join(home,'local')}});
  if (result.error) throw result.error;
  process.exitCode = result.status ?? 1;
} finally {
  rmSync(home, {recursive: true, force: true});
}
