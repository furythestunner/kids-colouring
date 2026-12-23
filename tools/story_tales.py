"""Five picture stories for the bookshelf of the Mese game. draw_story.py draws them; see there for the format.

Every story has seven pages: three to colour (2, 4, 6) and four that tell. Things are drawn round their own (0, 0).
"""
import math

from draw_story import (FLOOR, INK, WHITE, area, at, cheek, cloud, colouring, eye, flower, grass, layer, oval, picture, ray, shape,
                        stroke, twinkle, waves)

GIRL, CAT = 'mascot_princess', 'mascot_cat'
WOOD, WOOD2, CREAM = 'D9A877', 'B98660', 'FFF0D2'


def rider(name, x, y, size, flip=False, show=.6):
    """A mascot that sits in something: only the upper part shows."""
    return picture(name, x, y, size, flip, [x, y - 10, size, size * show + 10])


def smile(x, y, w=20, line=5):
    return stroke(f'M{x - w} {y}Q{x} {y + w * .9} {x + w} {y}', line=line)


def frown(x, y, w=14, line=5):
    return stroke(f'M{x - w} {y + 8}Q{x} {y - 6} {x + w} {y + 8}', line=line)


def ground(top, fill, line=3.5):
    """A hill line from the left edge to the right one: top is the path between them."""
    return shape(f'M-400 {top[0]}{top[1]}V1100H-400Z', fill, line)


def moon(x, y, k=1.0):
    return ([{'glow': [x, y, 170 * k]}] + at(x, y, k, shape('M22 -58C-30 -62 -66 -20 -56 28C-46 72 14 84 50 46C4 52 -22 24 -18 -10C-16 -32 0 -50 22 -58Z', 'FFE9A8')))


def sun(x, y, r=62):
    rays = ''
    for i in range(12):
        a = math.pi / 6 * i
        rays += f'M{x + (r + 16) * math.cos(a):.1f} {y + (r + 16) * math.sin(a):.1f}L{x + (r + 34) * math.cos(a):.1f} {y + (r + 34) * math.sin(a):.1f}'
    return stroke(rays, 'F5B64A', 8) + shape(oval(x, y, r, r), 'FBD562')


def pine(x, y, k=1.0, green='8CC9A0', snow=True):
    out = shape('M-12 0H12V34H-12Z', WOOD2)
    for w, top, low in ((78, -92, 6), (62, -146, -48), (44, -196, -104)):
        out += shape(f'M0 {top}Q{w * .4} {low - 34} {w} {low}Q0 {low + 18} {-w} {low}Q{-w * .4} {low - 34} 0 {top}Z', green)
        if snow:
            out += shape(f'M0 {top}Q{w * .2} {top + 22} {w * .42} {top + 42}Q{w * .2} {top + 34} {w * .1} {top + 46}Q{-w * .1} {top + 32} {-w * .24} {top + 46}'
                         f'Q{-w * .3} {top + 34} {-w * .42} {top + 42}Q{-w * .2} {top + 22} 0 {top}Z', WHITE, 3)
    return at(x, y, k, out)


def tree(x, y, k=1.0, green='9FD6A0'):
    out = shape('M-20 -40C-18 0 -24 40 -38 70H38C24 40 18 0 20 -40Z', 'C99468')
    out += shape('M-60 -30C-118 -26 -130 -96 -86 -116C-96 -176 -28 -206 4 -172C44 -206 104 -172 90 -118C132 -96 114 -26 60 -32C36 -8 -34 -8 -60 -30Z', green)
    out += stroke('M-52 -96q14 12 28 0M22 -128q14 12 28 0M8 -64q14 12 28 0', '7DBB84', 4)
    return at(x, y, k, out)


def flakes(spots):
    return [it for x, y, r in spots for it in shape(oval(x, y, r, r), WHITE, 0, alpha=.95)]


SNOW = [(60, 170, 6), (150, 280, 8), (240, 130, 5), (330, 230, 7), (420, 90, 6), (500, 190, 5), (590, 120, 8), (680, 240, 6), (770, 150, 7),
        (850, 290, 5), (960, 210, 8), (100, 400, 5), (385, 340, 5), (640, 350, 6), (915, 400, 6), (-60, 220, 7), (1080, 300, 6), (540, 30, 6)]
STARS = ((120, 170), (230, 110), (350, 190), (470, 70), (930, 190), (985, 330), (600, 150), (70, 320), (800, 230))


def night(x, y, k=.85):
    """The moon and the stars, none of them in its light."""
    return moon(x, y, k) + [it for i, (a, b) in enumerate(STARS) if math.hypot(a - x, b - y) > 130 for it in twinkle(a, b, .09 if i % 2 else .13)]


# --- 1. The cold snowman -----------------------------------------------------------------------------------------------

def snowman(dressed=True, sad=False):
    ice, shade = 'F7FBFF', 'DCEAF7'
    out = stroke('M-84 -6L-160 -58M-136 -42L-166 -30M-140 -45L-146 -78M84 -6L160 -58M136 -42L166 -30M140 -45L146 -78', 'A8754F', 9)
    out += shape(oval(0, 128, 128, 112), ice, 5) + shape('M112 74C150 160 84 246 0 240C70 226 116 160 112 74Z', shade, 0)
    out += shape(oval(0, 0, 92, 82), ice, 5) + shape('M80 -38C106 24 60 82 6 82C54 66 84 20 80 -38Z', shade, 0)
    out += [it for y in (22, 96, 146) for it in shape(oval(0, y, 9, 9), INK, 0)]
    out += shape(oval(0, -112, 84, 76), ice, 5) + shape('M72 -150C98 -88 54 -38 4 -36C50 -52 78 -96 72 -150Z', shade, 0)
    out += eye(-32, -124, 12) + eye(32, -124, 12) + cheek(-52, -96, 13) + cheek(52, -96, 13)
    out += shape('M-6 -112Q26 -108 50 -94Q22 -88 -4 -96Q-14 -104 -6 -112Z', 'F9AE62', 4)
    out += frown(-6, -78) if sad else smile(-6, -80, 18)
    if dressed:
        out += area('h5', 'M34 -46L84 -36L104 62Q82 78 58 70Z', 5)
        out += area('h4', 'M-80 -66Q0 -14 80 -66Q94 -44 84 -24Q0 24 -84 -24Q-94 -44 -80 -66Z', 5)
        out += area('h1', 'M-74 -164C-76 -252 76 -252 74 -164Z', 5)
        out += area('h2', 'M-84 -176H84Q98 -176 98 -162V-152Q98 -138 84 -138H-84Q-98 -138 -98 -152V-162Q-98 -176 -84 -176Z', 5)
        out += area('h3', 'M-28 -240C-46 -254 -28 -284 -8 -274C6 -290 36 -276 28 -256C40 -240 20 -220 4 -228C-8 -218 -26 -224 -28 -240Z', 5)
        out += stroke('M-56 -174V-142M-28 -174V-142M0 -174V-142M28 -174V-142M56 -174V-142', line=2.5, alpha=.45)
        out += stroke('M62 52L66 68M76 50L82 68M90 48L97 62', line=3, alpha=.6)
    return out


def sled():
    """A wooden sled seen from the side; its front is on the right. The riders sit on y = -44."""
    out = stroke('M-130 -8L-142 52M-20 -8L-20 52M96 -8L108 52', INK, 22) + stroke('M-130 -8L-142 52M-20 -8L-20 52M96 -8L108 52', WOOD, 13)
    out += area('d1', 'M-206 44H150C196 44 214 10 196 -22C190 -34 208 -44 218 -32C250 10 216 70 152 70H-206Q-220 70 -220 57T-206 44Z', 5)
    out += area('d2', 'M-196 -34H158Q172 -34 172 -20T158 -6H-196Q-210 -6 -210 -20T-196 -34Z', 5)
    out += area('d3', 'M-176 -66H124Q142 -66 142 -50T124 -34H-176Q-194 -34 -194 -50T-176 -66Z', 5)
    out += area('d4', 'M-206 -34L-228 -128Q-230 -144 -214 -146T-194 -134L-172 -34Z', 5)
    return out + stroke('M-168 -50H-60M-30 -50H112', WHITE, 5, alpha=.6)


def lantern():
    out = stroke('M-34 -118C-34 -178 34 -178 34 -118', line=8)
    out += area('l1', 'M-86 -66Q-60 -114 -24 -120H24Q60 -114 86 -66Q88 -54 76 -54H-76Q-88 -54 -86 -66Z', 5)
    out += area('l2', 'M-66 -54H-26V88H-74Q-86 14 -66 -54Z', 5) + area('l4', 'M66 -54H26V88H74Q86 14 66 -54Z', 5)
    out += area('l3', 'M-26 -54H26V88H-26Z', 5)
    out += area('l5', 'M-84 88H84Q98 88 98 104V116Q98 130 84 130H-84Q-98 130 -98 116V104Q-98 88 -84 88Z', 5)
    out += shape('M0 -26C24 8 26 24 18 42Q0 58 -18 42C-26 24 -22 10 0 -26Z', 'FFF3C4', 4) + shape('M0 14Q12 30 0 42Q-12 30 0 14Z', 'F9AE62', 0)
    return out + stroke('M-60 -36Q-66 8 -62 60', WHITE, 6, alpha=.7)


def cottage(lit=False, snow=False, roof='EF9A8E'):
    glass = 'FFE08A' if lit else 'CFE8FA'
    out = shape('M70 -196H112V-110H70Z', 'D98C7A') + shape('M-130 -90H130V120H-130Z', CREAM)
    out += shape('M-168 -76L-96 -186H96L168 -76Q170 -66 158 -66H-158Q-170 -66 -168 -76Z', roof)
    if snow:
        out += shape('M-168 -76L-96 -186H96L168 -76Q140 -62 122 -84Q100 -58 74 -84Q48 -56 20 -84Q-8 -56 -36 -84Q-64 -56 -88 -84Q-112 -56 -132 -80Q-150 -62 -168 -76Z', WHITE)
        out += shape('M62 -208Q91 -222 120 -208V-190H62Z', WHITE)
    out += shape('M-30 120V26Q-30 -4 0 -4T30 26V120Z', 'C98B62') + shape(oval(17, 66, 5, 5), INK, 0)
    for x in (-84, 84):
        out += shape(f'M{x - 32} -30H{x + 32}V34H{x - 32}Z', glass) + stroke(f'M{x} -30V34M{x - 32} 2H{x + 32}', line=3)
    return out


def snowstory():
    hill = ground((560, 'Q-200 520 0 500Q280 400 560 480T1040 440Q1140 380 1424 440'), 'EEF6FF')
    near = ground((650, 'Q-200 640 -10 610Q420 520 1040 600Q1230 620 1424 610'), WHITE)
    slope = ground((250, 'Q-160 230 40 270Q240 320 400 460T860 600Q1100 640 1424 640'), WHITE)
    dusk = ground((600, 'Q200 520 620 580T1424 560'), 'C9D6F2')
    yard = ground((640, 'Q300 590 700 640T1424 620'), 'DDE6F8')
    return {'id': 'snow', 'title': 'A fázós hóember', 'cover': 4, 'pages': [
        {'say': 'Esik a hó. A hercegnő és a cica egy hóembert talál a dombon. Szegény nagyon fázik! Adjunk rá sapkát és sálat!', 'sky': 'CFE0F5', 'layers': [
            layer(hill, pine(70, 500, .8), pine(960, 470, .9), pine(860, 480, .6), near, shape(oval(520, 664, 130, 16), 'D5E3F3', 0)),
            layer(picture(GIRL, 25, 300, 365), tap=True),
            layer(picture(CAT, 675, 305, 345, flip=True), tap=True),
            layer(at(520, 450, .9, snowman(dressed=False, sad=True)), tap=True),
            layer(flakes(SNOW), move='slow')]},
        colouring('Színezd ki a hóember sapkáját és sálját!', ['h1', 'h2', 'h3', 'h4', 'h5'], at(570, 372, 1.12, snowman()),
                  picture(CAT, 92, 330, 265)),
        {'say': 'De jó meleg! Most már a hóember is nevet. Szeretne lecsúszni a dombról. De mivel? Nézd, valami kilátszik a hóból!', 'sky': 'CFE0F5', 'layers': [
            layer(hill, pine(60, 500, .7), pine(950, 460, .8)),
            layer(at(880, 600, .85, sled(), -24), tap=True),
            layer(near, shape(oval(390, 676, 120, 16), 'D5E3F3', 0)),
            layer(picture(GIRL, -5, 350, 300), tap=True),
            layer(at(400, 462, .9, snowman()), move='bob', tap=True),
            layer(picture(CAT, 545, 350, 280, flip=True), tap=True),
            layer(flakes(SNOW), move='slow')]},
        colouring('Színezd ki a szánkót!', ['d1', 'd2', 'd3', 'd4'], at(600, 485, 1.35, sled()), picture(GIRL, 45, 385, 270)),
        {'say': 'Hujjé! Siklik a szánkó lefelé a dombon. De jaj, közben sötétedni kezd. Hogy találnak haza?', 'sky': 'F6CDBF', 'layers': [
            layer(shape(oval(850, 380, 66, 66), 'FBD562'), ground((470, 'Q300 420 700 500T1424 440'), 'E3E4F6'), pine(900, 540, .9), pine(1010, 560, .7),
                  slope, pine(80, 290, .8), stroke('M120 372Q250 420 330 500M170 350Q290 400 370 480', 'DCE6F5', 7)),
            layer(rider(GIRL, 312, 352, 235) + at(612, 398, .72, snowman()) + rider(CAT, 402, 360, 225) + at(520, 560, 1.12, sled()), move='bob', tap=True),
            layer(shape('M-400 660Q300 630 700 664T1424 700V1100H-400Z', WHITE, 3.5)),
            layer(flakes(SNOW[:12]), move='slow')]},
        colouring('Színezd ki a lámpást, hogy világítson az úton!', ['l1', 'l2', 'l3', 'l4', 'l5'], at(525, 365, 1.75, lantern()),
                  picture(GIRL, 62, 385, 270), picture(CAT, 690, 395, 235, flip=True)),
        {'say': 'A lámpás fényénél mindenki hazatalál. A hóember a ház előtt őrködik egész éjjel. Jó éjszakát, hóember!', 'sky': '6F7FBF', 'layers': [
            layer(night(660, 130), dusk, pine(60, 580, .9, '7FB59A'), pine(980, 570, .8, '7FB59A'), at(270, 520, 1.15, cottage(True, True)), yard,
                  [{'glow': [555, 560, 190]}]),
            layer(at(555, 590, .62, lantern()), tap=True),
            layer(at(760, 462, .88, snowman()), move='slow', tap=True),
            layer(picture(GIRL, 60, 500, 215), tap=True), layer(picture(CAT, 285, 520, 200), tap=True),
            layer(flakes(SNOW), move='slow')]},
    ]}


# --- 2. The wet little rabbit ------------------------------------------------------------------------------------------

def bunny(sad=False, low=False):
    fur, inner = 'E9CDAE', 'F9C6CB'
    out = []
    for m in (-1, 1):
        if sad:
            out += shape(f'M{m * 20} -92C{m * 60} -150 {m * 128} -120 {m * 122} -48C{m * 118} -22 {m * 92} -24 {m * 84} -48C{m * 78} -72 {m * 60} -78 {m * 46} -72Z', fur, 5)
        else:
            out += shape(f'M{m * 12} -88C{m * 0} -170 {m * 20} -226 {m * 44} -224C{m * 74} -220 {m * 72} -140 {m * 54} -78Z', fur, 5)
            out += shape(f'M{m * 27} -100C{m * 20} -160 {m * 30} -196 {m * 42} -196C{m * 56} -190 {m * 54} -136 {m * 44} -98Z', inner, 0)
    if not low:
        out += shape('M-58 20C-76 90 -62 138 0 138S76 90 58 20Z', fur, 5) + shape(oval(0, 92, 34, 38), 'FFF6EA', 0)
        out += shape(oval(-32, 138, 30, 15), fur, 5) + shape(oval(32, 138, 30, 15), fur, 5)
        out += shape('M-54 40C-84 52 -88 84 -70 90C-54 92 -46 72 -44 56Z', fur, 5) + shape('M54 40C84 52 88 84 70 90C54 92 46 72 44 56Z', fur, 5)
    out += shape('M-88 -36C-88 -86 -48 -106 0 -106S88 -86 88 -36C88 14 48 34 0 34S-88 14 -88 -36Z', fur, 5)
    out += eye(-36, -40, 14) + eye(36, -40, 14) + cheek(-58, -12, 14) + cheek(58, -12, 14)
    out += shape('M-9 -22Q0 -28 9 -22Q8 -12 0 -9Q-8 -12 -9 -22Z', 'F08A86', 3)
    return out + (frown(0, 4, 12) if sad else stroke('M0 -9V-2M-16 -2Q-8 10 0 -2Q8 10 16 -2', line=4))


def umbrella():
    """Its handle ends at y = 230; the shade is 440 wide."""
    out = stroke('M0 -140V206C0 246 -54 246 -54 208', INK, 21) + stroke('M0 -140V206C0 246 -54 246 -54 208', 'D9A877', 12)
    out += area('u1', 'M-222 0C-214 -90 -130 -152 0 -156C-76 -124 -112 -66 -114 0Q-168 -36 -222 0Z', 5)
    out += area('u2', 'M-114 0C-112 -66 -76 -124 0 -156V0Q-56 -36 -114 0Z', 5)
    out += area('u3', 'M114 0C112 -66 76 -124 0 -156V0Q56 -36 114 0Z', 5)
    out += area('u4', 'M222 0C214 -90 130 -152 0 -156C76 -124 112 -66 114 0Q168 -36 222 0Z', 5)
    out += shape(oval(0, -164, 11, 13), 'D9A877')
    return out + stroke('M-178 -46Q-150 -98 -98 -122', WHITE, 9, alpha=.7)


def boat(rig=True, hull=True):
    """The deck is at y = 0, the hull goes down to 104."""
    out = []
    if rig:
        out += stroke('M10 -290V6', INK, 19) + stroke('M10 -290V6', WOOD, 10)
        out += area('o5', 'M18 -290L84 -266L18 -240Z', 5)
        out += area('o3', 'M26 -228C96 -196 152 -120 160 -34H26Z', 5) + area('o4', 'M-8 -212C-34 -150 -78 -84 -128 -34H-8Z', 5)
    if not hull:
        return out
    out += area('o1', 'M-236 0H236Q226 60 176 104H-176Q-226 60 -236 0Z', 5)
    out += area('o2', 'M-244 -8H244Q252 24 238 40H-238Q-252 24 -244 -8Z', 5)
    return out + stroke('M-190 72H-60M-30 72H40', WHITE, 6, alpha=.55)


def mushroom(lit=False):
    glass = 'FFE08A' if lit else 'CFE8FA'
    out = area('m3', 'M-104 10C-92 80 -116 130 -132 172Q0 204 132 172C116 130 92 80 104 10Z', 5)
    out += area('m1', 'M-226 26C-232 -104 -128 -190 0 -190S232 -104 226 26Q110 74 0 70T-226 26Z', 5)
    out += [it for x, y, a, b in ((-122, -50, 34, 28), (-6, -116, 40, 30), (118, -58, 32, 27), (16, 0, 30, 22), (-176, 12, 20, 15), (182, 8, 19, 14))
            for it in area('m2', oval(x, y, a, b), 4)]
    out += area('m4', 'M-34 188V124Q-34 88 0 88T34 124V188Q0 194 -34 188Z', 5) + shape(oval(20, 144, 5, 5), INK, 0)
    out += shape(oval(-74, 122, 19, 19), glass) + stroke('M-74 103V141M-93 122H-55', line=3)
    out += shape(oval(74, 122, 19, 19), glass) + stroke('M74 103V141M55 122H93', line=3)
    return out + stroke('M-190 -52Q-168 -116 -104 -150', WHITE, 11, alpha=.7)


def drops(n=0):
    d = ''
    for i in range(46):
        x, y = -120 + (i * 137 + n) % 1260, 20 + (i * 89) % 590
        d += f'M{x} {y}l-7 26'
    return stroke(d, '7FB2E0', 5, alpha=.75)


def reeds(x, y, k=1.0):
    return at(x, y, k, stroke('M0 0Q-6 -60 -2 -112M22 0Q24 -50 34 -88M-22 0Q-30 -40 -40 -66', '6FB07A', 6)
              + shape(oval(-2, -128, 9, 24), 'B98660', 4) + shape(oval(36, -102, 8, 20), 'B98660', 4))


def rainstory():
    back = ground((520, 'Q-200 500 0 470Q300 390 600 460T1040 420Q1120 357 1424 410'), 'BFE0BE')
    near = ground((630, 'Q-200 620 -10 600Q420 520 1040 590Q1230 610 1424 600'), 'A3D3A0')
    meadow = ground((560, 'Q200 480 640 540T1424 520'), 'AEDDA9')
    evening = ground((600, 'Q300 540 700 590T1424 570'), '8FC093')
    bank = shape('M1424 560Q1000 520 850 590Q770 640 800 800H1424Z', 'AEDDA9', 3.5)
    return {'id': 'rain', 'title': 'Az elázott kisnyúl', 'cover': 4, 'pages': [
        {'say': 'Zuhog az eső. Egy kisnyúl ázik a fa alatt, és nem tud hazamenni. Segítsünk neki!', 'sky': 'BBCFE0', 'layers': [
            layer(cloud(190, 170, 1.3, 'E4EAF2'), cloud(560, 130, 1.5, 'D7E0EA'), cloud(870, 200, 1.1, 'E4EAF2'), back, tree(545, 520, 1.55), near,
                  shape(oval(330, 712, 90, 15), '9CC7E6', 3), shape(oval(800, 700, 80, 13), '9CC7E6', 3), grass(120, 730), grass(900, 660)),
            layer(drops()),
            layer(picture(GIRL, 60, 300, 360), tap=True),
            layer(picture(CAT, 665, 320, 340, flip=True), tap=True),
            layer(at(545, 545, .92, bunny(sad=True)), tap=True)]},
        colouring('Színezd ki az esernyőt!', ['u1', 'u2', 'u3', 'u4'], at(585, 330, 1.35, umbrella()), picture(CAT, 40, 350, 260)),
        {'say': 'Az esernyő alatt már senki sem ázik. De nézd, a patak kiöntött! Hogyan jutnak át rajta?', 'sky': 'BBCFE0', 'layers': [
            layer(cloud(170, 170, 1.2, 'E4EAF2'), cloud(700, 140, 1.4, 'D7E0EA'), back, tree(960, 420, .8), waves(520, '8CC3EE', 'C9E4FA'),
                  shape('M-400 560Q200 520 440 580Q590 630 600 1100H-400Z', 'A3D3A0', 3.5), grass(90, 730), reeds(640, 650, .9)),
            layer(drops(60)),
            layer(at(316, 330, 1.36, umbrella()) + picture(GIRL, 10, 368, 295) + at(300, 594, .72, bunny()) + picture(CAT, 345, 405, 265, flip=True),
                  move='bob', tap=True)]},
        colouring('Színezd ki a hajót!', ['o1', 'o2', 'o3', 'o4', 'o5'], at(600, 455, 1.28, boat()), picture(GIRL, 20, 385, 260)),
        {'say': 'A hajó átviszi őket a vízen. Eláll az eső, és kisüt a nap! De melyik a kisnyúl háza?', 'sky': 'CFE9FB', 'layers': [
            layer(sun(860, 215, 56), cloud(190, 230, 1), cloud(620, 130, .7), ground((470, 'Q200 400 560 450T1424 420'), 'CDEBC0'), tree(930, 470, .8), tree(80, 440, .7),
                  waves(540, '8CC3EE', 'C9E4FA')),
            layer(at(480, 540, 1.12, boat(hull=False)) + rider(GIRL, 195, 375, 240, show=.68) + at(445, 512, .7, bunny(low=True)) + rider(CAT, 520, 392, 215, show=.7)
                  + at(480, 540, 1.12, boat(rig=False)), move='bob', tap=True),
            layer(waves(650, '7DB6E6')), layer(reeds(880, 770, 1.1), reeds(120, 775, .9))]},
        colouring('Megérkeztek! Ez a kisnyúl gombaháza. Színezd ki, hogy szép legyen!', ['m1', 'm2', 'm3', 'm4'], at(555, 345, 1.45, mushroom()),
                  picture(CAT, 40, 385, 235)),
        {'say': 'A kisnyúl hazaért, és mindenkit behív a meleg házba. Szép álmokat, kisnyúl!', 'sky': '7F8CCB', 'layers': [
            layer(night(180, 200), ground((560, 'Q200 480 640 540T1424 500'), '7FB08E'), evening,
                  shape('M-400 690Q100 640 300 700Q420 740 380 1100H-400Z', '6C86C9', 3.5)),
            layer([{'glow': [640, 470, 330]}], at(640, 400, 1.2, mushroom(True)), tap=True),
            layer(at(170, 690, .55, boat()), move='slow', tap=True),
            layer(at(935, 575, .62, umbrella(), 24), tap=True),
            layer(picture(GIRL, 330, 465, 215), tap=True), layer(at(640, 648, .62, bunny()), tap=True), layer(picture(CAT, 705, 490, 200, flip=True), tap=True)]},
    ]}


# --- 3. The dragon's birthday ------------------------------------------------------------------------------------------

def dragon(sad=False, blow=False):
    """A baby dragon that sits and looks at us."""
    out = []
    for m in (-1, 1):
        out += area('k3', f'M{m * 74} 30C{m * 110} -60 {m * 196} -96 {m * 236} -70C{m * 220} -44 {m * 226} -16 {m * 232} 4C{m * 204} -2 {m * 186} 14 {m * 178} 34'
                          f'C{m * 156} 24 {m * 134} 36 {m * 122} 60C{m * 106} 52 {m * 88} 60 {m * 78} 74Z', 5)
        out += stroke(f'M{m * 92} 40Q{m * 150} -40 {m * 226} -66M{m * 104} 48Q{m * 160} 6 {m * 222} -2', line=3, alpha=.45)
    out += area('k1', 'M70 150C150 190 226 150 214 84C250 146 214 232 110 214C90 210 72 200 60 190Z', 5)
    out += area('k4', 'M214 84C196 74 200 44 222 34C244 52 246 78 214 84Z', 5)
    out += area('k1', 'M-96 60C-130 150 -90 216 0 216S130 150 96 60Z', 5)
    out += area('k2', 'M-58 60C-80 140 -56 200 0 200S80 140 58 60Z', 5)
    out += stroke('M-64 100Q0 118 64 100M-68 134Q0 152 68 134M-56 168Q0 184 56 168', line=3, alpha=.45)
    for m in (-1, 1):
        out += area('k1', oval(m * 66, 204, 46, 24), 5) + stroke(f'M{m * 54} 210v14M{m * 74} 210v14', line=3.5)
        out += area('k1', f'M{m * 88} 62C{m * 122} 78 {m * 116} 120 {m * 88} 122C{m * 70} 120 {m * 72} 100 {m * 76} 86Z', 5)
        out += area('k4', f'M{m * 54} -148C{m * 58} -196 {m * 84} -216 {m * 104} -214C{m * 106} -184 {m * 100} -150 {m * 84} -130Z', 5)
    for x, y, r in ((-30, -160, -14), (0, -166, 0), (30, -160, 14)):
        out += at(x, y, 1, area('k4', 'M-20 16Q-10 -34 0 -40Q10 -34 20 16Z', 5), r)
    out += area('k1', 'M-120 -50C-124 -122 -70 -160 0 -160S124 -122 120 -50C118 14 66 66 0 66S-118 14 -120 -50Z', 5)
    out += area('k2', 'M-74 8C-74 -26 -38 -38 0 -38S74 -26 74 8C74 38 38 54 0 54S-74 38 -74 8Z', 5)
    out += eye(-56, -66, 20) + eye(56, -66, 20) + cheek(-88, -22, 17) + cheek(88, -22, 17)
    out += shape(oval(-18, -16, 5, 6), INK, 0) + shape(oval(18, -16, 5, 6), INK, 0)
    if blow:
        return out + shape(oval(0, 20, 15, 13), 'D9605F', 5)
    return out + (frown(0, 16, 22, 6) if sad else shape('M-32 8Q0 20 32 8Q24 40 0 40T-32 8Z', 'D9605F', 4.5))


def cake(lit=False):
    """It stands on y = 170."""
    out = shape(oval(0, 166, 226, 26), 'E9F2FA', 5)
    out += area('t1', 'M-186 40H186V140Q186 164 0 166T-186 140Z', 5)
    out += area('t2', 'M-192 36Q-192 8 0 8T192 36V62C192 90 158 90 154 66C148 100 104 100 98 70C92 108 44 108 38 74C30 104 -18 106 -24 74C-32 108 -80 106 -86 72'
                      'C-94 100 -138 98 -142 66C-148 90 -192 88 -192 62Z', 5)
    out += area('t3', 'M-116 -80H116V14Q116 34 0 36T-116 14Z', 5)
    out += area('t4', 'M-122 -84Q-122 -108 0 -108T122 -84V-62C122 -36 90 -36 86 -58C80 -28 42 -28 36 -54C28 -24 -12 -24 -20 -54C-28 -26 -64 -28 -70 -56C-76 -36 -122 -36 -122 -62Z', 5)
    for x, y in ((-68, -96), (0, -88), (68, -96)):
        out += area('t5', f'M{x - 15} {y - 74}H{x + 15}V{y}Q{x} {y + 5} {x - 15} {y}Z', 4.5) + stroke(f'M{x} {y - 74}V{y - 86}', line=4)
        if lit:
            out += [{'glow': [x, y - 106, 56]}]
            out += shape(f'M{x} {y - 134}C{x + 22} {y - 108} {x + 18} {y - 88} {x} {y - 86}C{x - 18} {y - 88} {x - 22} {y - 108} {x} {y - 134}Z', 'F9AE62', 4)
            out += shape(f'M{x} {y - 112}Q{x + 9} {y - 98} {x} {y - 92}Q{x - 9} {y - 98} {x} {y - 112}Z', 'FFF3C4', 0)
    return out


BUNCH = (('f1', -128, -40, 0), ('f2', 128, -40, 0), ('f4', -66, -118, 0), ('f5', 66, -118, 0), ('f3', 0, -20, 0))


def balloons():
    """Five balloons on strings that meet at (0, 250)."""
    out = [it for _, x, y, _ in BUNCH for it in stroke(f'M{x} {y + 74}Q{x * .7} {y + 150} 0 250', line=3.5)]
    for name, x, y, _ in BUNCH:
        out += at(x, y, 1, shape('M0 66L-12 84H12Z', 'F6D7A8', 4.5)
                  + area(name, 'M0 -76C40 -76 62 -46 60 -10C58 26 30 68 0 68S-58 26 -60 -10C-62 -46 -40 -76 0 -76Z', 5)
                  + stroke('M-38 -16Q-36 -44 -16 -54', WHITE, 8, alpha=.75))
    return out


def bunting(y):
    out = stroke(f'M-300 {y - 60}Q512 {y + 130} 1324 {y - 60}', line=4)
    for i, x in enumerate(range(-30, 1100, 94)):
        top = y - 60 + 190 * .5 * (1 - ((x - 512) / 812) ** 2)
        out += shape(f'M{x - 26} {top:.0f}H{x + 26}L{x} {top + 48:.0f}Z', ('F9B9CB', 'FBD562', '9AD493', '79B4EC')[i % 4])
    return out


def mountains(a='C9BFE3', b='B5DDB0'):
    return (shape('M-400 520L-180 300L-40 420L140 210L330 430L470 330L640 480L830 230L1010 420L1150 310L1424 520V1100H-400Z', a, 3.5)
            + shape('M140 210L88 272L122 262L142 288L166 258L196 276ZM830 230L772 292L808 284L832 308L858 280L890 298Z', WHITE, 3.5)
            + ground((560, 'Q200 480 640 540T1424 520'), b))


def table(x, y, w):
    return shape(f'M{x - w} {y}H{x + w}V{y + 34}H{x - w}Z', WOOD) + shape(f'M{x - w + 24} {y + 34}H{x - w + 60}V{y + 170}H{x - w + 24}ZM{x + w - 60} {y + 34}H{x + w - 24}V{y + 170}H{x + w - 60}Z', WOOD2)


def dragonstory():
    near = ground((650, 'Q300 590 700 640T1424 620'), 'A3D3A0')
    return {'id': 'dragon', 'title': 'A szülinapos sárkány', 'cover': 6, 'pages': [
        {'say': 'A hegyen egy kis sárkány ül egyedül. Ma van a születésnapja, és azt hiszi, hogy mindenki elfelejtette. Dehogy felejtettük el!', 'sky': 'CFE5FA', 'layers': [
            layer(cloud(330, 130, .9), cloud(650, 170, .8), mountains(), near, shape(oval(520, 690, 170, 18), '8CC48F', 0), grass(110, 720), grass(900, 700)),
            layer(picture(GIRL, -5, 330, 320), tap=True),
            layer(picture(CAT, 725, 350, 300, flip=True), tap=True),
            layer(at(515, 495, .9, dragon(sad=True)), tap=True)]},
        colouring('Színezd ki a sárkányt, hogy szép legyen az ünnepre!', ['k1', 'k2', 'k3', 'k4'], at(600, 350, 1.26, dragon()), picture(CAT, 40, 360, 255)),
        {'say': 'Milyen szép lett! De mi hiányzik még a születésnaphoz? Bizony, a torta!', 'sky': 'CFE5FA', 'layers': [
            layer(mountains(), bunting(150), near, shape(oval(260, 700, 170, 16), '8CC48F', 0)),
            layer(at(255, 490, .95, dragon()), move='bob', tap=True),
            layer(table(735, 555, 220), shape(oval(735, 553, 120, 15), 'E9F2FA', 4)),
            layer(picture(GIRL, 495, 440, 245), tap=True), layer(picture(CAT, 790, 445, 235, flip=True), tap=True)]},
        colouring('Színezd ki a tortát!', ['t1', 't2', 't3', 't4', 't5'], at(580, 370, 1.4, cake()), picture(GIRL, 20, 385, 260)),
        {'say': 'A sárkány fúj egy egészen picit, és már égnek is a gyertyák! Ilyet csak ő tud.', 'sky': 'F9D9C4', 'layers': [
            layer(mountains('D9BFD9', 'B9D8A6'), bunting(150), ground((650, 'Q300 590 700 640T1424 620'), 'A8CF97'), shape(oval(280, 700, 170, 16), '8DB984', 0)),
            layer(at(280, 480, .98, dragon(blow=True)), tap=True),
            layer(shape('M298 494Q366 440 436 446Q416 464 444 474Q470 464 496 478Q462 488 454 508Q420 502 400 516Q350 522 298 506Z', 'F9AE62')
                  + shape('M326 498Q380 464 418 476Q402 492 372 502Z', 'FFF3C4', 0), move='bob'),
            layer(table(690, 590, 230), at(690, 468, .74, cake(True)), tap=True),
            layer(picture(CAT, 830, 440, 230, flip=True), tap=True)]},
        colouring('Kellenek még lufik is! Színezd ki mindet!', ['f1', 'f2', 'f3', 'f4', 'f5'], at(530, 292, 1.32, balloons()),
                  picture(GIRL, 62, 385, 270), picture(CAT, 730, 395, 235, flip=True)),
        {'say': 'Boldog születésnapot, kis sárkány! Most már soha többé nem lesz egyedül. Vége a mesének!', 'sky': 'CFE5FA', 'layers': [
            layer(mountains(), bunting(140), near, shape(oval(480, 716, 190, 16), '8CC48F', 0)),
            layer(at(165, 330, .82, balloons()), move='slow', tap=True),
            layer(at(480, 470, 1.05, dragon()), move='bob', tap=True),
            layer(picture(GIRL, 60, 440, 280), tap=True),
            layer(table(880, 610, 140), at(880, 517, .54, cake(True)), tap=True),
            layer(picture(CAT, 575, 520, 195, flip=True), tap=True)]},
    ]}


# --- 4. The little engine ----------------------------------------------------------------------------------------------

def wheel(x, y, r):
    return (area('z4', oval(x, y, r, r), 5) + shape(oval(x, y, r * .3, r * .3), CREAM, 4)
            + stroke(f'M{x} {y - r * .84}V{y - r * .4}M{x} {y + r * .84}V{y + r * .4}M{x - r * .84} {y}H{x - r * .4}M{x + r * .84} {y}H{x + r * .4}', line=4))


def engine(sad=False):
    """It looks to the right and stands on y = 122."""
    out = area('z3', 'M86 -76H126L138 -150H74Z', 5) + area('z3', 'M66 -168H146V-146H66Z', 5) + area('z3', 'M4 -80C4 -116 48 -116 48 -80Z', 5)
    out += area('z5', 'M168 60H206L238 110H168Z', 5) + stroke('M188 66L196 106M204 66L218 106', line=3.5)
    out += area('z1', 'M-40 -80H128C186 -80 196 -40 196 0S186 64 128 64H-40Z', 5)
    out += area('z2', 'M-188 -150H-34V74H-188Z', 5) + area('z5', 'M-212 -176H-10V-150H-212Z', 5)
    out += shape('M-160 -124H-64V-52H-160Z', 'CFE8FA', 5) + stroke('M-150 -78L-118 -114', WHITE, 6)
    out += shape('M-206 62H186V84H-206Z', 'B5AEC6', 5)
    out += stroke('M-8 -58Q60 -66 116 -58', WHITE, 8, alpha=.7)
    out += eye(94, -26, 17) + eye(152, -26, 17) + cheek(74, 8, 13) + cheek(176, 8, 12) + (frown(124, 14, 16) if sad else smile(124, 8, 19))
    return out + wheel(-128, 84, 40) + wheel(-24, 92, 30) + wheel(52, 92, 30) + wheel(128, 92, 30)


def wagon():
    return (shape('M-150 -40H150L136 66H-136Z', CREAM, 5) + shape('M-160 -54H160V-34H-160Z', WOOD, 5) + stroke('M-138 14H138', line=3, alpha=.4)
            + stroke('M150 60H200', line=9) + wheel(-84, 88, 34) + wheel(84, 88, 34))


def train(x, y, k):
    """The engine with the two mascots in a wagon behind it; the wheels stand on y."""
    def riders():
        return rider(GIRL, -546, -206, 250, show=.64) + rider(CAT, -412, -198, 238, show=.64)
    return at(x, y - 122 * k, k, riders() + at(-372, 0, 1, wagon()) + engine())


def smoke(x, y, k=1.0):
    return at(x, y, k, shape(oval(0, 0, 20, 17), WHITE) + shape(oval(-34, -34, 28, 23), WHITE) + shape(oval(-84, -70, 38, 30), WHITE))


def rails(y, a=-400, b=1424):
    out = shape(f'M{a} {y}H{b}V{y + 9}H{a}Z', 'B5AEC6', 3.5)
    for x in range(int(a), int(b) - 20, 62):
        out = shape(f'M{x + 8} {y + 9}H{x + 42}V{y + 22}H{x + 8}Z', WOOD2, 3) + out
    return out


def arches(w, h, thick=27, names=('r1', 'r2', 'r3', 'r4', 'r5')):
    """A rainbow with five bands, w wide and h high on the outside, standing on y = 0."""
    out = []
    for i, name in enumerate(names):
        a, b, c, d = w / 2 - i * thick, h - i * thick, w / 2 - (i + 1) * thick, h - (i + 1) * thick
        p, q = .5523 * b, .5523 * d
        out += area(name, f'M{-a} 0C{-a} {-p} {-a * .5523} {-b} 0 {-b}C{a * .5523} {-b} {a} {-p} {a} 0H{c}C{c} {-q} {c * .5523} {-d} 0 {-d}C{-c * .5523} {-d} {-c} {-q} {-c} 0Z', 5)
    return out


def castle():
    """A sand castle that stands on y = 190."""
    def tower(name, x, top, w):
        teeth = f'M{x - w} {top + 24}V{top}H{x - w * .52}V{top + 14}H{x - w * .22}V{top}H{x + w * .22}V{top + 14}H{x + w * .52}V{top}H{x + w}V{top + 24}'
        return area(name, teeth + f'V190H{x - w}Z', 5) + shape(oval(x, top + 66, 11, 16), INK, 0, alpha=.7)
    out = stroke('M0 -112V-206', line=7) + area('q5', 'M4 -206L78 -180L4 -152Z', 5)
    out += tower('q1', 0, -112, 62)
    out += tower('q2', -142, -30, 54) + tower('q2', 142, -30, 54)
    out += area('q3', 'M-100 60H100V190H-100Z', 5) + area('q4', 'M-36 190V134Q-36 98 0 98T36 134V190Z', 5)
    out += stroke('M-78 86h20M58 86h20M-84 160h18M64 156h20M-160 120h18M130 110h18M-150 160h16M146 156h16', line=4, alpha=.4)
    return out + shape('M-236 190Q-216 168 -190 182Q-120 168 0 184T190 182Q216 168 236 190Q120 212 0 210T-236 190Z', 'EBC98B', 5)


def shell(x, y, fill, k=1.0):
    return at(x, y, k, shape('M0 18C-26 14 -34 -14 -18 -24Q-8 -32 0 -28Q8 -32 18 -24C34 -14 26 14 0 18Z', fill) + stroke('M0 14V-20M-6 12L-16 -14M6 12L16 -14', line=2.5, alpha=.6))


def trainstory():
    hills = ground((500, 'Q-200 480 0 450Q260 360 560 450T1040 400Q1130 315 1424 380'), 'CDEBC0')
    near = ground((620, 'H1424'), 'AEDDA9')
    def cliff(a, b):
        return (shape(f'M-400 520H{a}Q{a + 30} 520 {a + 22} 560L{a + 60} 1100H-400Z', 'AEDDA9') + shape(f'M1424 520H{b}Q{b - 30} 520 {b - 22} 560L{b - 60} 1100H1424Z', 'AEDDA9')
                + stroke(f'M{a - 20} 600l-40 60M{a - 80} 640l-30 50M{b + 30} 610l36 58M{b + 90} 640l30 56', '8CC48F', 5))
    sand = ground((640, 'Q300 590 700 630T1424 610'), 'F6DFA9')
    return {'id': 'train', 'title': 'A kismozdony', 'cover': 4, 'pages': [
        {'say': 'A kismozdony a tengerhez szeretne menni. De nincsenek színei, és ezért szégyell elindulni. Segítsünk neki!', 'sky': 'CFE5FA', 'layers': [
            layer(cloud(420, 140, 1), cloud(740, 180, .7), hills, tree(900, 440, .8), near, rails(646), grass(150, 740), flower(330, 730, 'F9B9CB'), flower(800, 735, WHITE)),
            layer(at(545, 524, 1, engine(sad=True)), tap=True),
            layer(picture(GIRL, 45, 330, 320), tap=True),
            layer(picture(CAT, 745, 385, 265, flip=True), tap=True)]},
        colouring('Színezd ki a mozdonyt!', ['z1', 'z2', 'z3', 'z4', 'z5'], at(610, 385, 1.42, engine()), picture(CAT, 20, 370, 245)),
        {'say': 'Zakatol a vonat a dombok között. De állj! Elfogyott a sín, és nincs híd a völgy fölött!', 'sky': 'CFE5FA', 'layers': [
            layer(cloud(250, 170, 1), cloud(760, 180, .8), ground((470, 'Q200 380 560 430T1424 400'), 'CDEBC0'), tree(985, 440, .7), cliff(550, 890), rails(502, -400, 552), rails(502, 900, 1424)),
            layer(smoke(458, 262, .7), move='slow'),
            layer(train(395, 502, .62), tap=True)]},
        colouring('Színezz nekik szivárványhidat!', ['r1', 'r2', 'r3', 'r4', 'r5'], at(590, 575, 1, arches(620, 440, 44)), picture(GIRL, 10, 385, 255)),
        {'say': 'Ez a legszebb híd a világon! A vonat átgurul a szivárványon. És mi az ott, az a nagy kékség? A tenger!', 'sky': 'D9EEFC', 'layers': [
            layer(sun(870, 210, 50), cloud(180, 180, .8), waves(470, '8CC3EE', 'C9E4FA'), cliff(270, 760)),
            layer(at(515, 560, 1, arches(640, 200, 22))),
            layer(smoke(605, 160, .6), move='slow'),
            layer(train(590, 364, .56), tap=True)]},
        colouring('Megérkeztek! Színezd ki a homokvárat!', ['q1', 'q2', 'q3', 'q4', 'q5'], at(545, 335, 1.4, castle()), picture(CAT, 20, 385, 240)),
        {'say': 'Milyen szép nap volt! Lemegy a nap, és a kismozdony elégedetten elalszik a parton. Jó éjszakát!', 'sky': 'F9CDB4', 'layers': [
            layer(shape(oval(560, 470, 84, 84), 'FBD562'), cloud(200, 150, .9, 'FFF1E4'), cloud(760, 190, .7, 'FFF1E4'), at(760, 480, .8, arches(520, 330, 24)),
                  waves(470, '8FB9E6', 'C4DBF5'), sand, shell(440, 735, 'F9B9CB'), shell(620, 705, WHITE, .8), shell(900, 730, 'FBD562', .9)),
            layer(at(250, 512, .92, engine()), tap=True),
            layer(at(740, 545, .74, castle()), tap=True),
            layer(picture(GIRL, 430, 480, 215), tap=True), layer(picture(CAT, 855, 520, 195, flip=True), tap=True)]},
    ]}


# --- 5. The little caterpillar -----------------------------------------------------------------------------------------

def caterpillar(sad=False):
    """It crawls to the left; it stands on y = 70."""
    out = []
    for i, x in enumerate((210, 126, 42, -42)):
        y = (8, -14, -14, 4)[i]
        out += stroke(f'M{x - 18} {y + 46}V74M{x + 18} {y + 46}V74', line=9)
        out += area(f'c{4 - i}', oval(x, y, 58, 56), 5) + stroke(f'M{x - 34} {y - 22}Q{x - 24} {y - 38} {x - 8} {y - 42}', WHITE, 7, alpha=.7)
    out += stroke('M-166 -100Q-176 -150 -204 -160M-124 -104Q-122 -152 -98 -168', line=6) + shape(oval(-208, -162, 12, 12), 'F9AE62') + shape(oval(-94, -170, 12, 12), 'F9AE62')
    out += area('c5', oval(-146, -34, 80, 76), 5)
    out += eye(-176, -46, 15) + eye(-122, -46, 15) + cheek(-200, -16, 14) + cheek(-98, -16, 14)
    return out + (frown(-150, -8, 13) if sad else smile(-150, -12, 16))


def bloom():
    """A big flower; its stem goes down to y = 270."""
    out = stroke('M0 60Q-10 170 4 270', INK, 22) + stroke('M0 60Q-10 170 4 270', '8CC98C', 13)
    out += area('p3', 'M-2 226C-40 150 -120 150 -166 176C-140 232 -60 256 -2 226Z', 5) + area('p3', 'M2 200C40 130 114 124 156 148C136 204 62 230 2 200Z', 5)
    for i in range(6):
        out += at(0, -20, 1, area('p1' if i % 2 else 'p2', 'M-20 -50C-74 -96 -56 -178 0 -178S74 -96 20 -50Z', 5), 60 * i)
    return out + area('p4', oval(0, -20, 60, 60), 5) + eye(-22, -28, 10) + eye(22, -28, 10) + cheek(-36, -8, 9) + cheek(36, -8, 9) + smile(0, -8, 14, 4.5)


def leaf(x, y, k=1.0, turn=0):
    return at(x, y, k, shape('M0 0C40 -70 130 -80 190 -40C150 30 60 50 0 0Z', '9AD493') + stroke('M8 -2Q90 -30 170 -38', '6FB07A', 4), turn)


def cocoon():
    """It hangs from (0, -190)."""
    out = stroke('M0 -190V-140', line=6)
    for name, top, low, a, b in (('c1', -140, -84, 26, 62), ('c2', -84, -24, 62, 78), ('c3', -24, 38, 78, 74), ('c4', 38, 94, 74, 52)):
        out += area(name, f'M{-a} {top}Q0 {top + (22 if a > 30 else -22)} {a} {top}Q{(a + b) / 2 + 10} {(top + low) / 2} {b} {low}Q0 {low + 22} {-b} {low}Q{-(a + b) / 2 - 10} {(top + low) / 2} {-a} {top}Z', 5)
    out += area('c5', 'M-52 94Q0 116 52 94Q44 146 0 156Q-44 146 -52 94Z', 5)
    return out + stroke('M-32 -4Q-20 8 -8 -4M8 -4Q20 8 32 -4', line=5) + smile(0, 14, 9, 4)


def butterfly():
    out = []
    for m in (-1, 1):
        out += area('c1', f'M{m * 14} -20C{m * 40} -150 {m * 170} -214 {m * 232} -156C{m * 270} -96 {m * 190} -4 {m * 14} 10Z', 5)
        out += area('c3', f'M{m * 14} 14C{m * 130} -4 {m * 206} 60 {m * 176} 134C{m * 140} 190 {m * 46} 150 {m * 14} 50Z', 5)
        out += area('v1', oval(m * 158, -118, 42, 38), 4.5) + area('v2', oval(m * 84, -62, 27, 24), 4.5)
        out += area('v3', oval(m * 122, 92, 34, 31), 4.5) + area('v4', oval(m * 66, 48, 20, 18), 4.5)
        out += stroke(f'M{m * 14} -96Q{m * 24} -150 {m * 56} -166', line=6) + shape(oval(m * 60, -168, 11, 11), 'F9AE62')
    out += area('c2', 'M-24 0Q-28 100 0 144Q28 100 24 0Z', 5) + stroke('M-24 40Q0 52 24 40M-22 76Q0 88 22 76', line=3, alpha=.5)
    out += area('c5', oval(0, -44, 54, 56), 5)
    return out + eye(-20, -52, 11) + eye(20, -52, 11) + cheek(-34, -30, 10) + cheek(34, -30, 10) + smile(0, -30, 13, 4.5)


def butterflystory():
    hills = ground((500, 'Q-200 480 0 450Q260 360 560 450T1040 400Q1130 315 1424 380'), 'CDEBC0')
    near = ground((620, 'Q-200 610 -10 590Q420 520 1040 580Q1230 600 1424 590'), 'AEDDA9')
    bits = grass(130, 730) + grass(880, 720) + flower(250, 740, 'F9B9CB') + flower(800, 745, WHITE) + flower(940, 655, 'FBD562')
    return {'id': 'butterfly', 'title': 'A kis hernyó', 'cover': 6, 'pages': [
        {'say': 'A kertben egy kis hernyó álmodozik. Repülni szeretne, mint a madarak! De most még csak éhes. Keressünk neki egy szép virágot!', 'sky': 'CFE5FA', 'layers': [
            layer(cloud(430, 130, 1), cloud(720, 190, .7), hills, near, shape(oval(560, 690, 190, 15), '8CC48F', 0), bits),
            layer(picture(GIRL, 40, 290, 340), tap=True),
            layer(picture(CAT, 700, 300, 320, flip=True), tap=True),
            layer(at(545, 625, .8, caterpillar(sad=True)), tap=True)]},
        colouring('Színezz neki egy szép virágot!', ['p1', 'p2', 'p3', 'p4'], at(560, 275, 1.22, bloom()), picture(CAT, 55, 345, 260)),
        {'say': 'Nyam, de finom volt a levele! A hernyó jóllakott. Csak olyan fehér, mint a hó. Szeretne ő is színes lenni!', 'sky': 'CFE5FA', 'layers': [
            layer(sun(560, 190, 50), cloud(180, 200, .9), hills, near, shape(oval(505, 706, 200, 15), '8CC48F', 0), bits),
            layer(at(845, 440, 1, bloom()), move='slow', tap=True),
            layer(at(505, 636, .88, caterpillar()), tap=True),
            layer(picture(GIRL, 50, 340, 290), tap=True)]},
        colouring('Színezd ki a hernyót!', ['c1', 'c2', 'c3', 'c4', 'c5'], at(600, 430, 1.35, caterpillar()), picture(GIRL, 20, 385, 255)),
        {'say': 'A hernyó elálmosodott, és bebújt a gubójába. Csitt, mélyen alszik! Vajon mi lesz belőle?', 'sky': '7F8CCB', 'layers': [
            layer(night(190, 210), ground((560, 'Q200 480 640 540T1424 500'), '7FB08E'), ground((640, 'Q300 590 700 640T1424 620'), '8FC093')),
            layer(at(850, 470, .8, bloom()), tap=True),
            layer(at(540, 352, 1.15, cocoon()), move='slow', tap=True),
            layer(shape('M-400 60Q200 170 560 120Q760 96 1424 150V110Q800 50 560 78Q240 116 -400 10Z', 'A8754F'), leaf(400, 128, .8, 30), leaf(640, 104, .8, 14), leaf(310, 122, .6, 150)),
            layer(picture(GIRL, 180, 470, 230), tap=True), layer(picture(CAT, 625, 490, 215, flip=True), tap=True)]},
        colouring('Nézd, pillangó lett belőle! Színezd ki a foltokat a szárnyán!', ['c1', 'c2', 'c3', 'c5', 'v1', 'v2', 'v3', 'v4'], at(560, 345, 1.42, butterfly()),
                  picture(CAT, 10, 400, 215)),
        {'say': 'Repül! És pont olyan színes, mint a kis hernyó volt. Szép utat, pillangó!', 'sky': 'CFE5FA', 'layers': [
            layer(sun(170, 210, 50), cloud(820, 240, .9), hills, near, bits),
            layer(at(800, 480, .85, bloom()), move='slow', tap=True),
            layer(at(520, 270, 1, butterfly(), -8), move='bob', tap=True),
            layer(picture(GIRL, 130, 400, 300), tap=True), layer(picture(CAT, 470, 440, 270, flip=True), tap=True)]},
    ]}


TALES = (snowstory, rainstory, dragonstory, trainstory, butterflystory)

# Colours of the book covers on the shelf, and of the preview.
COVERS = {
    'snow': dict(h1='EF7C78', h2='FBD562', h3='FFFFFF', h4='79C9C0', h5='FBD562', d1='79B4EC', d2='F9AE62', d3='EF7C78', d4='F9AE62',
                 l1='B99AE6', l2='F9B9CB', l3='FBD562', l4='F9B9CB', l5='B99AE6'),
    'rain': dict(u1='F9B9CB', u2='FBD562', u3='79C9C0', u4='B99AE6', o1='EF7C78', o2='FBD562', o3='79B4EC', o4='F9B9CB', o5='9AD493',
                 m1='EF7C78', m2='FFFFFF', m3='FBD562', m4='B98660'),
    'dragon': dict(k1='9AD493', k2='FBD562', k3='B99AE6', k4='F9AE62', t1='F9B9CB', t2='FFFFFF', t3='79C9C0', t4='EF7C78', t5='FBD562',
                   f1='EF7C78', f2='79B4EC', f3='FBD562', f4='9AD493', f5='B99AE6'),
    'train': dict(z1='79B4EC', z2='EF7C78', z3='FBD562', z4='F9AE62', z5='B99AE6', r1='EF7C78', r2='F9AE62', r3='FBD562', r4='9AD493', r5='79B4EC',
                  q1='F9B9CB', q2='FBD562', q3='F9AE62', q4='B98660', q5='EF7C78'),
    'butterfly': dict(p1='F9B9CB', p2='EF7C78', p3='9AD493', p4='FBD562', c1='79C9C0', c2='FBD562', c3='F9AE62', c4='F9B9CB', c5='9AD493',
                      v1='FBD562', v2='EF7C78', v3='B99AE6', v4='FFFFFF'),
}
