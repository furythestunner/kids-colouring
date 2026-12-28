#!/usr/bin/env python3
"""Draws the picture stories (Mese): writes Colouring/Stories/story-<id>.json, which StoryView.swift shows.

Usage: python3 tools/draw_story.py [preview folder]
With a folder it also writes one SVG per page, in the colours of the book cover, to look at in a browser. The first story
(A kis csillag) is here, the others are in story_tales.py and story_door.py (their extra scenery: story_dress.py). A new story also goes into `Story.ids` in Model/Story.swift.

A story has an id, a title (only read aloud), the page that is its cover on the shelf (0 is the first one), the colours of
that cover, and its pages.
A page is 1024 x 768. It has the text the voice reads, a background colour, the areas the child colours (none on a story
page) and layers. A layer stands still, or floats ("bob", "slow"); a layer with "tap" hops when touched. Its items:
  d      a path, only M L C Z with absolute numbers, already in page coordinates
  fill   a colour, or none; area: the id of a part that shows the child's colour (white until then)
  kin    true: the thing only wears the colour of its area (the chameleon on the flower); when that is white, another zone of its kind gives it
  within a second path: only what is inside it shows (a stripe on a balloon) and takes a tap
  line   the width of the outline; ink: its colour; dash, alpha: optional
  when   "sad" or "happy": the face of the star before and after all of its page's areas are coloured
  image  a picture of the asset catalogue in rect [x, y, w, h], optionally flipped and clipped
  glow   a soft light: [x, y, radius]
An area has the same id on every page, so its colour comes back on the later pages. One tap colours one zone: on a page to
colour every zone the eye sees between the lines has an id of its own (picture_gate.py checks it). An id is a letter and a number,
and a further letter for the 2nd, 3rd ... zone of the same kind: h2, h2b, h2c. The colours of a cover name only the kinds.
A story may have "doors": the colour of one area decides which version of some pages comes.
  area   the id of that part; rule: a colour -> the name of a world; pages: world -> number of the page (0 is the first) -> page
  With another colour, or white, the page in "pages" comes.
"""
import json
import math
import os
import re
import sys

INK, WHITE = '4A2F3A', 'FFFFFF'
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '../Colouring/Stories')
NUMBER = re.compile(r'[MLHVCSQTZmlhvcsqtz]|-?(?:\d+\.?\d*|\.\d+)')


def flat(d):
    """The path as absolute M, L, C and Z steps: [(letter, [(x, y), ...]), ...]."""
    tok = NUMBER.findall(d)
    out, i, cmd = [], 0, ''
    x = y = sx = sy = 0.0
    ctrl, last = None, ''
    while i < len(tok):
        if tok[i].isalpha():
            cmd = tok[i]
            i += 1
        up, rel = cmd.upper(), cmd.islower()
        if up == 'Z':
            out.append(('Z', []))
            x, y, last = sx, sy, 'Z'
            continue
        n = {'M': 2, 'L': 2, 'H': 1, 'V': 1, 'C': 6, 'S': 4, 'Q': 4, 'T': 2}[up]
        v = [float(t) for t in tok[i:i + n]]
        assert len(v) == n, d
        i += n
        ox, oy = (x, y) if rel else (0, 0)
        if up == 'H':
            pts = [(v[0] + ox, y)]
        elif up == 'V':
            pts = [(x, v[0] + oy)]
        else:
            pts = [(v[k] + ox, v[k + 1] + oy) for k in range(0, n, 2)]
        if up in 'ST':
            ok = last in ('CS' if up == 'S' else 'QT')
            pts.insert(0, (2 * x - ctrl[0], 2 * y - ctrl[1]) if ok else (x, y))
        end = pts[-1]
        if up == 'M':
            out.append(('M', pts))
            sx, sy = end
            cmd = 'l' if rel else 'L'
        elif up in 'LHV':
            out.append(('L', pts))
        elif up in 'CS':
            ctrl = pts[1]
            out.append(('C', pts))
        else:
            ctrl = q = pts[0]
            out.append(('C', [(x + (q[0] - x) * 2 / 3, y + (q[1] - y) * 2 / 3),
                              (end[0] + (q[0] - end[0]) * 2 / 3, end[1] + (q[1] - end[1]) * 2 / 3), end]))
        x, y = end
        last = up
    return out


def item(d, fill=None, line=4.0, **more):
    it = {'d': flat(d), 'line': line, **more}
    if fill:
        it['fill'] = fill
    return it


def area(name, d, line=4.0):
    return [item(d, None, line, area=name)]


def nth(name, i):
    """The id of zone i of a kind: h2, h2b, h2c ..."""
    return name + (chr(ord('a') + i) if i else '')


def kind(name):
    return re.match(r'[a-z]\d+', name)[0]


def within(d, items):
    """Only what is inside d shows of the items."""
    return [{**it, 'within': flat(d)} for it in items]


def zones(name, d, cuts, line=5.0):
    """The shape d cut into zones: each cut is a path (it may be bigger than d) that takes its part of d; the rest is the first zone."""
    out = area(name, d, line)
    for i, cut in enumerate(cuts, 1):
        out += within(d, area(nth(name, i), cut, line))
    return out + stroke(d, line=line)


def repaint(items, to):
    """The areas get other ids: to maps an id, or its kind."""
    return [{**it, 'area': to.get(it['area']) or to[kind(it['area'])]} if 'area' in it else it for it in items]


def wears(items):
    """A friend in the colours of another thing. A zone of that thing may stay white: then another zone of its kind gives the colour."""
    return [{**it, 'kin': True} if 'area' in it else it for it in items]


def moved(it, f):
    """An item with every point of its paths put through f."""
    return {**it, **{key: [(cmd, [f(x, y) for x, y in pts]) for cmd, pts in it[key]] for key in ('d', 'within') if key in it}}


def shape(d, fill, line=4.0, **more):
    return [item(d, fill, line, **more)]


def stroke(d, ink=INK, line=4.0, **more):
    return [item(d, None, line, ink=ink, **more)]


def oval(x, y, rx, ry):
    a, b = rx * .5523, ry * .5523
    return (f'M{x - rx} {y}C{x - rx} {y - b} {x - a} {y - ry} {x} {y - ry}C{x + a} {y - ry} {x + rx} {y - b} {x + rx} {y}'
            f'C{x + rx} {y + b} {x + a} {y + ry} {x} {y + ry}C{x - a} {y + ry} {x - rx} {y + b} {x - rx} {y}Z')


def picture(name, x, y, size, flip=False, clip=None):
    it = {'image': name, 'rect': [x, y, size, size]}
    if flip:
        it['flip'] = True
    if clip:
        it['clip'] = clip
    return [it]


def at(x, y, k, items, turn=0):
    """Moves the items to (x, y), k times as big, turned by some degrees."""
    c, s = math.cos(math.radians(turn)) * k, math.sin(math.radians(turn)) * k
    out = []
    for it in items:
        it = dict(it)
        if 'd' in it:
            it = moved(it, lambda px, py: (x + c * px - s * py, y + s * px + c * py))
            it['line'] = it['line'] * k
        else:
            assert not turn
            for key in ('rect', 'clip'):
                if key in it:
                    a, b, w, h = it[key]
                    it[key] = [x + a * k, y + b * k, w * k, h * k]
            if 'glow' in it:
                a, b, r = it['glow']
                it['glow'] = [x + a * k, y + b * k, r * k]
        out.append(it)
    return out


def layer(*parts, move=None, tap=False):
    out = {'items': [dict(it) for p in parts for it in p]}
    if move:
        out['move'] = move
    if tap:
        out['tap'] = True
    return out


# --- The things in the story ---

def eye(x, y, r, **more):
    return (shape(oval(x, y, r, r), '322739', 0, **more) + shape(oval(x - r * .25, y - r * .32, r * .42, r * .42), WHITE, 0)
            + shape(oval(x + r * .35, y + r * .45, r * .17, r * .17), WHITE, 0, alpha=.7))


def cheek(x, y, r):
    return shape(oval(x, y, r, r * .68), 'F08A86', 0, alpha=.85)


ROUND = 74  # how far the inner corners of the star are from its middle


def ray(r, i):
    a = -math.pi / 2 + i * math.pi / 5
    return r * math.cos(a), r * math.sin(a)


def star(plain=False, face=None):
    """The little star: five tips and the face. plain: always white. face: sad, happy, or None for both, by its colours."""
    part = (lambda name, d: shape(d, WHITE, 6)) if plain else (lambda name, d: area(name, d, 6))
    p = lambda q: f'{q[0]:.2f} {q[1]:.2f}'
    out = []
    for i in range(5):
        a, tip, c, over = ray(ROUND, 2 * i - 1), ray(118, 2 * i), ray(ROUND, 2 * i + 1), ray(131, 2 * i)
        near = lambda q: (q[0] + (tip[0] - q[0]) * .72, q[1] + (tip[1] - q[1]) * .72)
        d = f'M{p(a)}L{p(near(a))}Q{p(over)} {p(near(c))}L{p(c)}Z'
        if plain:
            out += part('', d)
        else:
            u, v = ray(1, 2 * i)
            corner = lambda r, side: p((u * r - v * side, v * r + u * side))
            out += zones(f's{i + 1}', d, [f'M{corner(88, -90)}L{corner(88, 90)}L{corner(170, 90)}L{corner(170, -90)}Z'], 6)
    out += part('s6', 'M' + 'L'.join(p(ray(ROUND, i)) for i in (1, 3, 5, 7, 9)) + 'Z')
    out += eye(-21, -8, 11) + eye(21, -8, 11) + cheek(-36, 13, 9) + cheek(36, 13, 9)
    if face != 'happy':
        out += stroke('M-10 24Q0 14 10 24', line=5, **({} if face else {'when': 'sad'}))
    if face != 'sad':
        out += shape('M-12 14Q0 19 12 14Q9 33 0 33T-12 14Z', 'D9605F', 3.5, **({} if face else {'when': 'happy'}))
    return out


def balloon(crew=False, passenger=False):
    out = stroke('M-52 208L-112 345M52 208L112 345')
    if crew:
        clip = [-150, 170, 300, 190]
        out += picture('mascot_princess', -146, 212, 200, clip=clip) + picture('mascot_cat', -34, 214, 188, clip=clip)
    low, top = 'M-260 66Q0 130 260 66V260H-260Z', 'M-260 -128Q0 -182 260 -128V-260H-260Z'
    out += zones('b1', 'M-60 190C-90 130 -200 70 -200 -50C-200 -160 -110 -220 0 -220C-50 -220 -84 -140 -84 -50C-84 40 -48 110 -28 190Z', [low, top], 4)
    out += zones('b3', 'M60 190C90 130 200 70 200 -50C200 -160 110 -220 0 -220C50 -220 84 -140 84 -50C84 40 48 110 28 190Z', [low, top], 4)
    out += zones('b2', 'M-28 190C-48 110 -84 40 -84 -50C-84 -140 -50 -220 0 -220S84 -140 84 -50C84 40 48 110 28 190Z', [low, top], 4)
    out += area('b4', 'M0 12C-86 -44 -60 -106 -30 -104Q-8 -102 0 -78Q8 -102 30 -104C60 -106 86 -44 0 12Z')
    out += shape('M60 190C90 130 200 70 200 -50C200 -100 183 -140 155 -168C185 -60 150 60 20 190Z', INK, 0, alpha=.09)
    out += stroke('M-168 -70C-164 -120 -140 -156 -108 -178', WHITE, 12, alpha=.75)
    out += area('b6', 'M-68 180H68Q78 180 76 192L70 210Q68 218 58 218H-58Q-68 218 -70 210L-76 192Q-78 180 -68 180Z')
    out += zones('b5', 'M-122 350H122L106 432Q103 446 88 446H-88Q-103 446 -106 432Z', ['M-44 300H44V480H-44Z', 'M44 300H160V480H44Z'], 4)
    out += stroke('M-96 386h24M-84 416h24M-12 392h24M-24 420h20M8 420h20M70 386h24M60 416h24', line=3, alpha=.5)
    out += area('b7', 'M-124 332H124Q136 332 136 347T124 362H-124Q-136 362 -136 347T-124 332Z')
    return out + (at(8, 322, .36, star(plain=True, face='sad')) if passenger else [])


FLUKE = 'M238 -85C205 -92 180 -122 174 -160C208 -164 240 -148 256 -120C276 -146 308 -156 338 -146C332 -106 306 -78 276 -68Z'


TAIL = 'M176 -200Q104 40 176 200H400V-200Z'  # where the body becomes the tail


def fluke():
    return zones('w3', FLUKE, ['M256 -200H400V0H257Z'], 4)


def whale(spout=False, asleep=False):
    out = []
    if spout:
        out += zones('w5', 'M-70 -132C-66 -180 -78 -205 -100 -200C-118 -196 -116 -176 -130 -172C-156 -170 -160 -225 -115 -238C-90 -245 '
                          '-68 -235 -58 -218C-48 -235 -26 -245 0 -238C45 -225 40 -170 14 -172C2 -176 2 -196 -16 -200C-38 -205 -50 -180 -46 -132Z', ['M-57 -300H100V-100H-57Z'], 4)
    out += fluke()
    out += zones('w1', 'M-230 30C-235 -80 -140 -140 -30 -135C80 -130 140 -60 190 -50C215 -45 232 -62 238 -85L276 -68C270 10 200 120 40 130'
                      'C-120 140 -225 130 -230 30Z', [TAIL], 4)
    out += zones('w2', 'M-227 52C-150 52 -40 66 92 121C76 127 58 129 40 130C-110 139 -212 132 -227 52Z', ['M-150 0H-58Q-78 90 -62 200H-150Q-170 90 -150 0Z', 'M-58 0H200V200H-62Q-78 90 -58 0Z'], 4)
    for i, (x, y, a, b) in enumerate(((-52, -92, 26, 21), (22, -74, 30, 24), (92, -44, 24, 20))):
        out += area(nth('w6', i), oval(x, y, a, b))
    out += stroke('M-196 -30C-180 -76 -140 -102 -96 -110', WHITE, 11, alpha=.7)
    out += zones('w4', 'M-6 62C-8 112 22 158 72 164C88 124 78 82 48 56Z', ['M-40 128Q40 96 120 104V200H-40Z'], 4)
    out += stroke('M-168 -8Q-150 8 -132 -8', line=6) if asleep else eye(-150, -10, 21)
    return out + cheek(-112, 24, 19) + stroke('M-200 34Q-172 52 -146 34', line=5)


# --- The scenery. It goes on past the page on both sides, for iPads that are wider than 4 : 3. ---

def cloud(x, y, k, fill=WHITE):
    return at(x, y, k, shape('M-70 28C-104 28 -108 -14 -72 -16C-70 -52 -22 -62 -4 -36C18 -58 62 -42 58 -10C98 -12 98 28 66 28Z', fill, 3.5 / k))


def waves(y, fill, light=None):
    out = shape(f'M-394 {y}' + 'q32 -20 64 0t64 0' * 15 + 'V1100H-394Z', fill)
    if light:
        for x, dy in ((150, 70), (760, 60), (560, 120), (900, 140), (90, 150)):
            out += stroke(f'M{x} {y + dy}q18 -12 36 0t36 0', light, 5)
    return out


def grass(x, y):
    return stroke(f'M{x} {y}q-3 -14 -10 -18M{x + 7} {y}v-22M{x + 14} {y}q3 -14 10 -18', '6FB07A')


def flower(x, y, fill):
    out = []
    for i in range(5):
        a = math.radians(72 * i)
        out += shape(oval(x + 9 * math.sin(a), y - 9 * math.cos(a), 7, 7), fill, 2.5)
    return out + shape(oval(x, y, 5.5, 5.5), 'FBD562', 2.5)


def twinkle(x, y, k):
    d = 'M' + 'L'.join('{:.2f} {:.2f}'.format(*ray(55 if i % 2 else 120, i)) for i in range(10)) + 'Z'
    return at(x, y, k, shape(d, 'FFF3C4', 0))


FLOOR = shape(oval(530, 585, 330, 30), 'F2DDB6', 0)
NIGHT = ((120, 190), (230, 100), (350, 170), (455, 60), (935, 190), (960, 400), (560, 330), (70, 390), (330, 330))


def colouring(say, art, *mates):
    return {'say': say, 'sky': 'FFF4DC', 'areas': [it['area'] for it in art if 'area' in it],
            'layers': [layer(FLOOR)] + [layer(m, tap=True) for m in mates] + [layer(art)]}


def _band(y, h, fill, alpha=1.0):
    return shape(f'M-400 {y}H1424V{y + h}H-400Z', fill, 0, alpha=alpha)


def _soft_cloud(x, y, k, fill=WHITE, alpha=0.75):
    return at(x, y, k, shape('M-70 28C-104 28 -108 -14 -72 -16C-70 -52 -22 -62 -4 -36C18 -58 62 -42 58 -10C98 -12 98 28 66 28Z', fill, 0, alpha=alpha))


def _bird(x, y, k=1.0, ink='5C6C8A'):
    return at(x, y, k, stroke('M-22 6Q-11 -10 0 2Q11 -10 22 6', ink, 3.2))


def _cottage(x, y, k=1.0):
    out = []
    # chimney + gentle smoke puffs
    out += shape('M26 -64H44V-28H26Z', 'C98772', 3)
    out += shape(oval(40, -82, 9, 7), WHITE, 0, alpha=0.8) + shape(oval(54, -98, 12, 9), WHITE, 0, alpha=0.65)
    # walls & roof
    out += shape('M-52 -22H52V46H-52Z', 'FFF2D6', 3.5)
    out += shape('M-66 -18L0 -74L66 -18Z', 'E88B7D', 3.5)
    # arched door & warm glowing window
    out += shape('M-16 46V8C-16 -6 16 -6 16 8V46Z', 'B98660', 3)
    out += shape(oval(-30, 10, 10, 11), 'FFE694', 2.8) + stroke('M-40 10H-20M-30 -1V21', INK, 2)
    out += shape(oval(30, 10, 10, 11), 'FFE694', 2.8) + stroke('M20 10H40M30 -1V21', INK, 2)
    return at(x, y, k, out)


def _bush_tree(x, y, k=1.0, fill='9AD19A'):
    out = shape('M-11 -6H11V48H-11Z', 'B98660', 3)
    out += shape('M-44 -4C-56 -30 -34 -62 -6 -58C10 -72 44 -58 40 -26C56 -12 46 16 20 12C4 22 -30 20 -44 -4Z', fill, 3.5)
    out += shape(oval(-14, -34, 14, 10), 'B8E3B5', 0, alpha=0.7)
    return at(x, y, k, out)


def _tiny_butterfly(x, y, k, fill, turn=0):
    out = (shape('M0 0C-22 -22 -34 2 -14 10C-26 20 -10 30 0 12Z', fill, 2.2)
           + shape('M0 0C22 -22 34 2 14 10C26 20 10 30 0 12Z', fill, 2.2)
           + stroke('M0 -6V16', INK, 2.6))
    return at(x, y, k, out, turn)


def _lighthouse_island(x, y, k=1.0):
    out = []
    # sandy/green island mound
    out += shape('M-98 44Q-42 -8 10 -6Q62 -4 104 44Z', 'B7DDA8', 3.5)
    out += shape('M-78 44Q-24 14 36 16Q72 18 96 44Z', 'F5DFB0', 0)
    # striped lighthouse tower
    out += shape('M-22 14L-14 -88H14L22 14Z', WHITE, 3.5)
    out += within('M-22 14L-14 -88H14L22 14Z', shape('M-30 -64H30V-44H-30ZM-30 -24H30V-4H-30Z', 'EF7C78', 0))
    out += stroke('M-22 14L-14 -88H14L22 14Z', INK, 3.5)
    # lantern room & dome
    out += shape('M-18 -88H18V-108H-18Z', 'FFF0A6', 3)
    out += shape('M-22 -108Q0 -132 22 -108Z', 'EF7C78', 3)
    out += [{'glow': [0, -98, 42]}]
    return at(x, y, k, out)


def _sea_fish(x, y, k, fill, flip=False):
    m = -1 if flip else 1
    out = (shape(f'M{m * 26} 0C{m * 10} -18 {-m * 16} -16 {-m * 28} 0C{-m * 16} 16 {m * 10} 18 {m * 26} 0Z', fill, 2.5)
           + shape(f'M{-m * 24} 0L{-m * 42} -14V14Z', fill, 2.5)
           + shape(oval(m * 12, -3, 3.2, 3.2), '322739', 0))
    return at(x, y, k, out)


def _crescent(x, y, k=1.0):
    return ([{'glow': [x, y, 165 * k]}]
            + at(x, y, k, shape('M22 -58C-30 -62 -66 -20 -56 28C-46 72 14 84 50 46C4 52 -22 24 -18 -10C-16 -32 0 -50 22 -58Z', 'FFF0B8', 3.5)))


def _water_drops(spots, fill='E8F7FF', line=2.5):
    out = []
    for x, y, r in spots:
        out += shape(f'M{x} {y - r * 1.4}Q{x + r} {y} {x} {y + r}Q{x - r} {y} {x} {y - r * 1.4}Z', fill, line)
    return out


def _shimmer(cx, y_start, rows, fill, alpha=0.55):
    out = []
    for i, (w, dy) in enumerate(rows):
        out += shape(f'M{cx - w} {y_start + dy}H{cx + w}Q{cx + w + 6} {y_start + dy + 4} {cx + w} {y_start + dy + 8}H{cx - w}Q{cx - w - 6} {y_start + dy + 4} {cx - w} {y_start + dy}Z', fill, 0, alpha=alpha * (1 - i * 0.12))
    return out


def starstory():
    # Soft pastel paper backdrops for colouring pages (low-contrast, zero clutter, all tap zones preserved)
    p2_bg = (_soft_cloud(160, 125, .85, WHITE, .72) + _soft_cloud(880, 110, .95, WHITE, .72)
             + shape('M-400 585Q120 535 520 570T1424 555V1100H-400Z', 'E3F0D6', 0)
             + grass(150, 665) + grass(845, 650) + grass(930, 690)
             + flower(230, 685, 'F9B9CB') + flower(810, 685, WHITE)
             + _tiny_butterfly(260, 210, .75, 'F9B9CB', -14) + _tiny_butterfly(865, 285, .68, 'FBD562', 18)
             + FLOOR)
    p4_bg = (_soft_cloud(155, 115, .8, WHITE, .65) + _soft_cloud(880, 125, .9, WHITE, .65)
             + shape('M-400 595' + 'q48 -18 96 0t96 0' * 10 + 'V1100H-400Z', 'DFF0FA', 0)
             + stroke('M140 660q22 -10 44 0t44 0M760 675q22 -10 44 0t44 0', 'B9DDF5', 4)
             + shape(oval(175, 260, 11, 11), 'D4EEFC', 0, alpha=.7) + shape(oval(198, 222, 7, 7), 'D4EEFC', 0, alpha=.7)
             + shape(oval(900, 250, 13, 13), 'D4EEFC', 0, alpha=.7) + shape(oval(874, 210, 8, 8), 'D4EEFC', 0, alpha=.7)
             + FLOOR)
    p6_bg = ([{'glow': [520, 345, 290]}]
             + _soft_cloud(120, 625, 1.05, 'EAEFF9', .85) + _soft_cloud(910, 615, 1.1, 'EAEFF9', .85)
             + _soft_cloud(520, 665, .85, 'F0F3FA', .7)
             + at(155, 125, .15, shape('M' + 'L'.join('{:.2f} {:.2f}'.format(*ray(55 if i % 2 else 120, i)) for i in range(10)) + 'Z', 'F6D365', 0))
             + at(255, 92, .1, shape('M' + 'L'.join('{:.2f} {:.2f}'.format(*ray(55 if i % 2 else 120, i)) for i in range(10)) + 'Z', 'F6D365', 0))
             + at(865, 112, .16, shape('M' + 'L'.join('{:.2f} {:.2f}'.format(*ray(55 if i % 2 else 120, i)) for i in range(10)) + 'Z', 'F6D365', 0))
             + at(935, 205, .11, shape('M' + 'L'.join('{:.2f} {:.2f}'.format(*ray(55 if i % 2 else 120, i)) for i in range(10)) + 'Z', 'F6D365', 0))
             + FLOOR)

    return {'id': 'star', 'title': 'A kis csillag', 'cover': 6, 'pages': [
        # Page 1: Morning meadow discovery
        {'say': 'Kora reggel volt, amikor a hercegnő és a cica kisétált a harmatos rétre. Egyszer csak halk szipogást hallottak a virágok közül. Hát egy egészen apró csillag kuporgott a fűben! „Jaj, gurulva lepottyantam a felhőről, és egyedül nem tudok visszarepülni!” – suttogta szomorúan. „Ne aggódj, kis csillag, itt vagyunk veled” – simogatta meg finoman a hercegnő. „Együtt kitaláljuk, hogyan vigyünk haza!”',
         'sky': 'C8E3FA', 'layers': [
            layer(_band(180, 360, 'FFF3D4', .18), _band(260, 280, 'FFF3D4', .22), _band(330, 210, 'FFF3D4', .28),
                  [{'glow': [125, 345, 200]}],
                  shape(oval(125, 345, 56, 56), 'FDE078', 3.5),
                  stroke('M125 270V250M184 294L198 280M202 345H222M66 294L52 280', 'F5BC52', 6),
                  cloud(420, 120, .92), cloud(825, 92, .75), _soft_cloud(255, 185, .56, WHITE, .7),
                  _bird(295, 118, .65), _bird(340, 142, .52),
                  # Far misty hill
                  shape('M-400 485Q-120 390 220 435Q580 350 960 415Q1180 375 1424 410V1100H-400Z', 'D7EDD8', 3),
                  # Cosy cottage & trees perched clearly on the hill between princess and cat
                  _bush_tree(425, 385, .66, 'A5D6A2'), _cottage(505, 378, .72), _bush_tree(585, 392, .62, '8FC98E'),
                  _bush_tree(62, 445, .86, '9AD19A'), _bush_tree(960, 405, .9, '8FC98E'),
                  shape('M-400 545Q-160 545 20 485Q290 365 590 465T1060 420Q1220 365 1424 415V1100H-400Z', 'C2E7B8', 3.5),
                  # Foreground meadow
                  shape('M-400 640Q-180 635 0 588Q440 485 1040 572Q1230 600 1424 588V1100H-400Z', 'A2D99D', 3.5),
                  # Sparkle fall trail from sky to star
                  stroke('M645 -180L640 -10C600 130 586 255 538 425', WHITE, 8, dash=[2, 24]),
                  twinkle(642, 34, .16), twinkle(628, 128, .2), twinkle(604, 232, .22), twinkle(570, 336, .26), twinkle(546, 420, .16),
                  # Grass, wildflowers & butterflies
                  grass(90, 695), grass(210, 645), grass(360, 735), grass(690, 620), grass(825, 725), grass(955, 680),
                  flower(165, 710, 'FBD562'), flower(255, 720, 'F9B9CB'), flower(415, 675, WHITE),
                  flower(635, 675, 'FBD562'), flower(775, 695, WHITE), flower(925, 650, 'F9B9CB'),
                  _tiny_butterfly(295, 265, .72, 'F9B9CB', -18), _tiny_butterfly(755, 245, .65, 'FBD562', 14),
                  shape(oval(522, 668, 108, 18), '84BE87', 0)),
            layer(picture('mascot_princess', 105, 268, 390), tap=True),
            layer(picture('mascot_cat', 610, 300, 370, flip=True), tap=True),
            layer(at(522, 582, .86, star(plain=True, face='sad'), -9), tap=True)]},

        # Page 2: Colouring - Hot-air balloon (exact coordinates & areas preserved for UI tests)
        {'say': 'A rét szélén egy nagy, fehér hőlégballon pihent. Színezd ki szép tarkára, hogy messzire repíthessen minket!',
         'sky': 'FFF5DE', 'areas': [it['area'] for it in at(545, 240, .9, balloon()) if 'area' in it],
         'layers': [layer(p2_bg), layer(picture('mascot_cat', 92, 330, 265), tap=True), layer(at(545, 240, .9, balloon()))]},

        # Page 3: Flying over the sea, wind stops, whale tail peeks out
        {'say': 'Huss! A színes hőlégballon lágyan felemelkedett, és már a kék tenger fölött ringatózott. A kis csillag kikukucskált a kosárból: „Nézzétek, milyen csillogó a víz!” Ám egyszer csak elcsendesedett a szél, és a ballon megállt egy helyben. „Hmm, most hogyan jutunk feljebb?” – vakarta meg a fülét a cica. Ekkor csobb! – valami nagy és kíváncsi bukkant ki a hullámok közül!',
         'sky': 'B9DDF9', 'layers': [
            layer(_band(360, 290, 'E4F3FD', .22), _band(440, 210, 'E4F3FD', .28), _band(510, 140, 'E4F3FD', .34),
                  cloud(185, 195, .95), cloud(860, 225, 1.1), cloud(730, 105, .62),
                  _bird(295, 120, .75), _bird(345, 148, .58), _bird(645, 165, .65),
                  _lighthouse_island(115, 575, .92),
                  waves(592, 'A2D0F4')),
            layer(at(560, 684, .95, fluke() + area('w1b', 'M238 -85C232 -40 226 0 190 60L300 60C290 10 284 -30 276 -68Z')),
                  _water_drops([(738, 530, 7), (768, 502, 6), (866, 515, 7), (892, 548, 5.5)], 'E8F7FF', 2.5),
                  move='slow', tap=True),
            layer(waves(640, '85BFEB', 'CBE6FA'),
                  _sea_fish(255, 622, .65, 'F9AE62'), _sea_fish(920, 635, .58, 'F9B9CB', flip=True),
                  waves(712, '6FAEE2', 'B6DCF7')),
            layer(at(445, 218, .86, balloon(crew=True, passenger=True)), move='bob', tap=True)]},

        # Page 4: Colouring - Whale (exact coordinates & areas preserved for UI tests)
        {'say': 'Egy barátságos bálna úszott oda, hogy segítsen! Színezd ki a bálnát, milyen színű legyen a háta meg a vízsugara?',
         'sky': 'FFF5DE', 'areas': [it['area'] for it in at(575, 410, 1.15, whale(spout=True)) if 'area' in it],
         'layers': [layer(p4_bg), layer(picture('mascot_princess', 62, 385, 270), tap=True), layer(at(575, 410, 1.15, whale(spout=True)))]},

        # Page 5: Sunset - Whale blows the balloon up to the sky!
        {'say': 'A bálna vidáman csettintett az uszonyával, és mély levegőt vett. „Kapaszkodjatok, indul a vízlift!” – kuncogott, aztán fúúú! Egy hatalmas, sziporkázó vízsugarat fújt az ég felé. A ballon könnyedén megemelkedett a lágy, aranyos naplementében, egyre feljebb a puha felhők közé. A hercegnő és a cica boldogan integettek: „Köszönjük, kedves bálna!”',
         'sky': 'FCD4B4', 'layers': [
            layer(_band(-10, 140, 'F2B2BA', .35), _band(-10, 240, 'F5BFC2', .28),
                  _band(300, 290, 'FFF0C8', .25), _band(390, 200, 'FFF0C8', .32), _band(470, 120, 'FFF4D4', .38),
                  [{'glow': [830, 510, 215]}],
                  shape(oval(830, 520, 78, 78), 'FBD562', 3.5),
                  cloud(775, 175, 1.05, 'FFF1E4'), cloud(130, 310, .85, 'FFF1E4'), _soft_cloud(600, 290, .65, 'FFF4E8', .7),
                  _bird(640, 130, .65, '8A6B78'), _bird(690, 152, .52, '8A6B78'), _bird(210, 160, .6, '8A6B78'),
                  # Soft rainbow mist arc behind the spout
                  stroke('M275 510C275 390 555 390 555 510', 'F9B9CB', 10, alpha=.48),
                  stroke('M290 510C290 404 540 404 540 510', 'FBD562', 10, alpha=.48),
                  stroke('M305 510C305 418 525 418 525 510', '9AD493', 10, alpha=.48),
                  waves(560, '8DB7E4', 'C4DBF5'),
                  _shimmer(830, 588, [(64, 0), (48, 22), (34, 44), (20, 66)], 'FFE799', .7),
                  area('w5', 'M372 545C378 490 380 460 366 432H456C442 460 444 490 450 545Z'),
                  area('w5b', 'M330 440C290 440 290 396 326 398C330 368 372 366 384 386C400 362 436 366 444 388C464 370 500 380 496 402'
                             'C530 402 530 440 494 440C480 462 446 458 436 444C420 462 392 460 382 446C368 460 340 458 330 440Z'),
                  _water_drops([(298, 368, 7), (324, 336, 5.5), (518, 362, 7), (496, 334, 5.5)], 'FFF7E6', 2.4),
                  twinkle(338, 366, .12), twinkle(495, 355, .13)),
            layer(at(461, 634, .86, whale()), move='slow', tap=True),
            layer(waves(710, '75A4D8', 'B0CFF0')),
            layer(at(411, 144, .58, balloon(crew=True, passenger=True)), move='bob', tap=True)]},

        # Page 6: Colouring - Little star (exact coordinates & areas preserved for UI tests)
        {'say': 'Már majdnem itthon vagyunk, de a nagy úton elhalványult a kis csillag fénye. Színezd ki őt, hogy újra melegen ragyoghasson!',
         'sky': 'FFF5DE', 'areas': [it['area'] for it in at(520, 345, 2.05, star()) if 'area' in it],
         'layers': [layer(p6_bg), layer(picture('mascot_princess', 62, 385, 270), tap=True),
                    layer(picture('mascot_cat', 690, 395, 235, flip=True), tap=True), layer(at(520, 345, 2.05, star()))]},

        # Page 7 (Cover & Ending): Magical starry night
        {'say': 'Pitty-putty, csillám-villám! A kis csillag visszaugrott a helyére a bársonyos esti égre, a barátai pedig örömmel körbetáncolták. „Köszönöm, hogy segítettetek!” – kacsintott le a kosárba. Lent a bálna már békésen szuszogott a ringatózó hullámokon, a hold pedig ezüsthidat festett a vízre. A hőlégballon lassan hazafelé lebegett a csendes éjszakában. Jó éjszakát, kis csillag, jó éjszakát, kedves bálna!',
         'sky': '7380C4', 'layers': [
            layer(_band(-10, 160, '4F5BA0', .45), _band(-10, 290, '5965AC', .3),
                  _band(420, 210, '97A4DB', .22), _band(500, 130, 'A4B0E3', .26),
                  _crescent(485, 118, .76),
                  _soft_cloud(535, 505, 1.05, '9BA7DE', .42), _soft_cloud(940, 490, .95, '9BA7DE', .38),
                  *[twinkle(x, y, .09 if i % 2 else .14) for i, (x, y) in enumerate(NIGHT)],
                  twinkle(605, 120, .12), twinkle(620, 255, .1), twinkle(855, 145, .15), twinkle(878, 290, .11), twinkle(660, 360, .1),
                  *[shape(oval(x, y, 3.2, 3.2), 'FFF3C4', 0, alpha=.85) for x, y in ((145, 85), (365, 78), (585, 78), (790, 82), (955, 120), (105, 240), (610, 175))],
                  [{'glow': [730, 215, 255]}]),
            layer(at(730, 215, 1.2, star(face='happy'), 6), move='slow', tap=True),
            layer(waves(610, '5D77BC', '95ACE0'),
                  _shimmer(485, 642, [(52, 0), (40, 20), (28, 40), (18, 60)], 'FFF2C2', .55)),
            layer(at(745, 655, .66, whale(asleep=True)),
                  shape(oval(618, 598, 7, 7), 'CFE2FA', 0, alpha=.7), shape(oval(605, 574, 5, 5), 'CFE2FA', 0, alpha=.6),
                  move='slow', tap=True),
            layer(waves(700, '4C65AC', '8198D1')),
            layer([{'glow': [270, 445, 88]}], at(270, 300, .72, balloon(crew=True)), move='bob', tap=True)]},
    ]}


def text(steps):
    num = lambda v: f'{round(v, 1) + 0:g}'
    return ''.join(c + ' '.join(f'{num(x)} {num(y)}' for x, y in pts) for c, pts in steps)


def every_page(book):
    """(name, page) of all pages, also of those behind the doors."""
    return ([(str(n), p) for n, p in enumerate(book['pages'], 1)]
            + [(f'{int(n) + 1}-{w}', p) for w, ps in book.get('doors', {}).get('pages', {}).items() for n, p in ps.items()])


def finish(book):
    for _, page in every_page(book):
        for lay in page['layers']:
            for it in lay['items']:
                if 'd' in it:
                    it.update({key: text(it[key]) for key in ('d', 'within') if key in it})
                    it['line'] = round(it['line'], 2)
                for key in ('rect', 'clip', 'glow'):
                    if key in it:
                        it[key] = [round(v, 1) for v in it[key]]
    return book


# The colours of its book cover, and of the preview.
STAR = dict(b1='F9B9CB', b2='FBD562', b3='79C9C0', b4='EF7C78', b5='F9AE62', b6='FFFFFF', b7='B98660', w1='B99AE6', w2='F9B9CB', w3='79B4EC',
            w4='79B4EC', w5='79C9C0', w6='F9B9CB', s1='EF7C78', s2='F9AE62', s3='9AD493', s4='79B4EC', s5='B99AE6', s6='FBD562')


def preview(page, colours, folder):
    import base64
    out = f'<rect x="-200" width="1424" height="768" fill="#{page["sky"]}"/>'
    clips = 0
    for it in (it for lay in page['layers'] for it in lay['items']):
        if 'd' in it:
            if it.get('when') == 'sad':
                continue
            fill = colours.get(it['area'], WHITE) if 'area' in it else it.get('fill')
            dash = f'stroke-dasharray="{it["dash"][0]} {it["dash"][1]}"' if 'dash' in it else ''
            if 'within' in it:
                clips += 1
                out += f'<clipPath id="c{clips}"><path d="{it["within"]}"/></clipPath><g clip-path="url(#c{clips})">'
            out += (f'<path d="{it["d"]}" fill="{"#" + fill if fill else "none"}" stroke="#{it.get("ink", INK)}" stroke-width="{it["line"]}" '
                    f'stroke-linecap="round" stroke-linejoin="round" opacity="{it.get("alpha", 1)}" {dash}/>' + ('</g>' if 'within' in it else ''))
        elif 'image' in it:
            x, y, w, h = it['rect']
            d = os.path.join(HERE, '../Colouring/Assets.xcassets', it['image'] + '.imageset')
            f = sorted(n for n in os.listdir(d) if n.endswith('.png'))[-1]
            href = 'data:image/png;base64,' + base64.b64encode(open(os.path.join(d, f), 'rb').read()).decode()
            flip = f'transform="translate({2 * x + w} 0) scale(-1 1)"' if it.get('flip') else ''
            im = f'<image href="{href}" x="{x}" y="{y}" width="{w}" height="{h}" {flip}/>'
            if 'clip' in it:
                clips += 1
                a, b, c, e = it['clip']
                im = f'<clipPath id="c{clips}"><rect x="{a}" y="{b}" width="{c}" height="{e}"/></clipPath><g clip-path="url(#c{clips})">{im}</g>'
            out += im
        else:
            x, y, r = it['glow']
            out += (f'<radialGradient id="g"><stop offset=".25" stop-color="#FFF1A8" stop-opacity=".95"/><stop offset="1" stop-color="#FFF1A8" '
                    f'stop-opacity="0"/></radialGradient><circle cx="{x}" cy="{y}" r="{r}" fill="url(#g)"/>')
    open(folder, 'w', encoding='utf-8').write(
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-80 0 1184 768" width="1184" height="768">{out}</svg>')


if __name__ == '__main__':
    # Under its real name, so that story_tales.py uses this same module.
    sys.modules['draw_story'] = sys.modules['__main__']
    from story_door import COVER, doorstory
    from story_tales import COVERS, TALES
    from story_dress import dress
    COVERS['door'] = COVER
    os.makedirs(OUT, exist_ok=True)
    for tale in (starstory, *TALES, doorstory):
        book = tale()
        book = finish(book if book['id'] == 'star' else dress(book))
        colours = STAR if book['id'] == 'star' else COVERS[book['id']]
        used = {it['area'] for _, page in every_page(book) for lay in page['layers'] for it in lay['items'] if 'area' in it}
        asked = [a for page in book['pages'] for a in page.get('areas', [])]
        assert used == set(asked) and {kind(a) for a in used} == {kind(a) for a in colours}, (book['id'], used ^ set(asked), colours)
        for page in book['pages']:
            assert len(page.get('areas', [])) == len(set(page.get('areas', []))), (book['id'], 'one tap would colour two zones', page['areas'])
        colours = {a: colours.get(a) or colours[kind(a)] for a in sorted(used)}
        book['colours'] = colours
        path = os.path.join(OUT, f"story-{book['id']}.json")
        with open(path, 'w', encoding='utf-8', newline='\n') as fh:
            json.dump(book, fh, ensure_ascii=False, separators=(',', ':'))
            fh.write('\n')
        print(os.path.basename(path), os.path.getsize(path), 'bytes')
        if len(sys.argv) > 1:
            os.makedirs(sys.argv[1], exist_ok=True)
            for n, page in every_page(book):
                preview(page, colours, os.path.join(sys.argv[1], f"{book['id']}{n}.svg"))
