#!/usr/bin/env python3
"""The scanned material library (look step 2): CC0 Poly Haven scans packed into the game's detail maps, assets/scans/.

Every map is one RGBA PNG, tileable, at the size SOURCES.json gives it (512 or 1024 px):
  R, G  the scan's tangent-space normal X and Y (OpenGL, Y up; the shaders rebuild Z), renormalised after resampling
  B     the family's second channel ("b" in SOURCES.json):
          rough  the scan's roughness
          disp   the scan's displacement (height), its range stretched to 0..1
          moss   where the scan's colour is moss or lichen (green over its brown): 0 bark, 1 moss, softened
  A     the albedo detail: the scan's linear luminance over its mean, times 0.75 (0.75 = the colour the shader tints
        it with; the giant's detail maps' convention), clipped to 0..1
The shaders tint the detail by each set's, dye's or titan's own colour, so one scan serves every set of its family.

Usage (python3 with numpy and Pillow; the giant kit's venv has both):
  python3 -I tools/scans/build_scans.py --fetch=DIR   download the scans' 1k JPEGs from Poly Haven into DIR/<asset>/
                                                     (each asset its own new folder), check their sha256 against
                                                     SOURCES.json, then build
  python3 -I tools/scans/build_scans.py --from=DIR    build assets/scans/*.png from the downloads in DIR
  python3 -I tools/scans/build_scans.py --audit=DIR   build into memory from DIR and compare with the committed maps
                                                     and SOURCES.json's output hashes (SCANS AUDIT OK or the differences)
The downloads are data: nothing in them is run. The game ships only assets/scans/*.png (assets/scans/PROVENANCE.md).
"""
from __future__ import annotations

import hashlib
import io
import json
import os
import sys
import urllib.request

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "scans")
SOURCES = os.path.join(HERE, "SOURCES.json")
API = "https://api.polyhaven.com/files/"
DL_HOST = "https://dl.polyhaven.org/"
UA = {"User-Agent": "Mozilla/5.0 (asset-fetch)"}
MAPS = {"Diffuse": "Diffuse.jpg", "nor_gl": "nor_gl.jpg", "Rough": "Rough.jpg", "Displacement": "Displacement.jpg"}


def sha256(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()


def load_sources() -> dict:
    with open(SOURCES, encoding="utf-8") as fh:
        return json.load(fh)


def fetch(dl_root: str, src: dict) -> None:
    for name, m in src["materials"].items():
        d = os.path.join(dl_root, m["asset"])
        os.makedirs(d, exist_ok=True)
        files = None
        for key, fname in MAPS.items():
            path = os.path.join(d, fname)
            if not os.path.exists(path):
                if files is None:
                    with urllib.request.urlopen(urllib.request.Request(API + m["asset"], headers=UA)) as r:
                        files = json.load(r)
                url = files[key]["1k"]["jpg"]["url"]
                if not url.startswith(DL_HOST):
                    raise SystemExit("build_scans: unexpected host for %s %s: %s" % (m["asset"], key, url))
                with urllib.request.urlopen(urllib.request.Request(url, headers=UA)) as r:
                    data = r.read()
                with open(path, "wb") as fh:
                    fh.write(data)
            got = sha256(open(path, "rb").read())
            want = m["downloads"].get(fname)
            if want and got != want:
                raise SystemExit("build_scans: %s/%s has sha256 %s, SOURCES.json %s" % (m["asset"], fname, got, want))


def _tiled_resize(a: np.ndarray, n: int) -> np.ndarray:
    """A tileable float image (h, w, c) resampled to (n, n, c) with its wrap-around kept: three by three copies
    resampled together, the middle one kept."""
    h, w, c = a.shape
    big = np.tile(a, (3, 3, 1))
    out = np.empty((3 * n, 3 * n, c), np.float32)
    for k in range(c):
        im = Image.fromarray(big[..., k].astype(np.float32), "F").resize((3 * n, 3 * n), Image.LANCZOS)
        out[..., k] = np.asarray(im, np.float32)
    return out[n:2 * n, n:2 * n]


def _img(path: str) -> np.ndarray:
    im = Image.open(path)
    im.load()
    a = np.asarray(im, np.float32) / 255.0
    return a if a.ndim == 3 else a[..., None]


def _blur(a: np.ndarray, r: int) -> np.ndarray:
    """A wrap-around box blur (twice) of a 2D map."""
    for _ in range(2):
        acc = np.zeros_like(a)
        for dy in range(-r, r + 1):
            acc += np.roll(a, dy, 0)
        a = acc / (2 * r + 1)
        acc = np.zeros_like(a)
        for dx in range(-r, r + 1):
            acc += np.roll(a, dx, 1)
        a = acc / (2 * r + 1)
    return a


def build_one(dl_root: str, m: dict) -> bytes:
    d = os.path.join(dl_root, m["asset"])
    n = int(m["size"])
    diff = _tiled_resize(_img(os.path.join(d, "Diffuse.jpg")), n)
    nor = _tiled_resize(_img(os.path.join(d, "nor_gl.jpg")), n)
    lin = np.clip(diff, 0.0, 1.0) ** 2.2
    lum = lin[..., 0] * 0.2126 + lin[..., 1] * 0.7152 + lin[..., 2] * 0.0722
    rel = lum / max(float(lum.mean()), 1e-6)
    albedo = np.clip(0.75 * rel ** float(m.get("contrast", 1.0)), 0.0, 1.0)
    v = nor * 2.0 - 1.0
    v /= np.linalg.norm(v, axis=2, keepdims=True) + 1e-9
    b_kind = m["b"]
    if b_kind == "rough":
        b = np.clip(_tiled_resize(_img(os.path.join(d, "Rough.jpg")), n)[..., 0], 0.0, 1.0)
    elif b_kind == "disp":
        h = _tiled_resize(_img(os.path.join(d, "Displacement.jpg")), n)[..., 0]
        lo, hi = np.percentile(h, 1.0), np.percentile(h, 99.0)
        b = np.clip((h - lo) / max(hi - lo, 1e-6), 0.0, 1.0)
    elif b_kind == "moss":
        g = diff[..., 1] - 0.5 * (diff[..., 0] + diff[..., 2])
        b = np.clip((_blur(g, max(1, n // 512)) - 0.015) / 0.05, 0.0, 1.0)
    else:
        raise SystemExit("build_scans: unknown b %r" % b_kind)
    rgba = np.stack([v[..., 0] * 0.5 + 0.5, v[..., 1] * 0.5 + 0.5, b, albedo], -1)
    px = np.clip(rgba * 255.0 + 0.5, 0, 255).astype(np.uint8)
    buf = io.BytesIO()
    Image.fromarray(px, "RGBA").save(buf, "PNG", optimize=True)
    return buf.getvalue()


def main(argv) -> int:
    src = load_sources()
    mode, dl_root = None, None
    for a in argv:
        for k in ("--fetch=", "--from=", "--audit="):
            if a.startswith(k):
                mode, dl_root = k[2:-1], a[len(k):]
    if mode is None:
        print(__doc__)
        return 2
    if mode == "fetch":
        fetch(dl_root, src)
    for name, m in src["materials"].items():
        d = os.path.join(dl_root, m["asset"])
        for fname, want in m["downloads"].items():
            got = sha256(open(os.path.join(d, fname), "rb").read())
            if got != want:
                print("SCANS AUDIT FAILED: %s/%s sha256 %s, SOURCES.json %s" % (m["asset"], fname, got, want))
                return 1
    bad = []
    for name, m in src["materials"].items():
        data = build_one(dl_root, m)
        path = os.path.join(OUT, name + ".png")
        if mode == "audit":
            if sha256(data) != m["sha256"]:
                bad.append("%s: built %s, SOURCES.json %s" % (name, sha256(data)[:12], m["sha256"][:12]))
            if not os.path.exists(path) or sha256(open(path, "rb").read()) != m["sha256"]:
                bad.append("%s: the committed map differs from SOURCES.json" % name)
            continue
        os.makedirs(OUT, exist_ok=True)
        with open(path, "wb") as fh:
            fh.write(data)
        m["sha256"] = sha256(data)
        m["bytes"] = len(data)
        print("[build_scans] %s.png %d px %d bytes (%s)" % (name, int(m["size"]), len(data), m["asset"]))
    if mode == "audit":
        print("SCANS AUDIT OK" if not bad else "SCANS AUDIT FAILED\n  " + "\n  ".join(bad))
        return 1 if bad else 0
    with open(SOURCES, "w", encoding="utf-8") as fh:
        json.dump(src, fh, indent=1, sort_keys=True)
        fh.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
