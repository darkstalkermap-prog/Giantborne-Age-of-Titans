"""The titans' look pilot: fit a generated body onto a titan's own skeleton, so that his clips, plates and hit shapes stay.

  blender -b -P tools/titans/fit_body.py -- --body <generated body .glb> --rig assets/creatures/stormcaller.glb \
      --rig-body stormcaller --name cinder --out-dir assets/creatures [--check-dir <dir for the check renders>]

The generated body (a static, textured mesh standing in about the rig's rest pose, facing -Y in Blender) is
  1. scaled to the old body's height, stood on its ground and centred on its trunk;
  2. given skin weights by bone heat against a copy of the rig whose limb joints are moved, in depth only, onto the
     generated limbs (an image-made body keeps its arms in the picture plane; the rig's forearms come forward);
  3. carried into the rig's true rest pose with those weights (each bone: its fitted joint onto the real one, its fitted
     direction onto the real one), so the body is skinned exactly as the clips expect;
  4. bound to the untouched rig and written as <name>.glb (mesh `<name>`, the rig's bones by name, no clips, no images)
     with its texture beside it as <name>_albedo.png.
Prints FIT_STATS {...}. Blender 5.x as a program (the giant's kit uses the bpy module; this needs only the operators).
"""
import json
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

A = sys.argv[sys.argv.index("--") + 1:]


def arg(name, default=None):
    return A[A.index(name) + 1] if name in A else default


BODY, RIG, RIG_BODY, NAME, OUT = arg("--body"), arg("--rig"), arg("--rig-body"), arg("--name"), arg("--out-dir")
CHECK = arg("--check-dir", OUT)
TEX = int(arg("--texture", "1024"))
# the bone each bone points along (its direction in the rest pose), and whose turn a leaf bone follows
TOWARD = {"clavicle_l": "upperarm_l", "upperarm_l": "lowerarm_l", "lowerarm_l": "hand_l", "thigh_l": "calf_l", "calf_l": "foot_l",
          "foot_l": "ball_l", "clavicle_r": "upperarm_r", "upperarm_r": "lowerarm_r", "lowerarm_r": "hand_r", "thigh_r": "calf_r",
          "calf_r": "foot_r", "foot_r": "ball_r", "pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03",
          "spine_03": "neck_01", "neck_01": "head"}
FOLLOWS = {"hand_l": "lowerarm_l", "hand_r": "lowerarm_r", "ball_l": "foot_l", "ball_r": "foot_r", "head": "neck_01"}
DEPTH_FIT = ["upperarm", "lowerarm", "hand", "calf", "foot"]


def import_glb(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def world_verts(o):
    n = len(o.data.vertices)
    co = np.empty(n * 3, dtype=np.float32)
    o.data.vertices.foreach_get("co", co)
    co = co.reshape(n, 3)
    m = np.array(o.matrix_world)
    return co @ m[:3, :3].T + m[:3, 3]


def only(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def trunk_y(v, h):
    """The trunk's middle in depth: the chest's vertices near the centre line."""
    pick = v[(v[:, 2] > 0.6 * h) & (v[:, 2] < 0.78 * h) & (np.abs(v[:, 0]) < 0.06 * h)]
    return float((pick[:, 1].min() + pick[:, 1].max()) / 2) if len(pick) else 0.0


def load_rig(keep=()):
    """The rig, the old body, and the rig's other meshes named in `keep` (name -> object); the rest is dropped."""
    objs = import_glb(RIG)
    arm = next(o for o in objs if o.type == "ARMATURE")
    old = next(o for o in objs if o.type == "MESH" and o.name.split(".")[0] == RIG_BODY)
    extra = {}
    for o in objs:
        if o in (arm, old):
            continue
        if o.type == "MESH" and o.name.split(".")[0] in keep:
            extra[o.name.split(".")[0]] = o
        else:
            bpy.data.objects.remove(o, do_unlink=True)
    return arm, old, extra


def group_weights(o, group):
    gi = o.vertex_groups[group].index
    return np.array([next((g.weight for g in v.groups if g.group == gi), 0.0) for v in o.data.vertices])


def unit(v):
    return v / max(float(np.linalg.norm(v)), 1e-9)


SLABS = [x for x in arg("--slabs", "pauldron_l,pauldron_r,lodestone,bracer,greave_l,greave_r").split(",") if x]
SLAB_BONE = {"pauldron_l": "upperarm_l", "pauldron_r": "upperarm_r", "lodestone": "spine_03", "bracer": "lowerarm_r",
             "greave_l": "calf_l", "greave_r": "calf_r"}
GRIP = arg("--grip", "rod")           # the rig's mesh the right hand holds (its long axis is the haft's line)
GRIP_SIDE = arg("--grip-side", "_r")
GRIP_RADIUS = float(arg("--grip-radius", "0.55"))
BANDS = arg("--bands", RIG.replace(".glb", "_orm.png") if RIG else None)   # the old body's palette bands (blue x 5: 1 = skin)

bpy.ops.wm.read_factory_settings(use_empty=True)
arm, old, extra = load_rig((GRIP,))
# the haft's line in the rest pose, and where the old body's hands point (from each wrist to the hand's middle)
grip_line = None
if GRIP in extra:
    rv = world_verts(extra[GRIP])
    c = rv.mean(axis=0)
    grip_line = (c, np.linalg.eigh(np.cov((rv - c).T))[1][:, 2])
    bpy.data.objects.remove(extra[GRIP], do_unlink=True)
ov = world_verts(old)
old_hand = {}
for side in ("_l", "_r"):
    hv = ov[group_weights(old, "hand" + side) > 0.5]
    wrist = np.array(arm.matrix_world @ arm.data.bones["hand" + side].head_local)
    if len(hv) > 20:
        old_hand[side] = unit(hv.mean(axis=0) - wrist)
h_old, zmin_old = float(ov[:, 2].max() - ov[:, 2].min()), float(ov[:, 2].min())
real = {b.name: (arm.matrix_world @ b.head_local).copy() for b in arm.data.bones}

# ---- 1. the generated body, scaled and stood where the old one stands
meshes = [o for o in import_glb(BODY) if o.type == "MESH"]
for o in meshes:
    only(o)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
only(meshes[0])
for o in meshes:
    o.select_set(True)
if len(meshes) > 1:
    bpy.ops.object.join()
gen = bpy.context.view_layer.objects.active
for o in list(bpy.data.objects):
    if o.type == "EMPTY":
        bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
gv = world_verts(gen)
s = h_old / float(gv[:, 2].max() - gv[:, 2].min())
gen.scale = (s, s, s)
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
gv = world_verts(gen)
trunk = gv[(gv[:, 2] > 0.5 * h_old + gv[:, 2].min()) & (gv[:, 2] < 0.8 * h_old + gv[:, 2].min())]
gen.location = (-float(np.median(trunk[:, 0])), 0.0, zmin_old - float(gv[:, 2].min()))
bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
gv = world_verts(gen)
gen.location = (0.0, trunk_y(ov - [0, 0, zmin_old], h_old) - trunk_y(gv - [0, 0, zmin_old], h_old), 0.0)
bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
gv = world_verts(gen)

# ---- 2. the rig's copy with its limb joints moved in depth onto the generated limbs; weights by bone heat
fitted = {n: p.copy() for n, p in real.items()}
moved = {}
for base in DEPTH_FIT:
    for side in ("_l", "_r"):
        n = base + side
        p = real[n]
        near = gv[(gv[:, 0] - p.x) ** 2 + (gv[:, 2] - p.z) ** 2 < (0.035 * h_old) ** 2]
        if len(near) >= 12:
            fitted[n].y = float((near[:, 1].min() + near[:, 1].max()) / 2)
            moved[n] = round(fitted[n].y - p.y, 2)
inv = arm.matrix_world.inverted()
names = [b.name for b in arm.data.bones]
nv = len(gen.data.vertices)


def weigh():
    """Bone-heat weights of the body against the rig's copy with its joints at `fitted` (limb bones pointing at their
    child joint, as bone heat wants). Returns (weights [vertex, bone], vertices left bare)."""
    only(gen)
    if gen.parent is not None:
        bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    for m in list(gen.modifiers):
        gen.modifiers.remove(m)
    gen.vertex_groups.clear()
    only(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    for eb in arm.data.edit_bones:
        eb.use_connect = False
    for eb in arm.data.edit_bones:
        eb.head = inv @ fitted[eb.name]
    for eb in arm.data.edit_bones:
        if eb.name in TOWARD:
            eb.tail = inv @ fitted[TOWARD[eb.name]]
        elif eb.name in FOLLOWS:   # a leaf: on along its parent's line, a length that suits a hand, a toe or a head
            d = (fitted[eb.name] - fitted[FOLLOWS[eb.name]]).normalized()
            eb.tail = inv @ (fitted[eb.name] + d * 0.06 * h_old)
        else:
            eb.tail = eb.head + Vector((0, 0, 0.02 * h_old))
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    gen.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    groups = {g.index: g.name for g in gen.vertex_groups}
    w = np.zeros((nv, len(names)), dtype=np.float64)
    for v in gen.data.vertices:
        for g in v.groups:
            if groups[g.group] in names:
                w[v.index, names.index(groups[g.group])] = g.weight
    return w, int((w.sum(axis=1) < 1e-6).sum())


# The arms: a generated body does not hold its arms just where the rig's are, so the elbow and the wrist are found on
# the body itself. A first weighting (joints moved in depth only) tells which vertices are an arm; along the line
# from its shoulder to its fingertips the elbow and the wrist are set at the rig's own proportions (the hand taken
# as a third of the arm's two bones), each centred in the limb there. Then the body is weighted again.
W, unweighted = weigh()
arm_fit = {}
if unweighted <= 0.02 * nv:
    for side in ("_l", "_r"):
        sh = np.array(fitted["upperarm" + side])
        lu = (real["lowerarm" + side] - real["upperarm" + side]).length
        lf = (real["hand" + side] - real["lowerarm" + side]).length
        own = sum(W[:, names.index(b + side)] for b in ("upperarm", "lowerarm", "hand"))
        limb = gv[own > 0.5]
        if len(limb) < 50:
            continue
        far = np.linalg.norm(limb - sh, axis=1)
        tip = limb[far >= np.quantile(far, 0.97)].mean(axis=0)
        axis, reach = (tip - sh) / np.linalg.norm(tip - sh), float(np.linalg.norm(tip - sh))
        for bone, frac in (("lowerarm", lu / ((lu + lf) * 1.34)), ("hand", 1.0 / 1.34)):
            at = sh + axis * reach * frac
            ring = limb[np.abs((limb - at) @ axis) < 0.012 * h_old]
            if len(ring) >= 8:
                at = (ring.min(axis=0) + ring.max(axis=0)) / 2
            fitted[bone + side] = Vector(at.tolist())
        arm_fit[side] = {"reach": round(reach, 2), "elbow": [round(float(x), 2) for x in fitted["lowerarm" + side]],
                         "wrist": [round(float(x), 2) for x in fitted["hand" + side]]}
    W, unweighted = weigh()
skinning = "bone heat"
if unweighted > 0.02 * nv:   # bone heat failed on this mesh: weights by distance to the bones instead
    skinning = "distance to the bones (bone heat left %d vertices bare)" % unweighted
    segs = [(np.array(fitted[n]), np.array(fitted[TOWARD[n]]) if n in TOWARD else np.array(fitted[n]) + [0, 0, 0.02 * h_old]) for n in names]
    D = np.empty((nv, len(names)))
    for i, (a, b) in enumerate(segs):
        ab = b - a
        t = np.clip(((gv - a) @ ab) / max(float(ab @ ab), 1e-9), 0, 1)
        D[:, i] = np.linalg.norm(gv - (a + t[:, None] * ab), axis=1)
    W = 1.0 / np.maximum(D, 1e-4) ** 4
    W[W < W.max(axis=1, keepdims=True) * 0.05] = 0
bare = np.nonzero(W.sum(axis=1) < 1e-6)[0]   # the few bone heat could not reach take their nearest weighted neighbour's
if len(bare):
    done = np.nonzero(W.sum(axis=1) >= 1e-6)[0]
    for j in bare:
        W[j] = W[done[np.argmin(((gv[done] - gv[j]) ** 2).sum(axis=1))]]
W /= np.maximum(W.sum(axis=1, keepdims=True), 1e-9)
# ---- 3. into the rig's true rest pose: each bone carries its fitted joint onto the real one and turns its fitted
#         direction onto the real one
turn = {}
for n in names:
    if n in TOWARD:
        a = (fitted[TOWARD[n]] - fitted[n]).normalized()
        b = (real[TOWARD[n]] - real[n]).normalized()
        turn[n] = a.rotation_difference(b).to_matrix()
for n in names:
    if n not in turn:
        turn[n] = turn.get(FOLLOWS.get(n, ""), Matrix.Identity(3))
out = np.zeros((nv, 3))
for i, n in enumerate(names):
    w = W[:, i:i + 1]
    if not w.any():
        continue
    r = np.array(turn[n])
    out += w * ((gv - np.array(fitted[n])) @ r.T + np.array(real[n]))
# ---- 3b. the hands. A generated hand hangs open and straight down; the rig's hand bone points elsewhere and the clips
#          turn it as if it were the old body's, so an untouched hand comes out bent at the wrist. The free hand is
#          turned at the wrist to point as the old one did. The weapon hand is closed round the haft: its fingers are
#          bent round a cylinder the haft's size (there are no finger bones to do it), then the hand is set so that
#          cylinder lies on the haft's own line in the rest pose.
hand_fit = {}
for side in ("_l", "_r"):
    if side not in old_hand:
        continue
    hw = W[:, names.index("hand" + side)]
    hv = out[hw > 0.5]
    if len(hv) < 50:
        continue
    wrist = np.array(real["hand" + side])
    far = np.linalg.norm(hv - wrist, axis=1)
    tip = hv[far >= np.quantile(far, 0.95)].mean(axis=0)
    L = float(np.linalg.norm(tip - wrist))
    f = unit(tip - wrist)
    n = np.linalg.eigh(np.cov((hv - hv.mean(axis=0)).T))[1][:, 0]     # the hand's thin way: across the palm
    n = unit(n - (n @ f) * f)
    if n[0] * wrist[0] > 0:                                           # the palm faces the body's middle
        n = -n
    k = np.cross(f, n)
    blend = np.clip((hw - 0.25) / 0.5, 0, 1)[:, None]
    blend = blend * blend * (3 - 2 * blend)
    d = out - wrist
    u, v, t = d @ f, d @ n, d @ k
    if side == GRIP_SIDE and grip_line is not None:
        c, sdir = grip_line
        to_line = (c - wrist) - ((c - wrist) @ sdir) * sdir            # from the wrist straight to the haft's line
        dist = float(np.linalg.norm(to_line))
        palm = float(np.quantile(v[hw > 0.5], 0.9))                    # the palm's skin, on its own side of the hand
        u0, vc = 0.42 * L, palm + GRIP_RADIUS
        ang = np.clip((u - u0) / vc, 0, 1.45 * np.pi)
        r = vc - v
        bent = u > u0
        u2 = np.where(bent, u0 + r * np.sin(ang), u)
        v2 = np.where(bent, vc - r * np.cos(ang), v)
        sc = float(np.clip(dist / np.hypot(u0, vc), 0.75, 1.3))
        a = np.arctan2(vc, u0)
        best = None
        for sign in (1.0, -1.0):
            m = sign * np.cross(sdir, unit(to_line))
            f2 = np.cos(a) * unit(to_line) - np.sin(a) * m
            n2 = np.sin(a) * unit(to_line) + np.cos(a) * m
            if best is None or f2 @ old_hand[side] > best[0] @ old_hand[side]:
                best = (f2, n2)
        f2, n2 = best
        k2 = np.cross(f2, n2)
        new = wrist + sc * (u2[:, None] * f2 + v2[:, None] * n2 + t[:, None] * k2)
        hand_fit[side] = {"grip": True, "haft_from_wrist": round(dist, 2), "hand_scale": round(sc, 2), "hand_length": round(L, 2)}
    else:
        q = Vector(f.tolist()).rotation_difference(Vector(old_hand[side].tolist())).to_matrix()
        new = d @ np.array(q).T + wrist
        hand_fit[side] = {"grip": False, "turned_deg": round(float(np.degrees(np.arccos(np.clip(f @ old_hand[side], -1, 1)))), 1)}
    out = out * (1 - blend) + new * blend
only(gen)
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
for m in list(gen.modifiers):
    gen.modifiers.remove(m)
gen.data.vertices.foreach_set("co", out.astype(np.float32).ravel())
gen.data.update()
bpy.data.objects.remove(arm, do_unlink=True)
bpy.data.objects.remove(old, do_unlink=True)

# ---- 4. bound to the untouched rig
arm, old, slabs = load_rig(tuple(SLABS))
arm.name = NAME + "_rig"
gen.name = NAME
gen.data.name = NAME
gen.vertex_groups.clear()
vg = [gen.vertex_groups.new(name=n) for n in names]
for i in range(len(names)):
    idx = np.nonzero(W[:, i] > 1e-4)[0]
    for j in idx:
        vg[i].add([int(j)], float(W[j, i]), "REPLACE")
only(gen)
bpy.ops.object.shade_smooth()
gen.parent = arm
mod = gen.modifiers.new("Armature", "ARMATURE")
mod.object = arm

# ---- 5. what the old body wore, moved out onto the new one (a generated body is broader: left alone, the plates sink
#         into it). Each vertex keeps its height above the skin: along the line out from its bone, as far as the new
#         skin stands beyond the old one there (half its own measure, half the piece's median, so a plate keeps its shape).
from mathutils.bvhtree import BVHTree

gen.data.calc_loop_triangles()
new_tree = BVHTree.FromPolygons([Vector(p) for p in out.tolist()], [tuple(t.vertices) for t in gen.data.loop_triangles])
old.data.calc_loop_triangles()
ov = world_verts(old)
old_tree = BVHTree.FromPolygons([Vector(p) for p in ov.tolist()], [tuple(t.vertices) for t in old.data.loop_triangles])


def skin_at(tree, a, d, reach):
    """How far from `a` along `d` the outermost skin stands, looking in from `reach`; None when there is none."""
    hit = tree.ray_cast(Vector((a + d * reach).tolist()), Vector((-d).tolist()), reach)
    return reach - hit[3] if hit[0] is not None else None


def push_out(obj, axis_of, own=0.5, reach=0.06):
    pv = world_verts(obj)
    gain = np.full(len(pv), np.nan)
    rays = []
    for i, p in enumerate(pv):
        a = axis_of(p)
        r = float(np.linalg.norm(p - a))
        d = (p - a) / max(r, 1e-6)
        rays.append(d)
        ro, rn = skin_at(old_tree, a, d, r + reach * h_old), skin_at(new_tree, a, d, r + reach * h_old)
        if ro is not None and rn is not None:
            gain[i] = rn - ro
    if np.isnan(gain).all():
        return 0.0
    med = float(np.nanquantile(gain, 0.4))
    mine = np.clip(np.where(np.isnan(gain), med, gain), 0.0, max(med, 0.0) + 0.05 * h_old)
    gain = np.maximum(own * mine + (1.0 - own) * med, 0.0) + 0.004 * h_old
    pv = pv + np.array(rays) * gain[:, None]
    inv_m = np.array(obj.matrix_world.inverted())
    obj.data.vertices.foreach_set("co", (pv @ inv_m[:3, :3].T + inv_m[:3, 3]).astype(np.float32).ravel())
    obj.data.update()
    return round(med, 2)


def bone_axis(bone):
    a = np.array(real[bone])
    b = np.array(real[TOWARD[bone]]) if bone in TOWARD else a + [0, 0, 0.1]

    def at(p):
        ab = b - a
        return a + np.clip(((p - a) @ ab) / float(ab @ ab), 0, 1) * ab
    return at


worn = {}
for name, obj in slabs.items():
    obj.name = name
    obj.data.name = NAME + "_" + name
    worn[name] = push_out(obj, bone_axis(SLAB_BONE.get(name, "spine_03")))
# the kilt: the old body's cloth faces (its palette bands) cut out as a piece of their own and let out round the new hips
kilt = None
if BANDS and os.path.exists(BANDS) and old.data.uv_layers:
    img = bpy.data.images.load(os.path.abspath(BANDS))
    img.colorspace_settings.name = "Non-Color"
    iw, ih = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(ih, iw, img.channels)
    uv = np.empty(len(old.data.loops) * 2, dtype=np.float32)
    old.data.uv_layers[0].data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    band = (px[np.clip((uv[:, 1] * ih).astype(int), 0, ih - 1), np.clip((uv[:, 0] * iw).astype(int), 0, iw - 1), 2] * 5.0 + 1e-3).astype(int)
    cloth = band != 1                 # everything on the body that is not skin (band 1): what he wears
    only(old)
    bpy.ops.object.duplicate()
    kilt = bpy.context.view_layer.objects.active
    kilt.name = "kilt"
    kilt.data.name = NAME + "_kilt"
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(kilt.data)
    hips = sum(group_weights(old, b) for b in ("pelvis", "thigh_l", "thigh_r", "spine_01", "calf_l", "calf_r")) > 0.5   # not the wrists' bands
    drop = [face for face in bm.faces if sum(cloth[l.index] for l in face.loops) * 2 < len(face.loops) or not all(hips[v.index] for v in face.verts)]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    bm.to_mesh(kilt.data)
    bm.free()
    if len(kilt.data.polygons) < 20:
        bpy.data.objects.remove(kilt, do_unlink=True)
        kilt = None
    else:
        mid_y = float(real["pelvis"].y)
        worn["kilt"] = push_out(kilt, lambda p: np.array([0.0, mid_y, p[2]]), own=1.0, reach=0.1)
        worn["kilt_triangles"] = len(kilt.data.polygons)

# the texture beside the file (the game's materials are its own shaders; the .glb carries no image)
image = None
for slot in gen.material_slots:
    if slot.material and slot.material.node_tree:
        for node in slot.material.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image:
                image = node.image
os.makedirs(OUT, exist_ok=True)
albedo = os.path.join(OUT, NAME + "_albedo.png")
if image is not None:
    if max(image.size) != TEX:
        image.scale(TEX, TEX)
    image.filepath_raw = albedo
    image.file_format = "PNG"
    image.save()

# check renders: the new body and the old one from the same places
os.makedirs(CHECK, exist_ok=True)
scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.render.resolution_x, scene.render.resolution_y = 700, 900
scene.render.film_transparent = False
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = h_old * 1.25
shots = []
for who, obj, color in (("new", gen, "TEXTURE"), ("old", old, "SINGLE")):
    gen.hide_render, old.hide_render = obj is not gen, obj is not old
    scene.display.shading.color_type = color
    for view, (x, y) in (("front", (0, -1)), ("side", (1, 0)), ("back", (0, 1))):
        cam.location = (x * h_old * 3, y * h_old * 3, zmin_old + h_old * 0.5)
        cam.rotation_euler = (Vector((-x, -y, 0))).to_track_quat("-Z", "Y").to_euler()
        path = os.path.join(CHECK, "%s_fit_%s_%s.png" % (NAME, who, view))
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        shots.append(path)
# and the new body in a test pose (an arm raised, an elbow bent, a knee lifted): how the weights carry it
def bend(bone, axis, degrees):
    pb = arm.pose.bones[bone]
    at = pb.matrix.translation.copy()
    pb.matrix = Matrix.Translation(at) @ Matrix.Rotation(np.radians(degrees), 4, axis) @ Matrix.Translation(-at) @ pb.matrix
    bpy.context.view_layer.update()


gen.hide_render, old.hide_render = False, True
scene.display.shading.color_type = "TEXTURE"
for bone, axis, degrees in (("upperarm_l", "Y", -55), ("lowerarm_l", "Y", -50), ("lowerarm_r", "X", -70), ("thigh_r", "X", -50),
                            ("calf_r", "X", 70), ("spine_02", "Z", 20)):
    bend(bone, axis, degrees)
for view, (x, y) in (("front", (0, -1)), ("side", (1, 0))):
    cam.location = (x * h_old * 3, y * h_old * 3, zmin_old + h_old * 0.5)
    cam.rotation_euler = (Vector((-x, -y, 0))).to_track_quat("-Z", "Y").to_euler()
    path = os.path.join(CHECK, "%s_fit_posed_%s.png" % (NAME, view))
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    shots.append(path)
for pb in arm.pose.bones:
    pb.matrix_basis = Matrix.Identity(4)
bpy.context.view_layer.update()
bpy.data.objects.remove(old, do_unlink=True)
bpy.data.objects.remove(cam, do_unlink=True)

only(gen)
arm.select_set(True)
for o in list(slabs.values()) + ([kilt] if kilt is not None else []):
    o.hide_render = False
    o.select_set(True)
glb = os.path.join(OUT, NAME + ".glb")
bpy.ops.export_scene.gltf(filepath=glb, use_selection=True, export_format="GLB", export_animations=False, export_skins=True,
                          export_image_format="NONE", export_materials="NONE", export_yup=True, export_tangents=False)
gen.data.calc_loop_triangles()
print("FIT_STATS " + json.dumps({
    "name": NAME, "glb": glb, "glb_kb": round(os.path.getsize(glb) / 1024), "albedo": albedo if image is not None else None,
    "albedo_kb": round(os.path.getsize(albedo) / 1024) if image is not None else 0, "triangles": len(gen.data.loop_triangles),
    "vertices": nv, "bones": len(names), "skinning": skinning, "scale": round(s, 3), "height": round(h_old, 2),
    "joints_moved_in_depth": moved, "arms_found": arm_fit, "hands": hand_fit, "worn_moved_out": worn, "checks": shots}))
