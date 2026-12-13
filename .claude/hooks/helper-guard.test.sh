#!/bin/bash
# Tests for helper-guard.mjs: each case is a tool call, and whether the guard must block it.
# Usage: bash .claude/hooks/helper-guard.test.sh   (exit 0 = all pass)
cd "$(dirname "$0")" || exit 1
fail=0
t() { # <block|allow> <tool> <tool_input JSON>
  local out got
  out=$(printf '{"tool_name":"%s","tool_input":%s}' "$2" "$3" | node helper-guard.mjs)
  case $out in *'"deny"'*) got=block ;; *) got=allow ;; esac
  if [ "$got" = "$1" ]; then echo "ok    $1: $2 $3"; else echo "FAIL  expected $1, got $got: $2 $3"; fail=1; fi
}
for tool in Agent Task; do
  t block $tool '{"subagent_type":"Explore","prompt":"x"}'
  t block $tool '{"subagent_type":"general-purpose","prompt":"x"}'
  t block $tool '{"prompt":"x"}'
  t block $tool '{"subagent_type":"","prompt":"x"}'
done
for type in scout implementer reviewer web-fetch claude-code-guide; do
  t allow Agent "{\"subagent_type\":\"$type\",\"prompt\":\"x\"}"
done
t allow Bash '{"command":"ls"}'
# Bad input: silent, exit 0.
for bad in '' 'not json' '[]' 'null'; do
  out=$(printf '%s' "$bad" | node helper-guard.mjs 2>&1); rc=$?
  if [ -z "$out" ] && [ $rc -eq 0 ]; then echo "ok    silent on bad input: '$bad'"; else echo "FAIL  bad input '$bad': rc=$rc out=$out"; fail=1; fi
done
exit $fail
