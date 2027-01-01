#!/usr/bin/env node
// Asks Reddit a question through Gemini (the Antigravity CLI, agy, on the user's own Google sign-in) and prints
// Gemini's summary plus the direct thread links. Reddit blocks Claude's own search and page reader; Google's does not.
//   node .claude/tools/reddit-search.mjs "best way to purge unused families in Revit 2025"
// Only on a Windows PC where agy is installed and signed in. About 2 min per question: give the call a 300 s timeout.
// Run it from Git Bash: Windows PowerShell 5.1 drops double quotes inside the question.
// Links come only from the source list of each search in agy's own log: the reddit.com addresses that Gemini or the
// search summary writes as text are often wrong, so they are taken out of the answer.
// Exit: 0 an answer with threads; 1 the search failed or found no thread; 2 no question; 3 no agy on this machine.
import { spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const MODEL = process.env.REDDIT_SEARCH_MODEL || 'gemini-4-neon-high';
const SHOW = 15;  // threads printed; one question can bring over 100
const NO_TITLE = '(no title in the link)';
const REDIRECT = /https:\/\/vertexaisearch\.cloud\.google\.com\/grounding-api-redirect\/[\w=.~%+/-]+/g;

// agy may only search: no shell, no files, no other tools. A deny rule wins over the user's stored allow rules.
const SETTINGS = { permissions: { allow: [], deny: ['command(*)', 'write_file(*)', 'read_file(*)', 'read_url(*)', 'execute_url(*)', 'mcp(*)'] } };

// agy's log (JSON Lines) -> how many searches gave a result, and the redirect links from their source lists (a link
// comes once for each search that had it).
export function readSearches(jsonl) {
  let searches = 0;
  const links = [];
  for (const line of jsonl.split(/\r?\n/)) {
    let step;
    try { step = JSON.parse(line); } catch { continue; }
    const text = step && step.content;
    if (typeof text !== 'string' || step.type !== 'GENERIC' || step.status !== 'DONE') continue;
    if (!/^The search for "/m.test(text) || !text.includes('returned the following summary:')) continue;
    searches++;
    const at = text.lastIndexOf('\nSources:');
    if (at >= 0) links.push(...new Set(text.slice(at).match(REDIRECT) || []));
  }
  return { searches, links };
}

// A direct address -> { id, url, sub, title } when it is a Reddit thread, else null.
export function thread(address) {
  let u;
  try { u = new URL(address); } catch { return null; }
  if (!/(^|\.)reddit\.com$/.test(u.hostname)) return null;
  const m = u.pathname.match(/^\/(r|user)\/([^/]+)\/comments\/([a-z0-9]+)(?:\/([^/]*))?/i);
  if (!m) return null;
  const slug = m[4] && m[4] !== 'comment' ? m[4] : '';  // /comments/<id>/comment/<comment id>/ has no title
  let title = slug;
  try { title = decodeURIComponent(title); } catch {}
  title = title.replace(/_/g, ' ').trim() || NO_TITLE;
  return { id: m[3].toLowerCase(), url: `https://www.reddit.com/${m[1]}/${m[2]}/comments/${m[3]}/${slug ? slug + '/' : ''}`, sub: `${m[1]}/${m[2]}`, title };
}

// Asks Google where each redirect goes (it never contacts Reddit). One entry per thread, with how many sources led to
// it, the most first; `others` has the sites that are not Reddit.
export async function resolveThreads(links, get = fetch) {
  const deadline = AbortSignal.timeout(40000);  // for all links together, so the whole run stays under 300 s
  const times = new Map();
  for (const link of links) times.set(link, (times.get(link) || 0) + 1);
  const unique = [...times.keys()], threads = new Map(), others = new Set();
  let failed = 0;
  for (let i = 0; i < unique.length; i += 12) {
    const found = await Promise.all(unique.slice(i, i + 12).map(async link => {
      try {
        const r = await get(link, { redirect: 'manual', signal: AbortSignal.any([deadline, AbortSignal.timeout(15000)]) });
        const host = new URL(r.headers.get('location')).hostname;
        const t = thread(r.headers.get('location'));
        if (!t && !/(^|\.)reddit\.com$/.test(host)) others.add(host);
        return t && { ...t, times: times.get(link) };
      } catch { failed++; return null; }
    }));
    for (const t of found.filter(Boolean)) {
      const had = threads.get(t.id);
      if (!had) { threads.set(t.id, t); continue; }
      had.times += t.times;
      if (had.title === NO_TITLE) { had.title = t.title; had.url = t.url; }
    }
  }
  return { threads: [...threads.values()].sort((a, b) => b.times - a.times), failed, others: [...others] };
}

// The threads to print: every one the summary names, then the most used others, up to `most`.
export function pick(threads, summary, most = SHOW) {
  const plain = (t, gap = '') => t.toLowerCase().replace(/['\u2019]/g, '').replace(/[^\p{L}\p{N}]+/gu, gap);
  const text = plain(summary), words = ` ${plain(summary, ' ')} `;
  const isNamed = t => t.title !== NO_TITLE && (plain(t.title).length > 11 ? text.includes(plain(t.title).slice(0, 30))
    : words.includes(` ${plain(t.title, ' ').trim()} `));  // a short title: only as whole words
  const named = threads.filter(isNamed);
  return [...named, ...threads.filter(t => !isNamed(t)).slice(0, Math.max(0, most - named.length))];
}

// Takes every link out of Gemini's text (none of them is checked); a markdown link keeps its words.
export function dropLinks(text) {
  return text
    .replace(/\[([^\]]*)\]\(\s*<?(?:https?:\/\/|(?:[\w-]+\.)*(?:reddit\.com|redd\.it)\b)[^)]*\)/gi, '$1')
    .replace(/https?:\/\/[^\s)>\]]+/gi, '(see the thread list)')
    .replace(/\b(?:[\w-]+\.)*(?:reddit\.com|redd\.it)\/[^\s)>\]]+/gi, '(see the thread list)');
}

const stop = (code, message) => { console.error('reddit-search: ' + message); process.exitCode = code; };

async function main() {
  const question = process.argv.slice(2).join(' ').trim();
  if (!question) return stop(2, 'usage: node .claude/tools/reddit-search.mjs "question"');
  const agy = join(process.env.LOCALAPPDATA || '', 'agy', 'bin', 'agy.exe');
  if (!process.env.LOCALAPPDATA || !existsSync(agy)) return stop(3, 'agy is not on this machine, so Reddit was not searched.');

  const prompt = `Search Reddit (reddit.com only) for this question: ${question}

Use the web search tool 6 to 10 times with different wording, and ask for the thread titles in each query. Answer in
English from Reddit threads only, in at most 500 words: the main views and tips, where people disagree, and what is
outdated. For each point name the subreddit and the thread title. When the search gave no title for a point, name only
the subreddit and add nothing about the missing title. Do not write any links. Mark a quote only when the search result has those exact words. If Reddit has nothing useful,
say so plainly and do not fill in from other sites or from memory.`;

  const dir = mkdtempSync(join(tmpdir(), 'reddit-search-'));
  let run;
  try {
    const settings = join(dir, 'settings.json');
    writeFileSync(settings, JSON.stringify(SETTINGS));
    // Runs in the empty folder, so agy sees no project files.
    run = spawnSync(agy, ['-p', prompt, '--model', MODEL, '--settings', settings, '--print-timeout', '220s', '--output-format', 'json'],
      { cwd: dir, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 230000, maxBuffer: 64 * 1024 * 1024, windowsHide: true });
  } finally {
    try { rmSync(dir, { recursive: true, force: true }); } catch {}
  }
  const errors = (run.error ? run.error.message + ' ' : '') + (run.stderr || '').trim().slice(-600);
  let out;
  try { out = JSON.parse(run.stdout.replace(/^\uFEFF/, '')); } catch { return stop(1, `agy gave no answer (not signed in, or the limit is used up?). ${errors}`); }
  if (run.status !== 0 || out.status !== 'SUCCESS' || !out.response) return stop(1, `agy stopped with ${out.status || 'exit ' + run.status}. ${errors}`);
  if (!/^[\w-]+$/.test(out.conversation_id || '')) return stop(1, 'agy gave no conversation id, so the sources cannot be read.');

  const log = join(homedir(), '.gemini', 'antigravity-cli', 'brain', out.conversation_id, '.system_generated', 'logs', 'transcript_full.jsonl');
  if (!existsSync(log)) return stop(1, `agy's log is not at ${log}; an agy update may have moved it.`);
  const { searches, links } = readSearches(readFileSync(log, 'utf8'));
  if (!searches) return stop(1, 'Gemini ran no search that worked, so its answer is not from Reddit and is not shown.');
  const { threads, failed, others } = await resolveThreads(links);
  if (!threads.length) return stop(1, `${searches} searches, but no Reddit thread among ${links.length} sources (${failed} links did not open). The answer is not shown.`);

  console.log(`Gemini's summary of Reddit (not checked on Reddit; quotes come from Google's search summary and may be reworded):\n`);
  console.log(dropLinks(out.response).trim());
  const shown = pick(threads, out.response);
  console.log(`\nThreads (${shown.length} of ${threads.length}, the ones the summary names first; the titles are from the links):`);
  shown.forEach((t, i) => console.log(`${i + 1}. ${t.sub}: ${t.title}\n   ${t.url}`));
  if (others.length) console.log(`\nNot only Reddit: the search also used ${others.join(', ')}, so a point in the summary may come from there.`);
  if (failed) console.log(`\n${failed} source links did not open and are missing here.`);
  console.log(`\n${searches} searches, ${Math.round(out.duration_seconds || 0)} s, ${out.usage?.total_tokens ?? '?'} tokens, ${MODEL}`);
}

if (process.argv[1] && existsSync(process.argv[1]) && realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url))) await main();
