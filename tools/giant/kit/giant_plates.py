"""The giant's plate armour (look step 1): forged plates fitted to the giant's body, modelled and baked in Blender.

    $GIANT_VENV/bin/python tools/giant/kit/giant_plates.py <giant.glb> <out dir> [<cached map dir>]

Ported from the look study's round-2 armour (its forged plates read as metal where the kit's rigid slabs read as
blocks). Every armour set the giant wears is drawn with these six parts, each set in its own finish (iron, blackened,
bronze, gilt, stone, bark, ice, verdigris, hardened leather: GiantLook.PLATE_FINISH), so the plates are modelled and
baked once:
  * a plate's outline is the zero line of its field over the giant's skin (giant.glb at stage 1, his rest pose),
    found between the vertices of the once-subdivided skin and smoothed as a curve;
  * its surface is smoothed like beaten metal and held at least its stand-off from the skin (bridging hollows);
  * a high copy, subdivided, carries dents, hammer marks, a rolled bead along the outline and dome rivets inside it;
    Cycles bakes it onto the plates' one atlas (PLATE_TEX px): a tangent-space normal map and the ambient occlusion
    (the body and the other plates too: the lames' overlaps darken), packed as RG the normal's X and Y and B the
    occlusion into plates.png (the shader rebuilds Z; one S3TC DXT1 texture);
  * each plate is solidified (THICK) and each vertex takes the bone weights of the skin under it, smoothed over the
    plate, so it moves with him.
Fixes over the study's set: the legs are covered from the hip to the toes (cuisses over the thighs' front and sides,
knee cops lying on the cuisses' and the greaves' ends, greaves closed round the calves, sabatons over the whole foot,
so no thigh, knee or toe shows between or through them), and tassets hang from the fauld over the thighs.
Every vertex also carries what the game's sliders need: COLOR.r the body region under it ((id + 0.5) / 16), COLOR.g
and .b the build weights of the skin under it (the build sliders push it as they push the skin: GiantLook), COLOR.a
1 on the trim (the brow band: the finish's accent metal) and 0 on the plate; UV2 the skin's normal under it
(octahedral, 0.5 + 0.5 e), the line the build push moves it along (its own normals point both ways through the plate).
Writes <out>/parts/Plate_<part>.glb, <out>/plates.png and <out>/plates_info.json. A <cached map dir> holding a
plates.png made from these exact inputs (build_giant.py's cache) skips the bake.
Coordinates: the fields are written in the game's frame (+Y up, +Z his front, +X his left), stage-1 metres.
"""
import json
import math
import os
import sys
import time

import bpy  # noqa: I001 (bpy first: it makes bmesh and mathutils importable)
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

THICK = 0.013          # stage-1 m: a plate's thickness (look step 2: 0.010 read as foil at its rims)
PLATE_TEX = 1024       # the atlas's size
BAKE_SAMPLES = 16
BAKE_THREADS = int(os.environ.get("BAKE_THREADS", "2"))
TRI_AREA_M2 = 0.0011   # stage-1 m2: about one game triangle to this much plate (before the solidify's back face)
SEED = 7

# the parts (one glTF each) and the plates they are made of; the slot and the skin regions they close (the skin sinks
# under them: GiantLook's hidden regions) per part
PARTS = {
    "helm": {"plates": ["helm", "brow_band", "nasal"], "layer": 3, "covers": []},
    "cuirass": {"plates": ["breastplate", "backplate", "lame_0", "lame_1", "lame_2"], "layer": 2, "covers": []},
    "tassets": {"plates": ["tasset_l0", "tasset_l1", "tasset_r0", "tasset_r1"], "layer": 1, "covers": []},
    "pauldrons": {"plates": ["pauldron_%s%d" % (s, k) for s in "lr" for k in range(3)], "layer": 2, "covers": []},
    "vambraces": {"plates": ["vambrace_l", "elbow_l", "vambrace_r", "elbow_r"], "layer": 1, "covers": []},
    "legs": {"plates": ["%s_%s" % (p, s) for s in "lr" for p in ("cuisse", "knee", "greave", "sabaton")], "layer": 1,
             "covers": [13, 14]},
}
PART_ORDER = tuple(PARTS)

# The armour sets' pieces as the game's index names them (data/armour/*.json look.meshes): mesh id -> (the part it
# draws, its finish, its colour). The finishes (GiantLook.PLATE_FINISH): metal (iron, steel, blackened, bronze, gilt,
# verdigris by colour), leather (boiled hide), stone (cut stone), bark, ice. One part file serves every set.
FINISH_COLOURS = {"iron": "#868a91", "blackened": "#3a3836", "bronze": "#9a6a3a", "gilt": "#a87842",
                  "verdigris": "#6f8673", "hide": "#6b4a2c", "ogre_hide": "#5d4030", "quarry": "#7f796d",
                  "bastion": "#7d786d", "bark": "#5e4c3a", "ice": "#a9bfd0"}
LOOK_SETS = {
    # set: (finish, colour key, {piece: part})
    "iron": ("metal", "iron", {"brim": "helm", "breastplate": "cuirass", "tassets": "tassets", "greaves": "legs"}),
    "hide": ("leather", "hide", {"plates": "pauldrons", "arm_plates": "vambraces", "tassets": "tassets"}),
    "kingsfall": ("metal", "gilt", {"helm": "helm", "cuirass": "cuirass"}),
    "kingsfall_hide": ("leather", "ogre_hide", {"tassets": "tassets", "bracers": "vambraces"}),
    "quarry": ("stone", "quarry", {"pauldrons": "pauldrons", "bracers": "vambraces", "greaves": "legs"}),
    "bastion": ("stone", "bastion", {"helm": "helm", "cuirass": "cuirass", "tassets": "tassets",
                                    "pauldrons": "pauldrons", "bracers": "vambraces", "greaves": "legs"}),
    "warden": ("bark", "bark", {"mantle": "pauldrons", "bracers": "vambraces", "greaves": "legs"}),
    "frost": ("ice", "ice", {"crown": "helm", "cuirass": "cuirass", "tassets": "tassets", "pauldrons": "pauldrons",
                             "bracers": "vambraces", "greaves": "legs"}),
    "storm": ("metal", "verdigris", {"crown": "helm", "cuirass": "cuirass", "tassets": "tassets",
                                     "pauldrons": "pauldrons", "bracers": "vambraces", "greaves": "legs"}),
    "cinder": ("metal", "blackened", {"helm": "helm", "pauldrons": "pauldrons", "vambraces": "vambraces",
                                      "greaves": "legs"}),
    "fetter": ("metal", "blackened", {"vambraces": "vambraces", "greaves": "legs"}),
    "hollow": ("metal", "blackened", {"pauldrons": "pauldrons", "vambraces": "vambraces", "greaves": "legs"}),
    "hollow_bronze": ("metal", "bronze", {"helm": "helm"}),
}


def looks():
    out = {}
    for set_id, (finish, colour, pieces) in LOOK_SETS.items():
        stem = set_id.split("_")[0]
        for piece, part in pieces.items():
            out["Armour_%s_%s" % (stem, piece)] = {"part": part, "finish": finish, "color": FINISH_COLOURS[colour]}
    return dict(sorted(out.items()))


def log(*a):
    print("[giant_plates]", *a, flush=True)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def to_game(P):
    return np.stack([P[:, 0], P[:, 2], -P[:, 1]], -1)


def to_blender(G):
    return np.stack([G[:, 0], -G[:, 2], G[:, 1]], -1)


def octa(n):
    """Unit vectors (n, 3) -> octahedral (n, 2) in -1..1."""
    n = n / (np.abs(n).sum(1, keepdims=True) + 1e-12)
    out = n[:, :2].copy()
    neg = n[:, 2] < 0.0
    sx = np.where(n[neg, 0] >= 0.0, 1.0, -1.0)
    sy = np.where(n[neg, 1] >= 0.0, 1.0, -1.0)
    out[neg, 0] = (1.0 - np.abs(n[neg, 1])) * sx
    out[neg, 1] = (1.0 - np.abs(n[neg, 0])) * sy
    return out


# ----------------------------------------------------------------------------------------------- the body


class Body:
    def __init__(self, glb, levels=1):
        self.glb = glb
        bpy.ops.import_scene.gltf(filepath=glb)
        self.rig = bpy.data.objects["Giant_rig"]
        parts = [bpy.data.objects[n] for n in ("Body_Torso", "Body_Limbs", "Body_Head")]
        for ob in list(bpy.data.objects):
            if ob not in parts and ob != self.rig:
                bpy.data.objects.remove(ob, do_unlink=True)
        for ob in parts:
            if ob.data.shape_keys:
                ob.shape_key_clear()
        bpy.ops.object.select_all(action="DESELECT")
        for ob in parts:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        bpy.ops.object.join()
        self.ob = parts[0]
        self.ob.name = "body"
        bm = bmesh.new()
        bm.from_mesh(self.ob.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bm.to_mesh(self.ob.data)
        bm.free()
        self.groups = [g.name for g in self.ob.vertex_groups]
        self.bones = {b.name: to_game(np.array([self.rig.matrix_world @ b.head_local]))[0] for b in self.rig.data.bones}
        dense = self.ob.copy()
        dense.data = self.ob.data.copy()
        dense.name = "dense"
        bpy.context.scene.collection.objects.link(dense)
        for m in list(dense.modifiers):
            dense.modifiers.remove(m)
        mod = dense.modifiers.new("s", "SUBSURF")
        mod.levels = levels
        bpy.context.view_layer.objects.active = dense
        bpy.ops.object.modifier_apply(modifier=mod.name)
        self.dense = dense
        me = dense.data
        self.P = to_game(self._co(me, dense))
        no = np.empty(len(me.vertices) * 3)
        me.vertices.foreach_get("normal", no)
        self.N = to_game(no.reshape(-1, 3))
        self.W = self._weights(dense)
        e = np.empty(len(me.edges) * 2, np.int64)
        me.edges.foreach_get("vertices", e)
        self.E = e.reshape(-1, 2)
        bpy.context.scene.collection.objects.unlink(dense)
        self.bvh = BVHTree.FromObject(self.ob, bpy.context.evaluated_depsgraph_get())
        self.base_P = to_game(self._co(self.ob.data, self.ob))
        bn = np.empty(len(self.ob.data.vertices) * 3)
        self.ob.data.vertices.foreach_get("normal", bn)
        self.base_N = bn.reshape(-1, 3)   # Blender's frame (the glTF's normals are written in it)
        self.base_W = self._weights(self.ob)
        self.base_C = self._colour(self.ob)
        arm = [f"{n}_{s}" for s in "lr" for n in ("upperarm", "lowerarm", "hand")]
        arm += [f"{f}_{k:02d}_{s}" for s in "lr" for f in ("index", "middle", "pinky", "ring", "thumb") for k in (1, 2, 3)]
        self.arm_w = self.W[:, [self.groups.index(n) for n in arm if n in self.groups]].sum(1)
        log(f"body {len(self.base_P)} v, dense {len(self.P)} v, {len(self.groups)} groups")

    @staticmethod
    def _co(me, ob):
        co = np.empty(len(me.vertices) * 3)
        me.vertices.foreach_get("co", co)
        mw = np.array(ob.matrix_world)
        return co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]

    def _weights(self, ob):
        W = np.zeros((len(ob.data.vertices), len(self.groups)))
        index = {g.index: self.groups.index(g.name) for g in ob.vertex_groups}
        for v in ob.data.vertices:
            for g in v.groups:
                W[v.index, index[g.group]] = g.weight
        return W

    @staticmethod
    def _colour(ob):
        """The skin's vertex colour (R region, G and B build weights) per vertex."""
        me = ob.data
        attr = me.color_attributes.get("Color") or (me.color_attributes[0] if len(me.color_attributes) else None)
        out = np.tile(np.array([15.5 / 16.0, 0.5, 0.5, 1.0]), (len(me.vertices), 1))
        if attr is None:
            return out
        n = len(attr.data)
        c = np.empty(n * 4)
        attr.data.foreach_get("color", c)
        c = c.reshape(-1, 4)
        if attr.domain == "POINT":
            return c
        loops = np.empty(len(me.loops), np.int64)
        me.loops.foreach_get("vertex_index", loops)
        out[loops] = c
        return out

    def limb(self, a, b, ext=1.0):
        p0, p1 = self.bones[a], self.bones[b]
        d = (p1 - p0) * ext
        return p0, d / np.linalg.norm(d), float(np.linalg.norm(d))


def along(P, l):
    return (P - l[0]) @ l[1] / l[2]


def radial(P, l):
    d = P - l[0]
    return d - np.outer(d @ l[1], l[1])


def limb_slab(P, l, t0, t1, rmax):
    t = along(P, l)
    return np.minimum(np.minimum(t - t0, t1 - t) * l[2], rmax - np.linalg.norm(radial(P, l), axis=1))


def dist(P, c):
    return np.linalg.norm(P - np.asarray(c), axis=1)


# ----------------------------------------------------------------------------------------------- a plate


def plate_mesh(body, f):
    """The dense skin's faces inside the field f > 0 (positions, normals, faces, edges, boundary edges, boundary
    mask), the boundary moved onto the zero line."""
    me = body.dense.data
    inside = f > 0.0
    faces = []
    for poly in me.polygons:
        vs = list(poly.vertices)
        if inside[vs].all():
            faces.append(vs)
    if not faces:
        return None
    used = np.unique(np.concatenate(faces))
    remap = -np.ones(len(f), np.int64)
    remap[used] = np.arange(len(used))
    F = [remap[np.array(fc)] for fc in faces]
    P = body.P[used].copy()
    N = body.N[used].copy()
    count = {}
    for fc in F:
        for a, b in zip(fc, np.roll(fc, -1)):
            k = (min(a, b), max(a, b))
            count[k] = count.get(k, 0) + 1
    E = np.array(sorted(count), np.int64).reshape(-1, 2)
    bnd_e = np.array([k for k, c in sorted(count.items()) if c == 1], np.int64).reshape(-1, 2)
    boundary = np.zeros(len(P), bool)
    boundary[bnd_e.ravel()] = True
    acc = np.zeros_like(P)
    cnt = np.zeros(len(P))
    Ea = body.E
    for u, v in ((Ea[:, 0], Ea[:, 1]), (Ea[:, 1], Ea[:, 0])):
        sel = inside[u] & ~inside[v] & (remap[u] >= 0)
        u, v = u[sel], v[sel]
        ok = boundary[remap[u]]
        u, v = u[ok], v[ok]
        t = f[u] / (f[u] - f[v])
        np.add.at(acc, remap[u], body.P[u] + (body.P[v] - body.P[u]) * t[:, None])
        np.add.at(cnt, remap[u], 1.0)
    sel = cnt > 0
    P[sel] = acc[sel] / cnt[sel, None]
    return P, N, F, E, bnd_e, boundary


def laplace(P, E, fixed_w, iters, bnd_e=None, boundary=None):
    for _ in range(iters):
        acc = np.zeros_like(P)
        cnt = np.zeros(len(P))
        np.add.at(acc, E[:, 0], P[E[:, 1]])
        np.add.at(acc, E[:, 1], P[E[:, 0]])
        np.add.at(cnt, E[:, 0], 1)
        np.add.at(cnt, E[:, 1], 1)
        new = acc / np.maximum(cnt, 1)[:, None]
        if boundary is not None and len(bnd_e):
            ab = np.zeros_like(P)
            cb = np.zeros(len(P))
            np.add.at(ab, bnd_e[:, 0], P[bnd_e[:, 1]])
            np.add.at(ab, bnd_e[:, 1], P[bnd_e[:, 0]])
            np.add.at(cb, bnd_e[:, 0], 1)
            np.add.at(cb, bnd_e[:, 1], 1)
            new[boundary] = ab[boundary] / np.maximum(cb[boundary], 1)[:, None]
        P = P + (new - P) * 0.5 * (1.0 - fixed_w)[:, None]
    return P


def vertex_normals(P, F):
    N = np.zeros_like(P)
    for fc in F:
        a, b, c = P[fc[0]], P[fc[1]], P[fc[2]]
        n = np.cross(b - a, c - a)
        for i in fc:
            N[i] += n
    return N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-12)


def stand_off(body, P, Nf, offset):
    """Push P out along the plate's normals until each point stands at least `offset` (per point) off the skin."""
    B = to_blender(P)
    out = P.copy()
    for i, p in enumerate(B):
        loc, n, _idx, _d = body.bvh.find_nearest(Vector(p))
        if loc is None:
            continue
        s = (Vector(p) - loc).dot(n)
        if s < offset[i]:
            out[i] = P[i] + Nf[i] * (offset[i] - s)
    return out


def _upper_envelope(x, y, xq):
    """The upper convex envelope of the points (x, y) evaluated at xq (monotone chain)."""
    o = np.lexsort((y, x))
    pts = []
    for i in o:
        p = (x[i], y[i])
        while len(pts) >= 2 and (pts[-1][0] - pts[-2][0]) * (p[1] - pts[-2][1]) - (pts[-1][1] - pts[-2][1]) * (p[0] - pts[-2][0]) >= 0:
            pts.pop()
        pts.append(p)
    hx = np.array([q[0] for q in pts])
    hy = np.array([q[1] for q in pts])
    return np.interp(xq, hx, hy)


def convexify(body, P, slab=0.03, column=0.09):
    """Look step 2: a breast- or backplate made convex, as a plate is beaten - every point pushed out (never in) to
    the convex envelope of the plate round the torso's axis, slice by slice (no hollow between the pectorals, no
    groove down the belly) and column by column up the plate (no fold under the chest): forged shells, not a
    muscle cuirass. Returns the new points (game frame)."""
    y = P[:, 1]
    sk = body.P
    torso = (np.abs(sk[:, 0]) < 0.2) & (sk[:, 1] > y.min() - 0.05) & (sk[:, 1] < y.max() + 0.05)
    cz = 0.5 * (sk[torso, 2].max() + sk[torso, 2].min()) if torso.any() else 0.0
    d = np.stack([P[:, 0], P[:, 2] - cz], -1)
    rho = np.linalg.norm(d, axis=1)
    th = np.arctan2(d[:, 0], d[:, 1])
    new = rho.copy()
    for _ in range(2):
        # slices: the envelope in the angle's terms (rho over theta, upper envelope of the arc in the plane)
        for y0 in np.arange(y.min(), y.max() + slab, slab * 0.5):
            sel = np.nonzero(np.abs(y - y0) < slab)[0]
            if len(sel) < 4:
                continue
            q = np.stack([np.sin(th[sel]) * new[sel], np.cos(th[sel]) * new[sel]], -1)
            from scipy.spatial import ConvexHull
            try:
                eq = ConvexHull(np.concatenate([q, [[0.0, 0.0]]])).equations
            except Exception:
                continue
            D = np.stack([np.sin(th[sel]), np.cos(th[sel])], -1)
            nd = D @ eq[:, :2].T
            tt = np.where(nd > 1e-9, -eq[:, 2][None, :] / np.where(nd > 1e-9, nd, 1.0), np.inf)
            reach = tt.min(1)
            new[sel] = np.maximum(new[sel], np.where(np.isfinite(reach), reach, new[sel]))
        # columns: up the plate at each angle
        for t0 in np.arange(th.min(), th.max() + column, column * 0.5):
            sel = np.nonzero(np.abs(th - t0) < column)[0]
            if len(sel) < 4:
                continue
            env = _upper_envelope(y[sel], new[sel], y[sel])
            new[sel] = np.maximum(new[sel], env)
    out = P.copy()
    out[:, 0] = np.sin(th) * new
    out[:, 2] = cz + np.cos(th) * new
    return out


class Plate:
    def __init__(self, name, field, offset, smooth=20, kind=0, displace=None, rivets=0.07, hang=None, convex=False):
        self.name, self.field, self.offset, self.smooth = name, field, offset, smooth
        self.kind, self.displace, self.rivets, self.hang = kind, displace, rivets, hang
        self.convex = convex


def hanging_panel(body, axis_xz, s, a0, a1, y0, y1, off0, off1, nu=20, nv=16):
    """A plate that hangs (a tasset): a strip of a cone round a vertical axis (game x, z) from angle a0 to a1 (0 his
    front, pi/2 his outer side `s`) and from height y0 (its foot) up to y1. Each column stands `off` (off1 at the top
    to off0 at the foot) off the widest the skin is from there up, so it falls straight past the crease of the hip
    instead of following it in. Returns its points and quads (game frame)."""
    us = np.linspace(a0, a1, nu)
    vs = np.linspace(y1, y0, nv)   # top down
    P = np.zeros((nv, nu, 3))
    for j, a in enumerate(us):
        d = np.array([np.sin(a) * s, 0.0, np.cos(a)])
        widest = 0.0
        for i, y in enumerate(vs):
            o = np.array([axis_xz[0], y, axis_xz[1]])
            # from the axis (inside him) out: the first skin is the hip's or the thigh's, never the hand's past it
            src = to_blender(np.array([o]))[0]
            dirb = to_blender(np.array([d]))[0]
            loc, _n, _i, dd = body.bvh.ray_cast(Vector(src), Vector(dirb), 0.45)
            r = dd if loc is not None else widest
            widest = max(widest, r)
            t = (y1 - y) / max(1e-6, y1 - y0)
            P[i, j] = o + d * (widest + off1 + (off0 - off1) * t)
    F = []
    for i in range(nv - 1):
        for j in range(nu - 1):
            a, b = i * nu + j, i * nu + j + 1
            F.append(np.array([a, a + nu, b + nu, b]) if s > 0 else np.array([a, b, b + nu, a + nu]))
    return P.reshape(-1, 3), F


def arm_band(body, arm, s, t0, t1, a0, a1, off0, off1, nu=18, nv=6):
    """Look step 2: a pauldron's lame - a band round the upper arm (`arm`: the limb from the shoulder to the elbow)
    from t0 to t1 of its length, over the angles a0 to a1 round it (0 his outer side `s`, rising toward his front),
    each column standing off1 (at the top) to off0 (at the foot) off the widest the skin is in it, so it hangs as a
    stiff band, not a skin-tight strip. Returns its points and quads (game frame)."""
    o, ax, ln = arm
    out_d = np.array([s, 0.0, 0.0])
    out_d = out_d - ax * (out_d @ ax)
    out_d /= np.linalg.norm(out_d)
    fwd = np.cross(ax, out_d) * s
    fwd /= np.linalg.norm(fwd)
    if fwd[2] < 0.0:
        fwd = -fwd
    us = np.linspace(a0, a1, nu)
    vs = np.linspace(t0, t1, nv)
    P = np.zeros((nv, nu, 3))
    for j, a in enumerate(us):
        d = out_d * np.cos(a) + fwd * np.sin(a)
        widest = 0.0
        for i, t in enumerate(vs):
            c = o + ax * (t * ln)
            loc, _n, _i, dd = body.bvh.ray_cast(Vector(to_blender(np.array([c]))[0]), Vector(to_blender(np.array([d]))[0]),
                                                0.4)
            widest = max(widest, dd if loc is not None else widest)
            f = (t - t0) / max(1e-6, t1 - t0)
            P[i, j] = c + d * (widest + off1 + (off0 - off1) * f)
    F = []
    for i in range(nv - 1):
        for j in range(nu - 1):
            a, b = i * nu + j, i * nu + j + 1
            F.append(np.array([a, b, b + nu, a + nu]))
    Q = P.reshape(-1, 3)
    q = F[len(F) // 2]
    n = np.cross(Q[q[1]] - Q[q[0]], Q[q[3]] - Q[q[0]])
    if n @ (Q[q].mean(0) - (o + ax * (ax @ (Q[q].mean(0) - o)))) < 0.0:
        F = [f[::-1] for f in F]
    return Q, F


def band_round(dome, height, naz):
    """The lowest rows of a dome (helm_dome's points and faces) to `height` (m) above its rim: the brow band."""
    P, _F = dome
    nv = (len(P) - 1) // naz
    G = P[:-1].reshape(nv, naz, 3)
    rim_y = G[-1, :, 1]
    keep = [k for k in range(nv) if (G[k, :, 1] - rim_y < height).all()]
    k0 = max(min(keep) - 1, 0) if keep else nv - 2
    G = G[k0:]
    m = len(G)
    F = []
    for k in range(m - 1):
        for i in range(naz):
            a, b = k * naz + i, k * naz + (i + 1) % naz
            F.append(np.array([a, a + naz, b + naz, b]))
    Q = G.reshape(-1, 3)
    q = F[naz // 2]
    n = np.cross(Q[q[1]] - Q[q[0]], Q[q[3]] - Q[q[0]])
    if n @ (Q[q].mean(0) - Q.mean(0)) < 0.0:
        F = [f[::-1] for f in F]
    return Q, F


def helm_dome(body, c, rim_y, off, flare, naz=56, nv=14):
    """Look step 2: a helm's bowl - not the skin's own patch (the ears and the brow broke it into a cap with tags at
    its sides) but a dome cast from inside the head: rays from the head's centre `c` (game frame) find the skin, the
    widest of it in each direction taken over its neighbours (so the ears are inside the bowl, not printed on it),
    stood off by `off` and smoothed; each column down from the crown to the rim's height there (rim_y(azimuth): 0 his
    front, pi his back), the last rows flared out by flare(azimuth) (the nape). Returns its points and faces."""
    els = np.radians(np.linspace(86.0, -60.0, 80))
    azs = np.linspace(-np.pi, np.pi, naz, endpoint=False)
    R = np.zeros((naz, len(els)))
    src = Vector(to_blender(np.array([c]))[0])
    for i, a in enumerate(azs):
        for j, e in enumerate(els):
            d = np.array([np.cos(e) * np.sin(a), np.sin(e), np.cos(e) * np.cos(a)])
            loc, _n, _k, dd = body.bvh.ray_cast(src, Vector(to_blender(np.array([d]))[0]), 0.5)
            R[i, j] = dd if loc is not None else 0.0
    # the widest skin over a neighbourhood (the ears, the brow ridge, the cheekbones held inside), then smoothed round
    W = R.copy()
    for di in (-2, -1, 1, 2):
        W = np.maximum(W, np.roll(R, di, 0))
    for dj in range(1, 6):
        W[:, dj:] = np.maximum(W[:, dj:], R[:, :-dj])
        W[:, :-dj] = np.maximum(W[:, :-dj], R[:, dj:])
    for _ in range(8):
        W = 0.5 * W + 0.25 * (np.roll(W, 1, 0) + np.roll(W, -1, 0))
        W[:, 1:-1] = 0.5 * W[:, 1:-1] + 0.25 * (W[:, :-2] + W[:, 2:])
    W = W + off
    rows = []
    for i, a in enumerate(azs):
        ys = c[1] + W[i] * np.sin(els)
        top, rim = ys[0], rim_y(a)
        targets = np.linspace(top, rim, nv)
        col = []
        for k, ty in enumerate(targets):
            e = float(np.interp(-ty, -ys, els))
            r = float(np.interp(-ty, -ys, W[i]))
            f = flare(a) * (k / (nv - 1)) ** 3
            col.append(c + np.array([np.cos(e) * np.sin(a), np.sin(e), np.cos(e) * np.cos(a)]) * r
                       + np.array([np.sin(a), 0.0, np.cos(a)]) * f)
        rows.append(col)
    P = np.array(rows).transpose(1, 0, 2).reshape(-1, 3)      # (nv * naz): row k, azimuth i
    apex = P[:naz].mean(0) + np.array([0.0, 0.004, 0.0])
    P = np.concatenate([P, [apex]])
    F = []
    for k in range(nv - 1):
        for i in range(naz):
            a, b = k * naz + i, k * naz + (i + 1) % naz
            F.append(np.array([a, a + naz, b + naz, b]))
    top_i = len(P) - 1
    for i in range(naz):
        F.append(np.array([top_i, i, (i + 1) % naz]))
    Q = P
    q = F[naz // 2]
    n = np.cross(Q[q[1]] - Q[q[0]], Q[q[3]] - Q[q[0]])
    if n @ (Q[q].mean(0) - c) < 0.0:
        F = [f[::-1] for f in F]
    return P, F


def build_plate(body, pl):
    if pl.hang is not None:
        P, F = pl.hang(body)
        Nf = vertex_normals(P, F)
        if pl.displace is not None:
            P = P + Nf * pl.displace(P)[:, None]
            Nf = vertex_normals(P, F)
        return mesh_plate(body, pl, P, F, Nf)
    f = pl.field(body.P, body.N, body.arm_w)
    got = plate_mesh(body, f)
    if got is None:
        raise SystemExit("giant_plates: the plate %s is empty" % pl.name)
    P, N, F, E, bnd_e, boundary = got
    P = laplace(P, E, (~boundary).astype(float), 6, bnd_e, boundary)
    off = pl.offset(P, N)
    P = P + N * off[:, None]
    for _ in range(6):
        P = laplace(P, E, np.zeros(len(P)), pl.smooth * 3, bnd_e, boundary)
        Nf = vertex_normals(P, F)
        P = stand_off(body, P, Nf, off)
    if pl.convex:
        P = convexify(body, P)
        P = laplace(P, E, np.zeros(len(P)), 12, bnd_e, boundary)
        P = convexify(body, P)
    P = laplace(P, E, np.zeros(len(P)), 4, bnd_e, boundary)
    Nf = vertex_normals(P, F)
    P = stand_off(body, P, Nf, off * 0.92)   # the last smoothing pulled the hollows in a little: held off again
    Nf = vertex_normals(P, F)
    if pl.displace is not None:
        P = P + Nf * pl.displace(P)[:, None]
    return mesh_plate(body, pl, P, F, Nf)


def mesh_plate(body, pl, P, F, Nf):
    bm = bmesh.new()
    verts = [bm.verts.new(Vector(p)) for p in to_blender(P)]
    for fc in F:
        try:
            bm.faces.new([verts[i] for i in fc])
        except ValueError:
            pass
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    bm.verts.index_update()
    probe = max(bm.faces, key=lambda fc: fc.calc_area())
    nb = to_game(np.array([probe.normal]))[0]
    if nb @ Nf[[v.index for v in probe.verts]].mean(0) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.normal_update()
    area = sum(fc.calc_area() for fc in bm.faces)
    target = max(60, int(area / TRI_AREA_M2))
    tmp = bpy.data.meshes.new("tmp")
    bm.to_mesh(tmp)
    bm.free()
    tob = bpy.data.objects.new("tmp", tmp)
    bpy.context.scene.collection.objects.link(tob)
    dec = tob.modifiers.new("dec", "DECIMATE")
    dec.ratio = min(1.0, target / max(1, len(tmp.polygons) * 2))
    bpy.context.view_layer.objects.active = tob
    bpy.ops.object.modifier_apply(modifier=dec.name)
    bm = bmesh.new()
    bm.from_mesh(tmp)
    bpy.data.objects.remove(tob, do_unlink=True)
    bpy.data.meshes.remove(tmp)
    bm.normal_update()
    bverts = [v for v in bm.verts if v.is_boundary]
    tin = {}
    for v in bverts:
        inner = [e.other_vert(v).co for e in v.link_edges if not e.is_boundary]
        t = ((sum(inner, Vector()) / len(inner)) - v.co) if inner else Vector((0.0, 0.0, 0.0))
        t = t - v.normal * t.dot(v.normal)
        tin[v] = t.normalized() if t.length > 1e-9 else Vector((0.0, 0.0, 0.0))
    for _ in range(4):
        nxt = {}
        for v in bverts:
            nb2 = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
            acc = tin[v] * 2.0
            for u in nb2:
                acc += tin[u]
            nxt[v] = acc.normalized() if acc.length > 1e-9 else tin[v]
        tin = nxt
    outline = [(v.co.copy(), v.normal.copy(), tin[v].copy()) for v in bverts]
    me = bpy.data.meshes.new(pl.name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(pl.name, me)
    bpy.context.scene.collection.objects.link(ob)
    a = me.attributes.new("kind", "FLOAT", "POINT")
    a.data.foreach_set("value", np.full(len(me.vertices), float(pl.kind)))
    log(f"{pl.name}: {len(me.vertices)} v, outline {len(bverts)}")
    return ob, outline


# ----------------------------------------------------------------------------------------------- the set


def plates(body):
    out = []
    arm_l = body.limb("upperarm_l", "lowerarm_l")
    arm_r = body.limb("upperarm_r", "lowerarm_r")
    fore = [body.limb("lowerarm_l", "hand_l"), body.limb("lowerarm_r", "hand_r")]
    thigh = [body.limb("thigh_l", "calf_l"), body.limb("thigh_r", "calf_r")]
    shin = [body.limb("calf_l", "foot_l"), body.limb("calf_r", "foot_r")]
    foot = [body.limb("foot_l", "ball_l", 1.9), body.limb("foot_r", "ball_r", 1.9)]

    def torso(aw):
        return (0.5 - aw) * 0.3

    def const(d):
        return lambda P, N: np.full(len(P), d)

    def breast(P, N, aw):
        x, y, z = P[:, 0], P[:, 1], P[:, 2]
        top = 2.98 - 0.12 * (1.0 - ss(0.0, 0.14, np.abs(x)))
        hole = 0.36 - np.abs(x) + 0.14 * ss(2.95, 2.6, y)
        return np.minimum.reduce([top - y, y - 2.43, z - 0.01, hole, torso(aw) + 0.04])

    def ridge(P):
        # look step 2: a keel down the middle, a sharp crease (a tent, not a swell) fading out toward the waist
        x, y = P[:, 0], P[:, 1]
        return 0.026 * np.clip(1.0 - np.abs(x) / 0.2, 0.0, 1.0) ** 1.5 * ss(2.47, 2.72, y)

    out.append(Plate("breastplate", breast, const(0.085), 80, displace=ridge, convex=True))

    def back(P, N, aw):
        x, y, z = P[:, 0], P[:, 1], P[:, 2]
        hole = 0.32 - np.abs(x) + 0.12 * ss(2.95, 2.6, y)
        return np.minimum.reduce([3.04 - y, y - 2.43, -0.01 - z, hole, torso(aw)])

    out.append(Plate("backplate", back, const(0.085), 80, convex=True))
    for k in range(3):
        y_top = 2.47 - 0.075 * k

        def lame(P, N, aw, y_top=y_top):
            x, y, z = P[:, 0], P[:, 1], P[:, 2]
            return np.minimum.reduce([y_top - y, y - (y_top - 0.1), z + 0.1 - np.abs(x) * 0.2, torso(aw)])

        out.append(Plate(f"lame_{k}", lame, lambda P, N, k=k, y_top=y_top: 0.1 + 0.014 * k + 0.12 * (y_top - P[:, 1]),
                         12, convex=True))
    # tassets: two plates a side hanging from the last lame over the thigh's front and its outer side (they tuck under
    # the lame's lower edge and end a hand above the cuisses' top)
    for s, side in ((1.0, "l"), (-1.0, "r")):
        hip = body.bones["thigh_l" if s > 0 else "thigh_r"]
        for k, (a0, a1, y0) in enumerate(((-0.8, 0.45, 1.9), (0.35, 1.4, 1.94))):
            # the front one over the thigh's front, the second over its outer side, overlapping it a little and a
            # finger shorter; both tucked up under the last lame, and falling clear of a tunic's skirt under them
            out.append(Plate(f"tasset_{side}{k}", None, None, kind=0, hang=lambda body, s=s, a0=a0, a1=a1, y0=y0, hip=hip, k=k:
                             hanging_panel(body, (hip[0], hip[2] - 0.02), s, a0, a1, y0, 2.27, 0.085 + 0.012 * k,
                                           0.065 + 0.012 * k)))
    for s, arm, side in ((1.0, arm_l, "l"), (-1.0, arm_r, "r")):
        top_c = arm[0] + np.array([-s * 0.05, 0.1, 0.0])
        od = np.array([s, 0.55, 0.0]) / np.linalg.norm([s, 0.55, 0.0])
        # the cap alone (the lames under it broke into slivers along the arm's outer side as the arm moved)
        for k in range(1):
            t0 = 0.02 + 0.12 * k
            t1 = t0 + 0.22

            def paul(P, N, aw, k=k, t0=t0, t1=t1, s=s, arm=arm, top_c=top_c, od=od):
                outer = N @ od + 0.15
                if k == 0:
                    return np.minimum.reduce([0.25 - dist(P, top_c), P[:, 0] * s - 0.14, outer * 0.3])
                return np.minimum(limb_slab(P, arm, t0, t1, 0.3), (outer + 0.25) * 0.3)

            out.append(Plate(f"pauldron_{side}{k}", paul, const(0.085 - 0.012 * k), 24))
    for s, arm, side in ((1.0, arm_l, "l"), (-1.0, arm_r, "r")):
        # look step 2: two lames under the cap, round the upper arm's outer side, each tucked under the one above
        for k in range(2):
            t0 = 0.2 + 0.13 * k
            out.append(Plate(f"pauldron_{side}{k + 1}", None, None, hang=lambda body, s=s, arm=arm, t0=t0, k=k:
                             arm_band(body, arm, s, t0, t0 + 0.17, -1.25, 1.25, 0.06 - 0.01 * k, 0.07 - 0.01 * k)))
    for fo, side in zip(fore, "lr"):
        out.append(Plate(f"vambrace_{side}", lambda P, N, aw, fo=fo: limb_slab(P, fo, 0.2, 0.86, 0.16), const(0.035), 6))
        bd = np.cross(np.cross(fo[1], [0.0, 1.0, 0.0]), fo[1])
        bd /= np.linalg.norm(bd)
        c = fo[0] - bd * 0.03
        out.append(Plate(f"elbow_{side}", lambda P, N, aw, fo=fo, c=c: np.minimum(0.13 - dist(P, c),
                                                                                    limb_slab(P, fo, -0.3, 0.3, 0.16)),
                         const(0.058), 8))
    for th, sh, ft, s, side in zip(thigh, shin, foot, (1.0, -1.0), "lr"):
        def cuisse(P, N, aw, th=th, s=s):
            r = radial(P, th)
            rn = r / (np.linalg.norm(r, axis=1, keepdims=True) + 1e-9)
            facing = rn[:, 2] + 0.55 * rn[:, 0] * s   # the thigh's front and its outer side
            # look step 2: open on the inner thigh (the two met at the crotch like a codpiece), its top cut on a
            # slant from the hip's outer side down to a hand under the crotch on the inner side
            inner = np.clip(-rn[:, 0] * s, 0.0, 1.0)
            t = along(P, th)
            return np.minimum.reduce([limb_slab(P, th, 0.3, 1.04, 0.3), (facing + 0.3) * 0.25,
                                      (t - (0.3 + 0.22 * inner)) * th[2]])

        out.append(Plate(f"cuisse_{side}", cuisse, const(0.068), 18))
        knee = sh[0] + np.array([0.0, -0.01, 0.05])

        def poleyn(P, N, aw, sh=sh, th=th, knee=knee):
            r = radial(P, sh)
            front = r[:, 2] / (np.linalg.norm(r, axis=1) + 1e-9)
            return np.minimum.reduce([0.2 - dist(P, knee), (front + 0.3) * 0.3, limb_slab(P, sh, -0.3, 0.24, 0.25)])

        # the knee cop lies on the cuisse's and the greave's ends (stand-off over theirs), wrapping the knee's sides
        out.append(Plate(f"knee_{side}", poleyn, const(0.082), 12))

        def greave(P, N, aw, sh=sh):
            return limb_slab(P, sh, 0.02, 0.94, 0.2)

        # closed round the calf; over the ankle it stands a plate's thickness more off, over the sabaton's top
        out.append(Plate(f"greave_{side}", greave, lambda P, N: 0.034 + 0.014 * ss(0.42, 0.28, P[:, 1]), 14))

        def sabaton(P, N, aw, ft=ft):
            y = P[:, 1]
            t = along(P, ft)
            return np.minimum.reduce([np.minimum(t + 0.12, 1.22 - t) * ft[2], y - 0.012, 0.27 - y,
                                      0.2 - np.linalg.norm(radial(P, ft), axis=1)])

        # over the whole foot (the toes smoothed into one shell, held off the highest toe) down to a finger over the
        # sole; it overlaps the greave's foot
        out.append(Plate(f"sabaton_{side}", sabaton, lambda P, N: 0.032 + 0.012 * ss(0.2, 0.06, P[:, 1]), 60))

    # look step 2: a helm, not a cap - a bowl over the whole crown and the ears (helm_dome), its rim just over the
    # brows in front (lower, it hid the eyes in its shadow and read as goggles), down over the cheekbones at the sides
    # (cheek guards in front of the ears) and lower still at the back over the nape, which flares out; a comb over the
    # crown; a nasal down the bridge of the nose
    head = body.P[(body.P[:, 1] > 3.47) & (np.abs(body.P[:, 0]) < 0.2)]
    hc = np.array([0.5 * (head[:, 0].max() + head[:, 0].min()), 3.5, 0.5 * (head[:, 2].max() + head[:, 2].min())])

    def rim_az(a):
        a = np.abs(a)
        return 3.508 - 0.13 * ss(0.75, 1.15, a) - 0.035 * ss(1.7, 2.3, a)

    def flare_az(a):
        return 0.03 * ss(1.5, 2.3, np.abs(a))

    def phi(P):
        return np.abs(np.arctan2(P[:, 0] - hc[0], P[:, 2] - hc[2]))

    def rim_y(P):
        return rim_az(phi(P))

    def comb(P):
        return 0.018 * (1.0 - ss(0.0, 0.03, np.abs(P[:, 0] - hc[0]))) * ss(3.56, 3.66, P[:, 1]) * (1.0 - ss(1.9, 2.6, phi(P)))

    out.append(Plate("helm", None, None, 0, displace=comb, rivets=0.0,
                     hang=lambda body: helm_dome(body, hc, rim_az, 0.036, flare_az)))
    out.append(Plate("brow_band", None, None, kind=1, rivets=0.06,
                     hang=lambda body: band_round(helm_dome(body, hc, lambda a: rim_az(a) + 0.035, 0.05, lambda a: 0.0),
                                                  0.045, 56)))
    out.append(Plate("nasal", lambda P, N, aw: np.minimum.reduce([0.013 - np.abs(P[:, 0] - hc[0]), P[:, 1] - 3.405,
                                                                   3.515 - P[:, 1], P[:, 2] - hc[2] - 0.05]),
                     const(0.03), 4, kind=1, rivets=0.0))
    return out


# ----------------------------------------------------------------------------------------------- the high copy


def high_copy(ob, outline, spacing, seed):
    hi = ob.copy()
    hi.data = ob.data.copy()
    hi.name = ob.name + "_hi"
    bpy.context.scene.collection.objects.link(hi)
    mod = hi.modifiers.new("s", "SUBSURF")
    mod.levels = 2
    mod.boundary_smooth = "PRESERVE_CORNERS"
    bpy.context.view_layer.objects.active = hi
    bpy.ops.object.modifier_apply(modifier=mod.name)
    me = hi.data
    n = len(me.vertices)
    co = np.empty(n * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    no = np.empty(n * 3)
    me.vertices.foreach_get("normal", no)
    no = no.reshape(-1, 3)
    rng = np.random.default_rng(seed)
    h = np.zeros(n)
    lo, hi_ = co.min(0), co.max(0)
    area = float(np.prod(np.maximum(hi_ - lo, 0.05)[:2])) + 0.05
    for _ in range(int(3 + area * 30)):
        c = lo + rng.random(3) * (hi_ - lo)
        rad = rng.uniform(0.02, 0.06)
        h -= rng.uniform(0.0015, 0.004) * np.exp(-np.sum((co - c) ** 2, 1) / (rad * rad))
    cell = 0.018
    q = co / cell
    base = np.floor(q)
    f1 = np.full(n, 9.0)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = base + np.array([dx, dy, dz])
                hsh = np.sin(c @ np.array([12.9898, 78.233, 37.719]) + seed) * 43758.5453
                j = np.stack([np.modf(np.abs(hsh * (k + 1)))[0] for k in range(3)], -1)
                d = np.linalg.norm(q - (c + j), axis=1)
                f1 = np.minimum(f1, d)
    h -= (f1 ** 2) * 0.0006
    if outline:
        kd = KDTree(len(outline))
        for i, (p, _n, _t) in enumerate(outline):
            kd.insert(p, i)
        kd.balance()
        d = np.array([kd.find(Vector(c))[2] for c in co])
        h += 0.0045 * np.exp(-((d - 0.008) / 0.006) ** 2) - 0.0012 * np.exp(-((d - 0.022) / 0.004) ** 2)
    co = co + no * h[:, None]
    me.vertices.foreach_set("co", co.ravel())
    me.update()
    if spacing > 0 and outline:
        bm = bmesh.new()
        bm.from_mesh(me)
        placed = []
        for p, nrm, t in outline:
            q = p + t * 0.03
            if any((q - r).length < spacing for r in placed):
                continue
            placed.append(q)
            ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.0085)
            z = nrm.normalized()
            for v in ret["verts"]:
                dv = v.co.copy()
                along_n = dv.dot(z)
                dv = dv - z * along_n + z * (max(along_n, -0.002) * 0.55)
                v.co = q + dv - z * 0.0005
        bm.to_mesh(me)
        bm.free()
    return hi


# ----------------------------------------------------------------------------------------------- bake and export


def bake(low, high_obs, body_ob, out):
    """The atlas: normal (tangent space) and ambient occlusion of the high copies (and the body) onto `low`, packed
    into plates.png (R, G the normal's X, Y; B the occlusion)."""
    from PIL import Image
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = BAKE_SAMPLES
    scene.cycles.seed = 0
    scene.render.threads_mode = "FIXED"
    scene.render.threads = BAKE_THREADS
    if scene.world is None:
        scene.world = bpy.data.worlds.new("w")
    scene.world.light_settings.distance = 0.06   # look step 2: a contact shadow (0.12 quilted the lames)
    got = {}
    for pname, btype in (("normal", "NORMAL"), ("ao", "AO")):
        img = bpy.data.images.new("plates_" + pname, PLATE_TEX, PLATE_TEX, alpha=False, float_buffer=True)
        img.colorspace_settings.name = "Non-Color"
        mat = bpy.data.materials.new("bake_" + pname)
        mat.use_nodes = True
        node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = img
        mat.node_tree.nodes.active = node
        low.data.materials.clear()
        low.data.materials.append(mat)
        bpy.ops.object.select_all(action="DESELECT")
        for h in high_obs:
            h.select_set(True)
        low.select_set(True)
        bpy.context.view_layer.objects.active = low
        t = time.time()
        bpy.ops.object.bake(type=btype, use_selected_to_active=True, cage_extrusion=0.008, max_ray_distance=0.03,
                            normal_space="TANGENT", margin=6, use_clear=True)
        px = np.array(img.pixels[:], np.float32).reshape(PLATE_TEX, PLATE_TEX, 4)
        got[pname] = px
        log(f"baked {pname} {PLATE_TEX}px in {time.time() - t:.0f}s")
    low.data.materials.clear()
    nrm, ao = got["normal"], got["ao"]
    rgb = np.stack([nrm[..., 0], nrm[..., 1], ao[..., 0]], -1)
    # the gaps between the islands (and past the bake's margin) open and flat, so no mip draws a dark seam into a plate
    rgb[..., 2] = np.where(ao[..., 0] <= 1e-6, 1.0, rgb[..., 2])
    rgb = np.flipud(np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8))   # Blender's rows run bottom up
    Image.fromarray(rgb, "RGB").save(os.path.join(out, "plates.png"), optimize=True)


def flat_map(out):
    from PIL import Image
    rgb = np.zeros((PLATE_TEX, PLATE_TEX, 3), np.uint8)
    rgb[..., 0] = 128
    rgb[..., 1] = 128
    rgb[..., 2] = 255
    Image.fromarray(rgb, "RGB").save(os.path.join(out, "plates.png"), optimize=True)


def skin_data(body, ob, iters=6):
    """Each vertex the weights, the region, the build weights and the normal of the skin under it (the nearest point
    of the skin's surface: its face's corners by their nearness), the weights smoothed over the piece so it moves as
    one. Returns (weights (n, groups), colour (n, 4) without the kind, skin normal (n, 3) in Blender's frame)."""
    me = ob.data
    n = len(me.vertices)
    co = np.empty(n * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    W = np.zeros((n, len(body.groups)))
    C = np.zeros((n, 4))
    SN = np.zeros((n, 3))
    polys = body.ob.data.polygons
    bco = body.ob.data.vertices
    for i, p in enumerate(co):
        loc, nrm, fi, _d = body.bvh.find_nearest(Vector(p))
        if loc is None or fi >= len(polys):
            continue
        tot = 0.0
        best, bj = 1e9, 0
        for j in polys[fi].vertices:
            dj = (bco[j].co - loc).length
            w = 1.0 / (dj + 0.005)
            W[i] += body.base_W[j] * w
            C[i] += body.base_C[j] * w
            tot += w
            if dj < best:
                best, bj = dj, j
        W[i] /= tot
        C[i] /= tot
        C[i, 0] = body.base_C[bj, 0]   # the region is the nearest corner's (never a blend of two ids)
        SN[i] = np.array(nrm)
    e = np.empty(len(me.edges) * 2, np.int64)
    me.edges.foreach_get("vertices", e)
    e = e.reshape(-1, 2)
    for _ in range(iters):
        acc = np.zeros_like(W)
        cnt = np.zeros(n)
        np.add.at(acc, e[:, 0], W[e[:, 1]])
        np.add.at(acc, e[:, 1], W[e[:, 0]])
        np.add.at(cnt, e[:, 0], 1)
        np.add.at(cnt, e[:, 1], 1)
        W = 0.5 * W + 0.5 * acc / np.maximum(cnt, 1)[:, None]
    idx = np.argsort(-W, 1)[:, :4]
    keep = np.zeros_like(W)
    np.put_along_axis(keep, idx, np.take_along_axis(W, idx, 1), 1)
    keep /= keep.sum(1, keepdims=True) + 1e-12
    SN /= np.linalg.norm(SN, axis=1, keepdims=True) + 1e-12
    return keep, C, SN


def finish_part(body, ob, name):
    """Solidify, weight, colour and the skin normal in UV2 of a part's joined plates."""
    me = ob.data
    sol = ob.modifiers.new("solid", "SOLIDIFY")
    sol.thickness = THICK
    sol.offset = -1.0
    sol.use_rim = True
    sol.use_even_offset = False
    sol.nonmanifold_thickness_mode = "CONSTRAINTS"
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=sol.name)
    W, C, SN = skin_data(body, ob)
    kind = np.empty(len(me.vertices))
    me.attributes["kind"].data.foreach_get("value", kind)
    me.attributes.remove(me.attributes["kind"])
    C[:, 3] = kind
    col = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    col.data.foreach_set("color", C.astype(np.float64).ravel())
    me.color_attributes.active_color = col
    # UV2: the skin's normal (octahedral, in the frame Godot reads it: the glTF's +Y up, +Z front)
    e = octa(to_game(SN)) * 0.5 + 0.5
    uv1 = me.uv_layers[0]
    uv2 = me.uv_layers.new(name="SkinNormal")
    me.uv_layers.active = uv1
    uv1.active_render = True
    loops = np.empty(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", loops)
    uv2.data.foreach_set("uv", e[loops].ravel())
    for gi, g in enumerate(body.groups):
        col_w = W[:, gi]
        nz = np.nonzero(col_w > 1e-4)[0]
        if len(nz) == 0:
            continue
        vg = ob.vertex_groups.new(name=g)
        for i in nz:
            vg.add([int(i)], float(col_w[i]), "REPLACE")
    ob.parent = body.rig
    mod = ob.modifiers.new("rig", "ARMATURE")
    mod.object = body.rig
    ob.name = "Plate_" + name
    me.name = ob.name
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    return {"tris": tris, "verts": len(me.vertices)}


def export_part(body, ob, path):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    body.rig.select_set(True)
    bpy.context.view_layer.objects.active = body.rig
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_skins=True, export_influence_nb=4, export_all_influences=False,
                              export_animations=False, export_morph=False, export_materials="PLACEHOLDER",
                              export_vertex_color="NAME", export_vertex_color_name="Color",
                              export_all_vertex_colors=False, export_yup=True, export_tangents=True,
                              export_extras=False, export_def_bones=False, export_leaf_bone=False,
                              export_rest_position_armature=True)
    match_binds(path, body.glb)
    return os.path.getsize(path)


def _glb(path):
    import json
    import struct
    raw = open(path, "rb").read()
    jlen = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + jlen])
    blen = struct.unpack_from("<I", raw, 20 + jlen)[0]
    return raw, doc, 20 + jlen + 8, blen


def _ibm(raw, doc, bin_at, skin):
    acc = doc["accessors"][skin["inverseBindMatrices"]]
    view = doc["bufferViews"][acc["bufferView"]]
    at = bin_at + view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    names = [doc["nodes"][j].get("name", "") for j in skin["joints"]]
    return names, at, acc["count"]


def match_binds(path, ref):
    """The part's inverse bind matrices made the body's own, byte for byte (the round trip through Blender moves them
    by a few hundredths of a millimetre, and the game shares the body's one Skin only with a part bound exactly as it
    is: GiantModel.same_binds)."""
    raw, doc, at, _n = _glb(path)
    rraw, rdoc, rat, _m = _glb(ref)
    rnames, rpos, _rc = _ibm(rraw, rdoc, rat, rdoc["skins"][0])
    ref_m = {nm: rraw[rpos + 64 * i:rpos + 64 * (i + 1)] for i, nm in enumerate(rnames)}
    out = bytearray(raw)
    for skin in doc.get("skins", []):
        names, pos, _c = _ibm(raw, doc, at, skin)
        for i, nm in enumerate(names):
            if nm in ref_m:
                out[pos + 64 * i:pos + 64 * (i + 1)] = ref_m[nm]
    with open(path, "wb") as fh:
        fh.write(bytes(out))


def join(obs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = name
    return obs[0]


def run(glb, out, cached=None):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body = Body(glb)
    defs = {pl.name: pl for pl in plates(body)}
    lows, highs, owner = {}, [], {}
    for k, (part, spec) in enumerate(PARTS.items()):
        for j, pname in enumerate(spec["plates"]):
            ob, rp = build_plate(body, defs[pname])
            lows[pname] = ob
            owner[pname] = part
            highs.append(high_copy(ob, rp, defs[pname].rivets, SEED + 31 * k + j))
    log(f"{len(lows)} plates built ({time.time() - t0:.0f}s)")
    # one atlas over every plate: joined for the unwrap and the bake, then split into the parts again by name
    for pname, ob in lows.items():
        a = ob.data.attributes.new("part", "INT", "POINT")
        a.data.foreach_set("value", np.full(len(ob.data.vertices), PART_ORDER.index(owner[pname])))
    allp = join(list(lows.values()), "plates")
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(32))   # look step 2: crisp rims (40 rounded them)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, area_weight=0.0)
    bpy.ops.uv.pack_islands(margin=0.004, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    if cached and os.path.exists(os.path.join(cached, "plates.png")):
        import shutil
        shutil.copyfile(os.path.join(cached, "plates.png"), os.path.join(out, "plates.png"))
        log("the atlas from the cache")
    elif os.environ.get("GIANT_PLATES_NO_BAKE"):
        flat_map(out)
        log("the atlas left flat (GIANT_PLATES_NO_BAKE)")
    else:
        bake(allp, highs, body.ob, out)
    for h in highs:
        bpy.data.objects.remove(h, do_unlink=True)
    # split into the parts
    info = {"parts": {}, "tex": PLATE_TEX, "looks": looks()}
    for pi, part in enumerate(PART_ORDER):
        ob = allp.copy()
        ob.data = allp.data.copy()
        bpy.context.scene.collection.objects.link(ob)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        lay = bm.verts.layers.int.get("part")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v[lay] != pi], context="VERTS")
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.attributes.remove(ob.data.attributes["part"])
        stats = finish_part(body, ob, part)
        rel = "parts/Plate_%s.glb" % part
        stats["bytes"] = export_part(body, ob, os.path.join(out, rel))
        stats.update({"file": rel, "layer": PARTS[part]["layer"], "covers": PARTS[part]["covers"],
                      "plates": PARTS[part]["plates"]})
        info["parts"]["Plate_" + part] = stats
        bpy.data.objects.remove(ob, do_unlink=True)
        log(f"Plate_{part}: {stats['tris']} tris, {stats['verts']} v, {stats['bytes']} bytes")
    info["seconds"] = round(time.time() - t0, 1)
    with open(os.path.join(out, "plates_info.json"), "w", encoding="utf-8") as fh:
        json.dump(info, fh, indent=1, sort_keys=True)
    return info


if __name__ == "__main__":
    run(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
