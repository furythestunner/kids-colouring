# Handoff (2026-12-22 10:00 CET)

Read by /session-start. Open work: the GitHub issues. Decisions and rulings: `questions.md`. Rewritten at each /handoff.
This version covers the night thread "Propose 10 games and build 3". The sheets, menu design and mascot style threads
report in the project chat.

## Next (Claude's own work, nothing for the user; in order)
1. [kids-colouring] #160 "Screen tests fail on main": opened for commit f5169425, later runs were green. Look at the
   next nightly full tour, then propose to close it.
2. [kids-colouring] After Balázs's test: how fast the pictures get their colours in Kirakó and Memória on the iPad
   (6th gen). In the test simulator it takes several seconds; not measured on the iPad.
3. Seven game ideas are not built: Árnyékkereső, Mi jön ezután?, Színkeverő, Buborékpukkasztó, Válogató, Mi tűnt el?,
   Öltöztető. They wait for Balázs's pick.

## Waiting for the user (the user's steps)
- 🟡 Update and test 0.8.1 (445) (added 2026-12-22, about 10 min): on the iPad, AltStore > My Apps > Update next to
  Színező. Then, at the end of Feladatok: Kirakó (one, two, three stars on top open the easy, medium, hard pictures; drag pieces, 4 to 12 pieces), Memória (a wrong
  pair turns back, a right pair stays), Labirintus (lead the cat; it never crosses a wall; the notes go up and down again; the voice does not say "Nagyon szép!" at the end). Then draw with the other
  hand resting on the buttons at the side: the line does not stop.

## Unfinished
None from this thread. PR 162 (bug fixes), 163 (Kirakó), 165 (Memória), 166 (Labirintus),
168 (Kirakó list in colour), 171 (Kirakó: 5 best per theme, 3 groups) and 172 (maze notes, praise) are merged; 171 is in
0.8.1 (441), 172 in build 445.
Known and left as is: if a theme sync ends while the folder list of the part game is open, a folder may show as busy
until the screen is opened again (PR 162).
