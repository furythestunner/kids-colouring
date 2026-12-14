# Handoff (2026-12-14 05:20 CET)

Read by /session-start. Open work: the GitHub issues. Decisions and rulings: `questions.md`. Rewritten at each /handoff.

## Next (Claude's own work, nothing for the user; in order)
1. [kids-colouring] #7 Characters folder: sub-folders per theme. `kids-test-feedback` is merged (#10), so it can
   start now. Disney folder (Hercegnők, Jégvarázs) and a separate Bluey folder beside it, each sub-folder with a
   small title (rulings in `questions.md` §2, 2026-12-13). Files: `HomeView.swift`, `SheetGridView.swift`,
   `Router.swift`, `ColouringApp.swift`, `PLAN.md`. Check first that open PR #16 or the #11 to #13 branches do not
   touch these files. Done when: branch build green, PR merged, iPad steps given.
2. [kids-colouring] #8 round 2, the app part: read `"colours": [{"at": [fx, fy], "hex"}]` per sheet from
   theme.json (35 sheets have it, published 2026-12-14); with a map, numbers follow the map colours (one number per
   colour, up to 8); every tappable area gets a number (smaller badges); very tiny areas fill by themselves at the
   end; a used-up number leaves the number column. Without a map: today's behaviour. Files: `RegionMap.swift`
   (`numberSpots`), `CanvasView.swift` (`startNumbers`), `ColouringController.swift`, `ColouringScreen.swift`
   (`numberColumn`), `ThemeLibrary.swift` (`SheetInfo`), `Palette.swift`. Over 3 files: run it as /crew.
   Maps are made with `tools/colour_map.py` and kept in `tools/colour-maps/<theme>.json`.

## Waiting for the user (the user's steps)
- 🟡 Test release 0.8.1 (60) and the new theme versions on the iPad (added 2026-12-14, about 5 min):
  1. Open AltStore, tab My Apps, tap Update next to Színező.
  2. Open Színező on Wi-Fi; the themes update by themselves.
  3. Jégvarázs, big Elsa portrait, "Vonalon belül": colour the dress and the star brooch; strokes show at once,
     the brooch fills in one piece.
  4. Another detailed sheet (Anna's cape): very tiny pieces colour together with their neighbours.

## Unfinished
- kids-colouring: other sessions own `kids-test-stamp-parent` (PR #16, CI green, worktree
  `.claude/worktrees/learning`) and `kids-test-trace-picture` (worktree `.claude/worktrees/ideas`, issues #11 to
  #13 In progress). Not this session's work; check them before touching the same files.
- PC only (outside git, by design): `themes-private/` holds the cleaned Elsa sheet and the colour maps; both are
  published to kids-colouring-themes (Bluey v3, Hercegnők v2, Jégvarázs v2).
