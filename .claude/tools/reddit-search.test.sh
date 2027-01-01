#!/bin/bash
# Tests the parts of reddit-search.mjs that need no agy and no network:  bash .claude/tools/reddit-search.test.sh
cd "$(dirname "$0")" || exit 1
node --input-type=module - <<'JS'
import { pathToFileURL } from 'node:url';
const { readSearches, thread, resolveThreads, dropLinks, pick } = await import(pathToFileURL(process.cwd() + '/reddit-search.mjs').href);
let bad = 0;
const is = (name, got, want) => {
  const same = JSON.stringify(got) === JSON.stringify(want);
  if (!same) bad = 1;
  console.log(same ? 'ok    ' + name : `FAIL  ${name}: got ${JSON.stringify(got)}`);
};
const G = 'https://vertexaisearch.cloud.google.com/grounding-api-redirect/';
const step = (content, more = {}) => JSON.stringify({ type: 'GENERIC', status: 'DONE', content, ...more });
const result = (summary, ...ids) => `Created At: x\nCompleted At: y\nThe search for "q" returned the following summary:\n${summary}\n\nSources:\n` +
  ids.map((id, i) => `[${i + 1}] [reddit.com](${G}${id})`).join('\n') + '\n\nNote: Source URLs are HTTP redirects.';
const log = [
  JSON.stringify({ type: 'PLANNER_RESPONSE', tool_calls: [{ name: 'search_web' }], content: null }),
  step(result('https://www.reddit.com/r/a/comments/wrong1/x/[1] ' + G + 'inSummary', 'AA-_1=', 'BB')),
  step(result('again', 'BB', 'CC')),
  step(result('failed', 'DD'), { status: 'ERROR' }),
  step('some other tool result ' + G + 'EE'),
  'not json', '',
].join('\r\n');
is('links only from the source lists', readSearches(log), { searches: 2, links: [G + 'AA-_1=', G + 'BB', G + 'BB', G + 'CC'] });
is('an empty log has no search', readSearches(''), { searches: 0, links: [] });
is('a thread address', thread('https://old.reddit.com/r/Revit/comments/1Ab2/purge_unused/?utm=1'),
  { id: '1ab2', url: 'https://www.reddit.com/r/Revit/comments/1Ab2/purge_unused/', sub: 'r/Revit', title: 'purge unused' });
is('a subreddit page is not a thread', thread('https://www.reddit.com/r/Revit/'), null);
is('a link to one comment gives the thread', thread('https://www.reddit.com/r/a/comments/1/comment/xyz/'),
  { id: '1', url: 'https://www.reddit.com/r/a/comments/1/', sub: 'r/a', title: '(no title in the link)' });
is('a look-alike site is not Reddit', thread('https://notreddit.com/r/a/comments/1/x/'), null);
const to = { 1: 'https://www.reddit.com/r/a/comments/t1/one/', 2: 'https://www.reddit.com/r/a/comments/t1/one/?x', 3: 'https://example.com/', 6: 'https://www.reddit.com/r/b/comments/t2/two/' };
const get = async l => { if (l === '5') throw new Error('timeout'); return { headers: new Headers(to[l] ? { location: to[l] } : {}) }; };
const r = await resolveThreads(['3', '4', '5', '6', '1', '2', '2'], get);
is('one entry per thread, the most used first, failures and other sites counted', [r.threads.map(t => [t.id, t.times]), r.failed, r.others], [[['t1', 3], ['t2', 1]], 2, ['example.com']]);
is('links leave the text, words stay', dropLinks('See [My thread](https://www.reddit.com/r/a/comments/1/x/) and https://redd.it/abc, r/Revit.'),
  'See My thread and (see the thread list) r/Revit.');
is('odd links leave too', dropLinks('[a](https://reddit.com) [b](' + G + 'x) [c](https://www.reddit.com/r/a/ "T") [1] reddit.com/r/a/comments/1 on reddit.com'),
  'a b c [1] (see the thread list) on reddit.com');
const same = { 1: 'https://www.reddit.com/r/a/comments/t1/comment/z/', 2: 'https://www.reddit.com/r/a/comments/t1/one/' };
is('the entry with a title wins', (await resolveThreads(['1', '2'], async l => ({ headers: new Headers({ location: same[l] }) }))).threads.map(t => t.title), ['one']);
const three = ['first long title', 'second long title', 'how do yall deal with pet hair and'].map(title => ({ title }));
is('a thread the summary names comes first', pick(three, 'In "How do y\'all deal with pet hair and long hair?" ...', 2).map(t => t.title),
  ['how do yall deal with pet hair and', 'first long title']);
const short = ['purge', 'purge unused', 'desk'].map(title => ({ title }));
is('every named thread stays, a short title only as whole words', pick(short, 'In "Purge Unused?" and "Desk": purged', 1).map(t => t.title),
  ['purge', 'purge unused', 'desk']);
is('part of a word is no title', pick([{ title: 'a b' }, { title: 'desk' }], 'desktop', 1).map(t => t.title), ['a b']);
process.exit(bad);
JS
code=$?
out=$(LOCALAPPDATA= node reddit-search.mjs "q" 2>&1); [ $? -eq 3 ] && echo "ok    no agy: exit 3" || { echo "FAIL  no agy: $out"; code=1; }
node reddit-search.mjs >/dev/null 2>&1; [ $? -eq 2 ] && echo "ok    no question: exit 2" || { echo "FAIL  no question"; code=1; }
exit $code
