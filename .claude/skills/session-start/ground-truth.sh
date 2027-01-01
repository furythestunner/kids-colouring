#!/usr/bin/env bash
#
# ground-truth.sh — what is TRUE right now, read from git, GitHub and the machine.
#
# notes/handoff.md, the issue labels and questions.md are CLAIMS written by a past session; this script prints the FACTS
# they are checked against. /session-start runs it before reading the handoff, /handoff before writing one, so the
# reader and the writer look at the same picture.
#
# Generic (from the workflow repo): WHAT to look at lives in .claude/ground-truth.conf. Upgrade this file from the
# workflow repo; never put project data in it.
#
# Read-only, apart from `git fetch` of the remotes named in the config (so "pushed" means pushed). --no-fetch skips
# it. Exit 0 = every probe answered. Exit 2 = at least one probe failed: its section says UNKNOWN, never "clean".
#
# Usage: bash .claude/skills/session-start/ground-truth.sh [--no-fetch]

set -uo pipefail

# Physical path and the path as typed, both matched against background jobs. Paths that git prints are compared
# with `-ef` (same directory), never as strings: git spells them its own way (symlinks resolved, C:/ on Windows).
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd -P)
ROOT_TYPED=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
CONF="$ROOT/.claude/ground-truth.conf"

# Defaults, overridden by the config: the project root itself is the one repo.
REPOS=("$(basename "$ROOT")|.|origin||")
KEEP_LOCAL=""
UNITS=1
ISSUES=1
FACT_FILES="notes/lessons.md"
HANDOFF="notes/handoff.md"
OLD_DAYS=14
# shellcheck source=/dev/null
[ -f "$CONF" ] && . "$CONF"

FETCH=1
[ "${1:-}" = "--no-fetch" ] && FETCH=0
FAILED=0
unknown() { echo "  UNKNOWN: $*"; FAILED=$((FAILED + 1)); }

relpath() { # <path from git>: relative to ROOT when inside it, else as given
  local p=$1 suffix=""
  while :; do
    if [ "$p" -ef "$ROOT" ]; then echo "${suffix:-.}"; return; fi
    suffix="${p##*/}${suffix:+/$suffix}"
    p=${p%/*}
    # Stop at "/" or at a bare drive ("C:" is the current directory on drive C, not its root).
    case $p in */*) ;; *) break ;; esac
  done
  echo "$1"
}

# A probe must not hang the session. GNU `timeout` or Homebrew's `gtimeout` if it works (on Windows, System32's
# unrelated timeout.exe can come first on the PATH), else poll and kill (stock macOS).
TIMEOUT_CMD=""
for t in timeout gtimeout; do
  command -v "$t" >/dev/null && "$t" 1 true </dev/null >/dev/null 2>&1 && { TIMEOUT_CMD=$t; break; }
done
with_timeout() { # <seconds> <command...>
  local secs=$1 pid n=0
  shift
  if [ -n "$TIMEOUT_CMD" ]; then "$TIMEOUT_CMD" "$secs" "$@"; return; fi
  "$@" &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$n" -ge $((secs * 10)) ]; then
      kill "$pid" 2>/dev/null
      wait "$pid" 2>/dev/null
      return 124
    fi
    sleep 0.1
    n=$((n + 1))
  done
  wait "$pid"
}

echo "GROUND TRUTH — $(date '+%Y-%m-%d %H:%M %Z')"

# Facts that can go stale end with exactly "(check by YYYY-MM-DD)". Due ones come first: the brief names them
# before anything relies on them. A tag in another spelling is listed too, since this script cannot read it.
echo
stale=""
today=$(date +%F)
# The shared lessons (synced from the master copy) carry facts too, in every repo
for f in .claude/rules/shared-lessons.md .claude/lessons/shared-facts.md; do
  case " $FACT_FILES " in *" $f "*) ;; *) FACT_FILES="$FACT_FILES $f" ;; esac
done
for f in $FACT_FILES; do
  [ -f "$ROOT/$f" ] || continue
  out=$(awk -v today="$today" -v f="$f" '
    { low = tolower($0); rest = $0; text = $0
      sub(/^[ \t]*[-*][ \t]*/, "", text)
      if (length(text) > 140) text = substr(text, 1, 137) "..."
      while ((i = index(low, "(check by")) > 0) {
        tag = substr(rest, i); j = index(tag, ")"); tag = j ? substr(tag, 1, j) : tag
        low = substr(low, i + length(tag)); rest = substr(rest, i + length(tag))
        if (tag == "(check by YYYY-MM-DD)") continue  # the format itself, written out as an example
        if (tag ~ /^\(check by [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\)$/) {
          d = substr(tag, 11, 10)
          if (d <= today) printf "  %s:%d (due %s): %s\n", f, NR, d, text
        } else printf "  %s:%d BAD TAG %s, write it as (check by YYYY-MM-DD): %s\n", f, NR, tag, text
      } }' "$ROOT/$f")
  [ -n "$out" ] && stale+="$out"$'\n'
done
if [ -n "$stale" ]; then
  echo "== STALE FACTS (past their check-by date: say these first, re-check before relying on them)"
  printf '%s' "$stale"
else
  echo "== STALE FACTS: none (checked: ${FACT_FILES:-nothing})"
fi

# The user's own steps (Waiting in the handoff, each "- 🟡 ... (added YYYY-MM-DD ...") that sit for OLD_DAYS or more
# get skipped brief after brief. Listed here so the brief marks them OLD and asks: do it, drop it, or put it on hold.
# An item with "hold until YYYY-MM-DD" is left out until that date. The handoff lives on WORK_BRANCH: from another
# branch (a feature worktree on the PC), read the pushed copy there, since the file in this checkout is main's old one.
echo
[[ $OLD_DAYS =~ ^[0-9]+$ ]] || OLD_DAYS=14
handoff_text=""
if [ -n "${WORK_BRANCH:-}" ] && [ "$(git -C "$ROOT" branch --show-current 2>/dev/null)" != "$WORK_BRANCH" ]; then
  handoff_text=$(git -C "$ROOT" show "origin/$WORK_BRANCH:$HANDOFF" 2>/dev/null)
fi
[ -z "$handoff_text" ] && [ -f "$ROOT/$HANDOFF" ] && handoff_text=$(cat "$ROOT/$HANDOFF")
if [ -z "$handoff_text" ]; then
  echo "== OLD STEPS: UNKNOWN, no handoff at $HANDOFF"
else
  old=$(printf '%s\n' "$handoff_text" | awk -v today="$today" -v limit="$OLD_DAYS" '
    function jdn(d,  y, m, a) {
      y = substr(d, 1, 4) + 0; m = substr(d, 6, 2) + 0; a = int((14 - m) / 12); y += 4800 - a; m += 12 * a - 3
      return substr(d, 9, 2) + int((153 * m + 2) / 5) + 365 * y + int(y / 4) - int(y / 100) + int(y / 400) - 32045
    }
    function check(item,  t, i, added, bad, age) {
      if (item == "") return
      if (!match(item, /added [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) return
      added = substr(item, RSTART + 6, 10)
      bad = ""
      if (match(item, /hold until [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) {
        if (substr(item, RSTART + 11, 10) > today) return
      } else if (index(item, "hold until") > 0) bad = " BAD HOLD DATE, write it as hold until YYYY-MM-DD:"
      age = jdn(today) - jdn(added)
      if (age < limit) return
      t = item; sub(/^-[ \t]*/, "", t); sub(/^🟡[ \t]*/, "", t)
      if ((i = index(t, " (added")) > 0) t = substr(t, 1, i - 1)
      printf "  %d days (added %s):%s %s\n", age, added, bad, t
    }
    { sub(/\r$/, "") }
    /^## / { check(item); item = ""; inw = ($0 ~ /^## Waiting/); next }
    !inw { next }
    /^- / { check(item); item = $0; next }
    /^[ \t]+[^ \t]/ && item != "" { t = $0; sub(/^[ \t]+/, "", t); item = item " " t; next }
    { check(item); item = "" }
    END { check(item) }')
  if [ -n "$old" ]; then
    echo "== OLD STEPS (the user's Waiting steps, $OLD_DAYS days or older: in the brief, mark each OLD and ask: do it, drop it, or hold it until a date)"
    printf '%s\n' "$old"
  else
    echo "== OLD STEPS: none (no Waiting step is $OLD_DAYS days old, or it is on hold)"
  fi
fi

root_listed=0
for spec in "${REPOS[@]}"; do
  IFS='|' read -r name dir remote def gh_repo <<<"$spec"
  case $dir in /*) repo=$dir ;; *) repo="$ROOT/$dir" ;; esac
  [ "$repo" -ef "$ROOT" ] && root_listed=1
  echo
  echo "== $name ($dir)"

  if ! git -C "$repo" rev-parse --git-dir >/dev/null 2>&1; then
    unknown "$repo is not a git checkout"
    continue
  fi

  # The remote and its default branch. No remote at all is a finding, not a failure: nothing here is pushed.
  base=""
  if ! git -C "$repo" remote get-url "$remote" >/dev/null 2>&1; then
    echo "  ⚠ no remote '$remote': nothing in this repo is pushed anywhere"
  else
    if [ "$FETCH" = 1 ] && ! with_timeout 60 git -C "$repo" fetch --quiet --prune "$remote" 2>/dev/null; then
      unknown "git fetch $remote failed: everything below compares against a STALE $remote"
    fi
    if [ -z "$def" ]; then
      def=$(git -C "$repo" symbolic-ref -q --short "refs/remotes/$remote/HEAD" 2>/dev/null)
      def=${def#"$remote"/}
    fi
    for d in "$def" main master; do
      [ -n "$d" ] && git -C "$repo" rev-parse -q --verify "refs/remotes/$remote/$d" >/dev/null && { def=$d; break; }
    done
    if git -C "$repo" rev-parse -q --verify "refs/remotes/$remote/$def" >/dev/null 2>&1; then
      base="$remote/$def"
      echo "  $base: $(git -C "$repo" log -1 --format='%h %cd %s' --date=format:'%m-%d %H:%M' "$base")"
    else
      echo "  ⚠ '$remote' has no default branch yet: nothing is pushed"
    fi
    if [ -z "$gh_repo" ]; then
      gh_repo=$(git -C "$repo" remote get-url "$remote" | sed -nE 's#^(git@|ssh://git@|https://)github\.com[:/]([^/]+/[^/]+)$#\2#p')
      gh_repo=${gh_repo%.git}
    fi
  fi

  # A commit our remote does not hold: is it at least on another remote, or only on this disk?
  elsewhere() {
    local other
    other=$(git -C "$repo" for-each-ref --count=1 --contains "$1" --format='%(refname:short)' refs/remotes)
    if [ -n "$other" ]; then echo "not on $remote, only on $other"; else echo "LOCAL ONLY: on no remote at all"; fi
  }

  # Every worktree: where it stands against our remote, and whether it holds uncommitted work.
  wt_line() {
    local path=$1 head=$2 branch=$3 rel state dirty label
    rel=$(relpath "$path")
    if [ ! -d "$path" ]; then
      echo "    $rel: MISSING (git worktree prune?)"
      return
    fi
    dirty=$(git -C "$path" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
    if [ -z "$head" ]; then
      state="no commit yet"
    elif [ -z "$base" ]; then
      state="nothing pushed (no remote branch to compare with)"
    elif [ -n "$branch" ] && [ "$branch" = "$def" ]; then
      state=$(git -C "$repo" rev-list --left-right --count "$head...$base" |
        awk -v b="$base" '{ if ($1==0 && $2==0) print "= " b; else printf "ahead %d / behind %d of %s\n", $1, $2, b }')
    elif [ -n "$branch" ] && git -C "$repo" rev-parse -q --verify "refs/remotes/$remote/$branch" >/dev/null; then
      state=$(git -C "$repo" rev-list --left-right --count "$branch...$remote/$branch" |
        awk '{ if ($1==0 && $2==0) print "= pushed"; else printf "ahead %d / behind %d of the pushed branch\n", $1, $2 }')
    elif git -C "$repo" merge-base --is-ancestor "$head" "$base"; then
      state="merged into $base"
    elif [ -z "$branch" ] && [ -n "$(git -C "$repo" for-each-ref --count=1 --contains "$head" "refs/remotes/$remote")" ]; then
      state="on a $remote branch"
    else
      state=$(elsewhere "$head")
    fi
    if [ -n "$branch" ]; then label="[$branch]"; else label="detached ${head:0:9}"; fi
    [ "$dirty" != 0 ] && state="$state, $dirty uncommitted"
    echo "    $rel $label: $state"
  }
  echo "  worktrees:"
  wt_path="" wt_head="" wt_branch=""
  while IFS= read -r line; do
    case $line in
      "worktree "*) wt_path=${line#worktree } wt_head="" wt_branch="" ;;
      "HEAD "*) wt_head=${line#HEAD } ;;
      "branch "*) wt_branch=${line#branch refs/heads/} ;;
      "") [ -n "$wt_path" ] && wt_line "$wt_path" "$wt_head" "$wt_branch"; wt_path="" ;;
    esac
  done < <(git -C "$repo" worktree list --porcelain; echo)

  # Branches no worktree has checked out: the work that is easiest to forget.
  checked_out=" $(git -C "$repo" worktree list --porcelain | sed -n 's|^branch refs/heads/||p' | tr '\n' ' ') "
  others=""
  while IFS= read -r b; do
    [ -z "$b" ] && continue
    case $checked_out in *" $b "*) continue ;; esac
    if [ -n "$base" ] && git -C "$repo" rev-parse -q --verify "refs/remotes/$remote/$b" >/dev/null; then
      ahead=$(git -C "$repo" rev-list --count "$remote/$b..$b")
      [ "$ahead" = 0 ] && continue
      s="$ahead commit(s) not pushed"
    elif [ -n "$base" ] && git -C "$repo" merge-base --is-ancestor "$b" "$base"; then
      continue
    else
      s="$(elsewhere "$b") (or squash-merged, then deleted)"
    fi
    case " $KEEP_LOCAL " in *" $b "*) s="local only BY RULE, never push" ;; esac
    others="$others    $b: $s"$'\n'
  done < <(git -C "$repo" for-each-ref --format='%(refname:short)' refs/heads)
  if [ -n "$others" ]; then
    echo "  branches with no worktree, not in ${base:-a remote}:"
    printf '%s' "$others"
  fi

  # Open PRs with a one-word CI verdict, read through the REST API (GraphQL, and so `gh pr list`, is blocked in
  # cloud sessions). Check runs and commit statuses both count. An empty list is "no CI", never "green".
  if [ -z "$gh_repo" ]; then
    echo "  open PRs: not a GitHub repo (set gh_repo in the config to check)"
  elif ! command -v gh >/dev/null; then
    unknown "gh is not installed: open PRs, CI and issues not checked"
  else
    if ! prs=$(with_timeout 60 gh api "repos/$gh_repo/pulls?state=open&per_page=30" \
      --jq '.[] | [(.number|tostring), .head.ref, .head.sha, (if .draft then "draft" else "-" end), .title] | @tsv' 2>&1); then
      unknown "open PRs of $gh_repo could not be read: $prs"
    elif [ -z "$prs" ]; then
      echo "  open PRs ($gh_repo): none"
    else
      echo "  open PRs ($gh_repo):"
      while IFS=$'\t' read -r num ref sha draft title; do
        if states=$(with_timeout 30 gh api "repos/$gh_repo/commits/$sha/check-runs?per_page=100" --jq '.check_runs[] |
              if .status != "completed" then "PENDING" else (.conclusion // "PENDING" | ascii_upcase) end' 2>/dev/null) &&
           more=$(with_timeout 30 gh api "repos/$gh_repo/commits/$sha/status" --jq '.statuses[].state | ascii_upcase' 2>/dev/null); then
          states=$(printf '%s\n%s\n' "$states" "$more" | sed '/^$/d')
          if [ -z "$states" ]; then verdict="no CI"
          elif grep -qE '^(FAILURE|CANCELLED|TIMED_OUT|ERROR|ACTION_REQUIRED|STARTUP_FAILURE)$' <<<"$states"; then verdict="CI RED"
          elif grep -qE '^(PENDING|EXPECTED|QUEUED|IN_PROGRESS)$' <<<"$states"; then verdict="CI running"
          else verdict="CI green"; fi
        else
          verdict="CI UNKNOWN"
          FAILED=$((FAILED + 1))
        fi
        # A tab is whitespace to `read`, so an empty field would shift the next one: "-" stands for "not a draft".
        [ "$draft" = draft ] && draft=" draft" || draft=""
        echo "    #$num [$ref]$draft $verdict: $title"
      done <<<"$prs"
    fi

    # GitHub Actions on the default branch: a workflow whose latest finished run failed, how many in a row and since
    # when, with GitHub's own reason. Scheduled jobs fail unseen: no pull request shows them (22 Dec 2026: every
    # job had been stopped by a billing problem for 8 days). A workflow with no run in 30 days is left out.
    if [ -n "$def" ]; then
      if ! wfs=$(with_timeout 60 gh api "repos/$gh_repo/actions/workflows?per_page=100" \
          --jq '.workflows[] | select(.state == "active") | [(.id | tostring), .name] | @tsv' 2>&1); then
        unknown "GitHub Actions of $gh_repo could not be read: $(head -c 200 <<<"$wfs")"
      else
        # Asked per workflow: in one mixed list an hourly job pushes a weekly one out within days.
        failing=""
        while IFS=$'\t' read -r id wf; do
          [ -n "$id" ] || continue
          if ! runs=$(with_timeout 30 gh api "repos/$gh_repo/actions/workflows/$id/runs?branch=$def&status=completed&per_page=100" --jq '
              [.workflow_runs[] | select(.event != "pull_request")] |
              select(length > 0 and (.[0].created_at | fromdate) > (now - 2592000)) |
              (map(.conclusion == "failure" or .conclusion == "timed_out" or .conclusion == "startup_failure") | index(false)) as $ok |
              (if $ok == null then length else $ok end) as $n | select($n > 0) |
              [(if $n == 100 then "100 or more" else ($n | tostring) end), .[$n - 1].created_at[:10], (.[0].id | tostring)] | @tsv' 2>/dev/null); then
            unknown "the runs of $wf in $gh_repo could not be read"; continue
          fi
          [ -n "$runs" ] || continue
          IFS=$'\t' read -r n since run <<<"$runs"
          job=$(with_timeout 30 gh api "repos/$gh_repo/actions/runs/$run/jobs" --jq '[.jobs[] | select(.conclusion != "success")][0].id // empty' 2>/dev/null)
          why=""
          [ -n "$job" ] && why=$(with_timeout 30 gh api "repos/$gh_repo/check-runs/$job/annotations" \
            --jq '[.[] | select(.annotation_level == "failure") | .message | gsub("\\s+"; " ")][0] // empty' 2>/dev/null)
          failing+="    $wf: $n run(s) in a row since $since${why:+: ${why:0:200}}"$'\n'
        done <<<"$wfs"
        if [ -n "$failing" ]; then
          echo "  ⚠ GitHub Actions FAILING on $def ($gh_repo): in the brief, one line"
          printf '%s' "$failing"
        fi
      fi
    fi

    # Open issues by status label (each issue has exactly one "Status: x" and one "Type: x" label; the old
    # "status::x" / "type::x" names still count). An issue with a
    # missing or double label is listed under NEEDS A LABEL, never guessed into a status. Closed issues are done.
    if [ "$ISSUES" = 1 ]; then
      if ! issues=$(with_timeout 60 gh api --paginate "repos/$gh_repo/issues?state=open&per_page=100" --jq '.[] |
          select(.pull_request | not) |
          [ ([.labels[].name | select(test("^status(::|: )"; "i")) | sub("^status(::|: )"; ""; "i") | ascii_downcase | gsub(" "; "-")] | join(",")),
            ([.labels[].name | select(test("^type(::|: )"; "i")) | sub("^type(::|: )"; ""; "i") | ascii_downcase] | join(",")),
            (.number | tostring), .title ] | @tsv' 2>&1); then
        unknown "open issues of $gh_repo could not be read: $issues"
      elif [ -z "$issues" ]; then
        echo "  open issues ($gh_repo): none"
      else
        echo "  open issues ($gh_repo):"
        awk -F'\t' -v OFS='\t' '
          BEGIN { n = split("in-progress ready backlog", order, " ")
                  for (i = 1; i <= n; i++) valid[order[i]] = 1
                  split("feature bug config docs", t, " "); for (i in t) types[t[i]] = 1 }
          # Statuses dropped on 10 Nov 2026, until labels.sh has moved the issue: shown where they belong now.
          $1 == "blocked" { $1 = "backlog"; $4 = $4 " (label is still Status: Blocked: a question waits on it)" }
          $1 == "review" { $1 = "in-progress"; $4 = $4 " (label is still Status: Review)" }
          { line = "      #" $3 " [" ($2 == "" ? "no type" : $2) "] " $4
            if (($1 in valid) && ($2 in types)) { count[$1]++; item[$1, count[$1]] = line }
            else { bad++; badline[bad] = line " (status: " ($1 == "" ? "none" : $1) ")" } }
          END { for (i = 1; i <= n; i++) { s = order[i]; if (!count[s]) continue
                  print "    " s " (" count[s] "):"
                  shown = (s == "backlog" && count[s] > 10) ? 10 : count[s]
                  for (k = 1; k <= shown; k++) print item[s, k]
                  if (shown < count[s]) print "      ... and " (count[s] - shown) " more" }
                if (bad) { print "    NEEDS A LABEL (" bad "; one of Status: Backlog, Ready, In progress, and one Type:):"; for (k = 1; k <= bad; k++) print badline[k] } }
        ' <<<"$issues"
      fi
    fi
  fi
done

# A multi-repo workspace keeps its docs (CLAUDE.md, trackers, notes/, .claude/) in a repo of its own at the root.
# The trackers are only safe to prune because git keeps what was deleted, so unsaved tracker edits are news too.
if [ "$root_listed" = 0 ]; then
  echo
  echo "== workspace docs (.)"
  top=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null)
  if [ -z "$top" ] || ! [ "$top" -ef "$ROOT" ]; then
    echo "  ⚠ not a git repo: tracker history is lost at every rewrite (workflow README, 'Adopt in a new project', step 5)"
  else
    if [ "$FETCH" = 1 ] && git -C "$ROOT" remote get-url origin >/dev/null 2>&1; then
      with_timeout 60 git -C "$ROOT" fetch --quiet origin 2>/dev/null || unknown "git fetch origin failed (workspace docs)"
    fi
    dirty=$(git -C "$ROOT" status --porcelain | wc -l | tr -d ' ')
    last=$(git -C "$ROOT" log -1 --format='%h %cd' --date=format:'%m-%d %H:%M' 2>/dev/null)
    # for-each-ref, not `rev-parse @{upstream}`: with no commit yet, rev-parse echoes the literal "@{upstream}".
    up=$(git -C "$ROOT" for-each-ref --format='%(upstream:short)' "$(git -C "$ROOT" symbolic-ref -q HEAD)" 2>/dev/null)
    if [ -z "$last" ]; then
      echo "  no commit yet, $dirty uncommitted"
    elif [ -n "$up" ] && git -C "$ROOT" rev-parse -q --verify "$up" >/dev/null; then
      rel=$(git -C "$ROOT" rev-list --left-right --count "HEAD...$up" | awk '{ printf "ahead %d / behind %d of", $1, $2 }')
      echo "  $last: $rel $up, $dirty uncommitted"
    else
      echo "  $last: NO upstream (not pushed anywhere), $dirty uncommitted"
    fi
  fi
fi

# Background work started with `systemd-run --user` is a TRANSIENT unit; keep the ones whose working directory or
# command line names this project. Long jobs launched any other way are invisible here: launch them this way.
# /run/systemd/system exists only when systemd runs the machine; WSL and containers often have systemctl without it.
if [ "$UNITS" = 1 ]; then
  echo
  echo "== background (transient user units of this project)"
  if [ ! -d /run/systemd/system ] || ! command -v systemctl >/dev/null; then
    echo "  not tracked: systemd is not running here (UNITS=0 in the config hides this section)"
  elif ! units=$(systemctl --user list-units --type=service,timer --all --plain --no-legend 2>/dev/null | awk '{print $1}'); then
    unknown "systemctl --user list-units failed"
  else
    found=0
    for u in $units; do
      [ "$(systemctl --user show -p Transient --value "$u")" = yes ] || continue
      wd=$(systemctl --user show -p WorkingDirectory --value "$u")
      desc=$(systemctl --user show -p Description --value "$u")
      case "$wd $desc" in *"$ROOT"* | *"$ROOT_TYPED"*) ;; *) continue ;; esac
      state=$(systemctl --user show -p ActiveState --value "$u")
      case $u in
        *.timer) when="next $(systemctl --user show -p NextElapseUSecRealtime --value "$u")" ;;
        *) when=$(systemctl --user show -p StateChangeTimestamp --value "$u")
           when=${when:+since $when}; when=${when:-never started} ;;
      esac
      echo "  $u: $state, $when"
      found=1
    done
    [ "$found" = 0 ] && echo "  none"
  fi
fi

echo
if [ "$FAILED" -gt 0 ]; then
  echo "GROUND TRUTH: INCOMPLETE — $FAILED probe(s) failed, read their sections as UNKNOWN"
  exit 2
fi
echo "GROUND TRUTH: complete"
