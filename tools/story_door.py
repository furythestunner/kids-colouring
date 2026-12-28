"""The story "A színes ajtó" of the Mese game: the colour of the door decides which world opens behind it.

draw_story.py draws it; see there for the format. Its pages 3, 5 and 6 have one version for each world ("doors"); the
scenery and the text differ, the frame is the same. The friends come from the other books and wear the colours of the door.
"""
from draw_story import (WHITE, area, at, cloud, colouring, eye, flower, grass, kind, layer, moved, nth, oval, picture, repaint, shape, star, stroke, wears, whale, zones)
from story_tales import (CAT, CREAM, GIRL, SNOW, bloom, bunny, butterfly, dragon, flakes, ground, heart, mirror, mushroom, night, pine, shell, snowman,
                         sun, tree)

FRAME = 'M-150 250V-90C-150 -200 -80 -260 0 -260S150 -200 150 -90V250H112V-90C112 -176 62 -222 0 -222S-112 -176 -112 -90V250Z'
PANEL = 'M-112 250V-90C-112 -176 -62 -222 0 -222S112 -176 112 -90V250Z'


def leaf_of_door():
    out = area('d1', PANEL, 5) + area('d3', heart(0, -92, 2.5), 5) + area('d4', oval(76, 56, 20, 20), 5)
    return out + area('d6', 'M-88 112H-12V222H-88Z', 5) + area('d6b', 'M12 112H88V222H12Z', 5)


def frame():
    """Seven stones round the door."""
    stones = ['M-200 60H-90V300H-200Z', 'M-200 -90H-90V60H-200Z', 'M-200 -90H0L-86 -300H-200Z', 'M200 60H90V300H200Z', 'M200 -90H90V60H200Z', 'M200 -90H0L86 -300H200Z']
    return zones('d2', FRAME, stones)


def step():
    return zones('d5', 'M-176 246H176Q188 246 188 258V272Q188 284 176 284H-176Q-188 284 -188 272V258Q-188 246 -176 246Z', ['M-62 200H62V300H-62Z', 'M62 200H200V300H62Z'])


def door():
    return leaf_of_door() + frame() + step()


def open_door(inside):
    """The leaf is turned to the left, on its hinges."""
    turned = [moved(it, lambda x, y: (-146 - (x + 112) * .52, y + (x + 112) * .1)) for it in leaf_of_door()]
    return inside + turned + frame() + step()


def ball(x, y, k):
    out = zones('l1', oval(0, 0, 100, 100), ['M-120 0H120V120H-120Z'])
    for name, m in (('l2', -1), ('l3', 1)):
        out += zones(name, f'M0 -100C{m * 34} -60 {m * 34} 60 0 100C{m * 70} 100 {m * 100} 50 {m * 100} 0S{m * 70} -100 0 -100Z',
                     [f'M0 0H{m * 120}V120H0Z', f'M0 -100C{m * 86} -70 {m * 86} 70 0 100H{m * 120}V-100Z',
                      f'M{m * 64.5} 0C{m * 64.5} 42.5 {m * 43} 85 0 100H{m * 120}V0Z'])
    out += area('l4', heart(0, 8, 1.45), 5)
    return at(x, y, k, out + stroke('M-66 -40Q-52 -66 -30 -76', WHITE, 9, alpha=.8))


def fish(x, y, k, fill, flip=False):
    it = shape('M-44 0C-20 -34 26 -30 42 0C26 30 -20 34 -44 0Z', fill) + shape('M-38 0L-74 -26V26Z', fill) + eye(20, -6, 6)
    return at(x, y, k, mirror(it) if flip else it)


def weed(x, y, k=1.0, c='6FBF9A'):
    return at(x, y, k, shape('M-14 0C-40 -60 10 -90 -14 -150C-20 -180 0 -196 6 -170C24 -110 -10 -70 14 0Z', c) + shape('M16 0C0 -40 44 -64 34 -110C44 -124 56 -110 54 -92C52 -50 30 -40 40 0Z', c))


def bubbles(spots):
    return [it for x, y, r in spots for it in shape(oval(x, y, r, r), 'E6F6FF', 3, alpha=.75)]


def cloud_floor(y, c):
    return shape(f'M-394 {y + 30}' + 'q42 -70 90 -14q40 -56 86 4' * 11 + 'V1100H-394Z', c)


def backdrop(w):
    """The sky colour and the scenery of a world."""
    if w == 'sea':
        return '8CCBEF', (shape('M120 -20L-60 768H90L230 -20ZM560 -20L520 768H700L690 -20Z', WHITE, 0, alpha=.13) + ground((610, 'Q200 560 560 610T1424 590'), 'F6E2B3')
                          + weed(965, 640, 1.2) + weed(430, 610, .7) + weed(30, 690, .9) + fish(470, 130, .8, 'F9AE62') + fish(930, 110, .65, 'F9B9CB', True) + shell(560, 720, 'F9B9CB') + shell(880, 730, WHITE, .8)
                          + bubbles(((420, 300, 12), (445, 250, 8), (620, 90, 11), (980, 350, 10), (60, 130, 13), (85, 90, 7))))
    if w == 'forest':
        return 'D6EED3', (ground((470, 'Q200 400 560 450T1424 420'), 'BFE0BE') + tree(420, 440, .95) + tree(620, 420, .8, '8CCB94') + tree(975, 460, 1.2) + tree(40, 440, 1.1, '8CCB94')
                          + ground((610, 'Q300 560 700 610T1424 590'), 'A3D3A0') + grass(470, 740) + grass(900, 735)
                          + at(420, 715, .22, plain_colour(mushroom(), dict(m1='EF7C78', m2=WHITE, m3=CREAM, m4='B98660', m5='FFE08A'))))
    if w == 'meadow':
        pink = plain_colour(bloom(), dict(p1='F9B9CB', p2='F9B9CB', p3='9AD493', p4='FBD562', p5='F9AE62'))
        gold = plain_colour(bloom(), dict(p1='FBD562', p2='F9AE62', p3='9AD493', p4='FFF0D2', p5='F9B9CB'))
        return 'FFF0C2', (sun(410, 115, 44) + ground((520, 'Q200 440 600 500T1424 470'), 'D5EBB4') + at(960, 500, .75, pink) + at(400, 500, .5, gold) + at(610, 510, .42, pink) + at(40, 520, .55, gold)
                          + ground((620, 'Q300 570 700 620T1424 600'), 'BEE0A0') + flower(480, 735, 'F9B9CB') + flower(900, 740, WHITE) + flower(610, 720, 'F9AE62'))
    if w == 'mountain':
        return 'FBD9C4', (shape('M330 540L500 200Q560 176 620 200L800 540Z', 'D9A3A8') + shape('M470 258L500 200Q560 176 620 200L652 260Q626 284 606 256Q580 300 556 260Q530 290 508 254Q490 280 470 258Z', 'EF7C78')
                          + shape(oval(560, 130, 44, 30), 'FFF1E4', 3.5) + shape(oval(610, 84, 30, 21), 'FFF1E4', 3.5) + shape('M-400 560L-120 330L60 500L190 380L350 560ZM700 560L900 340L1000 440L1130 330L1424 560Z', 'E8BDB4', 3.5)
                          + ground((550, 'Q300 490 700 550T1424 520'), 'F3C99B') + ground((640, 'Q300 600 700 640T1424 620'), 'EDB884'))
    if w == 'night':
        return '6F78C4', (night(410, 125, .6) + cloud(930, 160, .8, 'A9AFE6') + cloud_floor(590, 'A9AFE6') + cloud_floor(660, 'C9CDF3'))
    return 'D3E4F7', (ground((500, 'Q-160 430 60 460Q300 520 560 440T1424 430'), 'EEF6FF') + pine(420, 480, .8) + pine(970, 480, 1) + pine(610, 460, .6) + pine(30, 470, .7)
                      + ground((620, 'Q300 570 700 620T1424 600'), WHITE))


def plain_colour(items, colours):
    """Things of other books in fixed colours: nothing to colour here."""
    return [{**{k: v for k, v in it.items() if k != 'area'}, 'fill': colours[kind(it['area'])]} if 'area' in it else it for it in items]


ALL = lambda p, s: dict(zip(p.split(), s.split()))

# world: friend (in the colours of the door), its place on page 3, on page 5, in the open door on page 6; the ball on page 5; the texts
WORLDS = {
    'sea': (lambda s=False: wears(repaint(whale(spout=s), ALL('w1 w2 w3 w4 w5 w6', 'd1 d2 d3 d4 d4 d2'))), (735, 370, .85), (520, 520, .85), (-14, 60, .3), (446, 262, .62),
            'Kinyílt az ajtó, és mögötte ott hullámzott a tenger! Sós szellő fújt, és a homok meleg volt a talpuk alatt. Egy bálna bukkant ki a vízből, és vidáman fújt egyet: „Sziasztok, itt lakom!” „Nézd, pont olyan színű, mint az ajtó!” – kiáltott fel a cica.',
            'A bálna felfelé fújta a vízsugarát, és a labda táncolt rajta a levegőben. Fel-le, fel-le, mint egy szökőkútban! „Hopp, le ne essen!” – nevetett a hercegnő. A cica tapsolt, a bálna pedig vidáman pislogott.'),
    'forest': (lambda s=False: wears(tinted_bunny()), (765, 465, 1.25), (515, 520, 1.05), (0, 110, .62), (520, 218, .62),
               'Kinyílt az ajtó, és mögötte ott susogott az erdő! Madarak csiripeltek, és friss fenyőillat szállt. A fák közül egy kisnyúl ugrált elő: „Sziasztok, itt lakom!” „Nézd, pont olyan színű, mint az ajtó!” – kiáltott fel a cica.',
               'A kisnyúl a hosszú fülével pöckölte a labdát, pattin-pattan! Aztán a feje tetejére gurította. „Hopp, le ne essen!” – nevetett a hercegnő. A cica is megpróbálta a fülével, de a labda elgurult, és mindannyian jót kacagtak.'),
    'meadow': (lambda s=False: wears(repaint(butterfly(), ALL('c1 c2 c3 c4 c5 c6 c7 v1 v2 v3 v4 v5', 'd1 d2 d1 d2 d4 d4 d3 d3 d3 d3 d3 d2'))), (735, 330, .95), (650, 255, .8), (0, 20, .34), (640, 425, .6),
               'Kinyílt az ajtó, és mögötte ott virágzott a rét! Méhecskék zümmögtek, és édes virágillat szállt. Egy pillangó libbent eléjük: „Sziasztok, itt lakom!” „Nézd, pont olyan színű, mint az ajtó!” – kiáltott fel a cica.',
               'A pillangó óvatosan felkapta a labdát, és magasra repült vele. Rebb-rebb, egyre feljebb, a virágok fölé! „Hopp, kapjuk el!” – kiáltotta a hercegnő, és kinyújtotta a kezét. A pillangó finoman leejtette a labdát, és a cica elkapta.'),
    'mountain': (lambda s=False: wears(repaint(dragon(), ALL('k1 k2 k3 k4', 'd1 d3 d2 d4'))), (755, 435, 1.05), (520, 490, .92), (0, 100, .36), (520, 228, .62),
                 'Kinyílt az ajtó, és mögötte ott magasodott a tűzhányó! Meleg szél fújt, és a hegy teteje halványan füstölgött. Egy kis sárkány totyogott eléjük: „Sziasztok, itt lakom!” „Nézd, pont olyan színű, mint az ajtó!” – kiáltott fel a cica.',
                 'A kis sárkány a feje tetején egyensúlyozta a labdát, és közben lassan lépegetett. Billeg-ballag, billeg-ballag! „Hopp, le ne essen!” – nevetett a hercegnő. A sárkány nagyon figyelt, és a labda végig fent maradt.'),
    'night': (lambda s=False: [{'glow': [0, 0, 190]}] + wears(repaint(star(face='happy'), ALL('s1 s2 s3 s4 s5 s6', 'd2 d3 d2 d3 d2 d1'))), (750, 340, 1.6), (610, 270, 1.35), (0, 20, .7), (560, 530, .62),
              'Kinyílt az ajtó, és mögötte ott ragyogott a csillagos ég! Puha felhők úsztak, és minden halkan csillogott. A kis csillag ugrált eléjük: „Sziasztok, itt lakom!” „Nézd, pont olyan színű, mint az ajtó!” – kiáltott fel a cica.',
              'A labda a puha felhőkön pattogott, egyre magasabbra, pimm-pamm! A kis csillag utána ugrált, és nagyokat nevetett. „Hopp, el ne gurulj!” – kiáltotta a hercegnő. A cica is felugrott egy felhőre, és az olyan puha volt, mint egy párna.'),
    'snow': (lambda s=False: wears(repaint(stout_arms(snowman()), ALL('h1 h2 h3 h4 h5 h6 h7', 'd1 d2 d3 d1 d4 d4 d2'))), (755, 450, .95), (520, 500, .9), (0, 90, .42), (520, 182, .62),
             'Kinyílt az ajtó, és mögötte ott fehérlett a hófödte domb! Hópelyhek szállingóztak, és ropogott a hó a lábuk alatt. Egy hóember integetett nekik: „Sziasztok, itt lakom!” „Nézd, a sapkája pont olyan színű, mint az ajtó!” – kiáltott fel a cica.',
             'A hóember a feje tetején egyensúlyozta a labdát, és közben óvatosan billegett. Ide-oda, ide-oda! „Hopp, le ne essen!” – nevetett a hercegnő. A cica egy kis hógolyót gurított a labda mellé, hogy legyen neki társa.'),
}


def stout_arms(items):
    """The snowman is small in this book: thicker stick arms, so they show between the body and the mittens."""
    return [{**it, 'line': 13} if it.get('ink') == 'A8754F' else it for it in items]


def tinted_bunny():
    """The rabbit has fixed colours in its own book; here its fur has the colour of the door."""
    out = []
    for it in bunny():
        it = dict(it)
        name = {'E9CDAE': 'd1', 'F9C6CB': 'd3', 'FFF6EA': 'd2'}.get(it.get('fill'))
        if name:
            del it['fill']
            it['area'] = name
        out.append(it)
    return out


HILLS = ground((500, 'Q-200 480 0 450Q260 360 560 450T1040 400Q1130 315 1424 380'), 'CDEBC0')
NEAR = ground((620, 'Q-200 610 -10 590Q420 520 1040 580Q1230 600 1424 590'), 'AEDDA9')
HOME = shape(PANEL, 'CFE5FA', 0) + shape('M-112 250V70Q-20 30 112 84V250Z', 'CDEBC0', 3.5) + shape('M-112 250V150Q0 120 112 160V250Z', 'AEDDA9', 3.5)


def world_pages(w):
    """The pages 3, 5 and 6 of a world."""
    friend, a, b, c, l, say3, say5 = WORLDS[w]
    sky, back = backdrop(w)
    snowing = lambda: [layer(flakes(SNOW), move='slow')] if w == 'snow' else []
    up = 'bob' if w in ('sea', 'meadow', 'night') else None
    three = {'say': say3, 'sky': sky, 'layers': [
        layer(back), layer(at(240, 425, .86, open_door(HOME))),
        layer(at(*a, friend()), move=up, tap=True),
        layer(picture(GIRL, 350, 455, 215), tap=True), layer(picture(CAT, 500, 490, 195), tap=True)] + snowing()}
    five = {'say': say5, 'sky': sky, 'layers': [
        layer(back), layer(at(*b, friend(True)), move=up, tap=True), layer(ball(*l), move='bob', tap=True),
        layer(picture(GIRL, 30, 400, 290), tap=True), layer(picture(CAT, 730, 430, 265, flip=True), tap=True)] + snowing()}
    floor = {'sea': 'F6E2B3', 'forest': 'A3D3A0', 'meadow': 'BEE0A0', 'mountain': 'EDB884', 'night': 'C9CDF3', 'snow': WHITE}[w]
    inside = shape(PANEL, sky, 0) + [{'glow': [0, 40, 150]}] + shape('M-112 250V190Q0 160 112 196V250Z', floor, 3.5) + at(*c, friend())
    six = {'say': 'Lassan esteledett, ideje volt hazamenni. Elköszöntek az új barátjuktól, és visszaléptek az ajtón a rétre. Az ajtó ott maradt a fűben, és halványan világított. „Holnap visszajövünk?” – kérdezte a cica. „Igen, és ha más színűre festjük, egészen máshová nyílik majd!” – mosolygott a hercegnő. Jó éjszakát!', 'sky': '7F8CCB', 'layers': [
        layer(night(170, 140), ground((500, 'Q-200 480 0 450Q260 360 560 450T1040 400Q1130 315 1424 380'), '7FB08E'), ground((620, 'Q-200 610 -10 590Q420 520 1040 580Q1230 600 1424 590'), '8FC093'),
              [{'glow': [580, 400, 330]}]),
        layer(at(580, 395, 1.02, open_door(inside)), tap=True),
        layer(picture(GIRL, 120, 440, 260), tap=True), layer(picture(CAT, 715, 440, 235, flip=True), tap=True),
        layer(ball(800, 712, .42), tap=True)]}
    return [three, five, six]


# The paint of the door leaf -> the world behind it. Any other colour, and a door left white, opens to the snow.
RULE = {'EF7C78': 'mountain', 'F9AE62': 'mountain', 'FBD562': 'meadow', 'F9B9CB': 'meadow', '9AD493': 'forest', 'B98660': 'forest',
        '79C9C0': 'sea', '79B4EC': 'sea', 'B99AE6': 'night'}

COVER = dict(d1='79B4EC', d3='FBD562', d4='EF7C78', d5='79C9C0', d6='9AD493', d2c='F9AE62', d2f='F9AE62', d2='F9B9CB',
             l1='FBD562', l2='EF7C78', l3='79B4EC', l4='FFFFFF', l2b='F9AE62', l3b='B99AE6', l2c='F9B9CB', l3c='9AD493', l2d='EF7C78', l3d='79C9C0')


def doorstory():
    white_door = plain_colour(door(), dict(d1=WHITE, d2=WHITE, d3=WHITE, d4=WHITE, d5=WHITE, d6=WHITE))
    bits = grass(130, 735) + grass(880, 725) + flower(250, 740, 'F9B9CB') + flower(800, 745, WHITE) + flower(940, 655, 'FBD562')
    three, five, six = world_pages('snow')
    return {'id': 'door', 'title': 'A színes ajtó', 'cover': 5, 'pages': [
        {'say': 'Egy szép napon a hercegnő és a cica egy fehér ajtót talált a réten. Se ház, se fal, csak egy ajtó állt a fűben! A cica körbeszaladta, de mögötte is csak a rét volt. „Ez furcsa” – mondta a hercegnő. „Vajon hová nyílik?”', 'sky': 'CFE5FA', 'layers': [
            layer(cloud(250, 150, 1), cloud(780, 130, .8), HILLS, NEAR, bits), layer(at(520, 390, .98, white_door), tap=True),
            layer(picture(GIRL, 40, 330, 330), tap=True), layer(picture(CAT, 690, 350, 310, flip=True), tap=True)]},
        colouring('Színezd ki az ajtót! Amilyen színű lesz, olyan világ nyílik mögötte.', at(560, 310, 1.12, door()), picture(CAT, 90, 340, 265)),
        three,
        colouring('Játsszunk együtt egy labdával! Színezd ki a labdát, ahogy neked tetszik!', ball(570, 365, 2.2), picture(GIRL, 40, 370, 285)),
        five, six],
        'doors': {'area': 'd1', 'rule': RULE, 'pages': {w: dict(zip('245', world_pages(w))) for w in WORLDS if w != 'snow'}}}
