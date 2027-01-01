---
name: session-start
description: Start-of-session brief. Runs the ground-truth script (stale facts, repos, worktrees, open PRs + CI, open issues by status, background jobs), reads notes/handoff.md and reconciles it against those facts, checks deadlines, then proposes the task of the day from the handoff, the GitHub issues and questions.md. Use it at the start of every session, right after /clear, or whenever the user asks where things stand ("where are we", "what's next", "continue the work", "what's running", "resume", "start the day", "what did we do last time").
metadata:
  short: "Brief on where things stand; use it after /clear."
---

# Session start

Rebuild just enough context to pick the day's work, from the files and the machine alone: the last session's
conversation is gone. CLAUDE.md and the memory index are already loaded, so don't read them again.

The inverse of `/handoff`. Don't just execute the top item: tracker statuses drift in both directions (items still
open that already shipped, "done" items whose code changed since).

## Steps

1. **Ground truth first:** `bash .claude/skills/session-start/ground-truth.sh` (facts past their check-by date, the
   user's Waiting steps 14 days old or more, repos and their worktrees against the remote, LOCAL ONLY and uncommitted
   work, branches no worktree holds, open PRs with a CI verdict, open issues by status label, background jobs; what
   it looks at is in `.claude/ground-truth.conf`). Exit 2 means a probe failed: that section is UNKNOWN, never
   "clean" or "no issues". An open PR is usually the active thread.
2. **Read `notes/handoff.md`**: Next, Waiting for the user, Unfinished.
   - If it is missing, or older than the latest activity in git or on GitHub, say so, and build the brief from
     the issues, `questions.md` and the ground truth instead.
   - `notes/handoff-archive.md` holds the earlier handoffs: never read it whole; search it when the handoff or a
     question points there.
   - Beyond the Next list, open work is in the GitHub issues (the ground truth lists them by status; `BACKLOG.md`
     only links there) and the user's open questions in `questions.md` §1. Read them when the Next list is done or
     the user asks for something else. `questions.md` §2 holds rulings and deliberate
     non-fixes: never propose "fixing" one of those.
3. **Reconcile the handoff against the ground truth** (the step everyone skips). The handoff is a claim; check each
   claim the brief will repeat:
   - "merged", "pushed", "nothing uncommitted" → the repo sections. A LOCAL ONLY commit or an uncommitted worktree
     the handoff does not mention goes in the brief: work that exists only on this disk.
   - **Background work named in "Next"** → the background section. If it finished, read the last lines of its log
     and note the outcome: done, failed, timed out. Analyze results only once the user picks that task.
   - **Failing CI** (`CI RED`) → `gh pr checks <n> -R <owner/repo>` for the failing job.
   - **⚠ GitHub Actions FAILING** → one brief line: which jobs, since when, and GitHub's reason. A billing or
     spending limit reason is a 🟡 step for the user (github.com/settings/billing); until it is fixed, a red check
     there never ran and says nothing about the code.
   - **Scheduled Claude runs** (cloud session with a `list_triggers` tool, claude-code-remote; load it if it is
     deferred): call it once with `enabled: true`, `recurring: true`, `all_in_account: true`. A task whose `last_run`
     status is FAILED gets one brief line: its name, the date and the reason in plain words (usage limit, ...).
     Nothing failed, or no such tool: no line.
   - **Today's date and time** against deadlines (expiries, scheduled jobs, events). Anything due within a day goes
     first.
   - Before proposing an issue, re-confirm it in the code: is it still broken or missing? If it is done already,
     say so and comment on the issue that it can be closed (or close it, if the user says so by number). A fix you *depend on*:
     spot-check that it still holds.
   - **STALE FACTS** → say each one first in the brief, and re-check it before anything relies on it. A fact the user
     confirmed (`verified by <name>, <date>`) wins over one Claude worked out; a re-checked fact gets a new date.
   - **OLD STEPS** → the user's Waiting steps that are 14 days old or more. Add "OLD, N days" to each one's 🟡
     line and ask once, in the brief: do it now, drop it, or put it on hold. Drop: remove it from the handoff. Hold:
     add `hold until YYYY-MM-DD` to the item (the date the user names); the script leaves it out until then.
   - **NEEDS A LABEL** → name the issue in the brief. A missing type, or a missing status on an issue nobody has
     approved, Claude may fix (`Status: Backlog`); anything else waits for the user.
   - **Open pull requests or issues when the script says UNKNOWN for them:** list them with the GitHub tools
     instead (the repos in `.claude/ground-truth.conf`). The script reads GitHub through `gh api` (REST); on a PC
     it needs the GitHub CLI (`winget install --id GitHub.cli`, then `gh auth login`).
   - **Expected, not news:** the work branch (`WORK_BRANCH` in `.claude/ground-truth.conf`) or a feature branch
     (`WORK_BRANCH-<topic>`) ahead of `main` while its pull request waits to merge; leftover `claude/*` or `ccr-*` branches on GitHub from earlier cloud
     sessions.
   - **Is the work branch up to date with `main`?** If `main` has commits the work branch lacks, merging `main` in
     comes before new work (CLAUDE.md, Git workflow).
4. **Brief the user at the top of the first reply, in at most about 8 short lines**, then a horizontal line (`---`),
   then the answer to the first message, if it is a task or a question. The user reads from the top: a brief at the
   end of the reply meant scrolling up, and a long brief went unread. One short sentence per line, no explanations;
   details come when the user asks.
   - **Wrong or due**, one line each, only when there is one: stale facts (what each says; re-check it before use),
     failing GitHub Actions and failed scheduled runs,
     contradictions between the handoff and the ground truth (first), failing checks, deadlines within a day,
     issues that need a label. When there is none: "Nothing wrong or due."
   - **Claude next:** the handoff's Next items, a few words each, on one line; "nothing" when empty. Never a 🟡.
   - **🟡 lines**, one per thing the user has to do, a few words and about how long: each Waiting item of the
     handoff, the `questions.md` §1 items that block today's work, open pull requests to test, Backlog
     issues that hold a question for the user (with the link). Named by what the user sees, not by a code name. Full steps
     (every click and setting, never "see README" or another file) only for items added at the handoff's latest
     update (their `added` date is its `Updated` date); for an older one, the user asks ("steps for ...").
   - **Today:** one recommended task, with its link, and "or name another". Order: work in flight, bugs users hit,
     decided but not done, then deferred work; an item marked ⚠ cross-repo runs alone. Only `Status: Ready` or
     `Status: In progress` issues, or a Backlog issue the user hands out in the chat, are started; another Backlog
     issue is proposed for approval. Leave this line out when the first message already is the task.
   - Not in the brief: the skills list, the lists of Ready and Backlog issues, open pull requests with green checks, and what finished since
     last time unless it changes today's work.
5. **Wait for the user's choice** before long work or anything outward (push, PR, merge, release, comments,
   messages). Reading and checking are fine. The user decides the day's priorities, and the handoff can be stale.
6. **Rename the chat once the topic is clear.** A chat started with this command is named after it, so the list of
   chats shows only "session start". As soon as the user has picked the task (or the work has clearly settled on
   one), give the chat a short title that says what it is about: the area plus the task, 3 to 7 words, no dates,
   no em dashes (e.g. "Type Cleaner: Write and undo test"). Rename again if the session moves to a different topic.
   - Cloud session (claude.ai/code): `set_session_title` (claude-code-remote tools); the session id comes from
     `get_session` with no arguments.
   - No rename tool in this session (local desktop or CLI): suggest the title to the user in one line, so they can
     rename the chat themselves. Do not claim it was renamed.

## Notes

- The brief is for a person: plain sentences, no internal IDs unless they help (PR numbers, paths, unit names do).
- If the ground truth contradicts the handoff (a job that failed, a branch never pushed), put it first and fix the
  handoff's claim when the session ends.
- Work started after the brief is recorded at the end of the session with `/handoff`.
