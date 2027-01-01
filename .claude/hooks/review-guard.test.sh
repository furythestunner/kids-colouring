#!/bin/bash
# Tests for review-guard.mjs: each case is a transcript and a tool call, and whether the guard must block it.
# Usage: bash .claude/hooks/review-guard.test.sh   (exit 0 = all pass)
cd "$(dirname "$0")" || exit 1
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
command -v cygpath >/dev/null && tmp=$(cygpath -m "$tmp") # node on Windows needs C:/...
fail=0
export CLAUDE_PROJECT_DIR="$tmp" # not a git repo: the notes-only check cannot tell, so a review is needed
none='{"type":"user","message":{"content":"open the PR"}}'
skill='{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Skill","input":{"skill":"code-review","args":"main...HEAD"}}]}}'
typed='{"type":"user","message":{"content":"<command-name>/code-review</command-name>"}}'
mention='{"type":"user","message":{"content":"did you run code-review?"}}'
t() { # <block|allow> <transcript line> <tool> <tool_input JSON>
  local out got
  echo "$2" >"$tmp/t.jsonl"
  out=$(printf '{"tool_name":"%s","tool_input":%s,"transcript_path":"%s","tool_use_id":"t2"}' "$3" "$4" "$tmp/t.jsonl" | node review-guard.mjs)
  case $out in *'"deny"'*) got=block ;; *) got=allow ;; esac
  if [ "$got" = "$1" ]; then echo "ok    $1: $3 $4"; else echo "FAIL  expected $1, got $got: $3 $4 after $2"; fail=1; fi
}
pr=mcp__github__create_pull_request
t block "$none" $pr '{"title":"x"}'
t block "$mention" $pr '{"title":"x"}'
t block "$none" Bash '{"command":"gh pr create -t x -b y"}'
t allow "$skill" $pr '{"title":"x"}'
t allow "$typed" Bash '{"command":"gh pr create -t x -b y"}'
t allow "$none" Bash '{"command":"git commit -m \"gh pr create next\""}'
t allow "$none" mcp__github__list_pull_requests '{}'
# gh api: how a cloud session opens a pull request (gh pr create needs GraphQL, which is blocked there).
t block "$none" Bash '{"command":"gh api repos/o/repo/pulls -f title=x -f head=work -f base=main"}'
t block "$none" Bash '{"command":"git push && gh api -X POST \"repos/o/repo/pulls\" --input b.json"}'
t allow "$skill" Bash '{"command":"gh api repos/o/repo/pulls -f title=x -f head=work"}'
t allow "$none" Bash '{"command":"gh api repos/o/repo/pulls"}'
t allow "$none" Bash '{"command":"gh api -X GET repos/o/repo/pulls -f state=open"}'
t allow "$none" Bash '{"command":"gh api -X PATCH repos/o/repo/pulls/12 -f body=y"}'
t allow "$none" Bash '{"command":"gh api repos/o/repo/issues/12/comments -f \"body=a; gh api repos/o/repo/pulls -f x=1\""}'
# A Gemini review through agy counts; agy without the review settings, or the settings named without agy, does not.
gem='{"type":"assistant","message":{"content":[{"type":"tool_use","name":"PowerShell","input":{"command":"& $agy -p \"review\" --settings \"C:\\\\s\\\\agy-review-settings.json\""}}]}}'
gembash='{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"\"$LOCALAPPDATA/agy/bin/agy.exe\" -p review --settings x/agy-review-settings.json"}}]}}'
gemedit='{"type":"assistant","message":{"content":[{"type":"tool_use","name":"PowerShell","input":{"command":"& $agy -p \"do it\" --settings \"C:\\\\s\\\\agy-edit-settings.json\""}}]}}'
gemcat='{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"cat x/agy-review-settings.json"}}]}}'
t allow "$gem" Bash '{"command":"gh pr create -t x -b y"}'
t allow "$gembash" $pr '{"title":"x"}'
t block "$gemedit" $pr '{"title":"x"}'
t block "$gemcat" $pr '{"title":"x"}'
gemmsg='{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"git commit -m \"let agy run with agy-review-settings.json\""}}]}}'
gemgrep='{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"rg agy x/agy-review-settings.json"}}]}}'
gemfail='{"type":"assistant","message":{"content":[{"type":"tool_use","id":"g1","name":"PowerShell","input":{"command":"& $agy -p review --settings \"C:\\\\s\\\\agy-review-settings.json\""}}]}}'$'\n''{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"g1","is_error":true,"content":"not signed in"}]}}'
gemok='{"type":"assistant","message":{"content":[{"type":"tool_use","id":"g1","name":"PowerShell","input":{"command":"& $agy -p review --settings \"C:\\\\s\\\\agy-review-settings.json\""}}]}}'$'\n''{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"g1","content":"no findings"}]}}'
gemspace='{"type":"assistant","message":{"content":[{"type":"tool_use","name":"PowerShell","input":{"command":"& \"C:\\\\Users\\\\a b\\\\agy\\\\bin\\\\agy.exe\" -p review --settings \"C:\\\\a b\\\\agy-review-settings.json\""}}]}}'
t block "$gemmsg" $pr '{"title":"x"}'
t block "$gemgrep" $pr '{"title":"x"}'
t block "$gemfail" $pr '{"title":"x"}'
t allow "$gemok" $pr '{"title":"x"}'
t allow "$gemspace" $pr '{"title":"x"}'
opened='{"type":"assistant","message":{"content":[{"type":"tool_use","id":"t1","name":"mcp__github__create_pull_request","input":{"title":"first"}}]}}'
now='{"type":"assistant","message":{"content":[{"type":"tool_use","id":"t2","name":"mcp__github__create_pull_request","input":{"title":"second"}}]}}'
t block "$skill"$'\n'"$opened" $pr '{"title":"second"}'
t allow "$skill"$'\n'"$opened"$'\n'"$skill" $pr '{"title":"second"}'
t allow "$skill"$'\n'"$now" $pr '{"title":"second"}'
# Notes only: a clone whose branch changes only notes/ against origin/main opens without a review.
repo="$tmp/repo"; git init -q -b main "$repo" && cd "$repo" || exit 1
git config user.email t@t && git config user.name t
echo a >README.md && git add . && git commit -qm base && git update-ref refs/remotes/origin/main HEAD
git checkout -qb work && mkdir notes && echo n >notes/handoff.md && git add . && git commit -qm notes
cd - >/dev/null || exit 1
export CLAUDE_PROJECT_DIR="$repo"
t allow "$none" $pr '{"title":"x","base":"main"}'
t allow "$none" Bash '{"command":"gh pr create -B main -t x -b y"}'
(cd "$repo" && git remote add origin https://github.com/o/repo)
t allow "$none" $pr '{"title":"x","base":"main","owner":"o","repo":"repo"}'
t block "$none" $pr '{"title":"x","base":"main","owner":"o","repo":"other"}'
t block "$none" Bash '{"command":"gh pr create -R o/other -B main -t x -b y"}'
(cd "$repo" && git update-ref refs/remotes/origin/work HEAD)
t allow "$none" Bash '{"command":"gh api repos/o/repo/pulls -f title=x -f head=work -f base=main"}'
t block "$none" Bash '{"command":"gh api repos/o/other/pulls -f title=x -f head=work -f base=main"}'
(cd "$repo" && echo b >>README.md && git commit -qam code)
t block "$none" $pr '{"title":"x","base":"main"}'
t block "$none" $pr '{"title":"x","base":"nosuchbranch"}'
# cwd wins over CLAUDE_PROJECT_DIR (#83): the project dir (code change) would need a review; cwd is a notes-only clone.
notes_repo="$tmp/notes-repo"; git init -q -b main "$notes_repo"
(cd "$notes_repo" && git config user.email t@t && git config user.name t && echo a >README.md && git add . && git commit -qm base &&
  git update-ref refs/remotes/origin/main HEAD && git checkout -qb work && mkdir notes && echo n >notes/h.md && git add . && git commit -qm notes)
out=$(printf '{"tool_name":"mcp__github__create_pull_request","tool_input":{"title":"x","base":"main"},"cwd":"%s","transcript_path":"%s","tool_use_id":"t2"}' "$notes_repo" "$tmp/t.jsonl" | node review-guard.mjs)
case $out in *'"deny"'*) echo "FAIL  cwd did not win over CLAUDE_PROJECT_DIR: $out"; fail=1 ;; *) echo "ok    allow: cwd wins over CLAUDE_PROJECT_DIR" ;; esac
out=$(printf '{bad' | node review-guard.mjs 2>&1); code=$?
if [ $code -eq 0 ] && [ -z "$out" ]; then echo "ok    bad input: silent, exit 0"; else echo "FAIL  bad input: exit $code: $out"; fail=1; fi
exit $fail
