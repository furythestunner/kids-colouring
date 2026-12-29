#!/usr/bin/env python3
"""Pick the UI tests for a change. Reads changed file names on stdin, prints a JSON test matrix.

Used by .github/workflows/tour.yml. Output: {"run": bool, "matrix": [...]}.
A file with no rule below means "run the full tour". Art, sound, text and theme files run no test:
the smoke test in build.yml covers them, and the nightly full tour catches the rest.

A pull request passes --old-tests and --new-tests (the test file before and after the change). Then a change to the
test file runs only the tests whose code changed, and a change to this script runs none. Main passes neither.
"""
import argparse
import json
import re
import sys

FULL = [
    {"shard": "a", "tests": "testTour,testModes,testBarrier,testFavourites,testJigsaw,testJigsawCorner,testPuzzle,testRailway"},
    {"shard": "b", "tests": "testPixel,testPaperAndScratch,testMirrorMenu,testMenuTabs,testBin,testStickerScene,testAquarium,testScribblePet"},
    {"shard": "c", "tests": "", "skip": "testTour,testModes,testBarrier,testFavourites,testJigsaw,testJigsawCorner,testPuzzle,testRailway,testPixel,testPaperAndScratch,testMirrorMenu,testMenuTabs,testBin,testStickerScene,testAquarium,testScribblePet,testScreensDrawing,testScreensBoard,testScreensModes,testScreensParts,testScreensLearning,testScreensGames,testScreensPuzzle"},
    # Every screen, lying and standing, on a screen of 768 x 1024 points: the size of the child's iPad (6th generation).
    {"shard": "d", "tests": "testScreensDrawing,testScreensBoard,testScreensModes,testScreensParts,testScreensLearning,testScreensGames,testScreensPuzzle", "device": "iPad mini (5th generation)"},
]

# file pattern -> tests. Order does not matter.
RULES = [
    (r"^Colouring/Screens/Pixel(GameView|Grid)\.swift$|^Colouring/Model/PixelArt\w*\.swift$", ["testPixel"]),
    (r"^Colouring/Screens/CountGameView\.swift$", ["testCountGame"]),
    (r"^Colouring/Screens/ParosView\.swift$", ["testPairsGame"]),
    (r"^Colouring/Screens/Maze(View|Scenery)\.swift$|^Colouring/Model/Maze\.swift$", ["testMaze"]),
    (r"^Colouring/Screens/MemoryView\.swift$", ["testMemory"]),
    (r"^Colouring/Screens/WhatNextView\.swift$", ["testWhatNext"]),
    (r"^Colouring/Model/ColouredSheet\.swift$", ["testPuzzle", "testMemory", "testMaze"]),
    (r"^Colouring/Screens/LevelPicker\.swift$", ["testPuzzle", "testMemory", "testMaze", "testCountGame", "testWhatNext", "testBalloons", "testColourMix", "testPaperAndScratch", "testJigsawCorner"]),
    (r"^Colouring/Screens/PuzzleView\.swift$|^Colouring/Model/(PuzzleArt|PuzzlePicks)\.swift$", ["testPuzzle", "testJigsaw"]),
    (r"^Colouring/Screens/Jigsaw(View|Board)\.swift$|^Colouring/Model/JigsawGame\.swift$", ["testJigsaw", "testJigsawCorner"]),
    (r"^Colouring/Screens/LetterHuntView\.swift$", ["testLetterHunt"]),
    (r"^Colouring/Screens/ColourMixView\.swift$", ["testColourMix"]),
    (r"^Colouring/Screens/BalloonGameView\.swift$", ["testBalloons"]),
    (r"^Colouring/Screens/Railway(View|Board)\.swift$|^Colouring/Model/Rail(way|Join)\.swift$", ["testRailway"]),
    (r"^Colouring/Screens/DressUpView\.swift$|^Colouring/Model/DressClothes\.swift$", ["testDressUp"]),
    (r"^Colouring/Screens/Sticker(Scene\w*|Board)\.swift$|^Colouring/Model/FigureCut\.swift$", ["testStickerScene"]),
    (r"^Colouring/Screens/Aquarium\w*\.swift$|^Colouring/Model/FigureCut\.swift$", ["testAquarium"]),
    (r"^Colouring/Screens/ScribblePet\w*\.swift$|^Colouring/Model/ScribblePet\.swift$", ["testScribblePet"]),
    (r"^Colouring/Screens/AudioBook(View|Shelf)\.swift$|^Colouring/Model/(AudioBook|ThemeSync)\.swift$", ["testAudioBook"]),
    (r"^Colouring/Screens/Story(View|ShelfView)\.swift$|^Colouring/Model/Story\.swift$|^Colouring/Stories/", ["testStory", "testStoryShelf", "testStoryBooks", "testStoryDoor"]),
    (r"^Colouring/Model/Learning\.swift$", ["testLearning", "testNumbersAndWord", "testNumbersAllParts", "testNumbersVeilSwitch"]),
    (r"^Colouring/Screens/TraceView\.swift$", ["testTracePicture", "testTraceNextAfter20"]),
    (r"^Colouring/Model/LearnSettings\.swift$|^Colouring/Screens/LetterSetSettings\.swift$",
     ["testLetterSet", "testPairsGame", "testLetterHunt", "testBalloons", "testTraceNextAfter20"]),
    (r"^Colouring/Screens/Scratch(View|Surface|Controls)\.swift$", ["testPaperAndScratch", "testParentGateAndScratchNext", "testTreasure"]),
    (r"^Colouring/Screens/TreasureView\.swift$", ["testTreasure"]),
    (r"^Colouring/Screens/MirrorMenu\.swift$", ["testMirrorMenu"]),
    (r"^Colouring/Screens/ObjectPicture\.swift$", ["testCountGame", "testPairsGame", "testLearning"]),
    (r"^Colouring/Screens/(MenuOrder|HomeView)\.swift$", ["testMenuOrder", "testMenuTabs"]),
    (r"^Colouring/Screens/(MenuCards|GalleryView)\.swift$", ["testMenuTabs", "testBin"]),
    (r"^Colouring/Model/EasyNumbers\.swift$", ["testEasyNumbers"]),
    (r"^Colouring/Screens/ParentArea\.swift$", ["testParentGateAndScratchNext", "testJigsaw"]),
    (r"^Colouring/Screens/SoundPanel\.swift$|^Colouring/App/(Sound|Speech)\.swift$", ["testSoundAndPortrait"]),
    (r"^Colouring/Model/SoundPack\.swift$", ["testSoundAndPortrait", "testAquarium", "testRailway"]),
    (r"^Colouring/Model/(VoicePack|MusicPack)\.swift$", ["testSoundAndPortrait"]),
    (r"^Colouring/Model/Favourites\.swift$", ["testFavourites"]),
    (r"^Colouring/Assets\.xcassets/mascot_|^Colouring/Screens/(MascotDancer|Celebration)\.swift$", ["testMascots", "testMascotParty"]),
    (r"^Colouring/Screens/(MascotDancer|MenuGreeting)\.swift$", ["testMenuGreeting"]),
    (r"^Colouring/Screens/(MascotDancer|WelcomeView)\.swift$", ["testWelcome"]),
    (r"^Colouring/Screens/ThemeFoldersView\.swift$", ["testMascotSheets", "testModes", "testParts", "testFavourites", "testHiddenPictures"]),
]

# No test needed: art, sounds, fonts, strings, theme data.
NO_TEST = r"^(Resources/|Colouring/Sounds/|Colouring/Voice/|Colouring/Fonts/|Colouring/hu\.lproj/|Colouring/Assets\.xcassets/)"

TEST_FILE = "ColouringUITests/ScreenshotTests.swift"
SMALL_IPAD = FULL[3]["tests"].split(",")  # these tests need the small iPad of group d
HELPER_SAMPLE = 3  # a changed helper runs at most this many of the tests that use it


def split_tests(text):
    """Cut the test file into {name: code}, one part per function or property. Other code goes under the key "".

    Blank lines and comment lines are dropped, so a change to them runs no test.
    Functions with the same name are joined.
    """
    parts, name = {"": ""}, ""
    for line in text.splitlines():
        if not line.strip() or line.strip().startswith("//"):
            continue
        start = re.match(r"    (?:\w+ )*(?:func|var|let) (\w+)", line)
        if start:
            name = start.group(1)
        parts[name] = parts.get(name, "") + line + "\n"
        # The part ends at its closing bracket, or on its own line when it opens none.
        if re.match(r"    [}\])]\S*$", line) or (start and not line.rstrip().endswith(("{", "(", "["))):
            name = ""
    return parts


def changed_tests(old, new):
    """The tests whose own code changed, plus a few tests for each changed helper."""
    old, new = split_tests(old), split_tests(new)
    tests = [n for n in new if n.startswith("test") and new[n] != old.get(n)]
    helpers = [n for n in new if not n.startswith("test") and new[n] != old.get(n)]
    for helper in helpers:
        if helper in ("", "setUp"):  # shared by every test
            users = [n for n in new if n.startswith("test")]
        else:
            names, grew = {helper}, True
            while grew:  # a helper can be used through another helper
                more = {n for n, code in new.items() if n and n not in names
                        and any(re.search(r"(?<![.\w])" + h + r"\b", code) for h in names)}
                names |= more
                grew = bool(more)
            users = [n for n in new if n in names and n.startswith("test")]
        missing = HELPER_SAMPLE - len([n for n in users if n in tests])
        tests += [n for n in users if n not in tests][:max(0, missing)]
    return tests


def plan(files, old_tests=None, new_tests=None):
    pull_request = old_tests is not None and new_tests is not None
    tests = []
    for f in files:
        f = f.strip()
        if not f:
            continue
        if pull_request and f == TEST_FILE:
            tests += [n for n in changed_tests(old_tests, new_tests) if n not in tests]
            continue
        if pull_request and f == "tools/ci_plan.py":
            continue
        hit = False
        for pat, names in RULES:
            if re.search(pat, f):
                hit = True
                tests += [n for n in names if n not in tests]
        if hit:
            continue
        if re.search(NO_TEST, f):
            continue
        if f.startswith(("Colouring/", "ColouringUITests/")) or f in ("project.yml", ".github/workflows/tour.yml", "tools/ci_plan.py"):
            return {"run": True, "matrix": FULL}
        # anything else (docs, notes, other workflows): no tour
    if not tests:
        return {"run": False, "matrix": []}
    matrix = []
    first = [n for n in tests if n not in SMALL_IPAD]
    small = [n for n in tests if n in SMALL_IPAD]
    if first:
        matrix.append({"shard": "picked", "tests": ",".join(first)})
    if small:
        matrix.append({"shard": "picked-d", "tests": ",".join(small), "device": FULL[3]["device"]})
    return {"run": True, "matrix": matrix}


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--old-tests", help="the test file before the pull request")
    ap.add_argument("--new-tests", help="the test file of the pull request")
    a = ap.parse_args()
    texts = [read(a.old_tests), read(a.new_tests)] if a.old_tests and a.new_tests else []
    print(json.dumps(plan(sys.stdin.read().splitlines(), *texts), separators=(",", ":")))
