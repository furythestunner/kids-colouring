# Színező: kids colouring app for iPad (family use only)

Agreed on 2026-12-13. Private: never App Store, never shared.

## Target
- iPad 6th generation, iPadOS 17.7.11 (deployment target iOS 17.0). Finger only.
- Child aged 3.5, design for age 3 to 5. Icons only, no text. One child, no profiles.
  Exception: learning content (digits, letters, words to read) is shown on purpose; buttons stay icons.

## Build and install
- No Mac: GitHub Actions (macos-15 runner) builds an unsigned .ipa with XcodeGen + xcodebuild.
- Install: AltStore Classic + AltServer on the Windows PC, free Apple ID. Auto-renew over Wi-Fi every 7 days.
- Cost: 0 USD.

## App
- Welcome screen (2026-12-21, issue 150): on every launch, about 5 s: a rainbow draws over the cream paper, a paint ring with
  "Gyere, játsszunk!" in the middle splashes in, both mascots rise from the bottom corners and wave; then the
  view zooms into the ring and the home opens out of it. A tap skips the greeting. No buttons, prices, ads or links; works
  offline (`Screens/WelcomeView.swift`; UI tests start with `-test.noWelcome YES`).
- Flow: game first, then the picture (changed 2026-12-14, Balázs and his partner): the home screen shows one big card per game
  (fill, colour by number, inside the lines, dot connect, trace, free drawing, part game), each with its example picture;
  a card opens the picture folders for that game, then the sheets, and a tap on a sheet starts it (no second choice;
  back goes up one level). Colour by number shows only sheets with a colour map (every theme has one now, built-in hazi, vad, jarmu, viz included; the old mosaic sheets have none);
  the part game shows only sheets simple enough for it (checked in the background, kept). A folder with no simple sheet is hidden for this game; an empty folder goes back instead of showing a white page.
- Game types: dot connect (dots made from each sheet's outline, default 1-10, parent can raise to 20),
  tap fill, colour by number, assisted colouring (paint stays in the area first touched), trace the picture
  (the lines show faint grey with darker dots; the child goes over them, the rainbow pen first), free colouring.
  Very tiny areas (under about 32 x 32 px, like the gaps in a jewel) join their neighbours, so a finger can colour them.
- Game cards (home screen, was the in-sheet picker): each game is a card with a small example picture (`menu_*`, in the tool icon style) and its name. The grid wraps by screen width.
- Colour by number: numbered colours replace the colour button. With a colour map (theme.json "colours"), numbers
  follow the character's real colours (up to 8), every tappable area has a number (smaller badges for small
  areas), white areas get no number and stay paper (`NumberPalette.isWhite`, Balázs 2026-12-23), very tiny areas fill by themselves at the end, a big area the map does not name (not the paper) takes the colour of the nearest named point, and a number whose areas are all done leaves the column.
  The eyes get no number: the white stays white and an iris fills by itself in the character's eye colour (points with "eye": true in theme.json; such an area keeps its own place even when it is very small). In finished pictures (puzzle, memory, scratch) a very small iris is a circle ("iris": its radius).
  Without a map, numbers go round by area size as before: big closed areas get a digit 1 to 3, 4 or 5 (more
  areas, more numbers; thin areas like ear rings and slivers get a small badge, up to 40 areas). A wrong number wiggles and the voice says the right one. While numbers are left, only
  open numbered areas take paint (done areas and areas without a number stay as they are). When all are coloured:
  fanfare, then the normal finish (word card or party, the picture closes; no painting on top, Balázs 2026-12-15). The picked number's open areas stay bright, done areas show their colour, and the rest (paper, open areas of other numbers) is greyed out with a clear mid grey; the other digits fade (veil in `CanvasView.updateNumberFocus`, `RegionMap.veilImage`). While the tools are hidden (numbers, dot games) their rail takes no room, so the sheet uses the full width.
- Easy colour by number (Balázs, 2026-12-23): the first folder of Számos színező, "Könnyű képek" (with a star). At most 5 sheets per theme, chosen by `tools/easy_numbers.py`
  (`Model/EasyNumbers.swift`; a new theme needs a new run). A picture has 2 to 4 colours, only the big areas have a number, and the small areas fill by themselves at the end. The same sheet in the other folders is the full game with up to 8 colours. A picture left half way goes on as it was started (`ArtworkMeta.easy`).
- Tools: pencil, crayon, marker, brush (covering paint with bristle lines), roller (wide flat band),
  spray can (soft dots that build up where the finger stays), glitter pen, rainbow pen, stamp brush (a garland: a
  soft ribbon with the chosen sticker and its family taking turns, big and small, on alternate sides), paint
  bucket (one tap fills an area, also in free colouring), eraser, stickers. The drawing modes show the 12 tools
  in two columns; the stamp brush and the stickers share a row, the bucket and the eraser are last. The look is
  "Rajzfilm A, pasztell lapok" (Claude Design spec): Fredoka font (bundled, works offline), flat pastel buttons (tools on plain white) with a 3 px dark
  outline and a solid edge, pressed buttons sink, the chosen tool is a yellow sheet that tilts and jumps up. Tool icons are flat drawn
  pictures (`Assets.xcassets`, `tool_*`, `fn_*` and `menu_*`: one face-free mascot-style set with a warm brown outline, 2026-12-22; buttons are named by symbol and `IconGlyph` picks the drawn icon; `tools/draw_icons.py` draws the `fn_*` icons and some menu pictures; app icon: both mascots with a palette and a brush), the colour panel has 12 colours (6 x 2). Landscape: tools (2 columns), colour and line size on the left, the
  sheet in the middle, function buttons (back, sound, clear, done, mirror, undo) on the right. Style code: `CartoonStyle.swift`.
  On a portrait iPad (first version, being finished): function buttons on top, the sheet, tools 6 x 2, colour, line size and undo at the bottom. Only Kitöltés (tap fill) has the pattern tool (Mozaik) (stripes, dots,
  checks, zigzag; tap it again for the next pattern). Mirror button: every stroke also draws on the other half. On blank paper the
  button goes on: X4 (also top and bottom) and X6 (kaleidoscope, six copies round the middle, snowflake icon).
  Mirror drawing menu (Tükörrajz folder in the drawing group): X2, X4 and X6 cards with an example picture each;
  a card opens white paper with that mirror already on.
- Praise (2026-12-21, Balázs's daughter): when a picture, game or task is finished the voice praises. About one time in three it is
  English ("Good job!", "You've done well!", "Beautiful!", "Well done!", "Wonderful!", "Great job!"), else Hungarian ("Ügyes vagy!", "Szuper!" ...); never the
  same line twice in a row. "Nagyon szép!", "Gyönyörű!", "Beautiful!" and "Wonderful!" come only after a picture (drawing, pixel, scratch), not after a game (Balázs, 2026-12-22). The storyteller's recordings, also in English. Parent switch "Angol dicséret is" under the voice switch. Code: `Speech.praise`.
- Storyteller voice (Balázs, 2026-12-24, extended 2026-12-28 #232): the bundled stories and praise (`Colouring/Voice/`, Gemini TTS Vindemiatrix) work offline, and ElevenLabs voice packs downloaded from the private themes repo (`Model/VoicePack.swift`, `voices.json` + `voices/female.pack` Teresa X and `voices/male.pack` Narrator) cover all numbers (0 to 100), phonetic Hungarian letters (44 letters with official names like `eff`, `el`, `el-ipszilon`, `es`, `essz`), colours, shapes, words, prompts, praise, and stories. Parent area picks Női (default) or Férfi. Any text without a recording falls back to the iPad's Hungarian voice.
- Voice (parent switch): pixel marks, numbers, letters and words; the dot game is silent, no numbers spoken (Balázs, 2026-12-15). While drawing it never cuts a number
  off, at most one waits, and the same word is not repeated within 2 s; the Hang button under "back" opens a small panel with
  two switches: music, and effects with the drawing voice (each remembered), and a music volume slider under them (Balázs, 2026-12-29; the Hang icon shows "off" only when both are off). Stuck for 12 s: the next dot or number hops once, silently.
- Background music: soft instrumental tracks (felt piano, harp, nylon guitar, vibraphone) in random order, all songs once
  before a repeat, quiet, quieter while the voice speaks; parent switch and volume. The note at the bottom left of the main menu opens a small panel:
  the music on and off (Balázs, 2026-12-29), the same switch as in the Hang panel, and a music volume slider (small note to big note;
  the same value as the parent slider; moving it turns muted music on; Balázs, 2026-12-29: the iPad's buttons make the effects quieter too); hidden when the parent switch is off. The silent switch mutes all sound. Every
  tune exists once, on one set of instruments (Balázs, 2026-12-29). Two sources:
  - ElevenLabs music (Balázs approved the first 6 by ear, 2026-12-29), downloaded from the private themes repo
    (`Model/MusicPack.swift`, `music.json`, `music/`; `tools/publish_music.py` writes them, scripts and prompts in
    `tools/elevenlabs_music/`). Never in this public repo. `replaces` in `music.json` turns off older tracks; no release needed.
    21 tracks of 81 to 106 s: `tools/loop_music.py` repeats a part inside the one-minute take with a hidden join (Balázs, 2026-12-30:
    one minute is too short, and the repeat must not be noticed).
  - 12 older tracks in the app (Colouring/Sounds, music1 to music14, notes in tools/music-sources.md), made with Stable Audio
    3 Medium (Stability AI Community License, free under 1M USD yearly revenue, outputs belong to us). They play only until
    the new music is on the iPad (2026-12-30).
- Button sounds (offline fallback): tap, erase, undo and success (twinkle) are Stable Audio effects (wav in Colouring/Sounds); the other fallback effects are synthesised (`tools/make_sounds.py`).
- Sound pack (ElevenLabs, picked by ear by Balázs, 2026-12-25 and 2026-12-28): Tools: pencil, crayon, marker, brush, roller, spray, glitter, rainbow and eraser sound
  while the finger moves; stamp, sticker, bucket, mosaic and single-tap eraser sound once; picking a tool plays a short piece of its
  sound. Aquarium: quiet water, splash, eating, food, jump. Rajzvasút: rolling train, brake, whistle, new wagon, and the animals
  call when a train stops at them. The other games
  have their own too: quiet backgrounds (sticker scene, Firkalény, letter hunt), creatures, balloons, cards, wooden puzzle
  pieces (lift, click and a deeper knock for a wrong place), paint, story fill, lanterns, page turns, scratching, twinkle success chime, 20-note kalimba dot scale (`dot_0` to `dot_19`), and the party. All button and effect sounds (`tap`, `pop`, `colour`, `undo`, `bin`, `twinkle`, `fill`, `erase`, `sticker`, `fanfare`) take over automatically once published (`Sound.newer`). The licence forbids sharing
  the files on their own, so they are in the private themes repo (`tools/publish_sounds.py`) and come with the themes on Wi-Fi;
  until then the app plays its older sounds. Code: `Model/SoundPack.swift`, `App/Sound.swift`.
- Sparkle: twinkling glitter paint + sparkle bursts while drawing or filling.
- Colours: one colour button opens 24 swatches in rainbow rows of 6 (bright, light, dark, browns and greys).
- The back button is always top right (left-handed mode: top left on the colouring screen, with the colours).
- Also: undo, eraser, gallery (autosave), save to Photos, sounds. Parent lock: easy sum behind the small gear.
- Green check ("Kész") under the bin: saves and plays a random party (runner, parade, jumper, balloons,
  fireworks, rainbow, peekaboo, spin, wave, dance, show, toss) starring the app's two mascots, Hóhercegnő cica and Téli hercegnő with the
  knitted hat. Dancing, turning around, jumping and waving are drawn picture by picture (2026-12-29, Balázs: Nano Banana drawings with
  computed pictures between them; `MascotDancer.swift`, sheets `mascot_*_dance|jump|turn`, made with `tools/mascot_moves/`); in "show" the
  two dance together. A full turn has 16 drawings, a dance step has 64 pictures a sway, and each move starts and ends with the arms out, so no picture jumps (Balázs, 2026-12-29: the movement was choppy). In "toss" the mascot throws its brush up, catches it and spins it on its paw (Balázs, 2026-12-29). Since 2026-12-29 the balloons, rainbow and peekaboo parties
  and the welcome screen use them too. In the maze the two stand still (`mascot_cat`, `mascot_princess`).
  Around the mascots: pastel cartoon confetti, stars,
  hearts, snowflakes and balloons (`Celebration.swift`). After the party the picture closes (back to the sheets).
  Pictures with a known word (built-in and simple themes): first a word card; the letters light up, the
  voice reads the word, the child taps the first letter, then the party.
- Main menu greeting (2026-12-29, Balázs): when the menu opens (after the welcome, or back from a game, at most once a minute) one mascot dances in along the bottom, turns, jumps,
  waves and dances out in 6.2 s (`MenuGreeting.swift`). Taps go through it to the cards; the two mascots take turns.
- Home screen (2026-12-22, Balázs): a folder with tabs, Rajzolás, Játékok, Mesék (only when a private audio book is on the iPad) and Kész rajzok (`HomeTab`), from edge to edge of the page, with
  the parents' gear as a plain icon in a strip at the bottom right, under the cards (`parentStrip`). Four cards in a row (three on a standing iPad), so 12 places fit a lying iPad without scrolling; with more, the top of the fourth row shows. Cards that scroll out fade into the page (`softEdges`), and the list stops with a whole row on top (`RowStops`). Rajzolás starts with the wide "Folytasd" card: the newest
  picture without the green "done" (`ArtworkMeta.finished`; for older pictures the sticker of the green "done" tells); no such picture, no card.
  Kész rajzok shows the pictures that got the green "done" (Balázs, 2026-12-22 and 2026-12-23; `doneArtworks`; also those from before 2026-12-15, where nobody can tell); the small bin button there opens the
  other unfinished ones; a tap takes one out (it is on "Folytasd" again), and each is deleted after 7 days in the bin
  (`emptyBin`). The picture on "Folytasd" and one whose theme is off the iPad are never deleted by themselves. A half-done Számos színező picture
  goes on with its numbers (`startNumbers`). Szülői
  beállítások > Elrendezés > "Főmenü kártyái" has a switch per card (`HiddenCards`, nothing is deleted, the last card of a tab stays). The cards are listed in
  `MenuCards.swift`. Each card has a small title. A game card opens "Egyszerű rajzok"
  (one folder per topic: Háziállatok, Vadállatok; a topic folder opens its own sheets) and "Mesehősök" (one folder per theme (Hercegnők, Jégvarázs, Bluey; no Disney folder since 2026-12-16); a theme folder opens its own sheets), and "Kabalák" (2026-12-22: the app's two mascots, the cat and the winter princess, in 12 activities; built-in theme `kabala`, group `mascots`; it opens the sheets at once). Folders with no sheet for the game are hidden. A brand folder appears only if theme.json has "family". Cover rule (Balázs, 2026-12-15): a folder shows its most
  recognisable character. `Theme.coverSheets` names the cover sheet per theme (Jégvarázs: Elsa; Hercegnők: Belle; Bluey), `Theme.brandCoverTheme` the theme whose cover Mesehősök shows. Files: `HomeView`, `ModeFoldersView` (in `ThemeFoldersView.swift`),
  `SheetGridView`, `Router`.
- Menu order (2026-12-22, Balázs): hold a card on the home screen and drag it, as on the iPad home screen; the others make room and the
  order is remembered. A card moves inside its own tab (Rajzolás or Játékok); "Folytasd" stays first. There is no edit mode
  and nothing can be deleted; a card only held and let go stays. Parent area > Elrendezés > "Menü eredeti sorrendje" puts it back (`MenuOrder.swift`).
- Number and letter range (parents' menu, "Tanulás", 2026-12-23, `Model/LearnSettings.swift`, `Screens/LetterSetSettings.swift`): Számok goes to 10 and Párosító to 5;
  the switch "Nagyobb számok is" makes it 100 and 10. "Betűkészlet": the parent taps letters or types a name (not saved). Betűk, Betűvadászat, Lufipukkasztó and
  Párosító use only these (fewer than three: other letters fill up; CS, SZ, ZS ... only in Betűk and Párosító). Nothing chosen: every letter. Ticks stay.
- Learning: trace the numbers 0 to 10 (0 to 100 with the parents' switch; round numbers 10, 20 ... 100 have a coloured tile; Back top right, Home next to it; the board sits on a cartoon panel; the voice says the Hungarian name, 100 = száz) and the 44 Hungarian letters stroke by stroke (green start dot with an arrow). Accent marks and dots are separate steps after the letter; the voice says Hungarian letter names (emm, enn, ell, eff, err, ess). Accent marks are drawn from the bottom up.

  Directions follow Balázs's sketch (2026-12-14): O (and Q, Ó, Ö, Ő) goes clockwise from the top; 0 starts at 2 o'clock and goes counter-clockwise (Balázs, 2026-12-15, replaces clockwise); 8 starts top right;
  5 is the down stroke and belly first, then the top bar; M, N and A start at the bottom.
  A number 1 to 10 then asks to count that many things; a number over ten shows the big number with its tens (bars) and ones (dots), a tap says it again, then a party (each tap says the next number); a letter shows its word and
  picture, and opens a matching colouring sheet if there is one. The counted things shrink to fit, so five in a row
  stay inside a narrow portrait iPad.
- "Mennyi van?" (Játékok tab, `CountGameView`): 1 to 3 things, or up to 5 or 10 (level button, remembered; random drawn pictures, `obj_*`); the child taps each, the voice counts
  (1, 2, 3...), then three big number buttons appear. A wrong number only wiggles; the right one starts a party, then a new round.
- Matching game "Párosító" (Játékok tab, `Screens/ParosView.swift`, 2026-12-15): three cards left, three right. The child drags a line
  from one card to its pair, or taps one and then the other. A number goes with that many dots (1 to 5; to 10 with the parents' switch); a letter goes with a picture
  that starts with it (A, alma). A wrong pair only shakes; a right pair keeps a coloured line and the voice says the number or the letter and word.
  All three joined: fanfare, then a new round (the two kinds alternate). Stuck for 10 s: one card hops. No score, no timer, no penalty. Back button top right.
- No sticker book (removed 2026-12-14: no unlock progress). Finished digits and letters keep a tick in their list.
- Blank paper: white, black, blue, pink or yellow paper for free drawing. Scratch picture ("Kaparós kép", `Screens/ScratchView.swift`,
  `Screens/ScratchSurface.swift`): rub off a cover to find a character sheet (Disney, Bluey etc.; simple sheets
  only when no character theme is downloaded) in the character's real colours (from the sheet's colour map;
  rainbow bands when a sheet has none). Five tools (2026-12-29), each with its own cover, mark and sound: scraper (night sky,
  thin line), brush (sand, streaks), shovel (snow, flat blade), sponge (mud, smears), vacuum cleaner (fog, soft edge). Another tool
  changes the cover at once; what is gone stays gone. Three mark sizes (dots, top left): the small one keeps the picture
  a secret for longer. Tool and size are remembered. It counts as found when 75% of the cover is gone; the parent area
  sets 50, 75, 90 or 97%. The next sheet appears already covered. The board keeps the sheet's own proportions (no stretching), is centred
  and has no white panel behind it; the back and next buttons sit in a row above it. Pixel and tracing games also keep
  the back button (and tracing its again/next buttons) in a row above the board.
- Level button (Balázs, 2026-12-29: the old ones were unclear even to grown-ups; `Screens/LevelPicker.swift`): the same in every game with levels, top left: a
  staircase, green (easy) to red (hard), with a short Hungarian caption. It opens a panel with one card per level: a small picture of what changes, the staircase and
  the caption. A tap beside the panel closes it and changes nothing. In Memória, Labirintus, Kirakó (picture group and pieces), the grown-up jigsaw, Lufipukkasztó (speed),
  Mi jön ezután?, Mennyi van?, Színkeverő and Kaparós. What is no level keeps its own buttons: letters or digits (Lufipukkasztó), size of the mark (Kaparós).
- Kaparós, the cover grows back (2026-12-29): the three levels of the level button: not at all, slowly (snail), fast (bunny). Spots
  come back where nobody rubbed for 9 or 6.5 seconds; then 70% rubbed off is always enough.
- "Kincskeresés" (2026-12-29, `Screens/TreasureView.swift`) is the second way to play Kaparós kép, not a card of its own (Balázs, 2026-12-29):
  the two picture buttons top left switch between one picture and the hidden things (`ScratchGameView`), and the choice is remembered. Five things lie under the cover of a room, a sea or a
  forest. A thing that is rubbed free flies to its shadow on the shelf; all five there: party, then the next scene. Same tools, sizes
  and growing back as the scratch picture (`Screens/ScratchControls.swift`).
- Parent area also: two-column iPad layout (`NavigationSplitView`, 2026-12-31, #243) with 4 categories in the sidebar
  (Hangok, Játékok és tanulás, Elrendezés, Témák és app); voice on/off, music on/off and volume, pixel marks (shapes, numbers or letters),
  left-handed layout (tools on the right), reset of the traced numbers and letters (their stickers go too), and downloaded themes on their own subpage.
- Pixel game (home card): 10 x 10 squares, each shape belongs to one colour (circle, star, square, heart).
  Tap or swipe the matching squares; a wrong shape only wiggles. A quick swipe leaves no holes; the squares are UIKit
  layers (`PixelGrid.swift`), so an old iPad keeps up with the finger. 12 original pictures, progress kept.
  Shaded group: 8 animals with 5, 8 or 12 colours (12 shapes), grids up to 18 wide that follow the outline.
  Detailed group (sparkles icon, `PixelArtDetailed.swift`): 6 larger 12-colour shaped pictures (22 to 26 wide):
  3 character faces (princess, unicorn, mermaid), 2 patterned creatures (peacock, tropical fish), and a rainbow castle.
  Two fingers zoom (up to 4x; zoomed, the grid fills the whole space between the side buttons) and move it; one finger colours; a blue button resets the zoom.
  The list shows each picture faded in its colours, so the child sees what it becomes.
- Part game (fifth game icon, simple sheets only: 2+ parts, at most 16 closed areas): the app splits the
  sheet into its closed areas, zooms to one part at a time (highest big part first, then its neighbours),
  and each part gets its own dots 1..n; the joined line follows the outline, so it curves.

- Letter hunt (home card "Betűvadászat", 2026-12-15, redrawn 2026-12-22, `Screens/LetterHuntView.swift`, picture: `tools/draw_letter_hunt.py`):
  one calm garden (tree, house, cloud, pond, bush), in its own arrangement for a lying and a standing iPad. 14 letters hide on 18 places, each in the
  colour of its place, some partly behind the curtain, the door or the bush. The cat in the corner shows the asked letter in a bubble; the
  voice asks "Keresd meg az A betűt!" (the speaker button or a tap on the bubble asks again). The asked letter hides 5 times. A right tap: the letter becomes a cookie, flies to the cat
  and is eaten, and a small cookie in the bubble fills. A wrong tap only wiggles with a soft sound; taps never name the letter (Balázs, 2026-12-22). All 5 eaten: mascot party, praise,
  next letter (random order, every single-sign letter incl. accented, or the parent's letter set, which then hides more than once; no accented twin of the asked letter hides). Stuck for 10 s: one asked letter hops. No score, no timer, no penalty.
- Jigsaw "Kirakó" (home card, 2026-12-22, `Screens/PuzzleView.swift`, `Model/PuzzleArt.swift`): the child picks a picture: the dice (a surprise) or
  one of the 15 best per group (`Model/PuzzlePicks.swift`), in three groups: easy, medium, hard (level button; from one big
  subject to many small things). All are own scenes with a full background (`scene_*`, made with FLUX and Nano Banana, prompts in `tools/scene_pictures.txt`); the last theme
  sheets went out on 2026-12-29 (Balázs: old and poor).
  The pieces have knobs and lie beside a pale copy of the picture. The button with the small picture hides the pale copy and shows it again at any time (only the
  cut lines stay; remembered). Near its place a piece snaps in with the same wooden click as in the grown-ups' jigsaw (Balázs, 2026-12-29). On a wrong place of the board it makes a deeper double knock and lies there for a moment with an orange line around it, then it glides back; beside the board it glides back at once. 9, 12, 16, 20 or 24 pieces (level
  button, remembered). All in: party, then again or next. Stuck for 12 s: one piece hops. No score, no timer.
- Jigsaw for grown-ups (2026-12-22, `Screens/JigsawView.swift`, `Screens/JigsawBoard.swift`, `Model/JigsawGame.swift`): the small white button with many tiny
  squares in the "Kirakó" list, behind the parents' sum. 48, 108 or 192 pieces (remembered); 15 pictures of its own (photo, painting, illustration; made with
  FLUX, prompts in `tools/jigsaw_pictures.txt`; Balázs, 2026-12-23; kids' colouring sheets removed 2026-12-28). Started puzzles come first with a percentage badge. The board is empty and gives no hint; the tray scrolls. A piece leaves the tray when pulled towards the board
  (or after a short hold), floats above the finger, and lies where it is put down. Near its place an edge or corner piece snaps in alone (from further away than an inner one, and also when the finger is already over the tray), an inner piece only beside a neighbour that is
  already in its place (Balázs, 2026-12-23). The small finished picture in the corner opens large. Buttons: only edge pieces, the tray as a grid over the whole screen
  (it steps aside while a piece is dragged), zoom out (two fingers zoom up to 4x). Every move is saved: a started puzzle comes first in the list with its percent. No voice.
- Memory cards "Memória" (home card, 2026-12-22, `Screens/MemoryView.swift`): turn two cards, find the same picture (random sheets in their real colours,
  from different themes when possible). A pair stays up; two different cards turn back after 1.4 s, or at once at the next tap. 8, 12, 16 or 20 cards (level
  button, remembered; Balázs, 2026-12-29). The picture's paper colour fills the whole open card; a found pair gets a green edge. All found: party, then new cards. Idle for 10 s: a card hops (the pair of the open one). No score, no timer.
- Maze "Labirintus" (home card, 2026-12-22, `Screens/MazeView.swift`, `Model/Maze.swift`): lead the cat to the winter princess with a finger. The cat follows,
  never through a wall; a trail shows the way and is taken up when going back. The step notes go up and down again, so a long way does not stay high. A new random maze every time (one way only), four sizes: 7x5, 9x6, 11x8, 13x9 (level
  button, remembered; Balázs, 2026-12-29). Each maze takes another world (`Screens/MazeScenery.swift`): garden hedges with flowers, corals, snowy walls, candy canes, star posts
  in space; small pictures stand in the dead ends. There: party, then a new maze. Idle for 10 s: stars on the next three cells. No score, no timer.
- Colour mixing "Színkeverő" (home card, 2026-12-22, `Screens/ColourMixView.swift`, pictures: `tools/draw_colour_mix.py`): a painting lost its colours. The cat's
  bubble shows the colour it needs and that part glows faintly. The child taps two of five paints (red, yellow, blue, white, black; real paint, not RGB: any two give
  a true colour, ten in all); they pour into the bowl, swirl, and the voice says the new colour's name once. A colour the painting still needs flows to its place; any other
  one shows itself and the bowl empties. Three levels (level button, remembered; Balázs, 2026-12-29): two paints; three different paints (brown, peach,
  mint...); two doses of one paint and one of another (shades: pale and deep pink...). Any three doses give a named colour (30). Drops on the bowl show how many doses are in. Five colours: party, then the next of three paintings (farm, sea, garden). Stuck for 10 s: a right paint hops. No score, no timer.
- Pattern game "Mi jön ezután?" (home card, 2026-12-22, `Screens/WhatNextView.swift`): the mascots hang a string of nine lanterns, the last three places are empty.
  A tap on the lantern in the crate that comes next sends it to its place; a wrong one only wiggles. String full: it gets dark, the lanterns light up, party, then a
  new pattern. Three levels (level button, remembered): red-blue, red-red-blue, three different shapes; colours and shapes change every round.
  Idle for 10 s: the right lantern hops. The voice speaks only at the start and at the end. No score, no timer.
- Balloon game "Lufipukkasztó" (home card, 2026-12-22, `Screens/BalloonGameView.swift`): twelve chicks fly on balloons and the hen wants them home. She asks for one
  letter ("Pukkaszd ki az ef betűs lufikat!"; a tap on her bubble says it again). The first touch on an asked balloon pops it and its chick flutters down to her. 3 balloons, then the
  next letter, 3 letters in a game; the colours of the balloons say nothing about the letter (Balázs, 2026-12-22: letters instead of colours). Three of the twelve balloons carry signs she never asks for (Balázs, 2026-12-29: harder); they pop by themselves at the end. The balloons fly up and sway; one that leaves at the top comes up again from behind the hill. A wrong balloon only wobbles, without a
  sound. AB / 12 switch: digits on purple balloons instead of letters (remembered). Level button: speed, bunny, car or rocket (the old fast is now the slowest and the default, then 1.6 and 2.4 times that; remembered). All home: party, then new balloons. No right tap for 10 s: the asked balloons swell. No score, no timer.
- Sticker scene "Matricás jelenet" (home card, 2026-12-23, `Screens/StickerScene*.swift`, `Screens/StickerBoard.swift`, `Model/FigureCut.swift`, pictures:
  `tools/draw_sticker_scene.py`): three empty backgrounds (forest, sea, room; small picture buttons), each keeps its own figures. The tray holds her finished
  drawings, cut out by the app: the paper, the ground lines and far small things (sun, clouds) go, a white rim comes. She pulls a figure up or taps it, moves it
  with one finger, scales it with two (they may land just beside it). The figure touched last has three buttons: smaller, mirror, bigger. Back in the tray it is gone from the scene. Green "done":
  the figures dance, party, and the scene is saved in Kész rajzok (the same scene only once). The two mascots, a tree, a house and a flower are always first in the tray, her drawings come after them. The bin button (top right, only when there is a figure) empties the background on the screen after the usual question; the other two stay. At most 20 figures on a background.
- Aquarium "Akvárium" (home card, 2026-12-23, `Screens/Aquarium*.swift`, `Model/FigureCut.swift`, pictures: `tools/draw_aquarium.py`): the ten sea animals of the
  built-in Víz theme swim in the child's own colours, cut out by the app. A newly finished one drops into the water by itself, and all are still there the next day. A finger held in the
  water calls the swimmers; the food jar drops flakes and they eat; a tap on an animal makes it turn or jump. The fish button opens a tray (with no drawing yet: the white sheets at once): the brush offers the ten white sheets (then the
  drawing screen in "Vonalon belül", only the animal takes paint, not the background; and the green "done" goes back to the water at once, without the letter card and the party), and a tap on a drawing lets it in or out (a grey shadow: it is in the water). At most 12 in the water, then the oldest leaves;
  its drawing stays. One of her own animals can be dragged; dropped on the red bin (under the back button) it leaves the water and the tray, and its drawing stays in Kész rajzok. While none of her own is in the water, three white ones swim (the tank is never empty), and a tap on one opens its sheet. No score, no timer.
- Picture stories "Mese" (home card, 2026-12-23, `Screens/StoryShelfView.swift` (the shelf), `Screens/StoryView.swift` (a book), `Model/Story.swift`; art and texts:
  `tools/draw_story.py`, `tools/story_tales.py` and `tools/story_door.py` write `Stories/story-<id>.json`): nine books with the two mascots: the little star, the cold snowman, the wet little rabbit,
  the dragon's birthday, the little engine, the little caterpillar, the egg (the baby dinosaur and its mother wear its colours), the chameleon (it takes the colours
  of the leaf, the flower and the rock). The shelf shows only covers; a cover has the child's own latest colours, also after the book starts again (a part
  not coloured yet has the colour of the book). In the ninth, the coloured door,
  the colour of the door leaf decides which of six worlds opens behind it (pages 3, 5 and 6; `doors` in the file, `Story.page`). A book has six or seven pages the child turns; the voice reads each one, no text on the
  screen. On two or three pages the child colours by tapping (ten paints): 11 to 22 zones on a page, and one tap colours one zone (Balázs, 2026-12-24; `check_story` in the picture gate blocks a page where one tap would colour two zones or a zone is too small for a finger). Those things stay in the child's colours on every later page (the butterfly gets the caterpillar's). A part may
  stay white, the next page is always open. A tap on a figure makes it hop. The place and the colours are remembered for each book; after the last page it starts again, white.
  No score, no timer. A page that tells has 4 to 6 sentences with dialogue and sound words, read by the Női or Férfi storyteller voice
  (2026-12-28; A kis csillag in PR #242, the other eight after it). `tools/story_dress.py` gives those eight a pale backdrop behind
  each picture to colour and a little more sky (haze, birds, night stars) and flowers on the pages that tell.
- Books that read themselves aloud (2026-12-24, `Screens/AudioBookView.swift`, `Model/AudioBook.swift`): the family's own private stories, on their own home tab "Mesék" (Balázs, 2026-12-24), a card
  each with a small speaker. A storyteller's recording plays and the pages turn with it; a tap on the page or the button stops and starts it, two arrows turn a page. The iPad stays awake while it plays and the music
  is off. The app downloads them from the private themes repo with the themes (`books.json`, `books/<id>/`); `tools/publish_book.py` writes them there. Songs are books too (2026-12-26, tidy-up and toothbrushing: a sung recording and two pictures, id `zene-...`, after the stories). Without a downloaded book the tab is not there.
  Books with a `series` in `books.json` lie in a folder of that name (2026-12-29, Balázs; `Screens/AudioBookShelf.swift`, a card with a fanned pile of covers); the songs stay on the tab itself.
- Living scribble "Firkalény" (home card, 2026-12-23, `Screens/ScribblePet*.swift`, `Model/ScribblePet.swift`): the child scribbles on a white paper with 8 colours; closed holes get a light tint.
  From the tray it pulls (or taps) eyes, a mouth, boots or bird legs, arms and horns onto the scribble; they hold on to it, also on a thin open line, and can be moved or pulled off again. Undo and bin.
  Green "done": missing eyes, smile and boots come by themselves, the scribble opens its eyes, hops to a meadow and walks about. A tap makes it jump and giggle, with hearts. A creature can be dragged to another place, or onto the bin of the meadow, which takes it away. A tap on the bin asks first (like "clear all"), then takes every creature and brings a new paper. The pencil button brings a new paper.
  The last five creatures and a half-done paper stay on the iPad. The voice speaks only at the start and when one wakes. No score, no timer.
- Drawn railway "Rajzvasút" (home card, 2026-12-23, `Screens/RailwayView.swift`, `Screens/RailwayBoard.swift`, `Model/Railway.swift`, `Model/RailJoin.swift`): the child draws a line in one of eight
  colours; it becomes a track, and a train goes along it. A shaky line is made soft and no bend is tighter than the train can take, so it never jumps. A line that ends near its start
  becomes a ring; on a track with ends the train goes back and forth. A line from the end of a track makes it longer. A line or ring that touches a track of its own colour is joined to it, and one train goes over all of it (at a branch it takes another way each time). At most four tracks, then the oldest goes. Eight things
  (animals, tree, flower, house) are pulled out of the tray: a train that passes near one stops, toots, the thing hops and hearts fly. An animal then gets on: the train gets a wagon for it at its end (at most six, fewer on a short track); the tree, flower and house stay. An animal is dragged out of its wagon again. Until the child has moved a thing herself, a bunny comes out of the tray by itself to the first track and shows this. A thing can be moved, or put back into the tray. A tap
  on a train toots. Undo and bin (undo brings all back). No goal, no score, no voice. The tracks and things stay on the iPad for the next time; the bin gives an empty field. On a turned iPad a thing stays beside its track.
- Dress-up "Öltöztető" (home card, 2026-12-28, `Screens/DressUpView.swift`, `Model/DressPicture.swift`, `Model/DressClothes.swift`, pictures: `tools/dress_up.py`): the princess stands in
  her room, her clothes lie in a tray; eleven picture buttons above it choose the part (dresses and coats, jumpers, trousers and 5 shorts, 6 skirts, socks and shoes, hair, hats, glasses, jewellery, wings and capes, bags, things for her hand; Balázs, 2026-12-30; skirts and shorts added 2026-12-31). Only a drag onto her puts a garment on (a tap makes it hop; Balázs, 2026-12-30), another one of the same kind takes its
  place, a tap or dragging a garment off her takes it off. Trousers, a top, socks (with shoes over them; not with ballet shoes or sandals), a hairband, a hat, glasses, a necklace, bracelets, wings or a cape, a bag and one thing in the other hand go together; a coat goes over a dress or trousers. Three buttons (sun, rain, snow) change the whole background; a second tap on the same one brings the room back. The green tick sends her out as she is, with
  praise, and keeps the picture in Kész rajzok; then she stands in the background (at most four, then the oldest goes) and the next of four girls, with a hairstyle, hair colour or skin of her own, waits to be dressed
  (Balázs, 2026-12-30). Seven hairstyles and seven hair colours lie in the hair part; a second tap brings her own hair back. A finger moves the girls in the background, and the bin on the right takes one away (her picture stays in Kész rajzok). The round arrow undresses her; when she wears nothing it sends the girls in the background away. No wrong outfit, no score, no timer. An unfinished outfit, the girls
  and the weather stay on the iPad for the next time. A new garment: one Nano Banana edit of the same girl, one line in the tool (Balázs: only girls, not the cat).
- Sound quiz "Hangfelismerő" (home card, 2026-12-31, #237, `Screens/SoundQuizView.swift`): 30 animals, vehicles and instruments (24 `quiz_*` sounds from the ElevenLabs pack + 6 existing sounds; offline fallback speaks the Hungarian name). A sound plays, the child taps the matching picture from 3 or 4 big cards (level button in the top left). A wrong tap only wiggles gently; no score, no timer, no penalty. After 3 rounds a celebration plays. In Kész rajzok (`GalleryView.swift`), tapping a finished colouring sheet plays its matching animal, vehicle or instrument sound when downloaded.
- Favourites: every sheet card has a heart in its top right corner. A tap fills or empties it. The hearted sheets of a
  folder also show in a row above the grid (a heart there empties it). Kept on the iPad (Model/Favourites.swift, Screens/SheetGridView.swift).
- Fill barrier: a sheet may have a barrier picture (theme.json "barrier", same size as the sheet). Its black lines stop
  the fill like drawn lines, but the child never sees them (closes open outlines). Sheets without one work as before.
- Hair in one tap: on character sheets, touching areas that the sheet's colour map gives the same colour (locks of
  hair, braid pieces) join into one area when each is under 3% of the sheet (`RegionMap.joinSameColour`). Lines stay drawn.
- Hidden pictures (Balázs, 2026-12-29): mosaics are only in Számos színező, in the folder "Rejtett képek" (built-in theme
  `hazi-rejtett-mozaik`, theme.json `"only": "numbers"`, `ThemeLibrary.hiddenPictures`; no other menu or game sees it).
  12 Háziállatok sheets, 68 to 92 areas, 3 to 6 colours. All lines have one width and the lines do not show the figure; every area
  has a digit, also the sky and the grass; no grey veil and no coloured rings, because they would show it too. When 5 or fewer
  areas of the picked number are left, the other digits fade to help her. After the last area the coloured drawing appears
  with its eyes and details (theme.json `reveal`, `CanvasView.showHiddenPicture`). Made by `tools/hidden_mosaic.py`; the
  picture gate checks the even lines and that every area has a colour (`check_hidden`).
- The old "Mozaik" theme (`hazi-mozaik`, tools/mosaic.py) is in no menu any more (`"only": "saved"`); it stays in the app so her saved drawings open.

## Themes
- About 20 sheets per theme. First: Elsa, Cars, Bluey, Paw Patrol, Winnie the Pooh, Mickey & Minnie,
  Disney Princesses, Toy Story, Lion King.
- Four themes of original line art are built in, Háziállatok (20 sheets), Vadállatok (17), Tenger (15) and Járművek (22), made with FLUX (`tools/gen_sheets.py --backend cloudflare`, 2026-12-14); they replace the old starter sheets (works offline on first open). Their colour maps use the cartoon palette of the colour panel (no muddy greys or beiges; `SNAP` in tools/sheet_colours.py, 2026-12-16). Built in since 2026-12-16 too: Gyümölcs és zöldség, Otthon, Kert (ids gyumi, otthon, kert; FLUX on the PC). Mese (id mese) is still planned; never the retired ids below. Character sheets: the
  user downloads them into inbox/<theme>/, tools/make_theme.py cleans them. Themes live in a private repo; the app downloads new
  themes itself on Wi-Fi.
- Sharp lines (2026-12-16): a sheet may carry a vector copy (`"vector": "<id>.pdf"` in theme.json). The app draws it tile by tile (`VectorLineLayer`), so lines stay sharp at any zoom; the PNG still gives the fill areas. `tools/vectorize.py` makes both and fills specks too small to colour. Built-in sheets (not the mosaic ones) have it.
- Colour maps: tools/colour_map.py finds the same areas as the app on each sheet (`areas`, a numbered picture)
  and writes each sheet's real character colours into theme.json (`apply`, from tools/colour-maps/<theme>.json).
  Done for Jégvarázs, Hercegnők and Bluey. The old hand-drawn simple themes (Állatok, Tenger, Járművek, Mesevilág) are retired (2026-12-14, Balázs: only the AI-made sheets stay): the app deletes their downloaded folders at start and never fetches those ids again (`ThemeLibrary.retiredIDs`); they were drawn in
  tools/draw_themes.py (closed shapes filled white, so overlaps hide lines); tools/colour_simple.py gives each shape
  a real colour and writes the sheets and colour maps in one go. The app uses them for colour by number.
- Sheet quality tool: `tools/sheet_quality.py check|fix --theme <theme folder> --out <folder>` checks every sheet of a
  theme with fixed rules (no AI, no tokens) and writes `report.md`, `report.json` and `contact.png`. It finds and
  removes logos, captions and specks, fills tiny holes, closes small line gaps (fill leaks), bridges line ends up to about 28 px from the next line (rule based, only adds ink; needs scikit-image) and thickens 1 to 2 px strokes away from eyes and nose, closes lines that run off the cut edge of a cropped sheet with a straight line in the sheet's barrier file (a skirt or hand open to the paper; `edges` runs only this step on a clean theme, for downloaded sheets, not drawn ones), refits canvas and margin,
  evens out line width, and flags missing colour maps, too many areas, file and thumbnail problems. `fix --titles` also
  removes big title lettering. Self-test: `tools/test_sheet_quality.py`. Run it on every new sheet before publishing.
  Since 2026-12-14 it keeps detail: only pinholes under 25 px are filled (eyes and shine stay), a thin line is thickened by one step at most,
  a solid black bar (footer strip) is removed, and a figure under 60% of the page is enlarged (at most 2.5x).
- Picture gate (Balázs, 2026-12-23): no new or changed picture (sheet, theme, icon, app asset, story, puzzle) gets in before `tools/picture_gate.py` passes it. Scripts check colours, gaps, areas, the vector PDF, line width, black or empty sheets, position and near-duplicates; then a second model counts the body parts on a card and looks for mistakes, and its answers are stored with the hash of the files (`tools/gate/looks/`, private themes in their own repo). The app refuses a downloaded theme whose files do not match the `gate` stamp in index.json and keeps the old one (`gateStamp` in ThemeSync.swift). `gate.yml` checks every pull request; `build.yml` and `release.yml` stop a release. Pictures from before the gate are stored as "baseline, not passed". Since 2026-12-24 every sheet (149 built in, 166 private) has a recorded look; `tools/gate/accepted.json` lists the small flaws left on purpose, with the reason. Steps: `.claude/skills/picture-gate/SKILL.md`. Self-test: `tools/test_picture_gate.py`.
- Repair one drawing mistake on a finished sheet (a second tail, a stray line, a missing arm): `tools/sheet_patch.py <theme folder> <patches.json>` erases and draws lines in the sheet's vector file and renders the picture from it. The rest of the sheet, its id and its colours stay, so finished drawings still open. All 315 sheets were looked at one by one for such mistakes on 2026-12-23. Theme patches stay out of git.
- Declutter tool: `tools/sheet_declutter.py --theme <folder> --out <folder>` removes everything that is not the figure (title lettering, logos, flourishes, arrows, floating lines, bottom caption), keeps companions like Meeko; `<out>/removed.png` shows kept ink black and removed ink red. Sheets the rule cannot split get a box in `MANUAL`. Run it, look at the picture, then `tools/sheet_floodcheck.py`.
- One command for a whole theme: `tools/sheet_standard.py --theme <folder> --out <folder> [--src <originals folder>]` runs
  `sheet_quality.py fix`, then `tools/sheet_colours.py` (every area gets a colour: unnamed areas take the nearest named colour; a sheet with
  no colour map gets one from its subject word, e.g. `hazi-01-kutya`, table SUBJECTS), then a final check. Writes before/ and after/ reports,
  `colours.png` (every sheet painted with its map) and the finished theme in fixed/. With `--src` it also runs `tools/sheet_compare.py`:
  each sheet against its original PDF, flags lost detail, thicker lines and solid blobs. Nothing is published by these tools.
  Eyes never get a colour (rule from Balázs, 2026-12-15): `sheet_colours.py` finds the eye areas (a pair of areas with a solid pupil) and paints them white; the pupil stays black ink.
  Flood-fill gate: `tools/sheet_floodcheck.py <theme folder> [--out <folder>]` fills every sheet as the app does, thickens every line a little and flags LEAK when the paper then loses a piece of 1.5% of the sheet or more (one tap on the paper would paint the face or the dress through a narrow gap; fails), and CHECK for smaller pieces or an inner area joined through a gap (a person looks at the red picture). The picture gate runs it on every changed sheet; a LEAK sheet does not get in. `--self-test` checks it on made-up sheets; the tools CI runs it on every pull request that changes tools/.
  `tools/sheet_mapcheck.py` paints a theme with its published map the way the app does and flags colour points on the paper, big unnamed paper pockets and coloured eyes. `sheet_colours.py` paints big paper pockets white.
  `tools/sheet_characters.py` + `tools/colour-maps/characters.json` check that each sheet's colour map matches its characters (e.g. Bingo orange, Bluey blue) and that the face is not coloured like hair; the result is `characters.md`.
- Gemini sheet generator: `tools/gen_sheets.py --id <id> --name <name> --prompts <file> --work <folder>` makes kid-style line art
  from one idea per line (key in env `GEMINI_API_KEY`, never in git), builds a theme and runs the sheet quality tool; a
  sheet that needs a look is generated again (3 tries). No colour map yet and nothing is published (issue #44).
  Two FLUX prompt templates (2026-12-16): `simple` (plain subjects, solid black eyes, a simple background that changes by sheet number: sun, clouds, hills, trees, flowers, moon) and `character` (white eye with black pupil, no background); pick with `--mode` or a `| character` tag on a prompt line.
  `--backend cloudflare` uses the free Workers AI model FLUX schnell (env `CLOUDFLARE_ACCOUNT_ID` plus a token as network
  secret or `CLOUDFLARE_API_TOKEN`). Tested 2026-12-14: cat, elephant, fish, house are usable; butterflies come out busy.
  `--backend local` runs FLUX schnell on Balázs's PC (stable-diffusion.cpp, Vulkan, below-normal priority; `--sd-dir`, `--size`, `--threads`): free, no daily limit, about 47 s per 768 px sheet on the RX 9070 XT (2026-12-15). Needs the files in `<sd dir>/bin` and `<sd dir>/models`; the program is for the PC only.

## Odd cases
- The iPad does not sleep or lock by itself while the app is on the screen, on every screen (Balázs, 2026-12-30; `keepAwake` in `ColouringApp.swift`).
  The side button still locks it, and outside the app the iPad's own Auto-Lock works.
- Download fails: keep current themes, retry next open, no message to the child.
- Theme removed online: stays on the iPad until the parent deletes it.
- Every picture autosaves: 1.5 s after the last stroke, at most 10 s after the first unsaved one, and when the app leaves the
  screen (the save may finish in the background). Opened again during a save, it opens with the last strokes.
- A second finger, a resting hand or a system gesture stops a stroke but leaves it on the sheet; only the short start of a
  pinch is taken back.
- Two fingers on two cards, or a quick double tap on Back: only the first one counts (0.4 s).
- The `testScreens...` tests show every screen lying and standing on the size of the child's iPad, and fail
  when a button is cut off at the edge of the screen. By hand: Screen tests > Run workflow, with `device`.

## Build order
1. Pipeline test: cloud build + AltStore install of a test canvas app. Done.
2. Free colouring, all tools, sparkle, colours, undo, eraser, autosave, gallery, starter theme. ← current
3. Tap fill and assisted colouring.
4. Dot connect.
5. Theme download, the other 8 themes, sounds, save to Photos, parent lock.

- Colour panel: 24 big swatches (76 px cells) and, under them, a gradient square (hue left to right, white at the top, black at the bottom) for any colour. The Szín button is pinned to the bottom-left corner of the landscape tool column; the tools stay at the top.
- Home button (house icon): on every screen two or more levels deep it sits left of the Back button (top right) and jumps straight to the main menu. The drawing screen has it in the function column under Back. Not on the main menu.
- Layout 2026-12-15: drawing screen has 14 px margins and a tighter tool column (more canvas in all modes). (The main menu of that day is replaced by the tabs, 2026-12-22.) Kaparós picture is centred in a cartoon frame with the buttons floating top-right. The roller covers glitter under it. Colour names are not spoken.
