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
# "rig": the hands are the rig's own (the old body's: the clips and the weapon were made for them), re-skinned in the new
# body's paint. "bend": the generated hands, the weapon hand's fingers bent round the haft (a poor fist: no finger bones).
HANDS = arg("--hands", "rig")
# a head of his own: a generated bust (head, neck, shoulders; facing -Y like the body). A whole body's face is a few
# hundred texels of its picture and comes out a blank; a head made alone from a close picture has a face.
HEAD = arg("--head")
HEAD_SCALE = float(arg("--head-scale", "1.12"))
# 2026-12-05: a horned bust is sized by the body's own horns, and a generated body's own head is small for its bulk (the
# owner: "looks real bad"). --head-grow makes the new head that much larger than the body's own; --head-lift is the
# share of the added height that goes up (the rest goes down: the chin sinks toward the collar).
HEAD_GROW = float(arg("--head-grow", "1.0"))
HEAD_LIFT = float(arg("--head-lift", "0.5"))
# 2026-12-05 (second look): --neck-flare widens the bust's neck toward its foot (1.0 at the jaw, this much at the cut), so
# the head stands on a bull neck, not a stalk; --head-dim pulls the head's lighter stone down toward the body's middle
# tone (0 = as painted, 1 = flat) and --head-grain lays a rock grain over it (a generated face is smooth and pale next
# to a body painted as rough rock: it read as another statue's head).
NECK_FLARE = float(arg("--neck-flare", "1.0"))
# --neck-keep: how much of the bust is kept under its neck's narrowest, as a share of the head's height (0.2 left the
# neck's open rim above the collar: seen from below, and when he roars, one looked into it)
NECK_KEEP = float(arg("--neck-keep", "0.2"))
NECK_WIDEST = float(arg("--neck-widest", "0.35"))   # where down the kept neck the flare is whole (0 the jaw, 1 the cut)
NECK_FOOT = float(arg("--neck-foot", "0.4"))        # the radial scale at the cut (inside the body)
# a bust whose shoulders rise beside the face (no narrowing to measure): say where its chin is, and what column of it is the head
NECK_AT = float(arg("--neck-at", "0"))           # the chin's height, as a fraction of the bust from its top (0: measured)
SHOULDER_AT = float(arg("--shoulder-at", "0"))   # from here down only the column is kept (0: from the chin down, by the neck's own ring)
BUST_COLUMN = [float(x) for x in arg("--bust-column", "0.24,-0.15,0.30").split(",")]   # half width, middle in depth, half depth (of the bust's height)
HEAD_REACH = float(arg("--head-reach", "1.0"))   # how wide a column of the body counts as its old head and neck (a grown, wide-horned head reaches the pauldrons: they stretch into fins)
BODY_CHIN_UP = float(arg("--body-chin-up", "0.0"))
HEAD_DIM = float(arg("--head-dim", "0.0"))
HEAD_GRAIN = float(arg("--head-grain", "0.0"))
HEAD_RIM = arg("--head-rim", "keep")   # "kill": grey out what is lit on the head and is not his eyes (a reference with rim light)
PAINT_LIKE = arg("--paint-like")        # the reference picture: the body's paint is brought to its colours (the generator
                                       # takes the light out of a picture and leaves it paler and warmer than it was)
KILT = arg("--kilt", "rig")            # "rig": the old body's kilt cut out and let out; "none": the generated body wears its own   # against the old body's head (his crown and horns are made for that one)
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
    child joint, as bone heat wants). Returns (weights [vertex, bone], vertices left bare).
    Bone heat wants one closed skin; a generated body in armour is plates through plates. So the heat is run on a
    stand-in - the body remeshed into one closed shell - and each of the body's vertices takes the weights of the
    stand-in's skin nearest it."""
    only(gen)
    if gen.parent is not None:
        bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    for m in list(gen.modifiers):
        gen.modifiers.remove(m)
    gen.vertex_groups.clear()
    bpy.ops.object.duplicate()
    proxy = bpy.context.view_layer.objects.active
    rm = proxy.modifiers.new("Remesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = 0.009 * h_old
    bpy.ops.object.modifier_apply(modifier=rm.name)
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
    proxy.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    groups = {g.index: g.name for g in proxy.vertex_groups}
    pn = len(proxy.data.vertices)
    pw = np.zeros((pn, len(names)), dtype=np.float64)
    for v in proxy.data.vertices:
        for g in v.groups:
            if groups[g.group] in names:
                pw[v.index, names.index(groups[g.group])] = g.weight
    bare = float((pw.sum(axis=1) < 1e-6).mean()) if pn else 1.0
    w = np.zeros((nv, len(names)), dtype=np.float64)
    if pn and bare < 0.5:
        from mathutils.kdtree import KDTree
        pv = world_verts(proxy)
        good = np.nonzero(pw.sum(axis=1) >= 1e-6)[0]
        kd = KDTree(len(good))
        for k_, i in enumerate(good):
            kd.insert(Vector(pv[i].tolist()), k_)
        kd.balance()
        for i in range(nv):
            for _, k_, dist in kd.find_n(Vector(gv[i].tolist()), 4):
                w[i] += pw[good[k_]] / max(dist, 1e-4)
        w /= np.maximum(w.sum(axis=1, keepdims=True), 1e-9)
    bpy.data.objects.remove(proxy, do_unlink=True)
    return w, int(bare * nv)


# The arms: a generated body does not hold its arms just where the rig's are, so the elbow and the wrist are found on
# the body itself. A first weighting (joints moved in depth only) tells which vertices are an arm; along the line
# from its shoulder to its fingertips the elbow and the wrist are set at the rig's own proportions (the hand taken
# as a third of the arm's two bones), each centred in the limb there. Then the body is weighted again.
# (before any weighting: where each arm hangs, read off the body's outline - at each height the arm is what lies
# beyond the gap beside the trunk - so the first weighting already has its arm bones inside the arms)
for side, sgn in (("_l", 1.0), ("_r", -1.0)):
    found = []
    for z in np.arange(zmin_old + 0.36 * h_old, zmin_old + 0.8 * h_old, 0.01 * h_old):
        sl = gv[(np.abs(gv[:, 2] - z) < 0.006 * h_old) & (gv[:, 0] * sgn > 0.06 * h_old)]
        if len(sl) < 8:
            continue
        xs = np.sort(sl[:, 0] * sgn)
        gaps = np.diff(xs)
        k_ = int(np.argmax(gaps))
        if gaps[k_] > 0.012 * h_old:
            found.append(sl[sl[:, 0] * sgn > xs[k_] + 1e-6])
    limb = np.concatenate(found) if found else np.zeros((0, 3))
    if len(limb) < 100:
        continue
    sh = np.array(fitted["upperarm" + side])
    lu = (real["lowerarm" + side] - real["upperarm" + side]).length
    lf = (real["hand" + side] - real["lowerarm" + side]).length
    far = np.linalg.norm(limb - sh, axis=1)
    tip = limb[far >= np.quantile(far, 0.97)].mean(axis=0)
    axis, reach = (tip - sh) / np.linalg.norm(tip - sh), float(np.linalg.norm(tip - sh))
    for bone, frac in (("lowerarm", lu / ((lu + lf) * 1.34)), ("hand", 1.0 / 1.34)):
        at = sh + axis * reach * frac
        ring_ = limb[np.abs((limb - at) @ axis) < 0.012 * h_old]
        if len(ring_) >= 8:
            at = (ring_.min(axis=0) + ring_.max(axis=0)) / 2
        fitted[bone + side] = Vector(at.tolist())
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
# strays: bone heat gives a fingertip that hangs by the thigh to the thigh, and it is torn off the hand when he moves.
# A small patch of skin whose limb is not its surroundings' takes the weights of the skin next to it.
def chain_of(bone):
    for key, label in (("arm", 1), ("hand", 1), ("clavicle", 1), ("thigh", 3), ("calf", 3), ("foot", 3), ("ball", 3)):
        if key in bone:
            return label + (1 if bone.endswith("_r") else 0)
    return 0


chain = np.array([chain_of(n) for n in names])[W.argmax(axis=1)]
ring = [[] for _ in range(nv)]
for e in gen.data.edges:
    ring[e.vertices[0]].append(e.vertices[1])
    ring[e.vertices[1]].append(e.vertices[0])
# (a generated mesh is split into patches along every seam of its paint: vertices at one place are neighbours too, and
#  must end with the same weights, or the patches part along the seam - thin slits in the skin)
_, weld0 = np.unique(np.round(gv / (2e-4 * float(gv[:, 2].max() - gv[:, 2].min()))).astype(np.int64), axis=0, return_inverse=True)
weld0 = weld0.ravel()
rep0 = np.full(weld0.max() + 1, -1)
for i in range(nv):
    if rep0[weld0[i]] < 0:
        rep0[weld0[i]] = i
    else:
        ring[i].append(int(rep0[weld0[i]]))
        ring[int(rep0[weld0[i]])].append(i)
strays = 0
seen = np.zeros(nv, dtype=bool)
for start in range(nv):
    if seen[start]:
        continue
    patch, border, stack = [start], [], [start]
    seen[start] = True
    while stack:
        i = stack.pop()
        for j in ring[i]:
            if chain[j] != chain[start]:
                border.append(j)
            elif not seen[j]:
                seen[j] = True
                patch.append(j)
                stack.append(j)
    if border and len(patch) < 0.012 * nv:
        border = np.array(border)
        for i in patch:
            W[i] = W[border[np.argmin(((gv[border] - gv[i]) ** 2).sum(axis=1))]]
        strays += len(patch)
ws_ = np.zeros((weld0.max() + 1, W.shape[1]))
np.add.at(ws_, weld0, W)
W = (ws_ / np.maximum(ws_.sum(axis=1, keepdims=True), 1e-9))[weld0]
seam_split = int(nv - (weld0.max() + 1))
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
for side in (("_l", "_r") if HANDS == "bend" else ()):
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

# ---- 4b. the paint brought to the reference picture's colours: the same mean and spread, measured on what is not
#          fire in each (the picture's figure, apart from its flat background; the paint where the mesh uses it)
paint_fit = {}
if PAINT_LIKE and os.path.exists(PAINT_LIKE) and gen.data.uv_layers:
    bimg0 = next((n.image for s_ in gen.material_slots if s_.material and s_.material.node_tree
                  for n in s_.material.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
    ref = bpy.data.images.load(os.path.abspath(PAINT_LIKE))
    if bimg0 is not None:
        rw, rh = ref.size
        rp = np.array(ref.pixels[:], dtype=np.float32).reshape(rh, rw, ref.channels)[:, :, :3]
        figure = rp[np.abs(rp - rp[rh - 4, 4]).max(axis=2) > 0.1]
        figure = figure[(figure[:, 0] - figure[:, 2]) < 0.14]
        bw, bh = bimg0.size
        bp = np.array(bimg0.pixels[:], dtype=np.float32).reshape(bh, bw, bimg0.channels)
        uvs = np.empty(len(gen.data.loops) * 2, dtype=np.float32)
        gen.data.uv_layers.active.data.foreach_get("uv", uvs)
        uvs = uvs.reshape(-1, 2)
        mine = bp[np.clip((uvs[:, 1] * bh).astype(int), 0, bh - 1), np.clip((uvs[:, 0] * bw).astype(int), 0, bw - 1), :3]
        hot = lambda c: (c[..., 0] > 0.5) & ((c[..., 0] - c[..., 2]) > 0.3)        # lava: bright and orange
        mine = mine[~hot(mine)]
        if len(figure) > 1000 and len(mine) > 1000:
            gain = np.clip(figure.std(axis=0) / np.maximum(mine.std(axis=0), 1e-4), 0.6, 1.7)
            rgb0 = bp[:, :, :3]
            cold = ~hot(rgb0)
            rgb0[cold] = np.clip((rgb0[cold] - mine.mean(axis=0)) * gain + figure.mean(axis=0), 0, 1)
            bimg0.pixels.foreach_set(bp.ravel())
            paint_fit = {"reference_mean": [round(float(x), 3) for x in figure.mean(axis=0)], "paint_mean_was": [round(float(x), 3) for x in mine.mean(axis=0)]}

# ---- 5. what the old body wore, moved out onto the new one (a generated body is broader: left alone, the plates sink
#         into it). Each vertex keeps its height above the skin: along the line out from its bone, as far as the new
#         skin stands beyond the old one there (half its own measure, half the piece's median, so a plate keeps its shape).
from mathutils.bvhtree import BVHTree

gen.data.calc_loop_triangles()
new_tree = BVHTree.FromPolygons([Vector(p) for p in out.tolist()], [tuple(t.vertices) for t in gen.data.loop_triangles])
# (the tree's triangles, their loops and the UVs as they are now: later steps cut faces off the body)
tree_tris = [(tuple(t.vertices), tuple(t.loops)) for t in gen.data.loop_triangles]
tree_lv = np.array([l.vertex_index for l in gen.data.loops])
tree_uv = np.zeros((len(gen.data.loops), 2), dtype=np.float32)
if gen.data.uv_layers:
    gen.data.uv_layers.active.data.foreach_get("uv", tree_uv.ravel())
old.data.calc_loop_triangles()
ov = world_verts(old)
old_tree = BVHTree.FromPolygons([Vector(p) for p in ov.tolist()], [tuple(t.vertices) for t in old.data.loop_triangles])


def skin_at(tree, a, d, reach):
    """How far from `a` along `d` the outermost skin stands, looking in from `reach`; None when there is none."""
    hit = tree.ray_cast(Vector((a + d * reach).tolist()), Vector((-d).tolist()), reach)
    return reach - hit[3] if hit[0] is not None else None


def push_out(obj, axis_of, own=0.5, reach=0.06, cap=0.015):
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
    mine = np.clip(np.where(np.isnan(gain), med, gain), 0.0, max(med, 0.0) + cap * h_old)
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
    keep_kilt = KILT == "rig"
    kilt.data.name = NAME + "_kilt"
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(kilt.data)
    hips = sum(group_weights(old, b) for b in ("pelvis", "thigh_l", "thigh_r", "spine_01", "calf_l", "calf_r")) > 0.5   # (his wrists' bands are left: the bracer is there)
    drop = [face for face in bm.faces if sum(cloth[l.index] for l in face.loops) * 2 < len(face.loops) or not all(hips[v.index] for v in face.verts)]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    bm.to_mesh(kilt.data)
    bm.free()
    if len(kilt.data.polygons) < 20 or not keep_kilt:
        bpy.data.objects.remove(kilt, do_unlink=True)
        kilt = None
    else:
        mid_y = float(real["pelvis"].y)
        worn["kilt"] = push_out(kilt, lambda p: np.array([0.0, mid_y, p[2]]), own=1.0, reach=0.1, cap=0.05)
        worn["kilt_triangles"] = len(kilt.data.polygons)

# the head: the bust is measured down its height (the head widens, narrows to the neck, widens to the shoulders), cut
# below the neck, scaled so its head is the old head's size (x HEAD_SCALE) and set where the old head is; the head bone
# carries it, its neck's foot the neck bone. The generated body's own blank head is drawn in to sit inside it.
head_obj, head_albedo, head_fit = None, None, {}
if HEAD and os.path.exists(HEAD):
    parts = [o for o in import_glb(HEAD) if o.type == "MESH"]
    for o in parts:
        only(o)
        bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    only(parts[0])
    for o in parts:
        o.select_set(True)
    if len(parts) > 1:
        bpy.ops.object.join()
    head_obj = bpy.context.view_layer.objects.active
    for o in list(bpy.data.objects):
        if o.type == "EMPTY":
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bv = world_verts(head_obj)
    top, low = float(bv[:, 2].max()), float(bv[:, 2].min())
    step = (top - low) / 64
    widths = []
    for k in range(64):
        band_v = bv[(bv[:, 2] <= top - k * step) & (bv[:, 2] > top - (k + 1) * step)]
        widths.append(float(band_v[:, 0].max() - band_v[:, 0].min()) if len(band_v) > 3 else 0.0)
    widths = np.convolve(np.array(widths), np.ones(3) / 3, mode="same")
    run, first, neck_k, head_w = 0.0, None, None, None
    for k in range(2, 62):
        run = max(run, widths[k])
        if first is None and k > 6 and widths[k] < 0.85 * run:
            first, head_w = k, run
        if first is not None and (widths[k] > 1.05 * head_w or k == 61):
            neck_k = first + int(np.argmin(widths[first:k + 1]))
            break
    if neck_k is None:                                  # no neck to be seen: the old head's own proportions
        head_w = float(np.max(widths[:20]))
        neck_k = int(min(60, 1.25 * head_w / step))
    if NECK_AT > 0.0:
        neck_k = int(NECK_AT * 64)
        head_w = float(np.max(widths[max(2, neck_k - 14):neck_k])) if head_w is None or True else head_w
    neck_z = top - (neck_k + 0.5) * step
    cut_z = neck_z - NECK_KEEP * (top - neck_z)
    ohv = ov[group_weights(old, "head") > 0.7]
    o_top = float(ohv[:, 2].max())
    o_w = float(np.quantile(ohv[:, 0], 0.99) - np.quantile(ohv[:, 0], 0.01))
    o_y = float((ohv[:, 1].min() + ohv[:, 1].max()) / 2)
    # where the generated body carries its own head (lower and further forward than the rig's, between its shoulders):
    # the new head goes there, big enough to hold it, and the rig's head gear is told how far that is from the old place
    ghv = out[W[:, names.index("head")] > 0.5]
    g_top, g_w, g_y = o_top, o_w, o_y
    if len(ghv) > 30:
        g_top = float(ghv[:, 2].max())
        g_w = float(np.quantile(ghv[:, 0], 0.99) - np.quantile(ghv[:, 0], 0.01))
        g_y = float((ghv[:, 1].min() + ghv[:, 1].max()) / 2)
    hs = max(HEAD_SCALE * o_w, 1.1 * g_w) / head_w
    hb = bv[bv[:, 2] > neck_z]
    anchor = np.array([float((hb[:, 0].min() + hb[:, 0].max()) / 2), float((hb[:, 1].min() + hb[:, 1].max()) / 2), top])
    place = np.array([0.0, g_y, g_top + 0.012 * h_old])
    # horns: when the body carries its head's whole design at its top (horns, crown: its top is well above where its
    # head bone's skin ends... or simply its own head is the top of it), the bust is the same design larger, and is set
    # by it: the top slab of each - as deep as a twentieth of the body, above his shoulders' spikes - is brought to the same breadth, middle and top
    slab = 0.05 * h_old
    crown = out[out[:, 2] > out[:, 2].max() - 0.03 * h_old]
    xc = float(np.median(crown[:, 0]))
    bs = out[(out[:, 2] > out[:, 2].max() - slab) & (np.abs(out[:, 0] - xc) < 0.085 * h_old)]
    span_b = float(np.quantile(bs[:, 0], 0.995) - np.quantile(bs[:, 0], 0.005))
    horned = len(bs) > 50 and abs(out[:, 2].max() - g_top) < 0.02 * h_old
    if horned:
        for _ in range(4):
            hsl = bv[bv[:, 2] > top - slab / hs]
            hs = span_b / max(float(np.quantile(hsl[:, 0], 0.995) - np.quantile(hsl[:, 0], 0.005)), 1e-6)
        hsl = bv[bv[:, 2] > top - slab / hs]
        anchor = np.array([float(np.quantile(hsl[:, 0], 0.995) + np.quantile(hsl[:, 0], 0.005)) / 2,
                           float(hsl[:, 1].min() + hsl[:, 1].max()) / 2, top])
        place = np.array([float(np.quantile(bs[:, 0], 0.995) + np.quantile(bs[:, 0], 0.005)) / 2,
                          float(bs[:, 1].min() + bs[:, 1].max()) / 2, float(out[:, 2].max()) + 0.004 * h_old])
    if HEAD_GROW != 1.0:
        place = place + np.array([0.0, 0.0, HEAD_LIFT * hs * (HEAD_GROW - 1.0) * (top - neck_z)])
        hs = hs * HEAD_GROW
    shift = bpy.data.objects.new("head_shift", None)
    bpy.context.scene.collection.objects.link(shift)
    shift.parent = arm
    shift.location = arm.matrix_world.inverted().to_3x3() @ Vector((0.0, g_y - o_y, place[2] - (o_top + 0.012 * h_old)))
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(head_obj.data)
    # (below the neck's narrowest the bust widens into its shoulders: only the neck's own column is kept of that)
    nk = bv[np.abs(bv[:, 2] - neck_z) < 0.03 * (float(bv[:, 2].max()) - neck_z)]
    nk_x = float(nk[:, 0].mean()) if len(nk) else float(anchor[0])
    nk_r = 1.1 * float(np.abs(nk[:, 0] - nk_x).max()) if len(nk) else 1e9
    # ... and in depth too: a bust made from four views has its back and shoulder spikes behind the neck (fins, when kept)
    nk_y = float((nk[:, 1].min() + nk[:, 1].max()) / 2) if len(nk) else float(anchor[1])
    nk_ry = 1.1 * float(np.abs(nk[:, 1] - nk_y).max()) if len(nk) else 1e9
    mw_h = head_obj.matrix_world

    shoulder_z = neck_z
    if SHOULDER_AT > 0.0:
        shoulder_z = top - SHOULDER_AT * (top - low)
        nk_x, nk_r = float(anchor[0]), BUST_COLUMN[0] * (top - low)
        nk_y, nk_ry = BUST_COLUMN[1] * (top - low), BUST_COLUMN[2] * (top - low)
    def _outside(p):
        return ((p.x - nk_x) / nk_r) ** 4 + ((p.y - nk_y) / nk_ry) ** 4 > 1.0   # (a rounded box: an ellipse cuts the back corners of a skull)

    bmesh.ops.delete(bm, geom=[v for v in bm.verts if (mw_h @ v.co).z < cut_z
                               or ((mw_h @ v.co).z < shoulder_z and _outside(mw_h @ v.co))], context="VERTS")
    bm.to_mesh(head_obj.data)
    bm.free()
    bv = world_verts(head_obj)
    w_head = np.clip((bv[:, 2] - cut_z) / max(neck_z - cut_z, 1e-6), 0, 1)
    bv = (bv - anchor) * hs + place
    if NECK_FLARE != 1.0:
        z_jaw = place[2] - hs * (anchor[2] - neck_z) * 0.97
        z_low = float(bv[:, 2].min())
        ring = bv[np.abs(bv[:, 2] - (place[2] - hs * (anchor[2] - neck_z))) < 0.05 * (z_jaw - z_low) + 1e-6]
        nxy = ring[:, :2].mean(axis=0) if len(ring) > 3 else np.array([place[0], place[1]])
        t_ = np.clip((z_jaw - bv[:, 2]) / max(z_jaw - z_low, 1e-6), 0.0, 1.0)
        # widest a third of the way down, then drawn in to the neck's own line: the foot of the kept bust (its chest
        # and shoulders, a flat bib when left as it was) ends inside the body, so no rim and no bib is seen
        up = np.clip(t_ / NECK_WIDEST, 0.0, 1.0)
        up = up * up * (3.0 - 2.0 * up)
        dn = np.clip((t_ - NECK_WIDEST) / max(1.0 - NECK_WIDEST, 1e-6), 0.0, 1.0)
        dn = dn * dn * (3.0 - 2.0 * dn)
        scale_ = (1.0 + (NECK_FLARE - 1.0) * up) * (1.0 - dn) + NECK_FOOT * dn
        bv[:, :2] = nxy + (bv[:, :2] - nxy) * scale_[:, None]
    head_obj.data.vertices.foreach_set("co", bv.astype(np.float32).ravel())
    head_obj.data.update()
    g_head, g_neck = head_obj.vertex_groups.new(name="head"), head_obj.vertex_groups.new(name="neck_01")
    for i, wh in enumerate(w_head):
        g_head.add([i], float(wh), "REPLACE")
        if wh < 0.999:
            g_neck.add([i], float(1.0 - wh), "REPLACE")
    head_obj.name = NAME + "_head"
    head_obj.data.name = NAME + "_head"
    only(head_obj)
    bpy.ops.object.shade_smooth()
    head_obj.parent = arm
    hmod = head_obj.modifiers.new("Armature", "ARMATURE")
    hmod.object = arm
    himg = next((n.image for s_ in head_obj.material_slots if s_.material and s_.material.node_tree
                 for n in s_.material.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
    if himg is not None:
        os.makedirs(OUT, exist_ok=True)
        head_albedo = os.path.join(OUT, NAME + "_head_albedo.png")
        if max(himg.size) != TEX:
            himg.scale(TEX, TEX)
        # its paint brought to the body's: the same mean and spread of colour (each measured where the mesh uses its
        # texture and the paint is not fire). What is lit on it and is not the red of his eyes - the picture's rim
        # light on his scalp - is put out first, so it is neither kept as a colour nor read as fire by the shader.
        def used(o, img):
            uvs = np.empty(len(o.data.loops) * 2, dtype=np.float32)
            o.data.uv_layers.active.data.foreach_get("uv", uvs)
            uvs = uvs.reshape(-1, 2)
            w_, h_ = img.size
            px_ = np.array(img.pixels[:], dtype=np.float32).reshape(h_, w_, img.channels)
            s_ = px_[np.clip((uvs[:, 1] * h_).astype(int), 0, h_ - 1), np.clip((uvs[:, 0] * w_).astype(int), 0, w_ - 1), :3]
            return px_, s_[(s_[:, 0] - s_[:, 2]) < 0.08]
        bimg = next((n.image for s_ in gen.material_slots if s_.material and s_.material.node_tree
                     for n in s_.material.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
        if bimg is not None and gen.data.uv_layers and head_obj.data.uv_layers:
            hpx, _ = used(head_obj, himg)
            rgb = hpx[:, :, :3]
            lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
            warm = (rgb[:, :, 0] - rgb[:, :, 2]) > 0.06
            eye = (rgb[:, :, 0] > 0.55) & (rgb[:, :, 1] < 0.42 * rgb[:, :, 0] + 0.05) & warm
            # what the picture did not show - the back of his skull, under his jaw - the generator leaves white: it
            # takes the middle colour of the stone that was painted
            blank = rgb.min(axis=2) > 0.5
            stone = rgb[~blank & ~warm & (lum > 0.03)]
            if blank.any() and len(stone) > 100:
                rgb[blank] = np.median(stone, axis=0)
                himg.pixels.foreach_set(hpx.ravel())
            if HEAD_RIM == "kill":
                rgb[warm & ~eye] = lum[warm & ~eye][:, None] * 0.8
                himg.pixels.foreach_set(hpx.ravel())
            _, hs_ = used(head_obj, himg)
            _, bs_ = used(gen, bimg)
            if len(hs_) > 100 and len(bs_) > 100:
                gain = np.clip(bs_.std(axis=0) / np.maximum(hs_.std(axis=0), 1e-4), 0.7, 1.4)
                cold = ~eye if HEAD_RIM == "kill" else ~warm        # (its fire, when kept, keeps its own colour)
                rgb[cold] = np.clip((rgb[cold] - hs_.mean(axis=0)) * gain + bs_.mean(axis=0), 0, 1)
                if HEAD_RIM == "kill":
                    rgb[eye] = np.clip(rgb[eye] * [1.0, 0.75, 0.35] + [0.0, 0.18, 0.0], 0, 1)  # his eyes: the ember's orange
                if HEAD_DIM > 0.0 or HEAD_GRAIN > 0.0:
                    b_lum = bs_ @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
                    l0 = float(np.median(b_lum))
                    hue = np.median(bs_, axis=0) / max(l0, 1e-4)          # the body's stone colour at unit brightness
                    lum2 = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
                    new = np.where(lum2 > l0, l0 + (lum2 - l0) * (1.0 - HEAD_DIM), lum2)
                    if HEAD_GRAIN > 0.0:
                        g_rng = np.random.default_rng(77)
                        grain = np.zeros(lum2.shape, dtype=np.float32)
                        for cell, amp in ((6, 0.5), (14, 0.3), (40, 0.2)):
                            small = g_rng.random((lum2.shape[0] // cell + 2, lum2.shape[1] // cell + 2)).astype(np.float32)
                            big = np.kron(small, np.ones((cell, cell), dtype=np.float32))[:lum2.shape[0], :lum2.shape[1]]
                            grain += amp * (big - 0.5)
                        new = new * (1.0 + 2.0 * HEAD_GRAIN * grain)
                    keep = np.clip(rgb / np.maximum(lum2[:, :, None], 1e-4), 0.0, 3.0)   # its own colour at unit brightness
                    tint = 0.5 * keep + 0.5 * hue
                    rgb[cold] = np.clip(tint[cold] * new[cold][:, None], 0, 1)
                    himg.pixels.foreach_set(hpx.ravel())
        himg.filepath_raw = head_albedo
        himg.file_format = "PNG"
        himg.save()
    # the body's own head, drawn in
    # (whatever of it stands above the new head's chin and within its breadth - its face, its own horns - and is
    # outside the new head's skin is set just under that skin)
    from mathutils.bvhtree import BVHTree as _BVH
    head_obj.data.calc_loop_triangles()
    h_tree = _BVH.FromPolygons([Vector(q) for q in bv.tolist()], [tuple(t_.vertices) for t_ in head_obj.data.loop_triangles])
    chin_z = place[2] - hs * (anchor[2] - neck_z) * 0.9
    chin_z += BODY_CHIN_UP * (float(place[2]) - chin_z)   # (a low chin between high pauldrons: the body is cut from higher up, or their tops go with its old head)
    half = 0.55 * HEAD_REACH * float(bv[:, 0].max() - bv[:, 0].min())
    region = np.nonzero((out[:, 2] > chin_z) & (np.abs(out[:, 0] - place[0]) < half))[0]
    # ... and all that grows out of it above the chin (the body's own horns spread wider than its head): what is joined
    # to the head by edges that stay above the chin. A shoulder spike that stands as high is joined only from below.
    # (a generated mesh is split along every seam of its paint into small patches: vertices at one place count as one)
    _, weld = np.unique(np.round(out / (2e-4 * h_old)).astype(np.int64), axis=0, return_inverse=True)
    weld = weld.ravel()
    ev = weld[np.array([tuple(e.vertices) for e in gen.data.edges])]
    wz = np.zeros(weld.max() + 1)
    wz[weld] = out[:, 2]
    # The body keeps its own neck and jaw, so there is no gap at the collar: they are drawn in toward the head's axis
    # (more the higher) to stand inside the new head, and only the skull above the mouth - and the horns - is cut.
    cut_from = chin_z + 0.45 * (float(place[2]) - chin_z)
    axis_xy = out[region][:, :2].mean(axis=0)
    # (how far a vertex belongs to the head: 0 at the chin's height and out at the region's edge, 1 at the skull)
    belong = np.zeros(len(out))
    for i in region:
        k = min(1.0, max(0.0, (out[i, 2] - chin_z) / (cut_from - chin_z)))
        r = min(1.0, max(0.0, (abs(out[i, 0] - axis_xy[0]) / half - 1.1) / 0.6))   # (as wide as the old jaw: lowered in the middle only, its sides stood as a wall before the new chin)
        belong[i] = 1.0 - r * r * (3.0 - 2.0 * r)   # (from the chin up it is the head's; the neck below joins in further down)
        out[i, :2] = axis_xy + (out[i, :2] - axis_xy) * (1.0 - 0.32 * belong[i] * k * k * (3.0 - 2.0 * k))
    grow_from = chin_z + 0.15 * (cut_from - chin_z)
    ev = ev[(wz[ev[:, 0]] > grow_from) & (wz[ev[:, 1]] > grow_from)]
    gw = np.zeros(weld.max() + 1, dtype=bool)
    # (seeded by all of the head's column above the chin: the body's horns may be pieces of their own, not joined to the skull)
    gw[weld[region[out[region, 2] > grow_from]]] = True
    while True:
        add = (gw[ev[:, 0]] ^ gw[ev[:, 1]])
        if not add.any():
            break
        gw[ev[add].ravel()] = True
    # (all that is joined to the head from just above the chin: the face, the skull and the horns. The neck stays.)
    grown = gw[weld]
    core_region = region
    skull = grown.copy()
    grown[core_region] = True
    region = np.nonzero(grown)[0]
    tucked = 0
    for i in region:
        loc, nor, _, dist = h_tree.find_nearest(Vector(out[i].tolist()))
        if loc is not None and (Vector(out[i].tolist()) - loc).dot(nor) > -0.004 * h_old:
            tucked += 1   # (counted only: the region's faces are cut away, and its rim keeps its place so no face is stretched)
    # one carriage for both: the generated body holds its head forward of the rig's head bone, and bone heat hangs it
    # from the neck, the chest and the collar bones as much as from the head. The new head takes those same weights
    # (their mean over the body's own head, its three strongest bones), as one stiff piece, and so does what is left
    # of the body's head under it - or the two would part when he moves. The body's own head faces are taken off.
    belong[skull] = 1.0
    # the neck and head hang from the spine alone: bone heat on so broad a body lets a collar bone take a share of
    # them, and then the head is dragged aside when a shoulder moves. That share is taken off above the neck's foot
    # (wholly from the chin up, less below it and out toward the shoulders) and the rest made whole again.
    whn = W[:, names.index("head")] + W[:, names.index("neck_01")]   # (as bone heat gave them: what is head and neck)
    spine_set = [i for i, n_ in enumerate(names) if n_ in ("head", "neck_01", "spine_03", "spine_02")]
    limb_set = [i for i in range(len(names)) if i not in spine_set]
    foot = chin_z - 0.9 * (cut_from - chin_z)
    column = np.nonzero((out[:, 2] > foot) & (np.abs(out[:, 0] - axis_xy[0]) < half))[0]
    neck_w = np.zeros(len(names)); neck_w[names.index("neck_01")] = 1.0
    for i in column:
        k = min(1.0, max(0.0, (out[i, 2] - foot) / (chin_z - foot)))
        r = min(1.0, max(0.0, (abs(out[i, 0] - axis_xy[0]) / half - 1.1) / 0.6))   # (as wide as the old jaw: lowered in the middle only, its sides stood as a wall before the new chin)
        f = k * k * (3.0 - 2.0 * k) * (1.0 - r * r * (3.0 - 2.0 * r))
        belong[i] = max(belong[i], f)   # the neck goes with the head, more the nearer the chin: a neck that stays upright
        W[i, limb_set] *= (1.0 - f)     # while the head hangs forward stands up through the face
        s_ = W[i].sum()
        W[i] = W[i] / s_ if s_ > 0.05 else neck_w
    # What is left of the body's own head below the cut (its jaw, the roots of its horns) is drawn in to the new
    # neck's line, inside the new head: a funnel under the jaw and no open rim beside it. A shoulder spike that
    # stands as high hangs from the collar bones and is left alone.
    stub = bv[bv[:, 2] < chin_z]
    stub_xy = stub[:, :2].mean(axis=0) if len(stub) > 10 else axis_xy
    r_neck = 0.7 * float(np.median(np.linalg.norm(stub[:, :2] - stub_xy, axis=1))) if len(stub) > 10 else 0.3 * half
    funnelled = 0
    # (by bone heat's own word for what is head and neck - or, in the head's own column, whatever bone heat said: the
    #  front of a face that hangs before the chest is often given to the chest)
    # (it closes fast: the new face reaches lower than the neck's narrowest, and a slow funnel stands before its mouth)
    head_near = (np.abs(out[:, 0] - axis_xy[0]) < 1.7 * half) & (np.abs(out[:, 1] - axis_xy[1]) < 1.3 * half)
    z_cap = foot + 0.3 * (chin_z - foot)   # the stub ends low on the shoulders: seen from below, a collar at chin height hides the jaw
    for i in np.nonzero((out[:, 2] > foot) & (np.abs(out[:, 0] - axis_xy[0]) < 1.7 * half) & ((whn > 0.3) | (belong > 0.0) | head_near))[0]:
        k = min(1.0, max(0.0, (out[i, 2] - foot) / (0.35 * (chin_z - foot))))
        rr_ = min(1.0, max(0.0, (abs(out[i, 0] - axis_xy[0]) / half - 1.1) / 0.6))   # (as wide as the old jaw: lowered in the middle only, its sides stood as a wall before the new chin)
        s_ = max(min(1.0, max(0.0, (whn[i] - 0.3) / 0.3)), float(belong[i]), 1.0 - rr_ * rr_ * (3.0 - 2.0 * rr_)) * k * k * (3.0 - 2.0 * k)
        d_ = out[i, :2] - stub_xy
        r_ = float(np.linalg.norm(d_))
        if r_ > r_neck:
            out[i, :2] = stub_xy + d_ * ((1.0 - s_) + s_ * r_neck / r_)
            funnelled += 1
        if out[i, 2] > z_cap:   # (and what stood above is brought down under the new head's own neck)
            out[i, 2] -= s_ * 0.95 * (out[i, 2] - z_cap)
    region = np.union1d(region, column)
    carry = W[skull].mean(axis=0) if skull.any() else np.eye(len(names))[names.index("head")]
    carry[[i for i, n_ in enumerate(names) if n_ not in ("head", "neck_01", "spine_03")]] = 0.0   # the spine only: a collar bone would tilt it
    carry /= carry.sum()
    # (the neck under it passes from the head's weights to its own, so nothing tears where they meet)
    # (what is left of the body's own neck stays with the chest: carried by the head it rose before the new jaw when he looked up)
    stay = np.eye(len(names))[names.index("spine_03")]
    W[region] = W[region] * (1.0 - belong[region, None]) + stay[None, :] * belong[region, None]
    # (and nothing of the body under the new head follows the head or neck bone: partly carried, the old throat rose as a slab)
    under = (np.abs(out[:, 0] - axis_xy[0]) < 2.2 * half) & (np.abs(out[:, 1] - axis_xy[1]) < 2.2 * half) & (out[:, 2] > foot - 1.5 * (chin_z - foot))
    for bn_ in ("head", "neck_01"):
        bi_ = names.index(bn_)
        W[under, names.index("spine_03")] += W[under, bi_]
        W[under, bi_] = 0.0
    for bi, bname in enumerate(names):
        grp = gen.vertex_groups[bname]
        for i in region:
            if W[i, bi] > 1e-4:
                grp.add([int(i)], float(W[i, bi]), "REPLACE")
            else:
                grp.remove([int(i)])
    head_cut = skull   # (cut with the hands below, in one pass)
    for grp in list(head_obj.vertex_groups):
        head_obj.vertex_groups.remove(grp)
    for bi, bname in enumerate(names):
        if carry[bi] > 0:
            head_obj.vertex_groups.new(name=bname).add(list(range(len(head_obj.data.vertices))), float(carry[bi]), "REPLACE")
    gen.data.vertices.foreach_set("co", out.astype(np.float32).ravel())
    gen.data.update()
    head_obj.data.calc_loop_triangles()
    head_fit = {"scale": round(hs, 3), "bust_head_width": round(head_w, 3), "old_head_width": round(o_w, 2), "neck_at": round(neck_k / 64, 2),
                "triangles": len(head_obj.data.loop_triangles), "albedo": head_albedo, "body_vertices_tucked": tucked, "skull_cut": int(skull.sum()), "funnelled": funnelled, "chin_z": round(float(chin_z), 2), "foot_z": round(float(foot), 2), "cut_from": round(float(cut_from), 2), "place": [round(float(x), 2) for x in place], "axis_xy": [round(float(x), 2) for x in axis_xy], "stub_xy": [round(float(x), 2) for x in stub_xy], "r_neck": round(r_neck, 2), "half": round(half, 2), "column": int(len(column)), "head_box": [[round(float(x), 2) for x in bv.min(axis=0)], [round(float(x), 2) for x in bv.max(axis=0)]], "set_by_horns": bool(horned), "carried_by": {names[bi]: round(float(carry[bi]), 2) for bi in np.nonzero(carry)[0]}}

# the hands: the rig's own, cut from the old body, made as thick as the new wrists, and painted with the new body's
# forearm skin (each face takes the paint of the forearm at the same turn round the arm, as far up from the wrist as
# the face is down from it), then joined into the body. The generated hands are cut away.
if "head_cut" not in globals():
    head_cut = None
if HANDS == "rig" and gen.data.uv_layers:
    guv, lv, gtris = tree_uv, tree_lv, tree_tris
    only(old)
    bpy.ops.object.duplicate()
    hands = bpy.context.view_layer.objects.active
    hw_old = {s: group_weights(old, "hand" + s) for s in ("_l", "_r")}
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(hands.data)
    skin_loop = band == 1 if BANDS and os.path.exists(BANDS) else np.ones(len(old.data.loops), dtype=bool)
    drop = [face for face in bm.faces if not any(all(hw_old[s][v.index] > 0.2 for v in face.verts) for s in ("_l", "_r"))
            or sum(skin_loop[l.index] for l in face.loops) * 2 < len(face.loops)]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(hands.data)
    bm.free()
    hv = world_verts(hands)
    hw_vert = np.maximum(group_weights(hands, "hand_l"), group_weights(hands, "hand_r"))
    side_of = np.where(hv[:, 0] > 0, 0, 1)                 # 0: _l (x > 0), 1: _r
    fit = {}
    for si, side in enumerate(("_l", "_r")):
        w, e = np.array(real["hand" + side]), np.array(real["lowerarm" + side])
        a = unit(w - e)

        def girth(verts, pick):
            d = verts[pick] - w
            ring = np.abs(d @ a) < 0.02 * h_old
            return float(np.median(np.linalg.norm(d[ring] - np.outer(d[ring] @ a, a), axis=1))) if ring.sum() >= 6 else None
        arm_new = (W[:, names.index("hand" + side)] + W[:, names.index("lowerarm" + side)]) > 0.5
        arm_old = (hw_old[side] + group_weights(old, "lowerarm" + side)) > 0.5
        gn, go = girth(out, arm_new), girth(ov, arm_old)
        k = float(np.clip(gn / go, 1.0, 1.6)) if gn and go else 1.0
        mine = side_of == si
        pivot = w
        if side == GRIP_SIDE and grip_line is not None:      # the fist grows about the haft, so the haft stays in it
            c, sdir = grip_line
            mid = hv[mine].mean(axis=0)
            pivot = c + ((mid - c) @ sdir) * sdir
        hv[mine] = pivot + k * (hv[mine] - pivot)
        # the cuff (the hand's wrist end, where it is still half forearm) goes under the new forearm's skin
        for i in np.nonzero(mine & (hw_vert < 0.6))[0]:
            d = hv[i] - w
            ax = w + min(float(d @ a), 0.0) * a
            r = float(np.linalg.norm(hv[i] - ax))
            rn = skin_at(new_tree, ax, (hv[i] - ax) / max(r, 1e-6), r + 0.06 * h_old)
            if rn is not None and r > 0.88 * rn:
                hv[i] = ax + (hv[i] - ax) * (0.88 * rn / r)
        fit[side] = (w, a, float(np.linalg.norm(w - e)))
        hand_fit[side] = {"hands": "rig", "scale": round(k, 2), "wrist_girth_new": round(gn or 0, 2), "wrist_girth_old": round(go or 0, 2)}
    inv_m = np.array(hands.matrix_world.inverted())
    hands.data.vertices.foreach_set("co", (hv @ inv_m[:3, :3].T + inv_m[:3, 3]).astype(np.float32).ravel())
    hands.data.update()
    huv = np.zeros((len(hands.data.loops), 2), dtype=np.float32)
    for poly in hands.data.polygons:
        pts = hv[list(poly.vertices)]
        c = pts.mean(axis=0)
        w, a, forearm = fit["_l" if c[0] > 0 else "_r"]
        d = c - w
        along = float(d @ a)
        rho = d - along * a
        rho = unit(rho) if np.linalg.norm(rho) > 1e-4 else unit(np.cross(a, [0.0, 0.0, 1.0]))
        q = w - a * min(0.04 * h_old + 0.7 * abs(along), 0.8 * forearm)
        hit = new_tree.ray_cast(Vector((q + rho * 0.12 * h_old).tolist()), Vector((-rho).tolist()), 0.12 * h_old)
        if hit[0] is None:
            hit = new_tree.find_nearest(Vector(q.tolist()))
        vs, ls = gtris[hit[2]]
        p0, p1, p2 = out[vs[0]], out[vs[1]], out[vs[2]]
        nt = unit(np.cross(p1 - p0, p2 - p0))
        jac = np.column_stack([guv[ls[1]] - guv[ls[0]], guv[ls[2]] - guv[ls[0]], [0.0, 0.0]]) @ np.linalg.pinv(np.column_stack([p1 - p0, p2 - p0, nt]))
        base = guv[ls[0]] + jac @ (np.array(hit[0]) - p0)
        nf = unit(np.cross(pts[1] - pts[0], pts[2] - pts[0]))
        turn_f = np.array(Vector(nf.tolist()).rotation_difference(Vector(nt.tolist())).to_matrix())
        for li, p in zip(poly.loop_indices, pts):
            huv[li] = np.clip(base + jac @ (turn_f @ (p - c)), 0.002, 0.998)
    while len(hands.data.uv_layers) > 1:
        hands.data.uv_layers.remove(hands.data.uv_layers[-1])
    hands.data.uv_layers[0].name = gen.data.uv_layers.active.name
    hands.data.uv_layers[0].data.foreach_set("uv", huv.ravel())
    hands.data.materials.clear()
    for slot in gen.material_slots:
        hands.data.materials.append(slot.material)
    # the generated hands off, the rig's on
    cut = np.zeros(nv, dtype=bool)
    for side in ("_l", "_r"):
        cut |= W[:, names.index("hand" + side)] > 0.5
    hand_cut = cut.copy()
    if head_cut is not None:
        cut |= head_cut
    # the forearm's cut end is drawn in toward the wrist's line, so its ragged rim sits inside the hand and not over it
    tuck = np.array(out)
    for side in ("_l", "_r"):
        w_, a_, _ = fit[side]
        hw_new = W[:, names.index("hand" + side)]
        for i in np.nonzero(hw_new > 0.2)[0]:
            d = tuck[i] - w_
            ax = w_ + float(d @ a_) * a_
            tuck[i] = ax + (tuck[i] - ax) * (1.0 - 0.55 * min(1.0, (hw_new[i] - 0.2) / 0.3))
    gen.data.vertices.foreach_set("co", tuck.astype(np.float32).ravel())
    gen.data.update()
    bm = bmesh.new()
    bm.from_mesh(gen.data)
    bmesh.ops.delete(bm, geom=[face for face in bm.faces if all(cut[v.index] for v in face.verts)
                                 or (head_cut is not None and all(head_cut[v.index] for v in face.verts))], context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(gen.data)
    bm.free()
    # vertex colour: white, alpha 1 on the generated skin; on the grafted hands the forearms' own skin colour (their paint's
    # lit tone where it is not fire), alpha 0 - the shader paints them from that, not from their UVs
    tone = [0.3, 0.29, 0.33]
    paint = next((n.image for s_ in gen.material_slots if s_.material and s_.material.node_tree
                  for n in s_.material.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
    if paint is not None:
        pw, ph = paint.size
        ppx = np.array(paint.pixels[:], dtype=np.float32).reshape(ph, pw, paint.channels)[:, :, :3]
        fore = np.zeros(nv, dtype=bool)
        for side in ("_l", "_r"):
            fore |= W[:, names.index("lowerarm" + side)] > 0.6
        pick = guv[fore[lv]]
        sample = ppx[np.clip((pick[:, 1] * ph).astype(int), 0, ph - 1), np.clip((pick[:, 0] * pw).astype(int), 0, pw - 1)]
        sample = sample[(sample[:, 0] - sample[:, 2]) < 0.08]
        if len(sample) > 50:
            # the lit skin, not the paint's black crevices (which half its texels are): its upper fifth
            tone = [float(x) for x in np.clip(np.quantile(sample, 0.6, axis=0), 0, 1)]
    hand_fit["skin_tone_srgb"] = [round(x, 3) for x in tone]
    # (stored once more gamma-encoded: the colour reaches the shader linearised twice - by the exporter and by the engine)
    for o, rgba in ((gen, [1.0, 1.0, 1.0, 1.0]), (hands, [x ** (1.0 / 2.2) for x in tone] + [0.0])):
        col = o.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        col.data.foreach_set("color_srgb", np.tile(rgba, len(o.data.loops)).astype(np.float32))
        o.data.color_attributes.active_color = col
        o.data.color_attributes.render_color_index = o.data.color_attributes.find("Col")
    for m in list(hands.modifiers):
        hands.modifiers.remove(m)
    only(gen)
    hands.select_set(True)
    bpy.ops.object.join()
    gen = bpy.context.view_layer.objects.active
    bpy.ops.object.shade_smooth()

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
for o in list(slabs.values()) + ([kilt] if kilt is not None else []) + ([head_obj, shift] if head_obj is not None else []):
    o.hide_render = False
    o.select_set(True)
glb = os.path.join(OUT, NAME + ".glb")
bpy.ops.export_scene.gltf(filepath=glb, use_selection=True, export_format="GLB", export_animations=False, export_skins=True,
                          export_image_format="NONE", export_materials="NONE", export_yup=True, export_tangents=False,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False)
gen.data.calc_loop_triangles()
print("FIT_STATS " + json.dumps({
    "name": NAME, "glb": glb, "glb_kb": round(os.path.getsize(glb) / 1024), "albedo": albedo if image is not None else None,
    "albedo_kb": round(os.path.getsize(albedo) / 1024) if image is not None else 0, "triangles": len(gen.data.loop_triangles),
    "vertices": len(gen.data.vertices), "bones": len(names), "skinning": skinning, "scale": round(s, 3), "height": round(h_old, 2),
    "joints_moved_in_depth": moved, "arms_found": arm_fit, "hands": hand_fit, "head": head_fit, "paint": paint_fit, "stray_weights_fixed": strays, "worn_moved_out": worn, "checks": shots}))
