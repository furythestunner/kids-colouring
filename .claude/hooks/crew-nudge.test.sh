#!/bin/bash
# Tests for crew-nudge.mjs: a message with "#" and digits must give the nudge naming the number; anything else gives
# nothing. Bad input is silent with exit 0.
# Usage: bash .claude/hooks/crew-nudge.test.sh   (exit 0 = all pass)
hook=$(cd "$(dirname "$0")" && pwd)/crew-nudge.mjs
fail=0
t() { # <nudge|none> <name> <message> [number the nudge must name]
  local out got
  out=$(node -e 'process.stdout.write(JSON.stringify({prompt: process.argv[1]}))' "$3" | node "$hook")
  if [ -n "$out" ]; then got=nudge; else got=none; fi
  if [ "$got" = nudge ] && ! printf '%s' "$out" | grep -q "names issue #$4"; then got="nudge without #$4"; fi
  if [ "$got" = "$1" ]; then echo "ok    $1: $2"; else echo "FAIL  expected $1, got $got: $2"; fail=1; fi
}
t nudge 'English' 'do #65' 65
t nudge 'Hungarian' 'csináld a #12-t' 12
t none 'no number' 'fix the typo'
t none '# without digits' 'the # sign is a hash'
t none 'colour #fff' 'make it #fff'
t none 'colour #123abc' 'use #123abc here'
out=$(printf '{bad' | node "$hook" 2>&1); code=$?
if [ -z "$out" ] && [ "$code" = 0 ]; then echo "ok    bad input silent"; else echo "FAIL  bad input: code $code, out $out"; fail=1; fi
exit $fail
