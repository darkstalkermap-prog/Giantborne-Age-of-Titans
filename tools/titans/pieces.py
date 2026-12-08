"""The titans' look: a generated suit of armour dealt out to the rigid pieces of a harness (fit_body.py --pieces).

The Hollow Titan is an empty harness: every piece of it rides one bone (or a follower between two) unbent, falls off
him as a thing of its own and is drawn back onto him (HollowModel, HollowRig). A generated body skinned as one skin
cannot do that. So its faces are dealt out to the harness's pieces here, and fit_body.py carries each piece into the
rig's rest pose in ONE rigid move - its own bone's turn, not a blend of several - so that with his arms hanging as the
sheet drew them every plate sits exactly where the generator made it, and none is bent.

A generated suit is ONE hull: there is no arm inside the shoulder plate and no thigh inside the skirt, so a piece is a
part of that hull, and the hull is CUT where two pieces meet - along level planes, planes square to a bone, and the
line that parts an arm from the trunk - so every border is a clean edge, not a saw of triangle sides. (The first try
dealt the faces by their bone-heat weights and walked the borders into creases: weights know nothing of plates - the
waist's short bones got no faces at all, the skirt was halved between the thighs - and the borders were ragged.)

  spec:  <piece>=<part>[+<part>...][|joint:<parent>><child>,<share>][|bone:<carrier>] ; ...
    part     <term>&<term>&...    (all of them hold)
    term     z:<a>,<b>            between two heights (shares of his height from the ground; -1 / 2 = no limit)
             <bone>:<t0>,<t1>     between two planes square to that bone, t = 0 at its joint, 1 at the next one's
                                  (-9 / 9 = no limit)
             side:l | side:r      his left (+x) / right half
             arm:l | arm:r        that arm: below the armpit what hangs free of the trunk (found by itself), above it
                                  what lies outside the --pieces-arms line
             body                 neither arm
             front | back         before / behind the trunk's middle
             cloak                the hanging sheet found by --cloak
    joint    the piece rides the game's follower between two bones (HollowModel.joints): it is carried to the rest
             pose by a turn `share` of the way from the parent's to the child's, about the child's joint
    bone     the bone that carries it (default: the joint's child, else the first bone named in its parts)

  --pieces-arms <armpit>,<x0>,<z0>,<x1>,<z1>,...   the armpit's height (below it an arm is a part of the mesh that
             hangs free), and above it the line in the front view (|x|, z in shares, upward) outside which the hull
             is the arm's: the shoulder plate's inner edge.

The first piece in the list whose part takes a face has it. What no piece takes goes to the piece next to it.

Frame holds what the terms are measured against (plain numpy: tools can try a spec on a dump without Blender);
cut() cuts the mesh and deals its faces; split() parts the mesh along the borders (every vertex is then one
piece's); place_normals() gives each place one normal measured before the split, so a border between two pieces is no
line in the light while they sit together; parts() makes each piece an object of its own.
"""
import numpy as np


def parse(spec):
    out = []
    for part in [p for p in spec.replace("\n", "").split(";") if p.strip()]:
        name, _, rule = part.partition("=")
        opts = [x.strip() for x in rule.split("|")]
        d = {"name": name.strip(), "alts": [], "joint": None, "bone": None}
        first_bone = None
        for alt in opts[0].split("+"):
            terms = []
            for tm in alt.split("&"):
                k, _, v = tm.strip().partition(":")
                f = [x.strip() for x in v.split(",")] if v else []
                if k == "z":
                    if float(f[0]) > -1.0:
                        terms.append(("zlo", float(f[0])))
                    if float(f[1]) < 2.0:
                        terms.append(("zhi", float(f[1])))
                elif k == "side":
                    terms.append(("side", 1.0 if f[0] == "l" else -1.0))
                elif k == "arm":
                    terms.append(("arm", 1.0 if f[0] == "l" else -1.0))
                elif k == "body":
                    terms += [("notarm", 1.0), ("notarm", -1.0)]
                elif k in ("front", "back", "cloak"):
                    terms.append((k,))
                else:
                    first_bone = first_bone or k
                    if float(f[0]) > -9.0:
                        terms.append(("tlo", k, float(f[0])))
                    if float(f[1]) < 9.0:
                        terms.append(("thi", k, float(f[1])))
            d["alts"].append(terms)
        for o in opts[1:]:
            k, _, v = o.partition(":")
            if k == "joint":
                pair, _, share = v.partition(",")
                parent, _, child = pair.partition(">")
                d["joint"] = (parent.strip(), child.strip(), float(share or 0.5))
            elif k == "bone":
                d["bone"] = v.strip()
        if d["bone"] is None:
            d["bone"] = d["joint"][1] if d["joint"] else (first_bone or "spine_03")
        out.append(d)
    return out


class Frame:
    """What a spec's terms are measured against: the fitted joints, the trunk's middle, the arms' line."""

    def __init__(self, joints, toward, mid_y, h, z0, arms, cloak_cut=0.0):
        self.joints = {n: np.array(p, dtype=np.float64) for n, p in joints.items()}
        self.toward, self.mid_y, self.h, self.z0, self.cloak_cut = toward, float(mid_y), float(h), float(z0), float(cloak_cut)
        a = [float(x) for x in arms.split(",")] if arms else [0.0]
        self.armpit = a[0]
        self.line_x = np.array(a[1::2] or [9.0])
        self.line_z = np.array(a[2::2] or [0.0])

    def components(self, P, F, key, cloak):
        """Each vertex below the armpit: 0 the trunk and legs, 1 his left arm, 2 his right (-1 above the armpit).
        An arm there is a part of the mesh (its seams welded) that hangs free, off the middle, clear of the ground."""
        zs = (P[:, 2] - self.z0) / self.h
        low = (zs < self.armpit) & ~cloak
        link = np.arange(int(key.max()) + 1)

        def root(a):
            while link[a] != a:
                link[a] = link[link[a]]
                a = link[a]
            return a

        for tri in F:
            ks = [int(key[v]) for v in tri if low[v]]
            for a, b in zip(ks, ks[1:]):
                ra, rb = root(a), root(b)
                if ra != rb:
                    link[ra] = rb
        rt = np.array([root(int(k)) for k in key])
        comp = np.where(low, 0, -1)
        seen = []
        for r in np.unique(rt[low]):
            m = low & (rt == r)
            x = float(P[m, 0].mean() / self.h)
            if m.sum() >= 60 and abs(x) > 0.13 and zs[m].min() > 0.2:
                comp[m] = 1 if x > 0 else 2
                seen.append({"vertices": int(m.sum()), "x": round(x, 3), "z": [round(float(zs[m].min()), 3), round(float(zs[m].max()), 3)]})
        return comp, seen

    def field(self, term, P, comp, cloak):
        """A term's margin at each point (shares of his height; inside is positive), and where it is smooth - where
        the hull may be cut along its zero (a part found as a free-hanging piece of mesh has no such line)."""
        k = term[0]
        smooth = np.ones(len(P), dtype=bool)
        zs = (P[:, 2] - self.z0) / self.h
        if k == "zlo":
            return zs - term[1], smooth
        if k == "zhi":
            return term[1] - zs, smooth
        if k in ("tlo", "thi"):
            a, b = self.joints[term[1]], self.joints[self.toward[term[1]]]
            ab = b - a
            ln = float(np.linalg.norm(ab))
            t = ((P - a) @ ab) / (ln * ln)
            return ((t - term[2]) if k == "tlo" else (term[2] - t)) * ln / self.h, smooth
        if k == "side":
            return term[1] * P[:, 0] / self.h, smooth
        if k == "front":
            return (self.mid_y - P[:, 1]) / self.h, smooth
        if k == "back":
            return (P[:, 1] - self.mid_y) / self.h, smooth
        if k == "cloak":
            return np.where(cloak, 1.0, -1.0), ~smooth
        sgn = term[1]
        below = zs < self.armpit
        v = np.where(below, np.where(comp == (1 if sgn > 0 else 2), 1.0, -1.0),
                     sgn * P[:, 0] / self.h - np.interp(zs, self.line_z, self.line_x))
        return (v if k == "arm" else -v), ~below

    def takes(self, alts, P, F, comp, cloak, tol=0.0):
        """Which faces a piece's parts take (a face is inside a term when its corners are, on the whole)."""
        hit = np.zeros(len(F), dtype=bool)
        for terms in alts:
            ok = np.ones(len(F), dtype=bool)
            for tm in terms:
                v, _ = self.field(tm, P, comp, cloak)
                ok &= (v[F] > 0).all(axis=1) if tm[0] == "cloak" else (v[F].mean(axis=1) > tol)
            hit |= ok
        return hit

    def deal(self, specs, P, F, comp, cloak):
        """Each face's piece without cutting anything (a try: the borders follow the triangles)."""
        lab = np.full(len(F), -1, dtype=np.int64)
        for pi, p in enumerate(specs):
            lab[self.takes(p["alts"], P, F, comp, cloak) & (lab < 0)] = pi
        return lab


def _neighbours(F, key):
    edges = {}
    for fi, f in enumerate(F):
        ks = [int(key[v]) for v in f]
        for a, b in zip(ks, ks[1:] + ks[:1]):
            if a != b:
                edges.setdefault((a, b) if a < b else (b, a), []).append(fi)
    nbr = [[] for _ in range(len(F))]
    for fs in edges.values():
        for a in fs:
            for b in fs:
                if a != b:
                    nbr[a].append(b)
    return nbr


def settle(lab, F, key, keep_whole=()):
    """What no piece took goes to the piece next to it; a scrap of a piece cut off from its bulk (a few faces) goes
    to what surrounds it. keep_whole: pieces whose scraps stay (the cloak's tatters). Returns (labels, counts)."""
    lab = lab.copy()
    nbr = _neighbours(F, key)
    left = int((lab < 0).sum())
    front = [f for f in range(len(F)) if lab[f] >= 0 and any(lab[g] < 0 for g in nbr[f])]
    while front:
        nxt = []
        for f in front:
            for g in nbr[f]:
                if lab[g] < 0:
                    lab[g] = lab[f]
                    nxt.append(g)
        front = nxt
    lab[lab < 0] = 0
    moved = 0
    for _ in range(3):
        seen = np.zeros(len(F), dtype=bool)
        comps = {}
        for s0 in range(len(F)):
            if seen[s0]:
                continue
            comp, stack = [], [s0]
            seen[s0] = True
            while stack:
                f = stack.pop()
                comp.append(f)
                for g in nbr[f]:
                    if not seen[g] and lab[g] == lab[s0]:
                        seen[g] = True
                        stack.append(g)
            comps.setdefault(int(lab[s0]), []).append(comp)
        changed = False
        for pi, cs in comps.items():
            if pi in keep_whole:
                continue
            bulk = max(len(c) for c in cs)
            for c in cs:
                if len(c) == bulk or len(c) > max(30, 0.1 * bulk):
                    continue
                around = {}
                for f in c:
                    for g in nbr[f]:
                        if lab[g] != pi:
                            around[int(lab[g])] = around.get(int(lab[g]), 0) + 1
                if around:
                    lab[c] = max(around, key=around.get)
                    moved += len(c)
                    changed = True
        if not changed:
            break
    return lab, {"untaken": left, "scraps_moved": moved}


def cut(o, specs, frame, cloak_v, snap=0.0012):
    """Cuts `o`'s mesh along every piece's borders and deals its faces. Returns (labels: each face's piece; src: for
    each vertex now, its row in the arrays grown by `born`; born: [(row a, row b, t)] - a new vertex lies t of the
    way from a to b, in the order they were made; cloak: each vertex now, is it the sheet's; stats)."""
    import bmesh
    me = o.data
    M = np.array(o.matrix_world, dtype=np.float64)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    n0 = len(bm.verts)
    l_idx = bm.verts.layers.int.new("idx")
    l_comp = bm.verts.layers.int.new("comp")
    l_cloak = bm.verts.layers.int.new("is_cloak")
    l_piece = bm.faces.layers.int.get("piece") or bm.faces.layers.int.new("piece")

    def world():
        return np.array([v.co[:] for v in bm.verts], dtype=np.float64) @ M[:3, :3].T + M[:3, 3]

    def weld(P):
        _, key = np.unique(np.round(P / (1e-4 * frame.h)).astype(np.int64), axis=0, return_inverse=True)
        return key.ravel()

    P = world()
    F = np.array([[v.index for v in f.verts] for f in bm.faces], dtype=np.int64)
    comp0, arms_seen = frame.components(P, F, weld(P), np.asarray(cloak_v, dtype=bool))
    for v in bm.verts:
        v[l_idx] = v.index
        v[l_comp] = int(comp0[v.index])
        v[l_cloak] = int(cloak_v[v.index])
    for f in bm.faces:
        f[l_piece] = -1
    born = []
    cuts = 0
    Minv = np.linalg.inv(M)
    for pi, p in enumerate(specs):
        for terms in p["alts"]:
            for ti, tm in enumerate(terms):
                if tm[0] == "cloak":
                    continue
                bm.verts.index_update()
                bm.faces.index_update()
                P = world()
                comp = np.array([v[l_comp] for v in bm.verts])
                cloak = np.array([v[l_cloak] for v in bm.verts], dtype=bool)
                faces = list(bm.faces)
                F = np.array([[v.index for v in f.verts] for f in faces], dtype=np.int64)
                free = np.array([f[l_piece] < 0 for f in faces])
                near = free.copy()   # the faces this plane may cut: not yet dealt, and partly inside the part's other terms
                for tj, other in enumerate(terms):
                    if tj != ti:
                        vo, _ = frame.field(other, P, comp, cloak)
                        near &= (vo[F] > -snap).any(axis=1)
                g, smooth = frame.field(tm, P, comp, cloak)
                on = np.abs(g) < snap
                edges = set()
                for fi in np.nonzero(near)[0]:
                    edges.update(faces[fi].edges)
                marked = set()
                for e in edges:
                    a, b = e.verts
                    ga, gb = float(g[a.index]), float(g[b.index])
                    if on[a.index] or on[b.index] or ga * gb > 0.0 or not (smooth[a.index] and smooth[b.index]):
                        continue
                    t = ga / (ga - gb)
                    at = (1.0 - t) * P[a.index] + t * P[b.index]
                    ia, ib, ca, cb = a[l_idx], b[l_idx], a[l_comp], b[l_comp]
                    ka, kb = a[l_cloak], b[l_cloak]
                    _, nv = bmesh.utils.edge_split(e, a, t)
                    nv.co = (Minv[:3, :3] @ at + Minv[:3, 3]).tolist()
                    nv[l_idx] = n0 + len(born)
                    nv[l_comp] = max(ca, cb)
                    low = (at[2] - frame.z0) / frame.h <= frame.cloak_cut + 1e-6
                    nv[l_cloak] = int((ka and kb) or ((ka or kb) and low))
                    born.append((int(ia), int(ib), float(t)))
                    marked.add(nv)
                    cuts += 1
                for fi in np.nonzero(near)[0]:
                    for v in faces[fi].verts:
                        if v.index >= 0 and v.index < len(on) and on[v.index]:
                            marked.add(v)
                if marked:
                    bmesh.ops.connect_verts(bm, verts=list(marked), check_degenerate=True)
                    big = [f for f in bm.faces if len(f.verts) > 3]
                    if big:
                        bmesh.ops.triangulate(bm, faces=big)
        bm.verts.index_update()
        bm.faces.index_update()
        P = world()
        comp = np.array([v[l_comp] for v in bm.verts])
        cloak = np.array([v[l_cloak] for v in bm.verts], dtype=bool)
        faces = list(bm.faces)
        F = np.array([[v.index for v in f.verts] for f in faces], dtype=np.int64)
        take = frame.takes(p["alts"], P, F, comp, cloak, 1e-7)
        for fi in np.nonzero(take)[0]:
            if faces[fi][l_piece] < 0:
                faces[fi][l_piece] = pi
    big = [f for f in bm.faces if len(f.verts) > 3]
    if big:
        bmesh.ops.triangulate(bm, faces=big)
    bm.verts.index_update()
    bm.faces.index_update()
    P = world()
    F = np.array([[v.index for v in f.verts] for f in bm.faces], dtype=np.int64)
    lab = np.array([f[l_piece] for f in bm.faces], dtype=np.int64)
    keep = {pi for pi, p in enumerate(specs) if any(tm[0] == "cloak" for terms in p["alts"] for tm in terms)}
    lab, counts = settle(lab, F, weld(P), keep)
    for f in bm.faces:
        f[l_piece] = int(lab[f.index])
    src = np.array([v[l_idx] for v in bm.verts], dtype=np.int64)
    cloak = np.array([v[l_cloak] for v in bm.verts], dtype=bool)
    bm.to_mesh(me)
    bm.free()
    me.update()
    zs = (P[:, 2] - frame.z0) / frame.h
    stats = {"faces": int(len(F)), "vertices_made": len(born), "arms_below_armpit": arms_seen, "pieces": {}}
    stats.update(counts)
    for pi, p in enumerate(specs):
        m = lab == pi
        if m.any():
            vs = np.unique(F[m])
            stats["pieces"][p["name"]] = {"faces": int(m.sum()), "bone": p["bone"],
                                          "x": [round(float(P[vs, 0].min() / frame.h), 3), round(float(P[vs, 0].max() / frame.h), 3)],
                                          "z": [round(float(zs[vs].min()), 3), round(float(zs[vs].max()), 3)]}
        else:
            stats["pieces"][p["name"]] = {"faces": 0}
    return lab, src, born, cloak, stats


def grow(A, born):
    """A per-vertex array with a row for every vertex cut() made (between the two it was cut between)."""
    rows = list(A)
    for ia, ib, t in born:
        rows.append(rows[ia] * (1.0 - t) + rows[ib] * t)
    return np.array(rows)


def split(o, lab):
    """Parts `o`'s mesh along the borders between pieces: afterwards every vertex belongs to one piece's faces only.
    Returns (orig: for each vertex now, the vertex it was; vlab: each vertex's piece; flab: each face's piece)."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(o.data)
    fl = bm.faces.layers.int.get("piece") or bm.faces.layers.int.new("piece")
    vo = bm.verts.layers.int.get("orig") or bm.verts.layers.int.new("orig")
    bm.faces.ensure_lookup_table()
    bm.verts.ensure_lookup_table()
    for f in bm.faces:
        f[fl] = int(lab[f.index])
    for v in bm.verts:
        v[vo] = v.index
    border = [e for e in bm.edges if len({f[fl] for f in e.link_faces}) > 1]
    bmesh.ops.split_edges(bm, edges=border)
    # (two pieces that meet in a corner only still share its vertex)
    for v in list(bm.verts):
        groups = {}
        for f in v.link_faces:
            groups.setdefault(f[fl], []).append(f)
        if len(groups) > 1:
            for fs in list(groups.values())[1:]:
                for f in fs:
                    bmesh.utils.face_vert_separate(f, v)
    bm.to_mesh(o.data)
    bm.free()
    o.data.update()
    me = o.data
    orig = np.empty(len(me.vertices), dtype=np.int32)
    me.attributes["orig"].data.foreach_get("value", orig)
    flab = np.empty(len(me.polygons), dtype=np.int32)
    me.attributes["piece"].data.foreach_get("value", flab)
    vlab = np.full(len(me.vertices), -1, dtype=np.int64)
    for p in me.polygons:
        for v in p.vertices:
            vlab[v] = flab[p.index]
    return orig, vlab, flab


def place_normals(skin):
    """One normal for every place on the skin (its seams and the pieces' borders welded by position): [vertex, 3]."""
    acc = np.zeros((skin.nk, 3))
    for fi, f in enumerate(skin.faces):
        for v in f:
            acc[skin.key[v]] += skin.fn[fi] * skin.fa[fi]
    acc /= np.maximum(np.linalg.norm(acc, axis=1, keepdims=True), 1e-12)
    return acc[skin.key]


def parts(o, specs, part_of):
    """Each piece of `o` as an object of its own, named as the piece (part_of: plates._part). {name: object}."""
    me = o.data
    flab = np.empty(len(me.polygons), dtype=np.int32)
    me.attributes["piece"].data.foreach_get("value", flab)
    out = {}
    for pi, p in enumerate(specs):
        keep = flab == pi
        if keep.sum() < 4:
            continue
        out[p["name"]] = part_of(o, keep, p["name"])
    return out


def dump(path, o_world, F, key, fn, colour, joints, cloak, mid_y, h, z0):
    """What a spec is tried on outside Blender (PIECES_DEBUG=<npz>)."""
    names = sorted(joints)
    np.savez(path, co=o_world, faces=F, key=key, fn=fn, colour=colour, joint_names=np.array(names),
             joints=np.array([joints[n] for n in names]), cloak=cloak, mid_y=mid_y, h=h, z0=z0)
