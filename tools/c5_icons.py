#!/usr/bin/env python3
"""C5: the pictures of the crafting materials and the gear a forge makes (docs/systems/C5.md).

Each picture is a small still life built and rendered here, in Blender's Cycles (the `bpy` module of the giant's venv):
the thing modelled from primitives, bevels and displacement, lit by one warm key light from the upper left, a cool fill
and a rim, seen from a little above in an orthographic camera fitted to its outline - so every picture has the same
light, the same scale of outline and the same ground. Its surfaces are the project's own scan maps
(assets/scans: Poly Haven CC0 scans, packed by tools/scans/build_scans.py - grained leather, hammered iron, split
stone, bark, veined ice, fleece) tinted to muted natural colours, or procedural wood grain and slag. Nothing else is
read: no outside image, model or texture.

The render (RENDER px, transparent) is laid on a ground (a dark, warm radial gradient), given a soft contact shadow
and a quiet vignette, and written as assets/ui/craft/<name>.png at SIZE px (<name>: the record id's tail after its
type, e.g. armour.charm_frost -> charm_frost.png, item.hide -> hide.png, weapon.rime_maul -> rime_maul.png).
CraftPictures (ui/craft_pictures.gd) maps a record id to its picture; ItemIcon shows it wherever the thing appears.

    nice -n 10 $HOME/.cache/giantborn/giant-venv/bin/python tools/c5_icons.py [--only=id,id] [--samples=N]

Every picture is checked: its thing must fill at least MIN_COVER of the picture and touch no edge.
"""
import math
import os
import sys

import bpy
import bmesh
import mathutils
import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCANS = os.path.join(ROOT, "assets", "scans")
OUT = os.path.join(ROOT, "assets", "ui", "craft")
RENDER = 320
SIZE = 192
SAMPLES = 40
MIN_COVER = 0.08
FIT = 1.16          # the camera's view over the thing's outline
ELEV = 24.0         # degrees the camera looks down
AZIM = 28.0         # degrees it stands to the right of the front

V = mathutils.Vector
E = mathutils.Euler


# --------------------------------------------------------------------------- the scene

def reset(samples=SAMPLES):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _images.clear()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.max_bounces = 6
    sc.cycles.transmission_bounces = 6
    sc.cycles.seed = 7
    sc.render.resolution_x = RENDER
    sc.render.resolution_y = RENDER
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Base Contrast"
    sc.render.threads_mode = "FIXED"
    sc.render.threads = 4
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.05, 0.047, 0.045, 1)
    bg.inputs[1].default_value = 0.6
    sc.world = world
    _light("key", "AREA", (-3.2, -3.4, 4.6), 900, (1.0, 0.92, 0.82), 3.0)
    _light("fill", "AREA", (4.2, -2.6, 1.2), 160, (0.80, 0.88, 1.0), 4.0)
    _light("rim", "AREA", (1.5, 4.5, 3.0), 520, (1.0, 0.95, 0.88), 2.0)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    sc.collection.objects.link(cam)
    sc.camera = cam
    return sc


def _light(name, kind, loc, power, color, size):
    ld = bpy.data.lights.new(name, kind)
    ld.energy = power
    ld.color = color
    if kind == "AREA":
        ld.size = size
    ob = bpy.data.objects.new(name, ld)
    ob.location = loc
    bpy.context.scene.collection.objects.link(ob)
    d = V((0, 0, 0)) - V(loc)
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


VIEW = [ELEV, AZIM]


def view(elev=ELEV, azim=AZIM):
    """A picture's own camera angles (a flat thing is seen more from above, armour more from the front)."""
    VIEW[0] = elev
    VIEW[1] = azim


def fit_camera():
    sc = bpy.context.scene
    cam = sc.camera
    rot = E((math.radians(90 - VIEW[0]), 0, math.radians(VIEW[1])))
    cam.rotation_euler = rot
    m = rot.to_matrix()
    right, up, fwd = m.col[0], m.col[1], -m.col[2]
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for ob in sc.objects:
        if ob.type not in ("MESH", "CURVE"):
            continue
        ev = ob.evaluated_get(dg)
        me = ev.to_mesh()
        mw = ob.matrix_world
        for v in me.vertices:
            pts.append(mw @ v.co)
        ev.to_mesh_clear()
    xs = [p.dot(right) for p in pts]
    ys = [p.dot(up) for p in pts]
    zs = [p.dot(fwd) for p in pts]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    side = max(max(xs) - min(xs), max(ys) - min(ys)) * FIT
    cam.data.ortho_scale = side
    cam.location = right * cx + up * cy - fwd * (max(abs(min(zs)), abs(max(zs))) + 20)
    cam.data.clip_end = 200


# --------------------------------------------------------------------------- materials

_images = {}


def scan(name):
    if name not in _images:
        im = bpy.data.images.load(os.path.join(SCANS, name + ".png"))
        im.colorspace_settings.name = "Non-Color"
        im.alpha_mode = "CHANNEL_PACKED"
        _images[name] = im
    return _images[name]


def srgb(c):
    return tuple(((x / 255.0 if x > 1 else x) ** 2.2) for x in c[:3]) + (1.0,)


def mat(name, base, metal=0.0, rough=0.6, sc=None, scale=1.0, bump=0.6, detail=0.55, emit=None, emit_power=0.0,
        trans=0.0, ior=1.45, coat=0.0, sss=0.0, grain=None, rough_var=0.5, cavity=None):
    """A Principled material: `base` (sRGB 0-255) tinted by a scan's detail (its packed A), its normal (R, G) and its
    roughness or displacement (B); or procedural wood `grain` (a darker colour); `cavity` darkens the scan's low
    places (B under 0.5) toward that colour (a metal's corrosion, a stone's dirt)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    n = nt.nodes
    l = nt.links
    bsdf = n["Principled BSDF"]
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["IOR"].default_value = ior
    if trans > 0:
        bsdf.inputs["Transmission Weight"].default_value = trans
    if coat > 0:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = 0.15
    if sss > 0:
        bsdf.inputs["Subsurface Weight"].default_value = sss
        bsdf.inputs["Subsurface Radius"].default_value = (0.3, 0.15, 0.08)
    col = srgb(base)
    tc = n.new("ShaderNodeTexCoord")
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (scale, scale, scale)
    l.new(tc.outputs["Object"], mp.inputs["Vector"])
    if sc:
        tex = n.new("ShaderNodeTexImage")
        tex.image = scan(sc)
        tex.projection = "BOX"
        tex.projection_blend = 0.35
        l.new(mp.outputs["Vector"], tex.inputs["Vector"])
        sep = n.new("ShaderNodeSeparateColor")
        l.new(tex.outputs["Color"], sep.inputs["Color"])
        comb = n.new("ShaderNodeCombineColor")
        l.new(sep.outputs["Red"], comb.inputs["Red"])
        l.new(sep.outputs["Green"], comb.inputs["Green"])
        comb.inputs["Blue"].default_value = 1.0
        nm = n.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = bump
        l.new(comb.outputs["Color"], nm.inputs["Color"])
        l.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        # the detail: A over its mean x 0.75 -> a multiplier round 1
        det = n.new("ShaderNodeMapRange")
        det.inputs["From Min"].default_value = 0.0
        det.inputs["From Max"].default_value = 1.0
        det.inputs["To Min"].default_value = 1.0 - detail
        det.inputs["To Max"].default_value = 1.0 + detail * 0.9
        l.new(tex.outputs["Alpha"], det.inputs["Value"])
        mix = n.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs[6].default_value = col
        l.new(det.outputs["Result"], mix.inputs[7])
        out_col = mix.outputs[2]
        if cavity is not None:
            cav = n.new("ShaderNodeMapRange")
            cav.inputs["From Min"].default_value = 0.25
            cav.inputs["From Max"].default_value = 0.6
            cav.inputs["To Min"].default_value = 0.85
            cav.inputs["To Max"].default_value = 0.0
            l.new(sep.outputs["Blue"], cav.inputs["Value"])
            mix2 = n.new("ShaderNodeMix")
            mix2.data_type = "RGBA"
            l.new(cav.outputs["Result"], mix2.inputs["Factor"])
            l.new(out_col, mix2.inputs[6])
            mix2.inputs[7].default_value = srgb(cavity)
            out_col = mix2.outputs[2]
        l.new(out_col, bsdf.inputs["Base Color"])
        rr = n.new("ShaderNodeMapRange")
        rr.inputs["To Min"].default_value = max(0.02, rough * (1 - rough_var))
        rr.inputs["To Max"].default_value = min(1.0, rough * (1 + rough_var))
        l.new(sep.outputs["Blue"], rr.inputs["Value"])
        l.new(rr.outputs["Result"], bsdf.inputs["Roughness"])
    elif grain is not None:
        wave = n.new("ShaderNodeTexWave")
        wave.wave_type = "BANDS"
        wave.bands_direction = "Z"
        wave.inputs["Scale"].default_value = 3.0
        wave.inputs["Distortion"].default_value = 7.0
        wave.inputs["Detail"].default_value = 3.0
        l.new(mp.outputs["Vector"], wave.inputs["Vector"])
        mix = n.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        l.new(wave.outputs["Fac"], mix.inputs["Factor"])
        mix.inputs[6].default_value = col
        mix.inputs[7].default_value = srgb(grain)
        l.new(mix.outputs[2], bsdf.inputs["Base Color"])
        bmp = n.new("ShaderNodeBump")
        bmp.inputs["Strength"].default_value = 0.25
        l.new(wave.outputs["Fac"], bmp.inputs["Height"])
        l.new(bmp.outputs["Normal"], bsdf.inputs["Normal"])
    else:
        noise = n.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 6.0
        noise.inputs["Detail"].default_value = 6.0
        l.new(mp.outputs["Vector"], noise.inputs["Vector"])
        mr = n.new("ShaderNodeMapRange")
        mr.inputs["To Min"].default_value = 1.0 - detail * 0.5
        mr.inputs["To Max"].default_value = 1.0 + detail * 0.4
        l.new(noise.outputs["Fac"], mr.inputs["Value"])
        mix = n.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs[6].default_value = col
        l.new(mr.outputs["Result"], mix.inputs[7])
        l.new(mix.outputs[2], bsdf.inputs["Base Color"])
        bmp = n.new("ShaderNodeBump")
        bmp.inputs["Strength"].default_value = bump * 0.3
        l.new(noise.outputs["Fac"], bmp.inputs["Height"])
        l.new(bmp.outputs["Normal"], bsdf.inputs["Normal"])
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = srgb(emit)
        bsdf.inputs["Emission Strength"].default_value = emit_power
    return m


def M(kind, tint=None):
    """The library's materials by kind; `tint` (sRGB) replaces the base colour."""
    t = tint
    if kind == "iron":
        return mat("iron", t or (118, 116, 112), metal=1.0, rough=0.42, sc="metal", scale=1.6, bump=0.5, detail=0.35,
                   cavity=(52, 40, 32))
    if kind == "dark_iron":
        return mat("dark_iron", t or (70, 68, 66), metal=1.0, rough=0.55, sc="metal", scale=1.6, bump=0.6, detail=0.4,
                   cavity=(40, 30, 24))
    if kind == "rust":
        return mat("rust", t or (96, 80, 66), metal=0.6, rough=0.7, sc="metal", scale=1.4, bump=0.8, detail=0.5,
                   cavity=(70, 38, 22))
    if kind == "bronze":
        return mat("bronze", t or (150, 104, 58), metal=1.0, rough=0.38, sc="metal", scale=1.6, bump=0.4, detail=0.3,
                   cavity=(58, 50, 34))
    if kind == "verdigris":
        return mat("verdigris", t or (96, 134, 112), metal=0.55, rough=0.6, sc="metal", scale=1.5, bump=0.5, detail=0.45,
                   cavity=(40, 62, 52))
    if kind == "copper":
        return mat("copper", t or (150, 88, 58), metal=1.0, rough=0.35, sc="metal", scale=1.8, bump=0.35, detail=0.3,
                   cavity=(64, 110, 88))
    if kind == "gilt":
        return mat("gilt", t or (178, 140, 72), metal=1.0, rough=0.32, sc="metal", scale=1.6, bump=0.45, detail=0.3,
                   cavity=(46, 42, 38))
    if kind == "stone":
        return mat("stone", t or (112, 106, 98), rough=0.85, sc="stone", scale=1.3, bump=1.0, detail=0.5)
    if kind == "pale_stone":
        return mat("pale_stone", t or (138, 132, 122), rough=0.85, sc="stone", scale=1.3, bump=1.0, detail=0.45)
    if kind == "dark_stone":
        return mat("dark_stone", t or (72, 74, 78), rough=0.6, sc="stone", scale=1.5, bump=0.8, detail=0.5)
    if kind == "leather":
        return mat("leather", t or (104, 70, 44), rough=0.62, sc="leather", scale=1.4, bump=0.6, detail=0.4)
    if kind == "hide":
        return mat("hide", t or (128, 100, 74), rough=0.9, sc="fur", scale=3.0, bump=1.4, detail=0.75)
    if kind == "cloth":
        return mat("cloth", t or (98, 104, 80), rough=0.95, sc="weave", scale=2.4, bump=0.6, detail=0.4)
    if kind == "bark":
        return mat("bark", t or (98, 80, 62), rough=0.9, sc="bark", scale=1.0, bump=1.2, detail=0.6)
    if kind == "wood":
        return mat("wood", t or (128, 94, 62), rough=0.7, grain=(88, 60, 38), scale=1.0)
    if kind == "dark_wood":
        return mat("dark_wood", t or (82, 56, 38), rough=0.6, grain=(52, 34, 22), scale=1.0)
    if kind == "ice":
        return mat("ice", t or (164, 204, 232), rough=0.16, sc="ice", scale=1.2, bump=0.35, detail=0.25, trans=0.5,
                   ior=1.31, emit=(150, 196, 230), emit_power=0.35, sss=0.2)
    if kind == "crystal":
        return mat("crystal", t or (150, 200, 236), rough=0.05, trans=0.6, ior=1.45, emit=(120, 190, 255),
                   emit_power=1.6, detail=0.2)
    if kind == "amber":
        return mat("amber", t or (210, 132, 40), rough=0.12, trans=0.7, ior=1.54, emit=(150, 70, 10), emit_power=0.3,
                   detail=0.25)
    if kind == "slag":
        return mat("slag", t or (44, 40, 40), metal=0.3, rough=0.3, sc="stone", scale=1.6, bump=1.0, detail=0.4,
                   coat=0.6, cavity=(120, 40, 12))
    if kind == "ember":
        return mat("ember", t or (30, 20, 16), rough=0.5, sc="stone", scale=1.6, bump=1.0, detail=0.4,
                   emit=(255, 64, 0), emit_power=0.9)
    if kind == "bone":
        return mat("bone", t or (206, 194, 168), rough=0.55, sc="stone", scale=0.8, bump=0.25, detail=0.18, sss=0.15)
    if kind == "tallow":
        return mat("tallow", t or (206, 196, 160), rough=0.45, sss=0.4, detail=0.2, coat=0.3)
    if kind == "rimestone":
        return mat("rimestone", t or (190, 204, 210), rough=0.5, sc="ice", scale=1.4, bump=0.7, detail=0.35)
    if kind == "paper":
        return mat("paper", t or (196, 180, 140), rough=0.9, sc="weave", scale=4.0, bump=0.2, detail=0.2)
    if kind == "moss":
        return mat("moss", t or (78, 96, 52), rough=0.95, sc="fur", scale=2.0, bump=1.0, detail=0.5)
    raise ValueError(kind)


# --------------------------------------------------------------------------- shapes

def _link(ob):
    bpy.context.scene.collection.objects.link(ob)
    return ob


def _set(ob, m=None, loc=(0, 0, 0), rot=(0, 0, 0), scale=None):
    ob.location = loc
    ob.rotation_euler = [math.radians(a) for a in rot]
    if scale is not None:
        ob.scale = scale
    if m is not None:
        ob.data.materials.append(m)
    return ob


def bevel(ob, w=0.04, seg=3):
    md = ob.modifiers.new("bevel", "BEVEL")
    md.width = w
    md.segments = seg
    md.limit_method = "ANGLE"
    return ob


def subsurf(ob, lv=2):
    md = ob.modifiers.new("sub", "SUBSURF")
    md.levels = lv
    md.render_levels = lv
    return ob


def smooth(ob):
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def displace(ob, strength=0.08, size=0.4, kind="CLOUDS", seed=0):
    tex = bpy.data.textures.new("d%d" % len(bpy.data.textures), kind)
    if kind in ("CLOUDS", "VORONOI"):
        tex.noise_scale = size
    if kind == "CLOUDS":
        tex.noise_depth = 3
    md = ob.modifiers.new("disp", "DISPLACE")
    md.texture = tex
    md.strength = strength
    md.texture_coords = "OBJECT"
    md.mid_level = 0.5
    if seed:
        empty = bpy.data.objects.new("dc%d" % seed, None)
        empty.location = (seed * 1.37, seed * 2.11, seed * 0.73)
        _link(empty)
        md.texture_coords_object = empty
    return ob


def mesh_from(name, verts, faces):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    return _link(bpy.data.objects.new(name, me))


def box(m, size=(1, 1, 1), loc=(0, 0, 0), rot=(0, 0, 0), bev=0.05, seg=3):
    bpy.ops.mesh.primitive_cube_add(size=1)
    ob = bpy.context.active_object
    ob.scale = size
    bpy.ops.object.transform_apply(scale=True)
    _set(ob, m, loc, rot)
    if bev:
        bevel(ob, bev, seg)
    return smooth(ob) if bev else ob


def cyl(m, r=0.5, depth=1.0, loc=(0, 0, 0), rot=(0, 0, 0), verts=32, bev=0.03, r2=None, scale=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=depth)
    ob = bpy.context.active_object
    if scale is not None:
        ob.scale = scale
        bpy.ops.object.transform_apply(scale=True)
    _set(ob, m, loc, rot)
    smooth(ob)
    if bev:
        bevel(ob, bev, 2)
    return ob


def sphere(m, r=0.5, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), seg=48):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=seg // 2, radius=r)
    ob = bpy.context.active_object
    ob.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    _set(ob, m, loc, rot)
    return smooth(ob)


def ico(m, r=0.5, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), sub=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r)
    ob = bpy.context.active_object
    ob.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    _set(ob, m, loc, rot)
    return ob


def torus(m, R=0.5, r=0.12, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), maj=48, mino=16):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=maj, minor_segments=mino)
    ob = bpy.context.active_object
    ob.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    _set(ob, m, loc, rot)
    return smooth(ob)


def curve_tube(m, pts, r=0.05, loc=(0, 0, 0), rot=(0, 0, 0), taper=None, res=24):
    cu = bpy.data.curves.new("c", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 6
    cu.resolution_u = res
    cu.use_fill_caps = True
    sp = cu.splines.new("NURBS")
    sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        sp.points[i].co = (p[0], p[1], p[2], 1)
        if taper is not None:
            sp.points[i].radius = taper[i]
    sp.use_endpoint_u = True
    sp.order_u = min(4, len(pts))
    ob = _link(bpy.data.objects.new("tube", cu))
    _set(ob, None, loc, rot)
    cu.materials.append(m)
    return ob


def lathe(m, profile, loc=(0, 0, 0), rot=(0, 0, 0), steps=48, angle=360.0, scale=(1, 1, 1)):
    """A surface of revolution about Z from (radius, z) points."""
    verts = []
    faces = []
    n = len(profile)
    full = abs(angle - 360.0) < 1e-6
    ring = steps if full else steps + 1
    for i in range(ring):
        a = math.radians(angle) * i / steps
        for r, z in profile:
            verts.append((r * math.cos(a) * scale[0], r * math.sin(a) * scale[1], z * scale[2]))
    for i in range(steps):
        i2 = (i + 1) % ring if full else i + 1
        for j in range(n - 1):
            faces.append((i * n + j, i2 * n + j, i2 * n + j + 1, i * n + j + 1))
    ob = mesh_from("lathe", verts, faces)
    _set(ob, m, loc, rot)
    return smooth(ob)


def solidify(ob, t=0.04):
    md = ob.modifiers.new("solid", "SOLIDIFY")
    md.thickness = t
    md.offset = 0
    return ob


def extrude_outline(m, pts2d, depth=0.2, loc=(0, 0, 0), rot=(0, 0, 0), bev=0.03):
    """A flat shape from an outline (x, z points, counter-clockwise), extruded along y and bevelled."""
    bm = bmesh.new()
    vs = [bm.verts.new((x, 0, z)) for x, z in pts2d]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.y += depth
    for v in bm.verts:
        v.co.y -= depth / 2
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("ext")
    bm.to_mesh(me)
    bm.free()
    ob = _link(bpy.data.objects.new("ext", me))
    _set(ob, m, loc, rot)
    if bev:
        bevel(ob, bev, 3)
    return smooth(ob)


def join(obs, name="thing"):
    """Joins meshes (curves converted) into one object (its modifiers applied) - for a part that moves as one."""
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = name
    return ob


def group(obs, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    """Parents parts to an empty and places it."""
    e = bpy.data.objects.new("grp", None)
    _link(e)
    for ob in obs:
        ob.parent = e
    e.location = loc
    e.rotation_euler = [math.radians(a) for a in rot]
    e.scale = (scale, scale, scale)
    bpy.context.view_layer.update()
    return e


# --------------------------------------------------------------------------- the picture

def ground(size):
    """The picture's ground: a dark, slightly warm radial gradient."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    c = (size - 1) / 2.0
    d = np.sqrt((x - c) ** 2 + ((y - c * 0.9) * 1.05) ** 2) / (size * 0.72)
    d = np.clip(d, 0, 1)
    inner = np.array([58, 52, 45], np.float32)
    outer = np.array([20, 18, 17], np.float32)
    img = inner[None, None, :] * (1 - d[..., None] ** 1.3) + outer[None, None, :] * (d[..., None] ** 1.3)
    rng = np.random.default_rng(5)
    img += rng.normal(0, 1.4, img.shape)
    return img


def compose(render_path, out_path):
    im = Image.open(render_path).convert("RGBA")
    a = np.asarray(im).astype(np.float32) / 255.0
    alpha = a[..., 3]
    cover = float((alpha > 0.5).mean())
    ys, xs = np.nonzero(alpha > 0.5)
    if cover < MIN_COVER or len(xs) == 0:
        raise SystemExit("%s: the thing fills %.0f%% of the picture (at least %.0f%%)" % (out_path, cover * 100,
                                                                                         MIN_COVER * 100))
    edge = 1
    if xs.min() < edge or ys.min() < edge or xs.max() >= RENDER - edge or ys.max() >= RENDER - edge:
        raise SystemExit("%s: the thing touches the picture's edge" % out_path)
    bg = ground(RENDER)
    # a soft contact shadow, down and to the right of the thing
    sh = Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(RENDER * 0.025))
    sh = np.roll(np.roll(np.asarray(sh).astype(np.float32) / 255.0, int(RENDER * 0.02), 0), int(RENDER * 0.012), 1)
    bg *= (1.0 - 0.55 * sh[..., None])
    rgb = a[..., :3] * 255.0
    out = bg * (1 - alpha[..., None]) + rgb * alpha[..., None]
    # a quiet vignette
    y, x = np.mgrid[0:RENDER, 0:RENDER].astype(np.float32)
    c = (RENDER - 1) / 2.0
    v = 1.0 - 0.22 * np.clip(np.sqrt((x - c) ** 2 + (y - c) ** 2) / (RENDER * 0.7), 0, 1) ** 2
    out *= v[..., None]
    img = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGB")
    img = img.resize((SIZE, SIZE), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.0, 40, 2))
    img.save(out_path, optimize=True)
    return cover


def render(name, build, tmp, samples):
    reset(samples)
    view()
    build()
    fit_camera()
    sc = bpy.context.scene
    raw = os.path.join(tmp, name + "_raw.png")
    sc.render.filepath = raw
    bpy.ops.render.render(write_still=True)
    return compose(raw, os.path.join(OUT, name + ".png"))


# --------------------------------------------------------------------------- the catalogue (filled below)

ICONS = {}


def icon(*ids):
    def deco(fn):
        for i in ids:
            ICONS[i] = fn
        return fn
    return deco


from c5_icon_shapes import register  # noqa: E402  (the shapes live beside this file)

register(sys.modules[__name__])


def main(argv):
    only = None
    samples = SAMPLES
    tmp = os.path.join(ROOT, ".userdata", "c5_icons")
    for a in argv:
        if a.startswith("--only="):
            only = [s for s in a[7:].split(",") if s]
        elif a.startswith("--samples="):
            samples = int(a[10:])
        elif a.startswith("--tmp="):
            tmp = a[6:]
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(tmp, exist_ok=True)
    ids = sorted(ICONS) if only is None else only
    bad = []
    for rid in ids:
        name = rid.split(".", 1)[1]
        try:
            cover = render(name, lambda: ICONS[rid](rid), tmp, samples)
            print("%-34s %4.0f%%" % (rid, cover * 100), flush=True)
        except SystemExit as e:
            bad.append(str(e))
    if bad:
        raise SystemExit("refused:\n" + "\n".join(bad))


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main(sys.argv[1:])
