// Wakes the user's PC when a cloud session needs it (Balázs, 2026-12-12: tasks started from the phone kept stopping
// at "the PC is off"). Runs only in a cloud session (CLAUDE_CODE_REMOTE=true) whose environment sets WAKE_PC_ISSUE;
// anywhere else it does nothing. Two events:
// - PreToolUse on a tool that reaches the user's computer (listing devices, Remote Control, folder or app access):
//   sends the wake request at once, without waiting, so the PC boots while Claude carries on. Silent, no tokens.
// - Stop: when Claude's reply this turn hands work to the PC ("run this on your PC", "the PC is offline") and Claude
//   did not run the wake script this turn, it sends the wake request and sends Claude back once to use /wake-pc
//   instead of leaving the task waiting for the user. Once per session.
// The wake request is a "wake" comment on the GitHub issue in WAKE_PC_ISSUE (owner/repo#number), posted with gh;
// Home Assistant reads it and answers (the /wake-pc skill, Setup).
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { spawnSync } from 'node:child_process';
import { join } from 'node:path';

const issue = /^([\w.-]+\/[\w.-]+)#(\d+)$/.exec(process.env.WAKE_PC_ISSUE || '');
if (process.env.CLAUDE_CODE_REMOTE !== 'true' || !issue) process.exit(0);

let input;
try { input = JSON.parse(readFileSync(0, 'utf8') || '{}'); } catch { process.exit(0); }
const stamp = name => join(tmpdir(), 'wake-pc-' + name);

// One request per 5 minutes is enough: Home Assistant ignores a second one while it waits for the PC.
// gh, not fetch: gh holds the session's GitHub access and goes through its proxy.
function sendWake() {
  const s = stamp('sent');
  try { if (Date.now() - Number(readFileSync(s, 'utf8')) < 5 * 60 * 1000) return true; } catch {}
  const r = spawnSync('gh', ['api', `repos/${issue[1]}/issues/${issue[2]}/comments`, '-f', 'body=wake'],
    { stdio: 'ignore', timeout: 10000 });
  if (r.status !== 0) return false;
  try { writeFileSync(s, String(Date.now())); } catch {}
  return true;
}

const PC_TOOL = /^mcp__(hearthbot__(list_devices|start_remote_control|connect_device|device_\w+)|remote-devices__\w+)$/;
if (input.hook_event_name === 'PreToolUse' || input.tool_name) {
  if (PC_TOOL.test(input.tool_name || '')) sendWake();
  process.exit(0);
}

if (input.stop_hook_active || !input.transcript_path) process.exit(0);
const once = stamp('stop-' + String(input.session_id || 'x').replace(/[^\w-]/g, ''));
if (existsSync(once)) process.exit(0);

let entries;
try {
  entries = readFileSync(input.transcript_path, 'utf8').split('\n').filter(Boolean).map(l => {
    try { return JSON.parse(l); } catch { return null; }
  }).filter(Boolean);
} catch { process.exit(0); }
const blocks = e => Array.isArray(e.message?.content) ? e.message.content : [];
const text = e => typeof e.message?.content === 'string' ? e.message.content
  : blocks(e).filter(b => b.type === 'text').map(b => b.text).join('\n');
let start = -1;
for (let i = entries.length - 1; i >= 0; i--) {
  const e = entries[i];
  if (e.type === 'user' && !e.isMeta && text(e).trim() !== '') { start = i; break; }
}
if (start < 0) process.exit(0);
const turn = entries.slice(start + 1).filter(e => e.type === 'assistant');

// Claude already used the wake script this turn: nothing to add.
if (turn.some(e => blocks(e).some(b => b.type === 'tool_use' && b.name === 'Bash' &&
  /wake-pc\/wake\.sh/.test(String(b.input?.command ?? ''))))) process.exit(0);

// The reply hands work to the PC (English or Hungarian).
const HANDOFF = new RegExp([
  String.raw`\b(on|from) your (PC|computer|desktop)\b`,
  String.raw`\b(your|the) (PC|computer) (is|seems|looks|was) (off|asleep|offline|not reachable|unreachable)\b`,
  String.raw`\b(device|PC|computer) (is )?(offline|not reachable|unreachable)\b`,
  String.raw`\b(a|az) (PC|gép)(-?e?n|eden|edről|ről)\b`, String.raw`\bgépeden\b`, String.raw`\bPC-den\b`,
].join('|'), 'i');
const reply = turn.map(text).join('\n').replace(/```[\s\S]*?```/g, '');
const hit = reply.split(/(?<=[.!?:])\s+|\n/).find(s => HANDOFF.test(s));
if (!hit) process.exit(0);

try { writeFileSync(once, '1'); } catch {}
const sent = sendWake();
const short = hit.trim().length > 120 ? hit.trim().slice(0, 117) + '...' : hit.trim();
console.log(JSON.stringify({
  decision: 'block',
  reason: 'Wake PC (.claude/hooks/wake-pc.mjs): your reply hands work to the PC ("' + short + '"). ' +
    (sent ? 'A wake request went to the PC. ' : 'The wake request did not go out (is the wake issue\'s repo attached?). ') +
    'Follow /wake-pc now instead of leaving the task waiting for the user. If the step really needs the user\'s ' +
    'own hands (a click, a password), stop without text.',
}));
