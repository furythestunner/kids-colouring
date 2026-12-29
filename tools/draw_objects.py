#!/usr/bin/env python3
"""Draws the things of the learning games (obj_*: apple, ladybug, cat, ...) as SVG, in the look of the menu pictures.

Usage: python3 tools/draw_objects.py <out folder>. One 100 x 100 SVG per thing. Render them in a browser with a
transparent background at 320 px and save each as Colouring/Assets.xcassets/<name>.imageset (@2x). The app picks them by
emoji in `ObjectPicture` (Colouring/Screens/ObjectPicture.swift).
"""
import math
import os
import sys

from draw_icons import INK, P, c, g, heart, hi, l, out, p, r, star

P.update(brown=('#D9A273', '#BC8054'), dark=('#8D6A66', '#6E4F50'), aqua=('#B5E6E0', '#86CBC6'), lime=('#CFE8A0', '#A6CC78'))
defs = ''.join(f'<linearGradient id="{k}" x1="0" y1="0" x2="0.35" y2="1"><stop offset=".45" stop-color="{a}"/>'
               f'<stop offset="1" stop-color="{b}"/></linearGradient>' for k, (a, b) in P.items())
W = 3


def e(x, y, rx, ry, f, w=W, t=''):
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="url(#{f})" stroke="{INK}" stroke-width="{w}" {t}/>'


def spot(x, y, rx, ry, col, o=1, t=''):
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{col}" opacity="{o}" {t}/>'


def eye(x, y, s=3.6):
    return spot(x, y, s, s * 1.15, INK) + spot(x + s * .3, y - s * .4, s * .36, s * .36, '#fff')


def face(y=52, dx=13, s=3.6, cheek=8, col='#F58FA0'):
    """Two eyes and two cheeks around the middle of the picture."""
    return (eye(50 - dx, y, s) + eye(50 + dx, y, s)
            + spot(50 - dx - 5, y + cheek, 4.4, 3, col, .6) + spot(50 + dx + 5, y + cheek, 4.4, 3, col, .6))


def smile(x, y, w=6, k=5):
    return l(f'M{x-w} {y}Q{x-w/2} {y+k} {x} {y}Q{x+w/2} {y+k} {x+w} {y}', 2.4)


def grin(x, y, w=8, k=8):
    return l(f'M{x-w} {y}Q{x} {y+k} {x+w} {y}', 2.6)


def nose(x, y, f='#E8788C', w=4.2):
    return f'<path d="M{x-w} {y-2}Q{x} {y-4} {x+w} {y-2}Q{x+w*.6} {y+3} {x} {y+3.6}Q{x-w*.6} {y+3} {x-w} {y-2}Z" fill="{f}"/>'


def both(s):
    """A part and its mirror image."""
    return s + g(s, 'translate(100 0) scale(-1 1)')


def ring(n, rad, fn, a0=0.0):
    return ''.join(fn(50 + rad * math.cos(a0 + i * 2 * math.pi / n), 50 + rad * math.sin(a0 + i * 2 * math.pi / n),
                      math.degrees(a0 + i * 2 * math.pi / n)) for i in range(n))


def arm(d, col):
    """An arm that grows out of the body: filled, but its outline stays open at the shoulder."""
    return f'<path d="{d}" fill="{col}"/>' + l(d, 2.8)


LEAF = 'M0 0C2 -12 14 -17 25 -14C23 -3 12 3 0 0Z'
o = {}

# Fruit and food
o['apple'] = (l('M50 30Q49 18 55 11', 4) + g(p(LEAF, 'grn', W), 'translate(53 23) scale(.95)')
              + p('M50 32C40 23 16 24 13 48C10 72 28 92 40 91C45 91 47 89 50 89C53 89 55 91 60 91C72 92 90 72 87 48C84 24 60 23 50 32Z', 'red', W)
              + hi('M23 50Q24 37 34 34', 4))
o['strawberry'] = (p('M50 92C28 84 12 58 17 42C21 27 40 28 50 32C60 28 79 27 83 42C88 58 72 84 50 92Z', 'red', W)
                   + ''.join(spot(x, y, 1.9, 2.9, '#FFE79A') for x, y in ((30, 50), (43, 46), (57, 46), (70, 50), (36, 63), (50, 60), (64, 63), (43, 75), (57, 75)))
                   + p('M50 34L38 39L36 32L22 33L32 24L28 16L43 21L50 9L57 21L72 16L68 24L78 33L64 32L62 39Z', 'grn', W) + hi('M23 47Q24 41 28 39', 3.4))
o['banana'] = (p('M24 14C26 10 33 10 34 15C36 44 54 66 84 68C91 69 91 76 86 79C56 94 14 74 20 26C20 21 23 18 24 14Z', 'yel', W)
               + l('M27 27C30 54 50 74 80 75', 2.2, '#D9A63F') + spot(28.5, 13.5, 4.4, 3.2, INK) + spot(87, 73.6, 3.2, 4.4, INK) + hi('M27 46Q31 58 39 67', 3.2))
o['cookie'] = (c(50, 50, 39, 'wood', W) + ''.join(f'<path d="M{x-5} {y+3}Q{x-4} {y-5} {x+2} {y-5}Q{x+7} {y-2} {x+4} {y+4}Q{x} {y+7} {x-5} {y+3}Z" fill="#7A4B3A"/>'
               for x, y in ((36, 33), (60, 28), (73, 48), (50, 50), (28, 55), (44, 72), (66, 69))) + spot(48, 36, 1.6, 1.6, '#A8713F') + spot(60, 60, 1.6, 1.6, '#A8713F')
               + spot(36, 64, 1.6, 1.6, '#A8713F') + hi('M18 44Q21 29 32 21', 3.6))
o['cucumber'] = g(r(-44, -15, 88, 30, 15, 'grn', W) + ''.join(l(f'M{x} {y}h6', 3, '#6FB17A') for x, y in ((-26, -5), (-8, 4), (6, -6), (22, 3), (-28, 7), (32, -5)))
                  + hi('M-34 -8H-14', 3.4) + p('M43 -5L50 -7V4L43 4Z', 'lime', W), 'translate(49 51) rotate(-28)')

# Sky and garden
o['star'] = star(50, 54, 44, 'yel', W) + hi('M41 35L36 44', 4)
o['sun'] = (ring(10, 40, lambda x, y, a: g(p('M-6 -6Q9 -4 10 0Q9 4 -6 6Z', 'ora', W), f'translate({x:.1f} {y:.1f}) rotate({a:.0f}) scale(.85)'))
            + c(50, 50, 28, 'yel', W) + face(48, 10, 3.2, 7) + grin(50, 55, 7, 9) + hi('M29 42Q33 32 42 29', 3.2))
o['moon'] = (p('M62 10C38 12 18 30 18 53C18 76 38 92 59 90C68 89 76 86 82 80C56 80 40 62 42 42C43 28 51 17 62 10Z', 'yel', W)
             + hi('M25 52Q26 36 38 26', 3.6) + g(star(0, 0, 9, 'cream', 2.4), 'translate(72 38)') + g(star(0, 0, 6, 'cream', 2.2), 'translate(86 58)'))
o['cloud'] = (p('M24 76C6 76 4 54 20 50C18 32 38 24 48 34C56 20 80 26 78 46C96 48 96 76 76 76Z', 'white', W) + hi('M27 44Q30 37 38 37', 3.6)
              + spot(50, 70, 24, 3, '#CFE2F2', .8))
o['balloon'] = (l('M50 76Q44 84 51 90T49 99', 2.6) + p('M50 73L43 81H57Z', 'red', W) + p('M50 5C71 5 82 21 80 39C78 57 62 74 50 74C38 74 22 57 20 39C18 21 29 5 50 5Z', 'red', W)
                + hi('M30 37Q30 22 41 15', 4.4))
o['balloon_blue'] = o['balloon'].replace('url(#red)', 'url(#blue)')
o['flower'] = ring(5, 25, lambda x, y, a: e(0, 0, 19, 17, 'pink', W, f'transform="translate({x:.1f} {y:.1f}) rotate({a:.0f})"'), -math.pi / 2) + c(50, 50, 14, 'yel', W) + hi('M42 47Q44 42 49 41', 2.8)
o['daisy'] = ring(10, 28, lambda x, y, a: e(0, 0, 17, 8.6, 'yel', W, f'transform="translate({x:.1f} {y:.1f}) rotate({a:.0f})"')) + c(50, 50, 16, 'ora', W) + hi('M41 47Q43 40 49 39', 2.8)
o['tulip'] = (l('M50 48V94', 7) + l('M50 48V94', 2.4, '#8FCB93') + p('M50 92C46 72 34 62 18 60C20 78 32 90 50 92Z', 'grn', W) + p('M50 92C54 74 66 64 82 64C80 80 68 90 50 92Z', 'grn', W)
              + p('M27 12C35 14 38 19 41 24C43 16 46 10 50 6C54 10 57 16 59 24C62 19 65 14 73 12C80 36 72 56 50 56C28 56 20 36 27 12Z', 'pink', W) + hi('M31 24Q29 36 34 44', 3.4))
o['blossom'] = (l('M50 95V14', 3.4) + both(l('M50 80Q32 72 28 50L18 36M50 62Q42 52 41 34L32 20', 2.8)) + both(g(p(LEAF, 'grn', W), 'translate(52 88) scale(1.15)'))
                + ''.join(g(''.join(spot(5.4 * math.cos(k * 1.2566), 5.4 * math.sin(k * 1.2566), 4.6, 4.6, INK) for k in range(5))
                            + ''.join(spot(5.4 * math.cos(k * 1.2566), 5.4 * math.sin(k * 1.2566), 3.1, 3.1, '#FFFDF6') for k in range(5)) + spot(0, 0, 3.2, 3.2, '#F7CB66'), f'translate({x} {y})')
                          for x, y in ((50, 14), (32, 20), (68, 20), (18, 36), (41, 34), (60, 34), (82, 36), (28, 50), (50, 52), (72, 50))))
o['mushroom'] = (p('M36 50H64C62 62 70 72 70 82C70 92 30 92 30 82C30 72 38 62 36 50Z', 'cream', W) + p('M8 52C8 26 28 10 50 10C72 10 92 26 92 52C92 62 8 62 8 52Z', 'red', W)
                 + e(33, 34, 9, 8, 'cream', 0) + e(62, 26, 8, 7, 'cream', 0) + e(74, 46, 7, 6, 'cream', 0) + e(48, 48, 6, 5, 'cream', 0) + e(19, 49, 5, 4.6, 'cream', 0))
o['tree'] = (p('M43 56H57L60 88Q61 93 56 93H44Q39 93 40 88Z', 'brown', W) + p('M30 66C10 68 4 46 20 38C16 18 40 6 52 14C68 4 90 18 82 38C98 48 88 68 70 66C60 74 40 74 30 66Z', 'grn', W)
             + ''.join(c(x, y, 4.6, 'red', 2.2) for x, y in ((32, 50), (52, 32), (68, 52))) + hi('M25 34Q28 22 39 20', 3.6))
o['ladybug'] = (l('M40 20Q36 10 28 8M60 20Q64 10 72 8', 3) + both(l('M20 42Q12 40 8 34M16 58H6M20 72Q12 76 9 83', 3.4)) + p('M30 30C30 8 70 8 70 30Z', 'dark', W)
                + e(50, 58, 35, 34, 'red', W) + l('M50 24V92', 3) + both(spot(32, 48, 6.2, 6.6, INK) + spot(36, 70, 5.4, 5.8, INK)) + spot(50, 34, 6, 5, INK)
                + spot(42, 19, 3, 3.4, '#fff') + spot(58, 19, 3, 3.4, '#fff') + spot(42.4, 19.6, 1.5, 1.8, INK) + spot(57.6, 19.6, 1.5, 1.8, INK) + hi('M20 52Q22 40 30 34', 3.4))
WING = p('M54 46C56 20 78 8 90 16C98 26 90 48 56 50Z', '{a}', W) + p('M55 52C74 50 90 58 87 72C82 88 60 84 54 60Z', '{b}', W) + spot(80, 27, 6, 5, '#fff', .8) + spot(74, 70, 4.6, 4.6, '#fff', .8)
o['butterfly'] = l('M48 28Q44 14 36 12M52 28Q56 14 64 12', 2.8) + both(WING.replace('{a}', 'blue').replace('{b}', 'pur')) + r(45, 26, 10, 54, 5, 'wood', W)
o['snail'] = (p('M8 84C8 76 16 74 20 70C24 62 16 46 14 36C13 24 34 22 34 36C34 50 34 62 46 70H84C94 72 94 86 84 86H14Q8 87 8 84Z', 'wood', W) + l('M18 30Q14 20 10 16M29 29Q32 20 37 17', 3)
              + spot(10, 15, 3.4, 3.4, INK) + spot(37, 16, 3.4, 3.4, INK) + c(62, 50, 28, 'pur', W) + l('M62 50Q62 42 69 43Q78 46 74 57Q67 68 54 63Q42 54 48 40Q55 29 66 30', 3)
              + eye(20, 38, 2.6) + eye(28, 38, 2.6) + grin(24, 45, 3.6, 4) + hi('M40 42Q43 34 49 30', 3))

# Animals
o['fish'] = (p('M70 50C78 34 88 28 95 30C92 42 92 58 95 70C88 72 78 66 70 50Z', 'ora', W) + p('M36 24C44 10 58 12 64 26Z', 'ora', W) + p('M42 74C46 84 56 86 60 74Z', 'ora', W)
             + p('M6 50C14 28 34 20 50 22C64 24 72 38 76 50C72 62 64 76 50 78C34 80 14 72 6 50Z', 'blue', W) + l('M36 26Q46 50 36 75', 2.6) + ''.join(l(f'M{x} {y}q5 5 0 10', 2.4, '#5F9FCF') for x, y in ((50, 34), (62, 40), (50, 54), (60, 56)))
             + eye(24, 44, 3.8) + spot(26, 56, 4, 2.8, '#F58FA0', .6) + l('M10 57Q15 61 19 58', 2.4) + hi('M42 27Q50 26 57 30', 3))
o['chick'] = (l('M40 84V94M34 94H45M60 84V94M55 94H66', 3.4) + p('M46 14Q44 6 50 4Q52 8 51 12Q56 7 59 10Q57 14 54 16Z', 'yel', W)
              + p('M50 12C68 12 74 26 73 38C86 46 88 86 50 87C12 86 14 46 27 38C26 26 32 12 50 12Z', 'yel', W) + both(p('M24 54C14 56 10 66 14 74C24 74 30 68 31 60Z', 'yel', W))
              + face(33, 10, 3.2, 7) + p('M44 38L50 35L56 38L50 45Z', 'ora', 2.4) + hi('M32 30Q34 21 42 18', 3))
o['cat'] = (both(p('M20 46C16 30 16 16 19 10C28 12 38 20 42 26Z', 'ora', W) + p('M24 30C23 24 23 20 24 18C28 20 32 23 34 26Z', 'pink', 0)) + e(50, 56, 37, 32, 'ora', W)
            + both(l('M12 58L2 55M13 65L3 67', 2.4)) + l('M50 25V34M42 27L43 34M58 27L57 34', 3, '#D9813F') + face(54, 15, 3.8) + nose(50, 63) + smile(50, 67) + hi('M20 48Q23 38 31 33', 3))
o['dog'] = (p('M50 16C74 16 84 34 82 54C80 78 66 90 50 90C34 90 20 78 18 54C16 34 26 16 50 16Z', 'wood', W) + both(p('M28 20C14 16 4 30 6 50C8 64 20 64 23 52C24 40 26 30 34 24Z', 'brown', W)) + spot(64, 46, 11, 13, '#C98F62', .55)
            + e(50, 69, 19, 15, 'cream', 0) + face(48, 14, 3.8, 10) + nose(50, 61, INK, 6) + smile(50, 69, 7, 6) + p('M45 74H55V78Q50 86 45 78Z', 'pink', 2.2) + hi('M36 24Q42 20 50 20', 3))
o['bunny'] = (both(p('M44 40C28 30 24 4 34 4C44 4 50 24 49 40Z', 'white', W) + p('M42 32C34 24 31 11 35 11C40 12 44 24 44 32Z', 'pink', 0)) + e(50, 64, 32, 28, 'white', W)
              + face(60, 13, 3.6) + nose(50, 67) + smile(50, 71, 5, 4) + r(46, 75, 8, 7, 2, 'white', 2) + l('M50 75V82', 1.8) + hi('M24 56Q28 46 36 42', 3))
o['mouse'] = (both(c(24, 32, 19, 'grey', W) + c(24, 32, 11, 'pink', 0)) + p('M50 26C72 26 82 44 80 58C78 78 62 90 50 90C38 90 22 78 20 58C18 44 28 26 50 26Z', 'grey', W)
              + both(l('M34 74L18 78M34 70L17 69', 2.2)) + face(54, 13, 3.8) + spot(50, 70, 5.4, 4.6, '#E8788C') + smile(50, 77, 5, 4) + hi('M27 50Q30 38 40 33', 3))
o['lion'] = (ring(12, 34, lambda x, y, a: c(round(x, 1), round(y + 2, 1), 13, 'ora', W)) + c(50, 52, 42, 'ora', 0) + both(c(27, 28, 7, 'yel', W)) + e(50, 54, 28, 26, 'yel', W) + e(50, 65, 13, 10, 'cream', 0)
             + face(50, 12, 3.6) + nose(50, 60, '#9A5A48', 5) + smile(50, 65, 6, 5) + hi('M27 48Q30 39 38 34', 2.8))
o['fox'] = (both(p('M18 44C14 28 16 14 20 8C30 12 38 20 42 28Z', 'ora', W) + p('M22 28C22 22 22 18 23 16C27 18 31 22 33 26Z', 'dark', 0)) + p('M50 22C74 22 90 40 90 52C78 58 66 88 50 90C34 88 22 58 10 52C10 40 26 22 50 22Z', 'ora', W)
            + p('M11 52C24 50 38 54 50 70C62 54 76 50 89 52C78 58 66 87 50 88.6C34 87 22 58 11 52Z', 'cream', 0) + face(48, 14, 3.6, 9) + spot(50, 84, 5.4, 4.4, INK) + hi('M26 38Q32 30 42 27', 3))
o['teddy'] = (both(c(23, 26, 14, 'brown', W) + c(23, 26, 7.4, 'wood', 0)) + e(50, 55, 38, 35, 'brown', W) + e(50, 68, 17, 14, 'cream', 0) + face(50, 15, 3.8, 9) + nose(50, 62, INK, 5) + smile(50, 69) + hi('M19 48Q23 34 34 27', 3.4))
o['horse'] = (both(p('M30 26C26 16 28 8 32 4C40 8 44 16 44 24Z', 'brown', W)) + p('M50 14C68 14 76 28 74 44C73 56 70 66 70 76C70 90 60 94 50 94C40 94 30 90 30 76C30 66 27 56 26 44C24 28 32 14 50 14Z', 'brown', W)
              + e(50, 77, 17, 14, 'wood', 0) + p('M50 6C62 8 62 22 56 36C52 44 46 40 45 34C38 34 36 26 40 20C42 14 46 8 50 6Z', 'dark', W) + eye(35, 48, 3.8) + eye(65, 48, 3.8) + spot(43, 74, 2.4, 3, INK) + spot(57, 74, 2.4, 3, INK) + grin(50, 81, 8, 6)
              + spot(33, 58, 4, 2.8, '#F58FA0', .6) + spot(67, 58, 4, 2.8, '#F58FA0', .6))
o['cow'] = (both(p('M28 22C20 18 18 10 20 6C28 8 34 14 36 20Z', 'cream', W) + p('M24 34C12 26 2 32 3 38C6 48 18 48 26 44Z', 'pink', W)) + p('M50 14C70 14 78 28 76 44C75 56 74 62 74 72C74 88 62 94 50 94C38 94 26 88 26 72C26 62 25 56 24 44C22 28 30 14 50 14Z', 'white', W)
            + f'<path d="M52 16C68 16 75 28 74 44C74 54 66 58 60 52C52 44 50 28 52 16Z" fill="#8D6A66"/>' + e(50, 76, 24, 16, 'pink', W) + eye(37, 46, 3.8) + spot(63, 46, 5.4, 6, '#fff') + eye(63, 46, 3.8) + spot(42, 73, 3, 3.6, INK) + spot(58, 73, 3, 3.6, INK) + grin(50, 82, 8, 5))
o['hen'] = (l('M42 84V95M36 95H48M60 84V95M54 95H66', 3.4) + p('M34 20C30 10 38 6 41 11C44 3 53 5 51 13C58 11 58 20 53 23Z', 'red', W) + p('M34 20C44 14 56 20 57 34C60 44 72 46 78 40C82 32 92 26 95 30C98 58 84 86 54 86C26 86 18 64 22 46C24 38 22 26 34 20Z', 'white', W)
            + p('M46 56C56 50 74 54 76 62C70 76 50 76 46 56Z', 'cream', W) + p('M24 32L10 38L24 43Z', 'ora', W) + p('M24 43C18 46 18 56 24 56C30 56 30 46 27 43Z', 'red', 2.4) + eye(37, 33, 3.6) + spot(40, 42, 4, 2.8, '#F58FA0', .6))
o['zebra'] = (both(p('M28 28C20 20 20 10 24 4C32 8 38 16 40 24Z', 'white', W)) + p('M50 14C68 14 76 28 74 44C73 56 70 66 70 76C70 90 60 94 50 94C40 94 30 90 30 76C30 66 27 56 26 44C24 28 32 14 50 14Z', 'white', W)
              + both(f'<path d="M27 36Q34 34 40 38Q34 40 26.5 42Z M28 56Q36 54 42 60Q35 61 29 62Z M36 18Q42 24 43 32Q36 28 32 21Z" fill="{INK}"/>') + p('M44 6Q50 0 56 6L55 28Q50 34 45 28Z', 'dark', W)
              + e(50, 80, 18, 13, 'dark', 0) + eye(36, 49, 3.8) + eye(64, 49, 3.8) + spot(43, 77, 2.4, 3, INK) + spot(57, 77, 2.4, 3, INK) + l('M43 85Q50 90 57 85', 2.4))
o['giraffe'] = (both(l('M41 24V10', 5) + c(41, 8, 5, 'brown', W) + p('M27 38C14 30 6 34 6 38C10 48 22 48 28 46Z', 'yel', W)) + p('M50 18C68 18 76 30 73 46C71 56 68 64 68 76C68 90 60 94 50 94C40 94 32 90 32 76C32 64 29 56 27 46C24 30 32 18 50 18Z', 'yel', W)
                + ''.join(spot(x, y, a, b, '#D08F4C', .85) for x, y, a, b in ((50, 27, 6, 5), (37, 33, 4.4, 4), (63, 33, 4.4, 4), (50, 60, 4.6, 4), (38, 63, 3, 3.6), (62, 63, 3, 3.6))) + e(50, 80, 18, 13, 'cream', 0)
                + eye(37, 48, 3.8) + eye(63, 48, 3.8) + spot(43, 77, 2.4, 2.8, INK) + spot(57, 77, 2.4, 2.8, INK) + grin(50, 84, 7, 5))
o['deer'] = (both(l('M36 26Q28 16 30 4M31 16Q24 14 20 8', 6.4) + l('M36 26Q28 16 30 4M31 16Q24 14 20 8', 2.4, '#DBA871') + p('M27 40C14 28 4 32 4 38C8 50 22 50 28 48Z', 'brown', W))
             + p('M50 22C70 22 78 36 74 52C71 64 66 72 64 80C62 90 56 94 50 94C44 94 38 90 36 80C34 72 29 64 26 52C22 36 30 22 50 22Z', 'brown', W) + e(50, 82, 12, 10, 'cream', 0) + ''.join(spot(x, y, 2.6, 2.6, '#FFF3DC') for x, y in ((50, 30), (42, 35), (58, 35)))
             + face(54, 14, 4) + spot(50, 78, 5.6, 4.4, INK) + grin(50, 84, 5, 4))
SPINES = [(48 + q * math.cos(math.radians(a)), 74 + q * .96 * math.sin(math.radians(a))) for a, q in
          ((180 + k * 12.5, 45 if k % 2 else 35) for k in range(10))]     # tips and valleys, from the tail to the forehead
o['hedgehog'] = (both(r(29, 80, 13, 14, 5, 'wood', W)) + p('M30 88C20 70 40 40 66 42C76 46 86 62 94 68C98 74 92 78 86 78C82 86 74 88 66 88Z', 'wood', W)
                 + p('M22 88Q12 88 12 80L' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in SPINES) + 'L73 44C60 50 52 64 50 88Z', 'dark', W)
                 + l('M24 66L29 73L34 66M38 52L43 59L48 52M36 77L41 84L46 77', 2.6, '#6B4A48')
                 + eye(70, 60, 3.6) + spot(66, 70, 4.4, 3, '#F58FA0', .6) + spot(94, 70, 4.4, 4, INK) + l('M81 77Q76 79 73 75', 2.4))
o['dino'] = (p('M42 76H52V89H42Z', 'grn', W) + p('M61 76H71V89H61Z', 'grn', W) + p('M14 22C14 10 36 8 40 20C44 34 38 48 48 52C62 46 80 54 86 68C90 76 96 78 97 84C90 88 82 84 78 80V93H68V80H46V93H33V78C24 68 26 52 26 38C18 38 12 32 14 22Z', 'grn', W)
             + ''.join(c(x, y, 3.4, 'lime', 0) for x, y in ((56, 60), (68, 62), (62, 71), (34, 50))) + eye(25, 21, 3.2) + spot(30, 29, 3.6, 2.6, '#F58FA0', .6) + l('M16 29Q20 33 25 32', 2.4) + hi('M33 14Q37 18 37 24', 2.8))
_t = both(c(23, 26, 14, '@', W) + c(23, 26, 7.4, 'cream', 0)) + e(50, 52, 34, 30, '@', W) + e(50, 63, 14, 11, 'cream', 0) + l('M32 50Q36 45 40 50M60 50Q64 45 68 50', 2.8) + spot(29, 58, 5, 3.4, '#F58FA0', .6) + spot(71, 58, 5, 3.4, '#F58FA0', .6) + nose(50, 58, INK, 4.6) + smile(50, 64)
_h = lambda f, t: g(_t.replace('#@', '#' + f), t)
o['hug'] = (p('M12 96C10 74 16 58 28 58H40C52 58 56 74 55 96Z', 'brown', W) + p('M45 96C44 74 48 58 60 58H72C84 58 90 74 88 96Z', 'wood', W)
            + _h('brown', 'translate(1 15) rotate(6 26 27) scale(.52)') + _h('wood', 'translate(47 15) rotate(-6 26 27) scale(.52)')
            + arm('M17 74Q36 92 61 88C70 87 70 76 61 77Q52 79 43 77', '#D9A273') + arm('M69 68Q56 73 44 65.5C35 62 31 72 38 76Q60 88 83 73', '#F2CFA0')
            + g(heart('red', 9, 'translate(-50 -50)'), 'translate(50 11) scale(.2)'))

# Things
o['heart'] = heart('red', W, 'translate(0 0)') + hi('M22 37Q22 26 32 24', 4)
o['ball'] = (c(50, 50, 39, 'white', W) + f'<path d="M50 34L65 45L59 63H41L35 45Z" fill="{INK}" stroke="{INK}" stroke-width="2" stroke-linejoin="round"/>' + l('M50 34V20M65 45L79 40M59 63L68 76M41 63L32 76M35 45L21 40', 3)
             + f'<path d="M39 13Q50 8 61 13L50 21ZM88 42Q90 54 84 66L77 57L79 41ZM12 42Q10 54 16 66L23 57L21 41ZM70 84Q62 89 58 89L62 77L72 75L77 78ZM30 84Q38 89 42 89L38 77L28 75L23 78Z" fill="{INK}"/>' + hi('M20 32Q25 22 34 17', 3.4))
o['car'] = (p('M10 70V56Q10 48 18 47L28 45L36 29Q38 25 43 25H62Q67 25 70 29L79 45Q92 47 92 57V70Q92 75 87 75H15Q10 75 10 70Z', 'red', W) + p('M36 45L42 32H52V45Z', 'blue', W) + p('M57 32H63L71 45H57Z', 'blue', W)
            + ''.join(c(x, 74, 11, 'dark', W) + c(x, 74, 4.6, 'cream', 0) for x in (30, 72)) + r(85, 53, 7, 7, 3, 'yel', 2.4) + r(10, 53, 5, 7, 2.4, 'ora', 2.4) + l('M55 52H60', 2.8) + hi('M20 52H30', 3.4))
o['taxi'] = (o['car'].replace('url(#red)', 'url(#yel)') + ''.join(f'<rect x="{16+i*8}" y="{60+(i%2)*4}" width="8" height="4" fill="{INK}"/>' for i in range(9)) + r(44, 15, 18, 10, 3, 'cream', W)
             + ''.join(c(x, 74, 11, 'dark', W) + c(x, 74, 4.6, 'cream', 0) for x in (30, 72)))
o['rocket'] = g(p('M-8 34H8Q12 46 0 56Q-12 46 -8 34Z', 'ora', W) + p('M-5 36H5Q6 43 0 48Q-6 43 -5 36Z', 'yel', 0)
                + p('M12 10L28 28V40L10 34Z', 'red', W) + p('M-12 10L-28 28V40L-10 34Z', 'red', W)
                + p('M0 -46C16 -34 20 -8 13 36H-13C-20 -8 -16 -34 0 -46Z', 'white', W) + p('M0 -46C8 -40 12.5 -32 14.5 -22H-14.5C-12.5 -32 -8 -40 0 -46Z', 'red', W) + c(0, -4, 8, 'blue', W) + l('M-14 24H14', 3), 'translate(48 47) rotate(28) scale(.95)')
o['train'] = (r(8, 26, 34, 46, 5, 'red', W) + r(15, 34, 20, 17, 3, 'blue', W) + r(4, 19, 42, 9, 4, 'ora', W) + r(42, 42, 44, 30, 8, 'blue', W) + p('M66 42V28L61 18H81L76 28V42Z', 'grey', W) + p('M86 64L96 80H82Z', 'ora', W) + r(4, 70, 84, 9, 4, 'dark', W)
              + ''.join(c(x, 82, q, 'yel', W) + spot(x, 82, 2.4, 2.4, INK) for x, q in ((22, 11), (50, 8), (70, 8))) + c(84, 54, 4, 'yel', 2.4) + c(78, 10, 5, 'white', 2.4) + c(89, 6, 3.6, 'white', 2.2) + hi('M48 49H62', 3.2))
o['road'] = (p('M4 54Q30 40 50 50T96 48V86Q96 94 88 94H12Q4 94 4 86Z', 'grn', W) + p('M45 48H55L82 94H18Z', 'grey', W) + l('M50 54V59M50 66V73M50 81V91', 4.4, '#FFFDF6') + c(74, 24, 12, 'yel', W) + p('M14 38C6 38 6 28 14 27C16 18 30 18 31 27C40 28 38 38 32 38Z', 'white', W)
             + both(l('M16 82V72', 5)) + both(p('M16 74C6 76 6 64 11 62C10 54 22 54 21 62C26 64 26 76 16 74Z', 'lime', 2.4)))
o['hole'] = p('M6 60C6 34 28 28 50 28C72 28 94 34 94 60C94 82 72 88 50 88C28 88 6 82 6 60Z', 'grn', W) + e(50, 58, 30, 18, 'dark', W) + spot(50, 63, 24, 11.5, INK) + ''.join(l(f'M{x} {y}l-4 -9M{x} {y}l1 -11M{x} {y}l6 -8', 3, '#5FA56C') for x, y in ((16, 50), (78, 42), (30, 82), (80, 78)))
o['bed'] = (r(6, 24, 11, 64, 5, 'wood', W) + r(84, 44, 11, 44, 5, 'wood', W) + r(14, 60, 74, 17, 4, 'wood', W) + r(16, 50, 70, 14, 6, 'white', W) + r(18, 40, 26, 14, 7, 'cream', W) + p('M42 62V52Q42 42 52 42H78Q86 42 86 50V66H42Z', 'blue', W)
            + ''.join(g(star(0, 0, 5, 'yel', 0), f'translate({x} {y})') for x, y in ((54, 53), (67, 58), (77, 50))))
o['jacket'] = (both(p('M30 20C18 24 10 42 8 66Q8 71 13 72L24 73L30 48Z', 'blue', W)) + p('M34 16H66L74 24V84Q74 90 68 90H32Q26 90 26 84V24Z', 'blue', W) + p('M35 16Q50 32 65 16L60 11H40Z', 'yel', W) + l('M50 26V89', 3) + both(l('M33 66L42 63', 3)) + r(47, 34, 6, 8, 2, 'yel', 2) + r(26, 82, 48, 9, 4, 'yel', W))
o['shirt'] = (p('M34 14L12 26L4 46L20 54L26 48V84Q26 90 32 90H68Q74 90 74 84V48L80 54L96 46L88 26L66 14Q50 30 34 14Z', 'aqua', W) + p('M34 14L50 28L40 38L30 18Z', 'cream', W) + p('M66 14L50 28L60 38L70 18Z', 'cream', W) + l('M50 28V89', 2.8)
              + ''.join(c(56, y, 2.6, 'white', 1.8) for y in (46, 60, 74)) + r(32, 46, 12, 13, 3, 'cream', 2.4))
o['candle'] = (p('M50 6C60 18 60 28 50 31C40 28 40 18 50 6Z', 'ora', W) + p('M50 17C54 22 54 27 50 28C46 27 46 22 50 17Z', 'yel', 0) + l('M50 31V40', 3) + r(37, 38, 26, 42, 5, 'cream', W) + p('M37 44Q37 38 42 38H58Q63 38 63 44V50Q60 56 57 50Q54 46 51 54Q48 60 45 52Q41 46 37 52Z', 'white', 2.4)
               + p('M16 74H84Q84 92 64 92H36Q16 92 16 74Z', 'yel', W) + l('M84 78Q97 76 92 86Q88 91 78 88', 3.4))
o['bow'] = g(p('M-8 -44C32 -34 32 34 -8 44C12 24 12 -24 -8 -44Z', 'wood', W) + l('M-8 -44L-27 0L-8 44', 2.4) + l('M-27 0H40', 6) + l('M-27 0H40', 1.8, '#DBA871') + p('M36 -8L50 0L36 8Z', 'grey', W) + p('M-4 0L-10 -6.5H-19L-14 0L-19 6.5H-10Z', 'red', W), 'translate(41 54) rotate(-38)')
o['ice'] = (p('M50 10L88 28V70L50 92L12 70V28Z', 'blue', W) + p('M50 11.5L86 28.5L50 46L14 28.5Z', 'white', 0) + l('M13 29L50 47L87 29M50 47V91', 3) + hi('M22 44V60', 4) + hi('M62 58L74 51', 3.4))
o['clock'] = (both(c(27, 20, 12, 'red', W) + l('M26 84L20 93', 5.4)) + l('M50 18V10', 5) + c(50, 54, 36, 'red', W) + c(50, 54, 27, 'white', W) + ''.join(spot(round(50 + 21 * math.cos(k * math.pi / 2), 1), round(54 + 21 * math.sin(k * math.pi / 2), 1), 2.2, 2.2, INK) for k in range(4))
              + l('M50 54V39M50 54L61 60', 4) + spot(50, 54, 3.4, 3.4, INK))
o['jar'] = (p('M26 26H74Q82 32 82 42V82Q82 92 72 92H28Q18 92 18 82V42Q18 32 26 26Z', 'blue', W) + p('M24 34H76Q79 38 79 44V52H21V44Q21 38 24 34Z', 'white', 0, 'opacity=".55"') + r(22, 10, 56, 17, 6, 'yel', W) + hi('M28 46V74', 4.4) + hi('M70 60V70', 3.4) + hi('M30 16H46', 3.2))
o['toilet'] = (r(26, 8, 48, 30, 6, 'white', W) + r(56, 15, 10, 6, 3, 'yel', 2.2) + p('M30 60H70L66 86Q66 92 60 92H40Q34 92 34 86Z', 'white', W) + p('M16 46C16 68 32 76 50 76C68 76 84 68 84 46Z', 'white', W) + e(50, 45, 35, 13, 'white', W) + e(50, 45, 23, 7.4, 'blue', W) + hi('M32 14H46', 3))

# The house of the railway is the picture of the home button.
o['house'] = out['fn_home'][2]

if __name__ == '__main__':
    os.makedirs(sys.argv[1], exist_ok=True)
    for k, body in o.items():
        with open(os.path.join(sys.argv[1], 'obj_' + k + '.svg'), 'w', encoding='utf-8') as f:
            f.write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-2 -2 104 104" width="320" height="320"><defs>{defs}</defs>{body}</svg>')
