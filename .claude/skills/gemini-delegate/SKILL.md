---
name: gemini-delegate
description: Hand scoped subtasks and every code review to Gemini through the Antigravity CLI (agy, headless); Opus plans, tracks and judges the results. During the trial (until 2027-01-04) use it for every task with a decided plan, for every code review (a diff, a pull request, before opening one, a /code-review ask), and when the user says "delegate", "give it to Gemini", "Gemini csinálja", "delegáld". Only on a Windows PC with agy installed, never in cloud sessions.
---

# Gemini delegate

Opus plans, keeps track and judges results. Gemini does scoped subtasks and every code review. The goal is fewer Opus tokens per task, not lower quality.

## First: is agy here?

- **A cloud session (`CLAUDE_CODE_REMOTE` is `true`), not Windows, or no PowerShell tool:** stop here. Do not use this skill; the normal workflow applies (`/crew`, `/code-review`). Say so in one line.
- **Otherwise** check once per session, in the PowerShell tool: `Test-Path "$env:LOCALAPPDATA\agy\bin\agy.exe"`. False: the same as above. True: the rules below apply. Run every `agy` command in the PowerShell tool, not in Bash.

`<skill folder>` below is the base directory shown when this skill loads. The settings files are in it.

## Trial rules (2026-12-21 to 2027-01-04, set by the user)

- **Gemini models only through agy.** Always pass `--model` with a Gemini id. Never use the Claude models that `agy models` also lists.
- **Code review is always done by Gemini, never by Claude.** That covers review of delegated work, of a diff, of a pull request, and a `/code-review` ask. Do not use Claude reviewer subagents (`reviewer`, `/code-review`, `/simplify`) for it. Use the review flow below. `review-guard` accepts this review before a pull request.
- **Precedence:** where `.claude/rules/workflow.md` or `/crew` says `/code-review` or the `reviewer` agent, this review replaces it. `/crew`'s Sonnet implementer is replaced by Gemini as well.

## When to delegate

Delegate a step when the plan for it is decided and the result is easy to check:
- Reading or summarising many files, docs or logs.
- Mechanical edits across files (rename, reformat, apply one pattern many times).
- First drafts of code, scripts, tests, docs or text.
- Boilerplate and repetitive code.

Keep with Opus:
- Planning, choosing between approaches, questions to the user.
- Anything with credentials, secrets, money, or messages sent to other people.
- Commits, pushes, merges, deletes and other irreversible steps.
- Running builds and tests.
- Very small steps, where the brief costs more than doing it.
- Judging Gemini's output and review findings: which to accept, fix or reject.

If unsure, delegate. Say in one line which steps go to Gemini.

## How to delegate

1. Write the brief to a file in the scratchpad (`gemini-brief-<n>.md`):
   - Goal in one sentence.
   - Exact file paths to work on, one per line, and files not to touch. Never a bare folder: Gemini cannot list folders (shell commands are denied), so list the folder first and name each file.
   - Constraints: style, language, conventions from the project's CLAUDE.md.
   - Done means: concrete checks (it builds, test X passes, file Y has section Z).
   - Always add: "Do not commit, push, delete files, or install packages. Do not touch files outside the listed ones. End with a short list of the files you changed and anything you could not do."
2. Run it from the project folder (PowerShell tool). The old Gemini CLI (`gemini`) no longer accepts personal Google accounts: never use it.
   ```powershell
   $agy = "$env:LOCALAPPDATA\agy\bin\agy.exe"
   & $agy -p "Do the task described in the file <brief path>. Read it first." --model gemini-4-neon-high --settings "<skill folder>\agy-edit-settings.json" --add-dir "<scratchpad>" --print-timeout 900s --output-format json
   ```
   - stdin is not passed to the model: always point to the brief file in the prompt.
   - `agy-edit-settings.json` allows file reads and writes, denies reading, writing and editing secret files (`.env`, `.env.*`, keys, `credentials.json` ...) and `workflow-off`, and denies all shell commands. Headless mode auto-denies any tool that is not allowed, and the run may then end with no output. Gemini cannot read `.env.example` either: Opus handles those files.
   - Tasks that need shell commands (builds, tests): Opus runs those itself, before or after the delegated step. A `command(...)` rule only when the user approved it for that task, in a copy of the settings file in the scratchpad, never by editing the file in the skill folder. In that copy, add the `command(...)` rule to `allow` and remove `command(*)` from `deny` (deny wins over allow); keep every other deny rule. Never use `--dangerously-skip-permissions` unless the user approved it for that task.
   - Do not use `--mode plan` for read-only tasks: it writes a plan and waits for approval instead of answering. The brief says "do not create or change files" instead.
   - Models: `gemini-4-neon-high` by default. Use `gemini-4-neon-medium` or `-low` for simple bulk work. Check `& $agy models` for other Gemini ids. Never a `claude-*` id.
   - The JSON result has `status`, `response`, `duration_seconds` and `usage` (tokens): log the tokens.
   - Run long tasks (more than about 2 min) with `run_in_background`.
   - Several independent subtasks may run in parallel, but never two on the same files.
3. Check the result:
   - Read the `response` field and run the checks from "Done means".
   - For code changes, run the Gemini review below. Do not review the code yourself.
   - Small fault: fix it yourself. Big fault: one retry with a sharper brief, then do it yourself.
4. Log it: append one line to `$HOME\.claude\gemini-trial-log.md`:
   `| date | project | task | ok / fixed / redone by Opus | note |`
   Create the file with that table header if it does not exist.
5. Tell the user in one line which parts Gemini did and how they passed review.

## Code review by Gemini

Use it for every code review: Gemini's own changes, Opus's changes, a diff, or a pull request.

1. Save the whole change to a file in the scratchpad, never in the repo:
   - A branch before its pull request: `git diff origin/main...HEAD --output "<scratchpad>\review-diff-<n>.patch"`.
   - Uncommitted work: `git add -N -- <each new file of the task>`, then `git diff HEAD --output "<scratchpad>\review-diff-<n>.patch"`, then `git reset -q -- <the same files>`. Never `git add -N .`: it pulls in unrelated untracked files.
   - A pull request: `gh pr diff <n> > "<scratchpad>\review-diff-<n>.patch"` (in Bash, so the file stays UTF-8).
2. Write a review brief (`gemini-review-<n>.md`):
   - What the change is meant to do, in two or three sentences.
   - The diff file path, the project folder, and the rule files to check against (CLAUDE.md and each file in `.claude/rules/`, named one by one).
   - Ask for: correctness bugs first, then broken project rules, then risky edge cases. No style nits unless they hide a bug.
   - Ask for each finding as: file, line, what is wrong, a concrete failing case, suggested fix, and severity (high / medium / low).
   - Say: "Read only. Do not create or change files. If you find nothing, say so."
3. Run it read-only:
   ```powershell
   $agy = "$env:LOCALAPPDATA\agy\bin\agy.exe"
   & $agy -p "Do the code review described in the file <review brief path>. Read it first." --model gemini-4-neon-high --effort high --settings "<skill folder>\agy-review-settings.json" --add-dir "<scratchpad>" --print-timeout 900s --output-format json
   ```
   `agy-review-settings.json` allows file reads only, and denies secret files.
4. Opus judges each finding against the code: keep, fix, or reject with a reason. Do not add new findings of your own; if something looks wrong, send it back to Gemini as a question.
5. Report the findings to the user as "Gemini review", with what was fixed and what was rejected and why. In a pull request, the "Code review" line names it as a Gemini review.

## When Gemini fails

- agy is installed but not signed in, the quota is used up, or the command errors: do the step yourself and say so in one line. For a code review, tell the user the review did not run, and ask before doing it with Claude.
- Not signed in: the user runs `& "$env:LOCALAPPDATA\agy\bin\agy.exe" login` in a Code tab Terminal (open it with run_in_terminal so it runs outside the app's private AppData copy).
- Quota check: `& $agy usage`.
- Do not retry a failing call more than once.

## Trial end

The trial runs from 2026-12-21 to 2027-01-04. After 2027-01-04, delegate only when the user asks, and offer a short review of the log (ok / fixed / redone counts).
