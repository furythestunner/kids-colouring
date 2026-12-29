# Moving mascots

Makes `mascot_{cat,princess}_{dance,jump,turn}` in `Assets.xcassets` (played by `Screens/MascotDancer.swift`).

1. Nano Banana redraws a grey 4 x 2 sheet of posed figures in the style of the original mascot (8 drawings per move).
2. `python cut.py sheet.png cells girl_dance`: cuts the 8 figures out (once per sheet).
3. `python holes.py cells`: the small gaps by the braids and whiskers, listed by hand.
4. `python prep.py cells in`: same height, feet on one line.
5. `python mids.py 0` (to 3, in parallel): computed pictures between two drawings (RIFE): 7 in the dance, 3 in the jump, 1 in the turn. Reads `in/`, writes `mid/`.
   Needs PyTorch and, in a folder `rv/`, the files `IFNet_HDv3.py`, `refine.py`, `warplayer.py` and `flownet.pkl` from the PyPI package
   `vsrife` 2.0.0, with an empty `__init__.py`. A pair in `SKIP` moves too far and just changes; the app does not play those. The turn has 16 drawings: with 8 the computed ones ghost.
   The drawings in between (22.5, 67.5 ... degrees) were made from `guides/*_turn_between.jpg`; `turns.py` cuts them and puts the 16 in order.
6. `python atlas.py in mid ../../Colouring/Assets.xcassets`: the sheets.

The brush toss (`mascot_*_toss`, `mascot_*_brush`): `toss.py` cuts its 8 poses and the two brushes, then `mids.py 0 toss` (to 3) and `atlas.py`.
The paw positions that `toss.py` prints are in `LooseBrush` in the app.

A new move: a new sheet, then a new case in `MascotMove`. Then the picture gate.
