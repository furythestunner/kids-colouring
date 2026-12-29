#!/usr/bin/env python3
"""Pick the UI tests for a change. Reads changed file names on stdin, prints a JSON test matrix.

Used by .github/workflows/tour.yml. Output: {"run": bool, "matrix": [...]}.
A file with no rule below means "run the full tour". Art, sound, text and theme files run no test:
the smoke test in build.yml covers them, and the nightly full tour catches the rest.
"""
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
    (r"^Colouring/Screens/LevelPicker\.swift$", ["testPuzzle", "testMemory", "testMaze", "testCountGame", "testWhatNext", "testBalloons", "testPaperAndScratch", "testJigsawCorner"]),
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
    (r"^Colouring/Screens/AudioBookView\.swift$|^Colouring/Model/(AudioBook|ThemeSync)\.swift$", ["testAudioBook"]),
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
    (r"^Colouring/Screens/ThemeFoldersView\.swift$", ["testMascotSheets", "testModes", "testParts", "testFavourites"]),
]

# No test needed: art, sounds, fonts, strings, theme data.
NO_TEST = r"^(Resources/|Colouring/Sounds/|Colouring/Voice/|Colouring/Fonts/|Colouring/hu\.lproj/|Colouring/Assets\.xcassets/)"


def plan(files):
    tests = []
    for f in files:
        f = f.strip()
        if not f:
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
    return {"run": True, "matrix": [{"shard": "picked", "tests": ",".join(tests)}]}


if __name__ == "__main__":
    print(json.dumps(plan(sys.stdin.read().splitlines()), separators=(",", ":")))
