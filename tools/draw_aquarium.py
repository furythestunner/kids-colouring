#!/usr/bin/env python3
"""Draws the aquarium (aqua_*) as SVG: the water with its sand for a lying and a standing iPad, and the weeds, which sway.

Usage: python3 tools/draw_aquarium.py <out folder>. It writes aqua_land.svg (1024 x 768), aqua_port.svg (768 x 1024) and
aqua_weed_<green|light|far>.svg (90 x 280). Render each in a browser with a transparent background at 2x and save it as
Colouring/Assets.xcassets/<name>.imageset (@2x). The sand starts about 168 points above the bottom on both.
"""
import os
import sys

from draw_sticker_scene import INK, L, P, at

WEEDS = {'green': '#8FD0A5', 'light': '#A5DCA0', 'far': '#6FB9A8'}


def weed(c):
    return at(45, 278, 1, P('M-14 0C-40 -60 14 -90 -14 -150C-34 -200 4 -230 0 -270C34 -230 40 -190 22 -146C4 -96 44 -60 16 0Z', c)
              + L('M0 -14C-10 -70 16 -100 2 -160C-6 -190 8 -210 6 -232', '#ffffff66', 4))


def stone(x, y, s, c):
    return at(x, y, s, P('M-70 0C-82 -46 -44 -66 -14 -52C18 -76 74 -50 68 0Z', c, 3.5 / s) + L('M-48 -28q8 -14 24 -14', '#ffffff99', 6))


def coral(x, y, s, c):
    return at(x, y, s, P('M-20 0C-26 -44 -62 -44 -56 -80C-52 -100 -32 -96 -28 -76C-20 -100 -24 -130 -2 -132C20 -130 10 -100 14 -74'
                         'C24 -100 48 -100 48 -76C46 -44 18 -40 14 0Z', c, 3.5 / s)
              + L('M-6 -112q-6 10 -4 24M-42 -78q0 14 8 20', '#ffffff88', 5))


def chest(x, y, s):
    box = 'M-62 0V-52C-62 -84 62 -84 62 -52V0Z'
    return at(x, y, s, P(box, '#C98F62', 4) + P('M-62 -40H62', '#C98F62', 4) + P('M-13 -52H13V-24H-13Z', '#FFD23F', 4)
              + L('M-40 0V-70M40 0V-70', '#A06C46', 7) + P(box, 'none', 4))


def water(w, h):
    """Everything on the sand is placed from the bottom, and from the left, the middle or the right."""
    d, m = h - 768, w / 2 - 512
    wave = ''.join(f'T{x} 20' for x in range(w - 256, -1, -128))
    return (f'<defs><linearGradient id="w" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#C4EBF8"/>'
            f'<stop offset=".55" stop-color="#8FD0EC"/><stop offset="1" stop-color="#6DB8DD"/></linearGradient></defs>'
            f'<rect width="{w}" height="{h}" fill="url(#w)"/>'
            f'<g transform="translate({m} 0)"><path d="M190 -10L20 {600+d}H230L330 -10ZM500 -10L440 {620+d}H610L600 -10ZM760 -10L800 {600+d}H930L830 -10Z" fill="#fff" opacity=".15"/></g>'
            f'<g transform="translate({m} {d})"><path d="M-10 520Q180 440 400 512T760 490T1040 500V790H-10Z" fill="#5FAAD3" opacity=".55"/>'
            + P('M-10 600Q230 548 520 588T1040 566V790H-10Z', '#FBE3B0')
            + L('M160 650q14 -9 28 0M480 660q14 -9 28 0M670 640q14 -9 28 0M850 660q14 -9 28 0', '#E6C587', 5) + '</g>'
            + f'<g transform="translate({m * .55} {d})">' + stone(330, 612, .9, '#C9BCD8') + stone(410, 618, .5, '#E2D8EC') + '</g>'
            + f'<g transform="translate({m} {d})">' + chest(560, 600, .8) + '</g>'
            + f'<g transform="translate({m * 1.45} {d})">' + coral(770, 606, 1.05, '#F6A9A0') + '</g>'
            + f'<path d="M0 0H{w}V20Q{w-64} 32 {w-128} 20{wave}Z" fill="#fff" opacity=".45"/>')


if __name__ == '__main__':
    os.makedirs(sys.argv[1], exist_ok=True)
    pictures = {'land': (1024, 768, water(1024, 768)), 'port': (768, 1024, water(768, 1024))}
    pictures.update({f'weed_{n}': (90, 280, weed(c)) for n, c in WEEDS.items()})
    for name, (w, h, body) in pictures.items():
        with open(os.path.join(sys.argv[1], f'aqua_{name}.svg'), 'w', encoding='utf-8') as f:
            f.write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}">{body}</svg>')
