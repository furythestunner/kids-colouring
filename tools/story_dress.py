"""Soft details for the picture stories of story_tales.py and story_door.py, in the style of A kis csillag (draw_story.py).

draw_story.py calls dress(book) before it writes a story. A page to colour gets a pale backdrop behind its picture in place
of the plain paper. A page that tells gets a little more sky: haze, birds, or more stars at night. Nothing here takes a
tap or a colour: no area, and every item goes into the first layer of the page, behind the things the child touches.
"""
import math

from draw_story import (WHITE, _band, _bird, _soft_cloud, _water_drops, flower, grass, oval, shape, stroke,
                        twinkle)

GREEN_BAND = 'M-400 585Q120 535 520 570T1424 555V1100H-400Z'


def _clouds(fill=WHITE, alpha=.72):
    return _soft_cloud(165, 120, .85, fill, alpha) + _soft_cloud(880, 105, .95, fill, alpha)


def _meadow():
    return (_clouds() + shape(GREEN_BAND, 'E3F0D6', 0)
            + grass(150, 665) + grass(845, 650) + grass(930, 690)
            + flower(230, 690, 'F9B9CB') + flower(810, 685, WHITE) + flower(960, 640, 'FBD562'))


def _snow():
    flakes = [(120, 90, 6), (300, 170, 5), (470, 60, 6), (640, 130, 5), (800, 60, 6), (960, 170, 6), (220, 300, 5), (900, 330, 5),
              (60, 230, 5), (1010, 260, 5)]
    return (_clouds('EEF4FC', .9) + shape(GREEN_BAND, 'EAF2FB', 0)
            + [it for x, y, r in flakes for it in shape(oval(x, y, r, r), 'D3E3F4', 0, alpha=.9)]
            + stroke('M150 650q22 -10 44 0t44 0M790 668q22 -10 44 0t44 0', 'D6E4F3', 4))


def _rain():
    streaks = ''.join(f'M{x} {y}l-8 22' for x, y in ((90, 80), (260, 190), (430, 70), (610, 160), (780, 90), (950, 200), (180, 330), (880, 360)))
    return (_clouds('E3EAF2', .9) + shape(GREEN_BAND, 'E3F0D6', 0) + stroke(streaks, 'C5D9EC', 4, alpha=.8)
            + shape(oval(190, 680, 62, 11), 'D6EAF8', 0) + shape(oval(860, 668, 54, 10), 'D6EAF8', 0)
            + grass(110, 660) + grass(930, 690))


def _sea():
    return (_clouds(WHITE, .65)
            + shape('M-400 595' + 'q48 -18 96 0t96 0' * 10 + 'V1100H-400Z', 'DFF0FA', 0)
            + stroke('M140 660q22 -10 44 0t44 0M760 675q22 -10 44 0t44 0', 'B9DDF5', 4)
            + _water_drops([(175, 255, 9), (905, 245, 10)], 'D4EEFC', 0))


def _beach():
    return (_clouds(WHITE, .65)
            + shape('M-400 560' + 'q48 -18 96 0t96 0' * 10 + 'V1100H-400Z', 'DFF0FA', 0)
            + shape('M-400 640Q200 610 520 630T1424 625V1100H-400Z', 'F7E8C6', 0)
            + shape('M880 690q14 -26 28 0z', 'F9C9CF', 2.5) + shape('M150 700q12 -22 24 0z', 'FCE2B0', 2.5))


def _jungle():
    leaf = lambda x, y, k, turn: _turned(x, y, k, turn, shape('M0 0C40 -60 120 -70 170 -40C120 -10 50 10 0 0Z', 'CFE8C8', 0, alpha=.8))
    return (_clouds(WHITE, .6) + shape(GREEN_BAND, 'DDEFD6', 0)
            + leaf(-110, 120, 1.1, 20) + leaf(1080, 90, 1.1, 160) + leaf(1070, 420, .9, 200)
            + grass(870, 660) + flower(950, 680, 'F9B9CB'))


def _party():
    flags = []
    for i in range(19):
        x = -284 + i * 88
        y = 40 + 18 * math.sin((i - 3) / 12 * math.pi)
        flags += shape(f'M{x - 26} {y}L{x + 26} {y}L{x} {y + 40}Z', ('F9B9CB', 'FBD562', '9AD493', '79B4EC')[i % 4], 0, alpha=.55)
    return _meadow() + stroke('M-320 30Q520 70 1360 30', 'C9B6A0', 3, alpha=.6) + flags


def _turned(x, y, k, turn, items):
    from draw_story import at
    return at(x, y, k, items, turn)


PAPER = {'meadow': _meadow, 'snow': _snow, 'rain': _rain, 'sea': _sea, 'beach': _beach, 'jungle': _jungle, 'party': _party}

# The backdrop of the pages to colour, in their order.
BOOKS = {
    'snow': ('snow', 'snow', 'snow'),
    'rain': ('rain', 'sea', 'meadow'),
    'dragon': ('party', 'party', 'meadow'),
    'train': ('meadow', 'meadow', 'beach'),
    'butterfly': ('meadow', 'meadow', 'meadow'),
    'egg': ('meadow', 'meadow', 'meadow'),
    'chameleon': ('jungle', 'jungle', 'jungle'),
    'door': ('meadow', 'meadow'),
}


def _rgb(sky):
    return tuple(int(sky[i:i + 2], 16) / 255 for i in (0, 2, 4))


def _mood(sky):
    r, g, b = _rgb(sky)
    if .3 * r + .59 * g + .11 * b < .62:
        return 'night'
    if r > b + .05:
        return 'dusk'
    if abs(r - g) < .08 and abs(g - b) < .12 and b < .9:
        return 'rain'
    return 'day'


def _glows(items):
    return [it['glow'] for it in items if 'glow' in it]


def _haze(y, h, fill, alpha):
    """A soft change of colour: three bands, each a little smaller and stronger."""
    return _band(y, h, fill, alpha) + _band(y + h * .15, h * .7, fill, alpha) + _band(y + h * .3, h * .4, fill, alpha)


def _flock(x, y, ink='5C6C8A'):
    return _bird(x, y, .85, ink) + _bird(x + 44, y + 20, .7, ink) + _bird(x + 84, y - 4, .6, ink)


def _meadow_front(right=True):
    left = grass(60, 722) + flower(140, 736, 'F9B9CB') + flower(205, 748, WHITE) + grass(250, 740)
    return left + (flower(880, 740, 'FBD562') + grass(950, 712) + flower(1000, 730, 'F9B9CB') if right else [])


# The pages that tell (1 is the first page) whose own grass reaches the bottom of the page: they get flowers there.
FRONT = {'rain': {1, 3}, 'dragon': {1, 3, 5, 7}, 'train': {1, 3, 5}, 'butterfly': {1, 3, 7}, 'egg': {1, 3, 5},
         'chameleon': {1, 3, 5, 7}}
# Pages whose grass stops short: flowers only on the left (rain page 3: the river is on the right).
LEFT_ONLY = {('rain', 3)}

# Worlds behind the door, by their sky colour (story_door.backdrop): the mood the colour alone would guess wrong.
DOOR_MOOD = {'8CCBEF': 'still',  # under the sea: no haze, no birds
             'FFF0C2': 'day',    # the sunny meadow, not a sunset
             'FBD9C4': 'dusk-still'}  # the mountain: its smoke puffs are where the birds would fly
# Pages that tell (book, page from 1) with their own mood.
PAGE_MOOD = {('egg', 3): 'still',        # the cold wind: no sunny haze, no birds
             ('chameleon', 7): 'day-still'}  # the sun's rays are where the birds would fly


def _sky(page, mood=None):
    """(behind, in front) for the first layer of a page that tells."""
    items = page['layers'][0]['items']
    mood = mood or _mood(page['sky'])
    if mood == 'still':
        return ([], [])
    if mood.endswith('-still'):
        back, _ = _sky(page, mood[:-6])
        return (back, [])
    if mood == 'night':
        lights = _glows(items)
        dots = [(145, 85), (365, 78), (585, 78), (790, 82), (955, 120), (105, 240), (610, 175), (870, 300), (260, 260)]
        dots = [(x, y) for x, y in dots if all(math.hypot(x - a, y - b) > r * .75 for a, b, r in lights)]
        # Behind the clouds and the moon: the stars are far away.
        return (_haze(-10, 220, '3E4A8C', .1) + [it for x, y in dots for it in shape(oval(x, y, 3.2, 3.2), 'FFF3C4', 0, alpha=.85)], [])
    if mood == 'dusk':
        return (_haze(-10, 220, 'F2B2BA', .14) + _haze(300, 260, 'FFF0C8', .1), _flock(560, 70, '8A6B78'))
    if mood == 'rain':
        return ([], [])
    return (_haze(280, 300, WHITE, .08), _flock(560, 70))


def _papers(book):
    """Every page to colour, in order, also behind the doors (they have no pages to colour)."""
    return [p for p in book['pages'] if p.get('areas')]


def dress(book):
    themes = BOOKS[book['id']]
    papers = _papers(book)
    assert len(papers) == len(themes), (book['id'], len(papers))
    for page, theme in zip(papers, themes):
        page['sky'] = 'FFF5DE'
        page['layers'][0]['items'] = PAPER[theme]() + page['layers'][0]['items']
    tellers = [p for p in book['pages'] if not p.get('areas')]
    behind = [p for ps in book.get('doors', {}).get('pages', {}).values() for p in ps.values()]
    tellers += behind
    behind = {id(p) for p in behind}
    done = set()
    for page in tellers:
        if id(page) in done:
            continue
        done.add(id(page))
        n = next((i + 1 for i, p in enumerate(book['pages']) if p is page), None)
        mood = DOOR_MOOD.get(page['sky']) if id(page) in behind else PAGE_MOOD.get((book['id'], n))
        back, front = _sky(page, mood)
        if book['id'] == 'butterfly' and n == 7:
            front = [it for it in front if it.get('ink') != '5C6C8A']  # the butterfly flies where the birds would be
        if n in FRONT.get(book['id'], ()):
            front = front + _meadow_front(right=(book['id'], n) not in LEFT_ONLY)
        first = page['layers'][0]
        first['items'] = [dict(it) for it in back] + first['items'] + [dict(it) for it in front]
    return book
