import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { Scanner, Session, summarize } from '../runtime/observer-core.mjs';
import { due, matchingSnapshot, measureChange } from '../runtime/observer-quota.mjs';

const now = new Date(2025, 5, 15, 12).getTime();
const event = (type, at, extra) => ({
  timestamp: new Date(at).toISOString(), type: 'event_msg', payload: { type, ...extra }
});
const usage = n => ({
  total_tokens: n, input_tokens: n * 0.8, cached_input_tokens: n * 0.6,
  output_tokens: n * 0.2, reasoning_output_tokens: n * 0.1
});
const tokens = (total, at = now, last = 100) => event('token_count', at, {
  info: { total_token_usage: usage(total), last_token_usage: usage(last), model_context_window: 2000 }
});

test('duplicates do not refill context or count cached inputs twice', () => {
  const chat = new Session('a');
  chat.accept(tokens(100, now - 3000));
  chat.accept(event('task_started', now - 2000));
  chat.accept(tokens(100, now - 1000));
  assert.equal(chat.context, null);
  chat.accept(tokens(200));
  assert.equal(chat.turn.total, 100);
  assert.deepEqual(chat.context, { used: 100, cap: 2000 });
  const today = summarize([chat, chat], now).days.at(-1);
  assert.equal(today.total, 200);
  assert.equal(today.cached, 120);
  chat.accept(event('context_compacted', now));
  assert.equal(chat.context, null);
});

test('local midnight separates samples and imported history stays out of daily totals', () => {
  const midnight = new Date(2025, 5, 15).getTime();
  const chat = new Session('a');
  chat.accept(tokens(900, midnight - 1000));
  chat.accept(tokens(1100, midnight + 1000, 200));
  const result = summarize([chat], now);
  assert.deepEqual(result.days.slice(-2).map(day => day.total), [100, 200]);
  assert.equal(result.recent[0].usage.total, 1100);
});

test('scanner handles partial lines, truncation and archiving without including text or subagents', t => {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'longniang-test-'));
  t.after(() => fs.rmSync(home, { recursive: true, force: true }));
  const active = path.join(home, 'sessions');
  const archive = path.join(home, 'archived_sessions');
  fs.mkdirSync(active);
  fs.mkdirSync(archive);
  const file = path.join(active, 'rollout-example-000000000001.jsonl');
  const scanner = new Scanner(home);
  const message = event('agent_message', now, { text: 'PRIVATE_EXAMPLE ' + JSON.stringify(tokens(800)) });
  const first = JSON.stringify(tokens(100));
  fs.writeFileSync(file, JSON.stringify(message) + '\n' + first);
  assert.equal(scanner.scan(now).sessions, 0);
  fs.appendFileSync(file, '\n');
  const result = scanner.scan(now);
  assert.equal(result.recent[0].usage.total, 100);
  assert.ok(!JSON.stringify(result).includes('PRIVATE_EXAMPLE'));
  fs.appendFileSync(file, JSON.stringify(tokens(300, now + 1, 200)) + '\n');
  assert.equal(scanner.scan(now + 1).recent[0].usage.total, 300);
  fs.writeFileSync(file, first + '\n');
  assert.equal(scanner.scan(now + 2).recent[0].usage.total, 100);
  fs.renameSync(file, path.join(archive, path.basename(file)));
  const meta = { timestamp: new Date(now).toISOString(), type: 'session_meta', payload: { source: { subagent: {} } } };
  fs.writeFileSync(path.join(active, 'rollout-example-000000000002.jsonl'),
    JSON.stringify(meta) + '\n' + JSON.stringify(tokens(900)) + '\n');
  const archived = scanner.scan(now + 15000);
  assert.equal(archived.sessions, 1);
  assert.equal(archived.days.at(-1).total, 100);
  assert.equal(archived.missing, 0);
});

const window = { used: 8, remaining: 92, minutes: 10080, resetsAt: now / 1000 + 40 };
const snapshot = { accountKey: 'a', ok: true, queryOk: true, observedAt: now, windows: [window] };

test('reject stale, unverified, mismatched or invalid quota snapshots', () => {
  assert.equal(matchingSnapshot(snapshot, 'a', now), snapshot);
  for (const fields of [
    { accountKey: 'b' }, { accountVerified: false }, { accountKey: null },
    { observedAt: now - 900001 }, { observedAt: now + 1 },
    { windows: [{ ...window, used: -2 }] }, { windows: [{ ...window, remaining: 20 }] }
  ]) assert.equal(matchingSnapshot({ ...snapshot, ...fields }, 'a', now), null);
});

test('only compare readings for the same account, window and reset cycle', () => {
  function compare(accountKey, fields) {
    const row = { ...window, used: 10, remaining: 90, ...fields };
    measureChange(snapshot, { ...snapshot, observedAt: now + 5000, accountKey, windows: [row] });
    return row.change?.points;
  }
  assert.equal(compare('a'), 2);
  assert.equal(compare('b'), undefined);
  assert.equal(compare('a', { resetsAt: window.resetsAt + 1 }), undefined);
  assert.equal(compare('a', { minutes: 300 }), undefined);
});

test('refresh shortly after reset and back off on failures', () => {
  const reset = window.resetsAt * 1000;
  assert.equal(due(reset + 1199, now, snapshot, 0), false);
  assert.equal(due(reset + 1200, now, snapshot, 0), true);
  assert.equal(due(now + 30000, now, {}, 1), true);
  assert.equal(due(now + 30000, now, {}, 3), false);
  assert.equal(due(now + 30000, now, { errorCode: 'AUTH_MODE_UNSUPPORTED' }, 1), false);
});
