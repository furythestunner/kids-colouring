#!/usr/bin/env python3
"""Draws the pictures of the colour mixing game (mix_*): three paintings, the five paint pots and the bowl.

Usage: python3 tools/draw_colour_mix.py <out folder>. It writes SVG files. Render each in a browser with a transparent
background at 2x. mix_<scene> is the painting without its five colours. mix_<scene>_<part> is black and white: white is
the visible area of that part. Its lightness becomes the alpha of a white picture, saved as a template image, so the app
paints the part in any colour and the lines stay on top. Save them as Colouring/Assets.xcassets/<name>.imageset (@2x).
The middle of each part is in `ColourMixView.scenes`.
"""
import os
import re
import sys

from draw_icons import INK
from draw_objects import defs, o

PAPER = '#FFFDF8'
PART = 'PART'  # stands for "the part that is being cut out"
WOOD, CREAM = '#D39A6A', '#FFF0D2'


def s(d, fill, w=4):
    return f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'


def line(d, col=INK, w=4):
    return f'<path d="{d}" fill="none" stroke="{col}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'


def dot(x, y, r, col=INK):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{col}"/>'


def sun(x, y, k=.88):
    return f'<g transform="translate({x} {y}) scale({k})">{o["sun"]}</g>'


def sky(col):
    return f'<rect x="-5" y="-5" width="610" height="430" fill="{col}"/>'


def farm(f):
    out = sky(f['sky']) + sun(30, 22) + s('M-10 300Q200 215 610 290V430H-10Z', f['hill'])
    out += line('M433 170L437 206M467 170L463 206', w=3) + s('M428 205H472L466 238H434Z', '#D9A877')
    out += (s('M450 25C512 25 530 78 512 115C500 142 480 158 470 172H430C420 158 400 142 388 115C370 78 388 25 450 25Z', f['balloon'])
            + line('M450 25C420 60 420 130 438 172M450 25C480 60 480 130 462 172', w=2.5))
    out += s('M130 215H290V350H130Z', CREAM) + s('M108 222L160 125H260L312 222Z', f['roof'])
    out += (s('M150 250H200V298H150Z', '#FBE08F', 3.5) + line('M175 250V298M150 274H200', w=2.5)
            + s('M222 350V275Q222 258 240 258H252Q270 258 270 275V350Z', WOOD, 3.5) + dot(260, 308, 3.5))
    pig = f['pig']
    out += line('M497 330q20 -8 14 -22q-10 -6 -8 8q4 10 18 4', w=3.5) + s('M385 360V392H405V365M465 365V392H485V355', pig)
    out += s('M365 330C365 290 400 280 435 282C480 282 502 305 500 335C498 368 465 376 430 376C395 376 365 368 365 330Z', pig)
    out += (s('M352 288L345 258L376 270ZM408 270L436 256L432 288Z', pig)
            + s('M340 312C340 280 362 266 391 266C420 266 442 282 442 312C442 342 420 356 391 356C362 356 340 342 340 312Z', pig)
            + s('M371 324C371 314 380 311 391 311S411 314 411 324S402 337 391 337S371 334 371 324Z', pig, 3.5))
    return (out + dot(385, 324, 3) + dot(397, 324, 3) + dot(367, 301, 5) + dot(415, 301, 5) + line('M384 344q7 6 14 0', w=3))


def sea(f):
    out = sky(f['sky']) + sun(478, 20)
    # sailing boat: mast, sail, hull (the sea covers its bottom)
    out += s('M196 62H204V215H196Z', WOOD, 3) + s('M212 70Q300 130 296 196H212Z', f['sail']) + s('M188 92V196H122Q128 134 188 92Z', f['sail'])
    out += s('M92 212H318Q306 285 262 285H142Q102 285 92 212Z', f['hull']) + ''.join(
        f'<circle cx="{x}" cy="240" r="10" fill="{CREAM}" stroke="{INK}" stroke-width="3"/>' for x in (160, 205, 250))
    # whale, half out of the water
    w = f['whale']
    out += line('M452 176Q452 150 430 146M452 176Q452 150 474 146', '#8CC3EE', 6)
    out += s('M546 300Q572 268 566 236Q546 234 530 210Q552 200 572 218Q580 200 588 206Q587 228 578 238Q590 276 574 300Z', w)
    out += s('M352 300C342 222 392 184 452 184C506 184 530 226 540 262L550 330H352Z', w)
    out += dot(388, 246, 5.5) + line('M366 270Q384 284 406 272', w=3.5)
    out += s('M-10 276Q20 258 50 274T110 274T170 274T230 274T290 274T350 274T410 274T470 274T530 274T590 274T650 274V430H-10Z', f['sea'])
    return out + ''.join(line(f'M{x} {y}q14 -12 28 0t28 0', '#CFE6F8', 4) for x, y in ((60, 326), (250, 350), (440, 330), (130, 388), (380, 390)))


def garden(f):
    out = sky(f['sky']) + sun(30, 20)
    out += s('M168 92a24 24 0 0 1 4 -47a34 34 0 0 1 62 -4a27 27 0 0 1 34 51Z', '#FFFFFF')
    out += s('M-10 262Q300 178 610 262V430H-10Z', f['hill'])
    # mushroom
    out += s('M432 232Q440 290 424 338H508Q492 290 500 232Z', CREAM)
    out += s('M362 240C362 160 412 118 466 118S570 160 570 240Q520 258 466 258T362 240Z', f['cap'])
    out += ''.join(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="#FFFFFF" stroke="{INK}" stroke-width="3"/>'
                   for x, y, rx, ry in ((466, 158, 19, 14), (412, 202, 15, 13), (524, 204, 16, 13)))
    # flower
    out += line('M330 350V252', '#6FAE68', 8)
    p = f['flower']
    out += ''.join(f'<circle cx="{x}" cy="{y}" r="19" fill="{p}" stroke="{INK}" stroke-width="4"/>'
                   for x, y in ((330, 196), (355, 214), (346, 243), (314, 243), (305, 214)))
    out += f'<circle cx="330" cy="222" r="15" fill="#FBD562" stroke="{INK}" stroke-width="4"/>'
    # tortoise: legs, tail and head stay sand yellow, the shell is a part
    skin = '#F6DDA4'
    out += s('M92 352V384Q92 392 100 392H120Q128 392 128 384V352ZM196 352V384Q196 392 204 392H224Q232 392 232 384V352Z', skin)
    out += s('M72 340Q52 344 46 358Q66 364 84 356Z', skin)
    out += s('M232 338Q244 330 244 306C240 280 262 268 280 272C304 276 308 306 292 320Q272 330 264 348Q246 364 226 356Z', skin)
    out += s('M66 348C66 276 108 240 158 240S250 276 250 348Q158 374 66 348Z', f['shell'])
    out += line('M158 242V282M158 282L126 304L136 354M158 282L190 304L180 354M126 304L78 306M190 304L238 306', w=3)
    out += dot(280, 294, 4.5) + line('M280 311Q289 313 295 306', w=3)
    # the bird is yellow from the start, like the sun: no mixing needed
    b = '#FBD562'
    out += (s('M196 172L168 160L172 186Z', b)
            + s('M190 176C190 146 216 134 240 140C262 128 288 142 286 164C284 196 256 208 230 204C206 204 190 194 190 176Z', b)
            + s('M206 172Q226 154 246 172Q230 194 206 172Z', b, 3.5) + s('M285 156L304 163L285 171Z', '#F9AE62', 3.5) + dot(266, 156, 4.5))
    return out


# scene -> (drawing, its five parts)
SCENES = {
    'farm': (farm, ['roof', 'hill', 'balloon', 'pig', 'sky']),
    'sea': (sea, ['sail', 'sky', 'sea', 'whale', 'hull']),
    'garden': (garden, ['hill', 'shell', 'cap', 'flower', 'sky']),
}

POTS = {'red': '#EF7C78', 'yellow': '#FBD562', 'blue': '#79B4EC', 'white': '#FFFFFF', 'black': '#5A4E57'}


def pot(col):
    inner = '#E9E4DE' if col == '#FFFFFF' else ('#463B43' if col == POTS['black'] else INK)
    op = '1' if col in ('#FFFFFF', POTS['black']) else '.13'
    return (line('M-52 -34C-50 -80 50 -80 52 -34', w=4.5)                                                      # the wire handle
            + s('M-54 -34V52Q-54 67 0 67T54 52V-34Z', '#E3DEEA') + line('M-49.5 44Q-42 54 0 54T49.5 44', '#C3BBD0', 4)    # the tin
            + s('M-54 -34V2Q-54 12 -45 12T-36 2V-8Q-36 -14 -30 -14T-24 -8V22Q-24 33 -13 33T-2 22V-2Q-2 -8 4 -8T10 -2V8Q10 16 18 16T26 8V-8Q26 -14 32 -14'
                  'T38 -8V-4Q38 4 46 4T54 -4V-34Z', col, 3.5)                                                   # paint running down
            + f'<ellipse cy="-34" rx="54" ry="16" fill="{col}" stroke="{INK}" stroke-width="4"/>'
            + f'<ellipse cy="-32" rx="39" ry="8.5" fill="{inner}" opacity="{op}"/>' + line('M-44 -14V0', '#FFFFFF', 4).replace('/>', ' opacity=".6"/>'))


BOWL = (s('M-135 0C-130 70 -80 108 0 108S130 70 135 0Z', PAPER)
        + f'<ellipse rx="135" ry="40" fill="{PAPER}" stroke="{INK}" stroke-width="4"/><ellipse cy="4" rx="116" ry="29" fill="#F3EADF"/>'
        + line('M-98 48q14 30 44 42', '#EADFD2', 6))


def svg(x, y, w, h, body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x} {y} {w} {h}" width="{w}" height="{h}"><defs>{defs}</defs>{body}</svg>')


def files():
    out = {}
    for name, (draw, parts) in SCENES.items():
        out[f'mix_{name}'] = svg(0, 0, 600, 420, draw({p: PAPER for p in parts}))
        for part in parts:
            body = draw({p: PART if p == part else '#000' for p in parts})
            body = re.sub(rf'(fill|stroke)="(?!none|{PART})[^"]*"', r'\1="#000"', body).replace(PART, '#FFF')
            out[f'mix_{name}_{part}'] = svg(0, 0, 600, 420, '<rect width="600" height="420" fill="#000"/>' + body)
    for name, col in POTS.items():
        out[f'mix_pot_{name}'] = svg(-65, -72, 130, 144, pot(col))
    out['mix_bowl'] = svg(-140, -46, 280, 160, BOWL)
    return out


if __name__ == '__main__':
    os.makedirs(sys.argv[1], exist_ok=True)
    for name, text in files().items():
        with open(os.path.join(sys.argv[1], name + '.svg'), 'w', encoding='utf-8') as f:
            f.write(text)
