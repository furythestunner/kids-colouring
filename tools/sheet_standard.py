"""One command that makes a theme standard: fix, complete the colours, check again.

  uv run --with pillow --with numpy --with scipy python -I tools/sheet_standard.py --theme <theme folder> --out <folder> [--titles] [--drop <sheet id>] [--src <originals folder>]

<folder>/compare-before/  with --src: the untouched theme against the originals; flagged sheets are put back to the original lines
<folder>/before/   report of the untouched theme (tools/sheet_quality.py check)
<folder>/fixed/<theme id>/  the finished theme: cleaned sheets, thumbnails, barrier files, complete colour map
<folder>/after/    report of the finished theme (report.md, contact.png: PASS / LOOK per sheet)
<folder>/colours.png  every sheet painted with its colour map (look here for wrong colours)
<folder>/compare/  with --src: report.md and compare.png, original against result (regressions in red)
<folder>/summary.md  pass/fail per step. The source folder is never changed.
Steps: sheet_quality fix, sheet_colours, sheet_quality check. Copy the finished theme back yourself after a look.
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def call(script, *a):
    r = subprocess.run([sys.executable, "-I", str(HERE / script), *a], capture_output=True, text=True)
    if r.returncode:
        sys.exit(f"{script} failed:\n{r.stdout[-1500:]}\n{r.stderr[-1500:]}")


def counts(folder: Path) -> dict:
    out = {}
    for r in json.loads((folder / "report.json").read_text(encoding="utf-8")):
        out[r["status"]] = out.get(r["status"], 0) + 1
    return out


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--theme", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--titles", action="store_true")
    p.add_argument("--drop", action="append", default=[], metavar="SHEET_ID", help="leave this sheet out of the finished theme (its id stays unused)")
    p.add_argument("--src", help="folder with the original PDFs or images: also checks the result against them (sheet_compare.py)")
    a = p.parse_args()
    out = Path(a.out)
    tid = json.loads((Path(a.theme) / "theme.json").read_text(encoding="utf-8"))["id"]
    source = a.theme
    call("sheet_quality.py", "check", "--theme", a.theme, "--out", str(out / "before"))
    if a.src:  # a sheet that lost detail or got heavy in an earlier pass goes back to the original lines first
        call("sheet_compare.py", "--theme", a.theme, "--src", a.src, "--out", str(out / "compare-before"), "--restore", str(out / "restored"))
        source = str(out / "restored" / tid)
    call("sheet_quality.py", "fix", "--theme", source, "--out", str(out / "step1"), *(["--titles"] if a.titles else []))
    call("sheet_colours.py", "--theme", str(out / "step1" / tid), "--out", str(out / "fixed"))
    if a.drop:
        tj = out / "fixed" / tid / "theme.json"
        data = json.loads(tj.read_text(encoding="utf-8"))
        for sh in [x for x in data["sheets"] if x["id"] in a.drop]:
            for k in ("image", "thumb", "barrier"):
                if sh.get(k):
                    (out / "fixed" / tid / sh[k]).unlink(missing_ok=True)
        data["sheets"] = [x for x in data["sheets"] if x["id"] not in a.drop]
        tj.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    call("sheet_quality.py", "check", "--theme", str(out / "fixed" / tid), "--out", str(out / "after"))
    if a.src:
        call("sheet_compare.py", "--theme", str(out / "fixed" / tid), "--src", a.src, "--out", str(out / "compare"))
    (out / "colours.png").write_bytes((out / "fixed" / "colours.png").read_bytes())
    b, f = counts(out / "before"), counts(out / "after")
    lines = [f"# {tid}", "", f"before: {b}", f"after: {f}", "",
             "Open after/report.md for what is left (LOOK = a human decides), colours.png for the colours."]
    (out / "summary.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))


if __name__ == "__main__":
    main()
