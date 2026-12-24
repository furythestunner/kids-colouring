"""Self-test for picture_gate.py on made-up pictures: every planted fault must be found by its own rule.

Run: uv run --with pillow --with numpy --with scipy --with pymupdf --with scikit-image python -I tools/test_picture_gate.py
"""
import contextlib
import hashlib
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import picture_gate as g  # noqa: E402
import fitz  # PyMuPDF  # noqa: E402  (after picture_gate, which hushes its rename warning)
import vectorize  # noqa: E402

W, H = 2048, 1536
SID = "test-01-fish"
fails = 0


def expect(name: str, ok: bool, got=""):
    global fails
    fails += not ok
    print(f"{'PASS' if ok else 'FAIL'} {name}" + ("" if ok else f": {got}"))


# ---------- a made-up sheet ----------

def ellipse(cx, cy, rx, ry) -> str:
    """PDF path of an ellipse, given in picture coordinates (y down)."""
    k, y = 0.5523, H - cy
    return (f"{cx + rx} {y} m {cx + rx} {y + ry * k} {cx + rx * k} {y + ry} {cx} {y + ry} c "
            f"{cx - rx * k} {y + ry} {cx - rx} {y + ry * k} {cx - rx} {y} c "
            f"{cx - rx} {y - ry * k} {cx - rx * k} {y - ry} {cx} {y - ry} c "
            f"{cx + rx * k} {y - ry} {cx + rx} {y - ry * k} {cx + rx} {y} c h")


def drawing(body=(1024, 1090, 420, 330), extra="", head=None, gap=False) -> bytes:
    outline = ellipse(*body) + " S"
    if gap:  # the body outline is not drawn inside a small box
        outline = f"q 0 0 {W} {H} re {body[0] + body[2] - 30} {H - body[1] - 7} 60 14 re W* n {outline} Q"
    ops = ["0 g 0 G 1 j 1 J 14 w", head or ellipse(1024, 460, 300, 300) + " S", outline]
    for x in (910, 1138):
        ops += [ellipse(x, 420, 60, 60) + " S", ellipse(x, 420, 22, 22) + " f"]
    return vectorize.pdf_bytes(W, H, "\n".join(ops + [extra]))


def point(x, y, hex_, **more) -> dict:
    return {"at": [round(x / W, 4), round(y / H, 4)], "hex": hex_, **more}


def colours() -> list:
    return [point(1024, 620, "F39A1E"), point(1024, 1090, "3D6FE0"),
            point(952, 420, "FFFFFF", eye=True), point(1180, 420, "FFFFFF", eye=True)]


def write_thumb(art: Image.Image, path: Path):
    thumb = Image.new("RGB", art.size, "white")
    thumb.paste(art, mask=art.getchannel("A"))
    thumb.thumbnail((480, 480), Image.LANCZOS)
    thumb.save(path)


def make_theme(folder: Path, sheets: dict, group="basic"):
    """sheets: {id: (pdf bytes, colours)}."""
    folder.mkdir(parents=True, exist_ok=True)
    entries = []
    for sid, (pdf, cols) in sheets.items():
        art = vectorize.render(pdf)
        art.save(folder / f"{sid}.png")
        write_thumb(art, folder / f"{sid}-thumb.png")
        (folder / f"{sid}.pdf").write_bytes(pdf)
        entries.append({"id": sid, "image": f"{sid}.png", "thumb": f"{sid}-thumb.png", "vector": f"{sid}.pdf", "colours": cols})
    data = {"id": folder.name, "name": "Test", "group": group, "cover": entries[0]["thumb"], "sheets": entries}
    (folder / "theme.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")


def rules_of(folder: Path) -> set:
    items = g.sheet_items(folder)
    with contextlib.redirect_stdout(io.StringIO()):
        results = g.run_checks(items, g.Base("HEAD", folder / "no-records"))
    return {rule for r in results.values() for rule, _, _ in r}


def quiet(*args) -> tuple[int, str]:
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = g.main([str(a) for a in args])
    return code, out.getvalue()


# ---------- script checks ----------

def planted_cases(tmp: Path) -> dict:
    """{name: test} of the script checks; each one builds its own theme, so they can run side by side."""
    cases = {}

    def planted(name, want, pdf=None, cols=None, after=None, also=()):
        cases[name] = lambda: run_planted(name, want, pdf, cols, after, also)

    def run_planted(name, want, pdf, cols, after, also):
        folder = tmp / name / "test"
        make_theme(folder, {SID: (pdf or drawing(), cols or colours())})
        if after:
            after(folder)
        got = rules_of(folder)
        expect(f"{name}: {want or 'no findings'}", (want in got and got <= {want, *also}) if want else not got, got)

    planted("good", None)

    def image_inside(folder):
        small = io.BytesIO()
        Image.new("RGBA", (4, 4), (0, 0, 0, 0)).save(small, "PNG")
        doc = fitz.open(folder / f"{SID}.pdf")
        doc[0].insert_image(fitz.Rect(10, 10, 14, 14), stream=small.getvalue())
        (folder / f"{SID}.pdf").write_bytes(doc.tobytes())
    planted("picture inside the PDF", "pdf", after=image_inside)

    def other_png(folder):
        art = Image.open(folder / f"{SID}.png").convert("RGBA")
        ImageDraw.Draw(art).rectangle([800, 1000, 840, 1040], fill=(0, 0, 0, 255))
        art.save(folder / f"{SID}.png")
    planted("PNG differs from PDF", "png_differs", after=other_png)
    planted("stale thumbnail", "thumb", after=lambda f: write_thumb(
        vectorize.render(drawing(body=(900, 1090, 300, 330))), f / f"{SID}-thumb.png"))
    planted("black PDF", "black", after=lambda f: (f / f"{SID}.pdf").write_bytes(vectorize.pdf_bytes(W, H, f"0 g 0 0 {W} {H} re f")),
            also=("png_differs",))

    steps = [f"724 {H - 160} m"]
    for x0, y0, dx, dy in ((724, 160, 1, 0), (1324, 160, 0, 1), (1324, 760, -1, 0), (724, 760, 0, -1)):
        for k in range(1, 26):
            a, b = x0 + dx * 24 * k + dy * 8 * (k % 2), y0 + dy * 24 * k - dx * 8 * (k % 2)
            steps.append(f"{a} {H - b} l")
    planted("staircase outline", "jagged", pdf=drawing(head=" ".join(steps) + " h S"))
    planted("14 px gap", "flood", pdf=drawing(gap=True), also=("bad_point",))
    planted("point on paper", "bad_point", cols=colours() + [point(100, 100, "FFFFFF")])
    planted("two colours in one area", "shared_area", cols=colours() + [point(800, 1090, "E2413C")])
    planted("unnamed area", "unnamed", cols=[c for c in colours() if c["hex"] != "3D6FE0"])
    brown = [dict(c, hex="8D5524") if c.get("eye") else c for c in colours()]
    planted("eye colour of nobody", "needs_owner", cols=brown)
    planted("wrong iris", "iris", cols=brown)
    wrong_iris = cases["wrong iris"]

    def with_rapunzel():
        rules = g.sch.RULES
        g.sch.RULES = tmp / "characters.json"
        g.sch.RULES.write_text(json.dumps({"_iris": {"Rapunzel": "42A5F5"}, SID: {"who": "Rapunzel", "need": {}}}), encoding="utf-8")
        wrong_iris()
        g.sch.RULES = rules
    cases["wrong iris"] = with_rapunzel
    planted("ink on the edge", "edge", pdf=drawing(extra=f"3 {H - 700} m 3 {H - 800} l S"))

    lop = drawing(extra=ellipse(1500, 1090, 90, 90) + " S")

    def twice(name, mirrored):
        folder = tmp / name / "test"
        other = drawing(extra=ellipse(2048 - 1500, 1090, 90, 90) + " S") if mirrored else lop
        cols = colours() + [point(1500, 1090, "FFFFFF")]
        cols2 = colours() + [point(2048 - 1500 if mirrored else 1500, 1090, "FFFFFF")]
        make_theme(folder, {SID: (lop, cols), "test-02-fish": (other, cols2)})
        got = rules_of(folder)
        expect(name + ": duplicate", got == {"duplicate"}, got)

    for name, mirrored in (("same sheet twice", False), ("same sheet mirrored", True)):
        cases[name] = lambda name=name, mirrored=mirrored: twice(name, mirrored)
    return cases


# ---------- verify ----------

def test_verify(tmp: Path):
    root = tmp / "repo"
    theme = root / "Resources" / "Themes" / "test"
    make_theme(theme, {SID: (drawing(), colours())})

    def git(*args):
        subprocess.run(["git", "-C", str(root), "-c", "user.name=t", "-c", "user.email=t@t", *args], check=True, capture_output=True)
    git("init", "-q")
    git("add", "-A")
    git("commit", "-qm", "pictures")
    code, out = quiet("baseline", "--root", root, "--base", "HEAD")
    expect("baseline writes records", code == 0, out)
    code, out = quiet("verify", "--root", root, "--base", "HEAD")
    expect("verify: baseline is valid, and counted", code == 0 and "1 baseline (not passed)" in out, out)
    expect("baseline runs only once", quiet("baseline", "--root", root, "--base", "HEAD")[0] == 2)

    pdf = theme / f"{SID}.pdf"
    old = pdf.read_bytes()
    pdf.write_bytes(old[:-1] + b" ")
    code, out = quiet("verify", "--root", root, "--base", "HEAD")
    expect("one byte of the PDF changed: verify fails and names the command", code == 1 and f"card --ids {SID}" in out, out)
    pdf.write_bytes(old)

    manifest = (theme / "theme.json").read_text(encoding="utf-8")
    (theme / "theme.json").write_text(manifest.replace("3D6FE0", "E2413C"), encoding="utf-8")
    expect("one colour changed: verify fails", quiet("verify", "--root", root, "--base", "HEAD")[0] == 1)
    (theme / "theme.json").write_text(manifest, encoding="utf-8")

    make_theme(theme, {SID: (drawing(), colours()), "test-02-fish": (drawing(body=(1024, 1090, 300, 330)), colours())})
    records = root / "tools" / "gate" / "looks" / "test.json"
    data = json.loads(records.read_text(encoding="utf-8"))
    item = g.sheet_items(theme)[1]
    data[item.id] = {"state": "baseline", "hash": g.item_hash(item)}
    records.write_text(json.dumps(data), encoding="utf-8")
    code, out = quiet("verify", "--root", root, "--base", "HEAD")
    expect("baseline for a picture that is not on the base fails", code == 1 and "cannot be 'baseline'" in out, out)

    make_theme(theme, {"test-09-fish": (drawing(), colours())})
    code, out = quiet("check", "--root", root, "--base", "HEAD")
    expect("a sheet that disappeared is reported", code == 1 and "[dropped]" in out, out)
    code, out = quiet("check", "--root", root, "--base", "HEAD", "--dropped", SID)
    expect("...unless it is named with --dropped", "[dropped]" not in out, out)


# ---------- judge ----------

def answer(card="k1", tails=("A4",), worst="nothing much", **more) -> dict:
    figure = {"who": "fish", "eyes": ["E4", "E5"], "ears": [], "arms": [], "hands": [], "fingers_per_hand": [],
              "legs": [], "wings": [], "tails": list(tails), "hidden": {}}
    return {"card": card, "seen": "a fish", "figures": [figure], "marks": [], "loose_lines": [], "cut_off": [],
            "outline": ["head B2"], "strange": [], "worst_is_mistake": False,
            "eyes_ok": {"complete": True, "match": True, "round": True}, "merged_areas": [], "white_painted": [],
            "wrong_colours": [], "off_model": [], "features": [], "objects": 1, "background": False, "bg_kind": "",
            "questions": {}, "worst": worst, "unsure": [], **more}


def test_judge():
    rules = lambda a, subject="clownfish:fish", **k: {r for r, _ in g.judge(a, subject, **k)}
    expect("judge: a good fish", not rules(answer()), rules(answer()))
    expect("judge: two tails on a fish block", rules(answer(tails=("A4", "F4"))) == {"count:tails"})
    dog = answer(seen="a dog")
    dog["figures"][0].update(ears=["B1", "C1"], legs=["A7", "B7", "C7"], tails=["F4"])
    expect("judge: 3 legs without a reason block", rules(dog, "dog:animal") == {"count:arms+legs"}, rules(dog, "dog:animal"))
    expect("judge: the worst thing is a mistake: block", rules(dict(answer(), worst_is_mistake=True)) == {"worst"})
    dog["figures"][0]["hidden"] = {"legs": "one is behind the body"}
    expect("judge: 3 legs with a reason pass", not rules(dog, "dog:animal"), rules(dog, "dog:animal"))
    bare = answer()
    bare["figures"][0]["tails"] = 1
    expect("judge: a bare number is refused", any("list of places" in p for p in g.answer_problems(bare)))
    expect("judge: the wrong subject blocks", rules(answer(seen="a shoe")) == {"seen"})
    expect("judge: an unsure looker blocks", rules(answer(unsure=["the fin"])) == {"unsure"})
    expect("judge: a question without an answer blocks", rules(answer(), questions=["jagged"]) == {"jagged"})


def test_canary():
    card = {"folder": "x/saska", "fault": ["count:legs"]}
    found = lambda *pairs, **more: g.canary_found(list(pairs), {**card, **more})
    expect("canary: found by its rule", found(("count:legs", "8 legs")))
    expect("canary: found by the right place in words", found(("strange", "a lump under the Belly D5")))
    expect("canary: another place is not enough", not found(("strange", "a lump on the head")))
    expect("canary: the right place under another rule is not enough", not found(("unsure", "the belly")))
    expect("canary: words count only where the list has them", not found(("strange", "belly"), folder="x/szitakoto"))


# ---------- card, record, verify ----------

def test_flow(tmp: Path):
    theme, records, out = tmp / "flow" / "test", tmp / "flow" / "gate", tmp / "flow" / "cards"
    make_theme(theme, {SID: (drawing(), colours())})
    where = ("--theme", theme, "--records", records)
    code, text = quiet("card", *where, "--ids", SID, "--subject", f"{SID}=clownfish:fish", "--out", out)
    expect("card: made", code == 0, text)
    key = json.loads((out / "key.json").read_text(encoding="utf-8"))
    cards = next(iter(key["batches"].values()))
    bad = next(n for n, c in cards.items() if c["canary"])
    real = next(n for n in cards if n != bad)
    folder = next((out / "cards").iterdir())
    seen = (folder / "TASK.md").read_text(encoding="utf-8") + " ".join(p.name for p in folder.iterdir())
    expect("card: the looker sees no id and no expected number", SID not in seen and cards[bad]["id"] not in seen, seen)

    subject = cards[bad]["subject"].split(":")[0]
    found = answer(bad, worst="a fault", seen=subject, loose_lines=["D5"])
    missed = answer(bad, worst="all fine", seen=subject)
    missed["figures"][0].update(who=subject, tails=["A4"], legs=["A1", "A2", "A3", "A4", "A5", "A6"],
                                wings=["B1", "B2", "B3", "B4"])
    if cards[bad]["subject"].endswith("insect"):
        missed["figures"][0]["tails"] = []

    def record(answers, looker="claude-sonnet-5-6"):
        path = tmp / "flow" / "answers.json"
        path.write_text(json.dumps(answers), encoding="utf-8")
        return quiet("record", "--key", out / "key.json", "--answers", path, "--looker", looker)

    mine = answer(real, worst="the eye is small")
    mine["questions"] = {q: "no" for q in cards[real]["warn"]}
    code, text = record([mine, missed])
    expect("record: a missed hidden card voids the batch (3)", code == 3 and not records.exists(), text)
    code, text = record([dict(mine, worst="a fault"), found])
    expect("record: the same 'worst' twice voids the batch", code == 3, text)
    two = answer(real, tails=("A4", "F4"), worst="second tail")
    two["questions"] = mine["questions"]
    code, text = record([two, found])
    expect("record: a second tail fails the sheet (1)", code == 1 and "count:tails" in text, text)
    expect("record: a first failed look asks for a second looker", "second look by a new looker" in text, text)
    expect("verify: the failed look stays red", quiet("verify", *where)[0] == 1)
    code, text = record([mine, found], "claude-haiku-5-5")
    expect("record: a model that failed the exam may not look (2)", code == 2 and "exam" in text, text)
    code, text = record([mine, found])
    expect("record: a clean second look counts", code == 0, text)
    code, text = quiet("verify", *where)
    expect("verify: looked and passed", code == 0 and "1 looked" in text, text)
    expect("gate_theme: may be published", g.gate_theme(theme, records) == [], g.gate_theme(theme, records))

    path = records / "test.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    data[SID]["answers"][-1]["marks"] = ["a logo"]
    data[SID]["ok"] = True
    path.write_text(json.dumps(data), encoding="utf-8")
    expect("verify: works the verdict out again, a stored 'ok' is nothing", quiet("verify", *where)[0] == 1)
    code, text = record([mine, found])
    expect("record: no third look at an unchanged picture", code == 1 and "two looks" in text, text)

    old = json.loads(path.read_text(encoding="utf-8"))
    old[SID].update(round=3, hash="0" * 64)
    for extra, want in ((), 1), (("--redrawn", SID), 0):
        path.write_text(json.dumps(old), encoding="utf-8")
        (tmp / "flow" / "answers.json").write_text(json.dumps([mine, found]), encoding="utf-8")
        code, text = quiet("record", "--key", out / "key.json", "--answers", tmp / "flow" / "answers.json",
                           "--looker", "claude-sonnet-5-6", *extra)
        expect(f"record: after 3 repairs {'a new drawing starts again' if extra else 'a clean look is not enough'}", code == want, text)

    code, text = quiet("verify", "--theme", theme)
    expect("private theme with records in the public repo: refused", code == 2 and "private" in text, text)
    code, text = quiet("card", *where, "--ids", SID, "--subject", f"{SID}=clownfish:fish", "--out", g.REPO / "tmp-cards")
    expect("private cards inside the public repo: refused", code == 2 and not (g.REPO / "tmp-cards").exists(), text)


def test_accepted(tmp: Path):
    records = tmp / "accepted"
    records.mkdir()
    entry = {"id": "x", "rule": "strange", "hash": "abc", "reason": "a real fish has this fin"}
    (records / "accepted.json").write_text(json.dumps([entry]), encoding="utf-8")
    expect("accepted: an entry with a reason counts", g.is_accepted(g.accepted_list(records), "x", "strange", "abc"))
    for key in ("reason", "hash"):
        (records / "accepted.json").write_text(json.dumps([{k: v for k, v in entry.items() if k != key}]), encoding="utf-8")
        try:
            g.accepted_list(records)
            refused = False
        except g.BadInput as e:
            refused = key in str(e)
        expect(f"accepted: an entry without a {key} is refused", refused)


def test_jpg_asset(tmp: Path):
    cat = tmp / "Assets.xcassets"
    d = cat / "jigsaw_test.imageset"
    d.mkdir(parents=True)
    img = Image.new("RGB", (800, 600), (90, 170, 230))
    ImageDraw.Draw(img).ellipse([200, 150, 600, 450], fill=(240, 150, 30), outline=(74, 47, 58), width=12)
    img.save(d / "jigsaw_test.jpg", quality=92)
    listed = {"images": [{"filename": "jigsaw_test.jpg", "idiom": "universal"}]}
    (d / "Contents.json").write_text(json.dumps(listed), encoding="utf-8")
    item = g.asset_items(cat)[0]
    got = g.check_asset(item)
    expect("jpg asset: no findings", not got, got)
    out = tmp / "jpg-card"
    out.mkdir()
    questions = g.card_questions(item, got)
    files = g.make_card(item, out, "k1", questions, g.Base("HEAD", tmp), out / "refs")
    expect("jpg asset: a card with the picture on it, and no cut-out question",
           questions == [] and Image.open(out / files[1]).convert("RGB").getpixel((375, 470))[0] > 200, (questions, files))
    img.transpose(Image.FLIP_TOP_BOTTOM).rotate(90, expand=True).resize((400, 300)).save(d / "small.jpg")
    listed["images"].append({"filename": "small.jpg", "idiom": "universal"})
    (d / "Contents.json").write_text(json.dumps(listed), encoding="utf-8")
    got = {r for r, _, _ in g.check_asset(g.asset_items(cat)[0])}
    expect("jpg asset: sizes that show different pictures: scales", got == {"scales"}, got)


def test_story(tmp: Path):
    """One tap may colour one zone only, and the zone has room for a finger."""
    from draw_story import area, at, colouring, finish, layer, oval, shape, zones
    ball = zones("a1", oval(0, 0, 100, 100), ["M-120 0H120V120H-120Z"])
    bad = {"good": (ball, set()), "twice": (area("a1", oval(-90, 0, 60, 60)) + area("a1", oval(90, 0, 60, 60)), {"one_tap"}),
           "split": (area("a1", oval(0, 0, 100, 100)) + shape("M-120 -8H120V8H-120Z", "D9A877"), {"one_tap"}),
           "tiny": (area("a1", oval(0, 0, 100, 100)) + area("a2", oval(0, 0, 8, 8)), {"small_zone"}),
           "hidden": (area("a1", oval(0, 0, 40, 40)) + area("a2", oval(0, 0, 100, 100)), {"small_zone"})}
    for name, (art, want) in bad.items():
        book = finish({"id": name, "pages": [{"say": "", "sky": "FFFFFF", "layers": [layer(ball)]}, colouring("", at(500, 380, 1, art))], "colours": {}})
        (tmp / f"story-{name}.json").write_text(json.dumps(book))
        got = {rule for rule, level, _ in g.check_story(g.Item("story", f"story-{name}", tmp, [f"story-{name}.json"], None, "stories")) if level == "BLOCK"}
        expect(f"story {name}", got == want, got)


def test_stamp(tmp: Path):
    folder = tmp / "stamp" / "test"
    make_theme(folder, {SID: (drawing(), colours())})
    names = sorted([f"{SID}.png", f"{SID}-thumb.png", f"{SID}.pdf", "theme.json"])
    text = "gate1\n" + "".join(f"{n} {hashlib.sha256((folder / n).read_bytes()).hexdigest()}\n" for n in names)
    expect("stamp: the documented recipe", g.stamp(folder) == hashlib.sha256(text.encode()).hexdigest()[:32])


def run_one(job) -> tuple[str, int]:
    """One test in its own process: (what it printed, how many failed)."""
    global fails
    work, name = job
    g.JOBS = 1
    fails = 0
    tmp = Path(work)
    tests = {"judge": test_judge, "canary": test_canary, "accepted": lambda: test_accepted(tmp), "jpg": lambda: test_jpg_asset(tmp),
             "verify": lambda: test_verify(tmp), "flow": lambda: test_flow(tmp), "stamp": lambda: test_stamp(tmp),
             "story": lambda: test_story(tmp)}
    tests.update(planted_cases(tmp))
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        tests[name]()
    return out.getvalue(), fails


if __name__ == "__main__":
    work = Path(tempfile.mkdtemp())
    names = ["judge", "canary", "accepted", "jpg", "verify", "flow", "stamp", "story", *planted_cases(work)]
    try:
        with ProcessPoolExecutor(min(4, os.cpu_count() or 1)) as pool:
            done = []
            for text, failed in pool.map(run_one, [(str(work), n) for n in names]):
                print(text, end="", flush=True)
                done.append(failed)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    print(f"{sum(done)} test(s) failed")
    sys.exit(1 if sum(done) else 0)
