"""A titan's plates cut out of his generated skin (fit_body.py: --plates).

A generated body is one skin: the bronze on his shoulders, the bell on his back, the greaves are painted and modelled
into it, so a plate the fight breaks stayed on him. This cuts each plate's part of the skin out as a mesh of its own,
named as the plate (the model puts it in the modelled plate's place: it is hidden when the plate breaks, and the rig
drops a copy of it), and makes what is seen once it is gone: `under_<plate>`, the same faces drawn in under the plate's
rim as bare skin.

The spec:  name=key:value|key:value ; name=...
  box:x0,x1,y0,y1,z0,z1     where the plate is, in shares of his height: x across (his left is +x), y in depth (his
                            front is -y), z up from the ground - the rest pose, read off tools/titan_plate_grid.py's
                            picture; several boxes with / between them are one place (a bell and, further forward,
                            its handle)
  limb:a>b,t0,t1[,r]        or: round the line from bone a's joint to bone b's, between t0 and t1 of its length, within
                            r (a share of the height, 0.12) of it
  bones:a+b[,share]         and only skin these bones carry (their weights' sum, 0.4)
  except:a+b[,share]        and no skin these bones carry more than this share of (0.5): the arms beside a bell
  above:ya,za,yb,zb         and only above the slanted level through these two points of his side view (a crown's band
                            sits lower at the back)
  ring:cx,cy,ax,ay,rho      and only outside an upright oval column - middle (cx, cy), half-widths ax, ay - beyond rho
                            of its radius: a crown's band and tines, not the skull's dome inside them (read the oval
                            off tools/plate_debug_plot.py's view from above)
  under:membrane            what is under it: the rim's own surface drawn across (a chest, a back) ...
  under:radial,a>b>c[,d]    ... or a limb round the joints of these bones, as thick as it is at the rim (a shoulder, a shin);
                            one bone alone: a dome, the cap of a ball round its joint through the rim (a skull under a
                            cap; see _ball), the joint taken d of his height lower (a ball through the same rim is then
                            flatter: the Bastion's head joint stands just under his cap's rim, and his skull came out
                            as tall as the cap)
  under:dome[,d[,low]]      ... or a dome over the RIM's own middle, the ball's middle d of his height (0.03) under the
                            rim: for a head that does not sit on its bone (a stooped titan's head hangs in front of the
                            joint). The dome stands sqrt(r^2 + d^2) - d over a rim of radius r. low: the dome reaches
                            down to the rim's lowest point on each bearing (horns that grow out of the temples)
  under:old[,d]             ... or the OLD body's own surface (the modelled body the skeleton was made for), reached
                            from the rim on bare skin over d of his height (0.08): under a heap of stone far bigger than
                            any shoulder (Stoneback's), skin "as thick as at the rim" is a hump like a cape, while the old
                            body has shoulders where a man has them. A border with another plate is not held at the
                            plate's height (two broken plates left a fin of skin between them): it goes onto the old body
                            too, the same for both. Needs the old body (fit_body.py passes it); without it: membrane.
                            under:old,d,ray: each point goes straight in along the plate's normal onto the old body,
                            not to its nearest point (over a hollow - the Worldbreaker's heart - the nearest points are
                            the hollow's walls)
  skull:cx,cy,cz,rx,ry,rz   with under:old: an egg (middle and half-widths in shares, as the box's) that is the back of
                            his skull; a point nearer its back half than the old body goes onto it. Under a heap fused
                            to a generated head that is only a face (Stoneback's: the head is a shell open behind, the
                            heap was all that closed it), the old body has no head there - it is left out, see
                            _old_tree - and the skin hung from the shell's edges as a hood up to his crown
  pit:x,z,r,y[,flat]        with under:old or membrane: within r of (x, z) across the under's points are drawn back to depth y,
                            all the way within flat x r of the middle (shares, as the box's): a socket for what the game puts behind the plate
                            (the Worldbreaker's heart, whose hurtbox stays at the modelled body's hollow)
  line:bones                with under:radial over two or more bones: drawn in round the bones' own line, not the limb's
                            middle (_own_line; the Stormcaller's shins, whose bones do run down them: round their middle
                            line the backs of his calves came out creased)
  margin:m                  the box's faces are not the cut: within m (0.012) of them the cut follows the creases and the
                            paint's edges
  level:z[,z]               the skin is first cut along a level line at these heights (shares, as the box's z), so a rim
                            there is a straight ring and not the saw-teeth of a coarse mesh's faces (a bust's are a
                            third of a metre on a titan); set the box's z to the same height and margin:0
  taper:r                   with under:radial over two or more bones: a cone, the same all the way round - as thick as
                            the rim's narrow side where the plate begins, r (a share of his height) at the last joint
                            (a forearm under thick ice: "as thick as the rim" is the casing's lip, a sleeve)
  gone:a+b[,share]          the plate's faces these bones carry more than this share of (0.5) leave no skin under them
                            (an ice fist: the forearm under it is this skin drawn in, the hand under it is the rig's
                            own - fit_body.py --hand-plate puts it there)
  carry:to[,a+b]            the plate is one block on bone `to`: what any bone but these (and `to`) carries of it, `to`
                            carries (ice over forearm and fist does not bend at the wrist - and a big fist beside a
                            thigh takes stray weights of the leg, which tear it when the arm is raised)
  inset:d                   how far under the plate's surface the skin lies at least (0.004)
  tone:near[,k]             what is under it is tinted with the lit paint round the plate (hair under a crown), not
                            with his skin's tone; k times that (a bare dome faces the sun: at 1 the Worldbreaker's skull
                            was near white beside his painted face)
  on:head                   cut from the head's mesh, not the body's
"""
import heapq
import os

import bmesh
import bpy
import numpy as np
from mathutils import Vector


def parse(spec):
    out = []
    for part in [p for p in spec.replace("\n", "").split(";") if p.strip()]:
        name, _, rule = part.partition("=")
        d = {"name": name.strip()}
        for kv in rule.split("|"):
            k, _, v = kv.partition(":")
            d[k.strip()] = v.strip()
        out.append(d)
    return out


class Skin:
    """One mesh object as arrays: world positions, faces, the seams welded by position."""

    def __init__(self, o, arm, h, z0):
        self.o, self.arm, self.h, self.z0 = o, arm, h, z0
        me = o.data
        self.M = np.array(o.matrix_world, dtype=np.float64)
        nv = len(me.vertices)
        co = np.empty(nv * 3, dtype=np.float32)
        me.vertices.foreach_get("co", co)
        self.co = co.reshape(nv, 3).astype(np.float64) @ self.M[:3, :3].T + self.M[:3, 3]
        self.faces = [tuple(p.vertices) for p in me.polygons]
        nf = len(self.faces)
        fn = np.empty(nf * 3, dtype=np.float32)
        me.polygons.foreach_get("normal", fn)
        fn = fn.reshape(nf, 3).astype(np.float64) @ np.linalg.inv(self.M[:3, :3])
        self.fn = fn / np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
        fa = np.empty(nf, dtype=np.float32)
        me.polygons.foreach_get("area", fa)
        self.fa = fa.astype(np.float64)
        self.fc = np.array([self.co[list(f)].mean(axis=0) for f in self.faces])
        # welded keys: a generated mesh is split along every paint seam
        tol = 1e-4 * h
        ids = {}
        self.key = np.empty(nv, dtype=np.int64)
        for i, p in enumerate(np.round(self.co / tol).astype(np.int64)):
            self.key[i] = ids.setdefault((int(p[0]), int(p[1]), int(p[2])), len(ids))
        self.nk = len(ids)
        edges = {}
        for fi, f in enumerate(self.faces):
            ks = [int(self.key[v]) for v in f]
            for a, b in zip(ks, ks[1:] + ks[:1]):
                if a != b:
                    edges.setdefault((a, b) if a < b else (b, a), []).append(fi)
        self.nbr = [[] for _ in range(nf)]
        for fs in edges.values():
            for a in fs:
                for b in fs:
                    if a != b:
                        self.nbr[a].append(b)
        self._w = {}
        self._col = None

    def weight(self, bone):
        if bone not in self._w:
            w = np.zeros(len(self.co))
            g = self.o.vertex_groups.get(bone)
            if g is not None:
                gi = g.index
                for v in self.o.data.vertices:
                    for e in v.groups:
                        if e.group == gi:
                            w[v.index] = e.weight
            self._w[bone] = w
        return self._w[bone]

    def joint(self, bone):
        b = self.arm.data.bones[bone]
        return np.array(self.arm.matrix_world @ b.head_local, dtype=np.float64)

    def face_colour(self):
        """Each face's paint (the texel under its middle); grey without a picture."""
        if self._col is None:
            me = self.o.data
            img = next((n.image for s in self.o.material_slots if s.material and s.material.node_tree
                        for n in s.material.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
            col = np.full((len(self.faces), 3), 0.5)
            if img is not None and me.uv_layers:
                w, hh = img.size
                px = np.empty(w * hh * img.channels, dtype=np.float32)
                img.pixels.foreach_get(px)
                px = px.reshape(hh, w, img.channels)[:, :, :3]
                uv = np.empty(len(me.loops) * 2, dtype=np.float32)
                me.uv_layers[0].data.foreach_get("uv", uv)
                uv = uv.reshape(-1, 2)
                for fi, p in enumerate(me.polygons):
                    u = uv[p.loop_start:p.loop_start + p.loop_total].mean(axis=0)
                    col[fi] = px[min(hh - 1, max(0, int(u[1] * hh))), min(w - 1, max(0, int(u[0] * w)))]
            self._col = col
        return self._col


def depth_inside(skin, rule):
    """How far inside the plate's place each face lies (shares of the height; under 0 is outside), and which faces
    the bones rule out."""
    h = skin.h
    c = skin.fc
    nf = len(c)
    if "box" in rule:
        q = np.stack([c[:, 0] / h, c[:, 1] / h, (c[:, 2] - skin.z0) / h], axis=1)
        d = np.full(nf, -np.inf)
        for one in rule["box"].split("/"):
            x0, x1, y0, y1, z0, z1 = [float(v) for v in one.split(",")]
            d = np.maximum(d, np.minimum.reduce([q[:, 0] - x0, x1 - q[:, 0], q[:, 1] - y0, y1 - q[:, 1], q[:, 2] - z0, z1 - q[:, 2]]))
    elif "limb" in rule:
        parts = rule["limb"].split(",")
        a, b = parts[0].split(">")
        t0, t1 = float(parts[1]), float(parts[2])
        rmax = float(parts[3]) if len(parts) > 3 else 0.12
        A, B = skin.joint(a), skin.joint(b)
        ab = B - A
        L = float(np.linalg.norm(ab))
        t = (c - A) @ ab / (L * L)
        r = np.linalg.norm(c - (A + t[:, None] * ab), axis=1) / h
        d = np.minimum.reduce([(t - t0) * L / h, (t1 - t) * L / h, rmax - r])
    else:
        raise ValueError("plate %s: no box and no limb" % rule["name"])
    barred = np.zeros(nf, dtype=bool)
    if "bones" in rule:
        parts = rule["bones"].split(",")
        share = float(parts[1]) if len(parts) > 1 else 0.4
        w = sum(skin.weight(b) for b in parts[0].split("+"))
        barred = np.array([w[list(f)].mean() < share for f in skin.faces])
    if "except" in rule:
        parts = rule["except"].split(",")
        share = float(parts[1]) if len(parts) > 1 else 0.5
        w = sum(skin.weight(b) for b in parts[0].split("+"))
        barred |= np.array([w[list(f)].mean() > share for f in skin.faces])
    # a plate that rings what it sits on (a crown round a skull) - no box parts the two, and its paint does not either
    # (a dull band, hair that mirrors the bronze): it is what stands above a slanted level and outside an upright oval
    q = np.stack([c[:, 0] / h, c[:, 1] / h, (c[:, 2] - skin.z0) / h], axis=1)
    if "above" in rule:
        ya, za, yb, zb = [float(v) for v in rule["above"].split(",")]
        slope = (zb - za) / (yb - ya)
        d = np.minimum(d, (q[:, 2] - (za + slope * (q[:, 1] - ya))) / float(np.hypot(1.0, slope)))
    if "ring" in rule:
        cx, cy, ax, ay, rho = [float(v) for v in rule["ring"].split(",")]
        d = np.minimum(d, (np.hypot((q[:, 0] - cx) / ax, (q[:, 1] - cy) / ay) - rho) * min(ax, ay))
    return d, barred


def region_of(skin, rule, taken):
    """The faces of plate `rule`: surely its own deep in its place, surely not outside it, and in the margin between
    whichever a walk over the skin reaches first - a walk that a crease or an edge in the paint slows, so the cut
    settles on the plate's own edge."""
    margin = float(rule.get("margin", 0.012))
    d, barred = depth_inside(skin, rule)
    nf = len(skin.faces)
    label = np.full(nf, -1, dtype=np.int8)
    label[(d < -margin) | barred | taken] = 0
    label[(d > margin) & ~barred & ~taken] = 1
    if not (label == 1).any():
        return np.zeros(nf, dtype=bool)
    col = skin.face_colour()
    best = np.full(nf, np.inf)
    heap = []
    for f in np.nonzero(label >= 0)[0]:
        if any(label[g] < 0 for g in skin.nbr[f]):
            heapq.heappush(heap, (0.0, int(f), int(label[f])))
    while heap:
        dist, f, lab = heapq.heappop(heap)
        if label[f] < 0:
            label[f] = lab
        elif dist > 0.0:
            continue
        for g in skin.nbr[f]:
            if label[g] >= 0:
                continue
            step = float(np.linalg.norm(skin.fc[g] - skin.fc[f])) * (
                1.0 + 6.0 * (1.0 - float(skin.fn[f] @ skin.fn[g])) + 8.0 * float(np.abs(col[f] - col[g]).max()))
            nd = dist + step
            if nd < best[g]:
                best[g] = nd
                heapq.heappush(heap, (nd, g, lab))
    reg = label == 1
    # what does not hang together with the plate's bulk is not it; what it closes in is
    seen = np.zeros(nf, dtype=bool)
    comps = []
    for s in np.nonzero(reg)[0]:
        if seen[s]:
            continue
        comp, stack = [], [int(s)]
        seen[s] = True
        while stack:
            f = stack.pop()
            comp.append(f)
            for g in skin.nbr[f]:
                if reg[g] and not seen[g]:
                    seen[g] = True
                    stack.append(g)
        comps.append(comp)
    total = sum(len(c_) for c_ in comps)
    reg[:] = False
    for comp in comps:
        if len(comp) >= 0.03 * total:
            reg[comp] = True
    out = (d < -margin) | barred | taken
    reach = out.copy()
    stack = [int(f) for f in np.nonzero(out)[0]]
    while stack:
        f = stack.pop()
        for g in skin.nbr[f]:
            if not reg[g] and not reach[g]:
                reach[g] = True
                stack.append(g)
    reg |= ~reach & ~taken
    return reg


def _relax(vals, fixed, nb, cnt, iters, tol):
    """Each free value to the mean of its neighbours', until it rests (vals: n or n x 3)."""
    free = ~fixed & (cnt > 0)
    v = vals.copy()
    for _ in range(iters):
        s = v[nb].sum(axis=1) if v.ndim == 1 else v[nb].sum(axis=1)
        # (the padding points at the row itself: take it out again)
        pad = (nb.shape[1] - cnt)
        new = (s - (v * pad if v.ndim == 1 else v * pad[:, None])) / (np.maximum(cnt, 1) if v.ndim == 1 else np.maximum(cnt, 1)[:, None])
        move = np.abs(new[free] - v[free]).max() if free.any() else 0.0
        v[free] = new[free]
        if move < tol:
            break
    return v


def _settle(vals, fixed, links, nb, cnt, tol):
    """Each free value AT the mean of its neighbours' (the fixed ones stay): solved, not walked toward - a walk of
    thousands of rounds still leaves a long dead end (a crown's tine) standing as a spike. A part that hangs on no
    fixed value keeps its own."""
    n = len(vals)
    held = fixed.copy()
    reach = fixed.copy()
    stack = list(np.nonzero(fixed)[0])
    while stack:
        i = stack.pop()
        for j in links[i]:
            if not reach[j]:
                reach[j] = True
                stack.append(j)
    held |= ~reach
    free = np.nonzero(~held)[0]
    if len(free) == 0:
        return vals.copy()
    if len(free) > 6000:
        return _relax(vals, held, nb, cnt, 4000, tol)
    at = np.full(n, -1)
    at[free] = np.arange(len(free))
    A = np.zeros((len(free), len(free)))
    b = np.zeros((len(free),) + vals.shape[1:])
    for k, i in enumerate(free):
        A[k, k] = len(links[i])
        for j in links[i]:
            if at[j] >= 0:
                A[k, at[j]] -= 1.0
            else:
                b[k] += vals[j]
    out = vals.copy()
    out[free] = np.linalg.solve(A, b)
    return out


def near_tone(skin, reg, rings=4):
    """The lit tone of the paint round plate `reg`, where it is not metal (what is under the plate is tinted with
    it); None when too little is there."""
    col = skin.face_colour()
    front = set(int(f) for f in np.nonzero(reg)[0])
    seen = set(front)
    got = []
    for _ in range(rings):
        nxt = set()
        for f in front:
            for g in skin.nbr[f]:
                if g not in seen:
                    seen.add(g)
                    nxt.add(g)
        got += list(nxt)
        front = nxt
    if not got:
        return None
    c = col[got]
    c = c[((c[:, 0] - c[:, 2]) / np.maximum(c.max(axis=1), 0.05) < 0.12) & (c.max(axis=1) > 0.04)]
    if len(c) < 30:
        return None
    return [float(x) for x in np.clip(np.quantile(c, 0.6, axis=0), 0.0, 1.0)]


def _ball(pos, c, rim, bins=48, low=False):
    """A cap of a ball round `c` through the rim: (places, outward directions), or None with too little rim. Every
    point goes out along its own ray from c to a radius that depends on its DIRECTION alone - the rim's own radius at
    that bearing, evened out toward the top - so a crown's walls, merlons and hollow floor all land in one surface
    (drawn in to radii settled over the mesh they lay in layers a hand apart, with slits between); a point that
    stands lower than the rim on its bearing (an overhanging wall) goes to the rim.
    low: the cap reaches down to the LOWEST rim point on each bearing, not the rim's mean height there (horns that
    grow out of the temples leave a hole on each side under the skull's rim: at the mean the cap stopped half way)."""
    d = pos - c
    r = np.linalg.norm(d, axis=1)
    az = np.arctan2(d[:, 1], d[:, 0])
    th = np.arccos(np.clip(d[:, 2] / np.maximum(r, 1e-9), -1.0, 1.0))
    f = (az + np.pi) / (2.0 * np.pi) * bins
    b = f.astype(int) % bins
    rr = np.full(bins, np.nan)
    tt = np.full(bins, np.nan)
    for k in range(bins):
        m = rim & (b == k)
        if m.any():
            rr[k] = r[m].mean()
            tt[k] = th[m].max() if low else th[m].mean()
    ok = ~np.isnan(rr)
    if ok.sum() < 3:
        return None
    idx = np.arange(bins)
    xs = np.concatenate([idx[ok] - bins, idx[ok], idx[ok] + bins])
    rr = np.interp(idx, xs, np.tile(rr[ok], 3))
    tt = np.interp(idx, xs, np.tile(tt[ok], 3))
    for _ in range(2):
        rr = (np.roll(rr, 1) + 2.0 * rr + np.roll(rr, -1)) / 4.0
        tt = (np.roll(tt, 1) + 2.0 * tt + np.roll(tt, -1)) / 4.0
    g = f - 0.5
    i0 = np.floor(g).astype(int)
    w = g - i0
    r_rim = rr[i0 % bins] * (1.0 - w) + rr[(i0 + 1) % bins] * w
    t_rim = tt[i0 % bins] * (1.0 - w) + tt[(i0 + 1) % bins] * w
    th2 = np.minimum(th, t_rim)
    mean = float(rr.mean())
    rad = mean + (r_rim - mean) * (th2 / np.maximum(t_rim, 1e-6))
    way = np.stack([np.sin(th2) * np.cos(az), np.sin(th2) * np.sin(az), np.cos(th2)], axis=1)
    return c + way * rad[:, None], way


def _own_line(pos, q, along, axis, bins=10, sectors=12):
    """Where a plate goes all the way round a limb, the limb's own middle line: each point's offset from its foot `q`
    on the bones' line to the middle of the plate's section there (`along`: 0..1 down the line). The bones of a rig
    made for another body need not run down the middle of a generated limb - the Frostbound's shin bone runs outside
    his shin - and skin drawn in round a line beside the limb is no limb. A section the plate does not go round (a
    shoulder's shell: under 11 of 12 turns of 30 degrees have points) keeps the bones' line. Returns (offsets, how
    many sections went round) or None when none did."""
    n = len(pos)
    ax = axis / max(float(np.linalg.norm(axis)), 1e-12)
    u = np.cross(ax, [0.0, 0.0, 1.0] if abs(ax[2]) < 0.9 else [1.0, 0.0, 0.0])
    u /= np.linalg.norm(u)
    v = np.cross(ax, u)
    lo, hi = float(along.min()), float(along.max())
    if hi - lo < 1e-6:
        return None
    edges = np.linspace(lo, hi, bins + 1)
    mids = 0.5 * (edges[:-1] + edges[1:])
    offs = np.zeros((bins, 3))
    round_ = np.zeros(bins, dtype=bool)
    d = pos - q
    filled = 0
    for b in range(bins):
        m = (along >= edges[b]) & (along <= edges[b + 1])
        if m.sum() < 3 * sectors:
            continue
        filled += 1
        c = d[m].mean(axis=0)
        for _ in range(3):          # (the middle of the turns' own middles: the points are not spread evenly round)
            e = d[m] - c
            turn = np.floor((np.arctan2(e @ v, e @ u) + np.pi) / (2.0 * np.pi) * sectors).astype(int) % sectors
            have = np.unique(turn)
            if len(have) < sectors - 1:
                break
            c = np.mean([d[m][turn == k].mean(axis=0) for k in have], axis=0)
        else:
            offs[b] = c
            round_[b] = True
    # (a plate that goes round the limb over less than most of its length is a shell with a band on it, not a casing:
    #  the bones' line for all of it)
    if round_.sum() < max(1, 0.6 * filled):
        return None
    # (a section that does not go round, between ones that do, takes its neighbours'; then evened along the line)
    idx = np.nonzero(round_)[0]
    for k in range(3):
        offs[:, k] = np.interp(np.arange(bins), idx, offs[idx, k])
    sm = offs.copy()
    for b in range(bins):
        sm[b] = offs[max(0, b - 1):b + 2].mean(axis=0)
    out = np.stack([np.interp(along, mids, sm[:, k]) for k in range(3)], axis=1)
    return out, int(round_.sum())


def _pit(new, rule, skin, fixed):
    """pit:x,z,r,y[,flat] (see the spec), in place on `new`: within r of (x, z) across, the points are drawn back to
    depth y (shares of his height, as the box's; front is -y), all the way within flat x r of the middle, none at r
    (smoothstep). For something the game makes in a socket behind the plate: the Worldbreaker's heart, whose hurtbox
    stays where the modelled hollow was, a metre behind the new chest. Returns its figures ({} without the rule)."""
    if not rule.get("pit"):
        return {}
    h = skin.h
    pv = [float(v) for v in rule["pit"].split(",")]
    px, pz, pr, py = pv[:4]
    flat = pv[4] if len(pv) > 4 else 0.0
    d = np.hypot(new[:, 0] / h - px, (new[:, 2] - skin.z0) / h - pz) / max(pr, 1e-6)
    s = np.clip((1.0 - d) / max(1.0 - flat, 1e-6), 0.0, 1.0)
    s = s * s * (3.0 - 2.0 * s)
    back = np.maximum(py * h - new[:, 1], 0.0) * s
    back[fixed] = 0.0
    new[:, 1] += back
    return {"pit_points": int((back > 0.01 * h).sum()), "pit_deepest": round(float(back.max() / h), 4)}


def _under_old(skin, reg, rule, others, old, keys, at, pos, nor, links, nb, cnt, loose):
    """under:old (see the spec): the plate's points laid onto the old body, from its rim on bare skin over `d` of his
    height; returns what under_of returns, with the old body's normals."""
    from mathutils.kdtree import KDTree
    h = skin.h
    n = len(keys)
    kind = rule.get("under", "old").split(",")
    span = (float(kind[1]) if len(kind) > 1 else 0.08) * h
    inset = float(rule.get("inset", 0.004)) * h
    plated = reg | others
    bare_k = np.zeros(skin.nk, dtype=bool)        # keys on bare skin (a face in no plate)
    plate_k = np.zeros(skin.nk, dtype=bool)       # keys on any plate
    other_k = np.zeros(skin.nk, dtype=bool)       # keys on another plate
    for fi, f in enumerate(skin.faces):
        for v in f:
            k = skin.key[v]
            if plated[fi]:
                plate_k[k] = True
                if others[fi]:
                    other_k[k] = True
            else:
                bare_k[k] = True
    fixed = np.array([bare_k[k] for k in keys])
    shared = np.array([other_k[k] for k in keys]) & ~fixed
    # how far each point is from where the plates meet bare skin - all the plates of this skin, so that two plates'
    # points on their common border are drawn in the same way
    edge_keys = np.nonzero(bare_k & plate_k)[0]
    key_pos = np.zeros((skin.nk, 3))
    key_pos[skin.key] = skin.co
    if len(edge_keys):
        kd = KDTree(len(edge_keys))
        for j, k in enumerate(edge_keys):
            kd.insert(Vector(key_pos[k].tolist()), j)
        kd.balance()
        dist = np.array([kd.find(Vector(p.tolist()))[2] for p in pos])
    else:
        dist = np.full(n, np.inf)
    w = np.clip(dist / max(span, 1e-9), 0.0, 1.0)
    w = w * w * (3.0 - 2.0 * w)
    # where each point would lie on the old body; never further out than the plate's own surface less `inset`
    tgt = np.empty((n, 3))
    onr = np.empty((n, 3))
    # (",ray": straight in along the plate's own normal, not to the nearest point: over a hollow in the old body - the
    #  Worldbreaker's heart, 1 m behind his new chest - the nearest point is on the hollow's walls, and the skin came
    #  out a shallow dish that hid the heart)
    ray = "ray" in kind[2:]
    for i, p in enumerate(pos):
        if ray:
            hit = old["tree"].ray_cast(Vector((p + nor[i] * 0.01 * h).tolist()), Vector((-nor[i]).tolist()), 0.15 * h)
            if hit[0] is not None and float(np.array(hit[1]) @ nor[i]) > 0.2:
                loc, nr = np.array(hit[0]), np.array(hit[1])
                nr /= max(float(np.linalg.norm(nr)), 1e-12)
                tgt[i] = loc if float((p - loc) @ nr) > inset else p - nr * inset
                onr[i] = nr
                continue
        loc, nr, _, _ = old["tree"].find_nearest(Vector(p.tolist()))
        if loc is None:
            tgt[i], onr[i] = p - nor[i] * inset, nor[i]
            continue
        loc, nr = np.array(loc), np.array(nr)
        nr /= max(float(np.linalg.norm(nr)), 1e-12)
        tgt[i] = loc if float((p - loc) @ nr) > inset else p - nr * inset
        onr[i] = nr
    on_skull = 0
    if rule.get("skull"):
        # (the back of his skull: an egg's back half; its nearest point taken as the radial one, near enough on an egg
        #  this round; a point nearer to it than to the old body lies on it)
        sk = [float(v) for v in rule["skull"].split(",")]
        c = np.array([sk[0] * h, sk[1] * h, skin.z0 + sk[2] * h])
        r = np.array(sk[3:6]) * h
        for i, p in enumerate(pos):
            q = (p - c) / r
            nq = float(np.linalg.norm(q))
            if nq < 1e-9:
                continue
            e = c + q / nq * r
            if e[1] < c[1] - 0.2 * r[1]:      # (his front is -y: the face is the bust's own)
                continue
            if float(np.linalg.norm(p - e)) >= float(np.linalg.norm(p - tgt[i])):
                continue
            nr = (e - c) / (r * r)
            nr /= max(float(np.linalg.norm(nr)), 1e-12)
            tgt[i] = e if float((p - e) @ nr) > inset else p - nr * inset
            onr[i] = nr
            on_skull += 1
    new = pos + w[:, None] * (tgt - pos)
    new[fixed] = pos[fixed]
    new = _relax(new, fixed | shared, nb, cnt, 3, 0.0)
    pit = _pit(new, rule, skin, fixed)
    way = w[:, None] * onr + (1.0 - w)[:, None] * nor
    way /= np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-12)
    moved, normals, fold = {}, {}, set()
    for fi in np.nonzero(reg)[0]:
        f = skin.faces[fi]
        ks = [at[int(skin.key[v])] for v in f]
        for v, k_ in zip(f, ks):
            moved[v] = new[k_]
            normals[v] = way[k_]
        if float(np.cross(new[ks[1]] - new[ks[0]], new[ks[2]] - new[ks[0]]) @ way[ks].sum(axis=0)) < 0.0:
            fold.add(int(fi))
    sink = ((pos - new) * nor).sum(axis=1)
    return moved, dict({"rim": int(fixed.sum()), "shared_border": int(shared.sum()), "on_old": round(float((w > 0.99).mean()), 3),
                        "on_skull": on_skull,
                        "deepest": round(float(sink.max() / h), 4), "mean_depth": round(float(sink.mean() / h), 4),
                        "folded_faces": len(fold), "loose_faces": len(loose)}, **pit), loose, {"normals": normals, "fold": fold}


def under_of(skin, reg, rule, others=None, old=None):
    """What is under plate `reg`: new places for the vertices of its faces (the rim's stay), as {vertex: position};
    its figures; the faces that hang on no rim; and, for a ball, {"normals": {vertex: outward direction}, "fold":
    faces that the drawing-in turned inside out}. `others`: the faces of the other plates of this skin, and `old`
    the old body ({"tree": its BVH}), for under:old."""
    h = skin.h
    inset = float(rule.get("inset", 0.004)) * h
    faces = [skin.faces[f] for f in np.nonzero(reg)[0]]
    used = np.zeros(skin.nk, dtype=bool)
    for fi in np.nonzero(~reg)[0]:
        for v in skin.faces[fi]:
            used[skin.key[v]] = True
    keys = sorted({int(skin.key[v]) for f in faces for v in f})
    at = {k: i for i, k in enumerate(keys)}
    n = len(keys)
    pos = np.zeros((n, 3))
    nor = np.zeros((n, 3))
    for fi in np.nonzero(reg)[0]:
        for v in skin.faces[fi]:
            i = at[int(skin.key[v])]
            pos[i] = skin.co[v]
            nor[i] += skin.fn[fi] * skin.fa[fi]
    nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-12)
    rim = np.array([used[k] for k in keys])
    links = [set() for _ in range(n)]
    for f in faces:
        ks = [at[int(skin.key[v])] for v in f]
        for a, b in zip(ks, ks[1:] + ks[:1]):
            if a != b:
                links[a].add(b)
                links[b].add(a)
    deg = max(1, max(len(l) for l in links))
    nb = np.tile(np.arange(n)[:, None], (1, deg))
    cnt = np.zeros(n, dtype=np.int64)
    for i, l in enumerate(links):
        cnt[i] = len(l)
        nb[i, :len(l)] = sorted(l)
    # rings in from the rim
    ring = np.where(rim, 0, -1)
    front, k = list(np.nonzero(rim)[0]), 0
    while front:
        k += 1
        nxt = []
        for i in front:
            for j in links[i]:
                if ring[j] < 0:
                    ring[j] = k
                    nxt.append(j)
        front = nxt
    # a part of the plate that hangs on no rim (a handle modelled as a shell of its own, stuck through the bell) has
    # nothing under it: it goes with the plate and leaves no skin behind
    loose_key = ring < 0
    loose = {int(fi) for fi in np.nonzero(reg)[0] if loose_key[at[int(skin.key[skin.faces[fi][0]])]]}
    ring[ring < 0] = k + 1
    if not rim.any():
        return {}, {"rim": 0}, loose, {}
    kind = rule.get("under", "membrane").split(",")
    if kind[0] == "old" and old is not None:
        return _under_old(skin, reg, rule, others if others is not None else np.zeros_like(reg), old, keys, at, pos, nor,
                          links, nb, cnt, loose)
    ball = None
    if kind[0] == "dome":
        # a dome over the rim's own middle, whatever the bones say (the Frostbound's head hangs a metre and a half
        # in front of his head joint and the joint stands ABOVE his brows: a ball round it was an egg twice his face)
        rp = pos[rim]
        c = (rp.min(axis=0) + rp.max(axis=0)) / 2.0
        c[2] = float(np.median(rp[:, 2])) - (float(kind[1]) if len(kind) > 1 and kind[1] else 0.03) * h
        P = c[None, :]
        ball = _ball(pos, c, rim, low="low" in kind[2:])
    if kind[0] == "radial" and len(kind) > 1:
        P = np.array([skin.joint(b) for b in kind[1].split(">")])
        if len(kind) > 2:               # (the joints set lower by a share of his height: a flatter skull under a cap)
            P[:, 2] -= float(kind[2]) * h
        if len(P) == 1:
            ball = _ball(pos, P[0], rim)
    if ball is not None:
        # one bone: a true dome. Nothing is drawn while the plate is on, so it need not stay under the plate's surface
        new, way = ball
        new = np.where(rim[:, None], pos, new)
        # (a face the drawing-in turned inside out - a crown's inner wall - is turned to face out again, not left
        #  out: the faces that faced out all along overlap like roof tiles, and between tiles a hairline showed)
        moved, normals, fold = {}, {}, set()
        for fi in np.nonzero(reg)[0]:
            f = skin.faces[fi]
            ks = [at[int(skin.key[v])] for v in f]
            for v, k_ in zip(f, ks):
                moved[v] = new[k_]
                normals[v] = way[k_]
            nrm = np.cross(new[ks[1]] - new[ks[0]], new[ks[2]] - new[ks[0]])
            if float(nrm @ way[ks].mean(axis=0)) < 0.0:
                fold.add(int(fi))
        out_by = np.linalg.norm(new - P[0], axis=1)
        return moved, {"rim": int(rim.sum()), "ball_radius": round(float(np.median(out_by) / h), 4),
                       "folded_faces": len(fold), "loose_faces": len(loose)}, loose, {"normals": normals, "fold": fold}
    beside = np.zeros(n, dtype=bool)     # (beside the limb's line between its end joints, not past either end)
    own_line = None
    if kind[0] == "radial" and len(kind) > 1:
        if len(P) == 1:
            q = np.repeat(P, n, axis=0)
        else:
            best = np.full(n, np.inf)
            q = np.zeros((n, 3))
            along = np.zeros(n)
            seg_ = np.linalg.norm(P[1:] - P[:-1], axis=1)
            for si, (a, b) in enumerate(zip(P[:-1], P[1:])):
                ab = b - a
                t0 = (pos - a) @ ab / float(ab @ ab)
                t = np.clip(t0, 0.0, 1.0)
                c = a + t[:, None] * ab
                dd = np.linalg.norm(pos - c, axis=1)
                take = dd < best
                best[take] = dd[take]
                q[take] = c[take]
                along[take] = (seg_[:si].sum() + t[take] * seg_[si]) / seg_.sum()
                beside[take] = ~(((si == 0) & (t0[take] <= 0.0)) | ((si == len(P) - 2) & (t0[take] >= 1.0)))
            if "taper" not in rule and rule.get("line", "own") == "own":
                own_line = _own_line(pos, q, along, P[-1] - P[0])
                if own_line is not None:
                    q = q + own_line[0]
        r = np.linalg.norm(pos - q, axis=1)
        way = (pos - q) / np.maximum(r, 1e-9)[:, None]
        if "taper" in rule and len(P) > 1:
            # a limb cased thick (an ice fist's forearm): the rim sits on the casing's lip, and skin "as thick as it is
            # at the rim" is a sleeve, lumpy with the casing's straps. A cone instead, the same all the way round: as
            # thick as the rim's narrow side where the plate begins, `taper` (a share of his height) at the last joint.
            # Nothing is drawn while the plate is on, so it need not stay under the plate's surface.
            seg = np.linalg.norm(P[1:] - P[:-1], axis=1)
            s = np.zeros(n)
            best = np.full(n, np.inf)
            for si, (a, b) in enumerate(zip(P[:-1], P[1:])):
                ab = b - a
                t = np.clip((pos - a) @ ab / float(ab @ ab), 0.0, 1.0)
                dd = np.linalg.norm(pos - (a + t[:, None] * ab), axis=1)
                take = dd < best
                best[take] = dd[take]
                s[take] = (seg[:si].sum() + t[take] * seg[si]) / seg.sum()
            s_rim = float(np.median(s[rim]))
            # (the bones' line need not run down the middle of a generated limb: the cone begins round the rim's own
            #  middle and ends round the last joint)
            off = (pos[rim] - q[rim]).mean(axis=0)
            r0 = float(np.median(np.linalg.norm(pos[rim] - q[rim] - off, axis=1)))
            r1 = float(rule["taper"]) * h
            m = np.clip((s - s_rim) / max(1.0 - s_rim, 1e-6), 0.0, 1.0)
            mid = q + (1.0 - m)[:, None] * off
            way = pos - mid
            way /= np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-9)
            rt = r0 + (r1 - r0) * m
            new = np.where(rim[:, None], pos, mid + way * rt[:, None])
            moved, fold = {}, set()
            for fi in np.nonzero(reg)[0]:
                f = skin.faces[fi]
                ks = [at[int(skin.key[v])] for v in f]
                for v, k_ in zip(f, ks):
                    moved[v] = new[k_]
                if float(np.cross(new[ks[1]] - new[ks[0]], new[ks[2]] - new[ks[0]]) @ way[ks].sum(axis=0)) < 0.0:
                    fold.add(int(fi))
            return moved, {"rim": int(rim.sum()), "cone": [round(r0 / h, 4), round(r1 / h, 4)], "from": round(s_rim, 3),
                           "folded_faces": len(fold), "loose_faces": len(loose)}, loose, {"fold": fold}
        start = r.copy()
        start[~rim] = float(np.median(r[rim]))
        rt = _settle(start, rim, links, nb, cnt, 1e-5 * h)
        new = q + way * np.minimum(r, rt)[:, None]
        new = _relax(new, rim, nb, cnt, 6, 0.0)
    else:
        new = _settle(pos, rim, links, nb, cnt, 1e-5 * h)
    # under the plate's own surface everywhere, by `inset` from the second ring in
    # (not what has come down from far off - a crown's tine drawn in to its foot: measured along the tine's own
    #  normal it is "over" its old surface, and pushed back it stood as a spike)
    need = inset * np.clip(ring / 2.0, 0.0, 1.0)
    over = ((new - pos) * nor).sum(axis=1) + need
    low = (~rim) & (over > 0.0) & (np.linalg.norm(new - pos, axis=1) < 4.0 * inset)
    new[low] -= nor[low] * over[low][:, None]
    new = np.where(rim[:, None], pos, new)
    pit = _pit(new, rule, skin, rim)
    moved = {}
    for f in faces:
        for v in f:
            moved[v] = new[at[int(skin.key[v])]]
    # faces the drawing-in folded over (the far side of a grille's bars, of a boulder's overhang) are turned to face
    # out again: left facing in they are not drawn, and between the faces that faced out all along - they overlap
    # like roof tiles - pale flecks of daylight showed on a bare back. "Out" is what the skin round the plate
    # faces at the rim, carried in over the sheet (settled, as the places are) - but where the plate goes round a
    # limb (_own_line) it is "away from the limb's line". Neither does alone: a shoulder's shell rightly faces
    # the neck at its neck end, and turned to face away from the joints it left a hole there; and round a shin, a
    # tube with a rim at each end, the rims' directions settle to their mean half way down (what goes round the
    # limb cancels, what all of it leans keeps), which turned a third of a bare shin inside out.
    reg_i = np.nonzero(reg)[0]
    fks = [[at[int(skin.key[v])] for v in skin.faces[fi]] for fi in reg_i]
    fnew = np.array([np.cross(new[ks[1]] - new[ks[0]], new[ks[2]] - new[ks[0]]) for ks in fks])
    rim_n = np.zeros((n, 3))
    for fi in np.nonzero(~reg)[0]:
        for v in skin.faces[fi]:
            i = at.get(int(skin.key[v]))
            if i is not None:
                rim_n[i] += skin.fn[fi] * skin.fa[fi]
    rim_n /= np.maximum(np.linalg.norm(rim_n, axis=1, keepdims=True), 1e-12)
    out_way = _settle(rim_n, rim, links, nb, cnt, 1e-4)
    if own_line is not None and beside.any():
        out_way[beside] = way[beside]
    fold = {int(fi) for fi, ks, fn_ in zip(reg_i, fks, fnew) if float(fn_ @ out_way[ks].sum(axis=0)) < 0.0}
    sink = -((new - pos) * nor).sum(axis=1)[~loose_key]
    return moved, dict({"rim": int(rim.sum()), "deepest": round(float(sink.max() / h), 4), "loose_faces": len(loose),
                        "folded_faces": len(fold), "own_line_sections": own_line[1] if own_line is not None else 0,
                        "mean_depth": round(float(sink.mean() / h), 4) if len(sink) else 0.0}, **pit), loose, {"fold": fold}


def _part(o, keep, name, places=None, normals=None, flip=None):
    """A copy of `o` with only faces `keep` (and, with `places`, its vertices moved there: world positions; with
    `normals`, those vertices' normals: world directions; faces `flip` wound the other way round)."""
    c = o.copy()
    c.data = o.data.copy()
    c.name = name
    c.data.name = name
    for coll in o.users_collection:
        coll.objects.link(c)
    if places:
        Mi = np.linalg.inv(np.array(o.matrix_world, dtype=np.float64))
        for v, p in places.items():
            c.data.vertices[v].co = (Mi[:3, :3] @ p + Mi[:3, 3]).tolist()
    if normals:
        # (carried through the cut on the vertices and set as the mesh's normals after it: a custom normal is kept
        #  relative to its face's own, which a turned face changes)
        M3 = np.array(o.matrix_world, dtype=np.float64)[:3, :3]
        nl = np.zeros((len(c.data.vertices), 3))
        nl[:, 2] = 1.0
        for v, n_ in normals.items():
            nl[v] = n_ @ M3
        nl /= np.maximum(np.linalg.norm(nl, axis=1, keepdims=True), 1e-12)
        att = c.data.attributes.new("_part_normal", "FLOAT_VECTOR", "POINT")
        att.data.foreach_set("vector", nl.astype(np.float32).ravel())
    bm = bmesh.new()
    bm.from_mesh(c.data)
    bm.faces.ensure_lookup_table()
    if flip:
        bmesh.ops.reverse_faces(bm, faces=[bm.faces[i] for i in flip if keep[i]])
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep[f.index]], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(c.data)
    bm.free()
    if normals:
        att = c.data.attributes["_part_normal"]
        nl = np.empty(len(c.data.vertices) * 3, dtype=np.float32)
        att.data.foreach_get("vector", nl)
        c.data.attributes.remove(att)
        c.data.normals_split_custom_set_from_vertices([tuple(float(x) for x in n_) for n_ in nl.reshape(-1, 3)])
    c.data.update()
    return c


def _carry(o, to, keep):
    """Mesh `o` made one block on bone `to`: what any bone not in `keep` carries of it, `to` carries. Returns the
    share of the mesh's weight that moved."""
    tg = o.vertex_groups.get(to) or o.vertex_groups.new(name=to)
    stay = {tg.index} | {g.index for g in o.vertex_groups if g.name in keep}
    moved = total = 0.0
    for v in o.data.vertices:
        ws = [(e.group, e.weight) for e in v.groups]
        s = sum(w for _, w in ws) or 1.0
        gone = [(g, w) for g, w in ws if g not in stay]
        total += 1.0
        if not gone:
            continue
        moved += sum(w for _, w in gone) / s
        own = sum(w for g, w in ws if g == tg.index) + sum(w for _, w in gone)
        for g, _ in gone:
            o.vertex_groups[g].remove([v.index])
        tg.add([v.index], own, "REPLACE")
    return moved / max(total, 1.0)


def smooth_normals(skin):
    """One normal for every place on the skin - a paint seam, or a plate's cut, is then no line in the light."""
    me = skin.o.data
    acc = np.zeros((skin.nk, 3))
    for fi, f in enumerate(skin.faces):
        for v in f:
            acc[skin.key[v]] += skin.fn[fi] * skin.fa[fi]
    acc /= np.maximum(np.linalg.norm(acc, axis=1, keepdims=True), 1e-12)
    world = acc[skin.key]
    local = world @ skin.M[:3, :3]          # (rows: n . M = M^T n; a uniform scale is taken off below)
    local /= np.maximum(np.linalg.norm(local, axis=1, keepdims=True), 1e-12)
    me.normals_split_custom_set_from_vertices([tuple(float(x) for x in n_) for n_ in local])


def _level(o, zs, h):
    """Cuts every face of `o` that a level plane at one of the world heights `zs` crosses, along that plane (weights,
    UVs and colours are carried to the new points); returns how many points were added."""
    M = o.matrix_world
    Mi = M.inverted()
    no = (M.to_3x3().transposed() @ Vector((0.0, 0.0, 1.0))).normalized()
    bm = bmesh.new()
    bm.from_mesh(o.data)
    n0 = len(bm.verts)
    for z in zs:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5 * h,
                               plane_co=Mi @ Vector((0.0, 0.0, z)), plane_no=no, clear_inner=False, clear_outer=False)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    added = len(bm.verts) - n0
    bm.to_mesh(o.data)
    bm.free()
    o.data.update()
    return added


def _old_tree(old, h):
    """The old body (a mesh object at rest, weighted to the skeleton) as a BVH, without its head and neck (the new
    body's head is not where the old one's was: under a plate beside it, the old head would be a lump)."""
    from mathutils.bvhtree import BVHTree
    me = old.data
    M = np.array(old.matrix_world, dtype=np.float64)
    nv = len(me.vertices)
    co = np.empty(nv * 3, dtype=np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(nv, 3).astype(np.float64) @ M[:3, :3].T + M[:3, 3]
    hn = np.zeros(nv)
    gi = {g.index for g in old.vertex_groups if g.name in ("head", "neck_01")}
    for v in me.vertices:
        hn[v.index] = sum(g.weight for g in v.groups if g.group in gi)
    polys = [tuple(p.vertices) for p in me.polygons if hn[list(p.vertices)].mean() < 0.5]
    return {"tree": BVHTree.FromPolygons([Vector(p.tolist()) for p in co], polys), "faces": len(polys)}


def cut(specs, body, head, arm, h, z0, tone, old=None):
    """Cuts the plates of `specs` (parse()) out of `body` (and `head`): returns ({plate: object}, {plate: under
    object}, stats). `tone`: the bare skin's colour (sRGB) for what is under them; `old`: the old body (under:old)."""
    skins = {}
    plates, unders, stats = {}, {}, {}
    regs = {}
    old_tree = _old_tree(old, h) if old is not None and any(r.get("under", "").startswith("old") for r in specs) else None
    # (level rims first: the meshes change, so before anything is read off them)
    levelled = {}
    for o in (body, head):
        if o is None:
            continue
        zs = [z0 + float(v) * h for rule in specs if (head if rule.get("on") == "head" else body) is o
              for v in rule.get("level", "").split(",") if v.strip()]
        if zs:
            levelled[o.name] = _level(o, zs, h)
    # every plate's place first (an earlier plate keeps what two places share), so that each plate's under knows
    # where the others are (under:old)
    found = {}
    for rule in specs:
        o = head if rule.get("on") == "head" else body
        if o is None:
            stats[rule["name"]] = {"skipped": "no head"}
            continue
        if o.name not in skins:
            skins[o.name] = Skin(o, arm, h, z0)
            smooth_normals(skins[o.name])
            regs[o.name] = np.zeros(len(skins[o.name].faces), dtype=bool)
        skin = skins[o.name]
        reg = region_of(skin, rule, regs[o.name])
        if reg.sum() < 12:
            stats[rule["name"]] = {"skipped": "nothing in its place", "faces": int(reg.sum())}
            continue
        regs[o.name] |= reg
        found[rule["name"]] = (o, skin, reg)
    for rule in specs:
        if rule["name"] not in found:
            continue
        o, skin, reg = found[rule["name"]]
        moved, ust, loose, dome = under_of(skin, reg, rule, regs[o.name] & ~reg, old_tree)
        name = rule["name"]
        below = reg.copy()
        below[list(loose)] = False
        if "gone" in rule:
            parts = rule["gone"].split(",")
            share = float(parts[1]) if len(parts) > 1 else 0.5
            w = sum(skin.weight(b) for b in parts[0].split("+"))
            below &= ~np.array([w[list(f)].mean() > share for f in skin.faces])
        if os.environ.get("PLATES_DEBUG"):
            # (to see why a cut went where it did: every face's place, paint, and what the rule made of it)
            d_, barred_ = depth_inside(skin, rule)
            np.savez(os.path.join(os.environ["PLATES_DEBUG"], name + ".npz"), at=(skin.fc - [0, 0, z0]) / h, reg=reg,
                     depth=d_, barred=barred_, colour=skin.face_colour(),
                     under=np.array([np.mean([moved.get(v, skin.co[v]) for v in f], axis=0) for f in skin.faces]))
        fc = skin.fc[reg]
        plate = _part(o, reg, "plate_tmp_" + name)
        carried = None
        if "carry" in rule:
            parts = rule["carry"].split(",")
            carried = round(_carry(plate, parts[0], set(parts[1].split("+")) if len(parts) > 1 else set()), 3)
        under = _part(o, below, "under_" + name, moved, dome.get("normals"), dome.get("fold"))
        if not dome.get("normals") and "custom_normal" in under.data.attributes:
            under.data.attributes.remove(under.data.attributes["custom_normal"])
        col = under.data.color_attributes.get("Col")
        if col is None:
            col = under.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        # (its tint: his skin's tone, or with tone:near the lit paint round this plate - hair under a crown)
        tone_rule = str(rule.get("tone", "")).split(",")
        own_tone = near_tone(skin, reg) if tone_rule[0] == "near" else None
        if own_tone is not None and len(tone_rule) > 1:
            own_tone = [x * float(tone_rule[1]) for x in own_tone]
        vals = np.tile([x ** (1.0 / 2.2) for x in (own_tone or tone)] + [0.0], len(under.data.loops)).astype(np.float32)
        col.data.foreach_set("color_srgb", vals)
        under.data.color_attributes.active_color = col
        under.data.update()
        plates[name] = plate
        if below.any():
            unders[name] = under
        else:
            bpy.data.objects.remove(under, do_unlink=True)
        stats[name] = {"faces": int(reg.sum()), "on": o.name, "of_head": o is head, "tone": [round(x, 3) for x in own_tone] if own_tone else None,
                       "from": [round(float(v), 3) for v in ((fc.min(axis=0) - [0, 0, z0]) / h)],
                       "to": [round(float(v), 3) for v in ((fc.max(axis=0) - [0, 0, z0]) / h)], "under": ust,
                       "level_points": levelled.get(o.name) if "level" in rule else None, "carried_over": carried}
    # the skin without them
    for oname, reg in regs.items():
        if not reg.any():
            continue
        o = skins[oname].o
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if reg[f.index]], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(o.data)
        bm.free()
        o.data.update()
    return plates, unders, stats
