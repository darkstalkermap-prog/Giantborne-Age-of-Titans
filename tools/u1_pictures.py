#!/usr/bin/env python3
"""U1: the skills' pictures and the titans' portraits, from the raw frames of tools/u1_picture_driver.gd.

The driver renders the game's own giant doing each move (and the titans from their own models) and saves raw
frames; this script picks a moment of each move, crops it to a square, grades it (a little contrast, a warm cast,
a soft vignette: dark, slightly warm, never cartoonish - docs/systems/U1.md §2 rule 8) and shrinks it:

    assets/ui/pictures/<shot>.png   SIZE x SIZE, RGB    (the abilities, the poses, the alternative angles)
    assets/ui/titans/<name>.png     PORTRAIT, RGBA      (a clear ground: the card draws its own)
    assets/ui/pictures/hotbar_atlas.png   every picture again at TILE px in one texture (the HUD's hotbar draws
                                    its slots' pictures from it: one texture, one batch), its index written as
                                    ui/skill_picture_atlas.gd (generated: SkillPictureAtlas.INDEX, shot -> tile)

    $HOME/.cache/giantborn/giant-venv/bin/python tools/u1_pictures.py <raw dir> [--titans]

Every shot of the driver gives four moments (0 mid wind-up, 1 late wind-up, 2 the strike, 3 just after);
MOMENTS names the one each picture uses (default DEFAULT_MOMENT), CROPS a crop other than the default and DERIVED
the pictures cut from another shot's moment.
"""
import os
import sys

from PIL import Image, ImageEnhance, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PICTURES = os.path.join(ROOT, "assets", "ui", "pictures")
TITANS = os.path.join(ROOT, "assets", "ui", "titans")
SIZE = 192
PORTRAIT = (320, 400)
TILE = 64
ATLAS_COLUMNS = 8
DEFAULT_MOMENT = 2
# The moment each picture shows, where the strike is not the best one.
MOMENTS = {
    "pose_stand": 0, "pose_block": 2, "pose_dodge": 1, "pose_light": 2,
    "heavy_footfall": 1, "boulder_hurl": 1, "crag_hurl": 1, "mountain_hurl": 1, "titan_surge": 3,
    "stone_skin": 3, "ancestral_mend": 3, "bulwark": 3, "stonewall_stance": 3, "primal_regrowth": 3,
    "bedrock_ward": 3, "wild_surge": 3, "pose_sprint": 0, "shoulder_charge": 1, "shoulder_charge_right": 1,
}
# (left, top, side) of the square crop in the 720 x 720 frame; default DEFAULT_CROP.
DEFAULT_CROP = (0, 0, 720)
CROPS = {"pose_sprint": (0, 40, 520)}
# Pictures cut from another shot's moment (a passive talent shown by a moment of a move that is not the move's own
# picture): picture -> (shot, moment).
DERIVED = {"bone_breaker": ("cleave_of_ages", 3)}


def grade(img):
    img = ImageEnhance.Contrast(img).enhance(1.12)
    img = ImageEnhance.Color(img).enhance(0.88)
    r, g, b = img.split()
    r = r.point(lambda v: min(255, int(v * 1.04 + 2)))
    b = b.point(lambda v: int(v * 0.95))
    img = Image.merge("RGB", (r, g, b))
    w, h = img.size
    mask = Image.new("L", (w, h), 0)
    inner = Image.new("L", (int(w * 0.8), int(h * 0.8)), 255)
    mask.paste(inner, (int(w * 0.1), int(h * 0.1)))
    mask = mask.filter(ImageFilter.GaussianBlur(w * 0.12))
    dark = ImageEnhance.Brightness(img).enhance(0.55)
    return Image.composite(img, dark, mask)


def picture(raw_dir, shot):
    source, m = DERIVED.get(shot, (shot, MOMENTS.get(shot, DEFAULT_MOMENT)))
    path = os.path.join(raw_dir, "%s_%d.png" % (source, m))
    if not os.path.exists(path):
        return None
    img = Image.open(path).convert("RGB")
    left, top, side = CROPS.get(shot, DEFAULT_CROP)
    scale = img.size[0] / 720.0
    img = img.crop((int(left * scale), int(top * scale), int((left + side) * scale), int((top + side) * scale)))
    img = grade(img.resize((SIZE * 2, SIZE * 2), Image.LANCZOS))
    return img.resize((SIZE, SIZE), Image.LANCZOS)


def portrait(path):
    img = Image.open(path).convert("RGBA")
    box = img.getbbox()
    if box is not None:   # his whole figure, a margin around it, kept to the portrait's aspect
        l, t, r, b = box
        h = (b - t) * 1.08
        w = h * PORTRAIT[0] / PORTRAIT[1]
        cx = (l + r) / 2.0
        cy = (t + b) / 2.0
        img = img.crop((int(cx - w / 2), int(cy - h / 2), int(cx + w / 2), int(cy + h / 2)))
    return img.resize(PORTRAIT, Image.LANCZOS)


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
    shots = sorted({f.rsplit("_", 1)[0] for f in os.listdir(raw) if f.endswith(".png") and not f.startswith("portrait_")}
                   | set(DERIVED))
    n = 0
    for shot in shots:
        img = picture(raw, shot)
        if img is None:
            print("U1_PICTURES missing: %s" % shot)
            continue
        img.save(os.path.join(PICTURES, shot + ".png"), optimize=True)
        n += 1
    atlas(sorted(f for f in os.listdir(PICTURES) if f.endswith(".png") and f != "hotbar_atlas.png"))
    print("U1_PICTURES pictures: %d" % n)
    return 0


def atlas(files):
    rows = (len(files) + ATLAS_COLUMNS - 1) // ATLAS_COLUMNS
    sheet = Image.new("RGB", (TILE * ATLAS_COLUMNS, TILE * rows), (0, 0, 0))
    index = {}
    for i, f in enumerate(files):
        img = Image.open(os.path.join(PICTURES, f)).convert("RGB").resize((TILE, TILE), Image.LANCZOS)
        sheet.paste(img, ((i % ATLAS_COLUMNS) * TILE, (i // ATLAS_COLUMNS) * TILE))
        index[f[:-4]] = i
    sheet.save(os.path.join(PICTURES, "hotbar_atlas.png"), optimize=True)
    lines = ["class_name SkillPictureAtlas", "extends RefCounted",
             "## Generated by tools/u1_pictures.py - do not edit: the tiles of assets/ui/pictures/hotbar_atlas.png.", "",
             "const TEXTURE := \"res://assets/ui/pictures/hotbar_atlas.png\"",
             "const TILE := %d" % TILE, "const COLUMNS := %d" % ATLAS_COLUMNS, "const INDEX := {"]
    for k in sorted(index):
        lines.append("\t\"%s\": %d," % (k, index[k]))
    lines.append("}")
    with open(os.path.join(ROOT, "ui", "skill_picture_atlas.gd"), "w") as fh:
        fh.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    sys.exit(main(sys.argv))
