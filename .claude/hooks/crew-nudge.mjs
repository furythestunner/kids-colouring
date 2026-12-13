// UserPromptSubmit hook: start /crew by itself (#103, Balázs, 2026-12-11). Balázs forgets to type /crew. When his
// message names an issue number (# and digits, like "do #65"), Claude gets a reminder to run a big job with /crew.
// Other messages get nothing. A colour like #fff or #123abc is not an issue number. Bad input: silent, exit 0.
import { readFileSync } from 'node:fs';

let input;
try { input = JSON.parse(readFileSync(0, 'utf8') || '{}'); } catch { process.exit(0); }
const prompt = typeof input?.prompt === 'string' ? input.prompt : '';
const m = prompt.match(/(?<![\w&#])#(\d+)(?![A-Za-z0-9_])/);
if (!m) process.exit(0);

console.log(JSON.stringify({
  hookSpecificOutput: {
    hookEventName: 'UserPromptSubmit',
    additionalContext: `Crew nudge: this message names issue #${m[1]}. If the job is over 3 files or has several parts, ` +
      'run it with /crew (size lanes, .claude/rules/workflow.md); a small job stays in the session.',
  },
}));
