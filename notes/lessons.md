# Lessons

Facts that can go stale end in `(check by YYYY-MM-DD)`.

- Colour-by-number and "Vonalon belül" use the sheet's closed areas. Downloaded sheets with fine detail (ice
  patterns, a jewel) make dozens of tiny areas that a child cannot hit. Clean them before publishing: remove thin,
  faint lines (opening plus a dark threshold) and swap a busy jewel for one simple shape. Seen on the Elsa
  portrait, 2026-12-13.

- kids-colouring does not allow auto-merge on GitHub: once the checks are green (or there are none), merge an
  approved pull request by hand with `gh pr merge <n> --merge`. Seen 2026-12-13, #9.

- GitHub Actions on a private repo stops when the account's payment fails or the spending limit is reached: the
  job shows "failure" with no steps and no log. Read the reason with `gh api
  repos/<owner>/<repo>/check-runs/<job id>/annotations`. kids-colouring is public since 2026-12-14, so its
  macOS builds are free (check by 2027-03-14).

- Quartz: a stroke clipped by an area mask works over the whole mask unless it is also clipped to a small box
  around the finger; two image masks on top of each other are slower still. Lag in big areas (Elsa sheet),
  fixed 2026-12-14 (#22). Clip to the segment box first, and combine masks into one small mask.

## Hook candidates

- Claude told the user to set an issue to Ready on GitHub; he wants the question asked in the chat, where his
  answer hands the issue out (Backlog → In progress). First correction, 2026-12-13, #7.

- A short dislike ("I dislike this unlock") can point at a different screen than the one Claude is on: Claude
  removed the parent sum when Balázs meant the sticker book's unlock progress. Ask which screen first. First
  correction, 2026-12-14.

## Shared (goes to every repo)

- Ask for an issue's go-ahead in the chat, never "set it to Ready on GitHub": the chat answer is the hand-out
  (Balázs, 2026-12-13, kids-colouring #7; first correction, a hook candidate).
- `review-guard.mjs` counts a `gh pr create` that a hook blocked as a real pull request, so it clears the review
  done just before it. Fix in the master copy: skip tool calls whose result is a hook denial (2026-12-14,
  kids-colouring #28).
