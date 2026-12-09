#!/usr/bin/env python3
"""WORLD1: the world's natural look - CC0 Poly Haven scans packed into the game's nature maps, assets/world/nature/.

Outputs (assets/world/nature/, all derived; see assets/world/PROVENANCE.md):
  ground_albedo.webp  1024 x 1024*N RGBA, a vertical strip of the ground layers (GROUND_LAYERS order), imported as one
                      Texture2DArray: RGB the scan's colour (sRGB), A its height (the displacement stretched to 0..1),
                      which the ground shader blends the layers by (pebbles poke through the grass, not a cross-fade)
  ground_normal.webp  the same strip: RGB the scans' tangent normals (OpenGL, Y up) as colours
  bark_albedo.webp, bark_normal.webp    pine bark (the trees' trunks)
  stone_albedo.webp, stone_normal.webp   lichen-flecked rock (standing stones, shrines, boulders, cairns)
  foliage.webp        2048 x 2048 RGBA atlas of alpha cards composed here from the scans' sprites (FOLIAGE regions):
                      fir branches, pine tufts, leaf clusters, fern fronds, grass clumps and tufts, flower tufts
  foliage_atlas.json  the atlas regions in UV (read by tools/builders/nature.gd when it builds the meshes)
  sky_day.jpg, sky_dusk.jpg   2048 x 1024 equirectangular skies: the HDRI scaled by 1 / its energy (sky.json), clipped
                      and stored as sRGB; the game draws them at that energy (PanoramaSkyMaterial.energy_multiplier)
  sky.json            the two skies' energies and the azimuth (degrees, from the image's left edge) of each sun

Usage (python3 with numpy and Pillow):
  python3 -I tools/world/build_nature.py --fetch=DIR   download every source map from Poly Haven into DIR/<asset>/ (each
                                                      asset its own folder), check their sha256 against NATURE_SOURCES.json
                                                      (recording them on a first fetch), then build
  python3 -I tools/world/build_nature.py --from=DIR    build assets/world/nature/ from the downloads in DIR
  python3 -I tools/world/build_nature.py --audit=DIR   build into memory and compare with the committed files' hashes
                                                      (NATURE AUDIT OK or the differences)
The downloads are data: nothing in them is run. The game ships only the outputs.
"""
from __future__ import annotations

import hashlib
import io
import json
import math
import os
import re
import sys
import urllib.request

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "world", "nature")
SOURCES = os.path.join(HERE, "NATURE_SOURCES.json")
API = "https://api.polyhaven.com/files/"
DL_HOST = "https://dl.polyhaven.org/"
UA = {"User-Agent": "Mozilla/5.0 (asset-fetch)"}

# The ground layers, in the array's order (nature_ground.gdshader's LAYER_* constants): asset, map keys.
GROUND_LAYERS = [
    ("grass", "forrest_ground_01"),
    ("forest", "forest_leaves_04"),
    ("dirt", "forest_ground_04"),
    ("path", "rocky_trail"),
    ("rock", "rock_face_03"),
    ("paving", "rock_tile_floor"),
]
# Every source map: name -> (asset, file-list key, resolution).
INPUTS = {}
for _layer, _asset in GROUND_LAYERS:
    INPUTS[_asset + "/diff"] = (_asset, "Diffuse", "1k")
    INPUTS[_asset + "/nor"] = (_asset, "nor_gl", "1k")
    INPUTS[_asset + "/disp"] = (_asset, "Displacement", "1k")
INPUTS.update({
    "pine_bark/diff": ("pine_bark", "Diffuse", "1k"),
    "pine_bark/nor": ("pine_bark", "nor_gl", "1k"),
    "mossy_rock/diff": ("mossy_rock", "Diffuse", "1k"),
    "mossy_rock/nor": ("mossy_rock", "nor_gl", "1k"),
    "fir_tree_01/twig_diff": ("fir_tree_01", "twig_diff", "1k"),
    "fir_tree_01/twig_alpha": ("fir_tree_01", "twig_alpha", "1k"),
    "pine_tree_01/twig_diff": ("pine_tree_01", "twig_diff", "1k"),
    "pine_tree_01/twig_alpha": ("pine_tree_01", "twig_alpha", "1k"),
    "island_tree_02/leaves_diff": ("island_tree_02", "leaves_diff", "1k"),
    "island_tree_02/leaves_alpha": ("island_tree_02", "leaves_alpha", "1k"),
    "fern_02/diff": ("fern_02", "Diffuse", "1k"),
    "fern_02/alpha": ("fern_02", "Alpha", "1k"),
    "grass_medium_01/diff": ("grass_medium_01", "Diffuse", "1k"),
    "grass_medium_01/alpha": ("grass_medium_01", "Alpha", "1k"),
    "grass_bermuda_01/diff": ("grass_bermuda_01", "Diffuse", "1k"),
    "grass_bermuda_01/alpha": ("grass_bermuda_01", "Alpha", "1k"),
    "dandelion_01/diff": ("dandelion_01", "Diffuse", "1k"),
    "dandelion_01/alpha": ("dandelion_01", "Alpha", "1k"),
    "kloofendal_48d_partly_cloudy_puresky/hdr": ("kloofendal_48d_partly_cloudy_puresky", "hdri", "2k"),
    "kloppenheim_06_puresky/hdr": ("kloppenheim_06_puresky", "hdri", "2k"),
})
SKIES = {"day": "kloofendal_48d_partly_cloudy_puresky", "dusk": "kloppenheim_06_puresky"}
ATLAS = 2048


def sha256(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()


def _url(files: dict, key: str, res: str) -> str:
    if key == "hdri":
        return files["hdri"][res]["hdr"]["url"]
    entry = files[key][res]
    return (entry.get("png") or entry.get("jpg"))["url"]


def _path(dl_root: str, name: str) -> str:
    asset, key, res = INPUTS[name]
    ext = "hdr" if key == "hdri" else None
    d = os.path.join(dl_root, asset)
    if ext is None:
        for e in ("png", "jpg"):
            p = os.path.join(d, "%s_%s.%s" % (key, res, e))
            if os.path.exists(p):
                return p
        return os.path.join(d, "%s_%s" % (key, res))
    return os.path.join(d, "%s_%s.%s" % (key, res, ext))


def load_sources() -> dict:
    if os.path.exists(SOURCES):
        with open(SOURCES, encoding="utf-8") as fh:
            return json.load(fh)
    return {"host": "https://polyhaven.com", "licence": "CC0 1.0 (Poly Haven, polyhaven.com/license)", "downloads": {},
            "outputs": {}}


def save_sources(src: dict) -> None:
    with open(SOURCES, "w", encoding="utf-8") as fh:
        json.dump(src, fh, indent=1, sort_keys=True)
        fh.write("\n")


def fetch(dl_root: str, src: dict) -> None:
    lists = {}
    for name in sorted(INPUTS):
        asset, key, res = INPUTS[name]
        p = _path(dl_root, name)
        if not os.path.exists(p) or p.endswith("_" + res):
            if asset not in lists:
                with urllib.request.urlopen(urllib.request.Request(API + asset, headers=UA)) as r:
                    lists[asset] = json.load(r)
            url = _url(lists[asset], key, res)
            if not url.startswith(DL_HOST):
                raise SystemExit("build_nature: unexpected host for %s: %s" % (name, url))
            ext = url.rsplit(".", 1)[1]
            os.makedirs(os.path.join(dl_root, asset), exist_ok=True)
            p = os.path.join(dl_root, asset, "%s_%s.%s" % (key, res, ext))
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA)) as r:
                data = r.read()
            with open(p, "wb") as fh:
                fh.write(data)
            src["downloads"].setdefault(name, {})["url"] = url
        got = sha256(open(p, "rb").read())
        rec = src["downloads"].setdefault(name, {})
        if rec.get("sha256") and rec["sha256"] != got:
            raise SystemExit("build_nature: %s has sha256 %s, NATURE_SOURCES.json %s" % (name, got, rec["sha256"]))
        rec["sha256"] = got
        rec["file"] = os.path.basename(p)


def check(dl_root: str, src: dict) -> None:
    for name in sorted(INPUTS):
        p = _path(dl_root, name)
        if not os.path.exists(p):
            raise SystemExit("build_nature: %s is missing (fetch it with --fetch=DIR)" % p)
        want = src["downloads"].get(name, {}).get("sha256")
        got = sha256(open(p, "rb").read())
        if want and want != got:
            raise SystemExit("build_nature: %s has sha256 %s, NATURE_SOURCES.json %s" % (p, got, want))


# --------------------------------------------------------------------------- images

def _img(dl_root: str, name: str, mode: str = "RGB") -> Image.Image:
    im = Image.open(_path(dl_root, name))
    im.load()
    return im.convert(mode)


def _rgba(dl_root: str, diff: str, alpha: str) -> Image.Image:
    c = _img(dl_root, diff, "RGB")
    a = _img(dl_root, alpha, "L").resize(c.size, Image.BICUBIC)
    out = c.convert("RGBA")
    out.putalpha(a)
    # the scans' atlases carry stray pale strips of other cards (stretched texels): no plant is near-white and grey
    arr = np.asarray(out).copy()
    rgb = arr[..., :3].astype(np.int32)
    pale = (rgb.min(axis=2) > 175) & ((rgb.max(axis=2) - rgb.min(axis=2)) < 70)
    arr[..., 3] = np.where(pale, 0, arr[..., 3])
    return Image.fromarray(arr, "RGBA")


def _png(im: Image.Image) -> bytes:
    b = io.BytesIO()
    im.save(b, "PNG", optimize=True)
    return b.getvalue()


def _webp(im: Image.Image, q: int = 92, exact: bool = False) -> bytes:
    """Lossy WebP (its alpha lossless): the game imports every map VRAM-compressed, so the source need not be
    lossless, and the repository stays small."""
    b = io.BytesIO()
    im.save(b, "WEBP", quality=q, method=6, alpha_quality=100, exact=exact)
    return b.getvalue()


def _jpg(im: Image.Image, q: int = 90) -> bytes:
    b = io.BytesIO()
    im.save(b, "JPEG", quality=q, optimize=True, subsampling=0)
    return b.getvalue()


def ground(dl_root: str) -> dict:
    albedo = []
    normal = []
    for layer, asset in GROUND_LAYERS:
        c = np.asarray(_img(dl_root, asset + "/diff").resize((1024, 1024), Image.LANCZOS), dtype=np.float32)
        d = _height(dl_root, asset + "/disp")
        lo, hi = np.percentile(d, 1.0), np.percentile(d, 99.0)
        h = np.clip((d - lo) / max(hi - lo, 1.0), 0.0, 1.0) * 255.0
        albedo.append(np.dstack([c, h]))
        n = np.asarray(_img(dl_root, asset + "/nor").resize((1024, 1024), Image.LANCZOS), dtype=np.float32)
        normal.append(n)
    a = Image.fromarray(np.clip(np.vstack(albedo) + 0.5, 0, 255).astype(np.uint8), "RGBA")
    n = Image.fromarray(np.clip(np.vstack(normal) + 0.5, 0, 255).astype(np.uint8), "RGB")
    # (exact: the colour under a low height is kept - the alpha is a height here, not a coverage)
    return {"ground_albedo.webp": _webp(a, 92, True), "ground_normal.webp": _webp(n, 95)}


def _height(dl_root: str, name: str) -> np.ndarray:
    """A displacement map as float 0..255 at 1024 x 1024 (16-bit scans read at their full range: a plain conversion
    to 8 bits clips them flat)."""
    im = Image.open(_path(dl_root, name))
    im.load()
    if im.mode in ("I;16", "I;16B", "I", "F"):
        arr = np.asarray(im, dtype=np.float32)
        arr = arr * (255.0 / max(float(arr.max()), 1.0)) if arr.max() > 255.0 else arr
        im = Image.fromarray(arr.astype(np.float32), "F")
    else:
        im = im.convert("L")
    return np.asarray(im.resize((1024, 1024), Image.BILINEAR), dtype=np.float32)


def pair(dl_root: str, asset: str, out: str) -> dict:
    c = _img(dl_root, asset + "/diff").resize((1024, 1024), Image.LANCZOS)
    n = _img(dl_root, asset + "/nor").resize((1024, 1024), Image.LANCZOS)
    return {out + "_albedo.webp": _webp(c), out + "_normal.webp": _webp(n, 95)}


# --------------------------------------------------------------------------- the foliage atlas

class Sprite:
    """A sprite cut from a source atlas: its crop box and the base and tip of its stem (source pixels)."""

    def __init__(self, im: Image.Image, box, base, tip):
        self.im = im.crop(box)
        self.base = (base[0] - box[0], base[1] - box[1])
        self.tip = (tip[0] - box[0], tip[1] - box[1])
        self.length = math.hypot(self.tip[0] - self.base[0], self.tip[1] - self.base[1])
        self.angle = math.atan2(self.tip[1] - self.base[1], self.tip[0] - self.base[0])


def place(canvas: Image.Image, sp: Sprite, at, angle_deg: float, length: float, tint=(1.0, 1.0, 1.0)) -> None:
    """Draws `sp` onto `canvas` with its base at `at`, its stem pointing at angle_deg (image space: 0 = +x, 90 = +y
    down) and `length` px long."""
    k = length / sp.length
    phi = math.radians(angle_deg) - sp.angle
    cs, sn = math.cos(phi), math.sin(phi)
    # src = base + (1 / k) * R(-phi) * (dst - at)
    a = cs / k
    b = sn / k
    d = -sn / k
    e = cs / k
    c = sp.base[0] - a * at[0] - b * at[1]
    f = sp.base[1] - d * at[0] - e * at[1]
    layer = sp.im.transform(canvas.size, Image.AFFINE, (a, b, c, d, e, f), resample=Image.BICUBIC)
    if tint != (1.0, 1.0, 1.0):
        arr = np.asarray(layer, dtype=np.float32)
        arr[..., :3] *= np.array(tint, dtype=np.float32)
        layer = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    canvas.alpha_composite(layer)


def _bg(size, rgb) -> Image.Image:
    return Image.new("RGBA", size, tuple(rgb) + (0,))


def _rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


def fir_branch(fir: Image.Image, seed: int, dense: float) -> Image.Image:
    """A fir branch card, 1024 x 512: the stem along y = 256 from the trunk (x = 0) to the tip (x ~ 1000), side sprigs
    swept forward on both sides, a sprig at the tip; bare near the trunk."""
    sprigs = [Sprite(fir, (310, 405, 665, 800), (495, 795), (515, 415)),
              Sprite(fir, (645, 455, 985, 855), (806, 850), (845, 470)),
              Sprite(fir, (665, 35, 965, 385), (828, 378), (850, 45)),
              Sprite(fir, (185, 40, 445, 325), (313, 318), (293, 50)),
              Sprite(fir, (500, 260, 650, 415), (553, 408), (640, 295))]
    r = _rng(seed)
    cv = _bg((1024, 512), (52, 64, 38))
    # the stem: a tapered brown line
    stem = Image.new("RGBA", (1024, 512), (0, 0, 0, 0))
    arr = np.zeros((512, 1024, 4), np.uint8)
    for x in range(10, 1000):
        w = 6.0 - 4.5 * x / 1000.0
        y0 = 256 - w / 2
        for y in range(int(y0), int(y0 + w) + 1):
            arr[y, x] = (78, 58, 40, 255)
    stem = Image.fromarray(arr, "RGBA")
    cv.alpha_composite(stem)
    n = int(round(11 * dense))
    for i in range(n):
        t = 0.16 + 0.8 * i / max(1, n - 1)
        x = 10 + t * 960
        for side in (-1, 1):
            ang = side * (38 + r.uniform(-9, 9))
            length = (190 + 150 * math.sin(math.pi * min(1.0, t * 1.25))) * r.uniform(0.85, 1.1)
            sp = sprigs[int(r.integers(0, len(sprigs)))]
            tone = r.uniform(0.82, 1.08)
            place(cv, sp, (x + r.uniform(-8, 8), 256 + side * 2), ang, length, (tone, tone * r.uniform(0.97, 1.04), tone))
    place(cv, sprigs[0], (930, 256), r.uniform(-4, 4), 300, (1.05, 1.05, 1.0))
    return cv


def pine_tuft(pine: Image.Image, seed: int) -> Image.Image:
    """A pine needle tuft card, 512 x 512: twigs fanned up and out from the bottom middle (a Scots pine's clump)."""
    twigs = [Sprite(pine, (72, 40, 235, 452), (138, 450), (128, 62)),
             Sprite(pine, (665, 340, 965, 530), (680, 470), (950, 392))]
    r = _rng(seed)
    cv = _bg((512, 512), (56, 66, 40))
    for k in range(9):
        ang = -90 + (k - 4) * 15 + r.uniform(-6, 6)
        length = r.uniform(300, 440) * (1.0 - abs(k - 4) * 0.06)
        tone = r.uniform(0.85, 1.08)
        place(cv, twigs[k % 2], (256 + r.uniform(-20, 20), 500), ang, length, (tone, tone, tone * 0.95))
    return cv


def leaf_cluster(leaf: Image.Image, seed: int, hue) -> Image.Image:
    """A leafy twig cluster card, 512 x 512: some thirty leaves on short stalks round a twig, varied in size and tone,
    with gaps between them."""
    leaves = [Sprite(leaf, (10, 15, 155, 410), (95, 405), (90, 22)),
              Sprite(leaf, (165, 15, 350, 400), (280, 398), (285, 24)),
              Sprite(leaf, (365, 25, 500, 372), (425, 366), (410, 36)),
              Sprite(leaf, (525, 45, 670, 372), (610, 368), (600, 52)),
              Sprite(leaf, (705, 15, 840, 422), (770, 420), (730, 26)),
              Sprite(leaf, (10, 640, 190, 1000), (90, 995), (90, 650)),
              Sprite(leaf, (215, 585, 370, 1020), (320, 1018), (290, 594)),
              Sprite(leaf, (425, 610, 580, 1020), (505, 1015), (515, 620))]
    r = _rng(seed)
    cv = _bg((512, 512), (60, 76, 42))
    # twigs: a few thin brown lines from the bottom middle
    arr = np.zeros((512, 512, 4), np.uint8)
    for k in range(5):
        ang = math.radians(-90 + (k - 2) * 24)
        for s in np.linspace(60, 200, 300):
            x = int(256 + math.cos(ang) * s)
            y = int(470 + math.sin(ang) * s)
            if 0 <= x < 512 and 0 <= y < 512:
                arr[y:y + 2, x:x + 2] = (88, 72, 52, 255)
    cv.alpha_composite(Image.fromarray(arr, "RGBA"))
    pts = []
    for i in range(34):
        a = r.uniform(0, 2 * math.pi)
        rad = math.sqrt(r.uniform(0.02, 1.0)) * 190
        pts.append((256 + math.cos(a) * rad, 250 + math.sin(a) * rad * 0.9))
    pts.sort(key=lambda p: p[1])
    for (x, y) in pts:
        sp = leaves[int(r.integers(0, len(leaves)))]
        out = math.degrees(math.atan2(y - 300, x - 256))
        ang = out + r.uniform(-50, 50)
        tone = r.uniform(0.72, 1.06)
        place(cv, sp, (x, y), ang, r.uniform(85, 125), (tone * hue[0], tone * hue[1], tone * hue[2]))
    return cv


def fit(sp_im: Image.Image, size, pad=4) -> Image.Image:
    """`sp_im` scaled to fit `size` (aspect kept), its bottom on the bottom edge, centred."""
    w, h = sp_im.size
    k = min((size[0] - 2 * pad) / w, (size[1] - pad) / h)
    im = sp_im.resize((max(1, int(w * k)), max(1, int(h * k))), Image.LANCZOS)
    cv = _bg(size, (70, 80, 45))
    cv.alpha_composite(im, ((size[0] - im.size[0]) // 2, size[1] - im.size[1]))
    return cv


def flower_tuft(berm: Image.Image, dand: Image.Image, seed: int, white: bool) -> Image.Image:
    """A tuft of grass with three or four flower heads on thin stalks, 512 x 256."""
    r = _rng(seed)
    cv = _bg((512, 256), (70, 80, 45))
    tufts = [Sprite(berm, (50, 420, 195, 560), (110, 552), (100, 430)),
             Sprite(berm, (280, 405, 475, 555), (372, 548), (360, 415)),
             Sprite(berm, (545, 360, 730, 562), (665, 556), (660, 372))]
    for k in range(3):
        place(cv, tufts[k], (130 + k * 125 + r.uniform(-10, 10), 254), -90 + r.uniform(-8, 8), r.uniform(120, 160))
    head = dand.crop((588, 18, 802, 258))
    if white:
        a = np.asarray(head, dtype=np.float32)
        lum = a[..., :3].mean(axis=2, keepdims=True)
        rgb = np.clip(lum * 0.35 + np.array([170, 168, 158], np.float32) * (0.75 + lum / 255.0 * 0.35), 0, 255)
        # a yellow eye in the middle
        hh, ww = a.shape[:2]
        yy, xx = np.mgrid[0:hh, 0:ww]
        eye = (((xx - ww * 0.5) ** 2 + (yy - hh * 0.5) ** 2) < (ww * 0.16) ** 2)[..., None]
        rgb = np.where(eye, np.array([225, 180, 40], np.float32), rgb)
        a[..., :3] = rgb
        head = Image.fromarray(a.astype(np.uint8), "RGBA")
    stalk = np.zeros((256, 512, 4), np.uint8)
    n = 4
    for k in range(n):
        x0 = 110 + k * 95 + r.uniform(-15, 15)
        top = r.uniform(40, 90)
        for y in range(int(top), 250):
            x = int(x0 + (250 - y) * 0.05 * (k - 1.5))
            stalk[y, x:x + 3] = (80, 105, 50, 255)
        sz = int(r.uniform(44, 60))
        hd = head.resize((sz, int(sz * head.size[1] / head.size[0])), Image.LANCZOS)
        cv.alpha_composite(Image.fromarray(stalk, "RGBA"))
        stalk[:] = 0
        cx = int(x0 + (250 - top) * 0.05 * (k - 1.5))
        cv.alpha_composite(hd, (cx - hd.size[0] // 2 + 1, int(top) - hd.size[1] // 2))
    return cv


# UV regions (x, y, w, h in atlas pixels) of the atlas.
FOLIAGE = {
    "fir_a": (0, 0, 1024, 512),
    "fir_b": (1024, 0, 1024, 512),
    "pine_tuft": (0, 512, 512, 512),
    "leaves_a": (512, 512, 512, 512),
    "leaves_b": (1024, 512, 512, 512),
    "fern_a": (1536, 512, 256, 512),
    "fern_b": (1792, 512, 256, 512),
    "grass_a": (0, 1024, 512, 256),
    "grass_b": (512, 1024, 512, 256),
    "grass_c": (1024, 1024, 512, 256),
    "grass_d": (1536, 1024, 512, 256),
    "tuft_a": (0, 1280, 256, 256),
    "tuft_b": (256, 1280, 256, 256),
    "tuft_c": (512, 1280, 256, 256),
    "tuft_d": (768, 1280, 256, 256),
    "flowers_yellow": (1024, 1280, 512, 256),
    "flowers_white": (1536, 1280, 512, 256),
    "pine_tuft_b": (0, 1536, 512, 512),
    "leaves_c": (512, 1536, 512, 512),
}


def foliage(dl_root: str) -> dict:
    fir = _rgba(dl_root, "fir_tree_01/twig_diff", "fir_tree_01/twig_alpha")
    pine = _rgba(dl_root, "pine_tree_01/twig_diff", "pine_tree_01/twig_alpha")
    leaf = _rgba(dl_root, "island_tree_02/leaves_diff", "island_tree_02/leaves_alpha")
    fern = _rgba(dl_root, "fern_02/diff", "fern_02/alpha")
    grass = _rgba(dl_root, "grass_medium_01/diff", "grass_medium_01/alpha")
    berm = _rgba(dl_root, "grass_bermuda_01/diff", "grass_bermuda_01/alpha")
    dand = _rgba(dl_root, "dandelion_01/diff", "dandelion_01/alpha")
    atlas = _bg((ATLAS, ATLAS), (60, 72, 40))
    parts = {
        "fir_a": fir_branch(fir, 11, 1.0),
        "fir_b": fir_branch(fir, 23, 1.25),
        "pine_tuft": pine_tuft(pine, 5),
        "pine_tuft_b": pine_tuft(pine, 17),
        "leaves_a": leaf_cluster(leaf, 3, (1.0, 1.0, 1.0)),
        "leaves_b": leaf_cluster(leaf, 9, (0.92, 1.0, 0.86)),
        "leaves_c": leaf_cluster(leaf, 31, (1.06, 1.0, 0.8)),
        "fern_a": fit(fern.crop((318, 22, 468, 772)), (256, 512)),
        "fern_b": fit(fern.crop((728, 105, 862, 918)), (256, 512)),
        "grass_a": fit(grass.crop((192, 758, 522, 884)), (512, 256)),
        "grass_b": fit(grass.crop((592, 768, 812, 878)), (512, 256)),
        "grass_c": fit(grass.crop((238, 902, 512, 1012)), (512, 256)),
        "grass_d": fit(grass.crop((588, 878, 812, 1012)), (512, 256)),
        "tuft_a": fit(berm.crop((40, 150, 320, 292)), (256, 256)),
        "tuft_b": fit(berm.crop((50, 420, 195, 560)), (256, 256)),
        "tuft_c": fit(berm.crop((280, 405, 475, 555)), (256, 256)),
        "tuft_d": fit(berm.crop((545, 360, 730, 562)), (256, 256)),
        "flowers_yellow": flower_tuft(berm, dand, 7, False),
        "flowers_white": flower_tuft(berm, dand, 13, True),
    }
    for key, (x, y, w, h) in FOLIAGE.items():
        im = parts[key]
        if im.size != (w, h):
            im = im.resize((w, h), Image.LANCZOS)
        atlas.alpha_composite(im, (x, y))
    # Colour bleed under the transparent texels (so mipmaps and filtering do not pull in a dark fringe): each clear
    # texel takes the blurred colour of the covered ones near it.
    arr = np.asarray(atlas, dtype=np.float32)
    rgb, a = arr[..., :3], arr[..., 3:] / 255.0
    acc = rgb * a
    wsum = a.copy()
    small_acc, small_w = acc, wsum
    for _ in range(5):
        small_acc = np.asarray(Image.fromarray(np.clip(small_acc, 0, 255).astype(np.uint8)).resize(
            (small_acc.shape[1] // 2, small_acc.shape[0] // 2), Image.BOX), dtype=np.float32)
        small_w = np.asarray(Image.fromarray(np.clip(small_w[..., 0] * 255, 0, 255).astype(np.uint8)).resize(
            (small_w.shape[1] // 2, small_w.shape[0] // 2), Image.BOX), dtype=np.float32)[..., None] / 255.0
    fill_c = np.asarray(Image.fromarray(np.clip(small_acc, 0, 255).astype(np.uint8)).resize((ATLAS, ATLAS), Image.BILINEAR),
                        dtype=np.float32)
    fill_w = np.asarray(Image.fromarray(np.clip(small_w[..., 0] * 255, 0, 255).astype(np.uint8)).resize(
        (ATLAS, ATLAS), Image.BILINEAR), dtype=np.float32)[..., None] / 255.0
    fill = np.where(fill_w > 0.01, fill_c / np.maximum(fill_w, 0.01), np.array([60, 72, 40], np.float32))
    rgb = np.where(a > 0.02, rgb, fill)
    out = np.dstack([np.clip(rgb, 0, 255), arr[..., 3]]).astype(np.uint8)
    regions = {k: [x / ATLAS, y / ATLAS, w / ATLAS, h / ATLAS] for k, (x, y, w, h) in FOLIAGE.items()}
    return {"foliage.webp": _webp(Image.fromarray(out, "RGBA"), 95),
            "foliage_atlas.json": (json.dumps({"size": ATLAS, "regions": regions}, indent=1, sort_keys=True) + "\n").encode()}


# --------------------------------------------------------------------------- the skies

def read_hdr(path: str) -> np.ndarray:
    """A Radiance .hdr (RGBE, new-style run-length rows) as float32 (h, w, 3)."""
    with open(path, "rb") as fh:
        data = fh.read()
    pos = 0
    while True:
        end = data.index(b"\n", pos)
        line = data[pos:end]
        pos = end + 1
        if line.startswith(b"-Y") or line.startswith(b"+Y"):
            m = re.match(rb"([-+])Y (\d+) ([-+])X (\d+)", line)
            h, w = int(m.group(2)), int(m.group(4))
            break
    out = np.zeros((h, w, 4), np.uint8)
    buf = np.frombuffer(data, np.uint8)
    for y in range(h):
        if buf[pos] == 2 and buf[pos + 1] == 2:
            pos += 4
            for c in range(4):
                x = 0
                row = out[y, :, c]
                while x < w:
                    n = int(buf[pos])
                    pos += 1
                    if n > 128:
                        n -= 128
                        row[x:x + n] = buf[pos]
                        pos += 1
                    else:
                        row[x:x + n] = buf[pos:pos + n]
                        pos += n
                    x += n
        else:
            out[y] = buf[pos:pos + w * 4].reshape(w, 4)
            pos += w * 4
    e = out[..., 3].astype(np.float32)
    scale = np.where(out[..., 3] > 0, np.ldexp(1.0, (e - 136.0).astype(np.int32)), 0.0).astype(np.float32)
    return out[..., :3].astype(np.float32) * scale[..., None]


def to_srgb(x: np.ndarray) -> np.ndarray:
    x = np.clip(x, 0.0, 1.0)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * np.power(x, 1.0 / 2.4) - 0.055)


def sky(dl_root: str) -> dict:
    out = {}
    meta = {}
    for key, asset in SKIES.items():
        rgb = read_hdr(_path(dl_root, asset + "/hdr"))
        h, w = rgb.shape[:2]
        lum = rgb @ np.array([0.2126, 0.7152, 0.0722], np.float32)
        # the sun: the brightest texel's azimuth (its column); the energy: the upper half's 99.5th percentile
        sy, sx = np.unravel_index(int(np.argmax(lum)), lum.shape)
        energy = float(np.percentile(lum[: h // 2], 99.5))
        # below the horizon a pure sky mirrors itself: an earthy ground instead (the sky's light bounced off the
        # land - the ambient light from below), fading in under the horizon's haze
        horizon = rgb[h // 2 - h // 64: h // 2].reshape(-1, 3).mean(axis=0)
        ground = horizon * np.array([0.42, 0.38, 0.3], np.float32)
        rows = np.arange(h, dtype=np.float32)
        k = np.clip((rows - h * 0.5) / (h * 0.06), 0.0, 1.0)[:, None, None]
        below = (rows >= h * 0.5)[:, None, None]
        rgb = np.where(below, rgb * (1.0 - k) + ground[None, None, :] * k, rgb)
        img = Image.fromarray((to_srgb(rgb / energy) * 255.0 + 0.5).astype(np.uint8), "RGB")
        if img.size != (2048, 1024):
            img = img.resize((2048, 1024), Image.LANCZOS)
        out["sky_%s.jpg" % key] = _jpg(img, 92)
        meta[key] = {"asset": asset, "energy": round(energy, 4), "sun_azimuth_deg": round(360.0 * (sx + 0.5) / w, 2),
                     "sun_elevation_deg": round(90.0 - 180.0 * (sy + 0.5) / h, 2),
                     "horizon_rgb": [round(float(x) / energy, 4) for x in horizon]}
    out["sky.json"] = (json.dumps(meta, indent=1, sort_keys=True) + "\n").encode()
    return out


def build(dl_root: str) -> dict:
    files = {}
    files.update(ground(dl_root))
    files.update(pair(dl_root, "pine_bark", "bark"))
    files.update(pair(dl_root, "mossy_rock", "stone"))
    files.update(foliage(dl_root))
    files.update(sky(dl_root))
    return files


def main(argv) -> int:
    src = load_sources()
    mode, dl_root = None, None
    for a in argv:
        for m in ("--fetch=", "--from=", "--audit="):
            if a.startswith(m):
                mode, dl_root = m[2:-1], a[len(m):]
    if mode is None:
        print(__doc__)
        return 2
    if mode == "fetch":
        fetch(dl_root, src)
    check(dl_root, src)
    files = build(dl_root)
    if mode == "audit":
        bad = []
        for name, data in sorted(files.items()):
            want = src["outputs"].get(name)
            path = os.path.join(OUT, name)
            have = sha256(open(path, "rb").read()) if os.path.exists(path) else None
            if want != sha256(data) or have != want:
                bad.append(name)
        if bad:
            print("NATURE AUDIT FAILED: " + ", ".join(bad))
            return 1
        print("NATURE AUDIT OK (%d files)" % len(files))
        return 0
    os.makedirs(OUT, exist_ok=True)
    src["outputs"] = {}
    for name, data in sorted(files.items()):
        with open(os.path.join(OUT, name), "wb") as fh:
            fh.write(data)
        src["outputs"][name] = sha256(data)
        print("build_nature: %s %d bytes" % (name, len(data)))
    save_sources(src)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
