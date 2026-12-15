"""Character colour check: does every sheet's colour map really look like its characters?

Used by sheet_colours.py (writes characters.md). Rules are in tools/colour-maps/characters.json:
per sheet the colour families that must appear, as a share of the coloured area (white eyes and black ink do not count).
Plus one rule for every sheet: the face (the biggest area next to the eyes) must not be black or very dark:
that means hair and face are one area and the face would be coloured like hair.
"""
import colorsys
import json
from pathlib import Path

RULES = Path(__file__).resolve().parent / "colour-maps" / "characters.json"


def family(hexv: str):
    r, g, b = (int(hexv[i:i + 2], 16) / 255 for i in (0, 2, 4))
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    h *= 360
    if v < 0.3:
        return "dark"
    if s < 0.12:
        return "white" if v > 0.92 else "grey"
    out = []
    if 195 <= h <= 245 and s > 0.25:
        out.append("lightblue" if v > 0.85 and s < 0.55 else "blue")
        if v > 0.8 and s < 0.7 and h < 215:
            out = ["lightblue"]
    if (h >= 340 or h < 10) and s > 0.5:
        out.append("red")
    if 320 <= h < 345:
        out.append("pink")
    if 10 <= h < 40 and s > 0.55 and v > 0.6:
        out.append("orange")
    if 10 <= h < 45 and s > 0.15 and v <= 0.72:
        out.append("brown")
    if 10 <= h < 45 and 0.1 <= s <= 0.6 and v > 0.55:
        out.append("skin")
    if 28 <= h < 55 and s < 0.4 and v > 0.8:
        out.append("cream")
    if 45 <= h < 70 and s > 0.3:
        out.append("yellow")
    if 85 <= h < 165 and s > 0.25:
        out.append("green")
    if 165 <= h < 195 and s > 0.25:
        out.append("teal")
    if 255 <= h < 320 and s > 0.2:
        out.append("purple")
    return out or ["other"]


def check(sheet_id: str, areas: list, face_hex):
    """areas: [(hex, pixels)] of every coloured area. Returns (status, lines)."""
    rules = json.loads(RULES.read_text(encoding="utf-8")).get(sheet_id)
    total = sum(p for hx, p in areas if hx != "FFFFFF" and family(hx) not in ("dark",)) or 1
    share = {}
    for hx, p in areas:
        if hx == "FFFFFF":
            continue
        fams = family(hx)
        fams = [fams] if isinstance(fams, str) else fams
        for f in fams:
            share[f] = share.get(f, 0) + p / total
    share["blue"] = share.get("blue", 0) + share.get("lightblue", 0)   # a light blue shirt is blue too
    lines, bad = [], False
    if rules:
        for fam, need in rules["need"].items():
            got = share.get(fam, 0)
            ok = got >= need
            bad |= not ok
            lines.append(f"{'ok  ' if ok else 'FAIL'} {rules['who']}: {fam} {got:.0%} (needs {need:.0%})")
        if rules.get("unconfirmed"):
            lines.append("ask Balázs: the real colours of this character are not confirmed")
    else:
        lines.append("no character rule for this sheet")
    if face_hex and family(face_hex) == "dark":
        bad = True
        lines.append(f"FAIL face area is dark ({face_hex}): hair and face are probably one area")
    return ("FAIL" if bad else "ok"), lines
