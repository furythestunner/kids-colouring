#!/bin/bash
# Tests for ground-truth.sh and .claude/hooks/session-start.sh: a scratch repo with a remote, and what the brief's
# facts must say about it. GitHub is a stand-in `gh` that answers the issues call with fixed lines.
# Usage: bash .claude/skills/session-start/ground-truth.test.sh   (exit 0 = all pass)
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail=0
g() { git -C "$r" -c user.name=t -c user.email=t@t -c commit.gpgsign=false "$@"; }
has() { # <name> <text that must be in $out>
  case $out in *"$2"*) echo "ok    $1" ;; *) echo "FAIL  $1: no \"$2\" in the output"; fail=1 ;; esac
}
hasnot() { # <name> <text that must not be in $out>
  case $out in *"$2"*) echo "FAIL  $1: \"$2\" is in the output"; fail=1 ;; *) echo "ok    $1" ;; esac
}

# The stand-in gh: issues as "status<TAB>type<TAB>number<TAB>title" (what the script's --jq prints), no pull requests.
mkdir -p "$tmp/bin"
cat >"$tmp/bin/gh" <<'GH'
#!/bin/bash
case "$*" in
  *"/issues?"*) printf 'ready\tbug\t1\tApproved one\nin-progress\tfeature\t2\tBeing built\nbacklog\tdocs\t3\tLater\nblocked\tbug\t4\tOld status\ndone\tbug\t6\tGone status\n\tbug\t5\tNo status\n' ;;
  *"/actions/workflows?"*) printf '8\tnightly\n9\tweekly job\n' ;;
  *"/actions/workflows/8/runs?"*) [ -n "$FAKE_ACTIONS" ] && printf '28\t2026-12-14\t99\n' ;;
  *"/actions/runs/99/jobs"*) echo 7 ;;
  *"/check-runs/7/annotations"*) echo "payments have failed" ;;
esac
exit 0
GH
chmod +x "$tmp/bin/gh"

r="$tmp/r"
git init -q --bare "$tmp/o.git"; git init -q -b main "$r"; g remote add origin "$tmp/o.git"
mkdir -p "$r/.claude/skills/session-start" "$r/.claude/hooks" "$r/notes"
cp "$here/ground-truth.sh" "$r/.claude/skills/session-start/"
cp "$here/../../hooks/session-start.sh" "$r/.claude/hooks/"
printf '%s\n' 'REPOS=("demo|.|origin|main|o/demo")' 'ISSUES=1' 'UNITS=0' 'FACT_FILES="notes/lessons.md"' \
  'WORK_BRANCH="work"' 'HANDOFF="notes/handoff.md"' 'DOCS="notes"' >"$r/.claude/ground-truth.conf"
printf '%s\n' '- old fact (check by 2000-01-01)' '- fresh fact (check by 2999-01-01)' '- odd (check by next year)' \
  >"$r/notes/lessons.md"
printf '# Handoff\n\n## Next\n\n1. The marker task\n' >"$r/notes/handoff.md"
g add -A; g commit -qm first; g push -q -u origin main 2>/dev/null
g checkout -q -b work; g push -q -u origin work 2>/dev/null; g checkout -q main
gt() { (cd "$r" && PATH="$tmp/bin:$PATH" bash .claude/skills/session-start/ground-truth.sh "$@" 2>&1); }

# 1. Facts: a due one and a badly written tag are listed, a fresh one is not.
out=$(gt); code=$?
[ "$code" = 0 ] && echo "ok    exit 0 when every probe answers" || { echo "FAIL  exit $code, expected 0"; fail=1; }
has "due fact listed" "notes/lessons.md:1 (due 2000-01-01)"
has "bad tag listed" "BAD TAG (check by next year)"
hasnot "fresh fact not listed" "fresh fact"
has "ends complete" "GROUND TRUTH: complete"
has "no waiting, no old steps" "== OLD STEPS: none"
# 2. The repo: pushed and clean.
has "clean checkout" ". [main]: = origin/main"
# 3. Issues: three statuses in order, an old or missing status asks for a label.
has "in progress first" "in-progress (1):"
has "ready listed" "#1 [bug] Approved one"
has "backlog listed, with the old Blocked one" "backlog (2):"
has "old Blocked shown as backlog" "#4 [bug] Old status (label is still Status: Blocked"
has "old Done needs a label" "#6 [bug] Gone status (status: done)"
has "no status needs a label" "#5 [bug] No status (status: none)"
hasnot "no merge mode line" "MERGE MODE"

hasnot "Actions fine: no line" "GitHub Actions FAILING"
out=$(FAKE_ACTIONS=1 gt --no-fetch)
has "Actions failing: named with count, date and reason" "nightly: 28 run(s) in a row since 2026-12-14: payments have failed"
hasnot "Actions failing: a job that passes is not named" "weekly job"

# 3b. Old steps, on the work branch: a Waiting item 14+ days old is listed with its age; a fresh one, one on hold and
#     one outside Waiting are not. A hold date in another spelling is called out.
g checkout -q work
cp "$r/notes/handoff.md" "$tmp/handoff.keep"
printf '%s\n' '# Handoff' '' '## Waiting for the user' '' '- 🟡 Ancient step (added 2000-01-01, about 2 min): click it.' \
  "- 🟡 Fresh step (added $(date +%F)): click." '- 🟡 Parked step (added 2000-01-01, hold until 2999-01-01): later.' \
  '- 🟡 Wrapped' '  step (added 2000-01-02): yes.' '- 🟡 Typo hold (added 2000-01-01, hold until soon): y.' \
  '' '## Unfinished' '' '- 🟡 Not waiting (added 2000-01-01).' \
  >"$r/notes/handoff.md"
out=$(gt --no-fetch)
has "old step listed" "(added 2000-01-01): Ancient step"
has "wrapped old step listed" "(added 2000-01-02): Wrapped step"
hasnot "fresh step not listed" "Fresh step"
hasnot "step on hold not listed" "Parked step"
hasnot "outside Waiting not listed" "Not waiting"
has "bad hold date called out" "BAD HOLD DATE, write it as hold until YYYY-MM-DD: Typo hold"
cp "$r/notes/handoff.md" "$tmp/handoff.old"; cp "$tmp/handoff.keep" "$r/notes/handoff.md"; g checkout -q main
# On another branch the handoff comes from origin's work branch (here without Waiting), not this checkout's copy.
cp "$tmp/handoff.old" "$r/notes/handoff.md"
out=$(gt --no-fetch)
has "other branch reads the work branch's handoff" "== OLD STEPS: none"
cp "$tmp/handoff.keep" "$r/notes/handoff.md"

# 4. Work that is only here: an unpushed commit and a loose file.
echo x >"$r/code.sh"; g add -A; g commit -qm code; echo y >"$r/loose.txt"
out=$(gt --no-fetch)
has "unpushed and uncommitted work" "ahead 1 / behind 0 of origin/main, 1 uncommitted"
rm "$r/loose.txt"

# 5. The session start hook, as a cloud session on another branch: it moves to the work branch and prints the
#    handoff; no skills list, no measured rounds. Code newer than the handoff is called out.
g push -q origin main 2>/dev/null
# Work is level with main here, so the main merge at start (#86) has nothing to bring; it is tested below.
g checkout -q work; g merge -q --no-edit main
echo >>"$r/notes/handoff.md"; g add -A; g commit -qm "handoff after code"; g push -q origin work 2>/dev/null; g checkout -q main; g checkout -q -b claude/x
# The hook's own merge needs a git identity: CI has none, so the test gives one.
ss() { (cd "$r" && PATH="$tmp/bin:$PATH" CLAUDE_PROJECT_DIR="$r" CLAUDE_CODE_REMOTE=true GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t \
  GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t bash .claude/hooks/session-start.sh 2>&1); }
out=$(ss)
has "start: asks for the brief first" "Your FIRST reply in this session OPENS with the brief"
has "start: moved to the work branch" "Switched from 'claude/x' to work"
has "start: ground truth ran" "GROUND TRUTH: complete"
has "start: handoff printed" "The marker task"
has "start: handoff is current" "0 code commit(s) since"
hasnot "start: no cheat sheet" "CHEATSHEET.md"
hasnot "start: no rounds" "rounds.md"
echo z >"$r/more.sh"; g add -A; g commit -qm "more code"; g push -q origin work 2>/dev/null
out=$(ss)
has "start: stale handoff called out" "STALE HANDOFF"
# The off switch on the work branch: a session that starts on another branch still says so, and stops there.
: >"$r/.claude/workflow-off"; g add -A; g commit -qm off; g push -q origin work 2>/dev/null; g checkout -q claude/x
out=$(ss)
has "start: off switch seen after the move" "WORKFLOW OFF"
hasnot "start: off, no ground truth" "GROUND TRUTH"
rm "$r/.claude/workflow-off"; g add -A; g commit -qm on; g push -q origin work 2>/dev/null
# Main moved on (#86): a clean merge is brought into the work branch and pushed.
g checkout -q main; echo m1 >"$r/main1.txt"; g add -A; g commit -qm main1; g push -q origin main 2>/dev/null
g checkout -q claude/x
out=$(ss)
has "start: main brought in" "Brought 1 commit(s) from main into work"
g fetch -q origin; g merge-base --is-ancestor origin/main origin/work && echo "ok    start: origin/work holds main's commit" \
  || { echo "FAIL  start: origin/work lacks main's commit"; fail=1; }
out=$(ss)
hasnot "start: level with main, nothing new" "Brought"
# Main and work change the same line: the merge is aborted, the brief warns, work stays as it was.
g checkout -q work; echo w >"$r/clash.txt"; g add -A; g commit -qm wclash; g push -q origin work 2>/dev/null
g checkout -q main; echo m >"$r/clash.txt"; g add -A; g commit -qm mclash; g push -q origin main 2>/dev/null
g checkout -q claude/x; before=$(g rev-parse work)
out=$(ss)
has "start: conflict warned, file named" "merge has conflicts (clash.txt)"
hasnot "start: conflict, no merge said" "Brought"
[ "$(g rev-parse work)" = "$before" ] && [ ! -e "$r/.git/MERGE_HEAD" ] && echo "ok    start: conflict left work unchanged, no merge in progress" \
  || { echo "FAIL  start: work changed or merge in progress"; fail=1; }
# Back to level, so section 6 sees what it saw before.
g checkout -q work; g merge -q -s ours --no-edit origin/main 2>/dev/null; g push -q origin work 2>/dev/null; g checkout -q claude/x

# 6. On the PC: a merged branch gone from GitHub is deleted; one with an unmerged commit, the work branch and a
#    branch never pushed stay.
g checkout -q main; g pull -q origin work 2>/dev/null; g push -q origin main 2>/dev/null
g checkout -q -b work-done; g push -q -u origin work-done 2>/dev/null
g checkout -q -b work-open; echo o >"$r/open.sh"; g add -A; g commit -qm open; g push -q -u origin work-open 2>/dev/null
g checkout -q -b work-local main
g checkout -q main; g push -q origin --delete work-done work-open work 2>/dev/null
# The PC run clears CLAUDE_CODE_REMOTE: run from a cloud session, the test would otherwise take the cloud path.
out=$(cd "$r" && PATH="$tmp/bin:$PATH" CLAUDE_PROJECT_DIR="$r" CLAUDE_CODE_REMOTE= bash .claude/hooks/session-start.sh 2>&1)
has "pc: merged branch deleted" "merged local branch(es), already gone from GitHub: work-done"
for b in work-open work work-local; do
  g rev-parse -q --verify "refs/heads/$b" >/dev/null && echo "ok    pc: $b kept" || { echo "FAIL  pc: $b deleted"; fail=1; }
done
exit $fail
