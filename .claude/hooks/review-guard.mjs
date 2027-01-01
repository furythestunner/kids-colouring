// PreToolUse hook: every pull request gets a review before it opens (26 Oct 2026; rule since 23 Oct, enforced now).
// Blocks opening a pull request (the GitHub tools' create_pull_request, gh pr create, or gh api .../pulls: the only
// one that works in a cloud session, 22 Dec 2026) until /code-review has run
// since the session's last pull request (or its start): Claude called the code-review skill, or the user typed
// /code-review. A guard against mistakes: it cannot tell whether the review covered the latest diff.
// A Gemini review also counts (Balázs, 2026-12-21, the /gemini-delegate trial): a Bash or PowerShell call that runs
// agy with agy-review-settings.json.
// A pull request that changes only files under notes/ needs no review (Balázs, 2026-11-02): the diff is read from
// the local clone, origin/<base>...origin/<head> (or HEAD); when git cannot tell, the review is still required.
import { readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';

let input;
try { input = JSON.parse(readFileSync(0, 'utf8') || '{}'); } catch { process.exit(0); }
const tool = input.tool_name || '';
const cmd = String(input.tool_input?.command ?? '');
// The "gh api" call in a command that opens a pull request (a POST to repos/<owner>/<repo>/pulls), or ''.
const API = /(?:^|[;&|(\n]|\$\()\s*gh\s+api\b((?:"(?:\\[\s\S]|[^"\\])*"|'[^']*'|\\[\s\S]|[^;&|\n"'\\])*)/g;
const PULLS = /(?:^|[\s"'/])repos\/[^/\s"']+\/([^/\s"']+)\/pulls["']?(?=\s|$)/;
// Quoted text with a space in it (a title, a body) is left out first: it may mention such a call.
const apiPr = c => [...c.matchAll(API)].map(m => m[1].replace(/"(?:\\[\s\S]|[^"\\])*"|'[^']*'/g, q => /\s/.test(q) ? '""' : q)).find(s => PULLS.test(s) &&
  ((s.match(/\s(?:-X|--method)[=\s]*["']?([A-Za-z]+)/) || [])[1]?.toUpperCase() ||
    (/\s(-f|-F|--field|--raw-field|--input)[=\s]/.test(s) ? 'POST' : 'GET')) === 'POST') || '';
const opensPr = c => /(^|[;&|(\n]|\$\()\s*gh\s+pr\s+create\b/.test(c) || apiPr(c) !== '';
const opens = /^mcp__.*github.*create_pull_request$/i.test(tool) || (tool === 'Bash' && opensPr(cmd));
if (!opens || !input.transcript_path) process.exit(0);

// Notes only: no review needed. MCP calls name base and head; gh pr create may name them with -B/--base, -H/--head,
// gh api with the fields base= and head=.
const flag = (re) => (cmd.match(re) || [])[1];
const api = tool === 'Bash' ? apiPr(cmd) : '';
const field = (name) => (api.match(new RegExp(String.raw`\s(?:-f|-F|--field|--raw-field)[ =]["']?${name}=["']?([\w./-]+)`)) || [])[1];
const base = String(input.tool_input?.base ?? field('base') ?? flag(/(?:-B|--base)[ =]["']?([\w./-]+)/) ?? 'main');
const head = input.tool_input?.head ?? field('head') ?? flag(/(?:-H|--head)[ =]["']?([\w./-]+)/);
// Run git in the folder the command runs in: in a worktree, CLAUDE_PROJECT_DIR is the main checkout (#83).
const gitDir = input.cwd || process.env.CLAUDE_PROJECT_DIR || '.';
const git = (args) => execFileSync('git', args,
  { cwd: gitDir, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
try {
  // Only when the pull request is for this clone's repo: another repo's diff is not here to read.
  const want = input.tool_input?.repo ?? ((api.match(PULLS) || [])[1] || '').replace(/^\{repo\}$/, '');
  if (/\s(-R|--repo)[ =]/.test(cmd)) throw 0;
  if (want && !new RegExp(`/${want.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}(\\.git)?/?$`, 'i')
    .test(git(['remote', 'get-url', 'origin']).trim())) throw 0;
  const files = execFileSync('git', ['diff', '--name-only', `origin/${base}...${head ? `origin/${head}` : 'HEAD'}`],
    { cwd: gitDir, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] })
    .split('\n').filter(Boolean);
  if (files.length && files.every(f => f.startsWith('notes/'))) process.exit(0);
} catch {}

let entries;
try {
  entries = readFileSync(input.transcript_path, 'utf8').split('\n').filter(Boolean).map(l => {
    try { return JSON.parse(l); } catch { return null; }
  }).filter(Boolean);
} catch { process.exit(0); }
const isPr = b => b.type === 'tool_use' && (/^mcp__.*github.*create_pull_request$/i.test(b.name || '') ||
  (b.name === 'Bash' && opensPr(String(b.input?.command ?? ''))));
// A Gemini review through the Antigravity CLI: agy (agy.exe, $agy or a path to it) at command position, run with
// --settings <...>agy-review-settings.json, and its result was not an error (failed, denied or not signed in).
const agyRun = /(^|[;&|(\n]|\$\()\s*(&\s*)?(\$agy|"[^"\n]*\bagy(\.exe)?"|'[^'\n]*\bagy(\.exe)?'|[^\s"';&|()]*\bagy(\.exe)?)(\s|$)/i;
const reviewSettings = /--settings[ =](["'][^"'\n]*|[^\s"']*)agy-review-settings\.json/;
const failed = new Set(entries.flatMap(e => e.type === 'user' && Array.isArray(e.message?.content)
  ? e.message.content.filter(b => b.type === 'tool_result' && b.is_error).map(b => b.tool_use_id) : []));
const isGemini = b => b.type === 'tool_use' && (b.name === 'Bash' || b.name === 'PowerShell') && !failed.has(b.id) &&
  agyRun.test(String(b.input?.command ?? '')) && reviewSettings.test(String(b.input?.command ?? ''));
// The call being checked may already be in the transcript: it is not an earlier pull request.
const prs = entries.flatMap(e => e.type === 'assistant' && Array.isArray(e.message?.content) ? e.message.content.filter(isPr) : []);
const current = input.tool_use_id ? prs.find(b => b.id === input.tool_use_id) : prs.at(-1);

// In order: a review sets it, an earlier pull request clears it, so each pull request needs its own review.
let reviewed = false;
for (const e of entries) {
  const c = e.message?.content;
  if (e.type === 'assistant' && Array.isArray(c)) for (const b of c) {
    if (b.type === 'tool_use' && b.name === 'Skill' && /(^|:)code-review$/.test(String(b.input?.skill ?? ''))) reviewed = true;
    if (isGemini(b)) reviewed = true;
    if (isPr(b) && b !== current) reviewed = false;
  }
  if (e.type === 'user' && !e.isMeta) {
    const text = typeof c === 'string' ? c : Array.isArray(c) ? c.filter(b => b.type === 'text').map(b => b.text).join('\n') : '';
    if (/^\s*\/code-review\b|<command-name>\/?code-review<\/command-name>/m.test(text)) reviewed = true;
  }
}
if (reviewed) process.exit(0);

console.log(JSON.stringify({
  hookSpecificOutput: {
    hookEventName: 'PreToolUse',
    permissionDecision: 'deny',
    permissionDecisionReason: 'Review guard: no /code-review since the last pull request (or the session start). Run it on the diff against main ' +
      '(the code-review skill, or the Gemini review in /gemini-delegate where agy is installed), fix what it finds, and give each finding left as is a line in the pull request ' +
      'saying why (.claude/rules/workflow.md, "Sessions and trackers", item "Pull requests"). Then open it again.',
  },
}));
