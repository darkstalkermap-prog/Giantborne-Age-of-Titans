"""The Frostbound Titan's ice relief (look step 1): his body's skin broken into ice - crystal facets of different
heights, the seams between them, a few proud shards, frost and hairline cracks - baked in Blender onto his game mesh's
own UVs, so the body keeps its mesh, its weights and its outline (and so his hits) and only its surface changes.

    $GIANT_VENV/bin/python tools/giant/kit/frostbound_relief.py <frostbound.glb> <frostbound_orm.png> <out dir>

writes <out dir>/frostbound_relief.png (512 px, as his albedo: the people's share is nearly full; RGB: the
tangent-space normal's X and Y, OpenGL, Y up; B the relief's height, 0.5 the old surface, deeper darker), read by
assets/shaders/frostbound_body.gdshader over the atlas's own UVs.

From the game's own model: the body (its palette's skin band only, from the orm map's B; the kilt, the loincloth, the
belt and his hair keep theirs; the face keeps its features, the relief only in its lines) is subdivided twice and
displaced along its normals by the ice; Cycles bakes the displaced copy onto the game mesh (the NORMAL pass and the
height as an EMIT pass: no sampling, so a bake is the same every time).

Ported from the project's look study (the titans' relief); the cracks are toned down from the study's (narrower and
shallower seams, fewer and lower proud shards, fainter hairlines), which read more broken than frozen up close.
"""
import os
import sys
import time

import bpy
import numpy as np

KIT = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, KIT)
import people_bake as pbk  # noqa: E402

TEX = 512
LEVELS = 2          # the displaced copy: twice subdivided (about 143,000 faces; the body is 8,931)
SEED = 901
# the ice, in units of s = his height / 24 (1.17 m on the 28 m titan): the study's values, the cracks toned down
FACET_CELL = 1.5
FACET_LIFT = 0.26       # the study: 0.38
CRACK_WIDTH = 0.07      # the study: 0.12 (the seam's half-width at its lip)
CRACK_DEPTH = 0.11      # the study: 0.3
SHARD_CELL = 3.4
SHARD_SHARE = 0.12      # the study: 0.2 of the big cells stand proud
SHARD_HEIGHT = 0.32     # the study: 0.6
HAIR_CELL = 0.35
HAIR_DEPTH = 0.018      # the study: 0.05
FROST = 0.04
FACE_KEEP = 0.65        # the face's share of the relief taken away


def log(*a):
    print("[frostbound_relief]", *a, flush=True)


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def voronoi(P, cell, seed):
    """(F1, F2, cell id) of points P (n, 3) against jittered feature points one per lattice cell of `cell` m."""
    Q = P / cell
    base = np.floor(Q).astype(np.int64)
    f1 = np.full(len(P), np.inf)
    f2 = np.full(len(P), np.inf)
    cid = np.zeros(len(P), np.int64)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = base + np.array([dx, dy, dz])
                j = np.stack([pbk._hash3(c[:, 0], c[:, 1], c[:, 2], seed + k) for k in range(3)], -1)
                fp = c + 0.15 + 0.7 * j
                d = np.linalg.norm(Q - fp, axis=1)
                ids = (c[:, 0] * 73856093) ^ (c[:, 1] * 19349663) ^ (c[:, 2] * 83492791)
                closer = d < f1
                f2 = np.where(closer, f1, np.minimum(f2, d))
                cid = np.where(closer, ids, cid)
                f1 = np.where(closer, d, f1)
    return f1 * cell, f2 * cell, cid


def cell_rand(cid, seed):
    h = (cid ^ (seed * 2654435761)) & 0xFFFFFFFF
    h = (h ^ (h >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def ice_relief(P, s):
    """Height (m) of the ice at P (n, 3)."""
    f1, f2, cid = voronoi(P, FACET_CELL * s, SEED)
    lift = (cell_rand(cid, 5) - 0.5) * FACET_LIFT * s
    crack = 1.0 - smooth(f2 - f1, 0.0, CRACK_WIDTH * s)
    h = lift - crack * CRACK_DEPTH * s
    g1, _g2, gid = voronoi(P, SHARD_CELL * s, SEED + 10)
    proud = (cell_rand(gid, 7) > 1.0 - SHARD_SHARE) * np.clip(1.0 - g1 / (1.4 * s), 0.0, 1.0)
    h += proud * SHARD_HEIGHT * s
    m1, m2, _ = voronoi(P, HAIR_CELL * s, SEED + 20)
    h -= (1.0 - smooth(m2 - m1, 0.0, 0.03 * s)) * HAIR_DEPTH * s
    h += (pbk.fbm(P / s, 6.0, SEED + 24, 3) - 0.5) * FROST * s
    return h


def arrays(ob):
    me = ob.data
    n = len(me.vertices)
    co = np.empty(n * 3)
    me.vertices.foreach_get("co", co)
    no = np.empty(n * 3)
    me.vertices.foreach_get("normal", no)
    mw = np.array(ob.matrix_world)
    P = co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]
    N = no.reshape(-1, 3) @ mw[:3, :3].T
    return P, N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-12)


def set_world(ob, P):
    inv = np.linalg.inv(np.array(ob.matrix_world))
    ob.data.vertices.foreach_set("co", (P @ inv[:3, :3].T + inv[:3, 3]).ravel())
    ob.data.update()


def point_attr(ob, name, values):
    me = ob.data
    a = me.attributes.get(name) or me.attributes.new(name, "FLOAT", "POINT")
    a.data.foreach_set("value", np.asarray(values, np.float64).ravel())


def read_attr(ob, name):
    a = ob.data.attributes[name]
    out = np.empty(len(a.data))
    a.data.foreach_get("value", out)
    return out


def smooth_values(ob, v, iterations):
    me = ob.data
    e = np.empty(len(me.edges) * 2, np.int64)
    me.edges.foreach_get("vertices", e)
    e = e.reshape(-1, 2)
    for _ in range(iterations):
        acc = np.zeros_like(v)
        cnt = np.zeros_like(v)
        np.add.at(acc, e[:, 0], v[e[:, 1]])
        np.add.at(acc, e[:, 1], v[e[:, 0]])
        np.add.at(cnt, e[:, 0], 1.0)
        np.add.at(cnt, e[:, 1], 1.0)
        v = 0.5 * v + 0.5 * acc / np.maximum(cnt, 1.0)
    return v


def band_mask(ob, orm_path):
    """Per-vertex share of the palette's skin band (1) from the orm map's B at the vertex's UVs."""
    from PIL import Image
    img = np.asarray(Image.open(orm_path).convert("RGB"))
    hgt, wid = img.shape[:2]
    me = ob.data
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    vi = np.empty(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", vi)
    x = np.clip((uv[:, 0] * wid).astype(int), 0, wid - 1)
    y = np.clip(((1.0 - uv[:, 1]) * hgt).astype(int), 0, hgt - 1)
    skin = ((img[y, x, 2].astype(np.float64) / 255.0 * 5.0).astype(int) == 1).astype(np.float64)
    acc = np.zeros(len(me.vertices))
    cnt = np.zeros(len(me.vertices))
    np.add.at(acc, vi, skin)
    np.add.at(cnt, vi, 1.0)
    return acc / np.maximum(cnt, 1.0)


def subdivided_copy(ob, levels, name):
    cp = ob.copy()
    cp.data = ob.data.copy()
    cp.name = name
    bpy.context.scene.collection.objects.link(cp)
    for m in list(cp.modifiers):
        cp.modifiers.remove(m)
    mod = cp.modifiers.new("subd", "SUBSURF")
    mod.levels = levels
    mod.render_levels = levels
    mod.quality = 2
    mod.uv_smooth = "NONE"          # the UVs interpolate linearly: the atlas's islands stay where they were
    bpy.context.view_layer.objects.active = cp
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return cp


def bake(low, high, H, passes=(("normal", "NORMAL"), ("height", "EMIT"))):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    scene.render.threads_mode = "FIXED"
    scene.render.threads = int(os.environ.get("BAKE_THREADS", "2"))
    hm = bpy.data.materials.new("relief")
    hm.use_nodes = True
    nt = hm.node_tree
    at = nt.nodes.new("ShaderNodeAttribute")
    at.attribute_name = "relief"
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(at.outputs["Fac"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], nt.nodes["Material Output"].inputs["Surface"])
    high.data.materials.clear()
    high.data.materials.append(hm)
    got = {}
    for name, btype in passes:
        img = bpy.data.images.new("fb_" + name, TEX, TEX, alpha=False, float_buffer=True)
        img.colorspace_settings.name = "Non-Color"
        mat = bpy.data.materials.new("bake_" + name)
        mat.use_nodes = True
        node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = img
        mat.node_tree.nodes.active = node
        low.data.materials.clear()
        low.data.materials.append(mat)
        bpy.ops.object.select_all(action="DESELECT")
        high.select_set(True)
        low.select_set(True)
        bpy.context.view_layer.objects.active = low
        t = time.time()
        bpy.ops.object.bake(type=btype, use_selected_to_active=True, cage_extrusion=0.02 * H,
                            max_ray_distance=0.04 * H, normal_space="TANGENT", margin=8, use_clear=True)
        got[name] = np.array(img.pixels[:], np.float32).reshape(TEX, TEX, 4)
        log(f"baked {name} {TEX}px in {time.time() - t:.0f}s")
    low.data.materials.clear()
    return got


def main(glb, orm, out):
    from PIL import Image
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb)
    body = bpy.data.objects["frostbound"]
    for ob in list(bpy.data.objects):
        if ob is not body and ob is not body.parent:
            bpy.data.objects.remove(ob, do_unlink=True)
    for m in list(body.modifiers):
        body.modifiers.remove(m)
    P, _N = arrays(body)
    H = float(P[:, 2].max() - P[:, 2].min())
    s = H / 24.0
    mask = band_mask(body, orm)
    mask = np.clip(smooth_values(body, mask, 3) * 1.4 - 0.2, 0.0, 1.0)
    head = smooth(P[:, 2], H * 0.78, H * 0.84) * smooth(-P[:, 1], 0.0, H * 0.02)
    point_attr(body, "matter", mask * (1.0 - FACE_KEEP * smooth_values(body, head, 3)))
    high = subdivided_copy(body, LEVELS, "frostbound_hi")
    HP, HN = arrays(high)
    w = read_attr(high, "matter")
    h = ice_relief(HP, s) * w
    set_world(high, HP + HN * h[:, None])
    point_attr(high, "relief", np.clip(0.5 + h / (2.0 * 0.5 * s), 0.0, 1.0))
    log(f"{len(P)} body vertices, {H:.2f} m, ice share {mask.mean():.2f}; high {len(HP)} vertices, relief "
        f"{h.min():.2f} to {h.max():.2f} m ({time.time() - t0:.0f}s)")
    got = bake(body, high, H)
    # the same copy without the ice: its normals are what the subdivision alone changes (the limbs rounder, the
    # fingers and the open edges pulled in); taken away, the map holds the ice and nothing of the subdivision
    plain = subdivided_copy(body, LEVELS, "frostbound_plain")
    base = bake(body, plain, H, (("normal", "NORMAL"),))["normal"]
    nrm = got["normal"].copy()
    nrm[..., :2] = np.clip(0.5 + (got["normal"][..., :2] - base[..., :2]), 0.0, 1.0)
    hgt = got["height"]
    rgb = np.stack([nrm[..., 0], nrm[..., 1], hgt[..., 0]], -1)
    # outside the body's islands: flat and at the surface (no seam mips)
    empty = (np.abs(nrm[..., 2]) < 1e-6) & (np.abs(nrm[..., 0]) < 1e-6)
    rgb[empty] = (0.5, 0.5, 0.5)
    rgb = np.flipud(np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8))
    os.makedirs(out, exist_ok=True)
    Image.fromarray(rgb, "RGB").save(os.path.join(out, "frostbound_relief.png"), optimize=True)
    log(f"done in {time.time() - t0:.0f}s")


if __name__ == "__main__":
    main(*sys.argv[1:4])
