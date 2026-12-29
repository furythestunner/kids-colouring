"""The picture gate: no picture gets in before the scripts and a recorded look by eye pass it.

Run: uv run --with pillow --with numpy --with scipy --with pymupdf --with scikit-image python -I tools/picture_gate.py <command>

  check    [--ids ID ...] [--all] [--dropped ID ...]     script checks (changed pictures only, unless --ids or --all)
  card     --ids ID ... --subject ID=name:plan --out DIR  cards for the looker: give it DIR/cards only, never DIR/key.json
  record   --key DIR/key.json --answers FILE --looker MODEL   judges the answers and writes the records
  verify                                                  every picture has a valid record for its exact files
  baseline                                                once: stores the old pictures as "not passed by this gate"

Kinds: sheet (a theme folder), asset (an image set; one mascot puppet is one asset), story (Colouring/Stories).
Records: tools/gate/looks/ for public pictures; <private repo>/gate/ for private ones (--root <private repo>,
or --theme <folder> --records <folder outside this repo>).
--base REF (default origin/main): what "changed" is compared with. On a push to main give the commit before it.
Exit codes: 0 pass, 1 a picture fails, 2 bad input, 3 (record) the batch of answers is void.
"""
import argparse
import datetime
import hashlib
import io
import itertools
import json
import os
import random
import re
import secrets
import subprocess
import sys
import warnings
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass
from pathlib import Path

warnings.filterwarnings("ignore", message="The `fitz` API is deprecated")

import fitz  # PyMuPDF  # noqa: E402
import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402
from scipy import ndimage  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent))
import colour_map as cm  # noqa: E402
import draw_story  # noqa: E402
import render_puppet  # noqa: E402
import sheet_characters as sch  # noqa: E402
import sheet_colours as sc  # noqa: E402
import sheet_floodcheck as fc  # noqa: E402
import sheet_mapcheck as mc  # noqa: E402
import sheet_quality as sq  # noqa: E402
import vectorize  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
DATA = REPO / "tools" / "gate"
RUN = "uv run --with pillow --with numpy --with scipy --with pymupdf --with scikit-image python -I tools/picture_gate.py"
JOBS = min(4, os.cpu_count() or 1)
GATE = 1
LOOKERS = ("sonnet", "opus", "fable", "gemini-neon")      # models that passed the exam (tools/gate/exam.json) or are stronger
BATCH = 5                  # real cards per batch; one hidden bad card comes on top

# Pixel limits are for a sheet of 2048 px on its long side.
PDF_TOLERANCE = 4          # px the picture may differ from its PDF
PDF_DIFF, PDF_BLOB = 0.001, 30
THUMB_LONG, THUMB_MATCH = 480, 0.97
JOINT_DEG, JOINT_BLOCK, JOINT_WARN = 25, 0.15, 0.08
LINE_MIN, LINE_MAX = 4, 36
LINE_LOW, LINE_HIGH = 0.6, 1.6                     # times the theme's median line width
AREAS_BLOCK, AREAS_WARN = 80, 60
THIN_RADIUS, THIN_BLOCK, THIN_WARN = 12, 10, 5
UNNAMED = 0.005
INK_MIN = 0.005
ZONE_SPECK, ZONE_RADIUS = 40, 10                    # story pages (1024 x 768): px a zone has at least, and room for a finger
SAME_BLOCK, SAME_WARN = 0.90, 0.75
THINNER, THICKER = 0.75, 1.30                      # a repair may not change the line width more than this

MASCOTS = ("cat", "princess")
PHOTO = (".jpg", ".jpeg")    # full pictures (jigsaw_*): no transparency, look at them with the plan "scene"
PICTURE = (".png",) + PHOTO
CUTOUT = ("menu_", "fn_", "tool_", "obj_", "mascot_")
APP_INK, APP_BG = (0x4A, 0x2F, 0x3A), (0xFF, 0xF4, 0xDC)
LIST_KEYS = ("figures", "marks", "loose_lines", "cut_off", "merged_areas", "white_painted", "wrong_colours",
             "off_model", "features", "outline", "strange", "unsure")
PLACES = ("eyes", "ears", "arms", "hands", "legs", "wings", "tails")
FINDINGS = {"marks": "letter, sign, frame or mark", "loose_lines": "loose or floating line", "cut_off": "cut-off part",
            "merged_areas": "two parts share one colour area", "wrong_colours": "wrong colour",
            "off_model": "not like the reference picture", "strange": "a part that does not belong", "unsure": "the looker is not sure"}
QUESTIONS = {
    "eye_colour": "Is the white of an eye, or a pupil, painted with a colour?",
    "edge": "Is a part of the subject cut off by the edge of the page?",
    "line_width": "Is a line much thicker or thinner than the others?",
    "jagged": "Is a line jagged, angular or stair-stepped?",
    "marks": "Is there any letter, sign, arrow, frame or floating line?",
    "duplicate": "Look at the other small picture at the bottom: is it the same drawing?",
    "repair": "Compare the eyes before and after: is an eye damaged?",
    "asset": "Is an edge of the picture a square or fringed cut-out, or in another style than its neighbours?",
    "crown": "Is there a small crown on a hat?",
    "puppet": "In any pose, is there a cut line or a gap between two body parts?",
}


class BadInput(Exception):
    pass


@dataclass
class Item:
    kind: str          # sheet, asset, story
    id: str
    folder: Path       # theme folder, asset catalogue or stories folder
    files: list        # names relative to folder
    entry: dict | None = None
    theme: str = ""    # theme id, "assets" or "stories"
    group: str = ""


# ---------- where the pictures and records are ----------

def read_json(path: Path, default=None):
    if not path.exists() and default is not None:
        return default
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=1, ensure_ascii=False, sort_keys=True) + "\n", encoding="utf-8", newline="\n")


def is_public(folder: Path) -> bool:
    f = folder.resolve()
    return f.is_relative_to(REPO) and not f.is_relative_to(REPO / "themes-private")


def default_records(root: Path) -> Path:
    return root / "gate" if (root / "themes").is_dir() else root / "tools" / "gate" / "looks"


def guard_private(folder: Path, records: Path):
    if not is_public(folder) and records.resolve().is_relative_to(REPO):
        raise BadInput(f"{folder} is private, but its records would go to {records} in the public repo. "
                       "Give --records <folder in the private repo> (for example ../kids-colouring-themes/gate).")


def sheet_items(folder: Path) -> list[Item]:
    data = read_json(folder / "theme.json")
    out = []
    for sh in data.get("sheets", []):
        files = [sh[k] for k in ("image", "thumb", "vector", "barrier", "reveal") if sh.get(k)]
        out.append(Item("sheet", sh["id"], folder, files, sh, data.get("id", folder.name), data.get("group", "")))
    return out


def asset_name(imageset: str) -> str:
    """The puppet layers of one mascot are one picture to the gate; a sheet of drawn moves and the loose brush are pictures of their own."""
    name = imageset.rsplit(".", 1)[0]
    if name.startswith("mascot_") and name.endswith(("_dance", "_jump", "_turn", "_toss", "_brush")):
        return name
    for m in MASCOTS:
        if name == f"mascot_{m}" or name.startswith(f"mascot_{m}_"):
            return f"mascot_{m}"
    return name


def asset_items(catalogue: Path) -> list[Item]:
    found = {}
    for d in sorted(catalogue.glob("*.imageset")) + sorted(catalogue.glob("*.appiconset")):
        files = found.setdefault(asset_name(d.name), [])
        files += [f"{d.name}/{f.name}" for f in sorted(d.iterdir()) if f.is_file()]
    return [Item("asset", name, catalogue, files, None, "assets") for name, files in found.items()]


def story_items(folder: Path) -> list[Item]:
    return [Item("story", f.stem, folder, [f.name], None, "stories") for f in sorted(folder.glob("story-*.json"))]


def all_items(root: Path, themes: list[Path] | None = None) -> list[Item]:
    if themes:
        return [i for t in themes for i in sheet_items(Path(t))]
    themes_dir = root / "themes" if (root / "themes").is_dir() else root / "Resources" / "Themes"
    items = [i for t in sorted(themes_dir.glob("*")) if (t / "theme.json").exists() for i in sheet_items(t)]
    items += asset_items(root / "Colouring" / "Assets.xcassets")
    items += story_items(root / "Colouring" / "Stories")
    return items


def records_file(item: Item, records: Path) -> Path:
    return records / f"{item.theme}.json"


def record_of(item: Item, records: Path) -> dict | None:
    return read_json(records_file(item, records), {}).get(item.id)


def accepted_list(records: Path) -> list:
    """False alarms the main session confirmed, and dropped sheets. Every entry says why."""
    paths = [DATA / "accepted.json"]
    if records.resolve() != (DATA / "looks").resolve():
        paths.append(records / "accepted.json")
    out = []
    for path in paths:
        for a in read_json(path, []):
            need = ["id", "rule", "reason"] + ([] if a.get("rule") == "dropped" else ["hash"])
            missing = [k for k in need if not str(a.get(k, "")).strip()]
            if missing:
                raise BadInput(f"{path}: the entry for '{a.get('id', '?')}' has no {', '.join(missing)}. "
                               "Every entry needs id, rule, hash and a reason.")
            out.append(a)
    return out


def is_accepted(accepted: list, item_id: str, rule: str, digest: str) -> bool:
    return any(a["id"] == item_id and a["rule"] == rule and a.get("hash") == digest for a in accepted)


# ---------- hashes, on disk and at the base ref ----------

def digest_of(item: Item, read) -> str:
    """SHA-256 over the exact files of the picture, plus the sheet's theme.json entry."""
    h = hashlib.sha256(f"{item.kind}\n".encode())
    for name in sorted(item.files):
        h.update(f"{name} {hashlib.sha256(read(name)).hexdigest()}\n".encode())
    if item.entry is not None:
        h.update(json.dumps(item.entry, sort_keys=True, ensure_ascii=False, separators=(",", ":")).encode())
    return h.hexdigest()


def item_hash(item: Item) -> str:
    missing = [f for f in item.files if not (item.folder / f).is_file()]
    if missing:
        return "missing:" + ",".join(missing)
    return digest_of(item, lambda name: (item.folder / name).read_bytes())


def git(where: Path, *args) -> bytes | None:
    r = subprocess.run(["git", "-C", str(where), *args], capture_output=True)
    return r.stdout if r.returncode == 0 else None


class Base:
    """The pictures as they are at the base ref of their git repo."""

    def __init__(self, ref: str, records: Path):
        self.ref, self.records, self.cache = ref, records, {}
        self.readers, self.blobs, self.sheets = {}, {}, {}      # one "git cat-file" per repo, and what it gave

    def where(self, folder: Path) -> tuple[Path, str] | None:
        """(git top folder, path of the picture folder in it), or None when it is not in git at all.
        themes-private/ is not in git: its published copy next to the private records is."""
        clone = self.records.resolve().parent / "themes" / folder.name
        if not is_public(folder) and clone.is_dir():
            folder = clone
        folder = folder.resolve()
        if folder not in self.cache:
            top = git(folder, "rev-parse", "--show-toplevel")
            if top is None:
                self.cache[folder] = None
            else:
                top = Path(top.decode().strip()).resolve()
                if git(top, "rev-parse", "--verify", "--quiet", f"{self.ref}^{{commit}}") is None:
                    raise BadInput(f"base ref {self.ref} is not in {top}. Run: git -C {top} fetch origin, or give --base REF.")
                self.cache[folder] = (top, folder.relative_to(top).as_posix())
        return self.cache[folder]

    def read(self, folder: Path, name: str) -> bytes | None:
        at = self.where(folder)
        if at is None:
            return None
        key = (at[0], f"{self.ref}:{at[1]}/{name}")
        if key not in self.blobs:
            if at[0] not in self.readers:
                self.readers[at[0]] = subprocess.Popen(["git", "-C", str(at[0]), "cat-file", "--batch"],
                                                       stdin=subprocess.PIPE, stdout=subprocess.PIPE)
            pipe = self.readers[at[0]]
            pipe.stdin.write(key[1].encode() + b"\n")
            pipe.stdin.flush()
            head = pipe.stdout.readline().split()
            if head[-1] == b"missing":
                self.blobs[key] = None
            else:
                self.blobs[key] = pipe.stdout.read(int(head[-1]) + 1)[:-1]
        return self.blobs[key]

    def entries(self, folder: Path) -> dict:
        if folder not in self.sheets:
            data = self.read(folder, "theme.json")
            self.sheets[folder] = {s["id"]: s for s in json.loads(data).get("sheets", [])} if data else {}
        return self.sheets[folder]

    def item(self, item: Item) -> Item | None:
        """The same picture at the base ref (its files may differ)."""
        if item.kind == "sheet":
            entry = self.entries(item.folder).get(item.id)
            if not entry:
                return None
            files = [entry[k] for k in ("image", "thumb", "vector", "barrier", "reveal") if entry.get(k)]
            return Item("sheet", item.id, item.folder, files, entry, item.theme, item.group)
        if item.kind == "asset":
            at = self.where(item.folder)
            if at is None:
                return None
            if item.folder not in self.sheets:
                names = git(at[0], "ls-tree", "-r", "--name-only", f"{self.ref}:{at[1]}") or b""
                self.sheets[item.folder] = names.decode().splitlines()
            files = [n for n in self.sheets[item.folder] if "/" in n and asset_name(n.split("/")[0]) == item.id]
            return Item("asset", item.id, item.folder, files, None, "assets") if files else None
        return item

    def hash(self, item: Item) -> str | None:
        old = self.item(item)
        if old is None:
            return None
        blobs = {n: self.read(old.folder, n) for n in old.files}
        if any(v is None for v in blobs.values()):
            return None
        return digest_of(old, blobs.__getitem__)


# ---------- script checks on a sheet ----------

def on_white(img: Image.Image) -> Image.Image:
    return Image.alpha_composite(Image.new("RGBA", img.size, (255, 255, 255, 255)), img.convert("RGBA")).convert("L")


def ink_of(img: Image.Image) -> np.ndarray:
    return np.asarray(img.convert("RGBA"))[..., 3] > 128


def correlation(a: np.ndarray, b: np.ndarray) -> float:
    a, b = a - a.mean(), b - b.mean()
    n = float(np.sqrt((a * a).sum() * (b * b).sum()))
    return float((a * b).sum() / n) if n else float(a.std() == b.std())


def blurred(img: Image.Image, size, sigma=1.5) -> np.ndarray:
    return ndimage.gaussian_filter(np.asarray(img.resize(size, Image.LANCZOS), dtype=float), sigma)


def sketch(path: Path) -> np.ndarray:
    """A small soft picture of the lines, for "are these two the same drawing?"."""
    a = Image.fromarray(ink_of(Image.open(path)).astype(np.uint8) * 255)
    return blurred(a, (128, 128), 2.0)


def similarity(a: np.ndarray, b: np.ndarray) -> float:
    return max(correlation(a, b), correlation(a, b[:, ::-1]))


def is_mosaic(item: Item) -> bool:
    return item.theme.endswith("mozaik")


def sharp_joints(page) -> float:
    """Share of the joints between two curve pieces that turn more than JOINT_DEG degrees."""
    def direction(pts, out):
        pts = pts if out else pts[::-1]
        for p in pts[1:]:
            d = np.array([p.x - pts[0].x, p.y - pts[0].y])
            if np.hypot(*d) > 0.01:
                return (d if out else -d) / np.hypot(*d)
        return None

    total = sharp = 0
    for path in page.get_drawings():
        segs = [list(it[1:]) for it in path["items"] if it[0] in ("l", "c")]
        start = 0
        for k, seg in enumerate(segs):
            last = k + 1 == len(segs) or abs(segs[k + 1][0] - seg[-1]) > 0.5
            if not last:
                pairs = [(seg, segs[k + 1])]
            else:
                pairs = [(seg, segs[start])] if k > start and abs(segs[start][0] - seg[-1]) <= 0.5 else []
                start = k + 1
            for a, b in pairs:
                u, v = direction(a, False), direction(b, True)
                if u is None or v is None:
                    continue
                total += 1
                sharp += float(u @ v) < np.cos(np.radians(JOINT_DEG))
    return sharp / total if total else 0.0


def check_vector(item: Item, art: Image.Image, add) -> Image.Image | None:
    """PDF, picture and thumbnail show the same drawing. Returns the rendered PDF."""
    sh, folder = item.entry, item.folder
    rendered = None
    if sh.get("vector"):
        pdf = (folder / sh["vector"]).read_bytes()
        with fitz.open(stream=pdf, filetype="pdf") as doc:
            page = doc[0]
            if doc.page_count != 1 or page.get_images() or page.get_xobjects():
                add("pdf", "BLOCK", "the PDF is not clean vector art (more than 1 page, or a picture inside). Run tools/vectorize.py.")
            if abs(page.rect.width / page.rect.height - art.width / art.height) > 0.01:
                add("pdf", "BLOCK", "the PDF and the PNG do not have the same shape. Run tools/vectorize.py.")
                return None
            joints = sharp_joints(page)
        rendered = vectorize.render(pdf)
        if rendered.size != art.size:
            rendered = rendered.resize(art.size, Image.LANCZOS)
        a, b = ink_of(art), ink_of(rendered)
        tol = max(1, round(PDF_TOLERANCE * max(art.size) / sq.LONG))
        bad = (a & ~ndimage.binary_dilation(b, sq.EIGHT, tol)) | (b & ~ndimage.binary_dilation(a, sq.EIGHT, tol))
        labels, n = ndimage.label(bad, structure=sq.EIGHT)
        blob = int(np.bincount(labels.ravel())[1:].max()) if n else 0
        if bad.sum() > PDF_DIFF * max(1, b.sum()) or blob > PDF_BLOB:
            add("png_differs", "BLOCK", f"the PNG is not the drawing in the PDF (a patch of {blob} px differs). Render the PNG from the PDF again.")
        if joints > JOINT_WARN:
            add("jagged", "BLOCK" if joints > JOINT_BLOCK else "WARN",
                f"{joints:.0%} of the curve joints are sharp: the lines look angular. Trace the sheet again from a bigger picture.")
    elif not is_mosaic(item):
        add("pdf", "BLOCK", "there is no vector PDF. Run tools/vectorize.py on the theme.")
    with Image.open(folder / sh["thumb"]) as t:
        thumb = t.convert("RGBA")
    match = correlation(blurred(on_white(art), thumb.size), ndimage.gaussian_filter(np.asarray(on_white(thumb), dtype=float), 1.5))
    if max(thumb.size) != THUMB_LONG or match < THUMB_MATCH:
        add("thumb", "BLOCK", f"the thumbnail is old or wrong ({max(thumb.size)} px, match {match:.2f}). Make a {THUMB_LONG} px one from the PNG.")
    return rendered


def point_px(c: dict, w: int, h: int) -> tuple[int, int]:
    return min(w - 1, max(0, int(c["at"][0] * w))), min(h - 1, max(0, int(c["at"][1] * h)))


def names_in(text: str, table: dict) -> list:
    return [n for n in table if re.search(rf"\b{re.escape(n)}\b", text, re.I)]


def white_parts(item: Item) -> list:
    """Body parts that must stay white, for the characters on this sheet."""
    if item.kind != "sheet":
        return []
    rules = read_json(sch.RULES)
    who = rules.get(item.id, {}).get("who", "")
    out = []
    for name, spec in rules.get("_white", {}).items():
        if names_in(who, {name: 1}) or any(k in item.id.lower() for k in spec["ids"]):
            out += [p for p in spec["parts"] if p not in out]
    return out


def check_colours(item: Item, art: Image.Image, barrier, add):
    """Colour points against the areas the app finds."""
    sh = item.entry
    colours = sh.get("colours") or []
    r = cm.compute(art, barrier, colours)
    w, h = r["width"], r["height"]
    s = max(w, h) / sq.LONG
    labels, bg = r["labels"], r["background"]
    wall = np.asarray(on_white(art)) < 160
    if barrier is not None:
        wall = wall | (np.asarray(barrier) < 160)

    named, on_paper, on_line = {}, [], 0
    eye_labels = set()
    for c in colours:
        x, y = point_px(c, w, h)
        lab = int(labels[y, x])
        if c.get("eye"):
            eye_labels.add(lab)
        if c.get("iris"):
            continue
        if lab == bg:
            on_paper.append((x, y))
        on_line += bool(wall[y, x])
        named.setdefault(lab, set())
        if not c.get("eye"):
            named[lab].add(c["hex"].upper())
    # A very small part joins its neighbour (or the paper) on the canvas, but keeps its own colour in the finished pictures.
    shared = [v for k, v in named.items() if k and k != bg and len(v) > 1]
    paper = 0
    if shared or on_paper:
        rp = cm.compute(art, barrier, colours, for_picture=True)
        paper = sum(int(rp["labels"][y, x]) in (0, rp["background"]) for x, y in on_paper)
        own = {}
        for c in cm.area_points(colours):
            x, y = point_px(c, w, h)
            if not c.get("eye"):
                own.setdefault(int(rp["labels"][y, x]), set()).add(c["hex"].upper())
        shared = [v for k, v in own.items() if k and k != rp["background"] and len(v) > 1]
    if paper or on_line:
        add("bad_point", "BLOCK", f"{paper} colour point(s) on the paper and {on_line} on a line. Move them into their part.")
    if shared:
        add("shared_area", "BLOCK", f"{len(shared)} area(s) carry two colours ({', '.join(sorted(shared[0]))}): "
            "two parts run together. Close the gap with a line or a barrier.")

    inner = {i: a for i, a in r["areas"].items() if i != bg}
    tap = [i for i, a in inner.items() if a["pixels"] >= w * h // cm.TINY_SHARE]  # smaller ones join a neighbour
    edge = set(np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]])).tolist())
    unnamed = [i for i, a in inner.items() if i not in edge and a["pixels"] >= UNNAMED * w * h and i not in named]
    if not colours:
        add("unnamed", "BLOCK", "the sheet has no colour map. Make one with tools/colour_map.py or tools/sheet_colours.py.")
    elif unnamed:
        at = ", ".join(str(inner[i]["at"]) for i in unnamed[:3])
        add("unnamed", "BLOCK", f"{len(unnamed)} area(s) have no colour point (at {at}). Add one; use FFFFFF for a part that stays white.")

    if len(tap) > AREAS_WARN:
        add("areas", "BLOCK" if len(tap) > AREAS_BLOCK else "WARN",
            f"{len(tap)} areas: too busy for a small child (limit {AREAS_BLOCK}). Join parts or simplify the drawing.")
    radius = ndimage.maximum(ndimage.distance_transform_edt(~wall), labels, tap) if tap else []
    thin = sum(1 for i, d in zip(tap, radius) if d < THIN_RADIUS * s and i not in eye_labels)
    if thin > THIN_WARN:
        add("areas", "BLOCK" if thin > THIN_BLOCK else "WARN",
            f"{thin} areas are too thin for a finger (limit {THIN_BLOCK}). Join them or draw them bigger.")

    # eyes: a marked iris must have the character's eye colour
    rules = read_json(sch.RULES)
    irises = rules.get("_iris", {})
    who = rules.get(item.id, {}).get("who", "")
    known = names_in(who, irises)
    for c in colours:
        hx = c["hex"].upper()
        if not (c.get("eye") or c.get("iris")) or hx == "FFFFFF" or sch.family(hx) == "dark":
            continue
        if not known:
            add("needs_owner", "BLOCK", f"eye colour {hx}, but no known eye colour for this sheet. Ask Balázs for the "
                "character's eye colour, then add it to _iris (and the sheet's 'who') in tools/colour-maps/characters.json.")
        elif hx not in {irises[n] for n in known}:
            want = ", ".join(f"{n} {irises[n]}" for n in known)
            add("iris", "BLOCK", f"eye colour {hx} is wrong: {want}. Change the eye point.")

    ink = ink_of(art)
    found = sc.find_eyes(art, r, ink)
    _, full = mc.paint_like_app(r, colours)
    if any(i not in eye_labels and full.get(i, "FFFFFF") != "FFFFFF" for i in found):
        add("eye_colour", "WARN", "an area that looks like an eye has a colour. If it is an eye, give it an FFFFFF eye point.")

    # character colours
    if item.id in rules:
        eyes = (eye_labels | found) - {0, bg}
        near = sc.neighbours(labels, bg)
        cand = [c for c in {n for e in eyes for n in near.get(e, set())} - eyes - {bg} if c in full]
        face = full[max(cand, key=lambda c: r["areas"][c]["pixels"])] if cand else None
        status, lines = sch.check(item.id, [(hx, r["areas"][i]["pixels"]) for i, hx in full.items() if i in r["areas"]], face)
        if status == "FAIL":
            add("character", "BLOCK", "colours do not fit the character: " +
                "; ".join(x[5:] for x in lines if x.startswith("FAIL")) + ". Fix the colour points.")
    elif item.group == "characters":
        add("character", "BLOCK", "no colour rule for this sheet. Add one to tools/colour-maps/characters.json.")


def check_hidden(folder: Path, sheet: dict, art: Image.Image, add):
    """A hidden picture (tools/hidden_mosaic.py): every area has one colour of its own, none is white, and the lines are even."""
    with Image.open(folder / sheet["reveal"]) as t:
        if t.size != art.size:
            add("reveal", "BLOCK", f"the finished picture is {t.size}, the sheet {art.size}. Make both again.")
    r = cm.compute(art)
    w, h = art.size
    points = [int(r["labels"][y, x]) for x, y in (point_px(c, w, h) for c in sheet.get("colours") or [])]
    bare = len(set(r["areas"]) - set(points))
    if bare or 0 in points or len(points) != len(set(points)):
        add("unnamed", "BLOCK", f"{bare} area(s) have no colour point, or two points share one area: the gap shows the figure.")
    if any(min(int(c["hex"][k:k + 2], 16) for k in (0, 2, 4)) >= 0xE0 for c in sheet.get("colours") or []):
        add("unnamed", "BLOCK", "a hidden picture has a white area: it gets no number and shows the figure.")
    ink = np.asarray(art)[..., 3] > 127
    thick = ndimage.distance_transform_edt(np.pad(ink, 1, mode="edge"))
    ridge = thick[(thick == ndimage.maximum_filter(thick, 3)) & (thick > 1)]
    if np.percentile(ridge, 90) > 1.6 * np.median(ridge):
        add("line_width", "BLOCK", "the lines do not have one width: thick lines show the figure.")


def check_repair(item: Item, art: Image.Image, barrier, old: dict, add):
    """A repair must not damage the face or change the line width. old: {"image": bytes, "barrier": bytes or None}."""
    before = Image.open(io.BytesIO(old["image"])).convert("RGBA")
    wall = Image.open(io.BytesIO(old["barrier"])).convert("L") if old.get("barrier") else None
    n_old = len(sc.find_eyes(before, cm.compute(before, wall), ink_of(before)))
    n_new = len(sc.find_eyes(art, cm.compute(art, barrier), ink_of(art)))
    if n_new < n_old:
        add("repair", "BLOCK", f"the repair lost an eye ({n_old} before, {n_new} now). Undo it and repair only the faulty part.")
    ratio = sq.line_width(ink_of(art)) / max(0.1, sq.line_width(ink_of(before)))
    if not THINNER <= ratio <= THICKER:
        add("repair", "BLOCK", f"the repair changed the line width to {ratio:.0%}. Undo it and keep the old lines.")
    if not any(rule == "repair" for rule, _, _ in add.found):
        add("repair", "WARN", "the drawing changed: compare the face before and after.")


def check_sheet(folder: Path, sheet: dict, theme_stats: dict) -> list[tuple[str, str, str]]:
    """[(rule, "BLOCK" or "WARN", text)]. theme_stats: theme, group, line (median width), same (id, score), old."""
    out = []

    def add(rule, level, text):
        out.append((rule, level, text))
    add.found = out

    item = Item("sheet", sheet["id"], folder, [], sheet, theme_stats.get("theme", ""), theme_stats.get("group", ""))
    suffix = {"image": ".png", "thumb": "-thumb.png", "vector": ".pdf", "barrier": "-barrier.png", "reveal": "-reveal.png"}
    for key, end in suffix.items():
        name = sheet.get(key)
        if key in ("image", "thumb") and not name:
            add("files", "BLOCK", f"theme.json has no '{key}' for this sheet. Add it.")
        elif name and name != sheet["id"] + end:
            add("files", "BLOCK", f"'{name}' does not follow the id. Rename it to {sheet['id']}{end}.")
        if name and not (folder / name).is_file():
            add("files", "BLOCK", f"'{name}' is missing. Make it or take it out of theme.json.")
    if any(t.startswith("'") and "missing" in t for _, _, t in out) or not sheet.get("image") or not sheet.get("thumb"):
        return out

    art = cm.load_art(folder / sheet["image"])
    barrier = cm.load_barrier(folder, sheet)
    w, h = art.size
    s = max(w, h) / sq.LONG
    ink = ink_of(art)
    mosaic = is_mosaic(item)

    rendered = check_vector(item, art, add)
    for label, img in (("picture", art), ("thumbnail", Image.open(folder / sheet["thumb"])), ("PDF", rendered)):
        why = img is not None and fc.black_reason(img)
        if why:
            add("black", "BLOCK", f"the {label} shows a black sheet ({why}). Make it again.")
    if ink.mean() < INK_MIN:
        add("black", "BLOCK", "the picture is (almost) empty. Make it again.")
    if barrier is not None and barrier.size != art.size:
        add("barrier", "BLOCK", f"the barrier is {barrier.size}, the sheet {art.size}. Make the barrier at the sheet's size.")
        return out

    if sheet.get("reveal"):
        check_hidden(folder, sheet, art, add)

    res = fc.check_sheet(art, barrier)
    if res["status"] != "ok":
        add("flood", "BLOCK" if res["status"] == "LEAK" else "WARN",
            f"the fill leaks through a gap ({res['leak']:.1%} of the sheet, {res['split']} inner area(s)). "
            "See tools/sheet_floodcheck.py --out, then close the gap with a barrier.")

    if not mosaic and ink.any():
        width = sq.line_width(ink) / s
        median = theme_stats.get("line") or width
        if not LINE_MIN <= width <= LINE_MAX:
            add("line_width", "BLOCK", f"lines are {width:.1f} px (allowed {LINE_MIN} to {LINE_MAX}). Trace the drawing again.")
        elif not LINE_LOW * median <= width <= LINE_HIGH * median:
            add("line_width", "WARN", f"lines are {width:.1f} px, the theme has {median:.1f} px.")

        ys, xs = np.nonzero(ink)
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        margin = min(x0, y0, w - x1, h - y1)
        off = max(abs((x0 + x1) / 2 - w / 2) / w, abs((y0 + y1) / 2 - h / 2) / h)
        small = (x1 - x0) < sq.SMALL_FIGURE * w and (y1 - y0) < sq.SMALL_FIGURE * h
        if margin <= 4 * s or off > 0.12:
            add("edge", "BLOCK", f"the drawing touches the edge or is far off centre ({off:.0%}). Refit it (tools/sheet_quality.py fix).")
        elif margin < 40 * s or small or off > 0.06:
            add("edge", "WARN", "the drawing is near the edge, small or off centre.")

        check_colours(item, art, barrier, add)

    _, notes, looks, *_ = sq.process(art, 0, False, None)
    marks = [n for n in notes + looks if re.search("watermark|solid bar|title lettering|letter-like|frame line", n)]
    if marks:
        add("marks", "WARN", "; ".join(marks))

    if theme_stats.get("same"):
        other, score = theme_stats["same"]
        add("duplicate", "BLOCK" if score > SAME_BLOCK else "WARN",
            f"looks like {other} (match {score:.2f}). Replace one of the two.")
    if theme_stats.get("old"):
        check_repair(item, art, barrier, theme_stats["old"], add)
    return out


# ---------- script checks on app assets and stories ----------

def check_asset(item: Item) -> list[tuple[str, str, str]]:
    out = []

    def add(rule, level, text):
        out.append((rule, level, text))

    sets = sorted({f.split("/")[0] for f in item.files})
    for d in sets:
        listed = read_json(item.folder / d / "Contents.json", {}).get("images", [])
        listed = {i["filename"] for i in listed if i.get("filename")}
        have = {f.split("/")[1] for f in item.files if f.startswith(d + "/")} - {"Contents.json"}
        if listed != have or not listed:
            add("files", "BLOCK", f"{d}: Contents.json and the files differ ({', '.join(sorted(listed ^ have)) or 'no picture'}). Make them match.")
        imgs = [Image.open(item.folder / d / n).convert("RGBA") for n in sorted(listed & have) if n.lower().endswith(PICTURE)]
        if not imgs:
            continue
        big = max(imgs, key=lambda i: i.width)
        for small in imgs:
            if small is not big and correlation(blurred(on_white(big), small.size, 1.0),
                                                blurred(on_white(small), small.size, 1.0)) < THUMB_MATCH:
                add("scales", "BLOCK", f"{d}: the sizes show different pictures. Make all of them from the biggest one.")
                break
        if not d.startswith(CUTOUT):
            continue
        a = np.asarray(big)
        border = np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]])
        if (border[:, 3] > 250).mean() > 0.02:
            add("opaque_edge", "BLOCK", f"{d}: the picture has a solid edge (a box, not a cut-out). Cut out the background.")
        solid = a[a[..., 3] > 250][:, :3].astype(int)
        if len(solid):
            if (solid.max(axis=1) == 0).mean() > 0.02:
                add("asset", "WARN", f"{d}: pure black in the picture; app art uses ink 4A2F3A.")
            if not d.startswith("mascot_") and (np.abs(solid - APP_INK).max(axis=1) < 40).mean() < 0.03:
                add("asset", "WARN", f"{d}: almost no 4A2F3A ink; the style may differ from the app's.")
    return out


def outline(d: str, k: int) -> list[list[tuple[float, float]]]:
    """The corners of a story path (M, L, C, Z), one list for each closed or open line, k pixels for one unit, 80 units on the left."""
    lines = []
    for step, points in draw_story.flat(d):
        points = [((x + 80) * k, y * k) for x, y in points]
        if step == "M":
            lines.append(points)
        elif step == "L":
            lines[-1] += points
        elif step == "C":
            (ax, ay), (bx, by), (cx, cy), (ex, ey) = lines[-1][-1], *points
            for t in (i / 16 for i in range(1, 17)):
                u = 1 - t
                lines[-1].append((u ** 3 * ax + 3 * u * u * t * bx + 3 * u * t * t * cx + t ** 3 * ex, u ** 3 * ay + 3 * u * u * t * by + 3 * u * t * t * cy + t ** 3 * ey))
        else:
            lines[-1].append(lines[-1][0])
    return lines


def dashes(lines: list, pattern: list) -> list:
    """The lines cut into dashes: pattern is the length of a dash and of a gap."""
    out, on, left = [], True, pattern[0]
    for line in lines:
        out.append([line[0]])
        for (ax, ay), (bx, by) in itertools.pairwise(line):
            long, at = float(np.hypot(bx - ax, by - ay)), 0.0
            while long - at > left:
                at += left
                here = (ax + (bx - ax) * at / long, ay + (by - ay) * at / long)
                if on:
                    out[-1].append(here)
                else:
                    out.append([here])
                on = not on
                left = pattern[0 if on else 1]
            left -= long - at
            if on:
                out[-1].append((bx, by))
    return out


def story_picture(page: dict, colours: dict, k: int) -> Image.Image:
    """A story page as the app draws it, k pixels for one unit, hard edges. MuPDF cannot cut one path with another, so it is drawn here.
    Without the soft glow."""
    size = (1184 * k, 768 * k)
    img = Image.new("RGB", size, "#" + page["sky"])
    for it in (it for lay in page["layers"] for it in lay["items"]):
        if it.get("when") == "sad" or "glow" in it:
            continue
        if "d" in it:
            lines, r = outline(it["d"], k), it["line"] * k / 2
            cut = outline(it["within"], k) if "within" in it else None
            xs, ys = zip(*(p for line in cut or lines for p in line))
            left, up = max(0, int(min(xs) - r) - 1), max(0, int(min(ys) - r) - 1)
            box = (min(size[0], int(max(xs) + r) + 2) - left, min(size[1], int(max(ys) + r) + 2) - up)
            if min(box) <= 0:
                continue
            here = lambda line: [(x - left, y - up) for x, y in line]
            top = Image.new("RGBA", box)
            pen = ImageDraw.Draw(top)
            fill = colours.get(it["area"], draw_story.WHITE) if "area" in it and "fill" not in it else it.get("fill")
            for line in lines:
                if fill and len(line) > 2:
                    pen.polygon(here(line), fill="#" + fill)
            if "dash" in it:
                lines = dashes(lines, [v * k for v in it["dash"]])
            for line in lines if r else ():
                ink = "#" + it.get("ink", draw_story.INK)
                pen.line(here(line), fill=ink, width=max(1, round(2 * r)))
                for x, y in here(line):
                    pen.ellipse((x - r, y - r, x + r, y + r), fill=ink)
            alpha = np.asarray(top.getchannel("A")).astype(float) * it.get("alpha", 1)
            if cut:
                keep = Image.new("L", box)
                for line in cut:
                    ImageDraw.Draw(keep).polygon(here(line), fill=1)
                alpha *= np.asarray(keep)
            top.putalpha(Image.fromarray(alpha.astype(np.uint8)))
            img.paste(top, (left, up), top)
        else:
            top = Image.new("RGBA", size)
            x, y, w, h = it["rect"]
            folder = REPO / "Colouring" / "Assets.xcassets" / f"{it['image']}.imageset"
            art = Image.open(max(folder.glob("*.png"))).convert("RGBA").resize((round(w * k), round(h * k)))
            if it.get("flip"):
                art = art.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            top.paste(art, (round((x + 80) * k), round(y * k)))
            if "clip" in it:
                a, b, c, e = it["clip"]
                keep = Image.new("RGBA", size)
                box = tuple(round(v) for v in ((a + 80) * k, b * k, (a + c + 80) * k, (b + e) * k))
                keep.paste(top.crop(box), box[:2])
                top = keep
            img.paste(top, (0, 0), top)
    return img


def story_zones(page: dict) -> dict[str, list[tuple[int, int, int]]]:
    """The zones the eye sees between the lines on a page to colour: {area: [(size, x, y), ...]}, one point inside each.
    One picture unit is one pixel. Things with an outline lie on top of an area; a shine, a cheek or a shadow has no line and splits nothing."""
    areas = {a: f"{40 + 5 * i:02X}{250 - 3 * i:02X}{100 + i:02X}" for i, a in enumerate(page["areas"])}
    items = []
    for it in (it for lay in page["layers"] for it in lay["items"]):
        if "d" not in it or not it["line"] or it.get("ink") == draw_story.WHITE:
            continue
        fill = areas.get(it.get("area"), "000000" if "fill" in it else None)
        items.append({k: v for k, v in it.items() if k in ("d", "within", "line")} | ({"fill": fill} if fill else {}) | {"ink": "000000"})
    rgb = np.asarray(story_picture({"sky": "000000", "layers": [{"items": items}]}, {}, 1)).astype(int)
    out = {}
    for name, colour in areas.items():
        want = [int(colour[k:k + 2], 16) for k in (0, 2, 4)]
        labels, n = ndimage.label((rgb == want).all(axis=2))
        found = []
        for i in range(1, n + 1):
            mine = labels == i
            if mine.sum() < ZONE_SPECK:
                continue
            deep = ndimage.distance_transform_edt(np.pad(mine, 1))[1:-1, 1:-1]
            y, x = np.unravel_index(deep.argmax(), deep.shape)
            if deep[y, x] >= 2:
                found.append((int(deep[y, x]), int(x) - 80, int(y)))
        out[name] = sorted(found, reverse=True)
    return out


def check_story(item: Item) -> list[tuple[str, str, str]]:
    try:
        book = read_json(item.folder / item.files[0])
        assert book["pages"] and "colours" in book and all("layers" in p for p in book["pages"])
    except (ValueError, KeyError, AssertionError):
        return [("files", "BLOCK", f"{item.files[0]} is not a story file. Make it again with tools/draw_story.py.")]
    out = []
    for n, page in enumerate(book["pages"], 1):
        if "areas" not in page:
            continue
        for area in sorted({a for a in page["areas"] if page["areas"].count(a) > 1}):
            out.append(("one_tap", "BLOCK", f"page {n}: {area} is on more than one shape, so one tap colours several zones. Give each its own id."))
        for area, zones in story_zones(page | {"areas": list(dict.fromkeys(page["areas"]))}).items():
            if len(zones) > 1:
                spots = ", ".join(f"({x}, {y})" for _, x, y in zones)
                out.append(("one_tap", "BLOCK", f"page {n}: lines split {area} into {len(zones)} zones at {spots}. Give each its own id."))
            elif not zones or zones[0][0] < ZONE_RADIUS:
                size = f"{2 * zones[0][0]} wide at ({zones[0][1]}, {zones[0][2]})" if zones else "not to be seen"
                out.append(("small_zone", "BLOCK", f"page {n}: {area} is {size}; a small finger needs {2 * ZONE_RADIUS}. Make it bigger or drop it."))
    return out


def _check_job(job):
    item, stats = job
    if item.kind == "asset":
        return check_asset(item)
    if item.kind == "story":
        return check_story(item)
    return check_sheet(item.folder, item.entry, stats)


def _width_job(path):
    art = Image.open(path)
    return sq.line_width(ink_of(art)) * sq.LONG / max(art.size)


def _sketch_job(path):
    return sketch(path) if path.is_file() else None


def run_checks(items: list[Item], base: Base) -> dict:
    """{(theme, id): findings}, in JOBS processes."""
    if not items:
        return {}
    pool = ProcessPoolExecutor(JOBS) if JOBS > 1 else None
    pmap = pool.map if pool else map
    stats = {}
    for folder in {i.folder for i in items if i.kind == "sheet"}:
        sheets = [i for i in sheet_items(folder)]
        paths = [folder / i.entry.get("image", "-") for i in sheets]
        widths = [w for w in pmap(_width_job, [p for p in paths if p.is_file()]) if w]
        stats[folder] = (float(np.median(widths)) if widths else 0, {i.id: k for i, k in zip(sheets, pmap(_sketch_job, paths))})
    jobs = []
    for item in items:
        st = {"theme": item.theme, "group": item.group}
        if item.kind == "sheet":
            st["line"], sketches = stats[item.folder]
            mine = sketches.get(item.id)
            if mine is not None:
                score, other = max(((similarity(mine, v), k) for k, v in sketches.items()
                                    if k != item.id and v is not None), default=(0, ""))
                if score > SAME_WARN:
                    st["same"] = (other, score)
            old = base.item(item)
            if old and old.entry.get("image"):
                data = base.read(item.folder, old.entry["image"])
                if data and (item.folder / item.entry["image"]).is_file() and data != (item.folder / item.entry["image"]).read_bytes():
                    st["old"] = {"image": data, "barrier": old.entry.get("barrier") and base.read(item.folder, old.entry["barrier"])}
        jobs.append((item, st))
    results = list(pmap(_check_job, jobs))
    if pool:
        pool.shutdown()
    return {(i.theme, i.id): r for i, r in zip(items, results)}


def changed(items: list[Item], base: Base) -> list[Item]:
    """Pictures that are new or differ from the base ref."""
    return [i for i in items if base.hash(i) != item_hash(i)]


# ---------- judging a look ----------

def load_plans() -> dict:
    return read_json(DATA / "plans.json")


def parse_subject(subject: str) -> list[tuple[str, str]]:
    """"anna:person+olaf:object" -> [(name, plan), ...]. Unknown plan or bad shape: BadInput."""
    plans = load_plans()["plans"]
    out = []
    for part in subject.split("+"):
        name, sep, plan = part.partition(":")
        if not sep or not name.strip() or plan.strip() not in plans:
            raise BadInput(f"subject '{part}' is not name:plan. Plans: {', '.join(plans)}.")
        out.append((name.strip(), plan.strip()))
    return out


def has_eyes(answer: dict) -> bool:
    return any(isinstance(f, dict) and f.get("eyes") for f in answer.get("figures") or [])


def answer_problems(answer: dict) -> list[str]:
    """Why an answer is not usable at all (a lazy or broken one)."""
    out = [f"'{k}' must be a list" for k in LIST_KEYS if not isinstance(answer.get(k), list)]
    if not str(answer.get("seen", "")).strip():
        out.append("'seen' is empty")
    if not str(answer.get("worst", "")).strip():
        out.append("'worst' is empty")
    if not isinstance(answer.get("worst_is_mistake"), bool):
        out.append("'worst_is_mistake' must be true or false")
    if isinstance(answer.get("outline"), list) and not answer["outline"]:
        out.append("'outline' is empty")
    eyes = answer.get("eyes_ok")
    if has_eyes(answer) and not (isinstance(eyes, dict) and all(isinstance(eyes.get(k), bool) for k in ("complete", "match", "round"))):
        out.append("'eyes_ok' needs complete, match and round as true or false")
    for f in answer.get("figures") or []:
        if not isinstance(f, dict):
            out.append("a figure is not an object")
            continue
        out += [f"figure '{k}' must be a list of places, not {json.dumps(f.get(k))}" for k in PLACES
                if not (isinstance(f.get(k), list) and all(isinstance(p, str) and p for p in f[k]))]
        if not isinstance(f.get("fingers_per_hand"), list):
            out.append("'fingers_per_hand' must be a list with one number per hand")
        if not isinstance(f.get("hidden", {}), dict):
            out.append("'hidden' must be an object: part -> reason")
    return out


def judge_figure(fig: dict, plan_name: str) -> list[tuple[str, str]]:
    plan = load_plans()["plans"][plan_name]
    hidden = fig.get("hidden") or {}
    out = []
    for key, (low, high) in plan["counts"].items():
        parts = key.split("+")
        n = sum(len(fig.get(p, [])) for p in parts)
        why = any(str(hidden.get(p, "")).strip() for p in parts + [key])
        if n > high:
            out.append((f"count:{key}", f"{n} {key} on the {fig.get('who') or plan_name}, a {plan_name} has at most {high}"))
        elif n < low and not why:
            out.append((f"count:{key}", f"{n} {key} on the {fig.get('who') or plan_name}, a {plan_name} has {low} (no reason why one is hidden)"))
    if "fingers" in plan:
        low, high = plan["fingers"]
        bad = [n for n in fig.get("fingers_per_hand", []) if not isinstance(n, int) or not low <= n <= high]
        if bad and not str(hidden.get("fingers", "")).strip():
            out.append(("count:fingers", f"a hand with {bad[0]} fingers (allowed {low} to {high})"))
    return out


def judge(answers: dict, subject: str, plan: dict | None = None, questions=(), white=()) -> list[tuple[str, str]]:
    """[(rule, text)] of what is wrong. Empty: the picture passes. The looker never says "pass" itself."""
    data = plan or load_plans()
    wanted = parse_subject(subject)
    first = data["plans"][wanted[0][1]]
    allow = set(first.get("allow", []))
    out = []
    if not first.get("any_name"):
        seen = str(answers.get("seen", "")).lower()
        words = [w for name, p in wanted for w in [name, *data["words"].get(name.lower(), []), *data["plans"][p].get("seen", [])]]
        if not any(re.search(rf"\b{re.escape(w.lower())}(e?s)?\b", seen) for w in words):
            out.append(("seen", f"the looker saw '{answers.get('seen')}', not {' or '.join(n for n, _ in wanted)}"))
    figures = answers.get("figures", [])
    if any(data["plans"][p]["counts"] for _, p in wanted):
        if not figures and all(low == 0 for _, p in wanted for low, _ in data["plans"][p]["counts"].values()):
            pass        # a thing has no body parts to list
        elif len(figures) < len(wanted):
            out.append(("figures", f"{len(figures)} figure(s) seen, the subject has {len(wanted)}"))
        elif len(figures) <= 6:     # more figures than the subject (a flower beside the can) are fine: take the best match
            out += min(([x for fig, (_, p) in zip(order, wanted) for x in judge_figure(fig, p)]
                        for order in itertools.permutations(figures, len(wanted))), key=len)
    for key, what in FINDINGS.items():
        if answers.get(key) and key not in allow:
            out.append((key, f"{what}: {', '.join(map(str, answers[key]))[:120]}"))
    if answers.get("worst_is_mistake"):
        out.append(("worst", f"a drawing mistake: {answers.get('worst')}"))
    if white and answers.get("white_painted"):
        out.append(("white_painted", f"a white part has a colour: {', '.join(map(str, answers['white_painted']))[:120]}"))
    bad_eyes = [k for k, v in (answers.get("eyes_ok") or {}).items() if v is not True] if has_eyes(answers) else []
    if bad_eyes:
        out.append(("eyes_ok", "an eye is not " + " or not ".join(bad_eyes)))
    replies = answers.get("questions") or {}
    for q in questions:
        if str(replies.get(q, "")).strip().lower() != "no":
            out.append((q, f"'{QUESTIONS[q]}' was answered '{replies.get(q, 'nothing')}'"))
    return out


def judge_record(rec: dict, item_id: str, digest: str, accepted: list) -> list[str]:
    """What is wrong with a stored look. The verdict is worked out again, never read from the record."""
    out = []
    if rec.get("canary") != "found" or not rec.get("answers"):
        return ["the record has no look with a found hidden card"]
    answer = rec["answers"][-1]
    bad = answer_problems(answer)
    if bad:
        return ["the stored answer is not usable: " + bad[0]]
    found = judge(answer, rec["subject"], questions=rec.get("warn", []), white=rec.get("white", []))
    found += [(r, t) for r, level, t in rec.get("script", []) if level == "BLOCK"]
    if rec.get("round", 0) > 2:
        found.append(("rounds", "more than 2 repair rounds: drop this picture, or draw a new one and give record --redrawn with its id"))
    for rule, text in found:
        if not is_accepted(accepted, item_id, rule, digest):
            out.append(f"{rule}: {text}")
    return out


def canary_found(found: list, card: dict) -> bool:
    """True when the looker saw the known fault of the hidden bad card: by its rule, or as a fault in words that name
    the right place (`says` in canaries.json: a lump under the belly may be told as "strange" instead of as a leg)."""
    says = read_json(DATA / "canaries/canaries.json", {}).get(Path(card["folder"]).name, {}).get("says", [])
    return any(rule in card["fault"] or rule in ("strange", "worst") and any(w in text.lower() for w in says)
               for rule, text in found)


# ---------- verify, check, baseline ----------

def next_command(item: Item, records: Path) -> str:
    where = ""
    if records.resolve() != (DATA / "looks").resolve():
        where = f" --theme {item.folder} --records {records}" if item.kind == "sheet" else f" --records {records}"
    return f"{RUN} card --ids {item.id} --subject {item.id}=NAME:PLAN --out /tmp/cards{where}"


def verify_items(items: list[Item], records: Path, base: Base) -> tuple[list[str], dict]:
    """(failure lines, counts)."""
    fails, count = [], {"looked": 0, "baseline": 0}
    accepted = accepted_list(records)
    for item in items:
        guard_private(item.folder, records)
        rec, digest = record_of(item, records), item_hash(item)
        name = f"{item.theme}/{item.id}"
        look = f"Look at it: {next_command(item, records)}"
        if rec is None:
            fails.append(f"{name}: new picture, nobody has looked at it. {look}")
        elif rec.get("hash") != digest:
            fails.append(f"{name}: the files or its theme.json entry changed after the last look. {look}")
        elif rec.get("state") == "baseline":
            if base.hash(item) == digest:
                count["baseline"] += 1
            else:
                fails.append(f"{name}: a new or changed picture cannot be 'baseline' (it is not like this at {base.ref}). {look}")
        elif rec.get("state") == "looked":
            why = judge_record(rec, item.id, digest, accepted)
            if why:
                fails.append(f"{name}: did not pass the look: {'; '.join(why)}. Repair the picture, then: {look}")
            else:
                count["looked"] += 1
        else:
            fails.append(f"{name}: the record is broken. {look}")
    return fails, count


def summary(count: dict) -> str:
    return f"{count['looked']} looked, {count['baseline']} baseline (not passed)"


def verify(root: Path, records: Path | None = None, base_ref: str = "origin/main", themes=None) -> int:
    records = records or default_records(root)
    items = all_items(root, themes)
    fails, count = verify_items(items, records, Base(base_ref, records))
    for line in fails:
        print("FAIL " + line)
    warn_backgrounds(items, records)
    print(f"{summary(count)}, {len(fails)} failing")
    return 1 if fails else 0


def warn_backgrounds(items: list[Item], records: Path):
    seen = {}
    for item in items:
        rec = record_of(item, records) or {}
        kind = str((rec.get("answers") or [{}])[-1].get("bg_kind", "")).strip().lower()
        if item.kind == "sheet" and kind:
            seen.setdefault((item.theme, kind), []).append(item.id)
    for (theme, kind), ids in seen.items():
        if len(ids) >= 3:
            print(f"WARN {theme}: {len(ids)} sheets have the same background '{kind}' ({', '.join(ids)}). Vary it next time.")


def script_fails(items: list[Item], results: dict, accepted: list) -> list[str]:
    out = []
    for item in items:
        digest = item_hash(item)
        for rule, level, text in results.get((item.theme, item.id), []):
            line = f"{item.theme}/{item.id}: [{rule}] {text}"
            if is_accepted(accepted, item.id, rule, digest):
                print("ACCEPTED " + line)
            elif level == "BLOCK":
                out.append(line)
            else:
                print("WARN " + line)
    return out


def dropped_sheets(items: list[Item], base: Base, allowed: set, accepted: list) -> list[str]:
    out = []
    for folder in sorted({i.folder for i in items if i.kind == "sheet"}):
        now = {i.id for i in sheet_items(folder)}
        for sid in sorted(set(base.entries(folder)) - now - allowed):
            if not any(a["id"] == sid and a["rule"] == "dropped" for a in accepted):
                out.append(f"{folder.name}/{sid}: [dropped] the sheet was there before and is gone: finished drawings of it "
                           f"are lost. Keep the id, or run check again with --dropped {sid}.")
    return out


def gate_theme(folder: Path, records: Path, base: str = "origin/main") -> list[str]:
    """Everything a theme needs before it is published: failure lines, empty when it may go out."""
    folder, records = Path(folder), Path(records)
    guard_private(folder, records)
    at = Base(base, records)
    items = sheet_items(folder)
    todo = [i for i in items if (record_of(i, records) or {}).get("state") != "baseline"
            or record_of(i, records).get("hash") != item_hash(i)]
    fails = script_fails(todo, run_checks(todo, at), accepted_list(records))
    return fails + verify_items(items, records, at)[0]


def stamp(folder: Path) -> str:
    """The theme's gate stamp: the app computes the same over the files it downloads."""
    folder = Path(folder)
    data = read_json(folder / "theme.json")
    names = {s[k] for s in data["sheets"] for k in ("image", "thumb", "barrier", "vector") if s.get(k)}
    if data.get("cover"):
        names.add(data["cover"])
    names.add("theme.json")
    lines = "".join(f"{n} {hashlib.sha256((folder / n).read_bytes()).hexdigest()}\n" for n in sorted(names))
    return hashlib.sha256(f"gate{GATE}\n{lines}".encode()).hexdigest()[:32]


def select(items: list[Item], ids) -> list[Item]:
    missing = set(ids) - {i.id for i in items}
    if missing:
        raise BadInput(f"no such picture: {', '.join(sorted(missing))}. Sheet ids are in theme.json; "
                       "assets are image set names; stories are story-<id>.")
    return [i for i in items if i.id in ids]


def cmd_check(a) -> int:
    base = Base(a.base, a.records)
    items = all_items(a.root, a.theme)
    for item in items:
        guard_private(item.folder, a.records)
    todo = select(items, a.ids) if a.ids else items if a.all else changed(items, base)
    fails = script_fails(todo, run_checks(todo, base), accepted_list(a.records))
    for sid in {i.id for i in items if i.kind == "sheet" and sum(j.id == i.id for j in items) > 1}:
        fails.append(f"{sid}: [files] two sheets have this id. Give one a new id.")
    if not a.ids:
        fails += dropped_sheets(items, base, set(a.dropped or []), accepted_list(a.records))
    for theme in sorted({i.folder for i in items if i.kind == "sheet"}):
        now, data = read_json(theme / "theme.json"), base.read(theme, "theme.json")
        was = json.loads(data) if data else {}
        if was and (now.get("cover") != was.get("cover") or
                    {s["id"] for s in now["sheets"]} != {s["id"] for s in was["sheets"]}):
            print(f"WARN {theme.name}: [cover] the cover or the list of sheets changed. Is the cover still the most telling sheet?")
    for line in fails:
        print("BLOCK " + line)
    print(f"checked {len(todo)} picture(s), {len(fails)} blocking")
    return 1 if fails else 0


def cmd_baseline(a) -> int:
    items = all_items(a.root, a.theme)
    for item in items:
        guard_private(item.folder, a.records)
    done = []
    for kind in ("sheet", "asset", "story"):
        mine = [i for i in items if i.kind == kind and (not a.kind or a.kind == kind)]
        if not mine:
            continue
        if any(records_file(i, a.records).exists() for i in mine):
            print(f"{kind}: records exist already, baseline runs only once. New pictures need a look (card).")
            continue
        results = run_checks(mine, Base(a.base, a.records))
        files = {}
        for item in mine:
            files.setdefault(records_file(item, a.records), {})[item.id] = {
                "state": "baseline", "hash": item_hash(item), "script": results[(item.theme, item.id)],
                "note": "looked at 2026-12-23, no record kept; not passed by this gate"}
        for path, data in files.items():
            write_json(path, data)
        done += mine
        rules = {}
        for item in mine:
            for rule, level in {(f[0], f[1]) for f in results[(item.theme, item.id)]}:
                rules.setdefault((rule, level), []).append(item.id)
        for (rule, level), ids in sorted(rules.items()):
            print(f"{kind}: {level} {rule} on {len(ids)}: {', '.join(ids)}")
        print(f"{kind}: {len(mine)} stored as baseline (not passed)")
    return 0 if done else 2


# ---------- cards ----------

def label(draw, xy, text, size=18, fill=(40, 40, 40)):
    draw.text(xy, text, fill=fill, font=cm.font(size))


def fit(img: Image.Image, box) -> Image.Image:
    img = img.convert("RGB")
    scale = min(box[0] / img.width, box[1] / img.height)
    return img.resize((max(1, round(img.width * scale)), max(1, round(img.height * scale))), Image.LANCZOS)


def flat(img: Image.Image, colour=(255, 255, 255)) -> Image.Image:
    out = Image.new("RGBA", img.size, colour + (255,))
    out.alpha_composite(img.convert("RGBA"))
    return out.convert("RGB")


def paint(folder: Path, sheet: dict) -> tuple[Image.Image, list]:
    """The sheet painted as the app paints it, and boxes (sheet pixels) around its eyes."""
    art = cm.load_art(folder / sheet["image"])
    colours = sheet.get("colours")
    r = cm.compute(art, cm.load_barrier(folder, sheet), colours)
    _, full = mc.paint_like_app(r, colours)
    rgb = np.array(cm.lut(r["labels"], {i: tuple(int(v[k:k + 2], 16) for k in (0, 2, 4)) for i, v in full.items()}))
    cm.paint_irises(rgb, r, colours)
    img = Image.fromarray(rgb, "RGB").convert("RGBA")
    if sheet.get("reveal"):  # a hidden picture: the drawing that shows at the end
        with Image.open(folder / sheet["reveal"]) as done:
            img = done.convert("RGBA")
    img.alpha_composite(art)
    eyes = {int(r["labels"][y, x]) for x, y in (point_px(c, *art.size) for c in colours or [] if c.get("eye"))}
    eyes |= sc.find_eyes(art, r, ink_of(art))
    boxes = []
    for i in sorted(eyes - {0, r["background"]}):
        ys, xs = np.nonzero(r["labels"] == i)
        side = max(xs.max() - xs.min(), ys.max() - ys.min()) * 0.9 + 20
        cx, cy = (xs.max() + xs.min()) / 2, (ys.max() + ys.min()) / 2
        boxes.append((int(cx - side), int(cy - side), int(cx + side), int(cy + side)))
    return img.convert("RGB"), boxes[:4]


def grid(canvas: Image.Image, at, size):
    """A light A-F, 1-8 grid in the margin only."""
    d = ImageDraw.Draw(canvas)
    (x, y), (w, h) = at, size
    d.rectangle([x - 1, y - 1, x + w, y + h], outline=(200, 200, 200))
    for i in range(7):
        gx = x + i * w / 6
        d.line([gx, y - 10, gx, y - 2], fill=(160, 160, 160))
        d.line([gx, y + h + 1, gx, y + h + 9], fill=(160, 160, 160))
        if i < 6:
            label(d, (gx + w / 12 - 5, y - 24), "ABCDEF"[i], 16, (130, 130, 130))
    for i in range(9):
        gy = y + i * h / 8
        d.line([x - 10, gy, x - 2, gy], fill=(160, 160, 160))
        if i < 8:
            label(d, (x - 24, gy + h / 16 - 8), str(i + 1), 16, (130, 130, 130))


def sheet_card(item: Item, questions: list, base: Base) -> tuple[Image.Image, Image.Image]:
    """(the card, the plain picture for the small first look)."""
    sh, folder = item.entry, item.folder
    art = cm.load_art(folder / sh["image"])
    lines = flat(vectorize.render((folder / sh["vector"]).read_bytes()) if sh.get("vector") else art)
    painted, boxes = paint(folder, sh)
    card = Image.new("RGB", (1560, 1240), "white")
    d = ImageDraw.Draw(card)
    for x, img, title in ((40, lines, "lines"), (810, painted, "painted as in the app")):
        small = fit(img, (720, 900))
        card.paste(small, (x, 40))
        label(d, (x, 4), title, 14)
        if title == "lines":
            grid(card, (x, 40), small.size)
    zoom = 3 * min(720 / art.width, 900 / art.height)
    row = 40 + fit(lines, (720, 900)).height + 40      # the close-ups go right under the two pictures
    x = 20
    old = base.item(item) if "repair" in questions else None
    before = base.read(folder, old.entry["image"]) if old else None
    before = flat(Image.open(io.BytesIO(before))) if before else None
    for box in boxes:
        side = box[2] - box[0]
        for img, title in ((before, "eye before"), (painted, "eye")):
            if img is None:
                continue
            size = min(260, max(90, round(side * zoom)))
            if x + size > 1540:
                break
            card.paste(img.crop(box).resize((size, size), Image.LANCZOS), (x, row))
            label(d, (x, row - 20), title, 14)
            x += size + 16
    if "duplicate" in questions:
        others = [i for i in sheet_items(folder) if i.id != item.id and (folder / i.entry["image"]).is_file()]
        mine = sketch(folder / sh["image"])
        other = max(others, key=lambda i: similarity(mine, sketch(folder / i.entry["image"])))
        small = fit(flat(cm.load_art(folder / other.entry["image"])), (240, 240))
        card.paste(small, (1300, row))
        label(d, (1300, row - 20), "other sheet", 14)
    card = card.crop((0, 0, 1560, row + (280 if boxes or "duplicate" in questions else 0)))
    return card, painted if is_mosaic(item) else lines


def asset_card(item: Item) -> tuple[Image.Image, Image.Image]:
    mascot = item.id.removeprefix("mascot_") if item.id in [f"mascot_{m}" for m in MASCOTS] else None
    pics = [f for f in item.files if f.lower().endswith(PICTURE)]
    if mascot:
        render_puppet.A = item.folder
        poses = [{}, {"armL": 34, "armR": -14}, {"head": 6, "tail": 9, "braidL": 6, "braidR": -6},
                 {"legL": 8, "legR": -8}, {"cape": 10, "head": -6}, {"blink": 1}]
        shots = [render_puppet.render(mascot, p) for p in poses]
        card = Image.new("RGB", (1500, 1000), "white")
        for k, img in enumerate(shots):
            card.paste(img.resize((500, 500), Image.LANCZOS), (k % 3 * 500, k // 3 * 500))
        return card, shots[0]
    path = max((item.folder / f for f in pics), key=lambda p: Image.open(p).width)
    img = Image.open(path).convert("RGBA")
    scale = int(re.search(r"@(\d)x", path.name).group(1)) if "@" in path.name else 1
    real = img.resize((max(1, img.width // scale), max(1, img.height // scale)), Image.LANCZOS)
    card = Image.new("RGB", (1500, 1000), "white")
    d = ImageDraw.Draw(card)
    for x, colour in ((0, (255, 255, 255)), (750, APP_BG)):
        d.rectangle([x, 0, x + 749, 759], fill=colour)
        card.paste(fit(flat(img, colour), (700, 560)), (x + 25, 190))
        card.paste(fit(flat(real, colour), (min(real.width, 250), min(real.height, 150))), (x + 25, 20))
        label(d, (x + 300, 20), "real size (left), large (below)", 14)
    family = item.id.split("_")[0]
    others = [i for i in asset_items(item.folder) if i.id.split("_")[0] == family and i.id != item.id]
    label(d, (20, 766), "neighbours of the same family:", 14)
    for k, other in enumerate(others[:3]):
        f = next((f for f in other.files if f.lower().endswith(PICTURE)), None)
        if f:
            card.paste(fit(flat(Image.open(item.folder / f), APP_BG), (400, 200)), (20 + k * 480, 790))
    return card, flat(img)


def story_card(item: Item, tmp: Path) -> tuple[Image.Image, Image.Image]:
    book = read_json(item.folder / item.files[0])
    pages = []
    for page in book["pages"]:
        pages.append(story_picture(page, book["colours"], 2).resize((500, 324), Image.Resampling.LANCZOS))
    w, h = pages[0].size
    card = Image.new("RGB", (3 * w + 40, -(-len(pages) // 3) * (h + 30)), "white")
    d = ImageDraw.Draw(card)
    for n, page in enumerate(pages):
        x, y = n % 3 * (w + 20), n // 3 * (h + 30)
        label(d, (x + 4, y + 4), f"page {n + 1}", 16)
        card.paste(page, (x, y + 28))
    return card, pages[book.get("cover", 0)]


def card_questions(item: Item, findings: list) -> list:
    rules = [rule for rule, level, _ in findings if level == "WARN" and rule in QUESTIONS]
    if item.kind == "asset" and item.id.startswith("mascot_"):
        rules += ["crown", "puppet"]
    elif item.kind == "asset" and not any(f.lower().endswith(PHOTO) for f in item.files):
        rules.append("asset")          # a full picture has square edges on purpose
    return sorted(set(rules))


def make_card(item: Item, out: Path, name: str, questions: list, base: Base, refs: Path) -> list[str]:
    """Writes <name>-1.png (small), <name>-2.png (card) and, for a known character, <name>-3.png (reference)."""
    if item.kind == "sheet":
        card, plain = sheet_card(item, questions, base)
    elif item.kind == "asset":
        card, plain = asset_card(item)
    else:
        card, plain = story_card(item, out)
    label(ImageDraw.Draw(card), (card.width // 2 - 60, 2), f"card {name}", 18, (200, 30, 30))
    thumb = plain.copy()
    thumb.thumbnail((160, 160), Image.LANCZOS)
    thumb.save(out / f"{name}-1.png")
    card.save(out / f"{name}-2.png")
    files = [f"{name}-1.png", f"{name}-2.png"]
    who = read_json(sch.RULES).get(item.id, {}).get("who", "")
    for ref in sorted(refs.glob("*.png")) if refs.is_dir() and who else []:
        if names_in(who, {ref.stem: 1}):
            Image.open(ref).save(out / f"{name}-3.png")
            files.append(f"{name}-3.png")
            break
    return files


EXAMPLE = {"card": "k0000", "seen": "what the small picture shows", "outline": ["head B2", "left ear B1", "..."],
           "strange": [], "figures": [
    {"who": "...", "eyes": ["C3"], "ears": [], "arms": [], "hands": [], "fingers_per_hand": [], "legs": [], "wings": [],
     "tails": [], "hidden": {}}], "marks": [], "loose_lines": [], "cut_off": [],
    "eyes_ok": {"complete": True, "match": True, "round": True}, "merged_areas": [], "white_painted": [],
    "wrong_colours": [], "off_model": [], "features": [], "objects": 1, "background": False, "bg_kind": "",
    "questions": {}, "worst": "the weakest thing on this picture",
    "worst_is_mistake": False, "unsure": []}

TASK = """# Look at these pictures

You check line drawings for a small child's colouring app. An AI drew them, and some have a drawing mistake: a part too
many, a part missing, a part in the wrong place, a stray line. Find the mistakes. Do the cards one by one.

1. Open <card>-1.png. Write what you see in `seen`.
2. Open <card>-2.png. Left: the lines, with a grid A to F, 1 to 8. Right: painted. Below: close-ups of the eyes, if any.
3. `outline`: go round the main subject clockwise from the top. Name EVERY part that sticks out or is joined to it, with
   its grid place. Name it by its shape: a fan-shaped fin at the wrong end is still a tail fin.
4. `strange`: every part in `outline` that a real one does not have, has at another place, or that you cannot explain;
   also a wanted part that is missing or not joined. Compare with how the real thing is built.
5. `figures`: one entry for each person, animal or main thing. List each body part you can see, one grid place per part
   (two tails: two places). Never write a number. All wings count, upper and lower. A front paw of a four-legged animal is
   a leg. Fins are not arms, legs or wings, and wheels are not legs: leave them out.
   `hidden`: a part you cannot see, with the reason: {"legs": "one is behind the body"}. `fingers_per_hand`: a number
   per hand, only when fingers are drawn.
6. If there is <card>-3.png, it is the reference: three features in `features`, every difference in `off_model`.

The card's name is printed at the top of its big picture: give it back in `card`, so that no two answers are swapped.
Some cards have their own questions at the end of this file: answer each in `questions` with "yes" or "no".

The other lists are for faults only. Leave them empty when there is no fault.
- `marks`: letters, signs, arrows, a frame, a black blot.
- `loose_lines`: a line or scrap outside the subject that belongs to nothing, or that sticks out of an outline.
- `cut_off`: a part of the subject that stops for no reason. The end of the ground line is not a fault.
- `merged_areas`: in the painted picture one colour runs over two different things (hair and face, dress and skin).
- `wrong_colours`: a colour the real thing never has. A drawing may use simple colours.
- `eyes_ok`: `complete` (no line is missing), `match` (both in the same style; a wink is fine), `round` (clean curves). A
  simple dot or a closed eye is fine. null when nothing has eyes.
- `unsure`: only a part that may be a drawing mistake and that you cannot decide. Not notes about this task.

These are normal, not faults: a leg or arm that is open into the body, short strokes for wrinkles, fur, folds or fins,
a part hidden behind another one, dark seeds, hooves or tyres, white parts, small details.

`worst` is required, different on every card, and may be small. `worst_is_mistake`: true when `worst` is something a careful
artist would draw again (it does not look like the thing it should be, it is not joined where it should be, it cannot be
explained); false when it is only small, thin or busy. Answer with a JSON list, one object per card:
"""


def task_text(cards: list) -> str:
    lines = [TASK + "```", json.dumps([EXAMPLE], ensure_ascii=False), "```", ""]
    for name, questions, white in cards:
        lines.append(f"## {name}")
        for q in questions:
            lines.append(f"- `questions.{q}` (yes or no): {QUESTIONS[q]}")
        if white:
            lines.append(f"- In `white_painted` list which of these have a colour: {', '.join(white)}.")
    return "\n".join(lines) + "\n"


def parse_pairs(pairs) -> dict:
    out = {}
    for p in pairs or []:
        item_id, sep, subject = p.partition("=")
        if not sep:
            raise BadInput(f"--subject '{p}' is not ID=name:plan.")
        parse_subject(subject)
        out[item_id] = subject
    return out


def cmd_card(a) -> int:
    base = Base(a.base, a.records)
    everything = all_items(a.root, a.theme)
    items = select(everything, a.ids)
    subjects = parse_pairs(a.subject)
    out = a.out.resolve()
    for item in items:
        guard_private(item.folder, a.records)
        if not is_public(item.folder) and out.is_relative_to(REPO):
            raise BadInput("--out is inside the public repo, and the pictures are private. Use a folder in /tmp.")
        if item.kind == "story":
            subjects.setdefault(item.id, "story:story")
        if item.id not in subjects:
            raise BadInput(f"say what {item.id} shows: --subject {item.id}=NAME:PLAN ({', '.join(load_plans()['plans'])}).")
    canaries = read_json(DATA / "canaries" / "canaries.json", {})
    if not canaries:
        raise BadInput("tools/gate/canaries/canaries.json is empty: a batch needs a hidden bad card.")
    results = run_checks(items, base)
    fails = script_fails(items, results, accepted_list(a.records))
    if fails:
        for line in fails:
            print("BLOCK " + line)
        print("Fix these first; a card is made only for a picture the scripts let through.")
        return 1
    key = {"records": str(a.records.resolve()), "batches": {}}
    for start in range(0, len(items), BATCH):
        batch = "b" + secrets.token_hex(3)
        folder = out / "cards" / batch
        folder.mkdir(parents=True, exist_ok=True)
        part = items[start:start + BATCH]
        choices = [k for k in canaries if canaries[k]["id"] not in {i.id for i in part}] or list(canaries)
        bad = random.choice(choices)
        hidden = sheet_items(DATA / "canaries" / bad)[0]
        part = part + [hidden]
        random.shuffle(part)
        cards, listed = {}, []
        for item in part:
            name = "k" + secrets.token_hex(2)
            canary = item is hidden
            if canary:
                findings = run_checks([item], Base("HEAD", a.records))[(item.theme, item.id)]
            else:
                findings = results[(item.theme, item.id)]
            questions = card_questions(item, findings)
            if canary:
                questions = [q for q in questions if q != "repair"]
            make_card(item, folder, name, questions, base, a.records / "refs")
            listed.append((name, questions, white_parts(item)))
            cards[name] = {"kind": item.kind, "id": item.id, "theme": item.theme, "folder": str(item.folder.resolve()),
                           "hash": item_hash(item), "warn": questions, "white": white_parts(item),
                           "script": findings, "canary": canary,
                           "subject": canaries[bad]["subject"] if canary else subjects[item.id]}
            if canary:
                cards[name]["fault"] = canaries[bad]["fault"]
        (folder / "TASK.md").write_text(task_text(listed), encoding="utf-8")
        key["batches"][batch] = cards
        print(f"{batch}: {len(cards)} cards in {folder} (give the looker this folder and nothing else)")
    write_json(out / "key.json", key)
    print(f"then: {RUN} record --key {out / 'key.json'} --answers <answers.json> --looker <model>")
    return 0


# ---------- record ----------

def cmd_record(a) -> int:
    key = read_json(a.key)
    records = Path(key["records"])
    answers = {}
    for path in a.answers:
        data = read_json(Path(path))
        if not isinstance(data, list) or not all(isinstance(x, dict) and x.get("card") for x in data):
            raise BadInput(f"{path} must be a JSON list of answers, each with its 'card'.")
        answers.update({x["card"]: x for x in data})
    known = {name for cards in key["batches"].values() for name in cards}
    if not answers or set(answers) - known:
        raise BadInput("the answers are for cards that are not in this key.json.")
    if not any(m in a.looker.lower() for m in LOOKERS):
        raise BadInput(f"{a.looker} may not look: it did not pass the exam (tools/gate/exam.json). Use Sonnet.")
    void = failed = False
    for batch, cards in key["batches"].items():
        if not set(cards) & set(answers):
            continue
        problems = [f"{n}: no answer" for n in cards if n not in answers]
        for n in cards:
            problems += [f"{n}: {p}" for p in answer_problems(answers.get(n, {}))] if n in answers else []
        worst = [str(answers[n].get("worst", "")).strip().lower() for n in cards if n in answers]
        if len(set(worst)) != len(worst):
            problems.append("two cards have the same 'worst'")
        for n, c in cards.items():
            if c["canary"] and not problems:
                if not canary_found(judge(answers[n], c["subject"], questions=c["warn"], white=c["white"]), c):
                    problems.append("the looker missed the hidden bad card")
        if problems:
            void = True
            print(f"VOID {batch}: {'; '.join(problems[:6])}. Nothing of this batch is stored: give the cards to a new looker.")
            continue
        for name, c in cards.items():
            if c["canary"]:
                continue
            items = sheet_items(Path(c["folder"])) if c["kind"] == "sheet" else \
                asset_items(Path(c["folder"])) if c["kind"] == "asset" else story_items(Path(c["folder"]))
            item = next((i for i in items if i.id == c["id"]), None)
            if item is None or item_hash(item) != c["hash"]:
                failed = True
                print(f"FAIL {c['id']}: it changed after the card was made. Make a new card.")
                continue
            guard_private(item.folder, records)
            data = read_json(records_file(item, records), {})
            old = data.get(item.id, {})
            accepted = accepted_list(records)
            old_failed = old.get("state") == "looked" and judge_record(old, item.id, old.get("hash"), accepted)
            history, repairs = [], 0
            if old.get("state") == "looked" and old.get("hash") == c["hash"]:
                if old_failed and len(old["answers"]) > 1:
                    failed = True
                    print(f"FAIL {item.id}: two looks found a fault and the picture did not change. Repair it, or drop it.")
                    continue
                history, repairs = old["answers"], old.get("round", 0)
            elif old:
                repairs = 0 if item.id in (a.redrawn or []) else old.get("round", 0) + bool(old_failed)
            rec = {"hash": c["hash"], "state": "looked", "date": datetime.date.today().isoformat(), "subject": c["subject"],
                   "looker": a.looker, "batch": batch, "canary": "found", "round": repairs, "gate": GATE,
                   "warn": c["warn"], "white": c["white"], "script": c["script"], "answers": history + [answers[name]]}
            data[item.id] = rec
            write_json(records_file(item, records), data)
            why = judge_record(rec, item.id, c["hash"], accepted)
            failed |= bool(why)
            again = (" First failed look: give it a second look by a new looker (card again); a clean second look "
                     "counts, two failed looks mean repair or drop.") if why and len(rec["answers"]) == 1 else ""
            print(f"FAIL {item.id}: {'; '.join(why)}.{again}" if why else f"pass {item.id}")
            ans = answers[name]
            if item.kind == "sheet" and isinstance(ans.get("background"), bool):
                alone = ans.get("objects") == 1 and not ans["background"]
                if alone and all(p in ("object", "plant") for _, p in parse_subject(c["subject"])):
                    print(f"WARN {item.id}: one simple thing alone; a background or more things would be better.")
                elif ans["background"] and any(p in ("person", "upright animal") for _, p in parse_subject(c["subject"])):
                    print(f"WARN {item.id}: a character with a background; characters stand alone.")
    return 3 if void else 1 if failed else 0


# ---------- command line ----------

def main(argv=None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--root", type=Path, default=REPO, help="this repo (default) or the private themes repo")
    common.add_argument("--theme", type=Path, action="append", help="only this theme folder (repeatable)")
    common.add_argument("--records", type=Path, help="where the records are (default: by --root)")
    common.add_argument("--base", default="origin/main")
    sub = p.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("check", parents=[common])
    c.add_argument("--ids", nargs="+")
    c.add_argument("--all", action="store_true")
    c.add_argument("--dropped", nargs="+")
    c = sub.add_parser("card", parents=[common])
    c.add_argument("--ids", nargs="+", required=True)
    c.add_argument("--subject", nargs="+", action="extend")
    c.add_argument("--out", type=Path, required=True)
    c = sub.add_parser("record")
    c.add_argument("--key", type=Path, required=True)
    c.add_argument("--answers", nargs="+", required=True)
    c.add_argument("--looker", required=True)
    c.add_argument("--redrawn", nargs="+", help="ids that are a new drawing, not a repair: their repair rounds start again")
    sub.add_parser("verify", parents=[common])
    c = sub.add_parser("baseline", parents=[common])
    c.add_argument("--kind", choices=("sheet", "asset", "story"))
    a = p.parse_args(argv)
    try:
        if a.cmd == "record":
            return cmd_record(a)
        a.records = a.records or default_records(a.root)
        if a.cmd == "verify":
            return verify(a.root, a.records, a.base, a.theme)
        return {"check": cmd_check, "card": cmd_card, "baseline": cmd_baseline}[a.cmd](a)
    except (BadInput, FileNotFoundError, json.JSONDecodeError, KeyError) as e:
        print(f"bad input: {e}")
        return 2


if __name__ == "__main__":
    sys.exit(main())
