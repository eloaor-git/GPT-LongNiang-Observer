import test from 'node:test';
import assert from 'node:assert/strict';
import { Session, summarize } from '../runtime/observer-core.mjs';

const start = Date.UTC(2025, 5, 15, 12);
const reset = start / 1000 + 603000;
const stamp = ms => new Date(start + ms).toISOString();
const counts = n => ({ total_tokens: n, input_tokens: n * 0.8, output_tokens: n * 0.2 });
const quota = (used, end, minutes = 10080) => ({
  used_percent: used, resets_at: end, window_minutes: minutes
});
function send(chat, ms, total, used, {
  plan = 'test', end = reset, secondary, last = 100, limit = 'codex'
} = {}) {
  chat.accept({
    timestamp: stamp(ms), type: 'event_msg',
    payload: {
      type: 'token_count',
      info: { total_token_usage: counts(total), last_token_usage: counts(last) },
      rate_limits: { limit_id: limit, plan_type: plan, primary: quota(used, end), secondary }
    }
  });
}
const report = chat => summarize([chat], start + 100000).recent[0];

test('preserve conversation totals across turns, compaction and counter resets', () => {
  const a = new Session('a');
  send(a, 0, 900, 2);
  a.accept({ timestamp: stamp(1), type: 'event_msg', payload: { type: 'task_started' } });
  send(a, 2, 1000, 2);
  send(a, 3, 1000, 2);
  a.accept({ timestamp: stamp(4), type: 'compacted' });
  send(a, 5, 1400, 3);
  assert.equal(a.public().usage.total, 1400);
  assert.equal(a.public().turn.total, 500);
  send(a, 6, 100, 3);
  const result = report(a);
  assert.equal(result.usage.total, 1500);
  assert.equal(result.incomplete, true);
  assert.equal(result.quota[0].points, 1);
});

test('split one observed step by token weight across chats despite minor reset timestamp drift', () => {
  const a = new Session('a');
  const b = new Session('b');
  send(a, 0, 100, 10);
  send(a, 1, 200, 10);
  send(b, 2, 300, 10, { last: 300, end: reset + 1 });
  send(a, 3, 200, 11);
  send(b, 4, 300, 11, { end: reset - 1 });
  send(a, 5, 200, 10);
  send(a, 6, 200, 11);
  const result = summarize([a, b], start + 100000);
  const get = key => result.recent.find(row => row.key === key).quota[0];
  assert.equal(get('a').points, 0.25);
  assert.equal(get('b').points, 0.75);
  assert.equal(get('a').shared, true);
  assert.equal(get('a').observed, 1);
  assert.equal(result.days.flatMap(day => day.limits ?? []).reduce((sum, w) => sum + w.points, 0), 1);
});

test('separate plans and cycles, ignore invalid limits and mark observation gaps', () => {
  const a = new Session('a');
  send(a, 0, 100, 9, { secondary: quota(6, reset - 600000, 300) });
  send(a, 500, 200, 10, { secondary: quota(6.5, reset - 600000, 300) });
  send(a, 1000, 300, 77, { end: reset + 604800 });
  send(a, 2000, 400, 79, { end: reset + 604800 });
  send(a, 3000, 500, 55, { plan: 'new' });
  send(a, 4000, 600, 56, { plan: 'new' });
  send(a, 5000, 700, 89, { limit: 'unrelated' });
  send(a, 6000, 800, -3);
  send(a, 7000000, 900, 92, { end: reset + 604800 });
  const result = summarize([a], start + 7000000).recent[0].quota;
  assert.deepEqual(result.map(w => [w.minutes, w.plan, w.points, w.cycles]), [
    [300, 'test', 0.5, 1], [10080, 'test', 3, 2], [10080, 'new', 1, 1]
  ]);
  assert.equal(result[1].partial, true);
});

test('exclude inherited fork history and avoid deriving quota from tokens alone', () => {
  const fork = new Session('fork');
  fork.accept({ timestamp: stamp(500), type: 'session_meta', payload: { forked_from_id: 'parent' } });
  send(fork, 100, 10000, 1);
  send(fork, 1000, 10100, 8, { end: 0 });
  send(fork, 1200, 10200, 3, { limit: 'different' });
  assert.equal(report(fork).usage.total, 200);
  assert.deepEqual(report(fork).quota, []);
  send(fork, 1300, 10300, 4);
  const [first] = report(fork).quota;
  assert.equal(first.points, 0);
  assert.equal(first.readings, 1);
});
