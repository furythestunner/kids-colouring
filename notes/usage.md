# Usage

Written by `.claude/hooks/run.mjs`: how often each hook fired (blocked a call, sent Claude back or added a
note) and each skill was used, counted from the first day in its row. A row that stays low is a candidate to
cut; a hook or skill with no row never fired. Do not edit by hand.

| What | Times | First | Last |
|---|---|---|---|
| `crew-nudge` | 8 | 2026-12-13 | 2026-12-14 |
| `handoff-check` | 3 | 2026-12-14 | 2026-12-14 |
| `issue-guard` | 2 | 2026-12-13 | 2026-12-14 |
| `review-guard` | 8 | 2026-12-13 | 2026-12-14 |
| `skill code-review` | 19 | 2026-12-13 | 2026-12-14 |
| `skill crew` | 2 | 2026-12-13 | 2026-12-14 |
| `skill handoff` | 3 | 2026-12-14 | 2026-12-14 |
