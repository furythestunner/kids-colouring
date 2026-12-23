#!/usr/bin/env python3
"""Draws the three empty backgrounds of the sticker scene (scene_*) as SVG, for a lying and for a standing iPad.

Usage: python3 tools/draw_sticker_scene.py <out folder>. It writes scene_<forest|sea|room>_<land|port>.svg (1024 x 768 or
768 x 1024). Render each in a browser at 2x and save it as Colouring/Assets.xcassets/<name>.imageset (@2x).
scene_<name>_thumb (the button, 312 x 216) is the lying picture without its top 60 points, scaled down.
The middle stays free on purpose: the child's own figures go there.
"""
import os
import sys

INK = '#4A2F3A'


def P(d, fill, w=3.5):
    return f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'


def L(d, c=INK, w=4):
    return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'


def at(x, y, s, body):
    return f'<g transform="translate({x} {y}) scale({s})">{body}</g>'


def bg(c):
    return f'<rect width="1024" height="1024" fill="{c}"/>'


def cloud(x, y, s):
    return at(x, y, s, P('M-70 28C-104 28 -108 -14 -72 -16C-70 -52 -22 -62 -4 -36C18 -58 62 -42 58 -10C98 -12 98 28 66 28Z', '#fff', 3.5 / s))


def grass(x, y):
    return L(f'M{x} {y}q-3 -14 -10 -18M{x+7} {y}v-22M{x+14} {y}q3 -14 10 -18', '#6FB07A')


def tree(x, y, s, c, d):
    return at(x, y, s, P('M-26 60C-22 130 -30 200 -52 250H52C30 200 22 130 26 60Z', '#C98F62', 4 / s)
              + P('M-70 90C-150 110 -190 20 -130 -20C-160 -100 -70 -150 -20 -115C30 -170 130 -130 118 -50C190 -20 160 100 80 92C50 125 -30 125 -70 90Z', c, 4 / s)
              + L('M-80 -40q18 16 36 0M20 -70q18 16 36 0M-50 40q18 16 36 0M50 30q18 16 36 0', d, 6))


def pine(x, y, s):
    return at(x, y, s, P('M-16 150V200H16V150Z', '#C98F62', 4 / s)
              + P('M0 -150L62 -40H34L84 60H48L100 156H-100L-48 60H-84L-34 -40H-62Z', '#8CC9A1', 4 / s))


def weed(x, y, s, c):
    return at(x, y, s, P('M-14 0C-40 -60 14 -90 -14 -150C-34 -200 4 -230 0 -270C34 -230 40 -190 22 -146C4 -96 44 -60 16 0Z', c, 4 / s))


# dx(anchor): how far a part moves on the picture; anchor 0 = stays left, 1 = middle, 2 = stays right.
def forest(sky, low, dx):
    return (bg('#CFE8FB') + sky(1, cloud(520, 170, .85) + cloud(760, 235, .6))
            + low(1, P('M-210 440Q60 300 240 336Q400 330 540 385T1040 350L1240 380V790H-210Z', '#D3EEC6'))
            + low(0, pine(262, 250, .62) + pine(352, 285, .45)) + low(2, pine(716, 262, .55))
            + low(1, P('M-210 540Q300 400 620 440T1240 500V790H-210Z', '#B4E0AE'))
            + low(0, tree(60, 300, 1.05, '#9AD493', '#7DBE7E') + grass(250, 580)) + low(2, tree(975, 290, .95, '#A8DCA0', '#86C488') + grass(800, 590))
            + low(1, grass(440, 540) + grass(610, 600)))


def sea(sky, low, dx):
    rays = '<path d="M270 -120L60 1024H260L394 -120ZM566 -120L500 1024H700L656 -120Z" fill="#fff" opacity=".16"/>'
    bubbles = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#fff" fill-opacity=".5" stroke="#fff" stroke-width="3"/>'
                      for x, y, r in ((470, 340, 11), (492, 300, 7), (478, 268, 5), (770, 250, 9), (786, 218, 6)))
    return (bg('#A9DCF3') + sky(1, rays)
            + low(1, '<path d="M-210 500Q200 440 430 500T1240 480V790H-210Z" fill="#8CCBE8"/>' + P('M-210 580Q200 500 560 565T1240 540V790H-210Z', '#FBE3B0'))
            + low(0, weed(56, 615, 1.15, '#8FD0A5') + weed(118, 630, .8, '#A5DCA0')) + low(2, weed(985, 600, 1.2, '#8FD0A5'))
            + low(2, P('M842 600C836 556 800 556 806 520C810 500 830 504 834 524C842 500 838 470 860 468C882 470 872 500 876 526C886 500 910 500 910 524C908 556 880 560 876 600Z', '#F6A9A0'))
            + low(0, P('M196 620C190 582 232 560 262 580C296 572 318 600 306 624Z', '#C9BCD8'))
            + low(1, bubbles + L('M470 612q14 -9 28 0M600 596q14 -9 28 0M690 625q14 -9 28 0', '#E6C587', 5)))


def room(sky, low, dx):
    stripes = ''.join(f'<rect x="{x}" width="52" height="1024" fill="#F8DBC5"/>' for x in range(94, 1024, 150))
    window = (P('M400 130H630V350H400Z', '#BFE1F8', 4) + cloud(478, 215, .42) + L('M515 130V350M400 240H630', '#FFFDF8', 12)
              + L('M394 130H636V350H394Z', '#FFFDF8', 14) + L('M386 122H644V358H386Z')
              + L('M401 137H508V233H401ZM522 137H629V233H522ZM401 247H508V343H401ZM522 247H629V343H522Z', INK, 3)
              + P('M364 108C396 210 392 300 350 372H318V108Z', '#F9B9CB') + P('M666 108C634 210 638 300 680 372H712V108Z', '#F9B9CB')
              + P('M304 96H726V114H304Z', '#C98F62'))
    shelf = (P('M812 300H1040V318H812Z', '#C98F62') + P('M836 220H862V300H836ZM864 232H888V300H864Z', '#9AD493', 3)
             + P('M890 212H920V300H890Z', '#79B4EC', 3) + P('M960 300C930 270 950 236 976 240C1004 236 1020 272 992 300Z', '#FBD562', 3))
    return (bg('#FBE6D3') + stripes + low(1, P('M-210 470H1240V790H-210Z', '#E3B98F') + P('M-210 452H1240V478H-210Z', '#FFFDF8')
                                          + L('M-210 560H1240M160 480V558M520 480V558M860 480V558M330 562V640M700 562V640M160 642V768M520 642V768M860 642V768M-210 640H1240', '#CFA175', 3))
            + low(1, window) + (low(2, shelf) if dx == 0 else '')  # no room beside the window on a standing iPad
            + low(0, P('M-10 330H96Q122 330 122 356V560H-10Z', '#B99AE6') + P('M-10 420H150Q176 420 176 446V560H-10Z', '#D8C6F2'))
            + low(1, f'<ellipse cx="520" cy="590" rx="{330 if dx == 0 else 290}" ry="66" fill="#FFF3DC" stroke="{INK}" stroke-width="3.5"/>'
                     f'<ellipse cx="520" cy="590" rx="{270 if dx == 0 else 232}" ry="48" fill="#A9DCF3"/>'))


SCENES = {'forest': forest, 'sea': sea, 'room': room}


def picture(name, kind):
    """The standing picture is 256 narrower and 256 higher: the ground goes down with the edge, the sides move in."""
    dx, dy, up = (0, 0, 0) if kind == 'land' else (-256, 256, 90)
    move = lambda x, y: lambda anchor, body: f'<g transform="translate({x * anchor / 2} {y})">{body}</g>'
    return SCENES[name](move(dx, up), move(dx, dy), dx)


if __name__ == '__main__':
    os.makedirs(sys.argv[1], exist_ok=True)
    for name in SCENES:
        for kind, (w, h) in {'land': (1024, 768), 'port': (768, 1024)}.items():
            with open(os.path.join(sys.argv[1], f'scene_{name}_{kind}.svg'), 'w', encoding='utf-8') as f:
                f.write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}">{picture(name, kind)}</svg>')
