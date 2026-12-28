"""Seven picture stories for the bookshelf of the Mese game. draw_story.py draws them; see there for the format.

Every story has seven pages: three to colour (2, 4, 6) and four that tell. Things are drawn round their own (0, 0).
"""
import math

from draw_story import (FLOOR, INK, WHITE, area, at, cheek, cloud, colouring, eye, flower, grass, layer, moved, nth, oval, picture, ray, repaint, shape,
                        stroke, twinkle, waves, wears, within, zones)

GIRL, CAT = 'mascot_princess', 'mascot_cat'
WOOD, WOOD2, CREAM = 'D9A877', 'B98660', 'FFF0D2'


def rider(name, x, y, size, flip=False, show=.6):
    """A mascot that sits in something: only the upper part shows."""
    return picture(name, x, y, size, flip, [x, y - 10, size, size * show + 10])


def box(x, y, w, h):
    return f'M{x} {y}H{x + w}V{y + h}H{x}Z'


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
    for i, y in enumerate((94, 144, 194)):
        out += area(nth('h6', i), oval(0, y, 18, 18), 5) if dressed else shape(oval(0, y, 9, 9), INK, 0)
    out += shape(oval(0, -112, 84, 76), ice, 5) + shape('M72 -150C98 -88 54 -38 4 -36C50 -52 78 -96 72 -150Z', shade, 0)
    out += eye(-32, -124, 12) + eye(32, -124, 12) + cheek(-52, -96, 13) + cheek(52, -96, 13)
    out += shape('M-6 -112Q26 -108 50 -94Q22 -88 -4 -96Q-14 -104 -6 -112Z', 'F9AE62', 4)
    out += frown(-6, -78) if sad else smile(-6, -80, 18)
    if dressed:
        for i, m in enumerate((-1, 1)):
            out += area(nth('h7', i), f'M{m * 118} -32C{m * 122} -62 {m * 140} -58 {m * 144} -72C{m * 152} -92 {m * 172} -84 {m * 164} -64C{m * 190} -66 {m * 190} -24 {m * 158} -14Q{m * 138} -8 {m * 118} -32Z', 5)
        out += zones('h5', 'M34 -46L84 -36L112 92Q86 108 60 100Z', ['M20 26L130 12V48L20 62Z', 'M20 62L130 48V130H20Z'])
        out += zones('h4', 'M-80 -66Q0 -14 80 -66Q94 -44 84 -24Q0 24 -84 -24Q-94 -44 -80 -66Z', ['M-30 -90H30V40H-30Z', 'M30 -90H120V40H30Z'])
        out += zones('h1', 'M-74 -164C-76 -252 76 -252 74 -164Z', ['M-26 -300H26V-100H-26Z', 'M26 -300H120V-100H26Z'])
        out += zones('h2', 'M-84 -176H84Q98 -176 98 -162V-152Q98 -138 84 -138H-84Q-98 -138 -98 -152V-162Q-98 -176 -84 -176Z', [box(x, -190, 49, 70) for x in (-49, 0, 49)])
        out += area('h3', 'M-28 -240C-46 -254 -28 -284 -8 -274C6 -290 36 -276 28 -256C40 -240 20 -220 4 -228C-8 -218 -26 -224 -28 -240Z', 5)
    return out


def sled():
    """A wooden sled seen from the side; its front is on the right. The riders sit on y = -44."""
    out = [it for i, (a, b) in enumerate(((-130, -142), (-20, -20), (96, 108)))
           for it in area(nth('d5', i), f'M{a - 15} -12H{a + 15}L{b + 15} 54H{b - 15}Z', 5)]
    out += zones('d1', 'M-206 44H150C196 44 214 10 196 -22C190 -34 208 -44 218 -32C250 10 216 70 152 70H-206Q-220 70 -220 57T-206 44Z', [box(-81, 20, 142, 80), 'M61 100V20H142L146 -90H300V100Z'])
    out += zones('d2', 'M-196 -34H158Q172 -34 172 -20T158 -6H-196Q-210 -6 -210 -20T-196 -34Z', [box(-82, -50, 127, 60), box(45, -50, 160, 60)])
    out += zones('d3', 'M-176 -66H124Q142 -66 142 -50T124 -34H-176Q-194 -34 -194 -50T-176 -66Z', [box(x, -80, 84 if x < 50 else 120, 60) for x in (-110, -26, 58)])
    out += zones('d4', 'M-206 -34L-228 -128Q-230 -144 -214 -146T-194 -134L-172 -34Z', ['M-260 -92L-140 -96V0H-260Z'])
    return out


def lantern():
    out = stroke('M-34 -118C-34 -178 34 -178 34 -118', line=8)
    out += zones('l1', 'M-86 -66Q-60 -114 -24 -120H24Q60 -114 86 -66Q88 -54 76 -54H-76Q-88 -54 -86 -66Z', ['M-24 -140H24L30 -40H-30Z', 'M24 -140H120V-40H30Z'])
    out += zones('l2', 'M-66 -54H-26V88H-74Q-86 14 -66 -54Z', [box(-100, 18, 90, 90)]) + zones('l4', 'M66 -54H26V88H74Q86 14 66 -54Z', [box(10, 18, 90, 90)])
    out += zones('l3', 'M-26 -54H26V88H-26Z', [box(-40, 30, 80, 80)])
    out += zones('l5', 'M-84 88H84Q98 88 98 104V116Q98 130 84 130H-84Q-98 130 -98 116V104Q-98 88 -84 88Z', [box(-33, 70, 66, 80), box(33, 70, 90, 80)])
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
        {'say': 'Puha hópelyhek szállingóztak, amikor a hercegnő és a cica felkaptatott a dombra. A tetején egy hóember álldogált, és vacogott: „Brrr, de hideg van!” „Fázol, hóember?” – kérdezte kedvesen a hercegnő. „Igen, egy kicsit” – bólintott a hóember. „Hoztunk neked sapkát és sálat. Kéred?” – dorombolta a cica, és a hóember boldogan rábólintott.', 'sky': 'CFE0F5', 'layers': [
            layer(hill, pine(70, 500, .8), pine(960, 470, .9), pine(860, 480, .6), near, shape(oval(520, 664, 130, 16), 'D5E3F3', 0)),
            layer(picture(GIRL, 25, 300, 365), tap=True),
            layer(picture(CAT, 675, 305, 345, flip=True), tap=True),
            layer(at(520, 450, .9, snowman(dressed=False, sad=True)), tap=True),
            layer(flakes(SNOW), move='slow')]},
        colouring('Itt a meleg sapka és a puha sál. Színezd ki őket, hogy jó melegen tartsák a hóembert!', at(570, 372, 1.12, snowman()),
                  picture(CAT, 92, 330, 265)),
        {'say': '„Ó, de jó meleg lett!” – mosolygott a hóember, és megpaskolta a puha sálat. „Most már kedvem lenne játszani. Mit szólnátok egy csúszáshoz le a dombról?” A cica körbeszaglászott a hóban. „Nézzétek, ott valami kilátszik a hó alól!” – nyávogta izgatottan. Hát egy szánkó volt!', 'sky': 'CFE0F5', 'layers': [
            layer(hill, pine(60, 500, .7), pine(950, 460, .8)),
            layer(at(880, 600, .85, sled(), -24), tap=True),
            layer(near, shape(oval(390, 676, 120, 16), 'D5E3F3', 0)),
            layer(picture(GIRL, -5, 350, 300), tap=True),
            layer(at(400, 462, .9, snowman()), move='bob', tap=True),
            layer(picture(CAT, 545, 350, 280, flip=True), tap=True),
            layer(flakes(SNOW), move='slow')]},
        colouring('Színezd ki a szánkót, hogy vidáman csússzon le a dombról!', at(600, 485, 1.35, sled()), picture(GIRL, 45, 385, 270)),
        {'say': 'Hujjé! Mind a hárman felültek a szánkóra, és sssss, lesiklottak a dombon. A hó porzott, a cica kacagott, a hercegnő pedig erősen kapaszkodott. Lent a domb alján megálltak: közben lement a nap, és szürkülni kezdett. „Hmm, merre is van a ház?” – kérdezte a hóember. „Semmi baj, ha lassan és együtt megyünk, hazatalálunk” – mondta nyugodtan a hercegnő.', 'sky': 'F6CDBF', 'layers': [
            layer(shape(oval(850, 380, 66, 66), 'FBD562'), ground((470, 'Q300 420 700 500T1424 440'), 'E3E4F6'), pine(900, 540, .9), pine(1010, 560, .7),
                  slope, pine(80, 290, .8), stroke('M120 372Q250 420 330 500M170 350Q290 400 370 480', 'DCE6F5', 7)),
            layer(rider(GIRL, 312, 352, 235) + at(612, 420, .66, snowman()) + rider(CAT, 402, 360, 225) + at(520, 560, 1.12, sled()), move='bob', tap=True),
            layer(shape('M-400 660Q300 630 700 664T1424 700V1100H-400Z', WHITE, 3.5)),
            layer(flakes(SNOW[:12]), move='slow')]},
        colouring('A hercegnő táskájában lapult egy kis lámpás. Színezd ki, hogy fényesen világítson az úton!', at(525, 365, 1.75, lantern()),
                  picture(GIRL, 62, 385, 270), picture(CAT, 690, 395, 235, flip=True)),
        {'say': 'A lámpás meleg fénye megmutatta az utat, és a kis csapat lépésről lépésre hazaért. A ház ablakaiban már világosság égett, a hó pedig csillogott a holdfényben. „Köszönöm, hogy segítettetek, már egyáltalán nem fázom” – mondta a hóember. „Én szeretek kint lenni a hóban, itt maradok a ház előtt, és nézem a csillagokat.” A hercegnő és a cica integettek neki. Jó éjszakát, hóember!', 'sky': '6F7FBF', 'layers': [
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
        ear = shape(f'M{m * 12} -88C{m * 0} -170 {m * 20} -226 {m * 44} -224C{m * 74} -220 {m * 72} -140 {m * 54} -78Z', fur, 5)
        ear += shape(f'M{m * 27} -100C{m * 20} -160 {m * 30} -196 {m * 42} -196C{m * 56} -190 {m * 54} -136 {m * 44} -98Z', inner, 0)
        # A sad rabbit lets its ears hang to the sides.
        out += at(m * 34, -84, 1, at(-m * 34, 84, 1, ear), m * 42 if sad else 0)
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
    hem = ['M-250 -34H-222Q-168 -70 -114 -34Q-56 -70 0 -34Q56 -70 114 -34Q168 -70 222 -34H250V30H-250Z']
    out += zones('u1', 'M-222 0C-214 -90 -130 -152 0 -156C-76 -124 -112 -66 -114 0Q-168 -36 -222 0Z', hem)
    out += zones('u2', 'M-114 0C-112 -66 -76 -124 0 -156V0Q-56 -36 -114 0Z', hem)
    out += zones('u3', 'M114 0C112 -66 76 -124 0 -156V0Q56 -36 114 0Z', hem)
    out += zones('u4', 'M222 0C214 -90 130 -152 0 -156C76 -124 112 -66 114 0Q168 -36 222 0Z', hem)
    for i, x in enumerate((-138, -46, 46, 138)):
        out += area(nth('u5', i), oval(x, -80, 16, 16), 4.5)
    out += area('u6', oval(0, -168, 19, 19), 5)
    return out + stroke('M-186 -70Q-160 -108 -116 -126', WHITE, 8, alpha=.7)


def boat(rig=True, hull=True):
    """The deck is at y = 0, the hull goes down to 104."""
    out = []
    if rig:
        out += stroke('M10 -290V6', INK, 19) + stroke('M10 -290V6', WOOD, 10)
        out += area('o5', 'M18 -290L84 -266L18 -240Z', 5)
        stripes = [box(-200, -150, 400, 58), box(-200, -92, 400, 90)]
        out += zones('o3', 'M26 -228C96 -196 152 -120 160 -34H26Z', stripes) + zones('o4', 'M-8 -212C-34 -150 -78 -84 -128 -34H-8Z', stripes)
    if not hull:
        return out
    out += area('o1', 'M-236 0H236Q226 60 176 104H-176Q-226 60 -236 0Z', 5)
    out += zones('o2', 'M-244 -8H244Q252 24 238 40H-238Q-252 24 -244 -8Z', [box(x, -20, 122 if x < 100 else 170, 80) for x in (-122, 0, 122)])
    for i, x in enumerate((-126, -42, 42, 126)):
        out += area(nth('o6', i), oval(x, 72, 19, 19), 5)
    return out


def mushroom(lit=False):
    out = zones('m3', 'M-104 10C-92 80 -116 130 -132 172Q0 204 132 172C116 130 92 80 104 10Z', ['M-36 0H36V220H-36Z', 'M36 0H160V220H36Z'])
    out += zones('m1', 'M-226 26C-232 -104 -128 -190 0 -190S232 -104 226 26Q110 74 0 70T-226 26Z', ['M-260 0Q-110 46 0 42T260 0V100H-260Z'])
    for i, (x, y, a, b) in enumerate(((-122, -58, 34, 28), (-6, -128, 40, 28), (118, -64, 32, 27), (4, -18, 32, 24), (-184, -16, 19, 18), (186, -18, 19, 18))):
        out += area(nth('m2', i), oval(x, y, a, b), 4)
    out += zones('m4', 'M-34 188V124Q-34 88 0 88T34 124V188Q0 194 -34 188Z', [box(-60, 144, 120, 80)]) + shape(oval(20, 134, 5, 5), INK, 0)
    for i, x in enumerate((-72, 72)):
        out += shape(oval(x, 122, 20, 20), 'FFE08A', 5) if lit else area(nth('m5', i), oval(x, 122, 20, 20), 5)
    return out + stroke('M-196 -66Q-168 -126 -104 -156', WHITE, 11, alpha=.7)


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
        {'say': 'Kipp-kopp, kipp-kopp, kopogott az eső a leveleken. Egy kisnyúl kuporgott a fa alatt, és csöpögött a füléről a víz. „Nem tudok hazamenni, mert csupa víz minden” – szipogta. „Ázni tényleg nem jó, értem, hogy szomorú vagy” – guggolt le mellé a hercegnő. „Gyere, keresünk valamit, ami megvéd az esőtől!” – mondta a cica.', 'sky': 'BBCFE0', 'layers': [
            layer(cloud(190, 170, 1.3, 'E4EAF2'), cloud(560, 130, 1.5, 'D7E0EA'), cloud(870, 200, 1.1, 'E4EAF2'), back, tree(545, 520, 1.55), near,
                  shape(oval(330, 712, 90, 15), '9CC7E6', 3), shape(oval(800, 700, 80, 13), '9CC7E6', 3), grass(120, 730), grass(900, 660)),
            layer(drops()),
            layer(picture(GIRL, 60, 300, 360), tap=True),
            layer(picture(CAT, 665, 320, 340, flip=True), tap=True),
            layer(at(545, 545, .92, bunny(sad=True)), tap=True)]},
        colouring('A cica előhúzott egy nagy esernyőt. Színezd ki vidámra, hogy mindhármukat megvédje az esőtől!', at(585, 330, 1.35, umbrella()), picture(CAT, 40, 350, 260)),
        {'say': 'Most már csak az esernyőn kopogott az eső, alatta mindenki száraz maradt. A kisnyúl megrázta a fülét, és végre elmosolyodott. A patakhoz érve azonban megtorpantak: a sok esőtől kiáradt a víz, és elöntötte az ösvényt. „Itt nem tudunk átlépni” – mondta óvatosan a kisnyúl. „Igazad van, a mély vízbe nem megyünk bele. Keressünk inkább egy hajót!” – felelte a hercegnő.', 'sky': 'BBCFE0', 'layers': [
            layer(cloud(170, 170, 1.2, 'E4EAF2'), cloud(700, 140, 1.4, 'D7E0EA'), back, tree(960, 420, .8), waves(520, '8CC3EE', 'C9E4FA'),
                  shape('M-400 560Q200 520 440 580Q620 630 640 1100H-400Z', 'A3D3A0', 3.5), grass(90, 730), reeds(660, 650, .9)),
            layer(drops(60)),
            layer(at(316, 330, 1.36, umbrella()) + picture(GIRL, 10, 368, 295) + at(300, 594, .72, bunny()) + picture(CAT, 318, 405, 265, flip=True),
                  move='bob', tap=True)]},
        colouring('A parton egy kis vitorlás hajó ringatózott. Színezd ki a hajót, hogy biztonságban átvigyen a vízen!', at(600, 455, 1.28, boat()), picture(GIRL, 20, 385, 260)),
        {'say': 'Lötyi-lötty, ringott a kis hajó a hullámokon, a szél pedig belekapott a vitorlába. Mire átértek a túlpartra, az eső is elállt, és kibújt a nap a felhők mögül. „Nézzétek, mennyi csillogó vízcsepp!” – kiáltott fel a cica. A kisnyúl izgatottan fészkelődött: „Már közel vagyunk, mindjárt megmutatom a házamat!”', 'sky': 'CFE9FB', 'layers': [
            layer(sun(860, 215, 56), cloud(190, 230, 1), cloud(620, 130, .7), ground((470, 'Q200 400 560 450T1424 420'), 'CDEBC0'), tree(930, 470, .8), tree(80, 440, .7),
                  waves(540, '8CC3EE', 'C9E4FA')),
            layer(at(480, 540, 1.12, boat(hull=False)) + rider(GIRL, 195, 375, 240, show=.68) + at(445, 512, .7, bunny(low=True)) + rider(CAT, 520, 392, 215, show=.7)
                  + at(480, 540, 1.12, boat(rig=False)), move='bob', tap=True),
            layer(waves(650, '7DB6E6')), layer(reeds(880, 770, 1.1), reeds(120, 775, .9))]},
        colouring('Megérkeztek! Itt lakik a kisnyúl, egy gombaházban. Színezd ki, hogy vidám és barátságos legyen!', at(555, 345, 1.45, mushroom()),
                  picture(CAT, 40, 385, 235)),
        {'say': 'Este lett, a felhők elvonultak, és kigyúltak a csillagok. A kisnyúl kinyitotta a gombaház ajtaját, és meleg szállt ki belőle. „Bejönnétek egy kicsit megmelegedni?” – kérdezte. A hercegnő és a cica örömmel bólintott, az esernyőt pedig az ajtó mellé támasztották. Szép álmokat, kisnyúl!', 'sky': '7F8CCB', 'layers': [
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
    for n, m in enumerate((-1, 1)):
        out += zones(nth('k3', 2 * n), f'M{m * 74} 30C{m * 110} -60 {m * 196} -96 {m * 236} -70C{m * 220} -44 {m * 226} -16 {m * 232} 4C{m * 204} -2 {m * 186} 14 {m * 178} 34'
                          f'C{m * 156} 24 {m * 134} 36 {m * 122} 60C{m * 106} 52 {m * 88} 60 {m * 78} 74Z', [])
        wing = out[-2]['d']
        out[-1:] = [{**area(nth('k3', 2 * n + 1), f'M{m * 60} 40Q{m * 150} -34 {m * 250} -30V120H{m * 60}Z', 5)[0], 'within': wing}, out[-1]]
    out += area('k1b', 'M70 150C150 190 226 150 214 84C250 146 214 232 110 214C90 210 72 200 60 190Z', 5)
    out += area('k4f', 'M214 84C196 74 200 44 222 34C244 52 246 78 214 84Z', 5)
    body = 'M-96 60C-130 150 -90 216 0 216S130 150 96 60Z'  # the belly lies on its middle, so its two sides are two zones
    out += area('k1', body, 5) + within(body, area('k1h', box(0, 40, 200, 200), 5)) + stroke(body, line=5)
    out += zones('k2', 'M-58 60C-84 150 -60 218 0 218S84 150 58 60Z', ['M-90 104Q0 122 90 104V230H-90Z', 'M-90 146Q0 164 90 146V230H-90Z'])
    for n, m in enumerate((-1, 1)):
        out += area(nth('k1', 2 + n), oval(m * 66, 204, 46, 24), 5) + stroke(f'M{m * 54} 210v14M{m * 74} 210v14', line=3.5)
        out += area(nth('k1', 4 + n), f'M{m * 56} 50C{m * 100} 44 {m * 132} 92 {m * 112} 122C{m * 98} 138 {m * 76} 124 {m * 74} 100Q{m * 74} 78 {m * 56} 74Z', 5)
        out += area(nth('k4', n), f'M{m * 54} -148C{m * 58} -196 {m * 84} -216 {m * 104} -214C{m * 106} -184 {m * 100} -150 {m * 84} -130Z', 5)
    for n, (x, y, r) in enumerate(((-30, -160, -14), (0, -166, 0), (30, -160, 14)), 2):
        out += at(x, y, 1, area(nth('k4', n), 'M-20 16Q-10 -34 0 -40Q10 -34 20 16Z', 5), r)
    out += area('k1g', 'M-120 -50C-124 -122 -70 -160 0 -160S124 -122 120 -50C118 14 66 66 0 66S-118 14 -120 -50Z', 5)
    out += area('k2d', 'M-74 8C-74 -26 -38 -38 0 -38S74 -26 74 8C74 38 38 54 0 54S-74 38 -74 8Z', 5)
    out += eye(-56, -66, 20) + eye(56, -66, 20) + cheek(-88, -22, 17) + cheek(88, -22, 17)
    out += shape(oval(-18, -16, 5, 6), INK, 0) + shape(oval(18, -16, 5, 6), INK, 0)
    if blow:
        return out + shape(oval(0, 20, 15, 13), 'D9605F', 5)
    return out + (frown(0, 16, 22, 6) if sad else shape('M-32 8Q0 20 32 8Q24 40 0 40T-32 8Z', 'D9605F', 4.5))


def cake(lit=False):
    """It stands on y = 170."""
    out = area('t8', oval(0, 168, 232, 34), 5)
    out += area('t1', 'M-186 40H186V140Q186 164 0 166T-186 140Z', 5)
    out += area('t2', 'M-192 36Q-192 8 0 8T192 36V62C192 90 158 90 154 66C148 100 104 100 98 70C92 108 44 108 38 74C30 104 -18 106 -24 74C-32 108 -80 106 -86 72'
                      'C-94 100 -138 98 -142 66C-148 90 -192 88 -192 62Z', 5)
    for i, x in enumerate((-130, -65, 0, 65, 130)):
        out += area(nth('t6', i), oval(x, 132, 18, 17), 4.5)
    out += area('t3', 'M-116 -80H116V14Q116 34 0 36T-116 14Z', 5)
    out += area('t4', 'M-122 -84Q-122 -108 0 -108T122 -84V-62C122 -36 90 -36 86 -58C80 -28 42 -28 36 -54C28 -24 -12 -24 -20 -54C-28 -26 -64 -28 -70 -56C-76 -36 -122 -36 -122 -62Z', 5)
    for i, x in enumerate((-70, 0, 70)):
        out += area(nth('t7', i), oval(x, -8, 17, 16), 4.5)
    for i, (x, y) in enumerate(((-68, -96), (0, -88), (68, -96))):
        out += area(nth('t5', i), f'M{x - 15} {y - 74}H{x + 15}V{y}Q{x} {y + 5} {x - 15} {y}Z', 4.5) + stroke(f'M{x} {y - 74}V{y - 86}', line=4)
        if lit:
            out += [{'glow': [x, y - 106, 56]}]
            out += shape(f'M{x} {y - 134}C{x + 22} {y - 108} {x + 18} {y - 88} {x} {y - 86}C{x - 18} {y - 88} {x - 22} {y - 108} {x} {y - 134}Z', 'F9AE62', 4)
            out += shape(f'M{x} {y - 112}Q{x + 9} {y - 98} {x} {y - 92}Q{x - 9} {y - 98} {x} {y - 112}Z', 'FFF3C4', 0)
    return out


BUNCH = (('f1', -128, -40, 0), ('f2', 128, -40, 0), ('f4', -66, -118, 0), ('f5', 66, -118, 0), ('f3', 0, -20, 0))

BALLOON_CUTS = {'f1': ['M-80 -14Q0 10 80 -14V80H-80Z', 'M-80 22Q0 46 80 22V80H-80Z'], 'f2': ['M-80 -14Q0 10 80 -14V80H-80Z', 'M-80 22Q0 46 80 22V80H-80Z'],
                'f3': ['M-80 30Q0 52 80 30V80H-80Z', 'M0 12C-48 -20 -32 -54 0 -32C32 -54 48 -20 0 12Z'],
                'f4': ['M-80 -40Q0 -20 80 -40V80H-80Z', 'M-80 -6Q0 14 80 -6V80H-80Z'], 'f5': ['M-80 -40Q0 -20 80 -40V80H-80Z', 'M-80 -6Q0 14 80 -6V80H-80Z']}


def balloons():
    """Five balloons on strings that meet at (0, 250)."""
    out = [it for _, x, y, _ in BUNCH for it in stroke(f'M{x} {y + 74}Q{x * .7} {y + 150} 0 250', line=3.5)]
    out += (shape('M0 250C-22 232 -34 262 -14 262Z', 'EF7C78', 3) + shape('M0 250C22 232 34 262 14 262Z', 'EF7C78', 3)
            + shape(oval(0, 252, 7, 7), 'EF7C78', 3))  # the bow that ties the strings
    for name, x, y, _ in BUNCH:
        out += at(x, y, 1, shape('M0 66L-12 84H12Z', 'F6D7A8', 4.5)
                  + zones(name, 'M0 -76C40 -76 62 -46 60 -10C58 26 30 68 0 68S-58 26 -60 -10C-62 -46 -40 -76 0 -76Z', BALLOON_CUTS[name])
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
        {'say': 'Fent a hegyen egy kis sárkány üldögélt, és lógatta az orrát. Ma volt a születésnapja, de még senki sem köszöntötte fel. „Talán elfelejtették” – sóhajtotta. Ekkor felbukkant a hercegnő és a cica. „Boldog születésnapot, kis sárkány! Dehogy felejtettük el, meglepetést hoztunk neked!”', 'sky': 'CFE5FA', 'layers': [
            layer(cloud(330, 130, .9), cloud(650, 170, .8), mountains(), near, shape(oval(520, 690, 170, 18), '8CC48F', 0), grass(110, 720), grass(900, 700)),
            layer(picture(GIRL, -5, 330, 320), tap=True),
            layer(picture(CAT, 725, 350, 300, flip=True), tap=True),
            layer(at(515, 495, .9, dragon(sad=True)), tap=True)]},
        colouring('Az ünnepre a kis sárkány is ünneplőbe öltözik. Színezd ki, milyen színekben ünnepeljen?', at(600, 350, 1.26, dragon()), picture(CAT, 40, 360, 255)),
        {'say': '„Hű, de ünneplős lettem!” – forgott körbe boldogan a sárkány, és a szárnya is megrebbent. A cica közben színes zászlókat akasztott fel, a hercegnő pedig egy asztalt hozott a fűre. „Már csak egy dolog hiányzik” – mondta mosolyogva a hercegnő. „Mi lehet az?” – kérdezte kíváncsian a kis sárkány. Bizony, a torta!', 'sky': 'CFE5FA', 'layers': [
            layer(mountains(), bunting(150), near, shape(oval(260, 700, 170, 16), '8CC48F', 0)),
            layer(at(255, 490, .95, dragon()), move='bob', tap=True),
            layer(table(735, 555, 220), shape(oval(735, 553, 120, 15), 'E9F2FA', 4)),
            layer(picture(GIRL, 495, 440, 245), tap=True), layer(picture(CAT, 790, 445, 235, flip=True), tap=True)]},
        colouring('Itt a szülinapi torta három gyertyával! Színezd ki, milyen finom legyen?', at(580, 370, 1.4, cake()), picture(GIRL, 20, 385, 260)),
        {'say': 'Ott állt a torta az asztalon, de a gyertyák még nem égtek. „Én segíthetek!” – mondta a kis sárkány, és nagyon óvatosan, egészen picit fújt. Pfff! Egy apró láng táncolt elő, és meggyújtotta mind a három gyertyát. „Milyen óvatosan csináltad!” – tapsolt a cica. Ilyet csak egy sárkány tud!', 'sky': 'F9D9C4', 'layers': [
            layer(mountains('D9BFD9', 'B9D8A6'), bunting(150), ground((650, 'Q300 590 700 640T1424 620'), 'A8CF97'), shape(oval(280, 700, 170, 16), '8DB984', 0)),
            layer(at(280, 480, .98, dragon(blow=True)), tap=True),
            layer(shape('M298 494Q366 440 436 446Q416 464 444 474Q470 464 496 478Q462 488 454 508Q420 502 400 516Q350 522 298 506Z', 'F9AE62')
                  + shape('M326 498Q380 464 418 476Q402 492 372 502Z', 'FFF3C4', 0), move='bob'),
            layer(table(690, 590, 230), at(690, 468, .74, cake(True)), tap=True),
            layer(picture(CAT, 830, 440, 230, flip=True), tap=True)]},
        colouring('Egy szülinapra lufik is kellenek! Színezd ki mindet, ahogy neked tetszik!', at(530, 292, 1.32, balloons()),
                  picture(GIRL, 62, 385, 270), picture(CAT, 730, 395, 235, flip=True)),
        {'say': 'Boldog születésnapot, kis sárkány! A színes lufik vidáman lebegtek, a zászlók pedig lengtek a szélben. Együtt énekeltek, aztán mindenki kapott egy szelet tortát. „Ez a legszebb születésnapom!” – mosolygott a sárkány. „Jövőre is együtt ünneplünk!” – mondta a hercegnő. Vége a mesének!', 'sky': 'CFE5FA', 'layers': [
            layer(mountains(), bunting(140), near, shape(oval(480, 716, 190, 16), '8CC48F', 0)),
            layer(at(165, 330, .82, balloons()), move='slow', tap=True),
            layer(at(480, 470, 1.05, dragon()), move='bob', tap=True),
            layer(picture(GIRL, 60, 440, 280), tap=True),
            layer(table(880, 610, 140), at(880, 517, .54, cake(True)), tap=True),
            layer(picture(CAT, 575, 520, 195, flip=True), tap=True)]},
    ]}


# --- 4. The little engine ----------------------------------------------------------------------------------------------

def wheel(x, y, r, name='z4'):
    spokes = stroke(f'M{x} {y - r * .84}V{y - r * .4}M{x} {y + r * .84}V{y + r * .4}M{x - r * .84} {y}H{x - r * .4}M{x + r * .84} {y}H{x + r * .4}', line=4) if r > 35 else []
    return area(name, oval(x, y, r, r), 5) + shape(oval(x, y, r * .3, r * .3), CREAM, 4) + spokes


def engine(sad=False):
    """It looks to the right and stands on y = 122."""
    out = area('z3', 'M86 -76H126L138 -150H74Z', 5) + area('z3b', 'M64 -174H148V-144H64Z', 5) + area('z3c', 'M4 -80C4 -116 48 -116 48 -80Z', 5)
    out += area('z5', 'M168 60H206L238 110H168Z', 5)
    out += zones('z1', 'M-40 -80H128C186 -80 196 -40 196 0S186 64 128 64H-40Z', [box(-6, -100, 30, 200), box(24, -100, 220, 200)])
    out += zones('z2', 'M-188 -150H-34V74H-188Z', [box(-200, -32, 82, 120), box(-118, -32, 100, 120)]) + zones('z5b', 'M-212 -182H-10V-150H-212Z', [])
    out += area('z6', 'M-160 -128H-64V-56H-160Z', 5) + stroke('M-150 -78L-118 -114', WHITE, 6)
    out += shape('M-206 62H186V84H-206Z', 'B5AEC6', 5)
    out += stroke('M-8 -58Q60 -66 116 -58', WHITE, 8, alpha=.7)
    out += eye(94, -26, 17) + eye(152, -26, 17) + cheek(74, 8, 13) + cheek(176, 8, 12) + (frown(124, 14, 16) if sad else smile(124, 8, 19))
    return out + wheel(-128, 84, 40) + wheel(-24, 92, 30, 'z4b') + wheel(52, 92, 30, 'z4c') + wheel(128, 92, 30, 'z4d')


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
    # The legs of the arch are zones of their own.
    legs = [f'M0 0L{m * w * 1.9:.0f} {-h * 2.6:.0f}H{m * w * 9:.0f}V40H0Z' for m in (-1, 1)]
    for i, name in enumerate(names):
        a, b, c, d = w / 2 - i * thick, h - i * thick, w / 2 - (i + 1) * thick, h - (i + 1) * thick
        p, q = .5523 * b, .5523 * d
        out += zones(name, f'M{-a} 0C{-a} {-p} {-a * .5523} {-b} 0 {-b}C{a * .5523} {-b} {a} {-p} {a} 0H{c}C{c} {-q} {c * .5523} {-d} 0 {-d}C{-c * .5523} {-d} {-c} {-q} {-c} 0Z', legs)
    return out


def castle():
    """A sand castle that stands on y = 190."""
    def tower(name, x, top, w):
        teeth = f'M{x - w} {top + 24}V{top}H{x - w * .52}V{top + 14}H{x - w * .22}V{top}H{x + w * .22}V{top + 14}H{x + w * .52}V{top}H{x + w}V{top + 24}'
        return zones(name, teeth + f'V190H{x - w}Z', [box(x - w - 9, top - 20, 2 * w + 18, 52)] + ([box(x - w - 9, 112, 2 * w + 18, 100)] if x else []))
    out = stroke('M0 -112V-206', line=7) + area('q5', 'M4 -212L88 -180L4 -148Z', 5)
    out += tower('q1', 0, -112, 62)
    out += tower('q2', -142, -30, 54) + repaint(tower('q2', 142, -30, 54), dict(q2='q2d', q2b='q2e', q2c='q2f'))
    for i, (x, y) in enumerate(((0, -32), (-142, 62), (142, 62))):
        out += area(nth('q6', i), oval(x, y, 17, 23), 5)
    out += zones('q3', 'M-100 60H100V190H-100Z', [box(-120, 40, 88, 200), box(32, 40, 88, 200)]) + area('q4', 'M-36 190V134Q-36 98 0 98T36 134V190Z', 5)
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
        {'say': 'Tüüü-tüüü! A kismozdony a síneken állt, és a tengerről álmodozott. „Ma elmegyek a tengerhez, és homokvárat építek!” – mondta. Aztán végignézett magán, és kicsit elszontyolodott: „Úgy szeretnék színes ruhában utazni!” A hercegnő és a cica odasiettek hozzá. „Segítünk, válassz színeket, aztán indulhatunk!”', 'sky': 'CFE5FA', 'layers': [
            layer(cloud(420, 140, 1), cloud(740, 180, .7), hills, tree(900, 440, .8), near, rails(646), grass(150, 740), flower(330, 730, 'F9B9CB'), flower(800, 735, WHITE)),
            layer(at(545, 524, 1, engine(sad=True)), tap=True),
            layer(picture(GIRL, 45, 330, 320), tap=True),
            layer(picture(CAT, 745, 385, 265, flip=True), tap=True)]},
        colouring('Színezd ki a kismozdonyt! Milyen színekben utazzon a tengerhez?', at(610, 385, 1.42, engine()), picture(CAT, 20, 370, 245)),
        {'say': 'Csuh-csuh-csuh! Zakatolt a kismozdony a zöld dombok között, a hercegnő és a cica pedig a kocsiból integettek. A füst kis karikákban szállt az ég felé. Egyszer csak csikorogva megálltak: elfogyott a sín, és egy mély völgy volt előttük! „Hú, ez ijesztő” – suttogta a kismozdony. „Jól tetted, hogy megálltál. Most kitalálunk valamit” – mondta nyugodtan a hercegnő.', 'sky': 'CFE5FA', 'layers': [
            layer(cloud(250, 170, 1), cloud(760, 180, .8), ground((470, 'Q200 380 560 430T1424 400'), 'CDEBC0'), tree(985, 440, .7), cliff(550, 890), rails(502, -400, 552), rails(502, 900, 1424)),
            layer(smoke(458, 262, .7), move='slow'),
            layer(train(395, 502, .62), tap=True)]},
        colouring('Építsünk hidat a völgy fölé! Színezz egy szép szivárványhidat!', at(590, 575, 1, arches(620, 440, 44)), picture(GIRL, 10, 385, 255)),
        {'say': 'Csodálatos szivárványhíd ívelt a völgy fölött. A kismozdony mély levegőt vett, és lassan, óvatosan átgurult rajta. „Sikerült!” – sípolt boldogan a túloldalon. A cica előrehajolt: „Nézzétek, ott messze csillog valami nagy és kék!” Bizony, a tenger volt az!', 'sky': 'D9EEFC', 'layers': [
            layer(sun(870, 210, 50), cloud(180, 180, .8), waves(470, '8CC3EE', 'C9E4FA'), cliff(270, 760)),
            layer(at(515, 560, 1, arches(900, 150, 19))),
            layer(smoke(575, 212, .55), move='slow'),
            layer(train(566, 417, .5), tap=True)]},
        colouring('Megérkeztek a tengerpartra, és közösen homokvárat építettek. Színezd ki a homokvárat!', at(545, 335, 1.4, castle()), picture(CAT, 20, 385, 240)),
        {'say': 'Milyen jó nap volt! A hullámok halkan susogtak, a nap pedig narancssárgán lement a víz fölött. A hercegnő kagylókat gyűjtött, a cica a homokvár tornyát díszítette. A kismozdony elégedetten pöfékelt egyet: „Köszönöm, hogy velem jöttetek!” Aztán lehunyta a szemét, és elszundított a parton. Jó éjszakát, kismozdony!', 'sky': 'F9CDB4', 'layers': [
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
        out += stroke(f'M{x - 18} {y + 46}V70M{x + 18} {y + 46}V70', line=9)
        for n, m in enumerate((-1, 1)):
            out += area(nth('c8', 2 * (3 - i) + n), oval(x + m * 20, 74, 18, 13), 4.5)
        out += area(f'c{4 - i}', oval(x, y, 58, 56), 5) + area(nth('c6', 3 - i), oval(x + 22, y + 4, 20, 20), 4.5) + stroke(f'M{x - 34} {y - 22}Q{x - 24} {y - 38} {x - 8} {y - 42}', WHITE, 7, alpha=.7)
    out += stroke('M-166 -100Q-176 -150 -204 -160M-124 -104Q-122 -152 -98 -168', line=6) + area('c7', oval(-208, -166, 18, 18), 5) + area('c7b', oval(-92, -174, 18, 18), 5)
    out += area('c5', oval(-146, -34, 80, 76), 5)
    out += eye(-176, -46, 15) + eye(-122, -46, 15) + cheek(-200, -16, 14) + cheek(-98, -16, 14)
    return out + (frown(-150, -8, 13) if sad else smile(-150, -12, 16))


def bloom():
    """A big flower; its stem goes down to y = 270."""
    out = stroke('M0 60Q-10 170 4 270', INK, 22) + stroke('M0 60Q-10 170 4 270', '8CC98C', 13)
    out += zones('p3', 'M-2 226C-40 150 -120 150 -166 176C-140 232 -60 256 -2 226Z', ['M-180 178Q-80 190 10 228V280H-180Z'])
    out += repaint(zones('p3', 'M2 200C40 130 114 124 156 148C136 204 62 230 2 200Z', ['M170 148Q80 160 -10 202V260H170Z']), dict(p3='p3c', p3b='p3d'))
    for i in range(6):
        name = 'p1' if i % 2 else 'p2'
        out += at(0, -20, 1, area(nth(name, i // 2), 'M-20 -50C-74 -96 -56 -178 0 -178S74 -96 20 -50Z', 5) + area(nth('p5', i), oval(0, -122, 21, 29), 4.5), 60 * i)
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
    for n, m in enumerate((-1, 1)):
        out += area(('c1', 'c3')[n], f'M{m * 14} -20C{m * 40} -150 {m * 170} -214 {m * 232} -156C{m * 270} -96 {m * 190} -4 {m * 14} 10Z', 5)
        out += area(('c2', 'c4')[n], f'M{m * 14} 14C{m * 130} -4 {m * 206} 60 {m * 176} 134C{m * 140} 190 {m * 46} 150 {m * 14} 50Z', 5)
        out += area(nth('v1', n), oval(m * 158, -118, 42, 38), 4.5) + area(nth('v2', n), oval(m * 84, -62, 27, 24), 4.5)
        out += area(nth('v3', n), oval(m * 122, 92, 34, 31), 4.5) + area(nth('v4', n), oval(m * 66, 48, 20, 18), 4.5)
        out += area(nth('v5', n), oval(m * 180, -50, 19, 17), 4.5)
        out += stroke(f'M{m * 14} -96Q{m * 24} -150 {m * 56} -166', line=6) + area(nth('c7', n), oval(m * 62, -170, 16, 16), 5)
    out += zones('c6', 'M-24 -34Q-30 100 0 144Q30 100 24 -34Z', ['M-40 46Q0 58 40 46V160H-40Z', 'M-40 84Q0 96 40 84V160H-40Z'])
    out += area('c5', oval(0, -78, 46, 46), 5)
    return out + eye(-18, -86, 10) + eye(18, -86, 10) + cheek(-30, -66, 9) + cheek(30, -66, 9) + smile(0, -66, 12, 4.5)


def butterflystory():
    hills = ground((500, 'Q-200 480 0 450Q260 360 560 450T1040 400Q1130 315 1424 380'), 'CDEBC0')
    near = ground((620, 'Q-200 610 -10 590Q420 520 1040 580Q1230 600 1424 590'), 'AEDDA9')
    bits = grass(130, 730) + grass(880, 720) + flower(250, 740, 'F9B9CB') + flower(800, 745, WHITE) + flower(940, 655, 'FBD562')
    return {'id': 'butterfly', 'title': 'A kis hernyó', 'cover': 6, 'pages': [
        {'say': 'A napos kertben egy kis hernyó mászott a fűben. Felnézett az égre, ahol madarak repültek. „Egyszer én is szeretnék repülni” – álmodozott. Aztán megkordult a pocakja: korr-korr! „De most nagyon éhes vagyok.” „Keressünk neked egy finom virágot!” – mondta a cica.', 'sky': 'CFE5FA', 'layers': [
            layer(cloud(430, 130, 1), cloud(720, 190, .7), hills, near, shape(oval(560, 690, 190, 15), '8CC48F', 0), bits),
            layer(picture(GIRL, 40, 290, 340), tap=True),
            layer(picture(CAT, 700, 300, 320, flip=True), tap=True),
            layer(at(545, 625, .8, caterpillar(sad=True)), tap=True)]},
        colouring('Itt egy nagy virág zöld levelekkel. Színezd ki a virágot a kis hernyónak!', at(560, 275, 1.22, bloom()), picture(CAT, 55, 345, 260)),
        {'say': 'Nyam-nyam, csám-csám! A hernyó jóízűen falatozott a zöld levélből, amíg tele nem lett a pocakja. „Köszönöm, ez nagyon finom volt” – mondta elégedetten. Aztán végignézett magán, és megkérdezte: „Szerintetek milyen lenne, ha színes csíkjaim lennének?” „Válassz színeket, és mi segítünk!” – mondta a hercegnő.', 'sky': 'CFE5FA', 'layers': [
            layer(sun(560, 190, 50), cloud(180, 200, .9), hills, near, shape(oval(505, 706, 200, 15), '8CC48F', 0), bits),
            layer(at(845, 440, 1, bloom()), move='slow', tap=True),
            layer(at(505, 636, .88, caterpillar()), tap=True),
            layer(picture(GIRL, 50, 340, 290), tap=True)]},
        colouring('Színezd ki a kis hernyót! Milyen színes csíkokat kapjon?', at(600, 430, 1.35, caterpillar()), picture(GIRL, 20, 385, 255)),
        {'say': 'Lement a nap, és a kis hernyó nagyokat ásított. Felmászott egy ágra, és puha gubót szőtt maga köré, mint egy meleg takarót. Csitt, csitt, most mélyen alszik. A hold vigyáz rá, a csillagok pislákolnak, a hercegnő és a cica pedig halkan suttognak. Vajon mi lesz belőle, mire felébred?', 'sky': '7F8CCB', 'layers': [
            layer(night(190, 210), ground((560, 'Q200 480 640 540T1424 500'), '7FB08E'), ground((640, 'Q300 590 700 640T1424 620'), '8FC093')),
            layer(at(850, 470, .8, bloom()), tap=True),
            layer(at(540, 352, 1.15, cocoon()), move='slow', tap=True),
            layer(shape('M-400 60Q200 170 560 120Q760 96 1424 150V110Q800 50 560 78Q240 116 -400 10Z', 'A8754F'), leaf(400, 108, .8, 30), leaf(640, 96, .8, 14), leaf(310, 104, .6, 150)),
            layer(picture(GIRL, 180, 470, 230), tap=True), layer(picture(CAT, 625, 490, 215, flip=True), tap=True)]},
        colouring('Reggel kinyílt a gubó, és nézd: pillangó lett a kis hernyóból! Színezd ki a foltokat a szárnyán!', at(560, 345, 1.42, butterfly()),
                  picture(CAT, 10, 400, 215)),
        {'say': 'Rebb-rebb! A pillangó kitárta a szárnyát, és először óvatosan, aztán egyre bátrabban repült. Pont olyan színes volt, mint a kis hernyó. „Repülök, tényleg repülök!” – kiáltotta boldogan. Leszállt a virágra, és megköszönte a finom falatot. Aztán vidáman körberepülte a hercegnőt és a cicát. Szép utat, pillangó!', 'sky': 'CFE5FA', 'layers': [
            layer(sun(170, 210, 50), cloud(820, 240, .9), hills, near, bits),
            layer(at(800, 480, .85, bloom()), move='slow', tap=True),
            layer(at(520, 270, 1, butterfly(), -8), move='bob', tap=True),
            layer(picture(GIRL, 130, 400, 300), tap=True), layer(picture(CAT, 470, 440, 270, flip=True), tap=True)]},
    ]}


# --- 6. Who lives in the egg? ------------------------------------------------------------------------------------------

def ribbon(points, wide):
    """A closed band along the points; wide is half its width at each of them."""
    left, right = [], []
    for i, (x, y) in enumerate(points):
        (a, b), (c, d) = points[max(i - 1, 0)], points[min(i + 1, len(points) - 1)]
        n = math.hypot(c - a, d - b)
        u, v = (d - b) / n * wide[i], (a - c) / n * wide[i]
        left.append((x + u, y + v))
        right.append((x - u, y - v))
    return 'M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in left + right[::-1]) + 'Z'


def heart(x, y, k=1.0):
    return f'M{x} {y + 24 * k}C{x - 46 * k} {y - 6 * k} {x - 26 * k} {y - 36 * k} {x} {y - 14 * k}C{x + 26 * k} {y - 36 * k} {x + 46 * k} {y - 6 * k} {x} {y + 24 * k}Z'


def egg_side(y):
    """How wide half of the egg is at this height."""
    a, b, c, d = ((0, -190), (80, -190), (140, -60), (140, 20)) if y < 20 else ((140, 20), (140, 110), (80, 160), (0, 160))
    low, high = 0.0, 1.0
    for _ in range(40):
        t = (low + high) / 2
        x, h = (((1 - t) ** 3 * a[i] + 3 * (1 - t) ** 2 * t * b[i] + 3 * (1 - t) * t * t * c[i] + t ** 3 * d[i]) for i in (0, 1))
        low, high = (t, high) if h < y else (low, t)
    return x


def zigzag(y, deep, n=6):
    """Points from the left side of the egg to its right one."""
    w = egg_side(y)
    return [(-w + 2 * w * i / n, y + (deep if i % 2 else 0)) for i in range(n + 1)]


def band(name, top, low, deep):
    """A stripe round the egg between two zigzags; its ends follow the shell."""
    return area(name, outline(top, low, deep), 4.5)


def outline(top, low, deep):
    side = [(egg_side(top + (low - top) * i / 6), top + (low - top) * i / 6) for i in range(1, 6)]
    pts = zigzag(top, deep) + side + zigzag(low, deep)[::-1] + [(-x, y) for x, y in side[::-1]]
    return 'M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in pts) + 'Z'


EGG = 'M0 -190C80 -190 140 -60 140 20C140 110 80 160 0 160S-140 110 -140 20C-140 -60 -80 -190 0 -190Z'


def egg(plain=False):
    """It stands on y = 160."""
    out = zones('e1', EGG, [box(-150, -16, 300, 120), box(-150, 104, 300, 80)])
    out += zones('e2', outline(-46, 14, 26), [box(-49, -80, 98, 140), box(49, -80, 98, 140)], 4.5) + band('e4', 88, 118, 16)
    for i, (x, y, a, b) in enumerate(((-34, -104, 21, 25), (38, -122, 18, 21), (30, -72, 17, 18), (-74, 64, 18, 17), (0, 68, 20, 18), (76, 64, 18, 17))):
        out += area(nth('e3', i), oval(x, y, a, b), 4.5)
    if plain:
        out = shape(EGG, 'FFFDF6', 5) + shape('M128 -30C150 90 90 160 0 160C-30 160 -60 152 -84 138C50 140 110 70 128 -30Z', 'EADFCB', 0)
    return out + stroke('M-92 -66Q-78 -120 -48 -148', WHITE, 9, alpha=.75)


def shell_low():
    """The lower half of the open egg."""
    top = zigzag(20, -30, 8)
    d = 'M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in top) + 'C140 110 80 160 0 160S-140 110 -140 20Z'
    out = zones('e1b', d, []) + within(d, area('e1c', box(-150, 104, 300, 80), 4.5)) + stroke(d, line=5) + band('e4', 88, 118, 16)
    return out + [it for i, x in enumerate((-74, 0, 76), 3) for it in area(nth('e3', i), oval(x, 62, 18, 17), 4.5)]


def shell_hat():
    """The top of the egg, worn as a hat; its lower edge is on y = 0."""
    return area('e1', 'M-66 0C-60 -54 -30 -90 0 -90S60 -54 66 0L44 -16L22 2L0 -16L-22 2L-44 -16Z', 4.5) + area('e3', oval(-14, -52, 13, 14), 4) + area('e3b', oval(24, -36, 10, 11), 4)


def dino(hatch=False):
    """A long-necked dinosaur that looks to the left and stands on y = 152. It has the colours of the egg. hatch: only the part above the shell."""
    out = []
    for x, y, r in ((-46, -106, 62), (-44, -66, 74), (-26, -38, 28), (18, -44, 6), (62, -30, 24), (104, -8, 34))[:2 if hatch else 6]:
        out += at(x, y, 1, area('e4', 'M-19 12C-18 -14 -8 -26 0 -26S18 -14 19 12Z', 4.5), r)
    if hatch:
        out += area('e1', 'M-128 -130C-120 -60 -136 0 -150 50H-20C-34 0 -62 -60 -56 -130Z', 5)
        out += area('e2', 'M-124 -30Q-130 10 -142 50H-78C-90 10 -94 -30 -96 -60C-98 -80 -112 -80 -121 -66Z', 4.5)
    else:
        leg = 'M{0} 80V138Q{0} 152 {1} 152H{2}Q{3} 152 {3} 138V80'
        for x in (-34, 92):
            out += area('e1', leg.format(x, x + 14, x + 40, x + 54), 5)
        out += area('e1', 'M-128 -130C-120 -60 -130 -10 -118 40C-112 100 -60 120 10 120C90 120 120 100 150 84C190 66 236 62 264 20C268 10 258 4 250 12'
                             'C210 34 170 26 130 -2C90 -36 30 -50 -20 -40C-50 -36 -60 -80 -56 -130Z', 5)
        out += area('e2', 'M-120 -4C-124 90 -80 120 10 120C64 120 96 110 122 98C70 96 30 92 -14 78C-70 62 -92 40 -96 -60C-98 -80 -112 -80 -121 -66Z', 4.5)
        for i, (x, y, r) in enumerate(((8, 0, 20), (62, 22, 17), (112, 38, 13), (-26, 30, 14))):
            out += area(nth('e3', i), oval(x, y, r, r * .9), 4.5)
        thigh = 'M{0} 98C{0} 58 {3} 58 {3} 98V138Q{3} 152 {2} 152H{1}Q{0} 152 {0} 138Z'
        for x in (-92, 36):
            out += area('e1', thigh.format(x, x + 14, x + 42, x + 56), 5) + stroke(f'M{x + 18} 140v11M{x + 36} 140v11', line=3.5)
    out += area('e1', 'M-54 -134C-46 -190 -86 -216 -130 -210C-184 -204 -218 -178 -218 -146C-218 -116 -184 -102 -142 -104C-100 -104 -60 -106 -54 -134Z', 5)
    return (out + eye(-128, -162, 17) + cheek(-108, -130, 13) + shape(oval(-198, -160, 4, 5), INK, 0) + stroke('M-206 -134Q-172 -112 -138 -130', line=5))


def nest(front=True, back=True):
    """The egg stands in it on y = 60; the nest stands on y = 134."""
    out = []
    if back:
        out += zones('n3', 'M-196 6C-232 -30 -196 -74 -156 -60C-140 -96 -84 -96 -66 -68C-44 -98 44 -98 66 -68C84 -96 140 -96 156 -60C196 -74 232 -30 196 6Z', [box(x, -110, w, 130) for x, w in ((-156, 90), (-66, 132), (66, 90), (156, 90))])
    if front:
        out += zones('n1', 'M-216 10H216C212 94 130 134 0 134S-212 94 -216 10Z', ['M-104 0H104Q92 80 70 150H-70Q-92 80 -104 0Z', 'M104 0H240V150H70Q92 80 104 0Z'])
        out += zones('n2', 'M-222 -14H222Q240 -14 240 4V12Q240 30 222 30H-222Q-240 30 -240 12V4Q-240 -14 -222 -14Z', [box(x, -30, 96 if x < 144 else 120, 80) for x in (-144, -48, 48, 144)])
        for i, (x, y) in enumerate(((-54, 76), (0, 86), (54, 76))):
            out += area(nth('n4', i), heart(x, y, .82), 4.5)
    return out


def fruit():
    """A bowl with a pear, an apple and a bunch of grapes; it stands on y = 130."""
    out = stroke('M-118 -120Q-112 -146 -96 -158M10 -104Q8 -132 26 -150M146 -112V-146', line=8)
    out += zones('g1', 'M-118 -122C-86 -122 -88 -84 -70 -58C-44 -20 -58 46 -118 46S-192 -20 -166 -58C-148 -84 -150 -122 -118 -122Z', ['M-210 -46Q-118 -26 -30 -46V80H-210Z'])
    for i, (x, y) in enumerate(((172, -92), (124, -100), (190, -46), (134, -50), (166, -4), (112, -2))):
        out += area(nth('g3', i), oval(x, y, 33, 32), 5)
    out += zones('g2', 'M10 -92C44 -122 92 -98 90 -46C88 14 48 44 10 34C-28 44 -68 14 -70 -46C-72 -98 -24 -122 10 -92Z', ['M-100 -36Q10 -16 120 -36V60H-100Z'])
    out += area('g5', 'M22 -122Q40 -172 96 -158Q80 -104 22 -122Z', 4.5)
    out += zones('g4', 'M-226 8H226Q240 8 238 22C228 92 150 130 0 130S-228 92 -238 22Q-240 8 -226 8Z', [box(-300, 40, 600, 30), box(-300, 70, 600, 100)])
    return out + stroke('M-138 -72Q-132 -88 -126 -94M-44 -52Q-42 -74 -26 -82', WHITE, 8, alpha=.75)


def eggstory():
    hills = ground((500, 'Q-200 480 0 450Q260 360 560 450T1040 400Q1130 315 1424 380'), 'CDEBC0')
    near = ground((620, 'Q-200 610 -10 590Q420 520 1040 580Q1230 600 1424 590'), 'AEDDA9')
    fern = lambda x, y, k=1.0: at(x, y, k, stroke('M0 0Q-4 -60 -44 -96M0 0Q2 -70 4 -122M0 0Q10 -60 52 -90', '6FB07A', 9))
    bits = grass(130, 740) + grass(880, 730) + flower(250, 742, 'F9B9CB') + flower(810, 748, WHITE) + fern(965, 660) + fern(20, 640, .8)
    volcano = shape('M640 520L770 270Q820 250 870 270L1010 520Z', 'D9BFD9') + shape('M752 304L770 270Q820 250 870 270L890 306Q862 324 846 304Q824 330 800 306Q776 326 752 304Z', 'F08A86', 3.5)
    volcano += (shape(oval(812, 236, 26, 18), 'EEF0F5', 3) + shape(oval(842, 204, 32, 22), 'EEF0F5', 3)
                + shape(oval(818, 166, 24, 17), 'EEF0F5', 3))
    return {'id': 'egg', 'title': 'Mi lakik a tojásban?', 'cover': 4, 'pages': [
        {'say': 'Egy napos reggelen a hercegnő és a cica egy óriási tojást talált a fűben. Kipp-kopp, kipp-kopp! Valaki halkan kopogott belülről. „Hallottad?” – súgta a cica, és hegyezni kezdte a fülét. „Valaki van benne!” – csodálkozott a hercegnő. Vajon ki lakik a tojásban?', 'sky': 'CFE5FA', 'layers': [
            layer(cloud(330, 140, 1), cloud(610, 180, .7), volcano, hills, near, shape(oval(530, 684, 150, 17), '8CC48F', 0), bits),
            layer(picture(GIRL, 60, 300, 350), tap=True),
            layer(picture(CAT, 670, 315, 330, flip=True), tap=True),
            layer(at(530, 532, .96, egg(plain=True)), move='bob', tap=True),
            layer(stroke('M424 392l-20 -24M460 342l-12 -30M636 392l20 -24M600 342l12 -30', 'F5B64A', 8), move='bob')]},
        colouring('Színezd ki a nagy tojást! Milyen mintás legyen?', at(575, 335, 1.6, egg()), picture(CAT, 60, 340, 265)),
        {'say': 'Egyszer csak hűvös szél kerekedett, sssuhh! A tojás megremegett, mintha didergett volna. „Szerintem fázik” – mondta a hercegnő, és óvatosan megsimogatta a héját. „A tojásoknak meleg fészek kell” – tette hozzá a cica. Gyorsan puha mohát és szalmát gyűjtöttek, hogy meleg fészket készítsenek.', 'sky': 'C3D3EA', 'layers': [
            layer(cloud(200, 170, 1.2, 'E4EAF2'), cloud(700, 140, 1.4, 'D7E0EA'), hills, near, shape(oval(520, 694, 140, 16), '8CC48F', 0), bits),
            layer(at(520, 548, .92, egg()), move='bob', tap=True),
            layer(picture(GIRL, 80, 360, 300), tap=True), layer(picture(CAT, 665, 375, 285, flip=True), tap=True),
            layer(stroke('M40 300H300C360 300 360 236 312 240C284 244 288 276 312 272M420 330H820C890 330 890 256 836 262C804 268 812 302 836 296M120 370H250M600 380H720', WHITE, 9, alpha=.85), move='slow')]},
        colouring('Színezd ki a puha fészket, hogy kényelmes és meleg legyen!', at(590, 390, 1.5, nest()), picture(GIRL, 5, 385, 235)),
        {'say': 'Reccs-ropp! A tojás megrepedt, és kidugta a fejét egy kis dinó. Pislogott egyet, aztán nagyot ásított, a tojáshéj pedig ott maradt a fején, mint egy vicces kalap. És nézd: pont olyan mintás, mint a tojása volt! „Szia, kis dinó, de jó, hogy itt vagy!” – köszöntötte a hercegnő. A dinó körülnézett, és halkan megkérdezte: „Hol van az anyukám?”', 'sky': 'CFE5FA', 'layers': [
            layer(sun(170, 170, 50), cloud(800, 160, .9), hills, near, shape(oval(530, 716, 260, 16), '8CC48F', 0), bits),
            layer(at(530, 580, 1.05, nest(front=False))),
            layer(at(625, 415, 1.08, wears(dino(True))) + at(494, 207, 1.08, shell_hat()) + at(530, 455, 1.14, shell_low()), tap=True),
            layer(at(530, 580, 1.05, nest(back=False))),
            layer(picture(GIRL, 20, 400, 285), tap=True), layer(picture(CAT, 755, 420, 265, flip=True), tap=True)]},
        colouring('Amíg az anyukáját várják, a kis dinó megéhezett. Színezd ki neki a gyümölcsöket!', at(590, 400, 1.5, fruit()), picture(CAT, 10, 400, 230)),
        {'say': 'Este puha, lassú lépteket hallottak: dobb, dobb. Megérkezett a dinó anyukája! „Itt vagy, kicsim!” – mondta boldogan, és rögtön megismerte a kis dinót. A kis dinó odaszaladt hozzá, és nagyot bújtak. Megköszönték a hercegnőnek és a cicának, hogy vigyáztak rá, aztán együtt ették meg a gyümölcsöt. Szép álmokat, kis dinó!', 'sky': '7F8CCB', 'layers': [
            layer(night(150, 170), ground((520, 'Q200 440 640 500T1424 460'), '7FB08E'), ground((620, 'Q300 570 700 620T1424 600'), '8FC093')),
            layer(at(655, 440, 1.32, wears(dino())), move='slow', tap=True),
            layer(at(500, 610, .62, wears(dino())) + at(424, 491, .62, shell_hat()), tap=True),
            layer(at(880, 680, .6, fruit()), tap=True),
            layer(picture(GIRL, 0, 480, 230), tap=True), layer(picture(CAT, 155, 520, 200), tap=True)]},
    ]}


# --- 7. The chameleon hides --------------------------------------------------------------------------------------------

def mirror(items):
    """Left and right changed round, for drawn things only."""
    return [moved(it, lambda x, y: (-x, y)) for it in items]


def chameleon(names=None, scared=False):
    """It looks to the left and stands on y = 112. names: the areas whose colours its body, stripes and spots take; none: it is white.
    Its thick outline and its big light eye keep it easy to see on that thing."""
    part = lambda i, d, line=5: area(names[i - 1], d, line) if names else shape(d, WHITE, line)
    turn = [(150 + (66 - 34 * t) * math.sin(2 * math.pi * t), 44 - (66 - 34 * t) * math.cos(2 * math.pi * t)) for t in (i / 36 for i in range(56))]
    points = [(70, -26), (110, -24)] + turn
    out = part(1, ribbon(points, [24, 20] + [17 - 10 * i / 55 for i in range(56)]), 6)
    for x, y, r in ((-14, -92, -14), (22, -94, 4), (58, -84, 22), (90, -62, 42)):
        out += at(x, y, 1, part(3, 'M-17 14Q-8 -22 0 -24Q8 -22 17 14Z'), r)
    foot = 'M{0} 40L{1} 92Q{2} 92 {2} 102T{3} 112H{4}Q{5} 112 {5} 102T{6} 90L{7} 40'
    leg = lambda x: part(1, foot.format(x - 15, x - 12, x - 32, x - 22, x + 22, x + 32, x + 14, x + 17), 6)
    out += leg(-6) + leg(98)
    out += part(1, 'M-76 44C-96 -20 -60 -86 20 -90C92 -92 130 -44 126 8C120 46 60 64 0 64C-40 64 -66 60 -76 44Z', 6)
    for x, k in ((0, 1), (44, .95), (86, .72)):
        out += part(2, f'M{x - 10} {-82 * k:.0f}Q{x - 26} -20 {x - 8} {42 * k:.0f}Q{x + 8} -20 {x + 14} {-84 * k:.0f}Z', 4.5)
    out += leg(-44) + leg(62)
    out += part(1, 'M-52 44C-104 60 -186 52 -200 20C-206 -6 -176 -24 -156 -38C-146 -78 -104 -118 -36 -122C-24 -76 -24 6 -52 44Z', 6)
    out += part(3, oval(-62, -72, 13, 12), 4.5) + part(3, oval(-54, -36, 9, 9), 4.5)
    out += shape(oval(-120, -24, 36, 35), 'FFF6DC', 6) + eye(-124, -24, 18) + cheek(-74, 8, 14)
    return out + (stroke('M-194 26Q-150 8 -104 28', line=6) if scared else stroke('M-198 16Q-146 46 -94 18', line=6))


def bird(sad=False, fly=False):
    """A big round bird that looks to the left; it stands on y = 120 or flies."""
    out = [] if fly else stroke('M-14 92V118M22 92V118M-30 120H-2M6 120H38', 'E08A3C', 8)
    out += shape('M84 20L176 -22Q186 0 168 14Q190 26 172 44Q178 62 150 62L84 60Z', '5E93CF', 5)
    out += shape('M-6 -104Q-20 -150 6 -158Q14 -140 14 -126Q26 -156 48 -148Q44 -116 26 -100Z', 'F9AE62', 5)
    out += shape('M-100 -20C-100 -80 -54 -112 4 -112C74 -112 112 -60 112 0C112 64 66 100 0 100S-100 50 -100 -20Z', '79B4EC', 5)
    out += shape('M-94 10C-60 0 -8 20 -4 98C-60 96 -92 60 -94 10Z', 'EAF4FF', 0)
    out += shape('M0 -6C-10 -70 50 -150 128 -160C116 -132 134 -112 112 -92C124 -66 104 -50 88 -42C84 4 24 32 0 -6Z' if fly else 'M12 -6C60 -34 108 0 104 44C80 62 30 58 12 -6Z', '5E93CF', 5)
    out += shape('M-92 -44Q-150 -46 -166 -14Q-130 -2 -92 -8Z', 'F9AE62', 5) + stroke('M-162 -16Q-126 -28 -94 -26', line=4)
    out += eye(-48, -50, 17) + cheek(-46, -14, 14)
    return out + (stroke('M-68 -78Q-50 -84 -30 -71', line=5) if sad else [])


def big_leaf():
    """The stem is on the right; the upper side is the place for the chameleon."""
    out = stroke('M236 8Q300 20 330 66', INK, 21) + stroke('M236 8Q300 20 330 66', '8CC98C', 12)
    out += zones('a1', 'M-300 26C-220 -150 -60 -216 80 -190C190 -170 244 -80 240 8C120 -20 -140 -26 -300 26Z', ['M-74 30Q-64 -100 -14 -220H400V30Z', 'M62 30Q70 -100 116 -220H400V30Z'])
    out += zones('a2', 'M-300 26C-140 -26 120 -20 240 8C220 100 110 160 -10 156C-130 150 -240 96 -300 26Z', ['M-74 -40Q-70 60 -44 190H400V-40Z', 'M62 -40Q64 60 78 190H400V-40Z'])
    for i, (x, y, r) in enumerate(((-124, -56, 20), (8, -130, 20), (146, -64, 21), (-128, 62, 18), (4, 76, 21), (134, 72, 18))):
        out += area(nth('a3', i), oval(x, y, r, r * .92), 4.5)
    return out


def big_flower():
    """A round flower seen from the front, 400 wide."""
    out = []
    for i in range(8):
        out += at(0, 0, 1, area(nth('c1', i), 'M-34 -70C-84 -120 -62 -196 0 -196S84 -120 34 -70Z', 5) + stroke('M0 -116V-150', line=3.5, alpha=.4), 45 * i)
    out += area('c2', oval(0, 0, 92, 90), 5)
    for i in range(6):
        out += area(nth('c3', i), oval(round(54 * math.cos(math.pi / 3 * i)), round(53 * math.sin(math.pi / 3 * i)), 19, 19), 4.5)
    return out + area('c3g', oval(0, 0, 22, 22), 4.5)


def rock():
    """It stands on y = 170."""
    out = zones('b1', 'M-290 168C-320 80 -270 -20 -190 -60C-150 -150 -40 -190 60 -166C150 -160 200 -90 220 -30C290 10 310 100 280 168Q0 184 -290 168Z', ['M-150 -180L-136 -10L-156 60L-140 200H400V-180Z', 'M96 -180L88 0L106 70L94 200H400V-180Z'])
    out += zones('b2', 'M-190 -60C-150 -150 -40 -190 60 -166C110 -162 148 -138 174 -106C140 -76 110 -118 78 -96C50 -60 20 -120 -20 -92C-60 -50 -90 -110 -118 -72C-140 -40 -176 -40 -190 -60Z', ['M-4 -200H220V0H-4Z'])
    out += area('b2c', 'M190 170C180 120 214 96 238 116C262 98 296 120 284 168Z', 5) + area('b2d', 'M-294 168C-308 124 -274 104 -252 124C-226 106 -196 128 -204 171Z', 5)
    for i, (x, y, a, b) in enumerate(((-206, 40, 28, 23), (-60, 0, 27, 22), (36, 112, 32, 23), (166, 30, 28, 23), (-88, 112, 26, 21))):
        out += area(nth('b3', i), oval(x, y, a, b), 4.5)
    return out


def palm(x, y, k=1.0, green='8CCB94'):
    out = shape('M-16 0Q-4 -150 -26 -290H10Q26 -150 24 0Z', 'C99468') + stroke('M-10 -50H22M-8 -110H20M-10 -170H16M-16 -230H12', line=3, alpha=.4)
    for r in (-164, -122, -20, 22, -70):
        out += at(-8, -290, 1, shape('M0 0C40 -56 120 -62 176 -10C120 -16 60 -6 0 0Z', green), r)
    return at(x, y, k, out)


def chameleonstory():
    back = ground((520, 'Q-200 500 0 470Q300 400 600 460T1040 430Q1120 380 1424 420'), 'BFE3B4')
    near = ground((640, 'Q-200 630 -10 610Q420 550 1040 600Q1230 620 1424 610'), '9FD6A0')
    jungle = palm(70, 560, 1.05) + palm(965, 540, 1.1) + back
    bits = grass(110, 735) + grass(900, 730) + flower(330, 745, 'F9B9CB') + flower(720, 748, WHITE)
    return {'id': 'chameleon', 'title': 'A kaméleon elbújik', 'cover': 6, 'pages': [
        {'say': 'A dzsungelben egy fehér kaméleon sétált lassan, óvatosan. Egyszer csak suhh, egy nagy, kék madár repült fölé! A kaméleon megijedt, és mozdulni sem mert. „Félek, el szeretnék bújni!” – suttogta. „Semmi baj, ha félsz. Segítünk búvóhelyet találni” – mondta halkan a hercegnő.', 'sky': 'D3EEF2', 'layers': [
            layer(cloud(330, 110, .8), jungle, near, shape(oval(520, 682, 190, 16), '7FBF86', 0), bits),
            layer(at(750, 200, .9, bird(fly=True)), move='bob', tap=True),
            layer(picture(GIRL, 10, 330, 310), tap=True), layer(picture(CAT, 735, 365, 280, flip=True), tap=True),
            layer(at(520, 578, .95, chameleon(scared=True)), tap=True)]},
        colouring('Itt egy nagy levél! Színezd ki, hogy a kaméleon elbújhasson rajta!', at(590, 320, 1.3, big_leaf()), picture(GIRL, 5, 395, 225)),
        {'say': 'A kaméleon felmászott a levélre, és nézd csak: pont olyan színű lett, mint a levél! A madár körbe-körbe repült, és kereste. „Hová tűnt?” – csodálkozott. „Hihihi” – kuncogott halkan a kaméleon, mert ez már egy kicsit mulatságos volt. A cica rákacsintott: „Jó kis búvóhely!”', 'sky': 'D3EEF2', 'layers': [
            layer(jungle, near, bits, shape(oval(600, 706, 260, 16), '7FBF86', 0), stroke('M930 529Q928 630 900 706', INK, 24), stroke('M930 529Q928 630 900 706', '8CC98C', 14)),
            layer(at(560, 455, 1.12, big_leaf()) + at(585, 400, .92, wears(chameleon(('a1', 'a2', 'a3')))), tap=True),
            layer(at(300, 190, .8, bird(fly=True)), move='bob', tap=True),
            layer(picture(CAT, 20, 430, 260), tap=True)]},
        colouring('Itt jön megint a madár! Színezz ki egy nagy virágot, hogy a kaméleon oda is elbújhasson!', at(590, 350, 1.55, big_flower()), picture(CAT, 0, 420, 215)),
        {'say': 'A kaméleon átmászott a virágra, és most olyan lett, mint a virág! A madár megint nem találta, ezért leült a fűbe. „Nem akarlak bántani” – mondta kedvesen. „Csak játszani szeretnék veled.” A kaméleon óvatosan kikukucskált: „Tényleg? Akkor bújócskázhatunk, ha te is szeretnéd!”', 'sky': 'D3EEF2', 'layers': [
            layer(cloud(420, 130, .8), jungle, near, shape(oval(660, 706, 250, 16), '7FBF86', 0), bits, stroke('M660 500V706', INK, 28), stroke('M660 500V706', '8CC98C', 18)),
            layer(at(660, 400, 1.42, big_flower()) + at(680, 410, 1.2, wears(chameleon(('c1', 'c2', 'c3')))), tap=True),
            layer(at(225, 560, 1, mirror(bird(sad=True))), tap=True),
            layer(picture(GIRL, 800, 505, 220), tap=True)]},
        colouring('Kezdődhet a bújócska! Színezd ki a nagy követ, hogy legyen még egy búvóhely!', at(600, 355, 1.25, rock()), picture(GIRL, 0, 430, 200)),
        {'say': 'A kaméleon felült a kőre, és a levél, a virág és a kő színét is magára vette. „Most már nem félek, mert tudom, hogy a madár a barátom” – mondta. A madár eltakarta a szemét, és hangosan számolt: egy, kettő, három! Egész délután bújócskáztak, a hercegnő és a cica pedig velük nevetett. Vége a mesének!', 'sky': 'CFE5FA', 'layers': [
            layer(sun(520, 130, 46), jungle, near, shape(oval(540, 752, 300, 16), '7FBF86', 0), grass(60, 740), grass(930, 740),
                  stroke('M885 400V640', INK, 18), stroke('M885 400V640', '8CC98C', 10)),
            layer(at(885, 385, .5, big_flower()), move='slow', tap=True), layer(at(150, 410, .5, big_leaf(), -20), move='slow', tap=True),
            layer(at(540, 610, .85, rock()), tap=True),
            layer(at(545, 380, 1.05, wears(chameleon(('a1', 'c1', 'b1')))), tap=True),
            layer(at(770, 170, .8, bird(fly=True)), move='bob', tap=True),
            layer(picture(GIRL, 70, 480, 250), tap=True), layer(picture(CAT, 755, 495, 230, flip=True), tap=True)]},
    ]}


TALES = (snowstory, rainstory, dragonstory, trainstory, butterflystory, eggstory, chameleonstory)

# Colours of the book covers on the shelf, and of the preview.
COVERS = {
    'snow': dict(h1='EF7C78', h2='FBD562', h3='FFFFFF', h4='79C9C0', h5='FBD562', h6='B99AE6', h7='EF7C78', h1c='EF7C78', h1b='FFFFFF', h4b='FFFFFF', h5b='EF7C78',
                 d1='79B4EC', d2='F9AE62', d3='EF7C78', d3b='FBD562', d3d='FBD562', d4='F9AE62', d4b='79C9C0', d5='B98660',
                 l1='B99AE6', l2='F9B9CB', l3='FBD562', l4='F9B9CB', l5='B99AE6', l1b='79C9C0', l5b='79C9C0', l3b='F9AE62'),
    'rain': dict(u1='F9B9CB', u2='FBD562', u3='79C9C0', u4='B99AE6', o1='EF7C78', o2='FBD562', o3='79B4EC', o4='F9B9CB', o5='9AD493', o6='FBD562', u5='FFFFFF', u6='F9AE62', o3b='FFFFFF', o4b='FFFFFF',
                 m1='EF7C78', m2='FFFFFF', m3='FBD562', m4='B98660', m1b='F9B9CB', m5='79B4EC'),
    'dragon': dict(k1='9AD493', k2='FBD562', k3='B99AE6', k4='F9AE62', t1='F9B9CB', t2='FFFFFF', t3='79C9C0', t4='EF7C78', t5='FBD562', t6='79B4EC', t7='FBD562', t8='B99AE6',
                   f1='EF7C78', f2='79B4EC', f3='FBD562', f4='9AD493', f5='B99AE6', f1b='FFFFFF', f2b='FFFFFF', f4b='FFFFFF', f5b='FFFFFF', f3c='EF7C78'),
    'train': dict(z1='79B4EC', z2='EF7C78', z3='FBD562', z4='F9AE62', z5='B99AE6', z6='FFFFFF', z1b='FBD562', z2b='F9AE62', z2c='F9AE62', r1='EF7C78', r2='F9AE62', r3='FBD562', r4='9AD493', r5='79B4EC',
                  q1='F9B9CB', q2='FBD562', q3='F9AE62', q4='B98660', q5='EF7C78', q6='79B4EC', q1b='EF7C78', q2b='F9AE62', q2e='F9AE62', q2c='F9AE62', q2f='F9AE62', q3b='9AD493', q3c='9AD493'),
    'butterfly': dict(p1='F9B9CB', p2='EF7C78', p3='9AD493', p4='FBD562', p5='F9AE62', c1='79C9C0', c2='F9AE62', c3='79C9C0', c4='F9AE62', c5='9AD493',
                      c6='FBD562', c7='F9AE62', c8='EF7C78', v5='F9B9CB',
                      v1='FBD562', v2='EF7C78', v3='B99AE6', v4='FFFFFF'),
    'egg': dict(e1='F9B9CB', e2='FBD562', e3='79C9C0', e4='B99AE6', n1='F9AE62', n2='B98660', n3='FFFFFF', n4='EF7C78',
                g1='9AD493', g2='EF7C78', g3='B99AE6', g4='79B4EC', g4b='FBD562', g5='9AD493', g2b='F9AE62', e2b='F9AE62', n1b='FBD562', n2b='F9B9CB', n2d='F9B9CB'),
    'chameleon': dict(a1='9AD493', a2='79C9C0', a3='FBD562', b1='B99AE6', b2='9AD493', b3='F9B9CB', c1='EF7C78', c2='FBD562', c3='F9AE62'),
}
