#!/usr/bin/env python3
"""Draws the busy backgrounds of the grown-up puzzle (jigsaw_*), for lying and for standing sheets.

Usage: python3 tools/draw_jigsaw_scenes.py <out folder>. It writes jigsaw_<name>_<land|port>.svg (1024 x 768 or 768 x 1024
units). Render each in a browser at 2x and save it as a JPEG in Colouring/Assets.xcassets/<name>.imageset (@2x).
Every 64 x 64 square holds something of its own: that is the smallest piece (192 pieces). `JigsawScene` in
Colouring/Model/JigsawGame.swift puts these pictures on the plain paper around a figure.
All shapes are original. The small things are the obj_* pictures of the app.
"""
import math
import os
import random
import sys

ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Colouring', 'Assets.xcassets')
INK = '#6B4F5C'
RAINBOW = ['#F4A3AE', '#F9C78E', '#FBE58F', '#A9DDA4', '#9CCDF0', '#C3AEEB']


def P(d, fill, w=2.4, t=''):
    return f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round" {t}/>'


def L(d, c=INK, w=2.4, t=''):
    return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round" {t}/>'


def C(x, y, r, fill, w=2.4, t=''):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{INK}" stroke-width="{w}" {t}/>'


def R(x, y, w, h, fill, s=2.4, rx=2):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" stroke="{INK}" stroke-width="{s}"/>'


def dot(x, y, r, fill, o=1):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" opacity="{o}"/>'


def at(x, y, s, body, turn=0, flip=False):
    return f'<g transform="translate({x:.1f} {y:.1f}) rotate({turn:.1f}) scale({-s if flip else s:.3f} {s:.3f})">{body}</g>'


def obj(name, hue=0):
    """A picture of the app, 100 units wide, its middle at 0 0."""
    folder = os.path.join(ASSETS, f'obj_{name}.imageset')
    png = os.path.abspath(os.path.join(folder, next(f for f in sorted(os.listdir(folder)) if f.endswith('.png'))))
    look = f' style="filter:hue-rotate({hue}deg)"' if hue else ''
    return f'<image href="file://{png}" x="-50" y="-50" width="100" height="100"{look}/>'


# --- Things, about 100 x 100 units, middle at 0 0 -------------------------------------------------------------------

def cloud(c='#fff'):
    return P('M-42 24C-62 24 -64 -2 -44 -6C-42 -28 -14 -34 -2 -18C12 -32 38 -22 36 -2C60 -4 60 24 40 24Z', c) + L('M-26 6q10 -10 20 0M6 10q9 -9 18 0', '#C9D8E8', 3)


def house(wall, roof, door, snow=False):
    s = R(16, -44, 12, 24, '#D9A58C') + R(-34, -10, 68, 54, wall) + P('M-44 -8L0 -46L44 -8Z', roof)
    s += L('M-22 -14h12M-2 -14h12M-12 -24h12M6 -24h8', '#fff', 2.2, 'opacity=".7"')
    s += P('M-9 44V18Q0 8 9 18V44Z', door) + R(-28, 4, 14, 14, '#FBE58F') + R(14, 4, 14, 14, '#FBE58F') + L('M-21 4v14M-28 11h14M21 4v14M14 11h14', INK, 1.8)
    if snow:
        s += P('M-46 -6L0 -48L46 -6Q36 2 28 -6Q18 4 10 -8Q0 2 -10 -8Q-20 4 -28 -6Q-38 2 -46 -6Z', '#fff')
    return s


def tower(wall, roof):
    return (R(-20, -14, 40, 60, wall) + P('M-26 -14L0 -52L26 -14Z', roof) + P('M-8 46V28Q0 18 8 28V46Z', '#B98A63')
            + P('M-7 12V0Q0 -8 7 0V12Z', '#8FB8DC') + L('M-18 20h8M10 8h8M-16 -4h7M10 32h8', INK, 1.6) + L('M0 -52V-62') + P('M0 -62L16 -57L0 -52Z', '#F4A3AE'))


def round_tree(c, d, fruit=None):
    s = P('M-7 14L-11 48H11L7 14Z', '#C98F62') + P('M-26 22C-52 20 -50 -10 -34 -14C-36 -42 -2 -52 10 -38C34 -44 48 -18 38 -4C52 14 28 30 14 22C4 32 -14 32 -26 22Z', c)
    s += L('M-28 -2q7 7 14 0M-6 -24q7 7 14 0M14 -4q7 7 14 0M-8 8q7 7 14 0', d, 3)
    return s + ''.join(C(x, y, 4.6, fruit, 1.8) for x, y in ((-18, -20), (20, -20), (2, -8), (-30, 8), (24, 10)) if fruit)


def pine(c, snow=False, lights=False):
    s = R(-6, 34, 12, 14, '#B98A63') + P('M0 -50L22 -18H12L32 10H20L38 38H-38L-20 10H-32L-12 -18H-22Z', c)
    if snow:
        s += P('M0 -50L22 -18Q14 -10 8 -18Q0 -8 -8 -18Q-14 -10 -22 -18Z', '#fff', 2) + P('M-20 10H-32L-20 -7Q-10 4 0 -4Q10 4 20 -7L32 10H20Q8 20 0 12Q-8 20 -20 10Z', '#fff', 2)
    if lights:
        s += ''.join(dot(x, y, 4, k) for x, y, k in ((-10, -4, '#F4A3AE'), (10, 2, '#FBE58F'), (-18, 26, '#9CCDF0'), (2, 24, '#F9C78E'), (20, 30, '#F4A3AE')))
    return s


def windmill():
    blades = ''.join(at(0, -16, 1, P('M-3 -4L-8 -40H8L3 -4Z', '#FFF6E4') + L('M-7 -28H7M-6 -16H6', INK, 1.6), a) for a in (20, 110, 200, 290))
    return P('M-16 -12L-26 48H26L16 -12Q0 -28 -16 -12Z', '#F2D3B8') + P('M-7 48V32Q0 24 7 32V48Z', '#B98A63') + blades + C(0, -16, 5, '#F4A3AE')


def fence():
    return R(-50, 2, 100, 7, '#E7C49A') + R(-50, 22, 100, 7, '#E7C49A') + ''.join(P(f'M{x} 40V-10L{x+7} -20L{x+14} -10V40Z', '#F2D9B5') for x in (-47, -22, 3, 28))


def bush(c, f):
    return P('M-44 26C-58 4 -36 -10 -28 -6C-24 -28 6 -28 10 -14C30 -26 52 0 42 26Z', c) + ''.join(C(x, y, 5.5, f, 1.8) for x, y in ((-28, 10), (-10, -8), (6, 12), (24, 0), (32, 16)))


def flowers(a, b, c):
    s = L('M-28 40V0M0 40V-16M28 40V4M-28 26q-10 -2 -14 -10M0 24q12 -2 14 -12M28 28q10 -2 12 -10', '#78B67A', 4)
    for x, y, k in ((-28, -6, a), (0, -22, b), (28, -2, c)):
        s += ''.join(C(x + 9 * math.cos(i * 1.2566), y + 9 * math.sin(i * 1.2566), 6.4, k, 1.8) for i in range(5)) + C(x, y, 5, '#FBE58F', 1.8)
    return s


def hot_balloon(k):
    a, b, c = k
    return (P('M0 -48C46 -48 46 4 12 20H-12C-46 4 -46 -48 0 -48Z', a) + P('M0 -48C24 -44 22 6 6 20H-6C-22 6 -24 -44 0 -48Z', b)
            + P('M0 -48C8 -40 8 6 2 20H-2C-8 6 -8 -40 0 -48Z', c) + L('M-10 20L-7 32M10 20L7 32') + P('M-10 32H10L8 48H-8Z', '#D9A273'))


def kite(a, b):
    return P('M0 -44L28 -8L0 26L-28 -8Z', a) + P('M0 -44L28 -8H0ZM0 26L-28 -8H0Z', b) + L('M0 26q-14 10 0 16t0 14') + P('M-10 38L0 42L-10 48ZM10 38L0 42L10 48Z', '#FBE58F', 1.8)


def bird(c):
    return P('M-34 0C-26 -22 4 -22 12 -4L30 -12L22 8C12 26 -22 24 -34 0Z', c) + P('M-12 -4C-4 -30 14 -30 16 -26C16 -10 4 6 -12 -4Z', '#fff') + P('M-34 0L-46 4L-32 8Z', '#F9C78E') + dot(-22, -2, 3, INK)


def bee():
    return at(0, 0, .8, P('M-2 -14C-14 -44 14 -44 8 -14Z', '#DCEFFB') + P('M8 -12C6 -40 32 -34 20 -10Z', '#DCEFFB') + P('M-34 4C-34 -18 34 -22 36 4C34 26 -34 24 -34 4Z', '#FBE58F')
              + P('M-10 -13C-14 0 -14 10 -10 20H0C-4 10 -4 0 0 -15ZM14 -13C10 0 10 10 14 18L24 13C20 4 20 -4 24 -9Z', '#8A6A74') + dot(-24, 0, 3, INK))


def rainbow():
    return ''.join(L(f'M{-r} 30A{r} {r} 0 0 1 {r} 30', c, 8) for r, c in zip((62, 54, 46, 38, 30, 22), RAINBOW)) + at(-44, 34, .5, cloud()) + at(44, 34, .5, cloud())


def fish(a, b, k):
    stripes = {0: L('M-6 -20Q4 0 -6 20M10 -18Q18 0 10 18', b, 5), 1: ''.join(dot(x, y, 4.5, b) for x, y in ((-6, -8), (8, 4), (-4, 10), (16, -8))),
               2: P('M-12 -22C2 -10 2 10 -12 22L4 20C14 8 14 -8 4 -21Z', b, 1.8)}[k]
    return (P('M22 0L46 -22Q40 0 46 22Z', b) + P('M-8 -20Q6 -40 18 -14Z', b) + P('M-42 0C-28 -30 14 -28 28 0C14 28 -28 30 -42 0Z', a) + stripes
            + C(-26, -5, 5.5, '#fff', 1.8) + dot(-27, -5, 2.8, INK) + L('M-36 8q6 4 10 0', INK, 2))


def weed(c, d):
    return P('M-24 50C-40 22 -12 8 -26 -18C-34 -36 -18 -44 -16 -48C-4 -30 -4 -20 -10 -6C-18 14 0 26 -10 50Z', c) + P('M4 50C-6 26 20 14 8 -8C2 -24 16 -30 18 -36C30 -20 28 -10 24 4C16 22 32 30 20 50Z', d)


def coral(c, d):
    return (P('M-8 48C-8 26 -34 24 -36 0C-38 -14 -24 -16 -22 -4C-20 6 -8 8 -6 -4C-4 -22 -20 -28 -12 -44C-2 -50 6 -40 4 -28C4 -14 8 -6 12 -10C20 -18 14 -32 26 -34C38 -34 38 -18 32 -8C24 8 10 20 10 48Z', c)
            + ''.join(dot(x, y, 2.8, d) for x, y in ((-28, 0), (-6, -34), (0, 6), (26, -22), (2, 30), (-10, 20), (16, 8))))


def shell(c):
    return P('M0 34L-14 24C-50 14 -44 -30 0 -32C44 -30 50 14 14 24Z', c) + L('M0 28V-28M-7 24L-24 -20M7 24L24 -20M-12 22L-38 -4M12 22L38 -4')


def seastar(c):
    pts = [(math.cos(-math.pi / 2 + i * math.pi / 5) * (42 if i % 2 == 0 else 19), math.sin(-math.pi / 2 + i * math.pi / 5) * (42 if i % 2 == 0 else 19)) for i in range(10)]
    return P('M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in pts) + 'Z', c, 5) + P('M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in pts) + 'Z', c, 0.1) + ''.join(dot(x * .5, y * .5, 3, '#fff') for x, y in pts[::2]) + dot(0, 0, 4, '#fff')


def jelly(c, d):
    return L('M-24 2q-8 14 0 24t0 22M-8 2q-8 14 0 26t0 20M8 2q8 14 0 26t0 20M24 2q8 14 0 24t0 22', d, 4) + P('M-38 4C-40 -56 40 -56 38 4Q28 12 19 4Q10 12 0 4Q-10 12 -19 4Q-28 12 -38 4Z', c) + dot(-12, -14, 3.4, INK) + dot(12, -14, 3.4, INK) + L('M-6 -7q6 5 12 0', INK, 2)


def bubbles():
    return ''.join(C(x, y, r, '#E6F6FD', 2) + L(f'M{x-r*.5} {y-r*.2}q{r*.1} -{r*.4} {r*.5} -{r*.4}', '#fff', 2.4) for x, y, r in ((-20, 18, 17), (16, -4, 22), (-14, -26, 10), (28, 30, 9)))


def rock(c):
    return P('M-46 32C-50 4 -30 -8 -18 -4C-10 -34 22 -30 26 -6C46 -6 52 18 46 32Z', c) + L('M-26 12q8 -8 16 0M4 -8q8 -8 14 0M14 18q8 -8 16 0', '#fff', 3)


def crab():
    return (L('M-26 14L-44 26M-22 20L-34 36M26 14L44 26M22 20L34 36M-26 0L-38 -14M26 0L38 -14', INK, 3.4) + P('M-46 -14C-58 -34 -34 -44 -32 -34L-40 -26L-28 -26C-28 -12 -40 -8 -46 -14ZM46 -14C58 -34 34 -44 32 -34L40 -26L28 -26C28 -12 40 -8 46 -14Z', '#F4A3AE')
            + P('M-34 8C-34 -18 34 -18 34 8C30 30 -30 30 -34 8Z', '#F4A3AE') + C(-10, -16, 6, '#fff', 1.8) + C(10, -16, 6, '#fff', 1.8) + dot(-10, -16, 3, INK) + dot(10, -16, 3, INK) + L('M-8 8q8 7 16 0'))


def turtle():
    return (P('M-30 14L-46 30L-24 28ZM22 16L36 34L12 28Z', '#A9DDA4') + P('M30 0C40 -20 60 -10 54 6C50 16 36 14 28 12Z', '#A9DDA4') + P('M-38 14C-36 -34 32 -34 34 14Q0 28 -38 14Z', '#C8A27C')
            + L('M-14 16L-18 -4L0 -18L16 -6L14 16M-18 -4L-32 -2M16 -6L30 -4M0 -18V-22') + dot(46, -4, 3, INK))


def octopus():
    return (P('M-24 6C-50 14 -50 42 -36 40C-34 30 -28 28 -20 26C-26 44 -12 52 -8 44C-6 36 -4 32 0 28C4 32 6 36 8 44C12 52 26 44 20 26C28 28 34 30 36 40C50 42 50 14 24 6Z', '#C3AEEB')
            + P('M-30 4C-40 -52 40 -52 30 4C24 28 -24 28 -30 4Z', '#C3AEEB') + C(-11, -6, 6.5, '#fff', 1.8) + C(11, -6, 6.5, '#fff', 1.8) + dot(-10, -5, 3.4, INK) + dot(12, -5, 3.4, INK) + L('M-7 10q7 6 14 0'))


def chest():
    return R(-40, -4, 80, 42, '#C98F62') + P('M-40 -4C-40 -38 40 -38 40 -4Z', '#D9A273') + ''.join(C(x, y, 7, '#FBE58F', 1.8) for x, y in ((-24, -5), (-10, -9), (4, -6), (18, -9), (28, -4))) + R(-8, 4, 16, 16, '#FBE58F') + L('M-28 0V38M28 0V38')


def planet(a, b, ring=None):
    s = C(0, 0, 32, a) + L('M-28 -12Q0 0 28 -12M-31 6Q0 20 31 6', b, 7)
    return s + (L('M-28 -10C-66 14 -40 26 0 12S62 -26 28 -16', INK, 9) + L('M-28 -10C-66 14 -40 26 0 12S62 -26 28 -16', ring, 5) if ring else ''.join(C(x, y, r, b, 1.8) for x, y, r in ((-10, -18, 5), (14, 18, 6))))


def ufo():
    return P('M-20 -6C-20 -38 20 -38 20 -6Z', '#CDE9F8') + dot(-6, -16, 3, INK) + dot(6, -16, 3, INK) + P('M-46 6C-40 -14 40 -14 46 6C34 22 -34 22 -46 6Z', '#C3AEEB') + ''.join(C(x, 6, 4.4, c, 1.8) for x, c in ((-28, '#FBE58F'), (-10, '#A9DDA4'), (10, '#F4A3AE'), (28, '#FBE58F'))) + P('M-14 18L-24 46H24L14 18Z', '#FBE58F', 0.1, 'opacity=".5"')


def comet(c):
    return P('M4 -10L-48 -30L-22 -6L-50 6L-18 10L-34 32L8 12Z', '#FCE7B4') + at(16, 2, .5, seastar(c))


def astro_star(c, n=4):
    pts = [(math.cos(i * math.pi / n) * (40 if i % 2 == 0 else 13), math.sin(i * math.pi / n) * (40 if i % 2 == 0 else 13)) for i in range(2 * n)]
    return P('M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in pts) + 'Z', c)


def satellite():
    return at(0, 0, 1, R(-14, -18, 28, 36, '#D8DCE8') + R(-50, -12, 30, 24, '#9CCDF0') + R(20, -12, 30, 24, '#9CCDF0') + L('M-40 -12v24M-30 -12v24M30 -12v24M40 -12v24M-50 0h30M20 0h30M0 -18V-34') + C(0, -36, 5, '#F4A3AE'), 25)


def flake(c, k):
    arm = {0: 'M0 0V-42M0 -26L-11 -37M0 -26L11 -37M0 -12L-9 -21M0 -12L9 -21', 1: 'M0 0V-40M-8 -40H8M0 -20L-12 -28M0 -20L12 -28'}[k]
    return ''.join(at(0, 0, 1, L(arm, c, 5), a) for a in range(0, 360, 60)) + dot(0, 0, 5, c)


def snowman(hat, scarf):
    return (C(0, 24, 24, '#fff') + C(0, -12, 18, '#fff') + L('M-20 14L-42 0M20 14L42 0M-36 4l-2 -10M36 4l2 -10', '#A9795A', 3.4) + R(-14, -46, 28, 20, hat) + R(-21, -30, 42, 6, hat)
            + P('M-18 -2Q0 8 18 -2V6Q0 14 -18 6ZM8 6L14 26L4 26L0 8Z', scarf) + dot(-6, -15, 2.8, INK) + dot(6, -15, 2.8, INK) + P('M0 -11L16 -7L0 -5Z', '#F9C78E', 1.8) + dot(0, 20, 3, INK) + dot(0, 32, 3, INK))


def lantern():
    return R(-4, -12, 8, 60, '#8A7A94') + R(-14, 42, 28, 8, '#8A7A94') + dot(0, -26, 30, '#FBE58F', .35) + P('M-13 -12L-17 -38H17L13 -12Z', '#FBE58F') + P('M-20 -38L0 -52L20 -38Z', '#8A7A94')


def gift(a, b):
    return R(-30, -10, 60, 48, a) + R(-35, -20, 70, 14, a) + R(-7, -20, 14, 58, b) + P('M0 -20C-10 -46 -34 -36 -22 -22ZM0 -20C10 -46 34 -36 22 -22Z', b)


def sled():
    return L('M-40 32H30Q48 32 44 14M-24 10V32M18 10V32', '#A9795A', 6) + R(-38, 0, 70, 10, '#F4A3AE') + at(-6, -22, .55, gift('#9CCDF0', '#FBE58F'))


def igloo():
    return P('M-46 34C-46 -40 46 -40 46 34Z', '#E8F5FD') + L('M-42 10H42M-34 -10H34M-20 -24H20M-14 -10V10M14 -10V10M0 -24V-10M-28 10V34M28 10V34') + P('M-14 34V22C-14 6 14 6 14 22V34Z', '#8FB1D0')


def penguin(c):
    return P('M-26 24C-30 -48 30 -48 26 24Q0 48 -26 24Z', '#7C86A8') + P('M-16 26C-20 -26 20 -26 16 26Q0 40 -16 26Z', '#fff') + dot(-7, -10, 3, INK) + dot(7, -10, 3, INK) + P('M-6 -2H6L0 6Z', '#F9C78E', 1.8) + P('M-24 8Q0 18 24 8V15Q0 26 -24 15Z', c) + P('M-18 38h14l-2 7h-14ZM4 38h14l2 7h-14Z', '#F9C78E', 1.8)


def books(rnd):
    s, x = '', -46
    while x < 38:
        w, h = rnd.choice((10, 13, 16)), rnd.randint(58, 92)
        s += R(x, 50 - h, w, h, rnd.choice(RAINBOW + ['#E8B796', '#8FC9BE'])) + L(f'M{x+3} {62-h}h{w-6}M{x+3} {42}h{w-6}', '#fff', 2.4)
        x += w
    return s


def vase(a, b):
    return at(0, -14, .8, flowers(a, b, '#fff')) + P('M-22 10H22C16 24 30 34 18 50H-18C-30 34 -16 24 -22 10Z', '#9CCDF0') + L('M-20 28q10 -8 20 0t20 0', '#fff', 3.4)


def blocks():
    def one(x, y, c, d):
        return R(x, y, 32, 32, c, 2.4, 4) + d
    return (one(-36, 18, '#F4A3AE', C(-20, 34, 8, '#fff', 2)) + one(2, 18, '#9CCDF0', P('M18 25L27 42H9Z', '#fff', 2)) + one(-18, -16, '#FBE58F', R(-9, -7, 14, 14, '#fff', 2)) + P('M-20 -16L-2 -44L16 -16Z', '#A9DDA4'))


def rings_toy():
    return R(-5, -44, 10, 90, '#E7C49A') + ''.join(R(-w, y, 2 * w, 17, c, 2.4, 8) for w, y, c in ((40, 32, '#F4A3AE'), (33, 14, '#F9C78E'), (26, -4, '#A9DDA4'), (19, -22, '#9CCDF0'))) + C(0, -36, 9, '#C3AEEB')


def frame(body, c):
    return R(-42, -42, 84, 84, c, 2.4, 6) + R(-33, -33, 66, 66, '#FFFDF6') + at(0, 0, .58, body)


def lamp():
    return R(-4, -4, 8, 46, '#E7C49A') + P('M-22 50Q0 34 22 50Z', '#E7C49A') + P('M-34 0L-20 -44H20L34 0Z', '#F9C78E') + L('M-24 -14H24', '#fff', 4)


def plant():
    return P('M0 14C-46 8 -40 -30 -34 -34C-14 -26 -4 -6 0 14C-14 -20 -4 -48 4 -50C16 -34 14 -6 0 14C8 -14 30 -30 40 -26C42 -4 24 12 0 14Z', '#A9DDA4') + P('M-24 14H24L17 50H-17Z', '#E8A98C') + L('M-20 26H20', '#fff', 3)


def globe():
    return L('M-6 -40A36 36 0 1 0 34 16', '#C98F62', 6) + C(0, -8, 29, '#9CCDF0') + P('M-16 -26C-4 -34 6 -24 -2 -16C-6 -8 -18 -6 -22 -14ZM4 -6C16 -14 24 -4 18 6C12 14 6 8 4 -6Z', '#A9DDA4', 1.8) + R(-5, 30, 10, 12, '#C98F62') + R(-22, 42, 44, 8, '#C98F62')


# --- Filling a part of the picture ----------------------------------------------------------------------------------

def bag(rnd, items):
    """Endless: every item once in a mixed order, then again. So the same thing never stands beside itself."""
    last = None
    while True:
        order = list(items)
        rnd.shuffle(order)
        if order[0] is last:
            order.append(order.pop(0))
        for item in order:
            last = item
            yield item


def fill(rnd, items, W, y0, y1, step, size, jitter=.16, ground=False, tint=1):
    """Rows of things from y0 to y1, each row half a step aside. ground: they stand upright and grow towards the front."""
    pick, parts = bag(rnd, items), ''
    rows = max(1, round((y1 - y0) / (step * .8)))
    for row in range(rows):
        y = y0 + (row + .5) * (y1 - y0) / rows
        grow = .82 + .36 * row / max(rows - 1, 1) if ground else 1
        n = max(1, round(W / (step * grow)))
        for col in range(-1, n + 1):
            x = (col + (.25 if row % 2 else .75)) * W / n
            turn = rnd.uniform(-4, 4) if ground else rnd.uniform(-14, 14)
            parts += at(x + rnd.uniform(-jitter, jitter) * step, y + rnd.uniform(-jitter, jitter) * step,
                        size / 100 * grow * rnd.uniform(.88, 1.1), next(pick), turn, rnd.random() < .4)
    return parts


def sky_run(a, b, H):
    return f'<defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient></defs><rect width="1100" height="{H}" fill="url(#sky)"/>'


def hill(W, H, y, amp, waves, phase, c, deco=''):
    pts = [(x, y + amp * math.sin(phase + x / W * waves * 2 * math.pi)) for x in range(-20, int(W) + 41, 20)]
    return P(f'M-20 {H+20}L' + 'L'.join(f'{x} {q:.1f}' for x, q in pts) + f'L{W+20} {H+20}Z', c, 2.4, deco)


def village(rnd, W, H):
    s = sky_run('#A9D6F5', '#FCEBD2', H)
    sky = [cloud(), cloud('#FDE9EF'), cloud('#E9F3FD'), hot_balloon(('#F4A3AE', '#FBE58F', '#F4A3AE')), hot_balloon(('#9CCDF0', '#FFFDF6', '#C3AEEB')), hot_balloon(('#A9DDA4', '#F9C78E', '#A9DDA4')),
           kite('#F9C78E', '#F4A3AE'), kite('#C3AEEB', '#9CCDF0'), bird('#9CCDF0'), bird('#F4A3AE'), bird('#FBE58F'), obj('butterfly'), obj('butterfly', 120), obj('sun'), rainbow(), obj('balloon'), obj('balloon_blue'), bee()]
    s += fill(rnd, sky, W, -10, H * .43, 86, 74)
    land = [house('#FFF3DC', '#F4A3AE', '#C98F62'), house('#E3F1FB', '#C3AEEB', '#F4A3AE'), house('#FDE3E0', '#8FC9BE', '#9CCDF0'), house('#FBE9B8', '#E8A98C', '#A9DDA4'), tower('#EFE3F5', '#9CCDF0'), windmill(),
            round_tree('#A9DDA4', '#7DBE7E'), round_tree('#C6E3A0', '#97C274', '#F2838F'), round_tree('#F5C9A0', '#DDA271'), round_tree('#F6BECB', '#DE92A5'), pine('#8CC9A1'), pine('#A5D6BE')]
    s += hill(W, H, H * .40, 14, 1.5, .4, '#D5EDC4') + fill(rnd, land, W, H * .37, H * .62, 80, 86, .08, True)
    near = [flowers('#F4A3AE', '#C3AEEB', '#9CCDF0'), flowers('#FBE58F', '#F4A3AE', '#fff'), bush('#A9DDA4', '#F4A3AE'), bush('#97CFA6', '#FBE58F'), fence(), obj('mushroom'), obj('hedgehog'), obj('snail'), obj('hen'), obj('chick'), obj('tulip'),
            obj('daisy'), obj('ladybug'), obj('strawberry'), obj('bunny'), obj('blossom'), obj('fox'), obj('tulip', 60), obj('deer'), obj('car'), obj('cow'), rock('#D5CFDD'), obj('train')]
    return s + hill(W, H, H * .63, 12, 2, 2, '#B9E2AC') + fill(rnd, near, W, H * .63, H * 1.03, 84, 78, .1, True)


def sea(rnd, W, H):
    s = sky_run('#BDE8F6', '#7FBEE4', H)
    s += ''.join(f'<path d="M{x} -20L{x-90} {H}H{x-10}L{x+50} -20Z" fill="#fff" opacity=".18"/>' for x in range(60, int(W) + 200, 190))
    swim = [fish('#F9C78E', '#F2838F', 0), fish('#FBE58F', '#9CCDF0', 1), fish('#F4A3AE', '#FFFDF6', 2), fish('#C3AEEB', '#F9C78E', 0), fish('#A9DDA4', '#FBE58F', 2), fish('#FFFDF6', '#F9A26C', 2), fish('#8FC9BE', '#C3AEEB', 1),
            obj('fish'), obj('fish', 150), jelly('#F6BECB', '#E88FA4'), jelly('#D6C8F2', '#AE95DC'), bubbles(), bubbles(), turtle(), octopus()]
    s += fill(rnd, swim, W, -10, H * .66, 84, 78)
    s += hill(W, H, H * .68, 12, 1.5, 1, '#FBE3B0')
    floor = [weed('#8FD0A5', '#B5DE9E'), weed('#A7D8B0', '#7FC3A0'), weed('#D9A7C7', '#C3AEEB'), coral('#F6A9A0', '#fff'), coral('#F9C78E', '#fff'), coral('#C3AEEB', '#FBE58F'), shell('#FAD5DC'), shell('#F9D9A8'), seastar('#F9B98E'),
             seastar('#F4A3AE'), rock('#C9BCD8'), rock('#A9BFD0'), crab(), chest(), bubbles()]
    return s + fill(rnd, floor, W, H * .64, H * 1.04, 76, 82, .1, True)


def room(rnd, W, H):
    s = f'<rect width="1100" height="1100" fill="#F3DCC6"/>'
    things = [books(rnd), books(rnd), books(rnd), books(rnd), vase('#F4A3AE', '#C3AEEB'), vase('#FBE58F', '#F4A3AE'), blocks(), rings_toy(), frame(cloud('#CFE6F8'), '#F9C78E'), frame(obj('heart'), '#A9DDA4'), frame(obj('house'), '#9CCDF0'), lamp(),
              plant(), globe(), obj('teddy'), obj('clock'), obj('ball'), obj('train'), obj('car'), obj('rocket'), obj('bunny'), obj('jar'), obj('candle'), obj('dino'), obj('taxi'), obj('cookie'), obj('hen'), obj('apple'), gift('#F4A3AE', '#FBE58F'),
              gift('#C3AEEB', '#fff'), obj('mushroom'), obj('cat'), obj('jacket'), obj('lion'), obj('strawberry')]
    walls = ['#FBE6D3', '#DDEEDB', '#D9EAF7', '#F9DFE4', '#E8E0F5', '#FBF0CC']
    pick, rows = bag(rnd, things), round(H / 96)
    h = H / rows
    for row in range(rows):
        x, y = -rnd.uniform(0, 70), row * h
        while x < W:
            w = rnd.choice((86, 104, 172, 190))
            s += R(x, y, w, h, rnd.choice(walls), 0.1, 0)
            n = 1 if w < 120 else 2
            for i in range(n):
                s += at(x + w * (i + .5) / n, y + h - 50 * .76 - 9, .76, next(pick))
            s += R(x - 4, y, 8, h, '#D9A97E')
            x += w
        s += R(-20, y + h - 9, W + 40, 10, '#E2B78C')
    return s


def winter(rnd, W, H):
    s = sky_run('#8FA4DB', '#F3CFE0', H)
    s += ''.join(L(f'M-20 {y}C{W*.3} {y-70} {W*.6} {y+70} {W+20} {y-30}', c, 26, 'opacity=".45"') for y, c in ((H * .10, '#A9E8D0'), (H * .17, '#C6EFC0'), (H * .25, '#F3C6E4')))
    sky = [flake('#fff', 0), flake('#E3F1FF', 1), flake('#FCEBF4', 0), flake('#D6E6FB', 0), flake('#fff', 1), cloud('#EEF1FC'), cloud('#D9DFF6'), obj('moon'), obj('star'), astro_star('#FCEFB4'), bird('#F4A3AE'), bird('#FFFDF6'), hot_balloon(('#F4A3AE', '#FFFDF6', '#F4A3AE')), comet('#FBE58F')]
    s += fill(rnd, sky, W, -10, H * .43, 80, 72)
    land = [house('#FFF3DC', '#F4A3AE', '#C98F62', True), house('#E3D8F2', '#9CCDF0', '#F4A3AE', True), house('#FDD9CF', '#C3AEEB', '#8FC9BE', True), tower('#DCE6F7', '#A892DC'), pine('#8CC9A1', True), pine('#79B79B', True, True), pine('#A5D6BE', True), pine('#8FBFD0', True),
            tower('#F7E2EC', '#F2A0B4'), igloo()]
    s += hill(W, H, H * .40, 14, 1.5, .4, '#E6EEFB') + fill(rnd, land, W, H * .37, H * .63, 78, 88, .08, True)
    near = [snowman('#7C86A8', '#F4A3AE'), snowman('#C3AEEB', '#A9DDA4'), snowman('#F2A0B4', '#9CCDF0'), lantern(), gift('#F4A3AE', '#FBE58F'), gift('#A9DDA4', '#F4A3AE'), gift('#C3AEEB', '#fff'), sled(), penguin('#F4A3AE'), penguin('#FBE58F'), pine('#8CC9A1', True, True), obj('deer'), obj('bunny'), obj('fox'),
            bush('#DDEBF7', '#F2838F'), obj('candle'), obj('hedgehog'), rock('#C5D0E6'), fence(), igloo()]
    return s + hill(W, H, H * .64, 12, 2, 2, '#F7FAFF') + fill(rnd, near, W, H * .64, H * 1.03, 80, 78, .1, True)


def space(rnd, W, H):
    s = sky_run('#8C93D6', '#E5B4DC', H)
    s += ''.join(f'<ellipse cx="{rnd.uniform(0, W):.0f}" cy="{rnd.uniform(0, H):.0f}" rx="{rnd.uniform(120, 230):.0f}" ry="{rnd.uniform(60, 110):.0f}" fill="{c}" opacity=".4"/>' for c in ('#A9B8F0', '#F0B7CF', '#9FD0EC', '#C7A8EA', '#F3C9B8', '#A8D8DC'))
    s += ''.join(dot(rnd.uniform(0, W), rnd.uniform(0, H), rnd.uniform(1.5, 3.5), '#FFF8DC') for _ in range(260))
    things = [planet('#F9C78E', '#F4A3AE', '#FBE58F'), planet('#9CCDF0', '#A9DDA4'), planet('#C3AEEB', '#E7DCFA', '#A9DDA4'), planet('#F4A3AE', '#FAD5DC'), planet('#A9DDA4', '#FBE58F', '#F4A3AE'), planet('#FBE58F', '#F9C78E'), planet('#8FC9BE', '#C6EDE4', '#F9C78E'), ufo(), ufo(), satellite(), comet('#F9C78E'), comet('#F4A3AE'), comet('#9CCDF0'),
              astro_star('#FCEFB4'), astro_star('#FAD5DC', 5), astro_star('#CDE9F8', 6), obj('rocket'), obj('rocket', 140), obj('moon'), obj('star'), obj('star', 280), rock('#B7B0D0'), rock('#D8B7B0')]
    return s + fill(rnd, things, W, -20, H + 20, 82, 80)


SCENES = {'village': village, 'sea': sea, 'room': room, 'winter': winter, 'space': space}


def main(folder):
    os.makedirs(folder, exist_ok=True)
    for i, (name, draw) in enumerate(SCENES.items()):
        for shape, W, H in (('land', 1024, 768), ('port', 768, 1024)):
            body = draw(random.Random(10 * i + (shape == 'port') + 3), W, H)
            # A thin white veil: the figure in front keeps the strongest colours and lines.
            svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">{body}'
                   f'<rect width="{W}" height="{H}" fill="#fff" opacity=".16"/></svg>')
            with open(os.path.join(folder, f'jigsaw_{name}_{shape}.svg'), 'w', encoding='utf-8') as f:
                f.write(svg)


if __name__ == '__main__':
    main(sys.argv[1])
