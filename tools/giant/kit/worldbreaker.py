"""The Worldbreaker (F3): the first titan's modelled body - 60 m in the game, made here in the Stormcaller's model
space (34 m, the frame his clips and hit shapes were made in) on the Stormcaller's own 23 bones, as an asset
(``build_people.py --worldbreaker``).

The oldest of the giants, chained under the mountains by the first giants and then by the old kings so long that his
hide went to stone and the rock grew over him. Underneath he is a body - the people's CC0 human (MakeHuman's macros at
their heaviest: muscle and weight, an old man's frame), ``giant_body.proportioned`` with the Stormcaller's table and
``brute.reshape`` - retargeted bone by bone onto the Stormcaller's skeleton (so every clip, hurtbox and attachment the
game made for that skeleton carries over) and sculpted here into a titan's: a yoke of trapezius rising to the ears, the
deltoids and the forearms of a quarry-mover, a barrel chest, heavy thighs and calves, a head with a jutting brow ridge
over deep sockets, a broad flat nose and a jaw under a beard of hanging stone.

His hide (``hide_height``): weathered stone split into slabs by a network of seams (two scales: the wide seams cut into
the geometry, the fine ones baked into the normal map), bedded strata stepping across the slabs, pitted grain. The
textures (``worldbreaker_albedo.png``, ``_normal.png``, ``_orm.png``: AO, roughness, the seams - his wrath's light shows
in them) are baked here from the same functions, in numpy, from the subdivided and displaced high mesh onto the game
mesh: no Cycles, so a regeneration is bit-exact.

What is on him, each its own skinned mesh on his bones (the rock and the iron in Stoneback's tileable stone, by
vertex colour: r rock, g iron, a the ambient occlusion):

  crown              the cleft crest of rock on his brow and two great horns sweeping out, up and forward (plate)
  mantle_l, mantle_r crags piled on the shoulders and the trapezius (plates)
  breaststone        the slab grown over the hollow of his heart (plate: the Sundering tears it off)
  shackle_l, shackle_r the old kings' fetters round the ankles, two links left on each, rock grown over them (plates)
  dressing           what never comes off: the ridge of crags down his spine, crags on the forearms and thighs, the
                     manacles at the wrists, the collar and its broken chain, the chain wound twice round his waist
  heart_rift         the hollow in his breast the heart sits in (dark rock), under the breaststone
  wrap               the rotted hide wound round his loins in strips
  eyes               the eyes deep in the sockets (the game lights them faintly)
  worldbreaker_far   the idle's rest pose decimated (the far LOD)

His hands keep the people's finger bones (the game_engine rig's 15 a hand, under ``hand_<side>``): the game closes them
(``grip``: the rotations of a fist, in the index) instead of swapping meshes. The clips key the 23 bones only.

``python worldbreaker.py worldbreaker <out dir> <work dir>`` writes worldbreaker.glb, the atlas (albedo, normal and ORM
at ATLAS_PX) and worldbreaker_info.json.
"""
from __future__ import annotations

import json
import math
import os
import sys
import time

KIT = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, KIT)
import numpy as np  # noqa: E402

import brute as br  # noqa: E402
import mh_data as mh  # noqa: E402
import people_roles as pr  # noqa: E402
import stoneback as sb  # noqa: E402
import stormcaller as sc  # noqa: E402

KIND = "worldbreaker"
FRAME_M = sc.HEIGHT_M              # his model space is the Stormcaller's (34 m); the game scales it by 60 / 34
GAME_HEIGHT_M = 60.0
DESIGN = pr.DESIGN_HEIGHT_M
F = FRAME_M / DESIGN               # design metres -> model metres
N = mh.N_BODY_VERTS
ATLAS_PX = 1024
ORM_PX = 512
BODY_TRIS = 24000                  # the game mesh (his body and hands)
FAR_TRIS = 1800
HIGH_SUBDIV = 2                    # the high mesh: the sculpted body subdivided twice (Catmull-Clark), then displaced
FINGER_BONES = tuple("%s_%02d_%s" % (f, k, s) for s in ("l", "r") for f in pr.FINGERS for k in (1, 2, 3))
BONES = pr.BONES + FINGER_BONES
STONE_TILE_M = 4.0                 # Stoneback's stone texture repeats every this many model metres on his rock


def log(*a):
    print("[worldbreaker]", *a, flush=True)


def r6(x):
    return float(round(float(x), 6))


def sstep(x, a, b):
    t = np.clip((np.asarray(x, np.float64) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def unit(v):
    v = np.asarray(v, np.float64)
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.maximum(n, 1e-12)


# ======================================================================================================================
# the body: the heaviest MakeHuman man, retargeted onto the Stormcaller's skeleton, sculpted
# ======================================================================================================================
# the face over the Stormcaller's: the brows low and thrust forward over deep sockets, a broad flat nose, a wide set
# mouth, a broad square chin and jaw, a thick neck
WB_FACE = dict(sc.STORM_FACE)
WB_FACE.update({"eyebrows/eyebrows-trans-backward-forward": 1.0, "eyebrows/eyebrows-trans-down-up": -1.0,
                "eyebrows/eyebrows-angle-down-up": -0.6, "forehead/forehead-trans-backward-forward": 0.5,
                "nose/nose-scale-horiz-decr-incr": 0.7,
                "nose/nose-flaring-decr-incr": 0.7, "nose/nose-volume-decr-incr": 0.6,
                "nose/nose-scale-vert-decr-incr": 0.2, "nose/nose-hump-decr-incr": 0.4,
                "chin/chin-width-decr-incr": 1.0, "chin/chin-prominent-decr-incr": 0.6,
                "chin/chin-bones-decr-incr": 1.0, "head/head-square": 1.0, "head/head-age-decr-incr": 1.0,
                "cheek/cheek-bones-decr-incr": 1.0, "cheek/cheek-volume-decr-incr": -0.3,
                "eyes/eye-scale-decr-incr": -0.7, "eyes/eye-bag-decr-incr": 0.8,
                "neck/neck-scale-horiz-decr-incr": 1.0, "mouth/mouth-scale-horiz-decr-incr": 0.6,
                "mouth/mouth-angles-down-up": -0.8})
WB_PROP = dict(sc.STORM_PROP, shoulders=0.07, deltoids=0.03, trapezius=0.03, hands=1.2, neck=0.0)
WB_SHAPE = dict(sc.STORM_SHAPE, brow_m=0.012, brow_band_m=0.02, hands=1.14, feet=1.14)
HEAVY = dict(name="wb_heavy", macro=br._macro(70, 1.0, 0.85, african=0.30, asian=0.15, caucasian=0.55),
             face=br._face(1.0, **WB_FACE), prop=WB_PROP, shape=WB_SHAPE, height_m=FRAME_M)


def retarget(ph, p0):
    """The heavy body's vertices (design scale) carried bone by bone from its own rest skeleton onto p0's: each bone's
    share of a vertex moved rigidly with the bone and stretched along it by the two bones' lengths (the girth kept)."""
    r0, rh = p0.rest, ph.rest
    Vh = ph.body_V()
    out = np.zeros_like(Vh)
    tot = np.zeros(len(Vh))
    for b, w in ph.groups53().items():
        sel = w > 0
        if not sel.any():
            continue
        L0 = np.linalg.norm(r0.tail[b] - r0.head[b])
        Lh = np.linalg.norm(rh.tail[b] - rh.head[b])
        loc = (Vh[sel] - rh.head[b]) @ rh.R0[b]
        loc[:, 1] *= L0 / max(Lh, 1e-9)
        out[sel] += w[sel, None] * (r0.head[b] + loc @ r0.R0[b].T)
        tot[sel] += w[sel]
    return out / np.maximum(tot, 1e-9)[:, None]


def retarget_points(P, bone, ph, p0):
    """Points rigid to one of ph's bones carried onto p0's (the finger joints)."""
    r0, rh = p0.rest, ph.rest
    L0 = np.linalg.norm(r0.tail[bone] - r0.head[bone])
    Lh = np.linalg.norm(rh.tail[bone] - rh.head[bone])
    loc = (np.asarray(P) - rh.head[bone]) @ rh.R0[bone]
    loc[..., 1] *= L0 / max(Lh, 1e-9)
    return r0.head[bone] + loc @ r0.R0[bone].T


def _bump(t, at, w):
    return np.exp(-((t - at) / w) ** 2)


# the limbs' girth (cross-section scale about the bone's line) against the share t along the bone (0 head, 1 tail)
GIRTH = {
    "clavicle": lambda t: 1.16 + 0.0 * t,
    "upperarm": lambda t: 1.24 + 0.14 * _bump(t, 0.12, 0.22) + 0.05 * _bump(t, 0.55, 0.2),
    "lowerarm": lambda t: 1.42 - 0.26 * sstep(t, 0.15, 1.0) + 0.06 * _bump(t, 0.22, 0.15),
    "hand": lambda t: 1.06 + 0.0 * t,
    "thigh": lambda t: 1.18 + 0.05 * _bump(t, 0.25, 0.3) - 0.06 * sstep(t, 0.75, 1.0),
    "calf": lambda t: 1.14 + 0.16 * _bump(t, 0.28, 0.2) - 0.04 * sstep(t, 0.7, 1.0),
    "foot": lambda t: 1.1 + 0.0 * t,
    "ball": lambda t: 1.08 + 0.0 * t,
    "neck_01": lambda t: 1.32 + 0.0 * t,
}
# the trunk's breadth (x) and depth (y) scale against the height (model m), about the spine's line
TRUNK_X = ((15.5, 1.0), (18.0, 1.04), (21.0, 1.06), (24.0, 1.12), (26.5, 1.14), (28.5, 1.1), (30.0, 1.05))
TRUNK_Y = ((15.5, 1.0), (18.0, 1.05), (21.0, 1.06), (23.5, 1.1), (26.0, 1.1), (28.5, 1.08), (30.0, 1.04))
HEAD_SCALE = 1.1
EYE_SCALE = 0.72                   # his eyes' size against the heavy man's (sunk EYE_SINK_M back into the socket)
EYE_SINK_M = 0.12


def _interp(table, z):
    zs, vs = zip(*table)
    return np.interp(z, zs, vs)


def sculpt(V, p0):
    """The retargeted body (design scale) made a titan's (see GIRTH, TRUNK_X/Y and the mounds below); returns design
    scale. Each bone moves its share of a vertex; the shares are the 23 bones' folded weights."""
    r = p0.rest
    g23 = pr.fold_weights(p0.groups53())
    out = np.zeros_like(V)
    tot = np.zeros(len(V))
    zm = V[:, 2] * F
    # the spine's line (x 0, y between its joints) for the trunk's scale
    spine_pts = np.array([r.head[b] for b in ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head")])
    order = np.argsort(spine_pts[:, 2])
    sy = np.interp(V[:, 2], spine_pts[order, 2], spine_pts[order, 1])
    for b, w in g23.items():
        sel = w > 0
        if not sel.any():
            continue
        P = V[sel]
        base = b.rsplit("_", 1)[0] if b.endswith(("_l", "_r")) else b
        if b in ("pelvis", "spine_01", "spine_02", "spine_03", "Root"):
            kx = _interp(TRUNK_X, zm[sel])
            ky = _interp(TRUNK_Y, zm[sel])
            Q = P.copy()
            Q[:, 0] = P[:, 0] * kx
            Q[:, 1] = sy[sel] + (P[:, 1] - sy[sel]) * ky
        elif b == "head":
            Q = r.head["head"] + (P - r.head["head"]) * HEAD_SCALE
        elif base in GIRTH:
            h, tl = r.head[b], r.tail[b]
            L = max(np.linalg.norm(tl - h), 1e-9)
            d = (tl - h) / L
            s = (P - h) @ d
            t = np.clip(s / L, 0.0, 1.0)
            axis = h + np.outer(s, d)
            k = GIRTH[base](t)
            if base == "hand":
                Q = h + (P - h) * k[:, None]           # the hand scaled whole about the wrist (its finger joints too)
            else:
                Q = axis + (P - axis) * k[:, None]
        else:
            Q = P
        out[sel] += w[sel, None] * Q
        tot[sel] += w[sel]
    out = out / np.maximum(tot, 1e-9)[:, None]
    return out


def smooth_field(values, T, it):
    """Per-vertex values averaged with their mesh neighbours ``it`` times."""
    u, _c = sb.edges_of(T)
    n = len(values)
    deg = np.zeros(n)
    np.add.at(deg, u[:, 0], 1.0)
    np.add.at(deg, u[:, 1], 1.0)
    v = np.asarray(values, np.float64).copy()
    for _ in range(it):
        acc = v.copy()
        np.add.at(acc, u[:, 0], v[u[:, 1]])
        np.add.at(acc, u[:, 1], v[u[:, 0]])
        v = acc / (1.0 + deg)
    return v


HOLLOW_AT_Z = 24.9                 # the heart's height (model metres; F2's HEART_AT)
HOLLOW_DEPTH_M = 0.95
HOLLOW_R = (0.6, 1.75)             # full depth within, nothing beyond (metres from the heart's line)


def hollow_share(x, y, z):
    r = np.sqrt(x * x + (z - HOLLOW_AT_Z) ** 2)
    return (1.0 - sstep(r, HOLLOW_R[0], HOLLOW_R[1])) * sstep(-y, 1.5, 2.8)


def mounds(V, T, p0):
    """The masses no girth gives (model metres along the normal): the trapezius rising from the shoulders to the
    ears, the hunch of the upper back, the brow ridge, the beard's stone."""
    import people_outfit as po
    Vm = V * F
    Nrm = po.vertex_normals(Vm, T)
    r = p0.rest
    m = p0.bd.masks
    x, y, z = Vm[:, 0], Vm[:, 1], Vm[:, 2]
    off = np.zeros(len(V))
    sh = r.head["upperarm_l"] * F
    nk = r.head["neck_01"] * F
    # the trapezius: between the neck and the shoulder, from the collar to under the ears, behind the clavicle
    ax = np.abs(x)
    trap = _bump(ax, 0.55 * sh[0], 0.32 * sh[0]) * _bump(z, nk[2] - 0.6, 1.4) * sstep(y, -1.6, 0.4)
    off += 0.95 * trap * (1.0 - np.clip(m["m_head"], 0, 1))
    # the hunch: the mass of the upper back behind the shoulder blades
    hunch = _bump(z, 27.0, 2.2) * sstep(y, 0.4, 1.8) * _bump(x, 0.0, 3.6)
    off += 0.55 * hunch
    # the breast's two great slabs of muscle (the slab and the heart sit between them)
    pec = _bump(z, 26.2, 1.3) * sstep(-y, 1.2, 2.6) * (_bump(x, 1.9, 1.3) + _bump(x, -1.9, 1.3))
    off += 0.25 * pec
    # the hollow his heart sits in, under the breaststone: a socket sunk into the breast between the two slabs
    off -= HOLLOW_DEPTH_M * hollow_share(x, y, z)
    # the brow ridge over the sockets (the mask's edge softened over the mesh)
    brow = smooth_field(np.clip(m["m_brow"], 0, 1), T, 8)
    off += 0.38 * sstep(brow, 0.05, 0.6)
    out = Vm + Nrm * off[:, None]
    return out / F


# ======================================================================================================================
# the stone hide: its height field (model metres over the rest surface)
# ======================================================================================================================
def _hash3(i, j, k, seed):
    h = (i * 73856093) ^ (j * 19349663) ^ (k * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    h = h ^ (h >> 16)
    return h


def worley(P, cell, seed):
    """(F1, F2, cell id) of points P (n, 3) over a jittered lattice of ``cell`` metres."""
    Q = np.asarray(P, np.float64) / cell
    base = np.floor(Q).astype(np.int64)
    f1 = np.full(len(Q), 9.0)
    f2 = np.full(len(Q), 9.0)
    cid = np.zeros(len(Q), np.int64)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = base + np.array([dx, dy, dz])
                h = _hash3(c[:, 0], c[:, 1], c[:, 2], seed)
                jit = np.stack([((h >> s) & 0x3FF) / 1023.0 for s in (0, 10, 20)], axis=1)
                fp = c + 0.15 + 0.7 * jit
                d = np.linalg.norm(Q - fp, axis=1)
                closer = d < f1
                f2 = np.where(closer, f1, np.minimum(f2, d))
                cid = np.where(closer, h & 0xFFFFFF, cid)
                f1 = np.where(closer, d, f1)
    return f1 * cell, f2 * cell, cid


def vnoise(P, scale, seed):
    import people_bake as pbk
    return pbk.vnoise(P, scale, seed)


def fbm(P, scale, seed, octaves=3):
    import people_bake as pbk
    return pbk.fbm(P, scale, seed, octaves)


STRATA_DIR = unit([0.18, 0.12, 1.0])
SEAM_WIDE = dict(cell=5.2, width=0.15, depth=0.4, bulge=0.14)
SEAM_FINE = dict(cell=1.5, width=0.045, depth=0.055, bulge=0.02)


def hide_fields(P, calm=None):
    """The hide at rest points P (model metres): {"big": the height the geometry takes, "fine": the height only the
    normal map carries, "seam": 0..1 how deep in a seam (wide or fine), "strata": the bedding's phase, "cell": the
    slab's id (its tone)}. ``calm`` (n,) 0..1 softens it (the face, the hands)."""
    P = np.asarray(P, np.float64)
    calm = np.zeros(len(P)) if calm is None else calm
    # a little warp so the seams wander like the cracks in a weathered boulder, not a lattice's
    warp = np.stack([fbm(P + 11.0 * k, 0.16, 401 + k, 3) - 0.5 for k in range(3)], axis=1) * 3.2
    Pw = P + warp
    f1, f2, cid = worley(Pw, SEAM_WIDE["cell"], 911)
    edge = f2 - f1
    # a seam runs out here and there (a crack, not a tile's grout): its presence by a slow noise
    present = sstep(fbm(P, 0.11, 431, 2), 0.36, 0.52)
    wide = (1.0 - sstep(edge, 0.0, SEAM_WIDE["width"] * (0.6 + 0.8 * vnoise(P, 0.5, 432)))) * present
    bulge = sstep(edge, 0.0, SEAM_WIDE["cell"] * 0.45)
    g1, g2, _cid2 = worley(P + warp * 1.7 + 3.3, SEAM_FINE["cell"], 977)
    e2 = g2 - g1
    fine = (1.0 - sstep(e2, 0.0, SEAM_FINE["width"])) * sstep(vnoise(P, 0.45, 41), 0.42, 0.62)
    # strata: bedding planes across the slabs, stepping (a terrace's profile), stronger where a noise says so
    ph = (P @ STRATA_DIR) / 0.62 + 0.6 * fbm(P, 0.15, 77, 2)
    frac = ph - np.floor(ph)
    step = sstep(frac, 0.0, 0.18) - frac * 0.35
    strata_amt = sstep(fbm(P, 0.09, 88, 2), 0.42, 0.62)
    grain = fbm(P, 2.2, 55, 3) - 0.5
    pits = sstep(vnoise(P, 3.1, 66), 0.78, 0.95)
    k = 1.0 - 0.75 * calm
    big = (SEAM_WIDE["bulge"] * bulge - SEAM_WIDE["depth"] * wide) * (1.0 - 0.55 * calm)
    fine_h = (SEAM_FINE["bulge"] * sstep(e2, 0.0, 0.45) - SEAM_FINE["depth"] * fine + 0.045 * step * strata_amt
              + 0.03 * grain - 0.035 * pits) * k
    return {"big": big, "fine": fine_h, "seam": np.clip(np.maximum(wide, 0.7 * fine), 0.0, 1.0),
            "wide": wide, "strata": frac * strata_amt, "cell": cid, "grain": grain}




# ======================================================================================================================
# the finger bones: the people's rest hands (curled) carried onto his skeleton
# ======================================================================================================================
def finger_rest(ph, p0):
    """{finger bone: (head, 3x3 rotation (armature space, Blender's bone axes), length)} model metres: the heavy
    body's finger bones in its rest hands' curl (the mesh's fingers are curled so), carried onto p0's hands."""
    import clips
    import people_body as pbody
    pose = clips.Pose(ph.rest)
    for s in ("l", "r"):
        pose.ops(pbody.hand_rest_spec(ph.rest, s))
    pose.solve()
    out = {}
    k = GIRTH["hand"](0.0)
    for b in FINGER_BONES:
        hand = "hand_" + b[-1]
        A = pose.D[b] @ ph.rest.R0[b]
        M = p0.rest.R0[hand] @ ph.rest.R0[hand].T
        h0 = retarget_points(pose.P[b][None, :], hand, ph, p0)[0]
        hh = p0.rest.head[hand]
        h0 = hh + (h0 - hh) * k
        length = float(np.linalg.norm(ph.rest.tail[b] - ph.rest.head[b])) * k
        out[b] = (h0 * F, M @ A, length * F)
    return out


def export_weights(groups53):
    """{bone of BONES: (n,)}: the 53 bones' weights with the fingers kept and every other bone folded (pr.fold_bone)."""
    out = {}
    for b, w in groups53.items():
        k = b if b in FINGER_BONES else pr.fold_bone(b)
        out[k] = out[k] + w if k in out else np.asarray(w, np.float64).copy()
    return out


def top4(groups, n):
    W = np.zeros((n, len(BONES)))
    for b, w in groups.items():
        W[:, BONES.index(b)] += w
    idx = np.argsort(-W, axis=1, kind="stable")[:, :4]
    w4 = np.take_along_axis(W, idx, axis=1)
    s = w4.sum(axis=1, keepdims=True)
    w4 = np.where(s > 0, w4 / np.maximum(s, 1e-12), np.array([1.0, 0.0, 0.0, 0.0]))
    idx = np.where(s > 0, idx, BONES.index("pelvis"))
    return idx, w4


# ======================================================================================================================
# the high mesh and the game mesh
# ======================================================================================================================
def subdivided(Vm, quads, quv, levels):
    """(V, T, corner uv (m, 3, 2)) of the quad mesh subdivided ``levels`` times (Blender's Catmull-Clark)."""
    import bpy
    me = bpy.data.meshes.new("wb_high")
    me.from_pydata(np.asarray(Vm, np.float64).tolist(), [], [list(map(int, f)) for f in quads])
    me.update()
    uvl = me.uv_layers.new(name="UVMap")
    uvl.data.foreach_set("uv", np.asarray(quv, np.float32).ravel())
    ob = bpy.data.objects.new("wb_high", me)
    bpy.context.scene.collection.objects.link(ob)
    m = ob.modifiers.new("Subsurf", "SUBSURF")
    m.levels = levels
    m.render_levels = levels
    m.uv_smooth = "PRESERVE_BOUNDARIES"
    m.boundary_smooth = "ALL"
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    em = ev.to_mesh()
    em.calc_loop_triangles()
    n = len(em.vertices)
    V = np.empty(n * 3)
    em.vertices.foreach_get("co", V)
    nt = len(em.loop_triangles)
    T = np.empty(nt * 3, np.int64)
    em.loop_triangles.foreach_get("vertices", T)
    L = np.empty(nt * 3, np.int64)
    em.loop_triangles.foreach_get("loops", L)
    luv = np.empty(len(em.loops) * 2)
    em.uv_layers[0].data.foreach_get("uv", luv)
    uv = luv.reshape(-1, 2)[L].reshape(-1, 3, 2)
    ev.to_mesh_clear()
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.meshes.remove(me)
    return V.reshape(-1, 3), T.reshape(-1, 3), uv


def nearest_idw(src_P, P, values, k=4):
    """``values`` (n, ...) at src_P carried to P by the inverse distance of the nearest k."""
    from scipy.spatial import cKDTree
    d, i = cKDTree(src_P).query(P, k=k)
    w = 1.0 / np.maximum(d, 1e-6)
    w /= w.sum(axis=1, keepdims=True)
    v = np.asarray(values)[i]
    return np.einsum("nk,nk...->n...", w, v)


# ======================================================================================================================
# the rock and the iron on him (model metres; vertex colour r rock, g iron, b hide, a the ambient occlusion)
# ======================================================================================================================
ROCK = (1.0, 0.0, 0.0)
IRON = (0.0, 1.0, 0.0)
LEATHER = (0.0, 0.0, 1.0)


class Part:
    """A mesh in model metres: V, T, per-vertex kind (r, g, b), its bones' weights (filled when skinned)."""

    def __init__(self, V=None, T=None, kind=ROCK, flat=True):
        self.V = np.zeros((0, 3)) if V is None else np.asarray(V, np.float64)
        self.T = np.zeros((0, 3), np.int64) if T is None else np.asarray(T, np.int64)
        self.K = np.tile(np.asarray(kind, np.float64), (len(self.V), 1))
        self.flat = flat
        self.uv = None              # corner UVs (m, 3, 2); None: box-projected
        self.comp = np.zeros(len(self.V), np.int64)     # each vertex's block (a crag, a band, a link): rigid together

    def add(self, other):
        base = len(self.V)
        top = int(self.comp.max()) + 1 if len(self.comp) else 0
        self.V = np.concatenate([self.V, other.V])
        self.T = np.concatenate([self.T, other.T + base])
        self.K = np.concatenate([self.K, other.K])
        self.comp = np.concatenate([self.comp, other.comp + top])
        return self

    def tris(self):
        return len(self.T)


def frame_of(n, hint=(0.0, 0.0, 1.0)):
    n = unit(n)
    h = np.asarray(hint, np.float64)
    if abs(float(n @ unit(h))) > 0.95:
        h = np.array([1.0, 0.0, 0.0])
    a = unit(np.cross(h, n))
    b = np.cross(n, a)
    return a, b, n


def crag(c, n, size, rng, spin=0.0, points=26, sink=0.35, hint=(0.0, 0.0, 1.0)):
    """A faceted block of rock: the convex hull of points in an ellipsoid ``size`` (across, along the hint's way,
    out along n), its base sunk ``sink`` of its height under the surface point ``c``."""
    from scipy.spatial import ConvexHull
    a, b, nn = frame_of(n, hint)
    ca, sa = math.cos(spin), math.sin(spin)
    a, b = a * ca + b * sa, -a * sa + b * ca
    d = rng.normal(size=(points, 3))
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    d *= rng.uniform(0.78, 1.0, size=(points, 1))
    d[:, 2] = np.where(d[:, 2] < -0.2, -0.2 - 0.3 * (d[:, 2] + 0.2), d[:, 2])     # a flatter base
    sx, sy, sz = size
    P = c + nn * sz * (1.0 - sink) * 0.5 + d[:, 0:1] * a * sx * 0.5 + d[:, 1:2] * b * sy * 0.5 + d[:, 2:3] * nn * sz * 0.5
    h = ConvexHull(P)
    T = h.simplices.copy()
    cen = P.mean(axis=0)
    nr = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    flip = np.einsum("ij,ij->i", nr, P[T].mean(axis=1) - cen) < 0
    T[flip] = T[flip][:, ::-1]
    used = np.unique(T)
    remap = -np.ones(len(P), np.int64)
    remap[used] = np.arange(len(used))
    return Part(P[used], remap[T], ROCK)


def band(c, axis, radius, half_w, thick, segs=28, sides=6, wobble=0.0, rng=None, hint=(0.0, 0.0, 1.0)):
    """A band of iron round ``axis`` through ``c``: a ring of a rounded-rectangle section."""
    ax = unit(axis)
    u, w, _ = frame_of(ax, hint)
    V, T = [], []
    ph_s = [2.0 * math.pi * s / sides for s in range(sides)]
    for i in range(segs):
        th = 2.0 * math.pi * i / segs
        rdir = math.cos(th) * u + math.sin(th) * w
        r = radius * (1.0 + (wobble * float(rng.uniform(-1, 1)) if rng is not None and wobble else 0.0))
        for ph in ph_s:
            # a squashed round section: thick out, half_w along the axis
            V.append(c + rdir * (r + thick * 0.5 * (1.0 + math.cos(ph))) + ax * half_w * math.sin(ph))
    for i in range(segs):
        for s in range(sides):
            a0, b0 = i * sides + s, i * sides + (s + 1) % sides
            a1, b1 = ((i + 1) % segs) * sides + s, ((i + 1) % segs) * sides + (s + 1) % sides
            T += [(a0, a1, b1), (a0, b1, b0)]
    V, T = np.asarray(V), np.asarray(T, np.int64)
    nr = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    cc = V[T].mean(axis=1) - c
    mid = cc - ax * (cc @ ax)[:, None]
    ring = unit(mid) * radius
    if float(np.einsum("ij,ij->i", nr, cc - ring).sum()) < 0:
        T = T[:, ::-1]
    return Part(V, T, IRON, flat=False)


def links(points, size=1.0, wire=0.16, broken_last=False):
    """Chain links along a polyline (one a pitch), each turned a quarter from the last."""
    sb.F = 1.0
    saved = dict(sb.LINK)
    sb.LINK.update(length=0.95 * size, width=0.58 * size, wire=wire, segs=8, sides=4)
    try:
        pts = np.asarray(points, np.float64)
        seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
        total = float(seg.sum())
        pitch = sb.LINK["length"] - 2.0 * wire * 1.15
        count = max(int(total / pitch), 1)
        cum = np.concatenate([[0.0], np.cumsum(seg)])
        out = Part(kind=IRON)
        prev_side = None
        for i in range(count):
            s_ = (i + 0.5) * pitch
            j = min(int(np.searchsorted(cum, s_) - 1), len(seg) - 1)
            j = max(j, 0)
            t = (s_ - cum[j]) / max(seg[j], 1e-9)
            c = pts[j] + (pts[j + 1] - pts[j]) * t
            along = unit(pts[j + 1] - pts[j])
            side = unit(np.cross(along, [0.0, 0.0, 1.0] if abs(along[2]) < 0.9 else [1.0, 0.0, 0.0]))
            if prev_side is not None and i % 2 == 1:
                side = np.cross(along, side)
            prev_side = side
            V, T = sb.link_mesh(c, along, side, broken=(broken_last and i == count - 1))
            out.add(Part(V, T, IRON, flat=False))
        return out
    finally:
        sb.LINK.clear()
        sb.LINK.update(saved)


def tube_part(path, radii, segs, kind=ROCK, frame0=None):
    V, T, _r, _a = sb.tube(np.asarray(path), np.asarray(radii), segs, close=(True, True), frame0=frame0)
    return Part(V, T, kind, flat=False)


class Surface:
    """The body's surface (model metres) for placing things on it."""

    def __init__(self, V, T):
        from mathutils.bvhtree import BVHTree
        self.V, self.T = V, T
        self.tree = BVHTree.FromPolygons([tuple(map(float, v)) for v in V], [tuple(map(int, t)) for t in T],
                                         all_triangles=True)
        import people_outfit as po
        self.N = po.vertex_normals(V, T)

    def hit(self, origin, direction, far=40.0):
        """The first surface point on the ray from ``origin`` along ``direction`` (or None)."""
        from mathutils import Vector
        h = self.tree.ray_cast(Vector(list(map(float, origin))), Vector(list(map(float, unit(direction)))), far)
        if h[0] is None:
            return None
        n = np.asarray(h[1], np.float64)
        if float(n @ unit(direction)) > 0:
            n = -n
        return np.asarray(h[0], np.float64), n

    def onto(self, p, d):
        """The surface point seen from ``p`` + 12 m along d, looking back (d points out of the body)."""
        d = unit(d)
        h = self.hit(np.asarray(p) + d * 12.0, -d, 30.0)
        if h is None:
            raise SystemExit("worldbreaker: nothing on the body from %s along %s" % (p, d))
        return h

    def radius(self, c, axis, slab=0.25, q=92.0, limit=3.4):
        """The limb's (or the neck's) radius about ``axis`` through ``c``: its surface within ``limit`` of the
        axis in a slab across it."""
        ax = unit(axis)
        Q = self.V - c
        along = Q @ ax
        d = np.linalg.norm(Q - np.outer(along, ax), axis=1)
        sel = (np.abs(along) < slab) & (d < limit)
        if sel.sum() < 6:
            raise SystemExit("worldbreaker: no surface round %s" % (c,))
        return float(np.percentile(d[sel], q))

    def from_inside(self, p, d):
        """The surface point reached from ``p`` (inside the body) going out along d."""
        h = self.hit(np.asarray(p), unit(d), 20.0)
        if h is None:
            raise SystemExit("worldbreaker: no surface out of %s along %s" % (p, d))
        return h[0], -h[1]


def rest_point(p0, bone, model=True):
    return p0.rest.head[bone] * F if model else p0.rest.head[bone]


def crown_piece(surf, p0, rng):
    """The cleft crest of rock on his brow and the two horns out of his temples."""
    hd = rest_point(p0, "head")
    out = Part()
    # the crest: two ridges of rock along the crown of his skull from the brow back, cleft between them
    for sx in (1.0, -1.0):
        for k, (yo, zo, size) in enumerate(((-0.75, 2.45, (0.95, 1.5, 1.05)), (0.25, 2.75, (1.0, 1.6, 1.2)),
                                             (1.15, 2.35, (0.85, 1.3, 0.9)))):
            c, n = surf.onto(hd + np.array([0.5 * sx, yo, zo]), [0.35 * sx, 0.0, 1.0])
            out.add(crag(c, unit(n + np.array([0.25 * sx, 0.0, 0.3])), size, rng, spin=0.15 * sx, sink=0.45,
                         hint=(0.0, -1.0, 0.0)))
    for sx in (1.0, -1.0):
        root, n = surf.onto(hd + np.array([1.05 * sx, -0.75, 1.55]), [sx, -0.2, 0.55])
        pts = [root - n * 0.35, root + np.array([0.9 * sx, 0.25, 0.35]), root + np.array([2.0 * sx, 0.55, 1.05]),
               root + np.array([2.75 * sx, 0.35, 2.25]), root + np.array([2.85 * sx, -0.45, 3.55]),
               root + np.array([2.45 * sx, -1.45, 4.5]), root + np.array([1.85 * sx, -2.35, 4.95])]
        pts = np.asarray(pts)
        k = len(pts)
        segs = 10
        radii = np.zeros((k, segs))
        for i in range(k):
            t = i / (k - 1)
            r = 0.82 * (1.0 - t) ** 0.85 + 0.07
            for s in range(segs):
                ph = 2.0 * math.pi * s / segs
                radii[i, s] = r * (1.0 + 0.08 * math.cos(3 * ph + i) + (0.1 if i % 2 == 1 and i < k - 1 else 0.0))
        # densify the path so the horn's ridges (annulations) read
        dense = []
        for i in range(k - 1):
            for j in range(4):
                dense.append(pts[i] + (pts[i + 1] - pts[i]) * (j / 4.0))
        dense.append(pts[-1])
        dense = np.asarray(dense)
        dr = np.zeros((len(dense), segs))
        for i in range(len(dense)):
            t = i / (len(dense) - 1)
            r = 0.82 * (1.0 - t) ** 0.85 + 0.07
            ridge = 1.0 + 0.07 * (1.0 if i % 2 == 0 else -1.0) * (1.0 - t)
            for s in range(segs):
                ph = 2.0 * math.pi * s / segs
                dr[i, s] = r * ridge * (1.0 + 0.1 * math.cos(2 * ph + 0.7 * i))
        out.add(tube_part(dense, dr, segs, ROCK, frame0=[0.0, 0.0, 1.0]))
    return out


def mantle_piece(surf, p0, rng, s):
    sx = 1.0 if s == "l" else -1.0
    out = Part()
    spec = [((2.35, 0.45, 29.25), (3.2, 2.6, 2.1)), ((3.75, -0.05, 28.75), (2.6, 2.3, 1.7)),
            ((1.45, 1.05, 29.6), (2.2, 1.9, 1.7)), ((2.85, 1.55, 28.4), (2.3, 2.0, 1.5)),
            ((2.45, 0.85, 30.15), (1.5, 1.6, 1.8)), ((4.45, 0.5, 27.8), (1.9, 1.9, 1.3)),
            ((3.4, 1.9, 27.3), (1.8, 1.7, 1.2)), ((1.9, -0.6, 29.0), (1.4, 1.3, 1.0))]
    for k, (p, size) in enumerate(spec):
        q = np.array([p[0] * sx, p[1], p[2]])
        d = unit(np.array([0.35 * sx, 0.25, 1.0]))
        c, n = surf.onto(q, d)
        out.add(crag(c, n, size, rng, spin=rng.uniform(0, math.pi), sink=0.4))
    return out


def breast_piece(surf, rng, at):
    """The slab grown over the hollow of his heart: one great block over the socket's mouth (its rim's depth) and
    three lesser ones grown into his breast round it."""
    out = Part()
    rim_y = min(float(surf.onto(at + np.array([sx * (HOLLOW_R[1] + 0.25), 0.0, 0.0]), [0.0, -1.0, 0.0])[0][1])
                for sx in (1.0, -1.0))
    c = np.array([at[0], rim_y + 0.15, at[2]])
    n = unit(np.array([0.0, -1.0, 0.12]))
    out.add(crag(c, n, (5.1, 5.3, 1.7), rng, points=36, sink=0.3, hint=(0.0, 0.0, 1.0)))
    for off, size in (((1.55, 0.0, 1.25), (1.9, 1.4, 1.0)), ((-1.4, 0.0, -1.2), (1.8, 1.7, 1.0)),
                      ((-0.5, 0.0, 1.65), (1.6, 1.0, 0.9))):
        q = at + np.asarray(off)
        c2, n2 = surf.onto(q, [0.0, -1.0, 0.0])
        out.add(crag(c2 - n2 * 0.1, n2, size, rng, spin=rng.uniform(0, 3.0), sink=0.2))
    return out


def limb(p0, a, b):
    pa, pb = rest_point(p0, a), rest_point(p0, b)
    return pa, pb, unit(pb - pa), float(np.linalg.norm(pb - pa))


def shackle_piece(surf, p0, rng, s):
    knee, ankle, along, lc = limb(p0, "calf_" + s, "foot_" + s)
    sx = 1.0 if s == "l" else -1.0
    out = Part()
    for t, hw, th in ((lc - 1.25, 0.42, 0.42), (lc - 2.15, 0.24, 0.26)):
        c = knee + along * t
        r = surf.radius(c, along, 0.3) + 0.06
        out.add(band(c, along, r, hw, th, rng=rng, wobble=0.0, hint=(0.0, -1.0, 0.0)))
    front = unit(np.array([0.15 * sx, -1.0, 0.0]))
    for t, size in ((lc - 3.5, (1.5, 2.1, 1.0)), (lc - 2.7, (1.0, 1.1, 0.8))):
        c, n = surf.onto(knee + along * t, front + np.array([0.4 * sx, 0.0, 0.0]) * (t > lc - 3.0))
        out.add(crag(c, n, size, rng, spin=0.5, sink=0.3, hint=along))
    # two links left on the fetter's eye where the chain was cut
    c = knee + along * (lc - 1.25)
    r = surf.radius(c, along, 0.3)
    eye = c + unit(np.array([sx, -0.2, 0.0])) * (r + 0.55)
    out.add(links([eye, eye + np.array([0.15 * sx, -0.3, -0.9]), eye + np.array([0.3 * sx, -1.2, -1.4])], 1.0, 0.17,
                  broken_last=True))
    return out


def dressing_piece(surf, p0, rng):
    out = Part()
    # the ridge of crags down his spine and over the hunch of his back, flanked by smaller ones
    for z, size in ((21.6, 1.3), (23.1, 1.6), (24.6, 1.9), (26.1, 2.1), (27.6, 2.0), (28.9, 1.6)):
        c, n = surf.onto(np.array([0.0, 0.0, z]), [0.0, 1.0, 0.25])
        out.add(crag(c, n, (size * 1.1, size * 1.25, size * 1.0), rng, spin=rng.uniform(0, 3), sink=0.45,
                     hint=(0.0, 0.0, 1.0)))
        if 22.5 < z < 28.5:
            for sx in (1.0, -1.0):
                c2, n2 = surf.onto(np.array([sx * (1.2 + 0.25 * size), 0.0, z - 0.6]), [0.2 * sx, 1.0, 0.15])
                out.add(crag(c2, n2, (size * 0.8, size * 0.9, size * 0.65), rng, spin=rng.uniform(0, 3), sink=0.45))
    for s in ("l", "r"):
        sx = 1.0 if s == "l" else -1.0
        el, wr, along, lf = limb(p0, "lowerarm_" + s, "hand_" + s)
        out_dir = unit(np.cross(along, [0.0, -1.0, 0.0]) * sx)
        if out_dir[0] * sx < 0:
            out_dir = -out_dir
        for k in range(3):
            t = 1.7 + 1.1 * k
            c, n = surf.onto(el + along * t, out_dir + np.array([0.0, 0.3, 0.2]))
            out.add(crag(c, n, (0.95 - 0.12 * k, 1.35 - 0.15 * k, 0.75 - 0.08 * k), rng, spin=0.2, sink=0.3, hint=along))
        # the manacle: a band of the old kings' iron round the wrist, and a thinner one above it
        for t, hw, th in ((lf - 0.55, 0.42, 0.36), (lf - 1.2, 0.22, 0.22)):
            c = el + along * t
            r = surf.radius(c, along, 0.3) + 0.06
            out.add(band(c, along, r, hw, th, hint=(0.0, -1.0, 0.0)))
        if s == "r":
            c = el + along * (lf - 0.55)
            r = surf.radius(c, along, 0.3)
            hang = c + np.array([0.0, 0.0, -1.0]) * (r + 0.4)
            out.add(links([hang, hang + np.array([0.0, -0.1, -1.4]), hang + np.array([0.0, -0.4, -2.6])], 1.0, 0.16,
                          broken_last=True))
        # a crag on the outer thigh
        hip, knee, al2, lt = limb(p0, "thigh_" + s, "calf_" + s)
        c, n = surf.onto(hip + al2 * 2.6, [sx, 0.2, 0.0])
        out.add(crag(c, n, (1.3, 1.9, 0.95), rng, spin=0.1, sink=0.35, hint=al2))
    # the collar: iron round the root of his neck, a broken chain hanging down his back from it
    nk = rest_point(p0, "neck_01")
    axis = unit(rest_point(p0, "head") - nk)
    c = nk + axis * 0.05
    r = surf.radius(c, axis, 0.3, q=55, limit=2.6) + 0.05
    out.add(band(c, axis, r, 0.3, 0.28, segs=36, hint=(0.0, -1.0, 0.0)))
    back = c + np.array([0.0, 1.0, 0.0]) * (r + 0.4)
    c1, _n = surf.onto(np.array([0.0, 0.0, 27.4]), [0.0, 1.0, 0.1])
    c2, _n = surf.onto(np.array([0.0, 0.0, 25.4]), [0.0, 1.0, 0.0])
    out.add(links([back, c1 + np.array([0.2, 0.55, 0.0]), c2 + np.array([0.1, 0.5, 0.0])], 1.05, 0.19,
                  broken_last=True))
    # the chain wound twice round his waist
    for z0, dz, tilt in ((20.55, 0.0, 0.0), (19.65, 0.35, 0.3)):
        pts = []
        n_ = 30
        for k in range(n_ + 1):
            a = 2.0 * math.pi * k / n_
            z = z0 + dz * math.sin(a)
            d = np.array([math.cos(a), math.sin(a), 0.0])
            p, _nn = surf.from_inside(np.array([0.0, 0.2, z]), d)
            pts.append(p + d * 0.32)
        out.add(links(pts, 1.3, 0.21))
    return out


def wrap_piece(surf, p0, rng):
    """The rotted hide wound round his loins: an apron of ragged strips before and behind, short over the hips."""
    V, T, K = [], [], []
    n = 24
    for k in range(n):
        a0 = 2.0 * math.pi * k / n + rng.uniform(-0.04, 0.04)
        a1 = a0 + 2.0 * math.pi / n * rng.uniform(1.0, 1.3)
        mid = 0.5 * (a0 + a1)
        front = -math.sin(mid)               # -y is his front
        sideways = abs(math.cos(mid))
        bottom = 15.9 + 2.0 * sideways + rng.uniform(-0.9, 0.9) + (0.4 if front < 0 else 0.0)
        rows = 5
        base = len(V)
        for i in range(rows + 1):
            t = i / rows
            z = 20.2 + (bottom - 20.2) * t
            for a in (a0, a1):
                d = np.array([math.cos(a), math.sin(a), 0.0])
                p, _nn = surf.from_inside(np.array([0.0, 0.2, max(z, 19.6)]), d)
                flare = 0.12 + 0.75 * t * (1.0 - 0.6 * sideways)
                q = p + d * flare
                q[2] = z - (rng.uniform(0.0, 0.35) if i == rows else 0.0)
                V.append(q)
        for i in range(rows):
            a, b, c, d_ = base + 2 * i, base + 2 * i + 1, base + 2 * i + 3, base + 2 * i + 2
            T += [(a, b, c), (a, c, d_)]
    # (drawn from both faces by the game's material: the strips are seen from inside as he strides)
    return Part(np.asarray(V), np.asarray(T, np.int64), LEATHER, flat=False)


def beard_piece(surf, p0, rng, eyes_z):
    """His beard: one heavy mass of stone from under his lip down over his throat to the top of his breast, lofted in
    sections (a half-ellipse before, closed behind inside his throat), grooved into thick hanging strands that part
    and twist a little, the tip split in two."""
    def front_y(z, x=0.0):
        return float(surf.onto(np.array([x, 0.0, z]), [0.0, -1.0, 0.0])[0][1])
    nose_z = eyes_z - 0.75
    z_top = nose_z - 0.75                       # under the lower lip
    zs = np.linspace(z_top - 0.4, z_top, 9)
    chin_y = min(front_y(z) for z in zs)
    z_chin = float(zs[int(np.argmin([front_y(z) for z in zs]))])
    z_bot = z_chin - 3.6
    rows = 16
    n_front = 17
    V, T = [], []
    for i in range(rows + 1):
        t = i / rows
        z = z_top + (z_bot - z_top) * (t ** 0.9)
        ys = front_y(z)
        w = 1.3 * (1.0 - 0.86 * t ** 1.1) + 0.14
        thick = 0.06 + 1.0 * math.sin(math.pi * min(t * 1.15, 1.0) * 0.85) * (1.0 - 0.45 * t)
        yf = min(ys, chin_y + 0.4 * t) - thick
        yb = ys + 0.9
        ring = []
        for k in range(n_front):
            ph = -0.5 * math.pi + math.pi * k / (n_front - 1)
            x = w * math.sin(ph)
            groove = 1.0 - 0.26 * (0.5 + 0.5 * math.cos(11.0 * ph + 2.6 * t)) * (0.35 + 0.65 * t)
            y = yb + (yf - yb) * (math.cos(ph) ** 0.75) * groove
            # the tip parts in two
            if t > 0.75:
                y += 0.35 * (t - 0.75) / 0.25 * math.exp(-(x / 0.18) ** 2)
            ring.append((x + 0.08 * math.sin(3.0 * t + ph), y, z + 0.12 * math.sin(5.0 * ph) * t))
        for k in range(1, 4):
            x = w * (1.0 - 2.0 * k / 4.0)
            ring.append((x, yb, z))
        V.extend(ring)
    m = n_front + 3
    for i in range(rows):
        for k in range(m):
            a0, b0 = i * m + k, i * m + (k + 1) % m
            a1, b1 = a0 + m, b0 + m
            T += [(a0, a1, b1), (a0, b1, b0)]
    tip = len(V)
    V.append((0.0, chin_y + 0.4, z_bot - 0.35))
    for k in range(m):
        a0, b0 = rows * m + k, rows * m + (k + 1) % m
        T.append((a0, tip, b0))
    V = np.asarray(V, np.float64)
    T = np.asarray(T, np.int64)
    c = V.mean(axis=0)
    nr = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    if float(np.einsum("ij,ij->i", nr, V[T].mean(axis=1) - c).sum()) < 0:
        T = T[:, ::-1]
    out = Part(V, T, ROCK, flat=False)
    # the stone's bedding runs down the strands (the tile turned on its side)
    C = V[T]
    out.uv = np.stack([C[..., 2] / 1.7, C[..., 0] / 0.8], axis=-1)
    return out


def godot(p):
    """A point of his model space (Blender: +Z up, -Y his front) in the game's (Y up, +Z his front)."""
    p = np.asarray(p, np.float64)
    return [r6(p[0]), r6(p[2]), r6(-p[1])]


# ======================================================================================================================
# the bake
# ======================================================================================================================
def _iron_stain(P, rings):
    """0..1 rust run down from the iron bands (rings: (centre, axis, radius))."""
    out = np.zeros(len(P))
    for c, ax, r in rings:
        below = c[2] - P[:, 2]
        Q = P - c
        d_ax = np.linalg.norm(Q - np.outer(Q @ ax, ax), axis=1)
        near = np.exp(-((d_ax - r) / 0.35) ** 2)
        ang = np.arctan2(Q[:, 1], Q[:, 0])
        streak = sstep(vnoise(np.stack([ang * 6.0, np.zeros(len(P)), np.zeros(len(P))], 1), 1.0, 313), 0.45, 0.8)
        run = sstep(below, -0.2, 0.2) * (1.0 - sstep(below, 0.4, 2.2))
        out = np.maximum(out, near * run * streak)
    return out


def bake_atlas(out_dir, LV, LT, Luv, tan, sgn, nor, Hb, H, HN, calm_h, ao_v, rings, heart):
    """worldbreaker_albedo.png and _normal.png (ATLAS_PX) and _orm.png (ORM_PX: R ambient occlusion, G roughness,
    B the glow his wrath lights: his seams, the more the nearer his heart)."""
    import people_bake as pbk
    from scipy.spatial import cKDTree
    size = ATLAS_PX
    tri, bar = pbk.raster(Luv, size)
    filled = tri >= 0
    ys, xs = np.nonzero(filled)
    t = tri[ys, xs]
    b = bar[ys, xs]
    P = np.einsum("nk,nkj->nj", b, LV[LT[t]])
    Nl = unit(np.einsum("nk,nkj->nj", b, nor[t]))
    Tl = np.einsum("nk,nkj->nj", b, tan[t])
    Tl = unit(Tl - Nl * np.einsum("ij,ij->i", Tl, Nl)[:, None])
    Bl = np.cross(Nl, Tl) * np.sign(sgn[t, 0])[:, None]
    ao = np.clip(np.einsum("nk,nk->n", b, ao_v[LT[t]]), 0.0, 1.0)
    kd = cKDTree(H)
    d, i = kd.query(P, k=4)
    w = 1.0 / np.maximum(d, 1e-6)
    w /= w.sum(axis=1, keepdims=True)
    Nh = unit(np.einsum("nk,nkj->nj", w, HN[i]))
    Pb = np.einsum("nk,nkj->nj", w, Hb[i])            # the rest point on the unsculpted hide (the fields' domain)
    calm = np.einsum("nk,nk->n", w, calm_h[i])
    # the fine relief: the height field's gradient across the surface tilts the high mesh's normal
    a1 = unit(np.cross(Nh, np.where(np.abs(Nh[:, 2:3]) < 0.9, [[0.0, 0.0, 1.0]], [[1.0, 0.0, 0.0]])))
    a2 = np.cross(Nh, a1)
    eps = 0.035
    out = {}
    CH = 65536
    fields = {"fine": np.zeros(len(P)), "seam": np.zeros(len(P)), "wide": np.zeros(len(P)),
              "strata": np.zeros(len(P)), "cell": np.zeros(len(P), np.int64), "grain": np.zeros(len(P)),
              "g1": np.zeros(len(P)), "g2": np.zeros(len(P))}
    for s0 in range(0, len(P), CH):
        sl = slice(s0, s0 + CH)
        f0 = hide_fields(Pb[sl], calm[sl])
        f1 = hide_fields(Pb[sl] + a1[sl] * eps, calm[sl])["fine"]
        f2 = hide_fields(Pb[sl] + a2[sl] * eps, calm[sl])["fine"]
        for k in ("fine", "seam", "wide", "strata", "cell", "grain"):
            fields[k][sl] = f0[k]
        fields["g1"][sl] = (f1 - f0["fine"]) / eps
        fields["g2"][sl] = (f2 - f0["fine"]) / eps
    Nf = unit(Nh - a1 * fields["g1"][:, None] - a2 * fields["g2"][:, None])
    ts = np.stack([np.einsum("ij,ij->i", Nf, Tl), np.einsum("ij,ij->i", Nf, Bl), np.einsum("ij,ij->i", Nf, Nl)], -1)
    ts[:, 2] = np.maximum(ts[:, 2], 0.05)
    ts = unit(ts)
    # ---- the albedo (sRGB)
    seam, wide = fields["seam"], fields["wide"]
    cell = fields["cell"]
    tone = 0.94 + 0.12 * ((cell % 997) / 996.0)
    strata = fields["strata"]
    band_ = 0.97 + 0.06 * sstep(strata, 0.15, 0.6)
    grain = fields["grain"]
    base = np.array([0.325, 0.31, 0.29])         # (F3: a weathered grey that still reads against the rim's dark rock)
    col = base[None, :] * (tone * band_ * (1.0 + 0.5 * grain))[:, None]
    warm = sstep(fbm(Pb, 0.12, 501, 2), 0.45, 0.75)
    col = col * (1.0 - 0.25 * warm[:, None]) + np.array([0.46, 0.40, 0.32])[None, :] * 0.25 * warm[:, None]
    # weathering pale where the sky has worn him (what faced up at rest) and on the crests of the slabs
    up = sstep(Nh[:, 2], 0.35, 0.85)
    col = col * (1.0 - 0.32 * up[:, None]) + np.array([0.5, 0.5, 0.49])[None, :] * 0.32 * up[:, None]
    # lichen in patches over the back, the shoulders and the thighs; never in the face
    lich = sstep(fbm(Pb, 0.32, 611, 3), 0.56, 0.7) * (1.0 - calm) * sstep(Nh[:, 2], -0.4, 0.2)
    lc = np.where((fbm(Pb, 0.9, 612, 2) > 0.5)[:, None], [[0.36, 0.37, 0.25]], [[0.47, 0.48, 0.43]])
    col = col * (1.0 - 0.45 * lich[:, None]) + lc * 0.45 * lich[:, None]
    # earth on the shins and the feet
    earth = 1.0 - sstep(P[:, 2], 1.0, 7.5)
    col = col * (1.0 - 0.5 * earth[:, None]) + np.array([0.33, 0.28, 0.22])[None, :] * 0.5 * earth[:, None]
    rust = _iron_stain(P, rings)
    col = col * (1.0 - 0.5 * rust[:, None]) + np.array([0.3, 0.17, 0.09])[None, :] * 0.5 * rust[:, None]
    # the seams dark, the wide ones near black
    col *= (1.0 - 0.22 * seam)[:, None]
    col = col * (1.0 - 0.6 * wide[:, None]) + np.array([0.09, 0.085, 0.08])[None, :] * 0.6 * wide[:, None]
    # ---- the ORM
    cav = 1.0 - 0.35 * seam - 0.25 * wide
    occl = np.clip(ao * cav, 0.12, 1.0)
    rough = np.clip(0.86 + 0.06 * lich - 0.12 * rust - 0.08 * up + 0.04 * grain, 0.5, 1.0)
    near = np.exp(-np.sum((P - heart) ** 2, axis=1) / 30.0)
    glow = np.clip((0.55 * wide + 0.45 * seam * 0.6) * (0.3 + 0.7 * near), 0.0, 1.0)
    img_a = np.zeros((size, size, 3))
    img_n = np.tile([0.5, 0.5, 1.0], (size, size, 1))
    img_o = np.zeros((size, size, 3))
    img_a[ys, xs] = col
    img_n[ys, xs] = ts * 0.5 + 0.5
    img_o[ys, xs, 0] = occl
    img_o[ys, xs, 1] = rough
    img_o[ys, xs, 2] = glow
    img_a = pbk.dilate(img_a, filled)
    img_n = pbk.dilate(img_n, filled)
    img_o = pbk.dilate(img_o, filled)
    from PIL import Image
    paths = {k: os.path.join(out_dir, "%s_%s.png" % (KIND, k)) for k in ("albedo", "normal", "orm")}
    pbk.save_png(paths["albedo"], pbk.to_u8(np.clip(img_a, 0, 1)))
    pbk.save_png(paths["normal"], pbk.to_u8(np.clip(img_n, 0, 1)))
    small = Image.fromarray(pbk.to_u8(np.clip(img_o, 0, 1))).resize((ORM_PX, ORM_PX), Image.LANCZOS)
    pbk.save_png(paths["orm"], np.asarray(small))
    return {"coverage": r6(filled.mean()), "texels": int(filled.sum()), "sizes": {"albedo": size, "normal": size,
                                                                                   "orm": ORM_PX}}


def vertex_ao(V, Nrm, tree, reach, rays=24):
    """Per vertex the share of cosine rays that leave unoccluded within ``reach`` (a near hit counts whole)."""
    import people_bake as pbk
    from mathutils import Vector
    Hs = pbk.hemisphere(rays)
    out = np.ones(len(V))
    for i in range(len(V)):
        a, b_, n = frame_of(Nrm[i])
        dirs = Hs[:, 0:1] * a + Hs[:, 1:2] * b_ + Hs[:, 2:3] * n
        o = Vector((V[i] + n * 0.02).tolist())
        occ = 0.0
        for d in dirs:
            h = tree.ray_cast(o, Vector(d.tolist()), reach)
            if h[0] is not None:
                occ += 1.0 - h[3] / reach
        out[i] = 1.0 - occ / rays
    return out


# ======================================================================================================================
# the skeleton and the meshes
# ======================================================================================================================
def export_rig(p0, fingers, coll):
    """The 23 bones exactly as the Stormcaller's (brute.export_rig of the same person) and the 30 finger bones."""
    import bpy
    arm = br.export_rig(p0, p0, KIND + "_rig", coll, F)
    vl = bpy.context.view_layer
    for o in vl.objects:
        o.select_set(False)
    vl.objects.active = arm
    arm.select_set(True)
    from mathutils import Matrix
    bpy.ops.object.mode_set(mode="EDIT")
    for b in FINGER_BONES:
        head, R, length = fingers[b]
        eb = arm.data.edit_bones.new(b)
        eb.head = (0.0, 0.0, 0.0)
        eb.tail = (0.0, float(length), 0.0)
        M = Matrix([list(map(float, R[0])), list(map(float, R[1])), list(map(float, R[2]))]).to_4x4()
        M.translation = tuple(map(float, head))
        eb.matrix = M
        eb.use_deform = True
    for b in FINGER_BONES:
        f, k, s = b.rsplit("_", 2)
        parent = "hand_" + s if k == "01" else "%s_%02d_%s" % (f, int(k) - 1, s)
        arm.data.edit_bones[b].parent = arm.data.edit_bones[parent]
        arm.data.edit_bones[b].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return arm


def skinned(name, V, T, uv, groups, arm, coll, mat, colors=None, flat=False):
    import people_outfit as po
    ob = po.mesh_object(name, V, T, None, uv, coll)
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    idx, w4 = top4(groups, len(V))
    for b in BONES:
        ob.vertex_groups.new(name=b)
    for j in range(4):
        for bi in np.unique(idx[:, j]):
            sel = np.nonzero((idx[:, j] == bi) & (w4[:, j] > 0.0))[0]
            for vi, wv in zip(sel.tolist(), w4[sel, j].tolist()):
                ob.vertex_groups[int(bi)].add([vi], float(wv), "REPLACE")
    ob.parent = arm
    m = ob.modifiers.new("Armature", "ARMATURE")
    m.object = arm
    if colors is not None:
        ca = ob.data.color_attributes.new("Color", "BYTE_COLOR", "POINT")
        ca.data.foreach_set("color", np.asarray(colors, np.float32).ravel())
    if flat:
        ob.data.set_sharp_from_angle(angle=math.radians(30.0))
    return ob


PLATES = ("crown", "mantle_l", "mantle_r", "breaststone", "shackle_l", "shackle_r")
PLATE_BONE = {"crown": "head", "mantle_l": "spine_03", "mantle_r": "spine_03", "breaststone": "spine_03",
              "shackle_l": "calf_l", "shackle_r": "calf_r"}
GEAR = ("beard", "dressing", "wrap", "eyes")
PIECE_BUDGET = {"crown": 1400, "mantle_l": 700, "mantle_r": 700, "breaststone": 500, "shackle_l": 1400,
                "shackle_r": 1400, "beard": 700, "dressing": 13000, "wrap": 400, "eyes": 600}


def build(out_dir, work_dir):
    import bpy
    import people_outfit as po
    from mathutils.bvhtree import BVHTree
    t0 = time.time()
    times = {}

    def lap(k):
        times[k] = round(time.time() - t0 - sum(times.values()), 1)
        log("%s: %.1f s" % (k, times[k]))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    # ---- the body (design scale), then model metres. (Not Stoneback's clenched free hand, which the Stormcaller's
    # build installs: the rest hands' curl moves no joint, so the skeleton is the Stormcaller's either way, and his
    # hands rest relaxed alike - the game closes them.)
    p0 = br.brute_person(sc.VARIANT)
    if not p0.bd.masks:
        p0.bd.compute_masks(p0.weights)
    m = p0.bd.masks
    ph = br.brute_person(HEAVY)
    fingers = finger_rest(ph, p0)
    V = sculpt(retarget(ph, p0), p0)
    _x, faces, fuv = p0.bd.group("body")
    keep = ~np.all(m["m_mouth_inside"][faces] > 0.5, axis=1)
    faces, fuv = faces[keep], fuv[keep]
    T = po.triangulate(faces)
    V = mounds(V, T, p0)
    Vm = V * F
    g53 = p0.groups53()
    gexp = export_weights(g53)
    face = np.clip(m["m_head"], 0, 1) * (1.0 - 0.55 * np.clip(m["m_scalp"], 0, 1))
    calm = np.clip(smooth_field(np.maximum(face * 0.62, np.clip(m["m_hand"], 0, 1) * 0.5), T, 4), 0.0, 1.0)
    lap("body")
    # ---- the high mesh: subdivided, the hide's wide seams and slabs cut into it
    quv = np.asarray(p0.bd.bm.uvs)[fuv]
    Hb, HT, Huv = subdivided(Vm, faces, quv, HIGH_SUBDIV)
    calm_h = np.clip(nearest_idw(Vm, Hb, calm), 0.0, 1.0)
    Hn = po.vertex_normals(Hb, HT)
    big = np.zeros(len(Hb))
    for s0 in range(0, len(Hb), 65536):
        big[s0:s0 + 65536] = hide_fields(Hb[s0:s0 + 65536], calm_h[s0:s0 + 65536])["big"]
    H = Hb + Hn * big[:, None]
    HN = po.vertex_normals(H, HT)
    lap("high")
    # ---- the game mesh: the high mesh collapsed (more kept in the face and the hands), its weights from the body
    detail = np.clip(calm_h * 1.1, 0.0, 1.0)
    LV, LT, _lm, Luv = po.decimate(H, HT, np.zeros(len(HT), np.int64), BODY_TRIS, "_wb_low", uv=Huv, detail=detail)
    base = po.Piece("base", Vm, T, np.zeros(len(T), np.int64), {}, np.arange(len(Vm)))
    tri, bary, _off = po.correspond(base, LV)
    lgroups = {b: po.interpolate(w, T, tri, bary) for b, w in gexp.items()}
    lap("low")
    # ---- what is on him
    surf = Surface(LV, LT)
    hd_bone = rest_point(p0, "head")
    c, n = surf.onto(np.array([0.0, 0.0, HOLLOW_AT_Z]), [0.0, -1.0, 0.0])
    heart = c + n * 0.45                          # in the hollow, its crystals reaching to the rim
    parts = {"crown": crown_piece(surf, p0, np.random.default_rng(101)),
             "mantle_l": mantle_piece(surf, p0, np.random.default_rng(201), "l"),
             "mantle_r": mantle_piece(surf, p0, np.random.default_rng(221), "r"),
             "breaststone": breast_piece(surf, np.random.default_rng(301), np.array([0.0, 0.0, 25.1])),
             "shackle_l": shackle_piece(surf, p0, np.random.default_rng(401), "l"),
             "shackle_r": shackle_piece(surf, p0, np.random.default_rng(411), "r"),
             "beard": None,
             "dressing": dressing_piece(surf, p0, np.random.default_rng(11)),
             "wrap": wrap_piece(surf, p0, np.random.default_rng(77))}
    eyes = po.eye_piece(ph)
    EV = retarget_points(eyes.V, "head", ph, p0)
    EV = p0.rest.head["head"] + (EV - p0.rest.head["head"]) * HEAD_SCALE
    # each eye smaller and sunk back into its socket under the brow (faint points of light, not a man's eyes)
    for sg in (1.0, -1.0):
        sel = EV[:, 0] * sg > 0
        c_ = EV[sel].mean(axis=0)
        EV[sel] = c_ + (EV[sel] - c_) * EYE_SCALE + np.array([0.0, EYE_SINK_M / F, 0.0])
    parts["eyes"] = Part(EV * F, eyes.T, ROCK, flat=False)
    parts["beard"] = beard_piece(surf, p0, np.random.default_rng(701), float(EV[:, 2].mean() * F))
    for name, p in parts.items():
        if p.tris() > PIECE_BUDGET[name]:
            raise SystemExit("worldbreaker: %s has %d triangles, over %d" % (name, p.tris(), PIECE_BUDGET[name]))
    log("pieces: " + ", ".join("%s %d" % (k, p.tris()) for k, p in parts.items()))
    # the iron's rings for the rust's runs (centre, axis, radius) read back from the bands' vertices
    rings = []
    for s in ("l", "r"):
        el, wr, along, lf = limb(p0, "lowerarm_" + s, "hand_" + s)
        cc = el + along * (lf - 0.55)
        rings.append((cc, along, surf.radius(cc, along, 0.3)))
        kn, an, al2, lc = limb(p0, "calf_" + s, "foot_" + s)
        cc = kn + al2 * (lc - 1.25)
        rings.append((cc, al2, surf.radius(cc, al2, 0.3)))
    nk = rest_point(p0, "neck_01")
    rings.append((nk, unit(np.array([0.0, 0.18, 1.0])), surf.radius(nk, [0.0, 0.18, 1.0], 0.3, q=80, limit=3.0)))
    lap("pieces")
    # ---- the ambient occlusion: the body's and the pieces' vertices against all of him
    allV = [LV] + [p.V for p in parts.values()]
    allT, off = [], 0
    for v_, t_ in zip(allV, [LT] + [p.T for p in parts.values()]):
        allT.append(t_ + off)
        off += len(v_)
    AV, AT = np.concatenate(allV), np.concatenate(allT)
    tree = BVHTree.FromPolygons([tuple(map(float, v)) for v in AV], [tuple(map(int, t)) for t in AT],
                                all_triangles=True)
    LN = po.vertex_normals(LV, LT)
    ao_body = vertex_ao(LV, LN, tree, 3.2, 24)
    piece_ao = {}
    for name, p in parts.items():
        pn = po.vertex_normals(p.V, p.T)
        piece_ao[name] = vertex_ao(p.V, pn, tree, 2.0, 12)
    lap("ao")
    # ---- the atlas
    tan, sgn, nor = po.tangents(LV, LT, Luv)
    os.makedirs(out_dir, exist_ok=True)
    bake_info = bake_atlas(out_dir, LV, LT, Luv, tan, sgn, nor, Hb, H, HN, calm_h, ao_body, rings, heart)
    lap("bake")
    # ---- the skeleton and the meshes
    coll = bpy.data.collections.new("Kind_" + KIND)
    bpy.context.scene.collection.children.link(coll)
    arm = export_rig(p0, fingers, coll)
    mat_body = bpy.data.materials.new("worldbreaker_hide")
    mat_rock = bpy.data.materials.new("worldbreaker_rock")
    body = skinned(KIND, LV, LT, Luv, lgroups, arm, coll, mat_body)
    exported = [arm, body]
    kd_low = None
    from scipy.spatial import cKDTree
    kd_low = cKDTree(LV)
    piece_info = {}
    for name in PLATES + GEAR:
        p = parts[name]
        if name in PLATE_BONE:
            groups = {PLATE_BONE[name]: np.ones(len(p.V))}
        elif name in ("beard", "eyes"):
            groups = {"head": np.ones(len(p.V))}
        elif name == "wrap":
            d, i = kd_low.query(p.V, k=8)
            w = 1.0 / np.maximum(d, 1e-3) ** 2
            w /= w.sum(axis=1, keepdims=True)
            groups = {b: np.einsum("nk,nk->n", w, lw[i]) for b, lw in lgroups.items()}
        else:
            # each block rigid: the body's weights where it touches him (the body vertex nearest any of its own)
            ncomp = int(p.comp.max()) + 1
            d, i = kd_low.query(p.V)
            touch = np.zeros(ncomp, np.int64)
            for c in range(ncomp):
                sel = np.nonzero(p.comp == c)[0]
                touch[c] = i[sel[np.argmin(d[sel])]]
            groups = {b: lw[touch][p.comp] for b, lw in lgroups.items()}
        uv = p.uv if p.uv is not None else sb.box_uv(p.V, p.T, STONE_TILE_M)
        col = np.concatenate([p.K, piece_ao[name][:, None]], axis=1)
        o = skinned(name, p.V, p.T, uv, groups, arm, coll, mat_rock, colors=col, flat=p.flat and name != "eyes")
        exported.append(o)
        cen = p.V.mean(axis=0)
        piece_info[name] = {"node": name, "tris": p.tris(), "plate": name in PLATES,
                            "bone": PLATE_BONE.get(name, "head" if name in ("beard", "eyes") else "skinned"),
                            "centre": godot(cen)}
    path = os.path.join(out_dir, KIND + ".glb")
    sb.export_glb(path, exported)
    lap("export")
    # ---- the facts the game reads
    joints = {b: godot(p0.rest.head[b] * F) for b in pr.BONES}
    ref = json.load(open(os.path.join(KIT, "..", "..", "..", "assets", "creatures", "manifest.json"), encoding="utf-8"))
    storm = ref["stormcaller"]["variants"]["stormcaller"]["joints"]
    worst = max(float(np.linalg.norm(p0.rest.head[b] * F - np.asarray(storm[b]))) for b in pr.BONES)
    if worst > 1e-4:
        raise SystemExit("worldbreaker: his skeleton is not the Stormcaller's (%.6f m off)" % worst)
    palms = {}
    import clips
    for s in ("l", "r"):
        nrm, across = clips.hand_frame(ph.rest, s)
        M = p0.rest.R0["hand_" + s] @ ph.rest.R0["hand_" + s].T
        palms[s] = {"palm": godot(M @ nrm), "across": godot(M @ across)}
    eye_c = [godot(EV[EV[:, 0] * sg > 0].mean(axis=0) * F) for sg in (1.0, -1.0)]
    info = {"kind": KIND, "frame_height_m": FRAME_M, "game_height_m": GAME_HEIGHT_M, "times": times,
            "body": {"tris": int(len(LT)), "verts": int(len(LV)), "high_tris": int(len(HT)),
                     "height_m": r6(LV[:, 2].max()), "budget": BODY_TRIS},
            "bake": bake_info, "pieces": piece_info, "plates": list(PLATES), "gear": list(GEAR),
            "bones": list(BONES), "finger_bones": list(FINGER_BONES), "joints": joints,
            "skeleton_vs_stormcaller_m": r6(worst), "hands": palms, "heart_at": godot(heart),
            "breast_at": godot(surf.onto(np.array([0.0, 0.0, 25.35]), [0.0, -1.0, 0.0])[0]),
            "eyes": eye_c, "glb_bytes": os.path.getsize(path), "rock_tile_m": STONE_TILE_M,
            "tris_total": int(len(LT) + sum(p.tris() for p in parts.values())),
            "used_by": ["enemy.worldbreaker (F3: WorldbreakerModel, WorldbreakerRig)", "tools/f1_stills.gd"]}
    info["seconds"] = round(time.time() - t0, 1)
    if work_dir:
        os.makedirs(work_dir, exist_ok=True)
        with open(os.path.join(work_dir, KIND + "_info.json"), "w", encoding="utf-8") as fh:
            json.dump(info, fh, indent=1, sort_keys=True)
    log("%s: body %d triangles, pieces %d, %.1f s" % (KIND, len(LT), info["tris_total"] - len(LT), info["seconds"]))
    return info


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] != KIND:
        raise SystemExit("usage: worldbreaker.py worldbreaker <out dir> <work dir>")
    build(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "")
