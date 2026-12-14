# Colour maps: a PC tool that finds the app's areas and writes a colour map per sheet

Ask: Balázs (2026-12-13, Hungarian, after testing colour by number on the iPad with an Olaf sheet): the numbers
missed many areas, and the colours should be "harmonious colours that give the real character's colours". He picked
"a colour map per sheet, written by Claude into theme.json". This round builds only the PC tool; Claude then writes
the maps by hand. The app reads the maps in a later round (#8).

Context:
- The app finds closed areas in `Colouring/Canvas/RegionMap.swift`, `build(lineArt:reach:)` (lines 28 to 165):
  1. draw the line art (RGBA PNG, black ink on transparent) on white paper, as 8-bit grey;
  2. wall = grey < 160, then widened by 1 px in all 8 directions (3 x 3);
  3. 4-connected flood fill of the non-wall pixels gives the open areas, each with a pixel count;
  3b. if at least one open area has >= n / 3000 pixels (n = width x height), every open area under n / 3000 is
     "tiny": its pixels get label 0 and are marked tiny;
  4. areas grow into label-0 pixels one ring at a time (4 neighbours) for `reach` = 8 rings; after that they grow only
     into tiny pixels until nothing changes; a tiny pixel still at 0 gets its own old label back.
- Background: the area that holds the paper around the drawing (`backgroundLabel()`, line ~395): take the label
  found most often along the sheet's outer border.
- Themes live outside git in `themes-private/<theme>/` (repo root of the main checkout:
  `C:/Users/fury/Documents/CLAUDE/CODE/kids-colouring/themes-private`). Each has `theme.json`:
  `{"id", "name", "cover", "sheets": [{"id", "image", "thumb", "source"}]}`; sheets are 2048 x 1536 or 1536 x 2048.
- Python tools run as `uv run --with pillow --with numpy --with scipy python -I tools/<name>.py ...`
  (see `tools/make_theme.py`, header).

Spec: a new file `tools/colour_map.py` with two commands.

1. `areas --theme <theme folder> --out <folder>`. For each sheet in the theme's `theme.json`:
   - compute the labels exactly as steps 1 to 4 above (numpy/scipy are fine; the result must match pixel for
     pixel in the open areas);
   - for every area that is not the background, pick a sample point: the pixel of its open part (before step 4
     growth) furthest from the area's edge (distance transform);
   - write `<out>/<sheet id>-areas.json`: `{"width", "height", "background": <label>, "areas": {"<label>":
     {"at": [x / width, y / height] rounded to 4 decimals, "pixels": <count after growth>}}}`;
   - write `<out>/<sheet id>-areas.png`: the sheet on white, each non-background area tinted with a distinct light
     colour, the line art on top, and the area's label number in small dark text at its sample point (font size
     about 22 px; areas under 400 pixels get no text, only their tint). Downscale the final image to 1400 px on its
     long side, so it can be viewed as one picture.
2. `apply --theme <theme folder> --map <map.json> --out <folder>`. `map.json` is
   `{"<sheet id>": {"<label>": "RRGGBB", ...}, ...}` written against the labels from `areas`.
   - For each sheet in the map, recompute the areas (same code), and write into that sheet's entry in `theme.json` a
     key `"colours": [{"at": [fx, fy], "hex": "RRGGBB"}, ...]`, one entry per mapped label, using the sample point.
     Keep every other key and the sheet order as they are; write with `indent=2, ensure_ascii=False`.
   - A label in the map that does not exist, or is the background: print a warning line and skip it.
   - Write `<out>/<sheet id>-coloured.png`: every mapped area filled with its colour, unmapped areas white, line art
     on top, downscaled to 1400 px on the long side.
   - Sheets not in the map: leave their `theme.json` entry untouched.
3. A short module docstring with both commands and the `uv run` line, like `tools/make_theme.py`.

Files: tools/colour_map.py
Out of scope: the app (`Colouring/`), `tools/make_theme.py`, `tools/publish_themes.py`, publishing anything, any
change inside `themes-private/` other than `apply` runs you make on a copy for testing.

Done when:
- `areas` runs on a copy of `themes-private/jegvarazs` (copy it to a temp folder first; never write into the real
  `themes-private` folder) and writes one json and one png per sheet (13 sheets).
- The png for `jegvarazs-12` (Olaf) shows Olaf's body, nose and arms as separate tinted areas with numbers.
- `apply` on that copy with a small hand-written map (3 labels of `jegvarazs-12`) adds `colours` to that one sheet
  only and writes a coloured png where those 3 areas are filled.
- Report the run time of `areas` for the 13 sheets.
Report: use your report format.

Status: in PR (tool + 35 colour maps)

## Crew log

- Scouts: none (the orchestrator read RegionMap.swift and the theme files this session).
- Implementer runs: 1 (tools/colour_map.py, 211 lines). Fence: clean.
- Reviewer: skipped; one new 211-line PC tool, read in full by the orchestrator. Accepted as is.
- Scope slips: none. Wrong scout findings: none.
- After the tool: the orchestrator wrote the colour maps for 35 sheets (tools/colour-maps/*.json), checked each
  theme on a copy with `apply` previews, then wrote them into themes-private (not published).
- Files beyond the brief, by the orchestrator: tools/colour-maps/*.json, PLAN.md (one line).
