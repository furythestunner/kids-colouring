#!/usr/bin/env node
// Prints, per helper (subagent) of a Claude Code session: role, model, tokens, calls; then the main session and a summary.
// Usage: node .claude/skills/crew/cost.mjs [transcript.jsonl]   (no argument: newest transcript of this folder)
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const fail = (m) => { console.log(m); process.exit(1); };

function newest() {
  const dir = path.join(process.env.HOME || os.homedir(), '.claude', 'projects', process.cwd().replace(/[^a-zA-Z0-9]/g, '-'));
  let files = [];
  try { files = fs.readdirSync(dir).filter((f) => f.endsWith('.jsonl')); } catch { fail(`No transcript folder: ${dir}`); }
  if (!files.length) fail(`No transcript (*.jsonl) in ${dir}`);
  files = files.map((f) => path.join(dir, f)).sort((a, b) => fs.statSync(b).mtimeMs - fs.statSync(a).mtimeMs);
  return files[0];
}

function readLines(file) {
  const out = [];
  for (const line of fs.readFileSync(file, 'utf8').split('\n')) {
    if (!line.trim()) continue;
    try { const o = JSON.parse(line); if (o && typeof o === 'object') out.push(o); } catch { /* skip */ }
  }
  return out;
}

const newAcc = () => ({ models: new Set(), input: 0, cacheRead: 0, output: 0, calls: 0, ids: new Set() });
function add(acc, e) {
  const m = e && e.message;
  if (!m || typeof m !== 'object' || !m.usage || e.type === 'user') return;
  if (m.id) { if (acc.ids.has(m.id)) return; acc.ids.add(m.id); }
  const u = m.usage, n = (v) => (Number.isFinite(v) ? v : 0);
  if (m.model && m.model !== '<synthetic>') acc.models.add(m.model);
  acc.input += n(u.input_tokens) + n(u.cache_creation_input_tokens) + n(u.cache_read_input_tokens);
  acc.cacheRead += n(u.cache_read_input_tokens);
  acc.output += n(u.output_tokens);
  acc.calls++;
}

const file = process.argv[2] || newest();
let main;
try { main = readLines(file); } catch { fail(`Cannot read transcript: ${file}`); }

// tool_use id -> subagent_type, and agentId -> subagent_type
const useRole = new Map(), agentRole = new Map();
for (const e of main) {
  const c = e.message && e.message.content;
  if (e.type === 'assistant' && Array.isArray(c)) {
    for (const b of c) if (b && b.type === 'tool_use' && (b.name === 'Agent' || b.name === 'Task') && b.input) useRole.set(b.id, b.input.subagent_type || 'unknown');
  }
}
for (const e of main) {
  const c = e.message && e.message.content;
  const aid = e.toolUseResult && typeof e.toolUseResult === 'object' && e.toolUseResult.agentId;
  if (aid && Array.isArray(c)) for (const b of c) if (b && b.type === 'tool_result' && useRole.has(b.tool_use_id)) agentRole.set(aid, useRole.get(b.tool_use_id));
}

const helpers = new Map(); // agentId -> {role, acc}
const helper = (id) => { if (!helpers.has(id)) helpers.set(id, { role: null, acc: newAcc() }); return helpers.get(id); };
const mainAcc = newAcc();
for (const e of main) {
  if (e.isSidechain === true && e.agentId) add(helper(String(e.agentId)).acc, e);
  else if (e.type === 'assistant') add(mainAcc, e);
}
const subDir = path.join(file.replace(/\.jsonl$/, ''), 'subagents');
let subs = [];
try { subs = fs.readdirSync(subDir).filter((f) => /^agent-.+\.jsonl$/.test(f)); } catch { /* none */ }
for (const f of subs) {
  const id = f.replace(/^agent-/, '').replace(/\.jsonl$/, '');
  const h = helper(id);
  try { for (const e of readLines(path.join(subDir, f))) add(h.acc, e); } catch { /* skip */ }
  try {
    const meta = JSON.parse(fs.readFileSync(path.join(subDir, `agent-${id}.meta.json`), 'utf8'));
    if (meta && meta.agentType) h.role = String(meta.agentType);
  } catch { /* none */ }
}
for (const [id, h] of helpers) h.role = agentRole.get(id) || h.role || 'unknown';

const rows = [['who', 'role', 'model', 'input', 'cache read', 'output', 'calls']];
const fmt = (n) => String(n);
const row = (who, role, a) => [who, role, [...a.models].join(',') || '-', fmt(a.input), fmt(a.cacheRead), fmt(a.output), fmt(a.calls)];
let hIn = 0, hOut = 0;
const byModel = {};
for (const [id, h] of helpers) {
  if (!h.acc.calls) continue;
  rows.push(row(`helper ${id.slice(0, 8)}`, h.role, h.acc));
  hIn += h.acc.input; hOut += h.acc.output;
  const k = [...h.acc.models].join('+') || '-';
  byModel[k] = (byModel[k] || 0) + 1;
}
rows.push(row('main', 'session', mainAcc));
const w = rows[0].map((_, i) => Math.max(...rows.map((r) => r[i].length)));
for (const r of rows) console.log(r.map((c, i) => (i < 3 ? c.padEnd(w[i]) : c.padStart(w[i]))).join('  ').trimEnd());
const total = hIn + hOut + mainAcc.input + mainAcc.output;
const share = total ? ((100 * (hIn + hOut)) / total).toFixed(1) : '0.0';
const nHelpers = Object.values(byModel).reduce((a, b) => a + b, 0);
const models = Object.entries(byModel).map(([k, v]) => `${v} on ${k}`).join(', ') || 'none';
console.log(`summary: helpers used ${share}% of all tokens (input + output); ${nHelpers} helpers: ${models}`);
