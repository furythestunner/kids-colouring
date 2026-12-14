# Colour by number with real colours (#8, round 2: the app)
Ask: Balázs (2026-12-13, iPad test on the Olaf sheet): colour by number gave Olaf a yellow head and a red body; the
nose, arms, eyes and mouth had no number; the column always showed 1 to 5. Rulings (`questions.md` §2, 2026-12-13):
the numbers use each character's real colours from a colour map per sheet in theme.json; sheets without a map keep
today's numbers. Every area big enough to tap gets a number (Olaf's nose does; the child can zoom in). Only the very
tiny areas fill by themselves with their real colour when the picture is done. A number whose areas are all filled
leaves the number column. The child cannot read: digits are learning content (allowed), no other text.
Context:
- Data (published 2026-12-14, 35 sheets of bluey, hercegnok, jegvarazs): each sheet object in theme.json may have
  `"colours": [{"at": [fx, fy], "hex": "2E7D32"}, ...]`: `at` is a point as fractions of the sheet (0..1, y from
  the top), `hex` is RRGGBB without "#". One entry per app area (19 to 92 entries a sheet), 3 to 8 distinct colours
  a sheet. The points were computed with the app's own area code (`tools/colour_map.py` mirrors `RegionMap.build`).
- `Colouring/Model/ThemeLibrary.swift:3-7` `struct SheetInfo: Codable, Hashable, Identifiable { id, image, thumb }`.
- `Colouring/Canvas/ColouringController.swift`: `init?(ref:library:store:)` finds `theme.sheet(id:)` (about line
  76) and builds `CanvasView(... numbersGame:, paper:)` (about line 80); `numberPick` (line 21), `colour` (line 43,
  uses `NumberPalette`), the number setup after init (about lines 100-105), `pickNumber(_:)` (about line 134),
  `numbersFinished()` (about line 143).
- `Colouring/Canvas/CanvasView.swift`: init starts `RegionMap.build` in the background and calls
  `startNumbers(map?.numberSpots())` (about lines 138-150). Colour by number section `// MARK: Colour by number`
  (about lines 1197-1300): `NumberTarget {label, number, layer}`, `startNumbers` (round-robin `i % kinds + 1`,
  badge size `min(max(spot.room * 1.3, 64), 150)`, border `NumberPalette.uiColors`), the UI-test
  `accessibilityValue` "number@fx,fy;...", `numberCheck(area:)`, `numberFilled(area:)`, `finishNumbers(animated:)`.
  `fill(at:)` (about line 1300) shows how one area is filled: `map.mask(for:)`, clip, fill, one undo entry
  `.paint(surface.patch(for: r), glitter:, removed:)` after `surface.beginStroke()`, `refreshPaint()`.
  `giveHint()` (about line 1004) hops a badge of `numberPick`.
- `Colouring/Canvas/RegionMap.swift`: `area(at:search:)` (line 185), `label(at:)`, `mask(for:)` (line 210),
  `pixelCount`, `NumberSpot {label, point, room}` and `numberSpots(minRoom: 36, limit: 24)` (line 248): skips the
  background label (`backgroundLabel()`, line 405) and areas under `width*height/1200` pixels; `room` = clearance
  in canvas pixels. Areas under `width*height/3000` pixels are already merged into neighbours by `build`.
- `Colouring/Model/Palette.swift:24-30` `NumberPalette` (5 fixed colours).
- `Colouring/Screens/ColouringScreen.swift` `numberColumn` (about line 362): `ForEach(1...NumberPalette.hex.count)`,
  70 pt circles, spacing 12, ids `number-<n>`; shown in the right rail under the back and speaker buttons.
- UI test `ColouringUITests/ScreenshotTests.swift` `testNumbersAndWord` (about line 350) reads the canvas
  `accessibilityValue`, taps `number-<n>` then the point, on a built-in sheet without a map. Its first "wrong try"
  taps `number-<first % 5 + 1>`.
Spec:
1. Data, `ThemeLibrary.swift`: `struct MapColour: Codable, Hashable { let at: [Double]; let hex: String }`;
   `SheetInfo` gets `let colours: [MapColour]?` (optional: missing in older packs and built-in themes).
2. `ColouringController.swift`: pass the sheet's colours to the canvas only for a new numbers game
   (`colourMap: numbersGame ? sheet.colours : nil`); blank paper and saved pictures pass nil.
3. `CanvasView.swift`, a new init parameter `colourMap: [MapColour]? = nil`. In the background block, with
   `numbersGame` and a non-empty map, build a number plan from the map instead of `numberSpots()`:
   a. For each entry: point = (fx * width, fy * height); label = `map.label(at:)` (exact pixel; skip 0 and the
      background label). The first entry for a label wins. Parse hex with `UInt32(hex, radix: 16)`; skip bad ones.
   b. Colours: the distinct hex values, sorted by the total pixels of their labels, biggest first; number n = index
      + 1, at most 8 numbers. Labels of a 9th or later colour are not numbered: they join the auto-fill list (d).
   c. Spots: `RegionMap.numberSpots` gets optional parameters so the map path can ask for a spot in every given
      label: `labels: Set<Int32>? = nil` (only these), `minPixels: Int32? = nil` (nil = today's
      `width*height/1200`; the map path passes 0), with `minRoom: 12` and no practical limit (e.g. 500). Default
      arguments keep today's call unchanged.
   d. A mapped label with a spot gets a badge; a mapped label without a spot (room under 12) goes to the auto-fill
      list with its colour. Labels that no map entry hits get no number and are left alone.
   e. If the map path gives fewer than 2 badges, fall back to today's path (`numberSpots()` and round-robin).
   f. Badges on the map path: size = `min(max(spot.room * 1.7, 22), 120)` (fits inside the area), font and text
      frame scaled from size as today, border width `max(2, size * 0.06)`, border colour = the number's colour.
      The no-map path keeps today's badge size and `NumberPalette` colours.
4. `CanvasView` number state: `private(set) var numberColors: [UIColor]` (index n-1; `NumberPalette.uiColors` on
   the no-map path, the map colours on the map path) and `var numbersLeft: [Int]` (sorted distinct numbers of the
   remaining targets). A callback `var onNumbersChanged: (() -> Void)?` fires once `startNumbers` has placed the
   badges, and in `numberFilled` when the last target of a number goes (that number left the column). Both paths.
5. Auto-fill: when the last numbered target is filled, before `finishNumbers(animated: true)` plays the party,
   fill every auto-fill label with its colour (plain fill like `fill(at:)` `default:`), all in one undo entry (one
   `beginStroke`, the union rect, one `.paint` patch), then `refreshPaint()` and `onChange?()`. No sound of its own.
6. `ColouringController.swift`: `@Published private(set) var numberColours: [Color]` and `numbersLeft: [Int]`,
   filled from the canvas in `onNumbersChanged`. When `numberPick` is no longer in `numbersLeft`, the pick moves to
   the next higher number left, else the lowest left (no voice; `canvas.numberPick` and `canvas.color` follow).
   `colour`, `pickNumber` and the init setup use `canvas.numberColors` instead of `NumberPalette` (guard the index).
7. `ColouringScreen.swift` `numberColumn`: `ForEach(controller.numbersLeft, id: \.self)`; circle colour
   `controller.numberColours[n - 1]`; 70 pt and spacing 12 for up to 5 numbers, 56 pt and spacing 8 for more (8
   must fit under the back and speaker buttons on an 820 pt high iPad); a number leaving the column animates out
   (`.transition(.scale.combined(with: .opacity))`, animation on `numbersLeft`). Ids `number-<n>` stay.
8. UI test value: keep "number@fx,fy;..." for every badge, as today.
9. `PLAN.md`: the colour-by-number line says: with a colour map (theme.json "colours"), numbers follow the
   character's real colours (up to 8), every tappable area has a number (smaller badges for small areas), very
   tiny areas fill by themselves at the end, and a number whose areas are all done leaves the column; without a
   map, numbers go round by area size as before.
Files: Colouring/Model/ThemeLibrary.swift Colouring/Canvas/CanvasView.swift Colouring/Canvas/RegionMap.swift Colouring/Canvas/ColouringController.swift Colouring/Screens/ColouringScreen.swift Colouring/Model/Palette.swift PLAN.md
Out of scope: the area code in `RegionMap.build`; `tools/` and the theme packs; the dot and part games; the free
mode; other tools; `ColouringUITests/` (the existing test must still pass as is).
Done when:
- No Mac here: nothing builds on the PC. Read every changed Swift file once more for compile errors (Codable and
  Hashable after the new fields, `@MainActor` on the controller, closures with `[weak self]`, optional indexes).
- `git diff --stat` shows only the files above.
- `testNumbersAndWord` still works by reading: on the built-in sun sheet (no map), `number-<first % 5 + 1>` must
  exist in the column at the start; if the no-map path uses fewer than 2 numbers, say so.
- On the iPad (Balázs, after a release): Jégvarázs, Olaf sheet, colour by number: Olaf's body has the white-ish
  number, the nose the orange one; the nose, arms, eyes and mouth have small numbers; a used-up number leaves the
  column; tiny bits fill by themselves at the end; a basic sheet (no map) works as before.
Report: use your report format.

Status: in review (approved: handed out by Balázs in the chat, 2026-12-13; rulings in questions.md §2)

## Crew log
- Scouts: 0 (the orchestrator read the number code itself).
- Implementer runs: 1. Fence: all inside (Palette.swift not needed).
- Orchestrator fixed: renumber badges when a colour has no badge (no gap in the column).
- Reviewer: skipped (diff about 200 lines, read in full by the orchestrator); /code-review ran before the PR.
- Scope slips: `RegionMap.backgroundLabel()` made internal (needed, inside an allowed file). Wrong scout findings: none.
