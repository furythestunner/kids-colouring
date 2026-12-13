---
name: issue-run
description: Unattended work on the repo's GitHub issues, for a scheduled run nobody watches. `check` (by day) reads the open issues and asks every needed question on the issue itself; `build` (after midnight) builds the Ready issues and opens the pull request. Use it when a scheduled task says /issue-run, or the user asks for a check of the issues by hand.
metadata:
  short: "Scheduled runs on Ready issues; questions go on the issue."
  run-by: claude
---

# Issue run

Decided by Balázs on 2026-10-22: the issues are the to-do list, and scheduled runs work on them while nobody is in
the chat. A run follows the repo's CLAUDE.md in everything, except that nobody answers in the chat: **every question
goes on the issue as a comment**, never into the final message only. "Before writing code, ask" is met by the
question on the issue; "Ready" is the user's OK to build without a chat.

Mode is the argument: `check` or `build`. Without one, `check`.

## What a run may take

- **Ready** issues (the user approved them) and **In progress** ones a run started earlier (its comment says so).
- Never Backlog, never an issue whose title starts with ⏸️, never an In progress issue with an open pull request.
  A **Ready** issue whose title starts with ⏸️ is on hold, not approved work: set it to **Backlog** with a comment
  naming the trigger (the user sets it back to Ready when the time comes). Anything not Ready is the user's signal
  to look.
- Never anything on the repo CLAUDE.md's "Ask before" list (schema changes, `--remote` commands, DNS, Microsoft 365,
  credentials, new outside services or libraries, release folders...), however clear it looks: post the question,
  set Backlog.
- Skip the whole repo when a chat session is mid-work: an open round in `notes/crew/`, or a commit on the work
  branch in the last hour that no run made. Say so in the final message.

## Check (by day, no code)

1. Read the open issues (ground truth, or the GitHub tools) and, for each issue a run may take, its comments.
2. For each one, decide: can it be built from what is written, with no guess? If not, post **all** the questions at
   once, each as a short multiple choice with a recommendation, in the user's plain language (CLAUDE.md, "How to
   explain things"), and set it to **Backlog**. The last line of the comment says: "Answer here, then set the issue
   back to Status: Ready."
3. An issue that turns out to be on hold (it waits for something else): say what it waits for in a comment, put ⏸️
   and the trigger at the start of the title, set it to **Backlog**.
4. A Backlog issue the user answered but did not set back to Ready: if the answer is complete, comment one line
   asking to set it to Ready; if not, ask the rest. Never build it: Ready is the only approval.
5. Write nothing to the repo. No commit, no push.

## Build (after midnight)

1. Run the check steps first, so nothing unclear gets built.
2. One issue, one branch, one pull request (`.claude/rules/workflow.md`): each issue gets its own
   `WORK_BRANCH-<topic>`, made from `origin/main`.
3. Take at most 3 issues per repo per night, oldest first. For each:
   - Set it to **In progress** and comment "Started by the night run." Make its branch.
   - Build it with `/crew`. The Ready label is the brief's approval, so the round does not wait at crew step 3; the
     round record goes in the pull request. Run every check in the repo CLAUDE.md's "Before saying a change is done"
     that runs here (no Revit, no remote database). A check that cannot run here is named in the pull request as untested.
   - A check fails and the fix is not clear: undo this issue's changes, comment what failed, set **Backlog**.
   - Commit (stage only the paths changed) and push to the issue's branch.
4. One pull request per issue branch → `main` (pr-body skill). First run `/code-review` on the diff against `main`
   and fix what it finds (a finding left as is gets a line in the description saying why). Its description says
   "Closes #<n>". Subscribe to its activity, so failing checks and
   review comments are handled. Those issues stay **In progress** until the merge closes them. Never merge and never
   turn on auto-merge.
5. Update `notes/handoff.md` on the work branch (Waiting for the user: the pull requests to test and merge) and
   push.

## Final message

The run's last message is what the notification shows. Start it with **"Needs you:"** followed by one line per
pull request to test and per question asked, each with its link, or with **"Nothing for you."** when there is
neither. Then, per repo, one line on what was looked at.
