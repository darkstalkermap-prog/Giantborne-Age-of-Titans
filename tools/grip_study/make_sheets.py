#!/usr/bin/env python3
"""The grip study's before/after sheets: the frames grip_study.tscn drew on two runs (before a change and after it),
one sheet a subject, a row an action, the before frames above the after frames; each cell is the whole-body view
over the close view of the hands (compositing only: the frames are not retouched).

    python3 tools/grip_study/make_sheets.py <before dir> <after dir> <out dir> [--jpeg]

Needs Pillow. Writes <out dir>/grip_<subject>.png (.jpg with --jpeg). A missing frame is drawn as a grey cell.
"""
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

CELL_W = 200
LABEL_W = 150
GAP = 4
TITLE_H = 50
BG = (28, 28, 30)
FG = (236, 234, 228)
SUB = (170, 168, 160)
BEFORE_C = (200, 120, 110)
AFTER_C = (120, 200, 130)
ROWS = ["idle", "walk", "light_1", "light_2", "light_3", "heavy", "block"]
NAME = re.compile(r"^(?P<subject>.+?)__(?P<row>[a-z_0-9]+?)__(?P<i>\d+)__(?P<cam>wide|hands)\.png$")


def font(size, bold=True):
    for name in (("DejaVuSans-Bold.ttf",) if bold else ()) + ("DejaVuSans.ttf",):
        p = Path("/usr/share/fonts/truetype/dejavu") / name
        if p.exists():
            return ImageFont.truetype(str(p), size)
    return ImageFont.load_default()


def index(folder):
    out = {}
    for p in Path(folder).glob("*.png"):
        m = NAME.match(p.name)
        if m:
            out.setdefault(m["subject"], {}).setdefault(m["row"], {}).setdefault(int(m["i"]), {})[m["cam"]] = p
    return out


def cell(cams):
    parts = []
    for cam in ("wide", "hands"):
        p = cams.get(cam) if cams else None
        if p is None:
            parts.append(Image.new("RGB", (CELL_W, CELL_W if cam == "wide" else CELL_W * 3 // 4), (60, 60, 62)))
            continue
        img = Image.open(p).convert("RGB")
        parts.append(img.resize((CELL_W, round(img.height * CELL_W / img.width)), Image.LANCZOS))
    out = Image.new("RGB", (CELL_W, sum(i.height for i in parts)), BG)
    y = 0
    for i in parts:
        out.paste(i, (0, y))
        y += i.height
    return out


def sheet(subject, before, after):
    rows = [r for r in ROWS if r in before or r in after]
    rows += sorted((set(before) | set(after)) - set(ROWS))   # (an enemy's rows: its idle, then its own actions)
    cols = max(max((len(before.get(r, {})) for r in rows), default=0), max((len(after.get(r, {})) for r in rows), default=0))
    cell_h = cell({}).height
    width = LABEL_W + cols * (CELL_W + GAP) + GAP
    height = TITLE_H + len(rows) * (2 * (cell_h + GAP) + 3 * GAP) + GAP
    out = Image.new("RGB", (width, height), BG)
    d = ImageDraw.Draw(out)
    d.text((GAP * 2, 12), f"Grip study: {subject}  (each cell: whole body above, the hands below; frames on the action's clock)",
           fill=FG, font=font(22))
    y = TITLE_H
    for r in rows:
        for label, run, colour in (("BEFORE", before, BEFORE_C), ("AFTER", after, AFTER_C)):
            d.text((GAP * 2, y + 8), r, fill=FG, font=font(20))
            d.text((GAP * 2, y + 36), label, fill=colour, font=font(18))
            frames = run.get(r, {})
            for i in range(cols):
                out.paste(cell(frames.get(i)), (LABEL_W + i * (CELL_W + GAP), y))
            y += cell_h + GAP
        y += 3 * GAP
        d.line([(0, y - 2 * GAP), (width, y - 2 * GAP)], fill=SUB, width=1)
    return out


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 3:
        print(__doc__)
        return 2
    before, after, dst = index(args[0]), index(args[1]), Path(args[2])
    dst.mkdir(parents=True, exist_ok=True)
    ext = ".jpg" if "--jpeg" in sys.argv else ".png"
    for subject in sorted(set(before) | set(after)):
        img = sheet(subject, before.get(subject, {}), after.get(subject, {}))
        path = dst / f"grip_{subject}{ext}"
        if ext == ".jpg":
            img.save(path, quality=88)
        else:
            img.save(path, optimize=True)
        print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
