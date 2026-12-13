# Színező: kids colouring app for iPad (family use only)

Agreed on 2026-12-13. Private: never App Store, never shared.

## Target
- iPad 6th generation, iPadOS 17.7.11 (deployment target iOS 17.0). Finger only.
- Child aged 3.5, design for age 3 to 5. Icons only, no text. One child, no profiles.

## Build and install
- No Mac: GitHub Actions (macos-15 runner) builds an unsigned .ipa with XcodeGen + xcodebuild.
- Install: AltStore Classic + AltServer on the Windows PC, free Apple ID. Auto-renew over Wi-Fi every 7 days.
- Cost: 0 USD.

## App
- Flow: theme, then picture, then one of 4 game icons.
- Game types: dot connect (dots made from each sheet's outline, default 1-10, parent can raise to 20),
  tap fill, assisted colouring (paint stays in the area first touched), free colouring (no assist).
- Tools: crayon, marker, pencil, glitter pen, rainbow pen, stickers.
- Sparkle: twinkling glitter paint + sparkle bursts while drawing or filling.
- Colours: one colour button opens 24 swatches.
- Also: undo, eraser, gallery (autosave), save to Photos, sounds. Parent lock: easy sum.
- Green check ("Kész") under the bin: saves and plays a random party (runner, parade, jumper, balloons,
  fireworks), emoji animals drawn in code. After the party the picture closes (back to the sheets).
- Home screen of folders, each with a small title: simple pictures, characters (themes not in the basic
  list, or theme.json "group"), pixel, finished drawings. A theme folder opens all its themes' sheets in one list.
- Pixel game (home card): 10 x 10 squares, each shape belongs to one colour (circle, star, square, heart).
  Tap or swipe the matching squares; a wrong shape only wiggles. 12 original pictures, progress kept.
  Shaded group: 8 animals with 5, 8 or 12 colours (12 shapes), grids up to 18 wide that follow the outline.
  Two fingers zoom (up to 4x) and move the grid; one finger colours; a blue button resets the zoom.
  The list shows each picture faded in its colours, so the child sees what it becomes.
- Part game (fifth game icon, simple sheets only: 2+ parts, at most 16 closed areas): the app splits the
  sheet into its closed areas, zooms to one part at a time (highest big part first, then its neighbours),
  and each part gets its own dots 1..n; the joined line follows the outline, so it curves.

## Themes
- About 20 sheets per theme. First: Elsa, Cars, Bluey, Paw Patrol, Winnie the Pooh, Mickey & Minnie,
  Disney Princesses, Toy Story, Lion King.
- A starter theme of original line art is built in (works offline on first open). Character sheets: the
  user downloads them into inbox/<theme>/, tools/make_theme.py cleans them. Themes live in a private repo; the app downloads new
  themes itself on Wi-Fi.

## Odd cases
- Download fails: keep current themes, retry next open, no message to the child.
- Theme removed online: stays on the iPad until the parent deletes it.
- Every picture autosaves.

## Build order
1. Pipeline test: cloud build + AltStore install of a test canvas app. Done.
2. Free colouring, all tools, sparkle, colours, undo, eraser, autosave, gallery, starter theme. ← current
3. Tap fill and assisted colouring.
4. Dot connect.
5. Theme download, the other 8 themes, sounds, save to Photos, parent lock.
