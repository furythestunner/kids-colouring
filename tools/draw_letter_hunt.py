#!/usr/bin/env python3
"""Draws the picture of the letter hunt game (hunt_*) as SVG: one calm garden, for a lying and for a standing iPad.

Usage: python3 tools/draw_letter_hunt.py <out folder>. It writes hunt_land_back, hunt_land_front, hunt_port_back and
hunt_port_front. The front picture holds what covers a letter: the curtain, the door and the bush. Render each SVG in a
browser with a transparent background at 2x and save it as Colouring/Assets.xcassets/<name>.imageset (@2x).
The hiding places are printed as the Swift table `LetterHuntView.spots`; the letters themselves are drawn by the app.
"""
import os
import sys

from draw_icons import INK
from draw_objects import defs, o

W = 4.5
# The game is laid out on 1080 x 810 (or 810 x 1080). The picture goes on past that, so no iPad shows an empty edge.
SIZE = {'land': (1080, 810, 100, 50), 'port': (810, 1080, 60, 100)}
# Where each part moves on a standing iPad.
MOVE = {'tree': (0, 130), 'house': (-10, 140), 'cloud': (-170, 60), 'bush': (0, 115), 'pond': (-320, 277), 'sun': (-190, 0)}


def blob(cs, fill):
    return (''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="none" stroke="{INK}" stroke-width="{W*2}"/>' for x, y, r in cs)
            + ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}"/>' for x, y, r in cs))


def shape(d, fill, w=W):
    return f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'


def arc(x, y, w, col):
    return f'<path d="M{x} {y}q{w/2} {w/2.2} {w} 0" fill="none" stroke="{col}" stroke-width="5" stroke-linecap="round"/>'


def hill(cx, cy, rx, ry, fill):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="{fill}" stroke="{INK}" stroke-width="3"/>'


SUN = f'<g transform="translate(560 18) scale(1.1)">{o["sun"]}</g>'
CLOUD = shape('M690 233A48 48 0 1 1 690.5 137A62 62 0 0 1 789 102A58 58 0 0 1 877 144A44.5 44.5 0 0 1 880 233Z', '#FFFFFF')
HOUSE = (shape('M690 322V268H730V360Z', '#E9B08F') + shape('M500 405H770V600H500Z', '#FFF0D2') + shape('M468 412L540 285H730L802 412Z', '#F19C98')
         + ''.join(arc(540 + i * 32 - (16 if y == 370 else 0), y, 30, '#E5857F') for y in (330, 370) for i in range(6))
         + shape('M525 448H625V545H525Z', '#FBE08F') + shape('M660 460Q660 440 680 440H728Q748 440 748 460V600H660Z', '#8E6452'))
HOUSE_FRONT = (shape('M525 448H578Q574 500 552 545H525Z', '#A5D0F5', 3.5) + shape('M516 545H634V558H516Z', '#D39A6A', 3.5)
               + shape('M660 460Q660 440 680 440L691 452V608L660 600Z', '#D39A6A') + f'<circle cx="682" cy="535" r="5" fill="{INK}"/>')
TREE = (shape('M165 440Q175 560 120 655Q200 635 300 655Q250 560 262 440Z', '#C98F63')
        + '<path d="M195 520q8 50 -8 90M236 500q-2 30 4 50" fill="none" stroke="#B0774D" stroke-width="5" stroke-linecap="round"/>'
        + blob([(95, 330, 85), (130, 215, 95), (235, 165, 105), (340, 235, 90), (345, 345, 80), (220, 385, 88), (220, 280, 110)], '#A9DCA3')
        + ''.join(arc(x, y, 34, '#8DC988') for x, y in ((62, 300), (110, 165), (335, 190), (355, 370), (185, 425), (300, 310))))
POND = (f'<ellipse cx="590" cy="738" rx="205" ry="58" fill="#A3D0F3" stroke="{INK}" stroke-width="{W}"/>'
        + arc(430, 725, 36, '#D4EBFC') + arc(705, 755, 36, '#D4EBFC') + arc(582, 700, 30, '#D4EBFC'))
BUSH = (blob([(75, 740, 62), (150, 695, 66), (232, 705, 62), (285, 755, 50), (170, 765, 70)], '#7FC08A')
        + arc(62, 715, 30, '#66AA73') + arc(215, 670, 30, '#66AA73') + arc(175, 795, 30, '#66AA73'))

# Hiding places: part, x, y, letter size, tilt, letter colour, its light edge, partly covered by the front picture.
SPOTS = [
    ('cloud', 735, 182, 82, -6, 'DDEAF5', 'C6DAEB', 0), ('cloud', 842, 185, 76, 7, 'DDEAF5', 'C6DAEB', 0),
    ('tree', 225, 132, 82, -5, '86C482', 'C4EBBF', 0), ('tree', 118, 252, 84, -10, '86C482', 'C4EBBF', 0),
    ('tree', 262, 242, 88, 8, '86C482', 'C4EBBF', 0), ('tree', 180, 368, 82, 6, '86C482', 'C4EBBF', 0),
    ('tree', 214, 585, 70, -4, 'A87048', 'DDAE86', 0),
    ('house', 588, 350, 80, 5, 'D9726D', 'F9BDB8', 0), ('house', 692, 348, 80, -5, 'D9726D', 'F9BDB8', 0),
    ('house', 588, 498, 74, 0, 'E9BD55', 'FFF0BD', 1), ('house', 716, 545, 60, 0, 'B98A70', '7A5344', 1),
    ('pond', 535, 740, 76, -5, '82BAE8', 'C9E5FA', 0), ('pond', 655, 738, 70, 6, '82BAE8', 'C9E5FA', 0),
    ('bush', 345, 676, 88, 6, 'D3EDB4', '8CC487', 1), ('bush', 128, 735, 80, -6, '62A870', 'A2D7AA', 0),
    ('bush', 236, 742, 78, 5, '62A870', 'A2D7AA', 0),
    ((828, 525), 385, 712, 74, 8, 'B5DDA6', 'DDF3D3', 0), ((435, 645), 485, 832, 72, -8, '93CB8E', 'C6EBC1', 0),
]


def scene(kind):
    def at(part, s):
        x, y = MOVE[part] if kind == 'port' else (0, 0)
        return f'<g transform="translate({x} {y})">{s}</g>'
    if kind == 'land':
        back, front = hill(800, 800, 760, 350, '#CDEBC0'), hill(330, 1010, 1000, 420, '#AEDDA9')
    else:
        back, front = hill(600, 1080, 800, 400, '#CDEBC0'), hill(250, 1280, 1000, 520, '#AEDDA9')
    return {'back': at('sun', SUN) + at('cloud', CLOUD) + back + at('house', HOUSE) + front + at('tree', TREE) + at('pond', POND),
            'front': at('house', HOUSE_FRONT) + at('bush', BUSH)}


if __name__ == '__main__':
    os.makedirs(sys.argv[1], exist_ok=True)
    for kind, (w, h, bx, by) in SIZE.items():
        for layer, body in scene(kind).items():
            with open(os.path.join(sys.argv[1], f'hunt_{kind}_{layer}.svg'), 'w', encoding='utf-8') as f:
                f.write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{-bx} {-by} {w+2*bx} {h+2*by}" width="{w+2*bx}" '
                        f'height="{h+2*by}"><defs>{defs}</defs>{body}</svg>')
    for part, x, y, size, tilt, col, edge, covered in SPOTS:
        # The two on the grass have their own place on each picture: (lying), then x, y of the standing one.
        land, port = (part, (x, y)) if isinstance(part, tuple) else ((x, y), (x + MOVE[part][0], y + MOVE[part][1]))
        print(f'        Spot(land: CGPoint(x: {land[0]}, y: {land[1]}), port: CGPoint(x: {port[0]}, y: {port[1]}), size: {size}, tilt: {tilt}, '
              f'fill: 0x{col}, edge: 0x{edge}{", covered: true" if covered else ""}),')
