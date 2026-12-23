---
name: picture-gate
description: The gate every picture must pass before it gets into the app or a theme (colours, vector, readable, no AI slop). Use for any new, repaired or recoloured colouring sheet, theme, icon, app asset, story picture or puzzle picture, before it is made and before a pull request or a theme publish. Also when the user says "új lap", "új kép", "rajz", "téma", "ikon", "AI slop", "nézd át a rajzokat", or sends a photo of a bad drawing.
metadata:
  short: "Checks every new or changed picture: scripts first, then a recorded look by eye."
---

# Picture gate

No picture is done until `verify` ends with 0 failing. Why: a clownfish with a second tail got in although "all sheets
were checked"; no script saw it, and nobody could tell who had looked at it. Now the look leaves a record that is tied to
the exact files. A changed file makes the record old.

CI runs the same (`.github/workflows/gate.yml`), and `build.yml` and `release.yml` stop a release with a bad picture.

    GATE="uv run --with pillow --with numpy --with scipy --with pymupdf --with scikit-image python -I tools/picture_gate.py"

## Before you draw: the rules

**Colours.** Each character has its real colours; compare with a reference picture. Hands are skin, a collar is dress, not
skin. Eye white is white, pupil black, iris from `_iris` in `tools/colour-maps/characters.json`; the child does not colour
eyes. White is never a colour to fill: a white part gets an `FFFFFF` point. Simple drawings have real-life colours too.
**A colour you do not know: ask Balázs, never guess.**

**Fillable.** Big closed shapes, no gap, no uncoloured part. Hair, waves and skirts in one or a few pieces, no detail too
small for a finger of a 3 year old. Close a gap with an invisible barrier, not with ink. Never thin lines or fill
pinholes on a face.

**Vector.** A real vector PDF; PNG and thumbnail are rendered from it. Even lines, not thicker or thinner than the theme's.

**Readable.** The child sees at 160 px what it is. A meaningful subject (no empty hat on the ground), no clutter, not too
bare (a basket with several fruits, not one plain apple). Simple things get a background, and not always sun and cloud;
characters stand alone. Centred, not cut off, no white frame.

**No AI slop.** Count legs, arms, hands, wings, ears, eyes, tails. No text, logo, ©, arrow, frame, black blot or loose
line. Both eyes complete, matching, round. The character is on model.

**Style.** Things and icons have no face. App art: ink 4A2F3A, same style as its neighbours. No small crown on the girl's
hat. No cut line on a moving part. No two nearly equal sheets in a theme. The cover is the most telling character.

## Steps

1. Make or repair the picture. Repair: `tools/sheet_patch.py`, same id.
2. `$GATE check` (changed pictures only). Repair every BLOCK. WARN: look at it yourself.
3. `$GATE card --ids ID ... --subject ID=NAME:PLAN ... --out /tmp/cards`. NAME is what it is in English ("clownfish"),
   PLAN is its body plan (`tools/gate/plans.json`: fish, animal, bird, person, object, vehicle, scene, icon ...).
   Two figures: `ID=girl:person+cat:upright animal`. Each batch holds one hidden bad picture.
4. For each batch folder start one new subagent on **Sonnet** (never yourself, never Haiku: it failed the exam). Prompt:

   > Read <batch folder>/TASK.md and do it for the pictures in that folder with the Read tool, one card at a time; look
   > closely. Write the JSON list to /tmp/cards/<batch>.json. Read nothing else and run no image analysis code. Return only "done".

   Give no hint: not the id, not the repair, not `key.json`.
5. `$GATE record --key /tmp/cards/key.json --answers /tmp/cards/<batch>.json --looker claude-sonnet-5-6`.
   - pass: done.
   - FAIL: open the card and look at the named place. A real fault: repair it (step 1). Not sure: make a new card and let a
     new looker look (a clean second look counts; two failed looks mean repair or drop).
   - A false alarm you can explain: one entry in `tools/gate/accepted.json` with `id`, `rule`, `hash` and `reason`. Name it
     in the pull request.
   - VOID: the looker missed the hidden picture. Give the cards to a new looker.
6. `$GATE verify` ends with 0 failing. Commit the picture and its record (`tools/gate/looks/`) together.
7. Green: merge or publish without asking.

At most 2 repair rounds, then drop it or draw a new one (same id; `record ... --redrawn ID`).

## Private themes (kids-colouring-themes)

Same steps with `--root ../kids-colouring-themes`: the records go to its `gate/` folder. Then
`python -I tools/publish_themes.py --in-place` (same `uv run` prefix): it checks, raises the version and writes the `gate`
stamp in `index.json`. Commit `themes/`, `gate/` and `index.json` in one pull request there. That repo has no CI, so this
command is its gate. **Never** put a private sheet, card, record or reference picture in this public repo or its pull
requests. Reference pictures: `../kids-colouring-themes/gate/refs/<character>.png`; the card shows them by itself.

## When Balázs sends a photo of a fault

It is an example. Name the kind of fault, look for it on all sheets, then repair. If the gate let it through, add that sheet
to `tools/gate/canaries/` (built-in art only) or a check to the tool, so it cannot come back.

## Never

- Never say "all checked". Quote the line of `verify`: "n looked, m baseline (not passed)". `baseline` is an old picture
  that was there before the gate and has no recorded look.
- Never write a record, a stamp or a baseline entry by hand, and never change a limit in the pull request of a picture.

The look is not perfect. On the exam (`tools/gate/exam.json`) Sonnet caught 9 of 12 bad sheets with two looks. So look at
the cards yourself too when a picture is important.
