#!/usr/bin/env python3
"""W1's textures (docs/systems/W1.md): drawn by this script from code - no photographs, no downloads.

    python3 tools/textures/build_w1_textures.py [--out=<dir>]

Writes into assets/w1/ (numpy and Pillow, seeded: the same bytes every run):

* print_bare.png, print_shod.png (256 x 512): a giant's footprint pressed into soft ground, the heel at the bottom,
  the toes at the top, a left foot (the shader mirrors it for the right). R the depth (0 the untouched ground, 1 the
  deepest floor: the heel and the ball pressed hardest, the toes - bare - or the sole's tread - shod), G the soil
  pushed up round its rim, B the crumbled wall where the floor meets the ground, A how much of the print shows. The
  shader lights it from R and G (a normal from their slopes), so it reads as pressed in, not painted on.
* ground_grain.png (256 x 256, tiles): the floor's surface by kind - R clods of trodden soil and mud, G crushed grass
  and blades pressed flat (streaks), B wind ripples and grains of sand, A packed snow's crust and crystals.
* foam.png (256 x 256, tiles): water foam - a lace of bubbles (cells of a Worley field), for the rings' crests and
  the spray.
* spray.png (64 x 64): a cluster of water drops, soft-edged (alpha), white.
* leaf.png, needles.png, splinter.png, dust.png (64 x 64): a falling tree's particles - a broad leaf with its midrib,
  a sprig of pine needles, a pale splinter of torn wood (its fibres), a cloudy puff of dust (alpha; their colours
  are tinted in the game).
* dust_cloud.png (128 x 128), clod.png (64 x 64), drop.png (32 x 64) - the follow-up's: a billowing puff of dust
  lit from above (the cloud that hangs over a fallen tree), clods of torn earth with root threads (a shouldered
  tree's roots tearing), and one flying water drop with its highlight (a shallow footfall's splash crown).
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "w1"
SEED = 271001


# --------------------------------------------------------------------------- noise


def value_noise(shape, cells, rng, tile=True):
    """Smooth value noise over `shape` (h, w) with `cells` (cy, cx) lattice cells; tiles when tile."""
    h, w = shape
    cy, cx = cells
    lat = rng.uniform(0.0, 1.0, (cy + 1, cx + 1))
    if tile:
        lat[-1, :] = lat[0, :]
        lat[:, -1] = lat[:, 0]
    y = np.linspace(0.0, cy, h, endpoint=not tile)[:, None] * np.ones((1, w))
    x = np.linspace(0.0, cx, w, endpoint=not tile)[None, :] * np.ones((h, 1))
    iy = np.minimum(np.floor(y).astype(int), cy - 1)
    ix = np.minimum(np.floor(x).astype(int), cx - 1)
    fy = y - iy
    fx = x - ix
    fy = fy * fy * (3 - 2 * fy)
    fx = fx * fx * (3 - 2 * fx)
    a = lat[iy, ix]
    b = lat[iy, ix + 1]
    c = lat[iy + 1, ix]
    d = lat[iy + 1, ix + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(shape, base, octaves, rng, tile=True, gain=0.5):
    out = np.zeros(shape)
    amp = 1.0
    total = 0.0
    for o in range(octaves):
        k = 2 ** o
        out += amp * value_noise(shape, (base[0] * k, base[1] * k), rng, tile)
        total += amp
        amp *= gain
    return out / total


def worley(shape, count, rng):
    """Distance to the nearest of `count` random points (tiling), and to the second nearest."""
    h, w = shape
    pts = rng.uniform(0.0, 1.0, (count, 2)) * np.array([h, w])
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    d1 = np.full(shape, 1e9)
    d2 = np.full(shape, 1e9)
    for py, px in pts:
        for oy in (-h, 0, h):
            for ox in (-w, 0, w):
                d = np.hypot(yy - py - oy, xx - px - ox)
                d2 = np.where(d < d1, d1, np.minimum(d2, d))
                d1 = np.minimum(d1, d)
    return d1, d2


def blur(a, r):
    """A separable box blur three times over (about a gaussian of radius r), wrapping."""
    out = a.astype(float)
    for _ in range(3):
        for axis in (0, 1):
            acc = np.zeros_like(out)
            for k in range(-r, r + 1):
                acc += np.roll(out, k, axis)
            out = acc / (2 * r + 1)
    return out


def u8(a):
    return np.clip(np.round(a * 255.0), 0, 255).astype(np.uint8)


def save(name, channels, out_dir):
    arr = np.stack([u8(c) for c in channels], axis=-1)
    mode = {1: "L", 3: "RGB", 4: "RGBA"}[arr.shape[-1]]
    img = Image.fromarray(arr if arr.shape[-1] > 1 else arr[..., 0], mode)
    img.save(out_dir / name, optimize=True)


# --------------------------------------------------------------------------- the prints


def ellipse_sdf(x, y, cx, cy, rx, ry):
    q = np.hypot((x - cx) / rx, (y - cy) / ry)
    return (q - 1.0) * min(rx, ry)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b * (1 - h) + a * h - k * h * (1 - h)


def footprint(bare, rng):
    """A left foot's print: (depth, rim, wall, alpha), 512 rows (heel at the bottom) by 256 columns."""
    h, w = 512, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    # x across (-1 inner side .. +1 outer side for a left foot: the big toe at -x), y along (-1 heel .. +1 toe)
    x = (xx / (w - 1)) * 2.0 - 1.0
    y = 1.0 - (yy / (h - 1)) * 2.0
    p_y = y * 2.0   # isotropic: the quad is twice as long as wide
    def e(cx, cy, rx, ry):
        return ellipse_sdf(x, p_y, cx, cy * 2.0, rx, ry * 2.0)
    d = e(0.04, -0.62, 0.48, 0.29)                       # heel
    d = smin(d, e(0.26, -0.16, 0.3, 0.42), 0.12)         # the outer edge of the arch
    d = smin(d, e(-0.04, 0.28, 0.72, 0.3), 0.14)         # ball
    if bare:
        toes = [(-0.44, 0.79, 0.2, 0.165), (-0.08, 0.77, 0.13, 0.12), (0.17, 0.71, 0.115, 0.105),
                (0.38, 0.63, 0.1, 0.092), (0.56, 0.52, 0.088, 0.082)]
        t = None
        for cx, cy, rx, ry in toes:
            te = e(cx, cy, rx, ry)
            t = te if t is None else np.minimum(t, te)
        d = np.minimum(d, t)
    else:
        d = smin(d, e(-0.02, 0.56, 0.7, 0.36), 0.12)
    wob = (fbm((h, w), (8, 4), 3, rng, tile=False) - 0.5) * 0.07
    d = d + wob
    inside = np.clip(-d / 0.05, 0.0, 1.0)          # 0 at the edge, 1 a little inside
    # the floor's depth: deepest at the heel and the ball (and the toes, bare), shallower at the arch
    press = 0.62 + 0.3 * np.exp(-((y + 0.62) / 0.25) ** 2) + 0.25 * np.exp(-((y - 0.3) / 0.2) ** 2)
    if bare:
        press = press + 0.2 * np.clip((y - 0.55) / 0.2, 0.0, 1.0)
    press = press - 0.22 * np.exp(-((y + 0.12) / 0.2) ** 2) * np.clip(-x, 0.0, 1.0)   # the arch's inner side lifts
    grain = fbm((h, w), (24, 12), 3, rng, tile=False)
    depth = inside ** 0.6 * np.clip(press, 0.0, 1.2) / 1.2 * (0.88 + 0.24 * grain)
    if not bare:
        # the sole's tread: cross bars across the forefoot and the heel, a lug pattern pressed into the floor
        bars = 0.5 + 0.5 * np.cos(y * math.pi * 22.0)
        heel_bars = 0.5 + 0.5 * np.cos((y + 0.6) * math.pi * 26.0 + x * 1.2)
        tread = np.where(y > -0.25, bars, heel_bars)
        depth = depth * (0.82 + 0.18 * tread * (inside > 0.95))
    # the rim of soil pushed up round it, wider at the toe and the outer side where the weight rolls off
    out = np.clip(d, 0.0, None)
    rim = np.exp(-((out - 0.07) / 0.05) ** 2) * (d > -0.01)
    rim = rim * (0.5 + 0.5 * np.clip(y + 0.4, 0.0, 1.0)) * (0.55 + 0.6 * fbm((h, w), (10, 5), 3, rng, tile=False))
    rim = blur(rim, 2)
    # the wall: crumbled soil where the floor meets the ground
    wall = np.exp(-((d + 0.015) / 0.025) ** 2) * (0.6 + 0.8 * fbm((h, w), (40, 20), 2, rng, tile=False))
    alpha = np.clip(np.maximum(inside, np.clip(rim * 1.6, 0.0, 1.0)), 0.0, 1.0)
    alpha = np.maximum(alpha, np.clip(wall, 0.0, 1.0) * 0.9)
    depth = blur(depth, 1)
    return np.clip(depth, 0, 1), np.clip(rim, 0, 1), np.clip(wall, 0, 1), np.clip(blur(alpha, 1), 0, 1)


# --------------------------------------------------------------------------- the ground's grain


def ground_grain(rng):
    s = (256, 256)
    clods = fbm(s, (8, 8), 5, rng)
    d1, d2 = worley(s, 90, rng)
    pebbles = np.clip((d2 - d1) / 10.0, 0.0, 1.0)
    soil = np.clip(0.55 * clods + 0.45 * pebbles, 0.0, 1.0)
    # grass pressed flat: long streaks along the stride (v), broken
    streak = value_noise(s, (2, 64), rng)
    streak = np.clip((streak - 0.35) * 2.0, 0.0, 1.0) * fbm(s, (6, 6), 3, rng)
    grass = np.clip(streak * 1.4, 0.0, 1.0)
    # sand: wind ripples across and grains
    yy, xx = np.mgrid[0:256, 0:256].astype(float)
    warp = fbm(s, (4, 4), 3, rng) * 6.0
    ripples = 0.5 + 0.5 * np.sin((yy + warp * 8.0) / 256.0 * 2.0 * math.pi * 12.0)
    sand = np.clip(0.6 * ripples + 0.4 * rng.uniform(0.0, 1.0, s), 0.0, 1.0)
    # snow: a crust of soft lumps and bright crystals
    crust = fbm(s, (12, 12), 4, rng)
    crystals = (rng.uniform(0.0, 1.0, s) > 0.985).astype(float)
    snow = np.clip(0.75 * crust + 0.6 * blur(crystals, 1) * 4.0, 0.0, 1.0)
    return soil, grass, sand, snow


# --------------------------------------------------------------------------- water


def foam(rng):
    s = (256, 256)
    d1, d2 = worley(s, 140, rng)
    cells = np.clip((d2 - d1) / 6.0, 0.0, 1.0)
    lace = 1.0 - cells            # bright where cells meet: the bubbles' walls
    bubbles = np.clip(1.0 - d1 / 5.0, 0.0, 1.0) ** 2
    patch = fbm(s, (6, 6), 4, rng)
    f = np.clip((0.7 * lace + 0.5 * bubbles) * (0.35 + 0.9 * patch), 0.0, 1.0)
    return f


def spray(rng):
    h = w = 64
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    a = np.zeros((h, w))
    for _ in range(26):
        r = rng.uniform(1.5, 5.5)
        ang = rng.uniform(0.0, 2.0 * math.pi)
        dist = rng.uniform(0.0, 22.0) ** 0.9
        cy, cx = 32 + math.sin(ang) * dist, 32 + math.cos(ang) * dist
        a = np.maximum(a, np.clip(1.0 - np.hypot(yy - cy, xx - cx) / r, 0.0, 1.0) ** 0.7 * rng.uniform(0.5, 1.0))
    mist = np.clip(1.0 - np.hypot(yy - 32, xx - 32) / 30.0, 0.0, 1.0) ** 2 * 0.35
    alpha = np.clip(np.maximum(a, mist), 0.0, 1.0)
    shade = 0.85 + 0.15 * np.clip((32 - yy) / 32.0, -1.0, 1.0)
    return shade, shade, shade, alpha


# --------------------------------------------------------------------------- a falling tree's bits


def leaf(rng):
    h = w = 64
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    x = (xx - 32) / 30.0
    y = (yy - 32) / 30.0
    # a leaf along the diagonal: rotate 40 degrees
    c, s = math.cos(0.7), math.sin(0.7)
    u = c * x + s * y
    v = -s * x + c * y
    width = 0.42 * np.sqrt(np.clip(1.0 - u * u, 0.0, 1.0)) * (1.0 - 0.25 * u)
    inside = np.clip((width - np.abs(v)) / 0.05, 0.0, 1.0) * (np.abs(u) < 0.98)
    stem = np.clip(1.0 - np.abs(v) / 0.03, 0.0, 1.0) * (u > 0.9) * (u < 1.15)
    alpha = np.maximum(inside, stem)
    midrib = np.clip(1.0 - np.abs(v) / 0.025, 0.0, 1.0)
    veins = np.clip(1.0 - np.abs(np.sin((u - np.abs(v) * 1.4) * 14.0)) / 0.25, 0.0, 1.0) * 0.4
    tone = 0.75 + 0.25 * fbm((h, w), (4, 4), 3, rng, tile=False) - 0.2 * midrib - 0.12 * veins
    return tone * 0.95, tone, tone * 0.85, alpha


def needles(rng):
    h = w = 64
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    alpha = np.zeros((h, w))
    # a twig along the diagonal with needles off both sides
    for t in np.linspace(0.05, 0.95, 26):
        bx, by = 8 + t * 48, 56 - t * 48
        for side in (-1, 1):
            ang = -math.pi / 4 + side * rng.uniform(0.6, 1.1)
            ln = rng.uniform(7.0, 12.0)
            ex, ey = bx + math.cos(ang) * ln, by - math.sin(ang) * ln
            # distance to the segment
            px, py = xx - bx, yy - by
            dx, dy = ex - bx, ey - by
            k = np.clip((px * dx + py * dy) / (dx * dx + dy * dy), 0.0, 1.0)
            dist = np.hypot(px - k * dx, py - k * dy)
            alpha = np.maximum(alpha, np.clip(1.2 - dist, 0.0, 1.0))
    px, py = xx - 8, yy - 56
    k = np.clip((px * 48 - py * 48) / (2 * 48 * 48), 0.0, 1.0)
    twig = np.clip(1.6 - np.hypot(px - k * 48, py + k * 48), 0.0, 1.0)
    alpha = np.maximum(alpha, twig)
    tone = 0.8 + 0.2 * rng.uniform(0.0, 1.0, (h, w))
    return tone, tone, tone, alpha


def splinter(rng):
    h = w = 64
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    c, s = math.cos(0.5), math.sin(0.5)
    u = (c * (xx - 32) + s * (yy - 32)) / 28.0
    v = (-s * (xx - 32) + c * (yy - 32)) / 28.0
    width = 0.16 * (1.0 - np.clip(np.abs(u), 0.0, 1.0)) ** 0.6 + 0.02 * np.sin(u * 23.0)
    alpha = np.clip((width - np.abs(v)) / 0.03, 0.0, 1.0) * (np.abs(u) < 1.0)
    fibres = 0.5 + 0.5 * np.sin(v * 45.0 + 2.0 * np.sin(u * 4.0) + value_noise((h, w), (2, 8), rng) * 3.0)
    tone = 0.7 + 0.25 * fibres
    return tone, tone * 0.93, tone * 0.82, alpha


def dust(rng):
    h = w = 64
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    r = np.hypot(yy - 32, xx - 32) / 30.0
    cloud = fbm((h, w), (4, 4), 4, rng, tile=False)
    alpha = np.clip(1.0 - r, 0.0, 1.0) ** 1.5 * np.clip(cloud * 1.6 - 0.2, 0.0, 1.0)
    tone = 0.85 + 0.15 * cloud
    return tone, tone, tone, np.clip(alpha, 0.0, 1.0)


def dust_cloud(rng):
    """A billowing puff of dust, 128 x 128: lobes of soft cloud, lit from above (its upper lobes paler), thinning to
    a ragged edge."""
    h = w = 128
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    dens = np.zeros((h, w))
    for _ in range(9):
        r = rng.uniform(16.0, 30.0)
        ang = rng.uniform(0.0, 2.0 * math.pi)
        dist = rng.uniform(0.0, 26.0)
        cy, cx = 66 + math.sin(ang) * dist * 0.8, 64 + math.cos(ang) * dist
        dens = np.maximum(dens, np.clip(1.0 - np.hypot(yy - cy, xx - cx) / r, 0.0, 1.0) ** 1.4 * rng.uniform(0.7, 1.0))
    detail = fbm((h, w), (6, 6), 5, rng, tile=False)
    dens = dens * (0.55 + 0.75 * detail)
    edge = np.clip(1.0 - np.hypot(yy - 64, xx - 64) / 62.0, 0.0, 1.0) ** 0.6
    alpha = np.clip((dens - 0.06) * 1.9, 0.0, 1.0) * edge
    # lit from above: where the (smoothed) density falls away upward it is pale, the underside darker
    soft = blur(dens, 5)
    shade = np.clip(0.8 + 2.2 * (soft - np.roll(soft, -6, axis=0)) * -1.0 + 0.14 * (64 - yy) / 64.0, 0.6, 1.0)
    tone = shade * (0.92 + 0.08 * detail)
    return tone, tone * 0.98, tone * 0.94, alpha


def clod(rng):
    """Clods of torn earth and root, 64 x 64: a few lumpy clumps, darker underneath, with root threads."""
    h = w = 64
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    alpha = np.zeros((h, w))
    shade = np.zeros((h, w))
    lump = fbm((h, w), (5, 5), 3, rng, tile=False)
    for _ in range(5):
        r = rng.uniform(5.0, 11.0)
        cy, cx = rng.uniform(16.0, 48.0), rng.uniform(16.0, 48.0)
        d = np.hypot(yy - cy, xx - cx) / r + 0.35 * (lump - 0.5)
        inside = np.clip((1.0 - d) / 0.12, 0.0, 1.0)
        alpha = np.maximum(alpha, inside)
        shade = np.maximum(shade, inside * np.clip(0.75 + 0.5 * (cy - yy) / r, 0.35, 1.0))
    for _ in range(4):   # root threads
        x0, y0 = rng.uniform(10.0, 54.0), rng.uniform(10.0, 54.0)
        ang = rng.uniform(0.0, 2.0 * math.pi)
        ln = rng.uniform(10.0, 22.0)
        x1, y1 = x0 + math.cos(ang) * ln, y0 + math.sin(ang) * ln
        px, py, dx, dy = xx - x0, yy - y0, x1 - x0, y1 - y0
        k = np.clip((px * dx + py * dy) / (dx * dx + dy * dy), 0.0, 1.0)
        thread = np.clip(1.3 - np.hypot(px - k * dx, py - k * dy), 0.0, 1.0)
        alpha = np.maximum(alpha, thread)
        shade = np.maximum(shade, thread * 1.25)
    grit = 0.85 + 0.15 * rng.uniform(0.0, 1.0, (h, w))
    tone = np.clip(shade * grit, 0.0, 1.0)
    return tone, tone * 0.95, tone * 0.9, alpha


def drop(rng):
    """One water drop, 32 x 64: a teardrop, its tail up (it is flying), a bright highlight and a dark edge."""
    h, w = 64, 32
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    cx, cy, r = 16.0, 44.0, 11.0
    d = np.hypot(xx - cx, yy - cy) / r
    tail = np.clip((cy - yy) / 34.0, 0.0, 1.0)
    width = r * (1.0 - tail) ** 1.6
    body = np.where(yy < cy, np.clip((width - np.abs(xx - cx)) / 1.5, 0.0, 1.0) * (tail < 1.0),
                    np.clip((1.0 - d) / 0.12, 0.0, 1.0))
    hi = np.clip(1.0 - np.hypot(xx - (cx - 4.0), yy - (cy - 4.0)) / 4.0, 0.0, 1.0)
    rim = np.clip(d * 1.2 - 0.4, 0.0, 1.0) * (yy >= cy - 2)
    tone = np.clip(0.82 + 0.4 * hi - 0.25 * rim, 0.0, 1.0)
    alpha = np.clip(body * (0.75 + 0.25 * hi), 0.0, 1.0)
    return tone, tone, tone, alpha


# --------------------------------------------------------------------------- the build


def build(out_dir: Path) -> list:
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(SEED)
    written = []
    for name, bare in (("print_bare.png", True), ("print_shod.png", False)):
        save(name, footprint(bare, rng), out_dir)
        written.append(name)
    save("ground_grain.png", ground_grain(rng), out_dir)
    written.append("ground_grain.png")
    save("foam.png", [foam(rng)], out_dir)
    written.append("foam.png")
    for name, fn in (("spray.png", spray), ("leaf.png", leaf), ("needles.png", needles), ("splinter.png", splinter),
                     ("dust.png", dust)):
        save(name, fn(rng), out_dir)
        written.append(name)
    # (the follow-up's: their own stream, so the first nine keep their bytes)
    rng2 = np.random.default_rng(SEED + 1)
    for name, fn in (("dust_cloud.png", dust_cloud), ("clod.png", clod), ("drop.png", drop)):
        save(name, fn(rng2), out_dir)
        written.append(name)
    return written


def main(argv) -> int:
    out = OUT
    for a in argv:
        if a.startswith("--out="):
            out = Path(a[len("--out="):])
    for name in build(out):
        print("%-18s %7d bytes" % (name, (out / name).stat().st_size))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
