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
    return A[len(A) - A[::-1].index(name)] if name in A else default   # (given twice: the later one wins)


BODY, RIG, RIG_BODY, NAME, OUT = arg("--body"), arg("--rig"), arg("--rig-body"), arg("--name"), arg("--out-dir")
CHECK = arg("--check-dir", OUT)
TEX = int(arg("--texture", "1024"))
HEAD_TEX = int(arg("--head-texture", str(TEX)))   # the head's picture may be smaller than the body's (it is a tenth of him)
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


# (a rig with finger bones - the Worldbreaker's 53 - weighs a hand's fingers to them, not to the hand bone)
FINGERS = ("thumb", "index", "middle", "ring", "pinky")


def is_hand_bone(name, side):
    return name == "hand" + side or (name.endswith(side) and name.split("_")[0] in FINGERS)


def hand_group_weights(o, side):
    """A hand's weights on mesh `o`: its hand bone's and its finger bones' (if the rig has them), summed."""
    w = np.zeros(len(o.data.vertices))
    for g in o.vertex_groups:
        if is_hand_bone(g.name, side):
            w = w + group_weights(o, g.name)
    return np.minimum(w, 1.0)


def unit(v):
    return v / max(float(np.linalg.norm(v)), 1e-9)


SLABS = [x for x in arg("--slabs", "pauldron_l,pauldron_r,lodestone,bracer,greave_l,greave_r").split(",") if x]
SLAB_BONE = {"pauldron_l": "upperarm_l", "pauldron_r": "upperarm_r", "lodestone": "spine_03", "bracer": "lowerarm_r",
             "greave_l": "calf_l", "greave_r": "calf_r"}
GRIP = arg("--grip", "rod")           # the rig's mesh the right hand holds (its long axis is the haft's line)
GRIP_SIDE = arg("--grip-side", "_r")
GRIP_RADIUS = float(arg("--grip-radius", "0.55"))
# the rig's hands on a generated body: how much broader they may grow with the new wrists (a wrist in a bracer is a
# bracer's girth, not a wrist's), what a hand without a haft grows about ("wrist", or "centre": its palm - a hand on a
# shield's grip, whose fingers must not grow through the shield), and the skin tone they take: "cool" (the forearms'
# paint where it is not fire or flesh: slate, rock), "warm" (the arms' paint where it IS warm: flesh) or r,g,b
HAND_SCALE_MAX = float(arg("--hand-scale-max", "1.6"))
HAND_PIVOT = arg("--hand-pivot", "wrist")
HAND_TONE = arg("--hand-tone", "cool")
# what paints the rig's hands: "tone" (one skin tone, mottled by the shader: skin, slate, iron) or "uv" (the forearm's
# own paint, each face mapped from the wrist up the arm: a hand of bark, whose grain one tone cannot give)
HAND_PAINT = arg("--hand-paint", "tone")
# --hand-scraps <share>: loose pieces of the rig's hands (as cut from the old body) smaller than this share of their
# faces go (the Worldbreaker's patchy wrist weights left flakes of his old wrist round the new hands). 0: off.
HAND_SCRAPS = float(arg("--hand-scraps", "0"))
# a piece he holds on a hand (the Bastion Titan's wall-shield): the body behind it is broader now - his knee and his
# kilt came through it - so it is moved off him along its own thin way, away from the hand that holds it, by a share of
# his height.  name:share[;name:share]
HOLD_OUT = {kv.split(":")[0]: float(kv.split(":")[1]) for kv in arg("--hold-out", "").split(";") if ":" in kv}
# "rig": the hands are the rig's own (the old body's: the clips and the weapon were made for them), re-skinned in the new
# body's paint. "bend": the generated hands, the weapon hand's fingers bent round the haft (a poor fist: no finger bones).
HANDS = arg("--hands", "rig")
# --own-hands _l[,_r]: with the rig's hands, these sides keep the GENERATED hand all the same (turned at the wrist as
# "bend" turns a free hand): a free hand the sheet draws big and open (Stoneback's left), while the weapon hand is the
# rig's own, made for the haft and its clips (his generated right fist closed 1.5 m above the club's haft)
OWN_HANDS = [s for s in arg("--own-hands", "").split(",") if s in ("_l", "_r")]
# a hand that is a plate (the Frostbound's ice fist: on his sheet the right hand and forearm are cased in ice):
# side:plate[;side:plate], e.g. "_r:gauntlet". The generated hand of that side stays on the skin - --plates cuts it out
# with the forearm's ice as that plate (limb:lowerarm_r>hand_r,.. with gone:hand_r) - and the rig's hand of that side
# is not joined into the body: it is what is under the plate (joined into under_<plate>, seen once the plate breaks).
HAND_PLATE = {kv.split(":")[0]: kv.split(":")[1] for kv in arg("--hand-plate", "").split(";") if ":" in kv}
# a head of his own: a generated bust (head, neck, shoulders; facing -Y like the body). A whole body's face is a few
# hundred texels of its picture and comes out a blank; a head made alone from a close picture has a face.
HEAD = arg("--head")
# --head-ratio r: the bust is thinned to r of its faces as it is read (Blender's collapse decimation). The Worldbreaker's
# triangles have a budget (docs/systems/F3.md), and a plate cut from the head counts twice: itself, and the bare skin
# waiting under it.
HEAD_RATIO = float(arg("--head-ratio", "1"))
HEAD_SCALE = float(arg("--head-scale", "1.12"))
# 2026-12-05: a horned bust is sized by the body's own horns, and a generated body's own head is small for its bulk (the
# owner: "looks real bad"). --head-grow makes the new head that much larger than the body's own; --head-lift is the
# share of the added height that goes up (the rest goes down: the chin sinks toward the collar).
HEAD_GROW = float(arg("--head-grow", "1.0"))
HEAD_LIFT = float(arg("--head-lift", "0.5"))
# --head-tall: the bust's size said outright - from its top to its chin (--neck-at), as a share of the body's height.
# For a head that ends in a point (the Frostbound's cairn-crown): a cone is as broad at its top slab at any size, so
# "the same breadth as the body's top slab" has no one answer, and the measure ran away to a head a quarter the size.
HEAD_TALL = float(arg("--head-tall", "0"))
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
# --bust-column-low "z,half width,middle in depth,half depth": from z (of the bust, from its top) down, this column
# instead. A head under a crown broader than itself: one column wide enough for the crown also keeps the bust's bare
# chest beside its beard (a pale bib on the Frostbound's chest).
BUST_COLUMN_LOW = [float(x) for x in arg("--bust-column-low", "").split(",")] if arg("--bust-column-low", "") else None
HEAD_REACH = float(arg("--head-reach", "1.0"))   # how wide a column of the body counts as its old head and neck (a grown, wide-horned head reaches the pauldrons: they stretch into fins)
BODY_CHIN_UP = float(arg("--body-chin-up", "0.0"))
# 2026-12-06 (the Stormcaller): a body whose own head is already the bust's design at the bust's size - beard on the
# chest, a bell's handle behind the neck - is not helped by the funnel made for the Cinder Titan (it crumpled the
# handle and the nape into shards). "keep": only the body's skull is cut; its neck, beard and all behind stay as they are.
BODY_NECK = arg("--body-neck", "funnel")
# ("keep" only) how much of the bust column's depth, from its back, the body keeps of its own under the new head: a quarter
# for a head with something behind it that must stay (a bell's handle); less for a head whose nape is the bust's own
COVER_BACK = float(arg("--cover-back", "0.25"))
# ("keep" only) --cover-from <d>: what the bust's column covers is cut from d (of the body's height) above the bust's
# lowest point (not given: 1.2 rim widths). Stoneback's body kept its own round chin just under that, in front of the
# bust's throat, and it showed as a second chin under the new beard: 0 cuts it and the bust's tucked throat shows there.
COVER_FROM = arg("--cover-from", "")
# --keep-behind <d>: nothing behind the bust's column (d of the body's height further back) is cut as the old head
# (off when not given: the old head is all that is joined to its column above the chin, whatever its depth)
KEEP_BEHIND = arg("--keep-behind", "")
# --spare-plates a,b: what lies in these plates' boxes (from --plates) is never cut as the old head (see the head's fit)
SPARE_PLATES = [s for s in arg("--spare-plates", "").split(",") if s]
SCRAP_BELOW = float(arg("--scrap-below", "0"))   # a free-hanging scrap of the old head may reach this far (of the body's height) under the bust
# --body-drop "x0,x1,y0,y1,z0,z1[/...]": the body's faces wholly inside these boxes (shares of the height, as the boxes of
# --plates) go with the old head. A flap of the old head's horn root, joined to the collar, stood out beside the new
# Worldbreaker's temple: no column cut or scrap rule could tell it from the body round it.
BODY_DROP = [[float(x) for x in b_.split(",")] for b_ in arg("--body-drop", "").split("/") if b_]
# ... and the bust's open rims (under the beard, round the back of the skull) are laid onto the body's skin over this
# width (a fraction of the body's height), and carried there by the body's own bones, so no lip hangs free.
RIM_TUCK = float(arg("--rim-tuck", "0"))
# (how far a rim vertex may go to reach the body's skin, in rim widths: at 2.5 a vertex of the Frostbound's nape went
#  1.4 m sideways to the ice on his shoulder and drew a dark wedge behind his ear)
RIM_REACH = float(arg("--rim-reach", "2.5"))
HEAD_FORWARD = arg("--head-forward", "")   # "auto", or a fraction of the body's height (see where the bust is placed)
BURN_HALF = float(arg("--burn-half", "0.20"))   # half the width of the face's strip where paint may burn (eyes), of the bust's height
PLATES = arg("--plates", "")   # his plates cut out of the generated skin: see plates.py for the spec
# --arm-tube k[,soft]: an arm's weights only within k times the arm's own girth of its line (shoulder - elbow - wrist -
# fingertips), fading out over `soft` more; the girth is read on the arm's free outer side. A fat figure whose arms
# hang against his belly (the Ogre King) is one hull there, and bone heat gives the belly and the bell's edge beside
# the arm a share of it: they were dragged up with the arm in big sheets. Off when not given.
ARM_TUBE = [float(x) for x in arg("--arm-tube", "").split(",")] if arg("--arm-tube", "") not in ("", "none") else None   # ("none": off, for -Extra)
HEAD_DIM = float(arg("--head-dim", "0.0"))
HEAD_GRAIN = float(arg("--head-grain", "0.0"))
# --head-albedo: another picture for the head's paint on the same UVs (as --albedo for the body); --head-paint keep:
# leave the head's paint as it is (a head and a body painted from the same sheet need no matching: matching would grey
# a white beard toward the body's bronze and slate)
HEAD_ALBEDO = arg("--head-albedo")
HEAD_PAINT = arg("--head-paint", "match")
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
    hv = ov[hand_group_weights(old, side) > 0.5]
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
# --albedo: another picture for the body's paint, on the same UVs (the owner's sheet laid back onto the generated body
# by the asset pipeline's ref_project.py: its straps, buckles and engraving are sharper than the generator's own paint)
ALBEDO = arg("--albedo")
# --glow-blue t: where the GENERATOR's own paint is blue (blue over red by more than t: the Stormcaller's lodestone) the
# skin's vertex colour gets red 0 - the game's shader lights it with the storm (storm_body.gdshader). Measured on the
# generator's paint, not on --albedo's: a sheet's gem can be near black, the generator paints it a clear blue.
GLOW_BLUE = float(arg("--glow-blue", "0"))
paint_own = next((n.image for s_ in gen.material_slots if s_.material and s_.material.node_tree
                  for n in s_.material.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
glow_fit = {}
if ALBEDO and os.path.exists(ALBEDO):
    albedo_given = bpy.data.images.load(os.path.abspath(ALBEDO))
    for slot in gen.material_slots:
        if slot.material and slot.material.node_tree:
            for node in slot.material.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image:
                    node.image = albedo_given
for o in list(bpy.data.objects):
    if o.type == "EMPTY":
        bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
gv = world_verts(gen)
# --scale-top <share>: the old body's top is the top of its head, but the sheet's figure may wear above its head what the
# old model carries as a piece of its own (the Rootwarden's antlers: 2.7 m over his crown). Then that share of the
# generated body's height (up to its crown) is made the old body's height, not all of it: scaled to its antlers' tips,
# the Rootwarden stood 8% short of his own skeleton - shoulders under the shoulder joints, his crown under his head.
SCALE_TOP = float(arg("--scale-top", "1.0"))
s = h_old / (SCALE_TOP * float(gv[:, 2].max() - gv[:, 2].min()))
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

def part_and_close(bm, lab_f, part_e, names_=("body", "trail"), round_sides=(0, 1), corners=False, rounder=None, filler=None,
                   cap_edge=0.012):
    """Parts `bm` along `part_e` (edges between faces labelled 0 and 1 in `lab_f`; -1 is left unparted) and closes
    each side's opening (caps labelled side + 2), rounded and painted with the skin beside it. Returns (caps, halved).
    `corners`: two sides that meet in a corner only are parted there too (else the opening is a figure eight and its
    fill a sheet across it), and each side's rim is gathered on its own. `rounder(bm, side)` rounds that side's cap
    instead of the level-slab rule; `filler(bm, run, side)` closes an opening instead of the scan fill and returns
    (faces, new vertices)."""
    pre_rim ={e for e in bm.edges if len(e.link_faces) != 2}
    bmesh.ops.split_edges(bm, edges=part_e)
    if corners:
        for v in list(bm.verts):
            groups = {}
            for f in v.link_faces:
                if f[lab_f] >= 0:
                    groups.setdefault(f[lab_f], []).append(f)
            if len(groups) > 1:
                for fs in list(groups.values())[1:]:
                    for f in fs:
                        bmesh.utils.face_vert_separate(f, v)
    # the openings: the new open edges, grouped into connected runs, each closed by a fan to its middle
    rim = [e for e in bm.edges if len(e.link_faces) == 1 and e not in pre_rim and e.link_faces[0][lab_f] >= 0]
    uvl = bm.loops.layers.uv.active
    paint_img = next((n.image for s_ in gen.material_slots if s_.material and s_.material.node_tree
                      for n in s_.material.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
    px_ = None
    if uvl is not None and paint_img is not None:
        pw_, ph_ = paint_img.size
        px_ = np.array(paint_img.pixels[:], dtype=np.float32).reshape(ph_, pw_, paint_img.channels)[:, :, :3]
    by_v = {}

    def _vk(v, e):   # (with `corners` each side's rim is gathered on its own: they meet where a parting ends)
        return (v, e.link_faces[0][lab_f]) if corners else v

    for e in rim:
        for v in e.verts:
            by_v.setdefault(_vk(v, e), []).append(e)
    seen_e, caps = set(), []
    for e0 in rim:
        if e0 in seen_e:
            continue
        run, stack = [], [e0]
        seen_e.add(e0)
        while stack:
            e = stack.pop()
            run.append(e)
            for v in e.verts:
                for e2 in by_v[_vk(v, e)]:
                    if e2 not in seen_e:
                        seen_e.add(e2)
                        stack.append(e2)
        side_ = run[0].link_faces[0][lab_f]
        rv = list({v for e in run for v in e.verts})
        mid = sum((v.co for v in rv), Vector()) / len(rv)
        uv_flat = None
        if px_ is not None:
            uvs = np.array([[l[uvl].uv.x, l[uvl].uv.y] for e in run for l in e.link_faces[0].loops])
            lum = px_[np.clip((uvs[:, 1] * ph_).astype(int), 0, ph_ - 1), np.clip((uvs[:, 0] * pw_).astype(int), 0, pw_ - 1)].mean(axis=1)
            uv_flat = uvs[np.argsort(lum)[len(lum) // 4]].tolist()
        # (a scan fill across the opening, not a fan to its middle: the leg's opening is a long strip up the outside of
        #  his foot and shin, and a fan made a tent over it). Wound as the faces beside it are, by a vote of the rim's edges.
        if filler is not None:
            made, extra_v = filler(bm, run, side_)
        else:
            made = [f for f in bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=run)["geom"]
                    if isinstance(f, bmesh.types.BMFace)]
            extra_v = []
        if not made:   # (the fill failed: a fan to the middle)
            c = bm.verts.new(mid)
            extra_v = [c]
            for e in run:
                try:
                    made.append(bm.faces.new((e.verts[0], e.verts[1], c), e.link_faces[0]))
                except ValueError:
                    pass
        made_s = set(made)
        vote = 0
        for e in run:
            f_old = next((f for f in e.link_faces if f not in made_s), None)
            f_new = next((f for f in e.link_faces if f in made_s), None)
            if f_old is None or f_new is None:
                continue
            d_old = next(l.vert for l in f_old.loops if l.edge == e)
            d_new = next(l.vert for l in f_new.loops if l.edge == e)
            vote += 1 if d_old != d_new else -1      # a manifold runs an edge one way in each of its faces
        for nf in made:
            if vote < 0:
                nf.normal_flip()
            nf[lab_f] = side_ + 2          # 3: the trail's cap, 2: the body's
            nf.smooth = True
            if uv_flat is not None:
                for l in nf.loops:
                    l[uvl].uv = uv_flat
            nf.normal_update()
        if made:
            n_ = sum((f.normal * f.calc_area() for f in made), Vector())
            n_ = n_.normalized() if n_.length > 1e-12 else Vector((0.0, 0.0, 0.0))
            for v in rv + extra_v:
                v.co -= n_ * 3e-4 * h_old          # each side drawn back into itself, away from the other
        caps.append({"side": names_[side_], "edges": len(run), "faces": len(made),
                     "closed": all(len(by_v[(v, side_) if corners else v]) == 2 for v in rv), "at": [round(float(x), 2) for x in mid]})
    # the caps painted with the skin beside them: in one tone the leg's opening (where the roots grew onto it: a strip
    # 0.22 of his height up the outside of his foot and shin) was a flat grey patch. Each cap is cut into small faces
    # (its inner edges halved until none is longer than 0.012 of his height) and each small face takes the paint of the
    # nearest face of its own side's skin, laid flat onto that face (as the rig's hands take the forearm's)
    cap_split = 0
    if uvl is not None:
        for _ in range(6):
            cap_e = {e for f in bm.faces if f[lab_f] >= 2 for e in f.edges}
            long_e = [e for e in cap_e if all(ff[lab_f] >= 2 for ff in e.link_faces) and e.calc_length() > cap_edge * h_old]
            if not long_e:
                break
            cap_split += len(long_e)
            bmesh.ops.subdivide_edges(bm, edges=long_e, cuts=1, use_grid_fill=False)
            bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if f[lab_f] >= 2 and len(f.verts) > 3])
        # ... and rounded: a flat cap over a strip of a limb is its chord, and caught the light as a plane. Each inner
        # point goes out from its own limb's middle at its height (the middle of that side's skin in a level slab near
        # the cap) to the radius the cap's rim has there.
        for side_ in round_sides:
            if rounder is not None:
                caps.append(rounder(bm, side_))
                continue
            cap_v = {v for f in bm.faces if f[lab_f] == side_ + 2 for v in f.verts}
            if not cap_v:
                continue
            rim_v = [v for v in cap_v if any(ff[lab_f] == side_ for ff in v.link_faces)]
            inner_v = [v for v in cap_v if all(ff[lab_f] >= 2 for ff in v.link_faces)]
            if len(rim_v) < 3 or not inner_v:
                continue
            cc = np.array([v.co[:] for v in cap_v]).mean(axis=0)
            own = np.array([v.co[:] for v in bm.verts if v.link_faces and all(ff[lab_f] == side_ for ff in v.link_faces)])
            own = own[np.linalg.norm(own[:, :2] - cc[:2], axis=1) < 0.12 * h_old]
            rim_p = np.array([v.co[:] for v in rim_v])
            rounded = 0
            for v in inner_v:
                p = np.array(v.co[:])
                sl = own[np.abs(own[:, 2] - p[2]) < 0.01 * h_old]
                rs = rim_p[np.abs(rim_p[:, 2] - p[2]) < 0.015 * h_old]
                if len(sl) < 6 or len(rs) < 2:
                    continue
                c2 = (sl[:, :2].min(axis=0) + sl[:, :2].max(axis=0)) / 2
                R = float(np.median(np.linalg.norm(rs[:, :2] - c2, axis=1)))
                d2 = p[:2] - c2
                r = float(np.linalg.norm(d2))
                if r < 1e-6 or r >= R:
                    continue
                v.co.x, v.co.y = float(c2[0] + d2[0] / r * R), float(c2[1] + d2[1] / r * R)
                rounded += 1
            caps.append({"side": names_[side_], "rounded_points": rounded, "of": len(inner_v)})
        from mathutils.bvhtree import BVHTree
        bm.verts.index_update()
        bm.verts.ensure_lookup_table()
        vco = [v.co.copy() for v in bm.verts]
        for side_ in (0, 1):
            src = [f for f in bm.faces if f[lab_f] == side_ and len(f.verts) == 3]
            caps_f = [f for f in bm.faces if f[lab_f] == side_ + 2]
            if not src or not caps_f:
                continue
            tree_ = BVHTree.FromPolygons(vco, [[v.index for v in f.verts] for f in src])
            for f in caps_f:
                c = f.calc_center_median()
                loc, _, idx, _ = tree_.find_nearest(c)
                if idx is None:
                    continue
                sf = src[idx]
                p = [np.array(v.co[:]) for v in sf.verts]
                uv = [np.array(l[uvl].uv[:]) for l in sf.loops]
                nt = unit(np.cross(p[1] - p[0], p[2] - p[0]))
                jac = np.column_stack([uv[1] - uv[0], uv[2] - uv[0], [0.0, 0.0]]) @ np.linalg.pinv(np.column_stack([p[1] - p[0], p[2] - p[0], nt]))
                base = uv[0] + jac @ (np.array(loc[:]) - p[0])
                f.normal_update()
                turn_ = np.array(f.normal.rotation_difference(Vector(nt.tolist())).to_matrix()) if f.normal.length > 1e-9 else np.eye(3)
                for l in f.loops:
                    l[uvl].uv = np.clip(base + jac @ (turn_ @ (np.array(l.vert.co[:]) - np.array(c[:]))), 0.002, 0.998).tolist()
    return caps, cap_split


# ---- 1a0. (--arm-part) an upper arm grown into his flank. The Ogre King's arms hang close beside a broad trunk, and the
#          generator made each upper arm and his flank ONE hull from the shoulder down to the elbow; only the forearms
#          hang free. Bone heat shares that hull between arm and trunk, and when an arm rises it is drawn out into a
#          curtain from the elbow to the hip. So each arm is parted from the trunk first: below `cut` (a share of his
#          height, just under the elbow) the forearm is a part of its own (the part on that side that does not reach the
#          ground); above it the arm is what lies within `k` times the forearm's girth (read on its top ring) of the line
#          from the shoulder joint to the middle of that ring - the joint's sphere included, so the border is one loop,
#          over the shoulder. The mesh is parted along it and each side's opening closed (part_and_close). The label
#          rides on the vertices (attribute `arm_side`: 1 left, 2 right); after the weighting the arm's own piece keeps
#          only that arm's bones and the rest none of them, blended in from nothing at `t0` to all at `t1` of the way
#          from the shoulder joint to the elbow - at the shoulder's top both rims keep what bone heat gave them, and
#          stay together.
#   --arm-part <k>,<cut>[,<t0>,<t1>]      e.g. 1.2,0.62,0.25,0.6
ARM_PART = arg("--arm-part", "")
arm_part_fit, arm_part_line = {}, {}
if ARM_PART:
    import bmesh
    _ap = [float(x) for x in ARM_PART.split(",")]
    ap_k, ap_cut = _ap[0], _ap[1]
    ap_t0, ap_t1 = (_ap[2], _ap[3]) if len(_ap) > 3 else (0.25, 0.6)
    _ap_trail = arg("--trail", "").split(",")[0]
    for side, sgn, code in (("_l", 1.0, 1), ("_r", -1.0, 2)):
        if side == _ap_trail:
            continue
        bm = bmesh.new()
        bm.from_mesh(gen.data)
        lab_a = bm.verts.layers.int.get("arm_side") or bm.verts.layers.int.new("arm_side")
        lab_f = bm.faces.layers.int.new("arm_part")      # (made before any held reference: a new layer invalidates them)
        # (the paint's seams split the hull into patches: on this side, above his knees, the vertices are joined by
        #  position first, so the border is one loop and so is each opening - face corners keep their own UVs)
        bmesh.ops.remove_doubles(bm, verts=[v for v in bm.verts if v.co.x * sgn > -0.02 * h_old
                                            and v.co.z > zmin_old + 0.2 * h_old], dist=2e-4 * h_old)
        bm.verts.ensure_lookup_table()
        bm.verts.index_update()
        bm.faces.ensure_lookup_table()
        bm.faces.index_update()
        P = np.array([v.co[:] for v in bm.verts])
        zr = (P[:, 2] - zmin_old) / h_old
        # the forearm, read off the outline (the hands may rest on his hips, so it is no part of its own): at each height
        # below the cut, what lies beyond the widest gap beside the trunk
        found = []
        for z in np.arange(0.30, ap_cut, 0.01):
            sl_ = np.nonzero((np.abs(zr - z) < 0.006) & (P[:, 0] * sgn > 0.06 * h_old))[0]
            if len(sl_) < 8:
                continue
            xs = np.sort(P[sl_, 0] * sgn)
            gaps = np.diff(xs)
            k_ = int(np.argmax(gaps))
            if gaps[k_] > 0.012 * h_old:
                found.append(sl_[P[sl_, 0] * sgn > xs[k_] + 1e-6])
        fit_ = {"levels_with_a_gap": len(found)}
        arm_part_fit[side] = fit_
        if len(found) < 5:
            fit_["found"] = False
            bm.free()
            continue
        limb = np.concatenate(found)
        top_ = P[limb[zr[limb] > zr[limb].max() - 0.015]]
        E = (top_.min(axis=0) + top_.max(axis=0)) / 2
        r_e = float(np.median(np.linalg.norm(top_[:, :2] - E[:2], axis=1)))
        S = np.array(real["upperarm" + side])
        near_ = P[(P[:, 0] - S[0]) ** 2 + (P[:, 2] - S[2]) ** 2 < (0.035 * h_old) ** 2]
        if len(near_) >= 12:
            S[1] = float((near_[:, 1].min() + near_[:, 1].max()) / 2)
        far_ = np.linalg.norm(P[limb] - S, axis=1)
        T = P[limb][far_ >= np.quantile(far_, 0.97)].mean(axis=0)      # the fingertips' end
        se = E - S
        F = [[v.index for v in f.verts] for f in bm.faces]
        C = np.array([P[ix].mean(axis=0) for ix in F])
        zc = (C[:, 2] - zmin_old) / h_old

        def _seg_d(a_, b_):
            ab_ = b_ - a_
            t_ = np.clip(((C - a_) @ ab_) / max(float(ab_ @ ab_), 1e-12), 0.0, 1.0)
            return np.linalg.norm(C - (a_ + t_[:, None] * ab_), axis=1)

        d_fore = _seg_d(E, T)
        d_ = np.minimum(_seg_d(S, E), d_fore)
        # the arm: what joins the forearm's core (below the cut, near its line) along faces within k girths of the line
        f_nb = [[] for _ in F]
        for e in bm.edges:
            lf_ = e.link_faces
            if len(lf_) == 2:
                f_nb[lf_[0].index].append(lf_[1].index)
                f_nb[lf_[1].index].append(lf_[0].index)
        core = np.nonzero((zc < ap_cut) & (d_fore < 0.9 * r_e) & (C[:, 0] * sgn > 0))[0]
        tube = (d_ < ap_k * r_e) & (C[:, 0] * sgn > 0)
        lab = np.zeros(len(F), dtype=np.int64)
        lab[core] = 1
        stack = list(core)
        while stack:
            a = stack.pop()
            for b in f_nb[a]:
                if lab[b] == 0 and tube[b]:
                    lab[b] = 1
                    stack.append(b)
        # the rest falls into pieces along the arm's faces: the piece that holds his trunk (faces far from the line) is
        # the trunk's; any other piece that touches the arm is the arm's (fingers wider than the tube, a flap of sleeve)
        comp = np.full(len(F), -1, dtype=np.int64)
        n_c, given = 0, 0
        for s0 in range(len(F)):
            if lab[s0] != 0 or comp[s0] >= 0:
                continue
            members, stack, touches, far_c = [s0], [s0], False, False
            comp[s0] = n_c
            while stack:
                a = stack.pop()
                far_c = far_c or d_[a] > 3.0 * ap_k * r_e
                for b in f_nb[a]:
                    if lab[b] == 1:
                        touches = True
                    elif comp[b] < 0:
                        comp[b] = n_c
                        members.append(b)
                        stack.append(b)
            if touches and not far_c:
                lab[members] = 1
                given += len(members)
            n_c += 1
        fit_["pieces_given_to_the_arm"] = given
        # (parted above the cut only: below it the forearm hangs free but for where a hand rests on his hip, and a
        #  parting there cut patches out of the hip; the parting ends at the cut, its two rims together there)
        for f, l_, z_ in zip(bm.faces, lab, zc):
            f[lab_f] = int(l_) if z_ >= ap_cut else -1
        part_e = [e for e in bm.edges if len(e.link_faces) == 2 and min(f[lab_f] for f in e.link_faces) >= 0
                  and e.link_faces[0][lab_f] != e.link_faces[1][lab_f]]
        line_pts = [S, E, T]

        def _near(p):
            """The nearest point of the arm's line, and how far along it (0 shoulder, 1 elbow, 2 fingertips)."""
            best_ = None
            for k2 in range(2):
                a_, b_ = line_pts[k2], line_pts[k2 + 1]
                ab_ = b_ - a_
                t_ = float(np.clip((p - a_) @ ab_ / max(float(ab_ @ ab_), 1e-12), 0.0, 1.0))
                c_ = a_ + t_ * ab_
                if best_ is None or np.linalg.norm(p - c_) < np.linalg.norm(p - best_[0]):
                    best_ = (c_, k2 + t_)
            return best_

        def _zip_fill(bm_, run, side_):
            """An opening along the arm closed as a zipper: a middle line runs along it (the mean of its rim at each
            place along the arm's line, 0.05 apart), and every rim edge is joined to the stretch of that line beside
            it. The two flanks of the opening share the middle line, so the cap is whole even where the rim is no
            closed loop (it ends where the parting met an opening the mesh already had)."""
            rv_ = list({v for e in run for v in e.verts})
            s_of = {v: _near(np.array(v.co[:]))[1] for v in rv_}
            s_all = np.array(list(s_of.values()))
            s0, s1 = float(s_all.min()), float(s_all.max())
            nb = max(1, int(np.ceil((s1 - s0) / 0.05)))
            bin_of = {v: min(nb - 1, int((s_of[v] - s0) / max(s1 - s0, 1e-9) * nb)) for v in rv_}
            sums = np.zeros((nb, 3))
            cnt = np.zeros(nb)
            for v in rv_:
                sums[bin_of[v]] += v.co[:]
                cnt[bin_of[v]] += 1
            have = np.nonzero(cnt)[0]
            mids = np.array([np.interp(np.arange(nb), have, sums[have, k3] / cnt[have]) for k3 in range(3)]).T
            cv = [bm_.verts.new(Vector(m_.tolist())) for m_ in mids]
            made_ = []
            for e in run:
                f_old = e.link_faces[0]
                lo = next(l for l in f_old.loops if l.edge == e)
                w_, u_ = lo.link_loop_next.vert, lo.vert        # (the cap runs the edge the other way)
                iw, iu = bin_of[w_], bin_of[u_]
                tris = [(w_, u_, cv[iu])]
                k3 = iu
                step = 1 if iw > iu else -1
                while k3 != iw:
                    tris.append((w_, cv[k3], cv[k3 + step]))
                    k3 += step
                for t3 in tris:
                    if len({id(x) for x in t3}) < 3:
                        continue
                    try:
                        made_.append(bm_.faces.new(t3, f_old))
                    except ValueError:
                        pass
            return made_, cv

        trunk_pts = P[np.abs(P[:, 0]) < 0.15 * h_old]

        def _trunk_mid(p):
            """His trunk's middle at the height of p (the middle of its slab there, seen from above)."""
            sl_ = trunk_pts[np.abs(trunk_pts[:, 2] - p[2]) < 0.01 * h_old]
            y_ = float((sl_[:, 1].min() + sl_[:, 1].max()) / 2) if len(sl_) >= 6 else float(np.median(trunk_pts[:, 1]))
            return np.array([0.0, y_, p[2]])

        def _round_arm(bm_, side_):
            """Each cap goes out to the radius its rim has at that place along the arm's line: the arm's (its inner
            side, where it grew into the flank) from the arm's own line, the trunk's (his flank) from his trunk's
            middle at that height, so neither is a flat sheet catching the light when the arm is raised."""
            cap_v = {v for f in bm_.faces if f[lab_f] == side_ + 2 for v in f.verts}
            rim_v = [v for v in cap_v if any(ff[lab_f] == side_ for ff in v.link_faces)]
            inner_v = [v for v in cap_v if all(ff[lab_f] >= 2 for ff in v.link_faces)]
            if len(rim_v) < 3 or not inner_v:
                return {"side": ("arm" + side) if side_ else "trunk", "rounded_points": 0}

            def _centre(p):
                if side_:
                    return _near(p)
                return _trunk_mid(p), _near(p)[1]

            rim_info = [(_centre(np.array(v.co[:])), np.array(v.co[:])) for v in rim_v]
            rim_s = np.array([ri[0][1] for ri in rim_info])
            rim_r = np.array([np.linalg.norm(ri[1] - ri[0][0]) for ri in rim_info])
            n_r = 0
            for v in inner_v:
                p = np.array(v.co[:])
                c_, s_ = _centre(p)
                close = np.abs(rim_s - s_) < 0.08
                if close.sum() < 2:
                    continue
                R = float(np.median(rim_r[close]))
                d2 = p - c_
                r = float(np.linalg.norm(d2))
                if 1e-6 < r < R:
                    v.co = Vector((c_ + d2 / r * R).tolist())
                    n_r += 1
            return {"side": ("arm" + side) if side_ else "trunk", "rounded_points": n_r, "of": len(inner_v)}

        caps_, halved_ = part_and_close(bm, lab_f, part_e, names_=("trunk", "arm" + side), round_sides=(0, 1),
                                        corners=True, rounder=_round_arm, filler=_zip_fill, cap_edge=0.03)
        bm.verts.index_update()
        n_arm = 0
        for v in bm.verts:
            if v.link_faces and all(f[lab_f] in (1, 3) for f in v.link_faces):
                v[lab_a] = code
                n_arm += 1
        if os.environ.get("ARM_PART_DEBUG"):   # the parted mesh (shares of his height) and each face's label
            np.savez(os.environ["ARM_PART_DEBUG"] + side + ".npz", v=(np.array([v.co[:] for v in bm.verts]) - [0, 0, zmin_old]) / h_old,
                     f=np.array([[v.index for v in f.verts][:3] for f in bm.faces], dtype=np.int64),
                     lab=np.array([f[lab_f] for f in bm.faces], dtype=np.int64),
                     line=(np.array([S, E]) - [0, 0, zmin_old]) / h_old, girth=r_e / h_old)
        bm.faces.layers.int.remove(lab_f)
        bm.to_mesh(gen.data)
        bm.free()
        gen.data.update()
        arm_part_line[side] = (S, E)
        fit_.update({"girth": round(r_e / h_old, 4), "shoulder": [round(float(x), 2) for x in S], "elbow": [round(float(x), 2) for x in E],
                     "arm_faces": int(lab.sum()), "edges_parted": len(part_e), "arm_vertices": n_arm,
                     "caps": [c_ for c_ in caps_ if "edges" in c_][:6], "caps_made": sum(1 for c_ in caps_ if "edges" in c_),
                     "cap_edges_halved": halved_})
    gv = world_verts(gen)


# ---- 1a. an arm that ends in a trail (--trail; the Rootwarden: on his sheet the left arm is a bundle of roots from the
#          shoulder down, and below the wrist the roots hang to the ground beside his left foot - the game hangs its own
#          roots on hand_l). Generated as one hull, the roots' foot is fused with his left foot, and bone heat shares
#          the column between the hand and the leg: it is smeared into a curtain as soon as he moves. So the trail is
#          parted from the body first:
#          between `fuse` and `below` (shares of his height) the column and the body stand apart, with nothing of either
#          at x = `gap` on that side (the stats' `gap_crossings` must be 0); there each is a seed, the column beyond the
#          gap and the body within it. Below `fuse` they are one hull, and each vertex goes to the seed it is nearer to
#          ALONG THE MESH (the two fronts run down the leg and down the roots and meet in the crease where the roots
#          grew onto the foot - roots that wrap the foot stay on it). The mesh is parted along that line, and each side's
#          opening closed with a fan of one dark tone (each side drawn back a hair, 3e-4 of his height, so nothing that
#          joins the mesh by position later joins them again; an upright plane was tried first: the column's own inner
#          side wanders across any plane, and the column stayed joined to the leg through it).
#          The trail is left out of the joints' and the arms' measuring (the wrist is set at the column's top, the elbow
#          at the rig's proportion on the line from the shoulder); after the weighting it is given whole to the hand's
#          bone, the forearm above it blended into that over `band` (along the mesh), and nothing else below the wrist
#          keeps any weight of that arm. No rig hand is grafted on that side.
#   --trail <side>,<below>,<gap>[,<band>[,<fuse>[,<lean>]]]      e.g. _l,0.50,0.068,0.04,0.31,1.5
TRAIL = arg("--trail", "")
trail = np.zeros(len(gen.data.vertices), dtype=bool)
trail_c = np.zeros(len(gen.data.vertices))
trail_fit = {}
TRAIL_SIDE = ""
if TRAIL:
    import bmesh
    import heapq
    _tp = TRAIL.split(",")
    TRAIL_SIDE = _tp[0]
    t_sgn = 1.0 if TRAIL_SIDE == "_l" else -1.0
    t_below, t_gap = float(_tp[1]), float(_tp[2])
    t_band = float(_tp[3]) if len(_tp) > 3 else 0.04
    t_fuse = float(_tp[4]) if len(_tp) > 4 else 0.3
    # (lean: the body's front runs this much faster - below 1 nothing changes; at 1.5 the root mass round his foot stays
    #  with the foot, and the parting runs through the thinner tendrils above it: smaller openings on both sides)
    t_lean = float(_tp[5]) if len(_tp) > 5 else 1.0
    zb_, zf_, xg_ = zmin_old + t_below * h_old, zmin_old + t_fuse * h_old, t_gap * h_old
    bm = bmesh.new()
    bm.from_mesh(gen.data)
    lab_f = bm.faces.layers.int.new("trail_side")      # (made first: a new layer invalidates held references)
    # (seams of the paint split the mesh into patches: below the wrist, on that side, the vertices are joined by
    #  position first, so the fronts cross the seams and each opening is one loop - face corners keep their own UVs)
    bmesh.ops.remove_doubles(bm, verts=[v for v in bm.verts if v.co.z < zb_ + 0.02 * h_old and v.co.x * t_sgn > -0.05 * h_old],
                             dist=2e-4 * h_old)
    bm.verts.ensure_lookup_table()
    bm.verts.index_update()
    P = np.array([v.co[:] for v in bm.verts])
    low_ = P[:, 2] < zb_
    sx_ = P[:, 0] * t_sgn
    E_ = np.array([[e.verts[0].index, e.verts[1].index] for e in bm.edges], dtype=np.int64)
    seed_ = low_ & (P[:, 2] >= zf_)
    gap_cross = int((seed_[E_[:, 0]] & seed_[E_[:, 1]] & ((sx_[E_[:, 0]] - xg_) * (sx_[E_[:, 1]] - xg_) < 0)).sum())
    nbr = [[] for _ in range(len(P))]
    for a, b in E_:
        if low_[a] and low_[b]:
            d_ = float(np.linalg.norm(P[a] - P[b]))
            nbr[a].append((b, d_))
            nbr[b].append((a, d_))
    dist_ = np.full(len(P), np.inf)
    lab_v = np.full(len(P), -1, dtype=np.int64)
    heap = []
    for i in np.nonzero(seed_)[0]:
        dist_[i] = 0.0
        lab_v[i] = 1 if sx_[i] > xg_ else 0
        heap.append((0.0, int(i)))
    heapq.heapify(heap)
    while heap:
        d_, a = heapq.heappop(heap)
        if d_ > dist_[a]:
            continue
        for b, l_ in nbr[a]:
            l_ = l_ / t_lean if lab_v[a] == 0 else l_
            if d_ + l_ < dist_[b]:
                dist_[b] = d_ + l_
                lab_v[b] = lab_v[a]
                heapq.heappush(heap, (d_ + l_, b))
    lab_v[lab_v < 0] = 0
    # each face below the wrist takes its vertices' side (most of them); faces reaching above stay unparted
    for f in bm.faces:
        ix = [v.index for v in f.verts]
        f[lab_f] = int(sum(lab_v[ix]) * 2 > len(ix)) if all(low_[ix]) else -1
    part_e = [e for e in bm.edges if len(e.link_faces) == 2 and min(f[lab_f] for f in e.link_faces) >= 0
              and e.link_faces[0][lab_f] != e.link_faces[1][lab_f]]
    caps, cap_split = part_and_close(bm, lab_f, part_e)
    bm.verts.index_update()
    tv = np.array([bool(v.link_faces) and all(f[lab_f] in (1, 3) for f in v.link_faces) for v in bm.verts])
    if os.environ.get("TRAIL_DEBUG"):   # the parted mesh (positions in shares of his height) and each face's side
        np.savez(os.environ["TRAIL_DEBUG"], v=(np.array([v.co[:] for v in bm.verts]) - [0, 0, zmin_old]) / h_old,
                 f=np.array([[v.index for v in f.verts][:3] for f in bm.faces], dtype=np.int64),
                 lab=np.array([f[lab_f] for f in bm.faces], dtype=np.int64), trail=tv)
    bm.faces.layers.int.remove(lab_f)
    bm.to_mesh(gen.data)
    bm.free()
    gen.data.update()
    gv = world_verts(gen)
    trail = tv.copy()
    # (--trail-tip z,k) the trail's end: the figure stood its roots on the ground in a broad flat foot (the Rootwarden's:
    # twice the column's girth), and it showed as a plate whenever he swung them. Below z (a share of his height) the trail
    # is drawn in toward the middle of the column just above z, to k times that column's girth at the very end.
    TRAIL_TIP = arg("--trail-tip", "")
    tip_fit = None
    if TRAIL_TIP and trail.any():
        tz, tk = [float(x) for x in TRAIL_TIP.split(",")]
        zr_ = (gv[:, 2] - zmin_old) / h_old
        ref_ = trail & (zr_ >= tz) & (zr_ < tz + 0.04)
        low_ = np.nonzero(trail & (zr_ < tz))[0]
        if ref_.sum() >= 8 and len(low_):
            c_ = np.median(gv[ref_, :2], axis=0)
            r0_ = float(np.quantile(np.linalg.norm(gv[ref_, :2] - c_, axis=1), 0.85))
            drawn = 0
            for i in low_:
                d2 = gv[i, :2] - c_
                r = float(np.linalg.norm(d2))
                allow = r0_ * (tk + (1.0 - tk) * max(float(zr_[i]), 0.0) / tz)
                if r > allow:
                    gv[i, :2] = c_ + d2 * (allow / r)
                    drawn += 1
            inv_g = np.array(gen.matrix_world.inverted())
            gen.data.vertices.foreach_set("co", (gv @ inv_g[:3, :3].T + inv_g[:3, 3]).astype(np.float32).ravel())
            gen.data.update()
            tip_fit = {"z": tz, "k": tk, "girth": round(r0_ / h_old, 3), "points_drawn_in": drawn, "of": int(len(low_))}
    trail_c = np.zeros(len(gv))
    if trail.any():
        _, wid_t = np.unique(np.round(gv / (2e-4 * h_old)).astype(np.int64), axis=0, return_inverse=True)
        wid_t = wid_t.ravel()
        ev_t = np.array([e.vertices[:] for e in gen.data.edges], dtype=np.int64)
        near_t = [[] for _ in range(int(wid_t.max()) + 1)]
        for a, b in ev_t:
            wa, wb = int(wid_t[a]), int(wid_t[b])
            if wa != wb:
                d_ = float(np.linalg.norm(gv[a] - gv[b]))
                near_t[wa].append((wb, d_))
                near_t[wb].append((wa, d_))
        reach_t = t_band * h_old
        dist_t = np.full(len(near_t), np.inf)
        heap = [(0.0, int(w_)) for w_ in np.unique(wid_t[trail])]
        for _, w_ in heap:
            dist_t[w_] = 0.0
        heapq.heapify(heap)
        while heap:
            d_, a = heapq.heappop(heap)
            if d_ > dist_t[a] or d_ > reach_t:
                continue
            for b, l_ in near_t[a]:
                if d_ + l_ < dist_t[b]:
                    dist_t[b] = d_ + l_
                    heapq.heappush(heap, (d_ + l_, b))
        t_ = np.clip(1.0 - dist_t[wid_t] / reach_t, 0.0, 1.0)
        trail_c = t_ * t_ * (3.0 - 2.0 * t_)
        trail_c[trail] = 1.0
    _zt = (gv[trail, 2] - zmin_old) / h_old
    trail_fit = {"side": TRAIL_SIDE, "below": t_below, "gap": t_gap, "fuse": t_fuse, "lean": t_lean, "gap_crossings": gap_cross,
                 "edges_parted": len(part_e), "vertices": int(trail.sum()), "blended": int(((trail_c > 0) & ~trail).sum()),
                 "z": [round(float(_zt.min()), 3), round(float(_zt.max()), 3)] if len(_zt) else [],
                 "caps": caps[:12], "caps_made": len(caps), "cap_edges_halved": cap_split, "tip": tip_fit}

# ---- 1b. a cloak that hangs free behind him (--cloak; the Hollow Titan's mantle). Bone heat gives a hanging sheet to
#          whatever bones it hangs beside - his arms, his legs - and it is dragged out into webs when they move; and the
#          arm finder below takes its sides for arms. So the sheet is found first: below the cut height (a share of his
#          height) the mesh falls into parts that only join above it - the trunk with the legs, each arm, the cloak -
#          and a part that hangs behind his trunk's middle (by more than `behind`, a share of his height) and does not
#          stand on the ground is cloak. It is left out of the joints' and the arms' measuring; after the weighting it
#          is given whole to one bone (--cloak-bone), and the skin above it is blended into that over `band` of cloth
#          (measured along the mesh), so it hangs from his back and shoulders as one piece.
#          The vertex colour's green is 1 - hang (hang: 0 at the sheet's top .. 1 at its hem): the game swings it.
#   --cloak <cut>[,<behind>[,<band>]]      e.g. 0.59,0.05,0.06
CLOAK = arg("--cloak", "")
CLOAK_BONE = arg("--cloak-bone", "spine_03")
cloak = np.zeros(len(gen.data.vertices), dtype=bool)
cloak_c = np.zeros(len(gen.data.vertices))
cloak_fit = {}
if CLOAK:
    import heapq
    _cp = [float(x) for x in CLOAK.split(",")]
    c_cut, c_behind, c_band = _cp[0], (_cp[1] if len(_cp) > 1 else 0.05), (_cp[2] if len(_cp) > 2 else 0.06)
    zrel = (gv[:, 2] - zmin_old) / h_old
    yrel = (gv[:, 1] - trunk_y(gv - [0, 0, zmin_old], h_old)) / h_old
    _, wid = np.unique(np.round(gv / (2e-4 * h_old)).astype(np.int64), axis=0, return_inverse=True)
    wid = wid.ravel()
    link = np.arange(int(wid.max()) + 1)

    def _root(a):
        while link[a] != a:
            link[a] = link[link[a]]
            a = link[a]
        return a

    low = zrel < c_cut
    ev = np.array([e.vertices[:] for e in gen.data.edges], dtype=np.int64)
    for a, b in ev:
        if low[a] and low[b]:
            ra, rb = _root(wid[a]), _root(wid[b])
            if ra != rb:
                link[ra] = rb
    root = np.array([_root(w) for w in wid])
    parts_seen = []
    for r in np.unique(root[low]):
        m = low & (root == r)
        is_cloak = bool(yrel[m].mean() > c_behind and zrel[m].min() > 0.03)
        if m.sum() >= 40:
            parts_seen.append({"vertices": int(m.sum()), "behind": round(float(yrel[m].mean()), 3), "x": round(float(gv[m, 0].mean() / h_old), 3),
                               "z": [round(float(zrel[m].min()), 3), round(float(zrel[m].max()), 3)], "cloak": is_cloak})
        if is_cloak:
            cloak |= m
    # every copy of a cloak vertex along a paint seam is cloak too
    is_c = np.zeros(int(wid.max()) + 1, dtype=bool)
    is_c[wid[cloak]] = True
    cloak = is_c[wid]
    if cloak.any():
        # how far up the cloth above the sheet each vertex is, along the mesh: the blend into the sheet's bone
        near_ = [[] for _ in range(int(wid.max()) + 1)]
        for a, b in ev:
            wa, wb = int(wid[a]), int(wid[b])
            if wa != wb:
                d_ = float(np.linalg.norm(gv[a] - gv[b]))
                near_[wa].append((wb, d_))
                near_[wb].append((wa, d_))
        reach = c_band * h_old
        dist = np.full(len(near_), np.inf)
        heap = []
        for w_ in np.unique(wid[cloak]):
            dist[w_] = 0.0
            heap.append((0.0, int(w_)))
        heapq.heapify(heap)
        while heap:
            d_, a = heapq.heappop(heap)
            if d_ > dist[a] or d_ > reach:
                continue
            for b, l_ in near_[a]:
                if d_ + l_ < dist[b]:
                    dist[b] = d_ + l_
                    heapq.heappush(heap, (d_ + l_, b))
        t_ = np.clip(1.0 - dist[wid] / reach, 0.0, 1.0)
        cloak_c = t_ * t_ * (3.0 - 2.0 * t_)
        top, hem = float(zrel[cloak].max()), float(zrel[cloak].min())
        hang = np.where(cloak, np.clip((top - zrel) / max(top - hem, 1e-6), 0.0, 1.0), 0.0)
        _ha = gen.data.attributes.new("cloak_hang", "FLOAT", "POINT")
        _ha.data.foreach_set("value", hang.astype(np.float32))
        cloak_fit = {"vertices": int(cloak.sum()), "blended": int(((cloak_c > 0) & ~cloak).sum()), "top": round(top, 3), "hem": round(hem, 3),
                     "bone": CLOAK_BONE, "x": [round(float(gv[cloak, 0].min() / h_old), 3), round(float(gv[cloak, 0].max() / h_old), 3)]}
    cloak_fit["parts"] = parts_seen
gv_body = gv[~cloak & ~trail]


def trail_joints():
    """(--trail) the trail side's wrist at the top of its column, its elbow on the line from the shoulder at the rig's
    own proportion of upper arm to forearm, centred in the arm there"""
    if not trail.any():
        return
    side = TRAIL_SIDE
    zr = (gv[:, 2] - zmin_old) / h_old
    top_ = gv[trail & (zr > float(TRAIL.split(",")[1]) - 0.02)]
    if len(top_) < 8:
        return
    wrist = (top_.min(axis=0) + top_.max(axis=0)) / 2
    sh = np.array(fitted["upperarm" + side])
    lu = (real["lowerarm" + side] - real["upperarm" + side]).length
    lf = (real["hand" + side] - real["lowerarm" + side]).length
    axis = unit(wrist - sh)
    at = sh + (wrist - sh) * lu / (lu + lf)
    ring_ = gv_body[(np.abs((gv_body - at) @ axis) < 0.012 * h_old) & (np.linalg.norm(gv_body - at, axis=1) < 0.08 * h_old)]
    if len(ring_) >= 8:
        at = (ring_.min(axis=0) + ring_.max(axis=0)) / 2
    fitted["lowerarm" + side] = Vector(at.tolist())
    fitted["hand" + side] = Vector(wrist.tolist())
    trail_fit["elbow"] = [round(float(x), 2) for x in at]
    trail_fit["wrist"] = [round(float(x), 2) for x in wrist]

# ---- 2. the rig's copy with its limb joints moved in depth onto the generated limbs; weights by bone heat
fitted = {n: p.copy() for n, p in real.items()}
moved = {}
for base in DEPTH_FIT:
    for side in ("_l", "_r"):
        n = base + side
        p = real[n]
        near = gv_body[(gv_body[:, 0] - p.x) ** 2 + (gv_body[:, 2] - p.z) ** 2 < (0.035 * h_old) ** 2]
        if len(near) >= 12:
            fitted[n].y = float((near[:, 1].min() + near[:, 1].max()) / 2)
            moved[n] = round(fitted[n].y - p.y, 2)
inv = arm.matrix_world.inverted()
names = [b.name for b in arm.data.bones]
nv = len(gen.data.vertices)


def hand_W(side):
    """The body's weights (W as it stands when called) on a hand: its hand bone's and its finger bones', summed."""
    return W[:, [i for i, n_ in enumerate(names) if is_hand_bone(n_, side)]].sum(axis=1)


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
    # (finger bones - a rig that has them - take no share of the generated body: its hands give way to the rig's own,
    # which keep their finger weights; left in, the fingers' joints, still where the old hands were, would take bits
    # of the forearms)
    no_deform = [b for b in arm.data.bones if b.use_deform and b.name.split("_")[0] in FINGERS]
    for b in no_deform:
        b.use_deform = False
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    for b in no_deform:
        b.use_deform = True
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
        sl = gv_body[(np.abs(gv_body[:, 2] - z) < 0.006 * h_old) & (gv_body[:, 0] * sgn > 0.06 * h_old)]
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
trail_joints()
W, unweighted = weigh()
arm_fit = {}
if unweighted <= 0.02 * nv:
    for side in ("_l", "_r"):
        if side == TRAIL_SIDE:
            continue
        sh = np.array(fitted["upperarm" + side])
        lu = (real["lowerarm" + side] - real["upperarm" + side]).length
        lf = (real["hand" + side] - real["lowerarm" + side]).length
        own = sum(W[:, names.index(b + side)] for b in ("upperarm", "lowerarm", "hand"))
        limb = gv[(own > 0.5) & ~cloak]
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
# (--arm-tube) an arm's weights only round its own line: what lies beyond k times its girth (read on its free outer
# side, segment by segment) gives its share of that arm to the trunk's weights of the nearest skin that has none of it.
# The shoulder's top (the first fifth of the upper arm) is left as it was: the deltoid is the arm's.
arm_tube_fit = {}
if ARM_TUBE:
    from mathutils.kdtree import KDTree
    k_in = ARM_TUBE[0]
    k_soft = ARM_TUBE[1] if len(ARM_TUBE) > 1 else 0.3
    for side, sgn in (("_l", 1.0), ("_r", -1.0)):
        if side == TRAIL_SIDE:
            continue
        bones_ = [names.index(b + side) for b in ("upperarm", "lowerarm", "hand")]
        S_, E_, R_ = (np.array(fitted[b + side]) for b in ("upperarm", "lowerarm", "hand"))
        line_ = [S_, E_, R_, R_ + (R_ - E_) * 0.45]
        best_d = np.full(nv, np.inf)
        best_seg = np.zeros(nv, dtype=np.int64)
        best_t = np.zeros(nv)
        best_c = np.zeros((nv, 3))
        for s_ in range(3):
            a_, b_ = line_[s_], line_[s_ + 1]
            ab_ = b_ - a_
            t_ = np.clip(((gv - a_) @ ab_) / max(float(ab_ @ ab_), 1e-9), 0.0, 1.0)
            c_ = a_ + t_[:, None] * ab_
            d_ = np.linalg.norm(gv - c_, axis=1)
            closer = d_ < best_d
            best_d[closer], best_seg[closer], best_t[closer], best_c[closer] = d_[closer], s_, t_[closer], c_[closer]
        armw = W[:, bones_].sum(axis=1)
        outer = ((gv[:, 0] - best_c[:, 0]) * sgn) > 0.0
        radius = []
        for s_ in range(3):
            own_ = (best_seg == s_) & (armw > 0.6)
            if (own_ & outer).sum() > 20:   # (the 0.9 share: the median took the arm's own skin off it - the line
                radius.append(float(np.quantile(best_d[own_ & outer], 0.9)))   # does not run down the arm's middle)
            elif own_.sum() > 20:
                radius.append(float(np.quantile(best_d[own_], 0.5)))
            else:
                radius.append(0.05 * h_old)
        keep = np.clip((k_in + k_soft - best_d / np.array(radius)[best_seg]) / max(k_soft, 1e-6), 0.0, 1.0)
        keep[(best_seg == 0) & (best_t < 0.2)] = 1.0
        if os.environ.get("ARM_DEBUG"):   # (positions in shares of his height; the arm's line; each vertex's arm share)
            np.savez(os.environ["ARM_DEBUG"] + side + ".npz", v=(gv - [0, 0, zmin_old]) / h_old, line=(np.array(line_) - [0, 0, zmin_old]) / h_old,
                     armw=armw, d=best_d / h_old, seg=best_seg, t=best_t, radius=np.array(radius) / h_old, keep=keep)
        cut_ = np.nonzero((keep < 1.0) & (armw > 1e-4))[0]
        donors = np.nonzero(armw < 0.1)[0]
        if len(cut_) and len(donors):
            kd = KDTree(len(donors))
            for k_, i in enumerate(donors):
                kd.insert(Vector(gv[i].tolist()), k_)
            kd.balance()
            moved_share = 0.0
            for i in cut_:
                _, k_, _ = kd.find(Vector(gv[i].tolist()))
                dw = W[donors[k_]].copy()
                dw[bones_] = 0.0
                dw /= max(float(dw.sum()), 1e-9)
                removed = float(W[i, bones_].sum()) * (1.0 - keep[i])
                W[i, bones_] *= keep[i]
                W[i] += removed * dw
                moved_share = max(moved_share, removed)
            arm_tube_fit[side] = {"girth": [round(r / h_old, 4) for r in radius], "vertices": int(len(cut_)),
                                  "most": round(moved_share, 3)}
    W /= np.maximum(W.sum(axis=1, keepdims=True), 1e-9)
# (--arm-part) each parted arm keeps only its own bones and the rest of him none of them - from nothing at t0 to all
# at t1 of the way from the shoulder joint to the elbow (a trunk vertex's share goes to the weights of the nearest skin
# that has none of that arm)
if arm_part_line and "arm_side" in gen.data.attributes:
    from mathutils.kdtree import KDTree
    lab_v = np.zeros(nv, dtype=np.int32)
    gen.data.attributes["arm_side"].data.foreach_get("value", lab_v)
    for side, code in (("_l", 1), ("_r", 2)):
        if side not in arm_part_line:
            continue
        S, E = arm_part_line[side]
        se = E - S
        f_ = np.clip(((((gv - S) @ se) / float(se @ se)) - ap_t0) / max(ap_t1 - ap_t0, 1e-6), 0.0, 1.0)
        f_ = f_ * f_ * (3.0 - 2.0 * f_)
        g_ = np.clip(((gv[:, 2] - zmin_old) / h_old - ap_cut) / 0.03, 0.0, 1.0)   # (none below the cut: unparted there)
        f_ = f_ * g_ * g_ * (3.0 - 2.0 * g_)
        bones_ = [names.index(b + side) for b in ("upperarm", "lowerarm", "hand")]
        aw = W[:, bones_].sum(axis=1)
        on = lab_v == code
        pure = np.zeros_like(W)
        pure[:, bones_] = W[:, bones_] / np.maximum(aw, 1e-9)[:, None]
        # (a piece of the arm that bone heat gave mostly to something else - its caps' middles, a patch of hip under a
        #  resting hand - takes the arm's weights of the nearest of the arm's own skin)
        weak_ = np.nonzero(on & (aw < 0.5))[0]
        strong_ = np.nonzero(on & (aw >= 0.5))[0]
        if len(weak_) and len(strong_):
            kd = KDTree(len(strong_))
            for k_, i in enumerate(strong_):
                kd.insert(Vector(gv[i].tolist()), k_)
            kd.balance()
            for i in weak_:
                _, k_, _ = kd.find(Vector(gv[i].tolist()))
                pure[i] = pure[strong_[k_]]
        elif len(weak_):
            pure[weak_, bones_[0]] = 1.0
        W[on] = W[on] * (1.0 - f_[on, None]) + pure[on] * f_[on, None]
        off = np.nonzero((~on) & (aw > 1e-4) & (f_ > 0))[0]
        donors = np.nonzero((~on) & (aw < 0.02))[0]
        most = 0.0
        if len(off) and len(donors):
            kd = KDTree(len(donors))
            for k_, i in enumerate(donors):
                kd.insert(Vector(gv[i].tolist()), k_)
            kd.balance()
            for i in off:
                _, k_, _ = kd.find(Vector(gv[i].tolist()))
                dw = W[donors[k_]].copy()
                dw[bones_] = 0.0
                dw /= max(float(dw.sum()), 1e-9)
                removed = float(aw[i]) * float(f_[i])
                W[i, bones_] *= 1.0 - f_[i]
                W[i] += removed * dw
                most = max(most, removed)
        arm_part_fit[side]["weights"] = {"arm_vertices": int(on.sum()), "trunk_vertices_stripped": int(len(off)), "most_stripped": round(most, 3),
                                         "arm_trunk_share_left": round(float((1.0 - W[on][:, bones_].sum(axis=1)).max()) if on.any() else 0.0, 3)}
    W /= np.maximum(W.sum(axis=1, keepdims=True), 1e-9)
    gen.data.attributes.remove(gen.data.attributes["arm_side"])
# (--cloak) the hanging sheet is one bone's, and the cloth above it blends into that
if cloak.any():
    _one = np.zeros(W.shape[1])
    _one[names.index(CLOAK_BONE)] = 1.0
    W = W * (1.0 - cloak_c[:, None]) + _one[None, :] * cloak_c[:, None]
# (--trail) the trail is the hand's, and the forearm above it blends into that
if trail.any():
    _one = np.zeros(W.shape[1])
    _one[names.index("hand" + TRAIL_SIDE)] = 1.0
    W = W * (1.0 - trail_c[:, None]) + _one[None, :] * trail_c[:, None]
    # ... and nothing else below the wrist follows that arm: bone heat gave the hip and the kilt beside the wrist a share
    # of it (they stretched into a sheet up to the arm when it rose). Their arm weights go; a vertex left with none takes
    # the nearest such vertex's weights that has some.
    _arm = [names.index(b + TRAIL_SIDE) for b in ("upperarm", "lowerarm", "hand")]
    _zr = (gv[:, 2] - zmin_old) / h_old
    _off = (~trail) & (trail_c <= 0) & (_zr < t_below)
    _had = W[_off][:, _arm].sum(axis=1)
    W[np.ix_(np.nonzero(_off)[0], _arm)] = 0.0
    _bare = np.nonzero(_off & (W.sum(axis=1) < 1e-6))[0]
    _done = np.nonzero(_off & (W.sum(axis=1) >= 1e-6))[0]
    for j in _bare:
        W[j] = W[_done[np.argmin(((gv[_done] - gv[j]) ** 2).sum(axis=1))]]
    W /= np.maximum(W.sum(axis=1, keepdims=True), 1e-9)
    trail_fit["arm_weight_stripped"] = {"vertices": int((_had > 0.01).sum()), "most": round(float(_had.max()) if len(_had) else 0.0, 3), "left_bare": int(len(_bare))}
# ---- 2b. (--pieces) a harness of rigid pieces, not a skin (the Hollow Titan; pieces.py has the why and the spec):
#          every face is dealt to a piece, the mesh is parted along the pieces' borders, and each piece is given whole
#          to its one bone - so step 3 carries it to the rest pose in one rigid move, and the game hangs it on that bone.
PIECES = arg("--pieces", "")
piece_specs, piece_fit, piece_turn, piece_objs = [], {}, {}, {}
vlab = None
if PIECES:
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import pieces as pieces_cut
    import plates as plates_cut
    piece_specs = pieces_cut.parse(PIECES)
    only(gen)
    PIECE_ARMS = arg("--pieces-arms", "")
    mid_y_ = trunk_y(gv - [0, 0, zmin_old], h_old)
    c_cut_ = float(CLOAK.split(",")[0]) if CLOAK else 0.0
    faces_ = np.array([p.vertices[:] for p in gen.data.polygons], dtype=np.int64)
    _, key_ = np.unique(np.round(gv / (1e-4 * h_old)).astype(np.int64), axis=0, return_inverse=True)
    frame_ = pieces_cut.Frame(fitted, TOWARD, mid_y_, h_old, zmin_old, PIECE_ARMS, c_cut_)
    comp_, _ = frame_.components(gv, faces_, key_.ravel(), cloak)
    # The elbows and the wrists again, from what the pieces' own rule calls an arm (the first finding went by the bone
    # heat, which gives the arm a strip of the flank beside it and so set the elbow too far in: a rigid plate carried
    # about a joint that is not in its limb is turned the wrong way)
    for side, sgn in (("_l", 1.0), ("_r", -1.0)):
        inside_, _ = frame_.field(("arm", sgn), gv, comp_, cloak)
        limb = gv[(inside_ > 0) & ~cloak]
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
        arm_fit[side] = {"reach": round(reach, 2), "elbow": [round(float(x), 2) for x in fitted["lowerarm" + side]],
                         "wrist": [round(float(x), 2) for x in fitted["hand" + side]], "from": "the pieces' arm",
                         "upper_arm_fitted_and_real": [round((fitted["lowerarm" + side] - fitted["upperarm" + side]).length, 2), round(lu, 2)],
                         "forearm_fitted_and_real": [round((fitted["hand" + side] - fitted["lowerarm" + side]).length, 2), round(lf, 2)]}
    # The toes' joint goes with the ankle's in depth: the ankle was moved onto the generated leg and the toes' joint
    # was not, which tips the foot's line - a skin hides that, a rigid shoe is turned toe-up by it and parts from the shin.
    for side in ("_l", "_r"):
        if "foot" + side in moved:
            fitted["ball" + side].y = real["ball" + side].y + (fitted["foot" + side].y - real["foot" + side].y)
    frame_ = pieces_cut.Frame(fitted, TOWARD, mid_y_, h_old, zmin_old, PIECE_ARMS, c_cut_)
    if os.environ.get("PIECES_DEBUG"):   # (a spec can be tried on this without Blender)
        sk_ = plates_cut.Skin(gen, arm, h_old, zmin_old)
        pieces_cut.dump(os.environ["PIECES_DEBUG"], gv, faces_, key_.ravel(), sk_.fn, sk_.face_colour(),
                        {n: np.array(p, dtype=np.float64) for n, p in fitted.items()}, cloak, mid_y_, h_old, zmin_old)
    # the hull is cut along the pieces' borders (new vertices: every per-vertex array grows with them), then parted
    flab0, src_, born_, cloak, piece_fit = pieces_cut.cut(gen, piece_specs, frame_, cloak)
    cloak_c = pieces_cut.grow(cloak_c, born_)[src_]
    gv = world_verts(gen).astype(np.float64)
    orig_v, vlab, _ = pieces_cut.split(gen, flab0)
    gv, cloak, cloak_c = gv[orig_v], cloak[orig_v], cloak_c[orig_v]
    nv = len(gv)
    W = np.zeros((nv, len(names)))
    for pi_, p_ in enumerate(piece_specs):
        W[vlab == pi_, names.index(p_["bone"])] = 1.0
    W[W.sum(axis=1) < 0.5, names.index("pelvis")] = 1.0
    # (one normal per place, measured now: turned with each piece later, a border between two pieces is no line in the
    #  light while they sit together)
    gen_normals = pieces_cut.place_normals(plates_cut.Skin(gen, arm, h_old, zmin_old))
    piece_fit["vertices_after_split"] = int(nv)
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
# (--pieces) a piece that rides a follower between two bones (the game turns it `share` of the way from the parent's
# turn to the child's, about the child's joint) is carried here by that same turn; every piece's turn is kept for its normals
for pi_, p_ in enumerate(piece_specs):
    r = np.array(turn[p_["bone"]])
    if p_["joint"]:
        parent_, child_, share_ = p_["joint"]
        r = np.array(turn[parent_].to_quaternion().slerp(turn[child_].to_quaternion(), share_).to_matrix())
        m_ = vlab == pi_
        out[m_] = (gv[m_] - np.array(fitted[child_])) @ r.T + np.array(real[child_])
    piece_turn[pi_] = r
# ---- 3b. the hands. A generated hand hangs open and straight down; the rig's hand bone points elsewhere and the clips
#          turn it as if it were the old body's, so an untouched hand comes out bent at the wrist. The free hand is
#          turned at the wrist to point as the old one did. The weapon hand is closed round the haft: its fingers are
#          bent round a cylinder the haft's size (there are no finger bones to do it), then the hand is set so that
#          cylinder lies on the haft's own line in the rest pose.
hand_fit = {}
for side in (("_l", "_r") if HANDS == "bend" else tuple(OWN_HANDS)):
    if side not in old_hand:
        continue
    hw = hand_W(side)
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
arm, old, slabs = load_rig(tuple(SLABS) + tuple(HOLD_OUT))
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
    if name in HOLD_OUT:
        pv = world_verts(obj)
        c = pv.mean(axis=0)
        thin = np.linalg.eigh(np.cov((pv - c).T))[1][:, 0]
        hand = min(("hand_l", "hand_r"), key=lambda b_: float(np.linalg.norm(np.array(real[b_]) - c)))
        if thin @ (c - np.array(real[hand])) < 0:
            thin = -thin
        pv = pv + thin * HOLD_OUT[name] * h_old
        inv_m = np.array(obj.matrix_world.inverted())
        obj.data.vertices.foreach_set("co", (pv @ inv_m[:3, :3].T + inv_m[:3, 3]).astype(np.float32).ravel())
        obj.data.update()
        worn[name] = {"held_out": round(HOLD_OUT[name] * h_old, 2), "from": hand, "along": [round(float(x), 2) for x in thin]}
        continue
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
    if HEAD_RATIO < 1.0:
        # (the face's front is held: thinned evenly, the beard's paint stretched over merged faces into a pale wedge.
        #  The horns, the crest and the back of the head give the faces instead - the bust's front half from its brow
        #  down, within a third of its height of the middle)
        _n0 = len(head_obj.data.polygons)
        _hv = world_verts(head_obj)
        _top, _low = _hv[:, 2].max(), _hv[:, 2].min()
        _ht = _top - _low
        _front = _hv[:, 1] < float(np.median(_hv[:, 1]))
        _face = _front & ((_top - _hv[:, 2]) / _ht > 0.30) & (np.abs(_hv[:, 0] - float(np.median(_hv[:, 0]))) < _ht / 3.0)
        _vg = head_obj.vertex_groups.new(name="hold")
        _vg.add([int(i) for i in np.nonzero(_face)[0]], 1.0, "REPLACE")
        _md = head_obj.modifiers.new("thin", "DECIMATE")
        _md.ratio = HEAD_RATIO
        _md.use_collapse_triangulate = True
        _md.vertex_group = "hold"
        # inverted: the collapse adds cost to an edge by (2 - its two weights), so weight 1 is the part that GIVES
        # faces; held vertices must be the zeros (not inverted, the face went and the horns stayed)
        _md.invert_vertex_group = True
        _md.vertex_group_factor = 10.0
        bpy.ops.object.modifier_apply(modifier=_md.name)
        if head_obj.vertex_groups.get("hold") is not None:
            head_obj.vertex_groups.remove(head_obj.vertex_groups["hold"])
        print("HEAD_RATIO", HEAD_RATIO, "faces", _n0, "->", len(head_obj.data.polygons), "held", int(_face.sum()), "vertices of the face")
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
    if HEAD_TALL > 0.0:
        hs = HEAD_TALL * h_old / max(top - neck_z, 1e-6)
    if horned:
        for _ in range(0 if HEAD_TALL > 0.0 else 4):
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
    # (BUST_COLUMN_LOW: below that level a second, narrower column - a head under a broad crown)
    low_col = None
    if BUST_COLUMN_LOW and SHOULDER_AT > 0.0:
        low_col = (top - BUST_COLUMN_LOW[0] * (top - low), BUST_COLUMN_LOW[1] * (top - low),
                   BUST_COLUMN_LOW[2] * (top - low), BUST_COLUMN_LOW[3] * (top - low))

    def _outside(p):
        if low_col is not None and p.z < low_col[0] - 1e-5 * (top - low):
            return ((p.x - nk_x) / low_col[1]) ** 4 + ((p.y - low_col[2]) / low_col[3]) ** 4 > 1.0
        return ((p.x - nk_x) / nk_r) ** 4 + ((p.y - nk_y) / nk_ry) ** 4 > 1.0   # (a rounded box: an ellipse cuts the back corners of a skull)

    # (the level cuts are made through the faces, so the rims are level lines and not saw teeth)
    for zc in sorted({cut_z, shoulder_z} | ({low_col[0]} if low_col is not None else set())):
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-6,
                               plane_co=mw_h.inverted() @ Vector((0.0, 0.0, zc)), plane_no=mw_h.inverted().to_3x3() @ Vector((0.0, 0.0, 1.0)))
    eps_z = 1e-5 * (top - low)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if (mw_h @ v.co).z < cut_z - eps_z
                               or ((mw_h @ v.co).z < shoulder_z - eps_z and _outside(mw_h @ v.co))], context="VERTS")
    bm.to_mesh(head_obj.data)
    bm.free()
    bv = world_verts(head_obj)
    w_head = np.clip((bv[:, 2] - cut_z) / max(neck_z - cut_z, 1e-6), 0, 1)
    bv = (bv - anchor) * hs + place
    # (HEAD_FORWARD: the bust is set by the crown's middle, and a body that holds its own face further forward then
    #  shows its beard THROUGH the new face. Measured from the chin down to the bust's rim, in level slabs of the middle
    #  third of the head's breadth: how far the body's front stands before the bust's. "auto" moves the bust that far.)
    fwd = 0.0
    z_chin_p, z_rim_p = float(place[2]) - hs * (float(anchor[2]) - neck_z), float(bv[:, 2].min())
    hw_p = 0.3 * float(bv[:, 0].max() - bv[:, 0].min())
    gaps = []
    for k in range(6):
        za, zb = z_rim_p + (z_chin_p - z_rim_p) * k / 6, z_rim_p + (z_chin_p - z_rim_p) * (k + 1) / 6
        hb_ = bv[(bv[:, 2] >= za) & (bv[:, 2] < zb) & (np.abs(bv[:, 0] - place[0]) < hw_p)]
        bb_ = out[(out[:, 2] >= za) & (out[:, 2] < zb) & (np.abs(out[:, 0] - place[0]) < hw_p)]
        if len(hb_) > 5 and len(bb_) > 5:
            gaps.append(float(np.quantile(hb_[:, 1], 0.02) - np.quantile(bb_[:, 1], 0.02)))
    front_gap = float(np.quantile(gaps, 0.75)) if gaps else 0.0
    if HEAD_FORWARD == "auto":
        fwd = max(0.0, front_gap + 0.006 * h_old)
    elif HEAD_FORWARD:
        fwd = float(HEAD_FORWARD) * h_old
    if fwd != 0.0:
        bv[:, 1] -= fwd
        place = place - np.array([0.0, fwd, 0.0])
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
    if himg is not None and HEAD_ALBEDO and os.path.exists(HEAD_ALBEDO):
        himg = bpy.data.images.load(os.path.abspath(HEAD_ALBEDO))
        for s_ in head_obj.material_slots:
            if s_.material and s_.material.node_tree:
                for n in s_.material.node_tree.nodes:
                    if n.type == "TEX_IMAGE" and n.image:
                        n.image = himg
    if himg is not None:
        os.makedirs(OUT, exist_ok=True)
        head_albedo = os.path.join(OUT, NAME + "_head_albedo.png")
        if max(himg.size) != HEAD_TEX:
            himg.scale(HEAD_TEX, HEAD_TEX)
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
        if bimg is not None and gen.data.uv_layers and head_obj.data.uv_layers and HEAD_PAINT != "keep":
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
    # (--keep-behind: what stands BEHIND the bust's column is not the old head's. The Frostbound's serac rises behind
    #  his crown as high as the crown's band, and its first spike went with the old skull: from the front one looked
    #  into the hollow of the plate cut there.)
    behind = np.zeros(len(out), dtype=bool)
    y_keep = 0.0
    if KEEP_BEHIND != "" and SHOULDER_AT > 0.0:
        y_keep = float(place[1]) + (nk_y + nk_ry - float(anchor[1])) * hs + float(KEEP_BEHIND) * h_old
        behind = out[:, 1] > y_keep
    # (--spare-plates: the body's own plates that stand beside the head are not the old head's. The Ogre King's shoulder
    #  wheels reach up beside his crown and the generator joined their inner arcs to it: grown from the skull, those
    #  arcs went with the old head and the wheels were open rings.)
    spared = np.zeros(len(out), dtype=bool)
    if SPARE_PLATES and PLATES:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import plates as plates_cut
        qv_ = np.stack([out[:, 0] / h_old, out[:, 1] / h_old, (out[:, 2] - zmin_old) / h_old], axis=1)
        for rule_ in plates_cut.parse(PLATES):
            if rule_["name"] in SPARE_PLATES and "box" in rule_:
                for one_ in rule_["box"].split("/"):
                    x0_, x1_, y0_, y1_, z0_, z1_ = [float(v_) for v_ in one_.split(",")]
                    spared |= ((qv_[:, 0] > x0_) & (qv_[:, 0] < x1_) & (qv_[:, 1] > y0_) & (qv_[:, 1] < y1_)
                               & (qv_[:, 2] > z0_) & (qv_[:, 2] < z1_))
    region = np.nonzero((out[:, 2] > chin_z) & (np.abs(out[:, 0] - place[0]) < half) & ~behind & ~spared)[0]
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
        if BODY_NECK != "keep":
            out[i, :2] = axis_xy + (out[i, :2] - axis_xy) * (1.0 - 0.32 * belong[i] * k * k * (3.0 - 2.0 * k))
    grow_from = chin_z + 0.15 * (cut_from - chin_z)
    ev = ev[(wz[ev[:, 0]] > grow_from) & (wz[ev[:, 1]] > grow_from)]
    if behind.any() or spared.any():
        wb = np.zeros(weld.max() + 1, dtype=bool)
        wb[weld[behind | spared]] = True
        ev = ev[~wb[ev[:, 0]] & ~wb[ev[:, 1]]]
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
    for i in ([] if BODY_NECK == "keep" else np.nonzero((out[:, 2] > foot) & (np.abs(out[:, 0] - axis_xy[0]) < 1.7 * half) & ((whn > 0.3) | (belong > 0.0) | head_near))[0]):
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
    # (BODY_NECK "keep": the body under the new head keeps the weights bone heat gave it, and the bust below its chin
    #  takes those same weights from the body's skin - see the rims below. With the chest's weights forced on the body
    #  and the head's on the bust, his beard tore open under the jaw when he threw his head back to slam.)
    if BODY_NECK != "keep":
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
    if BODY_NECK == "keep":
        # (with the neck kept, what the bust's own column covers is cut as well - the body's nose and moustache, the
        #  top of its beard, its throat: left in, their sawn edge stood up beside the new temples. From a band above the
        #  bust's rim up, as wide as the column, and not its rear quarter: the nape and a handle behind it stay.)
        col_x = float(place[0]) + (nk_x - float(anchor[0])) * hs
        col_hx, col_hy = nk_r * hs, nk_ry * hs
        y_back = float(place[1]) + (nk_y + nk_ry - float(anchor[1])) * hs
        hx_v = np.full(len(out), col_hx)
        yb_v = np.full(len(out), y_back - 2.0 * COVER_BACK * col_hy)
        if low_col is not None:   # (under the crown the bust is its narrower column: only that much of the body is under it)
            under_low = out[:, 2] < float(place[2]) - hs * (float(anchor[2]) - low_col[0])
            hx_v[under_low] = low_col[1] * hs
            yb_v[under_low] = float(place[1]) + (low_col[2] + low_col[3] - float(anchor[1])) * hs - 2.0 * COVER_BACK * low_col[3] * hs
        z_cover = z_rim_p + (float(COVER_FROM) if COVER_FROM != "" else 1.2 * max(RIM_TUCK, 0.01)) * h_old
        covered = ((np.abs(out[:, 0] - col_x) < 0.9 * hx_v) & (out[:, 1] < yb_v) & (out[:, 2] > z_cover))
        head_cut = (skull | covered) & ~spared
        cover_fit = {"vertices": int(covered.sum()), "x": [round(col_x - 0.9 * col_hx, 2), round(col_x + 0.9 * col_hx, 2)],
                     "y_before": round(y_back - 2.0 * COVER_BACK * col_hy, 2), "z_from": round(z_cover, 2)}
    for grp in list(head_obj.vertex_groups):
        head_obj.vertex_groups.remove(grp)
    for bi, bname in enumerate(names):
        if carry[bi] > 0:
            head_obj.vertex_groups.new(name=bname).add(list(range(len(head_obj.data.vertices))), float(carry[bi]), "REPLACE")
    gen.data.vertices.foreach_set("co", out.astype(np.float32).ravel())
    gen.data.update()
    # the bust's cut rims laid onto the body (RIM_TUCK): every bust vertex within the band's width of a cut rim goes
    # toward the nearest point of the body's skin (what is left of it: not the skull that is cut away), wholly at the
    # rim and less further in, and takes the body's weights there in the same measure - the rim rides the chest, the
    # face rides the head, and the bust stretches between them as a beard does.
    # (a generated mesh is split along every paint seam: an edge is a rim only when one face has it after welding by place)
    rim_moved, low_bound = 0, 0
    if RIM_TUCK > 0.0 or BODY_NECK == "keep":
        from collections import Counter
        from mathutils import kdtree as _kd
        R = max(RIM_TUCK, 1e-6) * h_old
        rk = None
        if RIM_TUCK > 0.0:
            _, hweld = np.unique(np.round(bv / (2e-4 * h_old)).astype(np.int64), axis=0, return_inverse=True)
            hweld = hweld.ravel()
            cnt = Counter()
            for p_ in head_obj.data.polygons:
                for a_, b_ in p_.edge_keys:
                    wa_, wb_ = int(hweld[a_]), int(hweld[b_])
                    if wa_ != wb_:
                        cnt[(min(wa_, wb_), max(wa_, wb_))] += 1
            rim_w = {w_ for pair, c_ in cnt.items() if c_ == 1 for w_ in pair}
            z_sh = float(place[2]) - hs * (float(anchor[2]) - shoulder_z)
            rim_i = [i for i in range(len(bv)) if int(hweld[i]) in rim_w and bv[i, 2] <= z_sh + 0.002 * h_old]
            if rim_i:
                rk = _kd.KDTree(len(rim_i))
                for j, i in enumerate(rim_i):
                    rk.insert(Vector(bv[i].tolist()), j)
                rk.balance()
        gen.data.calc_loop_triangles()
        all_t = [tuple(t_.vertices) for t_ in gen.data.loop_triangles]
        keep_t = [t_ for t_ in all_t if not all(head_cut[v_] for v_ in t_)]
        b_pts = [Vector(q) for q in out.tolist()]
        b_tree = _BVH.FromPolygons(b_pts, keep_t)     # what is left of the body: where a rim is laid
        w_tree = _BVH.FromPolygons(b_pts, all_t)      # all of it, its own head too: whose weights the bust takes
        hgroups = {g.name: g for g in head_obj.vertex_groups}
        # ("keep": from the chin down the bust passes, within a third of the way to its rim, from the head's one stiff
        #  carriage to the weights of the body's skin beside it - its beard then moves as the body's beard under it does)
        low_span = 0.35 * max(z_chin_p - z_rim_p, 1e-6)
        for i in range(len(bv)):
            p = Vector(bv[i].tolist())
            t_rim = 0.0
            if rk is not None:
                _, _, d = rk.find(p)
                if d < R:
                    t_rim = 1.0 - d / R
                    t_rim = t_rim * t_rim * (3.0 - 2.0 * t_rim)
            t_low = 0.0
            if BODY_NECK == "keep":
                t_low = min(1.0, max(0.0, (z_chin_p - bv[i, 2]) / low_span))
                t_low = t_low * t_low * (3.0 - 2.0 * t_low)
            tw = max(t_rim, t_low)
            if tw <= 0.0:
                continue
            _, _, fi_w, _ = w_tree.find_nearest(p)
            if t_rim > 0.0:
                loc, nor, _, _ = b_tree.find_nearest(p, RIM_REACH * R)
                if loc is not None:
                    bv[i] = np.array(p.lerp(loc - nor * (0.003 * h_old), t_rim))
                    rim_moved += 1
            if fi_w is None:
                continue
            wn = carry * (1.0 - tw) + W[list(all_t[fi_w])].mean(axis=0) * tw
            wn = wn / max(float(wn.sum()), 1e-9)
            for bi, bname in enumerate(names):
                if wn[bi] > 1e-4:
                    if bname not in hgroups:
                        hgroups[bname] = head_obj.vertex_groups.new(name=bname)
                    hgroups[bname].add([i], float(wn[bi]), "REPLACE")
                elif bname in hgroups:
                    hgroups[bname].remove([i])
            low_bound += 1
        head_obj.data.vertices.foreach_set("co", bv.astype(np.float32).ravel())
        head_obj.data.update()
    # where the head's paint may burn (red 0 in its vertex colour, as the body's stone is marked): the front of the face
    # between chin and crown band - his eyes - and the crown's points. A shader that lights whatever is bright and blue
    # in the paint otherwise lights the pale crown of the skull and the nape as well.
    hb_ = hs * (top - low)
    face_ = bv[(bv[:, 2] > z_chin_p) & (bv[:, 2] < float(place[2]) - 0.20 * hb_) & (np.abs(bv[:, 0] - float(place[0])) < 0.10 * hb_)]
    y_face = float(face_[:, 1].min()) if len(face_) else float(bv[:, 1].min())
    # (and not the temples: a pale fleck of paint at the hairline beside an eye lit up with it)
    may_burn = (((bv[:, 2] > z_chin_p) & (bv[:, 2] < float(place[2]) - 0.20 * hb_) & (bv[:, 1] < y_face + 0.10 * hb_)
                 & (np.abs(bv[:, 0] - float(place[0])) < BURN_HALF * hb_))
                | (bv[:, 2] > float(place[2]) - 0.14 * hb_))
    hcol = head_obj.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    hvals = np.ones((len(head_obj.data.loops), 4), dtype=np.float32)
    hlv = np.empty(len(head_obj.data.loops), dtype=np.int32)
    head_obj.data.loops.foreach_get("vertex_index", hlv)
    hvals[may_burn[hlv], 0] = 0.0
    hcol.data.foreach_set("color_srgb", hvals.ravel())
    head_obj.data.color_attributes.active_color = hcol
    head_obj.data.color_attributes.render_color_index = head_obj.data.color_attributes.find("Col")
    head_obj.data.calc_loop_triangles()
    head_fit = {"may_burn": int(may_burn.sum()), "rim_tucked": rim_moved, "bound_to_body": low_bound, "body_neck": BODY_NECK, "front_gap": round(front_gap, 3), "moved_forward": round(fwd, 3),"scale": round(hs, 3), "bust_head_width": round(head_w, 3), "old_head_width": round(o_w, 2), "neck_at": round(neck_k / 64, 2),
                "triangles": len(head_obj.data.loop_triangles), "albedo": head_albedo, "body_vertices_tucked": tucked, "skull_cut": int(skull.sum()), "funnelled": funnelled, "chin_z": round(float(chin_z), 2), "foot_z": round(float(foot), 2), "cut_from": round(float(cut_from), 2), "place": [round(float(x), 2) for x in place], "axis_xy": [round(float(x), 2) for x in axis_xy], "stub_xy": [round(float(x), 2) for x in stub_xy], "r_neck": round(r_neck, 2), "half": round(half, 2), "column": int(len(column)), "head_box": [[round(float(x), 2) for x in bv.min(axis=0)], [round(float(x), 2) for x in bv.max(axis=0)]], "set_by_horns": bool(horned), "covered": (cover_fit if BODY_NECK == "keep" else None), "carried_by": {names[bi]: round(float(carry[bi]), 2) for bi in np.nonzero(carry)[0]}}

# the hands: the rig's own, cut from the old body, made as thick as the new wrists, and painted with the new body's
# forearm skin (each face takes the paint of the forearm at the same turn round the arm, as far up from the wrist as
# the face is down from it), then joined into the body. The generated hands are cut away.
if "head_cut" not in globals():
    head_cut = None
under_hands = {}
if HANDS == "rig" and gen.data.uv_layers:
    guv, lv, gtris = tree_uv, tree_lv, tree_tris
    only(old)
    bpy.ops.object.duplicate()
    hands = bpy.context.view_layer.objects.active
    hw_old = {s: hand_group_weights(old, s) for s in ("_l", "_r")}
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(hands.data)
    skin_loop = band == 1 if BANDS and os.path.exists(BANDS) else np.ones(len(old.data.loops), dtype=bool)
    drop = [face for face in bm.faces if not any(all(hw_old[s][v.index] > 0.2 for v in face.verts) for s in ("_l", "_r")
                                                 if s != TRAIL_SIDE and s not in OWN_HANDS)
            or sum(skin_loop[l.index] for l in face.loops) * 2 < len(face.loops)]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    # (HAND_SCRAPS: the cut keeps every face whose corners all lean to the hand, and a rig whose wrist weights are
    #  patchy - the Worldbreaker's, under his manacles - leaves flakes of the old wrist beside the hand: a few faces
    #  each, loose, thrown about by the hand's growth and the cuff's tuck. Pieces (welded by position) smaller than
    #  this share of the hands' faces go.)
    if HAND_SCRAPS > 0:
        hkey = {v: (round(v.co.x, 4), round(v.co.y, 4), round(v.co.z, 4)) for v in bm.verts}
        hroot = {k_: k_ for k_ in hkey.values()}

        def hfind(k_):
            while hroot[k_] != k_:
                hroot[k_] = hroot[hroot[k_]]
                k_ = hroot[k_]
            return k_
        for face in bm.faces:
            r0 = hfind(hkey[face.verts[0]])
            for v in face.verts[1:]:
                hroot[hfind(hkey[v])] = r0
        hgroups = {}
        for face in bm.faces:
            hgroups.setdefault(hfind(hkey[face.verts[0]]), []).append(face)
        hgone = [g_ for g_ in hgroups.values() if len(g_) < HAND_SCRAPS * len(bm.faces)]
        hand_fit["scraps_removed"] = sorted(len(g_) for g_ in hgone)
        hand_fit["pieces_kept"] = sorted(len(g_) for g_ in hgroups.values() if len(g_) >= HAND_SCRAPS * len(bm.faces))
        if hgone:
            bmesh.ops.delete(bm, geom=[f_ for g_ in hgone for f_ in g_], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(hands.data)
    bm.free()
    hv = world_verts(hands)
    hw_vert = np.maximum(hand_group_weights(hands, "_l"), hand_group_weights(hands, "_r"))
    side_of = np.where(hv[:, 0] > 0, 0, 1)                 # 0: _l (x > 0), 1: _r
    fit = {}
    for si, side in enumerate(("_l", "_r")):
        w, e = np.array(real["hand" + side]), np.array(real["lowerarm" + side])
        a = unit(w - e)

        def girth(verts, pick, w_, a_):
            d = verts[pick] - w_
            ring = np.abs(d @ a_) < 0.02 * h_old
            return float(np.median(np.linalg.norm(d[ring] - np.outer(d[ring] @ a_, a_), axis=1))) if ring.sum() >= 6 else None
        # (a hand under a plate: its own wrist is in the plate's ice, so it is made as thick as the other hand)
        gs = ("_r" if side == "_l" else "_l") if side in HAND_PLATE else side
        wg, eg = np.array(real["hand" + gs]), np.array(real["lowerarm" + gs])
        ag = unit(wg - eg)
        arm_new = (hand_W(gs) + W[:, names.index("lowerarm" + gs)]) > 0.5
        arm_old = (hw_old[gs] + group_weights(old, "lowerarm" + gs)) > 0.5
        gn, go = girth(out, arm_new, wg, ag), girth(ov, arm_old, wg, ag)
        k = float(np.clip(gn / go, 1.0, HAND_SCALE_MAX)) if gn and go else 1.0
        mine = side_of == si
        pivot = w
        if HAND_PIVOT == "centre" and (mine & (hw_vert >= 0.6)).any():   # a hand on a shield's grip grows about its palm
            pivot = hv[mine & (hw_vert >= 0.6)].mean(axis=0)
        if side == GRIP_SIDE and grip_line is not None:      # the fist grows about the haft, so the haft stays in it
            c, sdir = grip_line
            mid = hv[mine].mean(axis=0)
            pivot = c + ((mid - c) @ sdir) * sdir
        hv[mine] = pivot + k * (hv[mine] - pivot)
        # the cuff (the hand's wrist end, where it is still half forearm) goes under the new forearm's skin
        for i in (np.nonzero(mine & (hw_vert < 0.6))[0] if side not in HAND_PLATE else ()):
            d = hv[i] - w
            ax = w + min(float(d @ a), 0.0) * a
            r = float(np.linalg.norm(hv[i] - ax))
            rn = skin_at(new_tree, ax, (hv[i] - ax) / max(r, 1e-6), r + 0.06 * h_old)
            if rn is not None and r > 0.88 * rn:
                hv[i] = ax + (hv[i] - ax) * (0.88 * rn / r)
        fit[side] = (w, a, float(np.linalg.norm(w - e)))
        if side in OWN_HANDS:
            hand_fit[side] = dict(hand_fit.get(side, {}), hands="generated (--own-hands)")
            continue
        hand_fit[side] = {"hands": "rig", "scale": round(k, 2), "wrist_girth_new": round(gn or 0, 2), "wrist_girth_old": round(go or 0, 2)}
        if side in HAND_PLATE:
            hand_fit[side]["under_plate"] = HAND_PLATE[side]
        if side == TRAIL_SIDE:
            hand_fit[side] = {"hands": "none: the arm ends in its trail (--trail)"}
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
    # the generated hands off, the rig's on (a hand that is a plate stays: --hand-plate)
    cut = np.zeros(nv, dtype=bool)
    for side in ("_l", "_r"):
        if side in HAND_PLATE or side == TRAIL_SIDE or side in OWN_HANDS:
            continue
        cut |= hand_W(side) > 0.5
    hand_cut = cut.copy()
    if head_cut is not None:
        cut |= head_cut
    if BODY_DROP:
        q_ = np.stack([out[:, 0] / h_old, out[:, 1] / h_old, (out[:, 2] - zmin_old) / h_old], axis=1)
        dropped = np.zeros(nv, dtype=bool)
        for b_ in BODY_DROP:
            dropped |= ((q_[:, 0] > b_[0]) & (q_[:, 0] < b_[1]) & (q_[:, 1] > b_[2]) & (q_[:, 1] < b_[3])
                        & (q_[:, 2] > b_[4]) & (q_[:, 2] < b_[5]))
        cut |= dropped
        print("BODY_DROP", int(dropped.sum()), "vertices")
    # the forearm's cut end is drawn in toward the wrist's line, so its ragged rim sits inside the hand and not over it
    tuck = np.array(out)
    for side in ("_l", "_r"):
        if side in HAND_PLATE or side == TRAIL_SIDE or side in OWN_HANDS:
            continue
        w_, a_, _ = fit[side]
        hw_new = hand_W(side)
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
    # scraps: with the neck kept, the head's cut can leave a flake of the old head (a lock of its hair, an ear) hanging
    # in the air beside the new one. A piece that hangs together by itself (seams welded by position: a generated mesh
    # is split at every paint seam), is small, and lies wholly at the head's height within its column, goes too.
    scraps, walls = [], []
    if head_cut is not None and BODY_NECK == "keep":
        root = {}

        def find(k_):
            while root[k_] != k_:
                root[k_] = root[root[k_]]
                k_ = root[k_]
            return k_
        key = {v: (round(v.co.x, 3), round(v.co.y, 3), round(v.co.z, 3)) for v in bm.verts}
        for k_ in key.values():
            root.setdefault(k_, k_)
        for face in bm.faces:
            r0 = find(key[face.verts[0]])
            for v in face.verts[1:]:
                root[find(key[v])] = r0
        groups = {}
        for face in bm.faces:
            groups.setdefault(find(key[face.verts[0]]), []).append(face)
        n_all = len(bm.faces)
        gone = []
        for g_ in groups.values():
            if len(g_) >= 0.01 * n_all:
                continue
            pts = np.array([v.co[:] for face in g_ for v in face.verts])
            c_ = pts.mean(axis=0)
            # (SCRAP_BELOW: ... or reaches that far under the bust's lowest point - the tip of the body's own beard,
            #  left hanging in the air under a bust that brings its whole beard)
            if pts[:, 2].min() > z_rim_p - SCRAP_BELOW * h_old and abs(c_[0] - col_x) < 1.8 * col_hx and c_[1] < y_back + col_hy:
                gone += g_
                scraps.append({"faces": len(g_), "at": [round(float(v_), 2) for v_ in c_]})
        if gone:
            bmesh.ops.delete(bm, geom=gone, context="FACES")
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        # (KEEP_BEHIND: where the old head was joined to what stands behind it, the cut leaves that open toward the new
        #  head - the Frostbound's first serac spike, hollow, looked into from under his crown's band. The cut's edge
        #  there (a step before the kept line, above the chin) is closed with a wall: a fan from each run of it to
        #  the run's middle, in one tone of the rim's own paint.)
        if behind.any():
            key = {v: (round(v.co.x, 3), round(v.co.y, 3), round(v.co.z, 3)) for v in bm.verts}
            uses = {}
            for face in bm.faces:
                for lp in face.loops:
                    a_, b_ = key[lp.vert], key[lp.link_loop_next.vert]
                    if a_ != b_:
                        uses.setdefault((min(a_, b_), max(a_, b_)), []).append(lp)

            def _near(v):
                return (y_keep - 0.04 * h_old < v.co.y < y_keep + 0.005 * h_old and v.co.z > chin_z - 0.005 * h_old
                        and abs(v.co.x - col_x) < 1.8 * col_hx)
            rim_lp = [lps[0] for lps in uses.values() if len(lps) == 1 and _near(lps[0].vert) and _near(lps[0].link_loop_next.vert)]
            root = {}
            for lp in rim_lp:
                for k_ in (key[lp.vert], key[lp.link_loop_next.vert]):
                    root.setdefault(k_, k_)

            def find2(k_):
                while root[k_] != k_:
                    root[k_] = root[root[k_]]
                    k_ = root[k_]
                return k_
            for lp in rim_lp:
                root[find2(key[lp.vert])] = find2(key[lp.link_loop_next.vert])
            runs = {}
            for lp in rim_lp:
                runs.setdefault(find2(key[lp.vert]), []).append(lp)
            uvl = bm.loops.layers.uv.active
            wall_px = None
            if uvl is not None and runs:
                img_ = next((n.image for s_ in gen.material_slots if s_.material and s_.material.node_tree
                             for n in s_.material.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
                if img_ is not None and img_.size[0] > 0:
                    wall_px = np.array(img_.pixels[:], dtype=np.float32).reshape(img_.size[1], img_.size[0], img_.channels)[:, :, :3]
            for run in runs.values():
                if len(run) < 3:
                    continue
                mid = Vector((0.0, 0.0, 0.0))
                for lp in run:
                    mid += lp.vert.co + lp.link_loop_next.vert.co
                mid /= 2.0 * len(run)
                cv = bm.verts.new(mid, run[0].vert)
                # (ONE tone for the whole wall: a rim texel of lowish brightness. Painted with each rim edge's own
                #  texels the fan was radial streaks, and its closing side - corners from far ends of the picture -
                #  a pink wedge: seen behind his bare skull once the crown is broken off.)
                uv_flat = None
                if uvl is not None:
                    uv_flat = run[len(run) // 2][uvl].uv.copy()
                    if wall_px is not None:
                        ph_, pw_ = wall_px.shape[:2]
                        lum = []
                        for lp in run:
                            u_, v_ = lp[uvl].uv
                            c_ = wall_px[min(max(int(v_ * ph_), 0), ph_ - 1), min(max(int(u_ * pw_), 0), pw_ - 1)]
                            lum.append(float(c_.sum()))
                        # (the lower quarter, not the middle: a pale flat wall caught the eye behind his bare skull)
                        uv_flat = run[int(np.argsort(lum)[len(lum) // 4])][uvl].uv.copy()
                made = []
                for lp in run:
                    try:
                        nf = bm.faces.new((lp.link_loop_next.vert, lp.vert, cv), lp.face)
                    except ValueError:
                        continue
                    nf.smooth = True
                    if uv_flat is not None:
                        for nl in nf.loops:
                            nl[uvl].uv = uv_flat
                    made.append(nf)
                # (a run that is an arch, open below: the fan's last side, between its two ends)
                deg = {}
                for lp in run:
                    for v in (lp.vert, lp.link_loop_next.vert):
                        deg.setdefault(key[v], []).append(v)
                ends = [vs[0] for vs in deg.values() if len(vs) == 1]
                if len(ends) == 2 and made:
                    try:
                        nf = bm.faces.new((ends[0], ends[1], cv), made[0])
                        nf.normal_update()
                        made[0].normal_update()
                        if nf.normal.dot(made[0].normal) < 0.0:
                            nf.normal_flip()
                        nf.smooth = True
                        if uv_flat is not None:
                            for nl in nf.loops:
                                nl[uvl].uv = uv_flat
                        made.append(nf)
                    except ValueError:
                        pass
                walls.append({"faces": len(made), "at": [round(float(x), 2) for x in mid]})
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
            if side in HAND_PLATE and len(HAND_PLATE) < 2:     # (that forearm is the plate's ice, not skin)
                continue
            fore |= W[:, names.index("lowerarm" + side)] > 0.6
            if HAND_TONE == "warm":        # (his forearms may be all bracer: the bare upper arms count too)
                fore |= W[:, names.index("upperarm" + side)] > 0.6
        pick = guv[fore[lv]]
        sample = ppx[np.clip((pick[:, 1] * ph).astype(int), 0, ph - 1), np.clip((pick[:, 0] * pw).astype(int), 0, pw - 1)]
        if HAND_TONE == "warm":            # a titan of flesh: his skin IS the warm paint (iron and stone are grey)
            sample = sample[(sample[:, 0] - sample[:, 2]) >= 0.08]
        else:
            sample = sample[(sample[:, 0] - sample[:, 2]) < 0.08]
        if "," in HAND_TONE:
            tone = [float(x) for x in HAND_TONE.split(",")][:3]
        elif len(sample) > 50:
            # the lit skin, not the paint's black crevices (which half its texels are): its upper fifth
            tone = [float(x) for x in np.clip(np.quantile(sample, 0.6, axis=0), 0, 1)]
    hand_fit["skin_tone_srgb"] = [round(x, 3) for x in tone]
    hand_fit["paint"] = HAND_PAINT
    # (stored once more gamma-encoded: the colour reaches the shader linearised twice - by the exporter and by the engine;
    #  --hand-paint uv: alpha 1, so the shader takes the hands' UVs - the forearm's paint - as it does the skin's)
    hand_rgba = [1.0, 1.0, 1.0, 1.0] if HAND_PAINT == "uv" else [x ** (1.0 / 2.2) for x in tone] + [0.0]
    for o, rgba in ((gen, [1.0, 1.0, 1.0, 1.0]), (hands, hand_rgba)):
        col = o.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        vals = np.tile(rgba, len(o.data.loops)).astype(np.float32).reshape(-1, 4)
        if o is gen and GLOW_BLUE > 0 and paint_own is not None:
            ow, oh = paint_own.size
            opx = np.array(paint_own.pixels[:], dtype=np.float32).reshape(oh, ow, paint_own.channels)[:, :, :3]
            luv = np.empty(len(o.data.loops) * 2, dtype=np.float32)
            o.data.uv_layers.active.data.foreach_get("uv", luv)
            luv = luv.reshape(-1, 2)
            at = opx[np.clip((luv[:, 1] * oh).astype(int), 0, oh - 1), np.clip((luv[:, 0] * ow).astype(int), 0, ow - 1)]
            lit = (at[:, 2] - at[:, 0]) > GLOW_BLUE
            # (a vertex is lit when most of its corners are: one blue texel at a seam is not the stone)
            llv = np.array([l.vertex_index for l in o.data.loops])
            share = np.bincount(llv, weights=lit.astype(np.float64), minlength=len(o.data.vertices)) / np.maximum(np.bincount(llv, minlength=len(o.data.vertices)), 1)
            lit = share[llv] > 0.5
            vals[lit, 0] = 0.0
            if lit.any():
                lco = world_verts(o)[np.unique(llv[lit])]
                glow_fit = {"vertices": int(len(lco)), "from": [round(float(x), 2) for x in lco.min(axis=0)], "to": [round(float(x), 2) for x in lco.max(axis=0)]}
        col.data.foreach_set("color_srgb", vals.ravel())
        o.data.color_attributes.active_color = col
        o.data.color_attributes.render_color_index = o.data.color_attributes.find("Col")
    for m in list(hands.modifiers):
        hands.modifiers.remove(m)
    # (--hand-plate) a hand that goes under a plate: its faces leave `hands` as an object of their own, joined into
    # what is under that plate once the plates are cut
    for side, plate_ in HAND_PLATE.items():
        left = side == "_l"
        uh = hands.copy()
        uh.data = hands.data.copy()
        uh.name = "under_hand" + side
        for coll in hands.users_collection:
            coll.objects.link(uh)
        for o_, keep_side in ((uh, True), (hands, False)):
            wm_ = o_.matrix_world
            bm = bmesh.new()
            bm.from_mesh(o_.data)
            bmesh.ops.delete(bm, geom=[face for face in bm.faces
                                       if (((wm_ @ face.calc_center_median()).x > 0) == left) != keep_side], context="FACES")
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
            bm.to_mesh(o_.data)
            bm.free()
        under_hands[plate_] = uh
    only(gen)
    hands.select_set(True)
    bpy.ops.object.join()
    gen = bpy.context.view_layer.objects.active
    bpy.ops.object.shade_smooth()

# (--cloak) the sheet's hang into the vertex colour's green, as 1 - hang (a body that keeps its own hands has no
# vertex colour yet: white, alpha 1, as the generated skin has everywhere). Written through `color`, not `color_srgb`:
# the exporter writes the linear value as it is.
_hang = gen.data.attributes.get("cloak_hang")
if _hang is not None and _hang.domain == "POINT":
    col = gen.data.color_attributes.get("Col")
    if col is None:
        col = gen.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        col.data.foreach_set("color_srgb", np.ones(len(gen.data.loops) * 4, dtype=np.float32))
    hv_ = np.zeros(len(gen.data.vertices), dtype=np.float32)
    _hang.data.foreach_get("value", hv_)
    llv = np.empty(len(gen.data.loops), dtype=np.int32)
    gen.data.loops.foreach_get("vertex_index", llv)
    vals = np.empty(len(gen.data.loops) * 4, dtype=np.float32)
    col.data.foreach_get("color", vals)
    vals = vals.reshape(-1, 4)
    vals[:, 1] = 1.0 - hv_[llv]
    col.data.foreach_set("color", vals.ravel())
    gen.data.color_attributes.active_color = col
    gen.data.color_attributes.render_color_index = gen.data.color_attributes.find("Col")
    cloak_fit["hang_vertices"] = int((hv_ > 0).sum())

# ---- 6. his plates cut out of the skin (plates.py): each a mesh of its own, named as the plate - it takes the place
#         of the modelled plate moved out above, so it is hidden when the fight breaks it and the rig drops a copy -
#         and under_<plate>, the bare skin seen once it is gone
plate_fit, unders = {}, {}
if PLATES:
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import plates as plates_cut
    _tone = (hand_fit.get("skin_tone_srgb") if isinstance(globals().get("hand_fit"), dict) else None) or [0.3, 0.29, 0.33]
    cut_plates, unders, plate_fit = plates_cut.cut(plates_cut.parse(PLATES), gen, head_obj, arm, h_old, zmin_old, _tone, old=old)
    for n_, po in cut_plates.items():
        gone = slabs.pop(n_, None)
        if gone is not None:
            bpy.data.objects.remove(gone, do_unlink=True)
        po.name = n_
        po.data.name = NAME + "_" + n_
        slabs[n_] = po
    # (a plate cut from the head's mesh wears the head's picture: the game reads that off its under-mesh's name)
    for n_, uo in unders.items():
        uo.name = "under_" + n_ + ("_of_head" if plate_fit.get(n_, {}).get("of_head") else "")
        uo.data.name = NAME + "_" + uo.name
# (--hand-plate) the rig's hand that is under a plate, into what is under that plate (into the body when the plate was
# not cut: he has his hand then)
for plate_, uh in under_hands.items():
    into = unders.get(plate_, gen)
    only(into)
    uh.select_set(True)
    bpy.ops.object.join()
    bpy.ops.object.shade_smooth()
    if plate_ in plate_fit:
        plate_fit[plate_]["hand_under"] = True

# ---- 6b. (--pieces) each piece an object of its own, named as the piece. Its normals: the generated pose's, turned as
#          the piece was (a hand's fingers are bent after that: its normals are left to the mesh)
if piece_specs and len(gen.data.vertices) == len(vlab):
    nrm_ = np.zeros((len(vlab), 3))
    nrm_[:, 2] = 1.0
    for pi_, r in piece_turn.items():
        m_ = vlab == pi_
        nrm_[m_] = gen_normals[m_] @ r.T
    Mg_ = np.array(gen.matrix_world, dtype=np.float64)[:3, :3]
    nrm_ = nrm_ @ Mg_
    nrm_ /= np.maximum(np.linalg.norm(nrm_, axis=1, keepdims=True), 1e-12)
    gen.data.normals_split_custom_set_from_vertices([tuple(float(x) for x in n_) for n_ in nrm_])
    piece_objs = pieces_cut.parts(gen, piece_specs, plates_cut._part)
    for p_ in piece_specs:
        po = piece_objs.get(p_["name"])
        if po is None:
            continue
        po.data.name = NAME + "_" + p_["name"]
        if p_["bone"].startswith("hand") and "custom_normal" in po.data.attributes:
            po.data.attributes.remove(po.data.attributes["custom_normal"])

# ---- 6c. (--helm, with --pieces) the helm from a bust of its own. A whole suit's helm is a few hundred faces and a
#          few hundred texels of its picture: soft. A bust made from the sheet's close crops has the crown's tines, the
#          visor and the open face. Its helm is cut off level above its collar (--helm-fit cut=<share of the bust from
#          its top>; what hangs together with the top is the helm), sized so its crown is as broad as the body's own
#          (x grow), made taller by `tall` (a bust's helm comes out squat), and set over the body's helm with its foot
#          `dip` (of his height) under where the body's helm was cut from its collar - it stands IN the collar, as
#          drawn. It rides the head bone as one rigid piece in place of the body's, in the bust's own picture
#          (<name>_head_albedo.png).
helm_fit = {}
HELM = arg("--helm", "")
if HELM and os.path.exists(HELM) and "helm" in piece_objs:
    import bmesh
    hk = {"cut": 0.42, "dip": 0.018, "grow": 1.0, "tall": 1.0, "fwd": 0.0, "texture": 1024}
    for kv_ in [x for x in arg("--helm-fit", "").split(",") if x]:
        k_, _, v_ = kv_.partition("=")
        hk[k_.strip()] = float(v_)
    new_ = import_glb(HELM)
    hparts = [o for o in new_ if o.type == "MESH"]
    for o in hparts:
        only(o)
        bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    only(hparts[0])
    for o in hparts:
        o.select_set(True)
    if len(hparts) > 1:
        bpy.ops.object.join()
    bust = bpy.context.view_layer.objects.active
    for o in new_:
        if o.type == "EMPTY":
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bv = world_verts(bust)
    b_top, b_low = float(bv[:, 2].max()), float(bv[:, 2].min())
    zc = b_top - hk["cut"] * (b_top - b_low)
    bm = bmesh.new()
    bm.from_mesh(bust.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-6, plane_co=Vector((0.0, 0.0, zc)),
                           plane_no=Vector((0.0, 0.0, 1.0)))
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < zc - 1e-5 * (b_top - b_low)], context="VERTS")
    # what hangs together with the top (its paint seams welded by place): a scrap of the collar's rim that stands
    # above the cut is not the helm's
    bm.verts.index_update()
    bm.verts.ensure_lookup_table()
    link_ = list(range(len(bm.verts)))

    def root_(a):
        while link_[a] != a:
            link_[a] = link_[link_[a]]
            a = link_[a]
        return a

    at_ = {}
    for v in bm.verts:
        k_ = tuple(int(round(c / (1e-4 * (b_top - b_low)))) for c in v.co)
        if k_ in at_:
            link_[root_(v.index)] = root_(at_[k_])
        else:
            at_[k_] = v.index
    for e in bm.edges:
        ra, rb = root_(e.verts[0].index), root_(e.verts[1].index)
        if ra != rb:
            link_[ra] = rb
    top_ = root_(max(bm.verts, key=lambda v: v.co.z).index)
    drop_ = [v for v in bm.verts if root_(v.index) != top_]
    helm_fit["scrap_vertices"] = len(drop_)
    bmesh.ops.delete(bm, geom=drop_, context="VERTS")
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.normal_update()
    # one normal for every place: a paint seam is then no line in the light
    acc_ = {}
    for f in bm.faces:
        for v in f.verts:
            k_ = tuple(int(round(c / (1e-4 * (b_top - b_low)))) for c in v.co)
            acc_[k_] = acc_.get(k_, Vector((0.0, 0.0, 0.0))) + f.normal * f.calc_area()
    hn_ = [acc_[tuple(int(round(c / (1e-4 * (b_top - b_low)))) for c in v.co)].normalized() for v in bm.verts]
    # inside the crown - the tines' inner faces, the helm's roof between them - no view of the sheet shows, and the
    # generator leaves it a pale blank: those faces' texels are darkened (inside=<down to this share>,<gain>)
    # ... and lower down, what looks in toward the helm's middle is the wall of the empty face: darker still
    # (void=<gain>), so the open face is a black nothing and not a painted bowl
    dark_ = []
    uvl_ = bm.loops.layers.uv.active
    if uvl_ is not None and hk.get("inside", 0.0) > 0.0:
        ring_ = [v.co for v in bm.verts if v.co.z > b_top - 0.6 * hk["inside"] * (b_top - b_low)]
        ax_ = Vector((0.5 * (min(c.x for c in ring_) + max(c.x for c in ring_)), 0.5 * (min(c.y for c in ring_) + max(c.y for c in ring_))))
        rr_ = 0.25 * ((max(c.x for c in ring_) - min(c.x for c in ring_)) + (max(c.y for c in ring_) - min(c.y for c in ring_)))
        for f in bm.faces:
            c_ = f.calc_center_median()
            out_ = Vector((c_.x - ax_.x, c_.y - ax_.y))
            far_ = out_.length / max(rr_, 1e-9)
            turn_ = (f.normal.x * out_.x + f.normal.y * out_.y) / max(out_.length, 1e-9)
            if c_.z < b_top - hk["inside"] * (b_top - b_low):
                if turn_ < -0.25 and far_ > 0.15 and hk.get("void", 1.0) < 1.0:
                    dark_.append(([tuple(l[uvl_].uv) for l in f.loops], hk["void"]))
            elif (turn_ < -0.25 and far_ > 0.3) or (f.normal.z > 0.5 and far_ < 0.85):
                dark_.append(([tuple(l[uvl_].uv) for l in f.loops], hk.get("inside_gain", 0.3)))
    bm.to_mesh(bust.data)
    bm.free()
    bust.data.update()
    bv = world_verts(bust).astype(np.float64)

    def crown_(v, foot, top):
        """The breadth and the middle of what stands in the upper 60 % between a helm's foot and its top: its crown."""
        up = v[v[:, 2] > foot + 0.4 * (top - foot)]
        x0, x1 = np.quantile(up[:, 0], [0.01, 0.99])
        y0, y1 = np.quantile(up[:, 1], [0.01, 0.99])
        return float(x1 - x0), float((x0 + x1) / 2), float((y0 + y1) / 2)

    pv = world_verts(piece_objs["helm"]).astype(np.float64)
    p_low, p_top = float(pv[:, 2].min()), float(pv[:, 2].max())
    wb, cxb, cyb = crown_(pv, p_low, p_top)
    wh, cxh, cyh = crown_(bv, zc, b_top)
    hs_ = hk["grow"] * wb / wh
    rim_ = p_low - hk["dip"] * h_old
    # (stretch=<factor>, from=<share of the bust from its top>: below there - under the crown's band and the visor,
    #  the plain cylinder - the helm is that much taller: a bust's helm is short between its visor and its collar, and
    #  set in the body's collar its open face would be hidden behind the collar's front)
    z_from = b_top - hk.get("from", 0.34) * (b_top - b_low)
    up_ = np.where(bv[:, 2] > z_from, (z_from - zc) * hk.get("stretch", 1.0) + (bv[:, 2] - z_from), (bv[:, 2] - zc) * hk.get("stretch", 1.0))
    bv = np.stack([cxb + (bv[:, 0] - cxh) * hs_, cyb - hk["fwd"] * h_old + (bv[:, 1] - cyh) * hs_,
                   rim_ + up_ * hs_ * hk["tall"]], axis=1)
    bust.data.vertices.foreach_set("co", bv.astype(np.float32).ravel())
    bust.data.update()
    only(bust)
    bpy.ops.object.shade_smooth()
    # (the normals go with the stretch: a taller helm's faces stand more upright)
    hn_ = np.array([[n.x, n.y, n.z / hk["tall"]] for n in hn_])
    hn_ /= np.maximum(np.linalg.norm(hn_, axis=1, keepdims=True), 1e-12)
    bust.data.normals_split_custom_set_from_vertices([tuple(float(x) for x in n_) for n_ in hn_])
    bust.vertex_groups.new(name="head").add(list(range(len(bv))), 1.0, "REPLACE")
    bust.parent = arm
    hmod_ = bust.modifiers.new("Armature", "ARMATURE")
    hmod_.object = arm
    himg_ = next((n.image for s_ in bust.material_slots if s_.material and s_.material.node_tree
                  for n in s_.material.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
    HELM_ALBEDO = arg("--helm-albedo", "")
    if himg_ is not None and HELM_ALBEDO and os.path.exists(HELM_ALBEDO):
        himg_ = bpy.data.images.load(os.path.abspath(HELM_ALBEDO))
        for s_ in bust.material_slots:
            if s_.material and s_.material.node_tree:
                for n in s_.material.node_tree.nodes:
                    if n.type == "TEX_IMAGE" and n.image:
                        n.image = himg_
    if himg_ is not None:
        os.makedirs(OUT, exist_ok=True)
        helm_albedo = os.path.join(OUT, NAME + "_head_albedo.png")
        if dark_:
            w_, h_ = himg_.size
            px_ = np.array(himg_.pixels[:], dtype=np.float32).reshape(h_, w_, himg_.channels)
            gain_ = np.ones((h_, w_), dtype=np.float32)
            for tri, g_ in dark_:
                t_ = np.array(tri, dtype=np.float64) * [w_, h_]
                x0, x1 = int(max(0, np.floor(t_[:, 0].min()) - 1)), int(min(w_ - 1, np.ceil(t_[:, 0].max()) + 1))
                y0, y1 = int(max(0, np.floor(t_[:, 1].min()) - 1)), int(min(h_ - 1, np.ceil(t_[:, 1].max()) + 1))
                gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
                den = (t_[1, 1] - t_[2, 1]) * (t_[0, 0] - t_[2, 0]) + (t_[2, 0] - t_[1, 0]) * (t_[0, 1] - t_[2, 1])
                if abs(den) < 1e-12:
                    continue
                a_ = ((t_[1, 1] - t_[2, 1]) * (gx - t_[2, 0]) + (t_[2, 0] - t_[1, 0]) * (gy - t_[2, 1])) / den
                b_ = ((t_[2, 1] - t_[0, 1]) * (gx - t_[2, 0]) + (t_[0, 0] - t_[2, 0]) * (gy - t_[2, 1])) / den
                e_ = 1.2 / max(np.sqrt(abs(den)), 1.0)       # (a texel's width past the edges: the seam's bleed is darkened too)
                in_ = (a_ > -e_) & (b_ > -e_) & (1.0 - a_ - b_ > -e_)
                gain_[y0:y1 + 1, x0:x1 + 1] = np.where(in_, np.minimum(gain_[y0:y1 + 1, x0:x1 + 1], g_), gain_[y0:y1 + 1, x0:x1 + 1])
            px_[:, :, :3] *= gain_[:, :, None]
            himg_.pixels.foreach_set(px_.ravel())
            helm_fit["inside_texels"] = int((gain_ < 1.0).sum())
        # a picture of its own: the helm is a part of the bust and uses a part of the bust's picture, so its faces are
        # laid out afresh (their islands kept, to one scale) and the paint is baked across - the same paint on more
        # texels of a picture as large, which the game's texture compression then blurs half as much
        me_ = bust.data
        src_ = me_.uv_layers.active.name
        pk_ = me_.uv_layers.new(name="pack")
        me_.uv_layers.active = pk_
        only(bust)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.select_all(action="SELECT")
        bpy.ops.uv.average_islands_scale()
        bpy.ops.uv.pack_islands(rotate=True, margin=0.004)
        bpy.ops.object.mode_set(mode="OBJECT")
        side_ = int(hk["texture"])
        packed_ = bpy.data.images.new(NAME + "_helm", side_, side_, alpha=False)
        for m_ in me_.materials:
            nt_ = m_.node_tree
            uvn_ = nt_.nodes.new("ShaderNodeUVMap")
            uvn_.uv_map = src_
            for nd in list(nt_.nodes):
                if nd.type == "TEX_IMAGE" and nd.image is not None:
                    nt_.links.new(uvn_.outputs["UV"], nd.inputs["Vector"])
            tgt_ = nt_.nodes.new("ShaderNodeTexImage")
            tgt_.image = packed_
            for nd in nt_.nodes:
                nd.select = False
            tgt_.select = True
            nt_.nodes.active = tgt_
            bsdf_ = next((nd for nd in nt_.nodes if nd.type == "BSDF_PRINCIPLED"), None)
            if bsdf_ is not None:
                bsdf_.inputs["Metallic"].default_value = 0.0
        sc_ = bpy.context.scene
        sc_.render.engine = "CYCLES"
        sc_.cycles.device = "CPU"
        sc_.cycles.samples = 1
        sc_.render.bake.use_pass_direct = False
        sc_.render.bake.use_pass_indirect = False
        sc_.render.bake.use_pass_color = True
        sc_.render.bake.margin = 8
        hmod_.show_viewport = hmod_.show_render = False
        only(bust)
        bpy.ops.object.bake(type="DIFFUSE")
        hmod_.show_viewport = hmod_.show_render = True
        packed_.filepath_raw = helm_albedo
        packed_.file_format = "PNG"
        packed_.save()
        me_.uv_layers.remove(me_.uv_layers[src_])
        me_.uv_layers[0].name = "UVMap"
        for m_ in me_.materials:   # (the check renders show the new picture through the new layout)
            for nd in list(m_.node_tree.nodes):
                if nd.type == "UVMAP" or (nd.type == "TEX_IMAGE" and nd.image is not packed_):
                    m_.node_tree.nodes.remove(nd)
            bsdf_ = next((nd for nd in m_.node_tree.nodes if nd.type == "BSDF_PRINCIPLED"), None)
            tex_ = next((nd for nd in m_.node_tree.nodes if nd.type == "TEX_IMAGE"), None)
            if bsdf_ is not None and tex_ is not None:
                m_.node_tree.links.new(tex_.outputs["Color"], bsdf_.inputs["Base Color"])
        helm_fit["albedo"] = helm_albedo
    # What the body's own helm left inside the collar - its neck, the lower half of its face, below where it was cut
    # off - stands in the new helm's open face as a painted lump. The collar's piece (--helm-clear, default gorget)
    # loses what lies inside the new helm's foot, seen from above (clear=<x the foot's oval>, 0 = keep): one then
    # looks through the open face into the empty suit.
    if hk.get("clear", 1.0) > 0.0:
        foot_ = bv[bv[:, 2] < rim_ + 0.25 * (float(bv[:, 2].max()) - rim_)]
        fc_ = np.array([(foot_[:, 0].min() + foot_[:, 0].max()) / 2, (foot_[:, 1].min() + foot_[:, 1].max()) / 2])
        fr_ = np.array([(foot_[:, 0].max() - foot_[:, 0].min()) / 2, (foot_[:, 1].max() - foot_[:, 1].min()) / 2]) * hk.get("clear", 1.0)
        helm_fit["cleared"] = {}
        for cn_ in [x for x in arg("--helm-clear", "gorget").split(",") if x in piece_objs]:
            co_ = piece_objs[cn_]
            Mc_ = co_.matrix_world
            bm = bmesh.new()
            bm.from_mesh(co_.data)
            gone_ = []
            for f in bm.faces:
                c_ = Mc_ @ f.calc_center_median()
                if ((c_.x - fc_[0]) / fr_[0]) ** 2 + ((c_.y - fc_[1]) / fr_[1]) ** 2 < 1.0:
                    gone_.append(f)
            helm_fit["cleared"][cn_] = len(gone_)
            bmesh.ops.delete(bm, geom=gone_, context="FACES")
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
            bm.to_mesh(co_.data)
            bm.free()
            co_.data.update()
    old_helm = piece_objs["helm"]
    old_tris = len(old_helm.data.polygons)
    old_helm.name = "helm_of_the_body"
    bpy.data.objects.remove(old_helm, do_unlink=True)
    bust.name = "helm"
    bust.data.name = NAME + "_helm"
    piece_objs["helm"] = bust
    helm_fit.update({"triangles": len(bust.data.polygons), "the_body's_own": old_tris, "scale": round(float(hs_), 4),
                     "crown_breadth": round(wb / h_old, 4), "foot": round((rim_ - zmin_old) / h_old, 4),
                     "top": round((float(bv[:, 2].max()) - zmin_old) / h_old, 4),
                     "x": [round(float(bv[:, 0].min() / h_old), 3), round(float(bv[:, 0].max() / h_old), 3)],
                     "y": [round(float(bv[:, 1].min() / h_old), 3), round(float(bv[:, 1].max() / h_old), 3)], "fit": hk})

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
for po in piece_objs.values():
    po.hide_render = True       # (the whole body stands for them in the painted pictures; they have their own below)
for uo in unders.values():
    uo.data.materials.clear()   # (plain in these pictures: the game paints it as bare skin)
for who, obj, color in (("new", gen, "TEXTURE"), ("bare", gen, "TEXTURE"), ("old", old, "SINGLE")):
    if who == "bare" and not unders:
        continue
    gen.hide_render, old.hide_render = obj is not gen, obj is not old
    # (bare: the cut plates off, what is under them shown)
    for n_, uo in unders.items():
        uo.hide_render = who != "bare"
        slabs[n_].hide_render = who != "new"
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


def piece_shots(tag, views):
    """(--pieces) the pieces each in a colour of its own: where the cuts between them run."""
    import colorsys
    gen.hide_render = True
    scene.display.shading.color_type = "OBJECT"
    for k_, po in enumerate(piece_objs.values()):
        po.hide_render = False
        po.color = colorsys.hsv_to_rgb((k_ * 0.381966) % 1.0, 0.55 + 0.4 * (k_ % 2), 0.95 - 0.3 * ((k_ // 2) % 2)) + (1.0,)
    for view, (x, y) in views:
        cam.location = (x * h_old * 3, y * h_old * 3, zmin_old + h_old * 0.5)
        cam.rotation_euler = (Vector((-x, -y, 0))).to_track_quat("-Z", "Y").to_euler()
        path = os.path.join(CHECK, "%s_fit_%s_%s.png" % (NAME, tag, view))
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        shots.append(path)
    for po in piece_objs.values():
        po.hide_render = True
    gen.hide_render = False
    scene.display.shading.color_type = "TEXTURE"


gen.hide_render, old.hide_render = False, True
for n_, uo in unders.items():
    uo.hide_render, slabs[n_].hide_render = True, False
scene.display.shading.color_type = "TEXTURE"
if piece_objs:
    piece_shots("pieces", (("front", (0, -1)), ("side", (1, 0)), ("back", (0, 1))))
if piece_objs and helm_fit:
    # the bust's helm in the body's collar, close and in paint, the pieces as the game gets them
    gen.hide_render = True
    for po in piece_objs.values():
        po.hide_render = False
    cam.data.ortho_scale = h_old * 0.36
    for view, d_ in (("front", (0, -1, 0)), ("three_quarter", (0.64, -0.64, 0.42)), ("side", (1, 0, 0)), ("back", (0, 1, 0)),
                     ("above", (0, -0.8, 0.6))):
        d_ = Vector(d_).normalized()
        cam.location = Vector((0.0, float(pv[:, 1].mean()), zmin_old + h_old * 0.91)) + d_ * h_old * 3
        cam.rotation_euler = (-d_).to_track_quat("-Z", "Y").to_euler()
        path = os.path.join(CHECK, "%s_fit_helm_%s.png" % (NAME, view))
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        shots.append(path)
    cam.data.ortho_scale = h_old * 1.25
    for po in piece_objs.values():
        po.hide_render = True
    gen.hide_render = False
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
if piece_objs:
    piece_shots("pieces_posed", (("front", (0, -1)), ("side", (1, 0))))
for pb in arm.pose.bones:
    pb.matrix_basis = Matrix.Identity(4)
bpy.context.view_layer.update()
bpy.data.objects.remove(old, do_unlink=True)
bpy.data.objects.remove(cam, do_unlink=True)


# A rest coordinate on every vertex of the body and the head, as a second UV set. The game's renderer hands a shader the
# vertices of a skinned mesh ALREADY POSED (Godot 4.6, gl_compatibility: VERTEX in vertex() is after the skeleton), so a
# pattern that must stay on the skin - the thin lava cracks, the grafted hands' mottle - cannot be laid in VERTEX: it
# would slide over a limb as the limb moves. It is laid in this: the rest pose seen a little from the side,
# (x + 0.71 z, y + 0.43 z) in the game's axes (y up, z toward the viewer), in the model's own units.
def rest_coordinate(o):
    me = o.data
    while len(me.uv_layers) > 1:
        me.uv_layers.remove(me.uv_layers[-1])
    if not me.uv_layers:
        return 0
    m = np.array(arm.matrix_world.inverted() @ o.matrix_world)
    n = len(me.vertices)
    co = np.empty(n * 3, dtype=np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(n, 3) @ m[:3, :3].T + m[:3, 3]
    gx, gy, gz = co[:, 0], co[:, 2], -co[:, 1]
    lv = np.empty(len(me.loops), dtype=np.int32)
    me.loops.foreach_get("vertex_index", lv)
    # (the exporter turns v upside down: 1 - v here is v there)
    uv = np.stack([gx + 0.71 * gz, 1.0 - (gy + 0.43 * gz)], axis=1)[lv]
    layer = me.uv_layers.new(name="rest", do_init=False)
    layer.data.foreach_set("uv", uv.astype(np.float32).ravel())
    me.uv_layers.active_index = 0
    return n


rest_set = {o.name: rest_coordinate(o) for o in [gen] + ([head_obj] if head_obj is not None else []) + [slabs[n_] for n_ in unders] + list(unders.values())}

only(gen)
if piece_objs:   # (--pieces: the pieces are the body; the whole skin they were dealt from is not written)
    gen.select_set(False)
    for o in piece_objs.values():
        o.hide_render = False
        o.select_set(True)
    bpy.context.view_layer.objects.active = next(iter(piece_objs.values()))
arm.select_set(True)
for o in list(slabs.values()) + list(unders.values()) + ([kilt] if kilt is not None else []) + ([head_obj, shift] if head_obj is not None else []):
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
    "vertices": len(gen.data.vertices), "bones": len(names), "skinning": skinning, "scale": round(s, 3), "scale_top": SCALE_TOP, "height": round(h_old, 2),
    "joints_moved_in_depth": moved, "arms_found": arm_fit, "arm_tube": arm_tube_fit, "arm_part": arm_part_fit, "hands": hand_fit, "head": head_fit, "paint": paint_fit, "stray_weights_fixed": strays, "scraps_removed": (scraps if "scraps" in globals() else []), "walls_made": (walls if "walls" in globals() else []),"worn_moved_out": worn, "cloak": cloak_fit, "trail": trail_fit, "pieces": piece_fit, "helm": helm_fit, "plates_cut": plate_fit, "rest_coordinate": rest_set, "glow": glow_fit, "checks": shots}))
