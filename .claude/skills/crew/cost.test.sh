#!/bin/bash
# Tests for cost.mjs: fake transcripts in a scratch dir, checks of the printed lines.
# Usage: bash .claude/skills/crew/cost.test.sh   (exit 0 = all pass)
cost=$(cd "$(dirname "$0")" && pwd)/cost.mjs
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail=0
chk() { # <name> <output> <pattern>
  if grep -Eq "$3" <<<"$2"; then echo "ok    $1"; else echo "FAIL  $1 (wanted /$3/)"; echo "$2" | sed 's/^/      /'; fail=1; fi
}
a() { # <id> <model> <in> <out> [extra json fields]  one assistant line
  echo "{\"type\":\"assistant\"$5,\"message\":{\"id\":\"$1\",\"model\":\"$2\",\"usage\":{\"input_tokens\":$3,\"cache_creation_input_tokens\":0,\"cache_read_input_tokens\":0,\"output_tokens\":$4}}}"
}
use() { echo "{\"type\":\"assistant\",\"message\":{\"id\":\"m$1\",\"model\":\"opus\",\"usage\":{\"input_tokens\":1,\"output_tokens\":1},\"content\":[{\"type\":\"tool_use\",\"id\":\"$1\",\"name\":\"$2\",\"input\":{\"subagent_type\":\"$3\"}}]}}"; }
res() { echo "{\"type\":\"user\",\"toolUseResult\":{\"agentId\":\"$2\"},\"message\":{\"content\":[{\"type\":\"tool_result\",\"tool_use_id\":\"$1\"}]}}"; }

# (a) subagents folder, linked by toolUseResult.agentId
mkdir -p "$tmp/a/s1/subagents"
{ a u1 opus 100 10; use t1 Agent scout; use t2 Task implementer; res t1 aaa111; res t2 bbb222; } >"$tmp/a/s1.jsonl"
a h1 haiku 1000 50 >"$tmp/a/s1/subagents/agent-aaa111.jsonl"
a h2 sonnet 2000 80 >"$tmp/a/s1/subagents/agent-bbb222.jsonl"
o=$(node "$cost" "$tmp/a/s1.jsonl")
chk "a scout on haiku" "$o" "scout +haiku +1000"
chk "a implementer on sonnet" "$o" "implementer +sonnet +2000"
chk "a summary" "$o" "summary: .*2 helpers: .*1 on haiku"

# (b) same message.id twice counts once
mkdir -p "$tmp/b/s1/subagents"
{ a u1 opus 100 10; use t1 Agent scout; res t1 aaa111; } >"$tmp/b/s1.jsonl"
{ a h1 haiku 1000 50; a h1 haiku 1000 50; } >"$tmp/b/s1/subagents/agent-aaa111.jsonl"
o=$(node "$cost" "$tmp/b/s1.jsonl")
chk "b counted once" "$o" "scout +haiku +1000 +0 +50 +1"

# (c) old style isSidechain entries in the main file
{ a u1 opus 100 10; use t1 Agent reviewer; res t1 ccc333; a h1 sonnet 700 30 ',"isSidechain":true,"agentId":"ccc333"'; } >"$tmp/c.jsonl"
o=$(node "$cost" "$tmp/c.jsonl")
chk "c old style helper" "$o" "reviewer +sonnet +700"
chk "c main apart" "$o" "main +session +opus +101"

# (d) no link: role unknown
mkdir -p "$tmp/d/s1/subagents"
a u1 opus 100 10 >"$tmp/d/s1.jsonl"
a h1 haiku 5 5 >"$tmp/d/s1/subagents/agent-zzz999.jsonl"
o=$(node "$cost" "$tmp/d/s1.jsonl")
chk "d unknown role" "$o" "unknown +haiku"

# (e) missing file
o=$(node "$cost" "$tmp/nope.jsonl"); rc=$?
[ "$rc" = 1 ] && echo "ok    e exit 1" || { echo "FAIL  e exit $rc"; fail=1; }
chk "e message" "$o" "nope.jsonl"
exit $fail
