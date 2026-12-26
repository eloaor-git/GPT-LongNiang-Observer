import {spawnSync} from 'node:child_process';
import {mkdtempSync, readdirSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';

// GUI-owned worker fixtures start the observer thread too. Never let its
// session scanner fall back to the developer's actual Codex home.
const tests = fileURLToPath(new URL('.', import.meta.url));
const files = readdirSync(tests).filter(f => f.endsWith('.test.mjs')).sort();
const home = mkdtempSync(join(tmpdir(), 'longniang-codex-test-'));
try {
  const result = spawnSync(process.execPath, [
    '--test', '--test-concurrency=1', ...files.map(f => join(tests, f))
  ], {stdio: 'inherit', env: {...process.env, CODEX_HOME: home}});
  if (result.error) throw result.error;
  process.exitCode = result.status ?? 1;
} finally {
  rmSync(home, {recursive: true, force: true});
}
