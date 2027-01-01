# Project threads (claude.ai Projects)

For a cloud thread of a claude.ai Project (it has `mcp__hearthbot__` tools). In any other session, skip this file. A
thread loads `CLAUDE.md`, `.claude/rules/`, the skills and the agents. It does not run `.claude/settings.json`: no
hook, no deny rule, no `attribution`. So nothing stops a mistake here, and Claude keeps these rules by hand. All of
`.claude/rules/workflow.md` holds too, except where this file says otherwise.

**At the start**
- The clone is on `main`, where the docs are often weeks old. Read the current ones from the work branch: `git fetch
  origin <WORK_BRANCH>`, then `git show origin/<WORK_BRANCH>:notes/handoff.md`, and `questions.md` the same way.
- No brief in a thread, unless the user asks where things stand (`/session-start`).
- Before a job, look for the skill that fits and use it. No hook reminds Claude of `/crew`, `/handoff` or `/verify`.

**Where things are saved** (the repo holds the knowledge, the project does the work)
- A ruling, a lesson, open work and the handoff go only to the repo's trackers (`workflow.md`, "Decisions"), so a
  normal session knows them too. Never a copy in project memory.
- Project memory holds only links to those places, and facts about the claude.ai Project itself. This wins over
  `/handoff` step 5: a preference or a narrow fact goes to `notes/lessons.md`, not to memory.
- Project instructions hold only rules for project chats, such as progress updates.

**Before a commit or a push**
- No secrets: no `.env`, `*.pem`, `*.key` or credentials file, no token or key in a line. Never read such a file.
- Run `CHECK` from `.claude/ground-truth.conf` (when it is set). It fails: fix it, do not push.
- No force push, no `git reset --hard`, no `git clean`.
- No new work on a branch whose pull request is merged: start again from `origin/main`.
- No Claude lines in commits and pull requests when `attribution` in `.claude/settings.json` is empty: no
  Co-Authored-By, no session link, no "Generated with Claude Code".
- Run `/code-review` before the pull request opens, also when it opens through `gh api`.

**Branch**
- Keep the branch the thread got (`claude/...`), do not rename it: a thread may push only there. One feature per
  thread, so one pull request. A second feature: ask for a second thread.
- A docs change (handoff, `notes/`, trackers) starts from the `WORK_BRANCH` version and goes to `WORK_BRANCH`, when the
  user allowed that push. Not allowed yet: ask once. Never put it in the thread's pull request: the docs on `main`
  are old, so it would conflict, and later threads would not see it.

**While working**
- Never start the built-in Explore or general-purpose helpers: they run on the most expensive model. Use `scout`.
- Open the file before saying the repo has or lacks something.
- The PC is needed and off: run `/wake-pc`. The hook that wakes it does not run here.
