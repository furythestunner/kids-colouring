---
name: crew
description: Run a feature round as a crew. The main session is the orchestrator (plans, talks to the user, reviews, commits) and hands the reading to Haiku scouts and the writing to a Sonnet implementer. Use it when the user says /crew, "crew round", or asks to do a backlog item with workers. Also for a big reading or review job (many doc pages, rules files or a long spec to check): split it among many Haiku scouts.
metadata:
  short: "Bigger feature round, done by Haiku and Sonnet helpers."
---

# Crew round

You are the orchestrator: the project manager between the user and the workers. You talk to the user, write the brief,
send the workers, check and review what they did, commit, and report. The workers do the reading and the writing.
Why: the expensive model spends its tokens on judgment, the cheaper models on volume.

## Roles

| Role | Model | Can | Used for |
|---|---|---|---|
| Orchestrator (you) | the session's | everything; the only one who commits and talks to the user | brief, review, checks, commit, report |
| `scout` | Haiku | read and search only | "where is X", "which files use Y", "what does Z look like now", one piece of a big reading job |
| `implementer` | Sonnet | edit files, run commands | the change itself, its checks, the check in the app |
| `reviewer` | Sonnet | read only | the diff against the brief, item by item, before your own review |

- Use `scout`, `implementer` and `reviewer` only. Never the built-in Explore or general-purpose agents: they run on
  the session's own model, so they save nothing.
- The model of each role is set in `.claude/agents/`. the user decides it; never change it or pick another model on
  your own.
- Workers start from zero: they get CLAUDE.md and your message, not this conversation. Everything they need goes into
  the message.

## Steps

1. **Intake.** Find the issue (or take the user's words) and re-confirm it is still open. Start only a
   `Status: Ready` issue (the user approved it) and set it to `Status: In progress`. Make the round's own branch from `origin/main`: `WORK_BRANCH-<topic>`
   (`WORK_BRANCH` in `.claude/ground-truth.conf`; `.claude/rules/workflow.md`, one feature, one branch).
2. **Scout** (skip when you already know where everything is). One question per scout; several scouts may run in
   parallel. Before you build the plan on a finding, open the cited line yourself: a scout's finding is a lead, not a
   fact.
3. **Brief and approval.** Write the brief (template below) into the round record `notes/crew/<YYYY-MM-DD>-<slug>.md`.
   Show the user the plan in their terms: what changes for the people who use it, why, size, and anything CLAUDE.md
   says to ask before (a schema change, a shared library, an outside service). **Wait for their OK.** A finding or a plan is not a go-ahead.
4. **Implement.** Send the brief to one `implementer`, word for word. One implementer at a time: they share the
   working copy. Split a large round into briefs that run one after another, each reviewed before the next starts.
5. **Fence, then check.** First run `bash .claude/skills/crew/fence.sh <round record>`: any file outside the
   brief's "Files:" goes back to the implementer before any review (it counts as a send-back). A worker's "pass" is
   not proof. Rerun the fast checks from CLAUDE.md ("Before saying a change is
   done") yourself. A check that runs the app and looks at the result stays with the implementer; read what it says
   it saw. Say plainly what no check here can cover (e.g. a test only the user can run). Read a worker's 5-line header
   first (VERDICT to LOG); read its full report only for a DOUBTS line other than none, a failed check, or a VERDICT
   other than done, accept or found.
6. **Review.** Send the brief, word for word, to one `reviewer`. Open each of its findings at the cited line
   before you act on it. Then review the diff (`git diff`) yourself against the brief and the checklist below. Then
   one of:
   - **Accept.**
   - **Fix it yourself** when the fix is a few lines; say so in the report.
   - **Send back** to a new `implementer` with the brief plus a numbered list of exactly what to fix. At most 2
     send-backs; after that, stop and ask the user.
7. **Commit, push, pull request.** Stage the changed paths by name, read `git diff --cached --name-only`, commit to
   the round's branch, push, and open or update its pull request to `main` (a migration or other manual step
   is named at the top; the body says "Closes #<n>"); the issue stays `Status: In progress` until the merge closes
   it. Never merge.
8. **Report** to the user per CLAUDE.md. Open with the implementer's Assumed list (skip it when none). Then: what
   changed for the people who use it, how it was checked, and the smoke list: every step of "Done when", each
   marked `[x] Claude: <step>, saw <what>` (what a worker or you ran and saw) or `[ ] You: <step>, expect <what>`
   (clicks written out). Put it in the chat, the round record and the pull request; the user tests only what no check could. Put the numbers of `node .claude/skills/crew/cost.mjs` in the "Crew log" and its line in
   `notes/crew/log.md` (create it from the table under "Round record" if missing).

## Big reading or review job

A job that only reads a lot: every doc page, rules file or a long spec checked against the code or the facts. It
needs no brief and no implementer; a fix that follows is a normal round. Under about 800 lines, read it yourself.
- Cut the text into fixed pieces of about 400 lines (whole files or sections), at most 16 at once; more text runs in
  batches of 16. Say the split in one line to the user, then send.
- One `scout` per piece, all in parallel, the same question word for word: the piece's paths and line ranges, what
  counts as an error, and the report format.
- More pieces bring more false claims (about 10 per run at 16, about 3 at 4 or 8). Open every cited line before it
  goes on the list; drop what you cannot confirm. Merge: drop duplicates, group by file, and report found,
  confirmed and dropped as numbers.
- Not for a code change or its review: its pieces touch each other, and one `reviewer` stays better.
- Why: in a benchmark on 85 doc pages, 16 Haiku pieces found 86 real errors, 16 Opus pieces 89 at almost 5 times
  the cost, and Opus alone 37 to 40. The split did the work, not the model (#95).

## Review checklist

- Only what the brief asked; nothing from "Out of scope"; no stray files (`git status`).
- CLAUDE.md's hard rules, each one the change could touch.
- CLAUDE.md's conventions (and its database or versioning rules, where it has them).
- Nothing from CLAUDE.md's "Ask before" list without the user's OK.
- README updated when something people use or the workflow changed.

## Brief template

```
# <title>
Ask: <the user's words, as they said them, plus the context needed to read them>
Context: <what the scouts found, as path:line; what exists now>
Spec: <what to build: files, behaviour, labels the user sees>
Files: <every path the implementer may change or add; a folder ends in /; * works>
Out of scope: <what stays untouched, named>
Done when:
- <checks to run>
- <what the user must see (rows, numbers, labels, a dialog), how to get there, and a number to hit where one helps>
Report: use your report format.
```

## Round record

`notes/crew/<YYYY-MM-DD>-<slug>.md` holds the brief, then a "Status" line (planned / approved / in review / in PR
#n), then the "Crew log": scouts sent, implementer runs, send-backs and why (fence, reviewer, you), scope slips,
scout findings that were wrong. It is committed with the round, so a session on another machine can pick the round
up. Delete it once its pull request is merged; its line in `notes/crew/log.md` stays. The log is the pilot's evidence for keeping, tuning or
dropping the crew setup, next to the helper token numbers from `cost.mjs` (the share used by subagents).

`notes/crew/log.md` starts as:

```
# Crew rounds log

| Date | Round | PR | Scouts | Implementer runs | Send-backs | Scope slips | Wrong scout findings | Helper token share (cost.mjs) |
|---|---|---|---|---|---|---|---|---|
```
