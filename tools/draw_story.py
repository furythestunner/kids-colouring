#!/usr/bin/env python3
"""Draws the picture stories (Mese): writes Colouring/Stories/story-<id>.json, which StoryView.swift shows.

Usage: python3 tools/draw_story.py [preview folder]
With a folder it also writes one SVG per page, in the colours of the book cover, to look at in a browser. The first story
(A kis csillag) is here, the others are in story_tales.py and story_door.py. A new story also goes into `Story.ids` in Model/Story.swift.

A story has an id, a title (only read aloud), the page that is its cover on the shelf (0 is the first one), the colours of
that cover, and its pages.
A page is 1024 x 768. It has the text the voice reads, a background colour, the areas the child colours (none on a story
page) and layers. A layer stands still, or floats ("bob", "slow"); a layer with "tap" hops when touched. Its items:
  d      a path, only M L C Z with absolute numbers, already in page coordinates
  fill   a colour, or none; area: the id of a part that shows the child's colour (white until then)
  line   the width of the outline; ink: its colour; dash, alpha: optional
  when   "sad" or "happy": the face of the star before and after all of its page's areas are coloured
  image  a picture of the asset catalogue in rect [x, y, w, h], optionally flipped and clipped
  glow   a soft light: [x, y, radius]
An area has the same id on every page, so its colour comes back on the later pages.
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
            it['d'] = [(cmd, [(x + c * px - s * py, y + s * px + c * py) for px, py in pts]) for cmd, pts in it['d']]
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
        out += part(f's{i + 1}', f'M{p(a)}L{p(near(a))}Q{p(over)} {p(near(c))}L{p(c)}Z')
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
    out += area('b1', 'M-60 190C-90 130 -200 70 -200 -50C-200 -160 -110 -220 0 -220C-50 -220 -84 -140 -84 -50C-84 40 -48 110 -28 190Z')
    out += area('b3', 'M60 190C90 130 200 70 200 -50C200 -160 110 -220 0 -220C50 -220 84 -140 84 -50C84 40 48 110 28 190Z')
    out += area('b2', 'M-28 190C-48 110 -84 40 -84 -50C-84 -140 -50 -220 0 -220S84 -140 84 -50C84 40 48 110 28 190Z')
    out += area('b4', 'M0 12C-86 -44 -60 -106 -30 -104Q-8 -102 0 -78Q8 -102 30 -104C60 -106 86 -44 0 12Z')
    out += shape('M60 190C90 130 200 70 200 -50C200 -100 183 -140 155 -168C185 -60 150 60 20 190Z', INK, 0, alpha=.09)
    out += stroke('M-168 -70C-164 -120 -140 -156 -108 -178', WHITE, 12, alpha=.75)
    out += shape('M-64 186H64Q72 186 70 196L66 206Q64 212 56 212H-56Q-64 212 -66 206L-70 196Q-72 186 -64 186Z', 'FFF0D2')
    out += area('b5', 'M-122 350H122L106 432Q103 446 88 446H-88Q-103 446 -106 432Z')
    out += stroke('M-116 382H116M-110 414H110M-60 366V382M0 366V382M60 366V382M-88 382V414M-30 382V414M30 382V414M88 382V414'
                  'M-60 414V445M0 414V445M60 414V445', line=2.5, alpha=.55)
    out += shape('M-122 340H122Q132 340 132 350T122 362H-122Q-132 362 -132 350T-122 340Z', 'E3B083')
    return out + (at(8, 322, .36, star(plain=True, face='sad')) if passenger else [])


FLUKE = 'M238 -85C205 -92 180 -122 174 -160C208 -164 240 -148 256 -120C276 -146 308 -156 338 -146C332 -106 306 -78 276 -68Z'


def whale(spout=False, asleep=False):
    out = []
    if spout:
        out += area('w5', 'M-70 -132C-66 -180 -78 -205 -100 -200C-118 -196 -116 -176 -130 -172C-156 -170 -160 -225 -115 -238C-90 -245 '
                          '-68 -235 -58 -218C-48 -235 -26 -245 0 -238C45 -225 40 -170 14 -172C2 -176 2 -196 -16 -200C-38 -205 -50 -180 -46 -132Z')
    out += area('w3', FLUKE)
    out += area('w1', 'M-230 30C-235 -80 -140 -140 -30 -135C80 -130 140 -60 190 -50C215 -45 232 -62 238 -85L276 -68C270 10 200 120 40 130'
                      'C-120 140 -225 130 -230 30Z')
    out += area('w2', 'M-227 52C-150 52 -40 66 92 121C76 127 58 129 40 130C-110 139 -212 132 -227 52Z')
    out += stroke('M-150 98Q-60 100 0 118M-190 80Q-110 74 -40 92', line=2.5, alpha=.45)
    out += stroke('M-196 -30C-180 -76 -140 -102 -96 -110', WHITE, 11, alpha=.7)
    out += area('w4', 'M-6 62C-8 112 22 158 72 164C88 124 78 82 48 56Z')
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


def colouring(say, areas, art, *mates):
    return {'say': say, 'sky': 'FFF4DC', 'areas': areas,
            'layers': [layer(FLOOR)] + [layer(m, tap=True) for m in mates] + [layer(art)]}


def starstory():
    return {'id': 'star', 'title': 'A kis csillag', 'cover': 6, 'pages': [
        {'say': 'Reggel a hercegnő és a cica egy kis csillagot talált a fűben. Leesett az égről! Vigyük haza!', 'sky': 'CFE5FA', 'layers': [
            layer(cloud(450, 140, 1), cloud(790, 90, .75),
                  shape('M-400 520Q-200 540 -10 470Q260 330 560 450T1040 400Q1130 315 1424 380V1100H-400Z', 'CDEBC0', 3.5),
                  shape('M-400 640Q-200 640 -10 590Q420 470 1040 570Q1230 600 1424 590V1100H-400Z', 'AEDDA9', 3.5),
                  stroke('M640 -200L640 -10C600 130 590 260 540 420', WHITE, 8, dash=[2, 24]),
                  grass(120, 700), grass(360, 735), grass(820, 725), grass(690, 620),
                  flower(250, 715, 'F9B9CB'), flower(770, 690, WHITE), flower(935, 650, 'F9B9CB'),
                  shape(oval(522, 668, 105, 16), '8CC48F', 0)),
            layer(picture('mascot_princess', 105, 268, 390), tap=True),
            layer(picture('mascot_cat', 610, 300, 370, flip=True), tap=True),
            layer(at(522, 582, .86, star(plain=True, face='sad'), -9), tap=True)]},
        colouring('Színezd ki a hőlégballont!', ['b1', 'b2', 'b3', 'b4', 'b5'], at(545, 240, .9, balloon()),
                  picture('mascot_cat', 92, 330, 265)),
        {'say': 'Repül a hőlégballon! De jaj, elállt a szél. Ki segít? Nézd csak, egy farok a vízben!', 'sky': 'BFE0FA', 'layers': [
            layer(cloud(200, 215, 1), cloud(850, 250, 1.15), cloud(745, 120, .6)),
            layer(at(560, 706, .95, area('w3', FLUKE) + area('w1', 'M238 -85C232 -40 226 0 190 60L300 60C290 10 284 -30 276 -68Z')),
                  move='slow', tap=True),
            layer(waves(640, '8CC3EE', 'C9E4FA')),
            layer(at(445, 218, .86, balloon(crew=True, passenger=True)), move='bob', tap=True)]},
        colouring('Színezd ki a bálnát!', ['w1', 'w2', 'w3', 'w4', 'w5'], at(575, 410, 1.15, whale(spout=True)),
                  picture('mascot_princess', 62, 385, 270)),
        {'say': 'A bálna nagyot fúj, és a ballon felszáll, egészen az égig!', 'sky': 'FBD9B8', 'layers': [
            layer(shape(oval(830, 520, 78, 78), 'FBD562'), cloud(770, 190, 1.1, 'FFF1E4'), cloud(130, 330, .85, 'FFF1E4'),
                  waves(560, '8FB9E6', 'C4DBF5'),
                  area('w5', 'M372 545C378 490 380 460 366 432H456C442 460 444 490 450 545Z'),
                  area('w5', 'M330 440C290 440 290 396 326 398C330 368 372 366 384 386C400 362 436 366 444 388C464 370 500 380 496 402'
                             'C530 402 530 440 494 440C480 462 446 458 436 444C420 462 392 460 382 446C368 460 340 458 330 440Z')),
            layer(at(461, 634, .86, whale()), move='slow', tap=True),
            layer(waves(716, '7FADDF')),
            layer(at(411, 144, .58, balloon(crew=True, passenger=True)), move='bob', tap=True)]},
        colouring('A kis csillag elvesztette a színét. Színezd ki, hogy újra ragyogjon!', ['s1', 's2', 's3', 's4', 's5', 's6'],
                  at(520, 345, 2.05, star()), picture('mascot_princess', 62, 385, 270), picture('mascot_cat', 690, 395, 235, flip=True)),
        {'say': 'A csillag hazaért, és neked ragyog. Jó éjszakát, kis csillag!', 'sky': '7F8CCB', 'layers': [
            layer(*[twinkle(x, y, .09 if i % 2 else .13) for i, (x, y) in enumerate(NIGHT)], [{'glow': [730, 215, 250]}]),
            layer(at(730, 215, 1.2, star(face='happy'), 6), move='slow', tap=True),
            layer(waves(610, '6C86C9', '9DB1E4')),
            layer(at(745, 655, .66, whale(asleep=True)), move='slow', tap=True),
            layer(waves(700, '5F78BD')),
            layer(at(270, 300, .72, balloon(crew=True)), move='bob', tap=True)]},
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
                    it['d'] = text(it['d'])
                    it['line'] = round(it['line'], 2)
                for key in ('rect', 'clip', 'glow'):
                    if key in it:
                        it[key] = [round(v, 1) for v in it[key]]
    return book


# The colours of its book cover, and of the preview.
STAR = dict(b1='F9B9CB', b2='FBD562', b3='79C9C0', b4='EF7C78', b5='F9AE62', w1='B99AE6', w2='F9B9CB', w3='79B4EC', w4='79B4EC',
              w5='79C9C0', s1='EF7C78', s2='F9AE62', s3='9AD493', s4='79B4EC', s5='B99AE6', s6='FBD562')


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
            out += (f'<path d="{it["d"]}" fill="{"#" + fill if fill else "none"}" stroke="#{it.get("ink", INK)}" stroke-width="{it["line"]}" '
                    f'stroke-linecap="round" stroke-linejoin="round" opacity="{it.get("alpha", 1)}" {dash}/>')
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
    COVERS['door'] = COVER
    os.makedirs(OUT, exist_ok=True)
    for tale in (starstory, *TALES, doorstory):
        book = finish(tale())
        colours = STAR if book['id'] == 'star' else COVERS[book['id']]
        used = {it['area'] for _, page in every_page(book) for lay in page['layers'] for it in lay['items'] if 'area' in it}
        asked = [a for page in book['pages'] for a in page.get('areas', [])]
        assert used == set(asked) == set(colours), (book['id'], used ^ set(asked), used ^ set(colours))
        book['colours'] = colours
        path = os.path.join(OUT, f"story-{book['id']}.json")
        with open(path, 'w', encoding='utf-8') as fh:
            json.dump(book, fh, ensure_ascii=False, separators=(',', ':'))
            fh.write('\n')
        print(os.path.basename(path), os.path.getsize(path), 'bytes')
        if len(sys.argv) > 1:
            os.makedirs(sys.argv[1], exist_ok=True)
            for n, page in every_page(book):
                preview(page, colours, os.path.join(sys.argv[1], f"{book['id']}{n}.svg"))
