#!/usr/bin/env python3
"""U1: the skills' pictures and the titans' portraits, from the raw frames of tools/u1_picture_driver.gd.

The driver renders the game's own giant doing each move with its effect, and saves for every shot the frame
(<shot>.png), its masks (white on black: <shot>_mask.png the giant, <shot>_fx.png the effects that count) and its
family (<shot>.json). This script, for every shot:

  * crops the frame to a square round the giant and his effect (a close-up keeps its whole frame);
  * CHECKS it: the giant must fill at least MIN_COVER of the picture (MIN_COVER_CLOSE for a close-up), his figure
    span at least MIN_SPAN of its side and, unless it is a close-up, sit wholly inside the frame the camera took;
    a shot that fails is refused - not written - and the script ends with an error, so an empty or cut-off picture
    can never ship;
  * grades it (a little contrast, a soft vignette: realistic, never cartoonish - docs/systems/U1.md §2 rule 8) and
    frames it with a thin border in its family's colour (FRAMES), so the tiles are told apart at a glance;
  * shrinks it into assets/ui/pictures/<shot>.png (SIZE px).

It also writes every picture again at TILE px into one texture, assets/ui/pictures/hotbar_atlas.png (the HUD's hotbar
draws its slots from it: one texture, one batch), and ui/skill_picture_atlas.gd (generated: SkillPictureAtlas -
INDEX, each picture's tile; FAMILY, its family; COVER, the share of it the giant fills and whether he sits inside
the frame - tests/integration/test_u1_cards.gd checks them).

    $HOME/.cache/giantborn/giant-venv/bin/python tools/u1_pictures.py <raw dir> [--titans]

With --titans it shrinks the titans' portraits (portrait_<name>.png, a clear ground) into assets/ui/titans/<name>.png.
"""
import json
import os
import re
import sys

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PICTURES = os.path.join(ROOT, "assets", "ui", "pictures")
TITANS = os.path.join(ROOT, "assets", "ui", "titans")
ATLAS_GD = os.path.join(ROOT, "ui", "skill_picture_atlas.gd")
SIZE = 192
PORTRAIT = (320, 400)
TILE = 64
ATLAS_COLUMNS = 8
# The checks: the giant's least share of the picture's area, the least share of its side his figure must span (a
# giant swinging his club is thin but tall or wide), and the margin (raw px) he must keep from the frame's edge.
MIN_COVER = 0.04
MIN_COVER_CLOSE = 0.2
MIN_SPAN = 0.45
EDGE_PX = 3
# The crop's margin round the giant and his effect, and its least side (a fraction of the raw frame).
MARGIN = 0.07
MIN_SIDE = 0.2
MAX_SIDE_OF_GIANT = 2.0
# Each family's frame colour (the driver's FAMILIES: the stage's tone).
FRAMES = {
    "attack": (196, 92, 60), "defence": (110, 158, 216), "heal": (112, 206, 112),
    "storm": (186, 164, 250), "movement": (232, 176, 76), "passive": (176, 172, 160),
}


def bbox(mask, channel):
    band = mask.split()[channel].point(lambda v: 255 if v > 127 else 0)
    return band.getbbox(), band


def crop_box(size, giant, fx, close):
    w, h = size
    if close or giant is None:
        side = min(w, h)
        return ((w - side) // 2, (h - side) // 2, (w + side) // 2, (h + side) // 2)
    gl, gt, gr, gb = l, t, r, b = giant
    if fx is not None:
        l, t, r, b = min(l, fx[0]), min(t, fx[1]), max(r, fx[2]), max(b, fx[3])
    side = max(r - l, b - t) * (1.0 + 2 * MARGIN)
    # (a wide effect never shrinks him to a speck: the crop is at most MAX_SIDE_OF_GIANT times his figure)
    side = min(side, max(gr - gl, gb - gt) * MAX_SIDE_OF_GIANT)
    side = min(max(side, MIN_SIDE * min(w, h)), min(w, h))
    x0 = (l + r) / 2.0 - side / 2.0
    y0 = (t + b) / 2.0 - side / 2.0
    x0 = min(max(x0, gr + MARGIN * side - side), gl - MARGIN * side)   # (his whole figure inside the crop)
    y0 = min(max(y0, gb + MARGIN * side - side), gt - MARGIN * side)
    x0 = min(max(x0, 0), w - side)
    y0 = min(max(y0, 0), h - side)
    return (int(x0), int(y0), int(x0 + side), int(y0 + side))


def check(size, giant, band, box, close):
    """(what is wrong with the picture - [] when it may ship -, the giant's share of the crop, the share of its side
    his figure spans)."""
    if giant is None:
        return ["the giant is not in the frame"], 0.0, 0.0
    crop = band.crop(box)
    area = float(crop.size[0] * crop.size[1])
    share = crop.histogram()[255] / area if area else 0.0
    inner = crop.getbbox()
    span = max(inner[2] - inner[0], inner[3] - inner[1]) / float(max(crop.size)) if inner else 0.0
    least = MIN_COVER_CLOSE if close else MIN_COVER
    bad = []
    if share < least:
        bad.append("the giant fills %.1f%% of it (at least %.0f%%)" % (share * 100, least * 100))
    if span < MIN_SPAN:
        bad.append("his figure spans %.0f%% of it (at least %.0f%%)" % (span * 100, MIN_SPAN * 100))
    if not close:
        w, h = size
        l, t, r, b = giant
        if l < EDGE_PX or t < EDGE_PX or r > w - EDGE_PX or b > h - EDGE_PX:
            bad.append("the giant runs out of the frame (%s in %dx%d)" % (giant, w, h))
    return bad, share, span


def grade(img):
    img = ImageEnhance.Contrast(img).enhance(1.1)
    img = ImageEnhance.Color(img).enhance(0.95)
    w, h = img.size
    mask = Image.new("L", (w, h), 0)
    mask.paste(Image.new("L", (int(w * 0.84), int(h * 0.84)), 255), (int(w * 0.08), int(h * 0.08)))
    mask = mask.filter(ImageFilter.GaussianBlur(w * 0.1))
    return Image.composite(img, ImageEnhance.Brightness(img).enhance(0.6), mask)


def frame(img, family):
    """A thin border in the family's colour, a dark line outside it and a dim one inside."""
    c = FRAMES.get(family, FRAMES["passive"])
    d = ImageDraw.Draw(img)
    w, h = img.size
    d.rectangle((0, 0, w - 1, h - 1), outline=(18, 16, 14), width=2)
    d.rectangle((2, 2, w - 3, h - 3), outline=c, width=3)
    d.rectangle((5, 5, w - 6, h - 6), outline=tuple(int(v * 0.45) for v in c), width=1)
    return img


def picture(raw, shot):
    """(the picture or None, its family, (share, span, inside) or the problems)."""
    info = json.load(open(os.path.join(raw, shot + ".json")))
    family = info.get("family", "passive")
    close = bool(info.get("close", False))
    img = Image.open(os.path.join(raw, shot + ".png")).convert("RGB")
    giant, band = bbox(Image.open(os.path.join(raw, shot + "_mask.png")).convert("RGB"), 0)
    fx_path = os.path.join(raw, shot + "_fx.png")
    fx = bbox(Image.open(fx_path).convert("RGB"), 0)[0] if os.path.exists(fx_path) else None
    box = crop_box(img.size, giant, fx, close)
    bad, share, span = check(img.size, giant, band, box, close)
    if bad:
        return None, family, bad
    out = grade(img.crop(box).resize((SIZE * 2, SIZE * 2), Image.LANCZOS)).resize((SIZE, SIZE), Image.LANCZOS)
    return frame(out, family), family, (round(share, 3), round(span, 3), True)


def portrait(path):
    img = Image.open(path).convert("RGBA")
    box = img.getbbox()
    if box is not None:   # his whole figure, a margin round it, kept to the portrait's aspect
        l, t, r, b = box
        h = (b - t) * 1.08
        w = h * PORTRAIT[0] / PORTRAIT[1]
        cx = (l + r) / 2.0
        cy = (t + b) / 2.0
        img = img.crop((int(cx - w / 2), int(cy - h / 2), int(cx + w / 2), int(cy + h / 2)))
    return img.resize(PORTRAIT, Image.LANCZOS)


def previous_index():
    """The families and checks of the last index (the pictures a partial run keeps)."""
    family, cover = {}, {}
    if os.path.exists(ATLAS_GD):
        text = open(ATLAS_GD).read()
        for m in re.finditer(r'^\t"([^"]+)": "([^"]*)",$', text, re.M):
            family[m.group(1)] = m.group(2)
        for m in re.finditer(r'^\t"([^"]+)": \[([0-9.]+), ([0-9.]+), (true|false)\],$', text, re.M):
            cover[m.group(1)] = (float(m.group(2)), float(m.group(3)), m.group(4) == "true")
    return family, cover


def atlas(shots, families, covers):
    rows = (len(shots) + ATLAS_COLUMNS - 1) // ATLAS_COLUMNS
    sheet = Image.new("RGB", (TILE * ATLAS_COLUMNS, TILE * rows), (0, 0, 0))
    for i, shot in enumerate(shots):
        img = Image.open(os.path.join(PICTURES, shot + ".png")).convert("RGB").resize((TILE, TILE), Image.LANCZOS)
        sheet.paste(img, ((i % ATLAS_COLUMNS) * TILE, (i // ATLAS_COLUMNS) * TILE))
    sheet.save(os.path.join(PICTURES, "hotbar_atlas.png"), optimize=True)
    lines = ["class_name SkillPictureAtlas", "extends RefCounted",
             "## Generated by tools/u1_pictures.py - do not edit: the tiles of assets/ui/pictures/hotbar_atlas.png (INDEX),",
             "## each picture's family (FAMILY) and its check (COVER: [the share of the picture the giant fills, the share of",
             "## its side his figure spans, whether he sits wholly inside the frame the camera took - a close-up counts as",
             "## inside]).", "",
             "const TEXTURE := \"res://assets/ui/pictures/hotbar_atlas.png\"",
             "const TILE := %d" % TILE, "const COLUMNS := %d" % ATLAS_COLUMNS,
             "const MIN_COVER := %s" % MIN_COVER, "const MIN_COVER_CLOSE := %s" % MIN_COVER_CLOSE,
             "const MIN_SPAN := %s" % MIN_SPAN, "const INDEX := {"]
    lines += ["\t\"%s\": %d," % (shot, i) for i, shot in enumerate(shots)]
    lines += ["}", "const FAMILY := {"]
    lines += ["\t\"%s\": \"%s\"," % (shot, families.get(shot, "")) for shot in shots]
    lines += ["}", "const COVER := {"]
    for shot in shots:
        share, span, inside = covers.get(shot, (0.0, 0.0, False))
        lines.append("\t\"%s\": [%s, %s, %s]," % (shot, share, span, "true" if inside else "false"))
    lines.append("}")
    with open(ATLAS_GD, "w") as fh:
        fh.write("\n".join(lines) + "\n")


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    raw = argv[1]
    if "--titans" in argv:
        os.makedirs(TITANS, exist_ok=True)
        n = 0
        for f in sorted(os.listdir(raw)):
            if f.startswith("portrait_") and f.endswith(".png"):
                portrait(os.path.join(raw, f)).save(os.path.join(TITANS, f[len("portrait_"):]), optimize=True)
                n += 1
        print("U1_PICTURES titans: %d" % n)
        return 0
    os.makedirs(PICTURES, exist_ok=True)
    shots = sorted(f[:-5] for f in os.listdir(raw) if f.endswith(".json"))
    families, covers = previous_index()
    refused = 0
    for shot in shots:
        img, family, result = picture(raw, shot)
        if img is None:
            refused += 1
            print("U1_PICTURES REFUSED %s: %s" % (shot, "; ".join(result)))
            continue
        img.save(os.path.join(PICTURES, shot + ".png"), optimize=True)
        families[shot] = family
        covers[shot] = result
    # (the atlas holds this run's pictures and the last index's - a partial run keeps the rest; a file no index names
    # is left out)
    kept = sorted(s for s in set(families) if os.path.exists(os.path.join(PICTURES, s + ".png")))
    atlas(kept, families, covers)
    print("U1_PICTURES pictures: %d made, %d refused, %d in all" % (len(shots) - refused, refused, len(kept)))
    return 1 if refused else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
