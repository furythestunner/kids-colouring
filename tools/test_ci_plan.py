#!/usr/bin/env python3
"""Tests of tools/ci_plan.py. Run: python3 -I tools/test_ci_plan.py"""
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import ci_plan  # noqa: E402

F = ci_plan.TEST_FILE
OLD = (pathlib.Path(__file__).resolve().parent.parent / F).read_text(encoding="utf-8")


def picked(new, files=(F,)):
    return [n for m in ci_plan.plan(list(files), OLD, new)["matrix"] for n in m["tests"].split(",")]


def edit(name, line="        pause(9)"):
    """Add a line at the start of one function."""
    new, n = re.subn(r"(?m)^(    (?:\w+ )*func " + name + r"\(.*\{)$", lambda m: m.group(1) + "\n" + line, OLD)
    assert n >= 1, name
    return new


# Every function is found and holds only its own code.
parts = ci_plan.split_tests(OLD)
assert {n for n in parts if n.startswith("test")} == set(re.findall(r"(?m)^    func (test\w+)", OLD))
assert parts[""].count("\n") < 20, parts[""]

# Main: no test file given, so the full tour, as before.
assert ci_plan.plan([F])["matrix"] == ci_plan.FULL
assert ci_plan.plan(["tools/ci_plan.py"])["matrix"] == ci_plan.FULL

# Pull request.
assert picked(OLD) == []
assert picked(edit("testMemory")) == ["testMemory"]
assert picked(edit("testMemory", "        // only a comment")) == []
assert picked(edit("testMemory"), [F, "tools/ci_plan.py", "Colouring/Screens/MemoryView.swift"]) == ["testMemory"]
assert picked(edit("testMemory"), [F, "Colouring/Screens/CountGameView.swift"]) == ["testMemory", "testCountGame"]
new_test = OLD.replace("    func testMaze() {", "    func testBrandNew() {\n        pause(1)\n    }\n\n    func testMaze() {")
assert picked(new_test) == ["testBrandNew"]
assert picked(OLD.replace("func testMaze()", "func testMaze2()")) == ["testMaze2"]
# A shared helper runs a few of its tests, not all.
assert len(picked(edit("shot"))) == ci_plan.HELPER_SAMPLE
assert len(picked(edit("setUp"))) == ci_plan.HELPER_SAMPLE
assert set(picked(edit("openJigsaws"))) == {"testJigsaw", "testJigsawCorner"}
# The tests of group d keep their small iPad.
assert ci_plan.plan([F], OLD, edit("testScreensGames"))["matrix"] == [
    {"shard": "picked-d", "tests": "testScreensGames", "device": ci_plan.FULL[3]["device"]}]
# A file without a rule still runs the full tour.
assert ci_plan.plan([F, "Colouring/App/Router.swift"], OLD, OLD)["matrix"] == ci_plan.FULL
print("ci_plan: all tests passed")
