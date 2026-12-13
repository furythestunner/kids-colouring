// PreToolUse hook: block the costly built-in helpers (#104, Balázs OK'd the extra hook 2026-12-11).
// The built-in Explore and general-purpose helpers run on the session's own model (the most expensive one), and
// /crew forbade them only in text. This blocks the Agent tool (called Task in older Claude Code) when the helper
// type is Explore, general-purpose, or missing (Claude Code then runs general-purpose). Every other type passes:
// scout, implementer, reviewer, web-fetch, claude-code-guide, Plan, project agents. Bad input: silent, exit 0.
import { readFileSync } from 'node:fs';

let input;
try { input = JSON.parse(readFileSync(0, 'utf8') || '{}'); } catch { process.exit(0); }
if (!input || (input.tool_name !== 'Agent' && input.tool_name !== 'Task')) process.exit(0);
const type = String(input.tool_input?.subagent_type ?? '').trim();
if (type && type !== 'Explore' && type !== 'general-purpose') process.exit(0);

console.log(JSON.stringify({
  hookSpecificOutput: {
    hookEventName: 'PreToolUse',
    permissionDecision: 'deny',
    permissionDecisionReason: 'Helper guard: the built-in Explore and general-purpose helpers run on the session\'s own model, ' +
      'the most expensive one. For reading and searching, use the `scout` helper (Haiku, read-only). For writing, use ' +
      'the crew roles (/crew). A small job is done in the session itself (size lanes, #65).',
  },
}));
