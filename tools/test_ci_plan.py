#!/usr/bin/env python3
"""Tests of tools/ci_plan.py. Run: python3 -I tools/test_ci_plan.py"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import ci_plan  # noqa: E402

F = ci_plan.TEST_FILE
OLD = """import XCTest

final class ScreenshotTests: XCTestCase {
    private var app: XCUIApplication!
    private var storyPage: XCUIElement { app.images["story-page"].firstMatch }

    override func setUp() {
        app = XCUIApplication()
    }

    func testTour() {
        shot("1")
    }

    func testMemory() {
        func card(_ i: Int) -> XCUIElement {
            app.buttons["card-\\(i)"]
        }
        card(1).tap()
        shot("2")
    }

    func testMaze() { shot("3") }

    func testStory() {
        touchStory()
    }

    private func touchStory() {
        storyPage.tap()
    }

    func testJigsaw() {
        openJigsaws(
            1)
        shot("4")
    }

    private func openJigsaws(
        _ n: Int
    ) {
        app.buttons["jigsaw"].tap()
    }

    func testScreensGames() {
        shot("5")
    }

    private func shot(_ name: String) {
        app.tap()
    }
}
"""


def picked(new, files=(F,)):
    return [n for m in ci_plan.plan(list(files), OLD, new)["matrix"] for n in m["tests"].split(",")]


def edit(old, new):
    assert OLD.count(old) == 1, old
    return OLD.replace(old, new)


parts = ci_plan.split_tests(OLD)
assert {n for n in parts if n.startswith("test")} == {
    "testTour", "testMemory", "testMaze", "testStory", "testJigsaw", "testScreensGames"}
assert "card(1)" in parts["testMemory"] and "storyPage" not in parts[""]
MEMORY = edit("card(1).tap()", "card(2).tap()")

# Main: no test file given, so the full tour, as before.
assert ci_plan.plan([F])["matrix"] == ci_plan.FULL
assert ci_plan.plan(["tools/ci_plan.py"])["matrix"] == ci_plan.FULL

# Pull request.
assert picked(OLD) == []
assert picked(MEMORY) == ["testMemory"]
assert picked(edit("        card(1).tap()", "        // a comment\n\n        card(1).tap()")) == []
assert picked(MEMORY, [F, "tools/ci_plan.py", "Colouring/Screens/MemoryView.swift"]) == ["testMemory"]
assert picked(MEMORY, [F, "Colouring/Screens/CountGameView.swift"]) == ["testMemory", "testCountGame"]
assert picked(edit('shot("3")', 'shot("9")')) == ["testMaze"]
assert picked(edit("func testMaze()", "func testMaze2()")) == ["testMaze2"]
assert picked(edit("    func testMaze()", "    func testNew() {\n        shot(\"6\")\n    }\n\n    func testMaze()")) == ["testNew"]
# A helper or a property runs the tests that use it, also through another helper, but only a few of them.
assert picked(edit("storyPage.tap()", "storyPage.press()")) == ["testStory"]
assert picked(edit('images["story-page"]', 'buttons["story-page"]')) == ["testStory"]
assert picked(edit('buttons["jigsaw"]', 'images["jigsaw"]')) == ["testJigsaw"]
assert len(picked(edit("        app.tap()", "        app.press()"))) == ci_plan.HELPER_SAMPLE
assert len(picked(edit("app = XCUIApplication()", "app = XCUIApplication(1)"))) == ci_plan.HELPER_SAMPLE
# The tests of group d keep their small iPad.
assert ci_plan.plan([F], OLD, edit('shot("5")', 'shot("9")'))["matrix"] == [
    {"shard": "picked-d", "tests": "testScreensGames", "device": ci_plan.FULL[3]["device"]}]
# A file without a rule still runs the full tour.
assert ci_plan.plan([F, "Colouring/App/Router.swift"], OLD, OLD)["matrix"] == ci_plan.FULL
print("ci_plan: all tests passed")
