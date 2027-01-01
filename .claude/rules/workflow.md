<!-- Synced from github.com/furythestunner/workflows. Do not edit it in a project repo: change it in the master copy,
     and the sync pull request brings it here. This repo's own rules go in its CLAUDE.md. -->
# Session workflow (shared by every repo)

The work branch is `WORK_BRANCH` and the user is `USER_NAME` in `.claude/ground-truth.conf`. **This repo's CLAUDE.md
adds to these rules, never replaces them** (stack, checks, hard rules, extra "ask before" items). If a line there seems
to contradict this file, follow this file, tell the user, and propose a fix (master copy or CLAUDE.md).

## Sessions and trackers

- **Session start:** the session-start hook prints the ground truth and the handoff. The first reply opens with the
  brief (`/session-start` steps 2 to 5). The handoff is a claim, the script is the fact: report a contradiction first.
- **Handoff:** `notes/handoff.md` holds only Next (Claude's own work, in order, never a 🟡), Waiting (the user's
  steps, each 🟡) and Unfinished (on one disk only, or not merged). No diary. It lives on `WORK_BRANCH`, pushed with
  or right after the work that changes it; `/handoff` and `.claude/hooks/handoff-check.sh` push the docs (`notes/`,
  trackers) unasked. At about 300k context: bring the handoff up to date, then a new session.
- **The user's own steps are written out in the chat** (every click and setting), never "see README" or another
  file. Each Waiting item keeps its full steps and an `added` date; the brief shows it as one 🟡 line until done.
- **Decisions go into a tracker in the same reply, never only into the chat:** a ruling to `questions.md` §2 (with
  the date and one line of why: without the why, a later session reopens it), new open work to a GitHub issue, a
  rule for Claude to this file, a lesson to `notes/lessons.md`. A ruling that replaces an earlier one edits that
  entry ("replaced YYYY-MM-DD: ..."), never a second entry beside it. Do not guess a missing why: ask the user.
- **Park side ideas:** an idea the user brings up mid-task is not started: Claude opens a Backlog issue (a one-line
  sketch, its size in rounds), says "Parked as #n" and goes back to the task. "Do it now" starts it (`questions.md` §2).
- **Issues** are the open work (`BACKLOG.md` only links there; rulings stay in `questions.md`). Each has one `Type:`
  label (Feature, Bug, Config, Docs) and one `Status:` label (Backlog, Ready, In progress). Ready means the user
  approved it. Only the user moves an issue to Ready, on GitHub (Claude gives the link), and closes it, unless the
  user's own message names it by number ("close #12"). Claude opens issues in Backlog and may move only these
  (`.claude/hooks/issue-guard.mjs` blocks the rest, even when asked in the chat):
  - Ready → In progress; Backlog → In progress when the user hands it out in the chat (the chat is the approval).
    It stays In progress until its pull request ("Closes #<n>") is merged, which closes it;
  - any → Backlog with a comment that says why: a question for the user (never guess; the user answers and sets
    it back to Ready), or on hold (the title starts with ⏸️ and names the trigger).
- **Unattended runs** follow `/issue-run` (`check` by day, `build` after midnight): only Ready issues; every
  question goes on the issue; a run never merges and never turns on auto-merge.
- **Pull requests:** before opening one, run `/code-review` on the diff against `main` (not needed when only `notes/`
  changed) and fix what it finds (a finding left as is gets a line in the pull request saying why). After opening it,
  subscribe to its activity (auto-fix; needs the Claude GitHub App) and handle failing checks and review comments
  until it is merged or closed. A pull request that adds or changes a feature also updates its section in `README.md`
  (what it does for the user, which files hold it); read it before searching the code.
- **Merging** (the user's ruling: the chat approval is the merge approval). Work the user approved in the chat, with
  its checks green, merges without asking: turn on auto-merge when opening the pull request (merge commit), or merge
  it once the checks pass if auto-merge cannot be turned on. Only a two-way door (`/pr-body`, "Safe to merge or not"; when
  unsure, it is one-way), and nothing this repo's CLAUDE.md lists as always asking. A one-way door waits for the user.
- **One feature, one branch, one pull request** (`questions.md` §2): each feature or issue gets `WORK_BRANCH-<topic>`
  (1 to 4 lowercase words; `branch-guard.mjs`) from `origin/main`, and its own pull request to `main`. Never work on
  `main`; rename a `claude/...` branch first (`git branch -m`; not in a project thread: `project-threads.md`).
  `WORK_BRANCH` holds only the docs (handoff, `notes/`, trackers); from a feature branch, commit them in `git worktree
  add --detach <scratch> origin/WORK_BRANCH` and `git push origin HEAD:WORK_BRANCH` (rejected: fetch, rebase, retry).
  Sessions never share a folder (PC: a worktree each). Say so before two features change one file. Open feature
  branches go in Unfinished. Merged branches delete themselves (README.md, "Delete merged branches by themselves").
- **Facts expire:** a fact that can go stale (a version, an IP address, a price, who owns what, a menu path) goes in
  `notes/lessons.md`, never in a memory, ending in exactly `(check by YYYY-MM-DD)`: 3 months ahead by default, 12 at
  most. One the user confirmed reads `(verified by the user, YYYY-MM-DD)`, gets 12 months and wins over one Claude
  worked out. The brief lists due facts first (STALE FACTS); re-check them before relying on them.
- **Project or shared:** a lesson only about this project goes in `notes/lessons.md`; one true in any repo (Claude
  Code, the PCs and tools, working with the user, a first correction) goes under `## Shared (goes to every repo)` at
  its end, and Claude says so in the chat. Nothing collects it by itself: in a master copy session it is written
  into `.claude/rules/shared-lessons.md` (an everyday rule) or `.claude/lessons/shared-facts.md` (a narrow fact),
  and the sync brings it to every repo; then delete it from the Shared section.
- **Corrected twice becomes a hook:** the first correction goes under "Hook candidates" in `notes/lessons.md`; at
  the second, propose a hook that blocks it, with a recommendation (`/never-again`). Prose alone is not enough.
- **Size lanes and time:** sort a job by size first. Spike: one cheap probe, then a two-sentence finding. Bounded: an
  isolated fix or 1 to 3 files; propose a change to a public interface or to data first. Architectural (over 3 files,
  several parts or breaking changes): `/crew` starts by itself (say so; the brief waits for the OK), `/grill-me` for
  open questions. From Bounded up, first say "Done when: ...": the start-to-finish test, plus a number to hit where one
  helps. Spike and small Bounded jobs never go to helpers: they cost 14 to 30% more (#65). A round: 1 to 15 min in 18
  measured (feel 4 to 6 times too high); many files are several rounds, say how many; the user's part apart.
- **Use the skill that fits** even when not called, and say so in one line ("Used `/plain` for this"). A review on
  a pull request always goes through `/verify`. `/crew` holds its roles; at start, read an open round in `notes/crew/`.
- **Off switch:** when the session start says WORKFLOW OFF (the user created `.claude/workflow-off` on GitHub), no
  hook runs: say so first, and keep to these rules by hand. Claude never creates that file.
- **The setup comes from github.com/furythestunner/workflows** (`.claude/workflow-version` names the commit).
  Project values go only in `.claude/ground-truth.conf`, never in the scripts.
- **Workflow changes** (hooks, skills, agents, cheat sheets, these rules) and workflow to-dos (issues) belong in the
  master copy (github.com/furythestunner/workflows) only. The sync pull request brings them to every repo; the sync
  merges it, except one with steps by hand, which waits for the user. Never edit a synced file in a project repo
  (`.claude/workflow-manifest`; `.claude/hooks/synced-guard.mjs` blocks it): the next sync undoes it. A project's own
  skills go in `.claude/skills/<name>/` (a name the master copy does not use) with one line in
  `.claude/skills/CHEATSHEET.project.md`; the sync never touches them.
