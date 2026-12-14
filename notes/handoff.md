# Handoff (2026-12-14 06:35 CEST)

Read by /session-start. Open work: the GitHub issues. Decisions and rulings: `questions.md`. Rewritten at each /handoff.

## Next (Claude's own work, nothing for the user; in order)
1. [kids-colouring] Sticker book removal: branch `kids-test-no-sticker-book` (pushed). Build run 49220182612
   was started 06:30. Green: `/code-review`, pull request, merge (`gh pr merge <n> --merge`). Ruling: `questions.md` §2.
2. [kids-colouring] Game picker cards with example pictures: branch `kids-test-mode-pictures` (pushed;
   `Colouring/Screens/ModePreview.swift`, `ModePicker` in `SheetGridView.swift`). Build run 49220186023. Same steps.
   Both branches change `PLAN.md`: merge main into the second before merging it.
3. [kids-colouring] #26 tool rail as a tool pouch with real-looking tools, own art drawn in code (Balázs's
   reference: a photo of the Disney colouring app). Move #26 to In progress when starting (he asked in the chat).
4. [kids-colouring] #27 mirror drawing menu: a home folder with X2, X4, X6 cards that open blank paper with that
   mirror on. Move #27 to In progress when starting.
5. [kids-colouring] Release: the iPad has 0.8.1 (86). Not on it yet: #24 number lock, #25 parent sum, and
   items 1 to 4. Ask Balázs before `tools/publish_release.py` (CLAUDE.md "Ask before").

## Waiting for the user (the user's steps)
- 🟡 Trace game (added 2026-12-14, about 1 min): tell Claude which digit drew the wrong way. All 10 digit paths
  follow the usual start-at-the-top rules; only M and N start at the bottom. Claude fixes M and N if you say so.
- 🟡 After the next release (added 2026-12-14, about 5 min): on the iPad, AltStore > My Apps > pull down >
  Update Színező. Then test: crayon and stamp brush in a big area of the Elsa sheet (no lag); Moana colour by
  number (done and unnumbered areas take no paint); the gear asks a sum; the back button is top right.

## Unfinished
- kids-colouring: `kids-test-no-sticker-book`, committed and pushed, not merged (Next 1).
- kids-colouring: `kids-test-mode-pictures`, committed and pushed, not merged (Next 2); the main checkout is on it.
