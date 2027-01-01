#!/bin/bash
# Tests for wake-pc.mjs (and the skill's wake.sh) against a fake gh command.
# Usage: bash .claude/hooks/wake-pc.test.sh   (exit 0 = all pass)
here=$(cd "$(dirname "$0")" && pwd)
hook=$here/wake-pc.mjs
wake=$here/../skills/wake-pc/wake.sh
tmp=$(mktemp -d)
fail=0
log=$tmp/posts.log; : >"$log"
# Fake gh on PATH: a post (-f body=...) is recorded and answers a time; a read answers the reply in $tmp/reply.
mkdir -p "$tmp/bin"
cat >"$tmp/bin/gh" <<EOF
#!/bin/bash
[ -n "\$FAKE_GH_FAIL" ] && exit 1
case " \$* " in
  *" -f body="*) echo wake >>"$log"; echo 2026-12-12T10:00:00Z ;;
  *) cat "$tmp/reply" 2>/dev/null ;;
esac
EOF
# wake.sh waits 10 s between two reads: a short sleep here keeps this test at seconds instead of 45 s.
printf '#!/bin/bash\nexec "%s" 0.2\n' "$(command -v sleep)" >"$tmp/bin/sleep"
chmod +x "$tmp/bin/gh" "$tmp/bin/sleep"
trap 'rm -rf "$tmp"' EXIT
export PATH=$tmp/bin:$PATH
n=0
# transcript <assistant text> [bash command run this turn]
transcript() {
  local f=$tmp/t$((n++)).jsonl
  node -e '
    const [text, cmd] = process.argv.slice(1);
    const l = [{ type: "user", message: { content: "do the task" } }];
    if (cmd) l.push({ type: "assistant", message: { content: [{ type: "tool_use", name: "Bash", input: { command: cmd } }] } });
    l.push({ type: "assistant", message: { content: [{ type: "text", text }] } });
    console.log(l.map(x => JSON.stringify(x)).join("\n"));' "$1" "$2" >"$f"
  echo "$f"
}
# t <expect: block|allow> <expect posts: 0|1> <name> <remote true|false> <issue> <input JSON>
t() {
  local before after out got
  before=$(wc -l <"$log")
  out=$(echo "$6" | CLAUDE_CODE_REMOTE=$4 WAKE_PC_ISSUE=$5 TMPDIR=$tmp/stamps node "$hook")
  after=$(wc -l <"$log")
  case $out in *'"block"'*) got=block ;; *) got=allow ;; esac
  if [ "$got" = "$1" ] && [ $((after - before)) = "$2" ]; then echo "ok    $1, $2 post(s): $3"
  else echo "FAIL  expected $1 with $2 post(s), got $got with $((after - before)): $3 ($out)"; fail=1; fi
}
mkdir -p "$tmp/stamps"
t allow 1 'device tool sends the wake request' true o/r#12 '{"hook_event_name":"PreToolUse","tool_name":"mcp__hearthbot__list_devices"}'
t allow 0 'second device tool within 5 min: no second request' true o/r#12 '{"hook_event_name":"PreToolUse","tool_name":"mcp__hearthbot__start_remote_control"}'
rm -f "$tmp/stamps/wake-pc-sent"
t allow 1 'computer use tool sends it too' true o/r#12 '{"hook_event_name":"PreToolUse","tool_name":"mcp__remote-devices__computer_screenshot"}'
rm -f "$tmp/stamps/wake-pc-sent"
t allow 0 'other tool: nothing' true o/r#12 '{"hook_event_name":"PreToolUse","tool_name":"Bash"}'
t allow 0 'not a cloud session: nothing' false o/r#12 '{"hook_event_name":"PreToolUse","tool_name":"mcp__hearthbot__list_devices"}'
t allow 0 'no issue: nothing' true '' '{"hook_event_name":"PreToolUse","tool_name":"mcp__hearthbot__list_devices"}'
tr=$(transcript 'Done. Run the script on your PC when you are back.')
t block 1 'reply hands work to the PC' true o/r#12 "{\"hook_event_name\":\"Stop\",\"session_id\":\"s1\",\"transcript_path\":\"$tr\"}"
rm -f "$tmp/stamps/wake-pc-sent"
t allow 0 'same session again: once only' true o/r#12 "{\"hook_event_name\":\"Stop\",\"session_id\":\"s1\",\"transcript_path\":\"$tr\"}"
tr=$(transcript 'A gépeden futtasd le a szkriptet.')
t block 1 'Hungarian hand-off' true o/r#12 "{\"hook_event_name\":\"Stop\",\"session_id\":\"s2\",\"transcript_path\":\"$tr\"}"
rm -f "$tmp/stamps/wake-pc-sent"
tr=$(transcript 'The PC is offline, so I waited.' 'bash .claude/skills/wake-pc/wake.sh')
t allow 0 'wake script already ran this turn' true o/r#12 "{\"hook_event_name\":\"Stop\",\"session_id\":\"s3\",\"transcript_path\":\"$tr\"}"
tr=$(transcript 'The pull request is open and the checks pass.')
t allow 0 'plain reply' true o/r#12 "{\"hook_event_name\":\"Stop\",\"session_id\":\"s4\",\"transcript_path\":\"$tr\"}"
t allow 0 'stop hook already active' true o/r#12 "{\"hook_event_name\":\"Stop\",\"session_id\":\"s5\",\"stop_hook_active\":true,\"transcript_path\":\"$tr\"}"

# wake.sh: exit codes.
w() { # <expect exit> <name> <issue>
  WAKE_PC_ISSUE=$3 bash "$wake" 2 >/dev/null; local c=$?
  if [ "$c" = "$1" ]; then echo "ok    wake.sh exit $1: $2"; else echo "FAIL  wake.sh expected exit $1, got $c: $2"; fail=1; fi
}
w 2 'no issue' ''
w 2 'issue without a number' 'o/r'
FAKE_GH_FAIL=1 WAKE_PC_ISSUE='o/r#12' bash "$wake" 15 >/dev/null; c=$?
if [ "$c" = 3 ]; then echo "ok    wake.sh exit 3: comment not posted"; else echo "FAIL  wake.sh expected exit 3, got $c"; fail=1; fi
printf 'wake\nup\n' >"$tmp/reply"; w 0 'Home Assistant answers up' 'o/r#12'
printf 'wake\nfail\n' >"$tmp/reply"; w 4 'Home Assistant answers fail' 'o/r#12'
printf 'wake\nupdate\n' >"$tmp/reply"; w 5 'only an exact up counts' 'o/r#12'
exit $fail
