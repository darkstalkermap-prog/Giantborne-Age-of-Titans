"""C5: the still lifes of tools/c5_icons.py - one builder per picture (docs/systems/C5.md).

Archetypes (an ingot, a pelt, a helm, a pauldron, a cuirass, a bracer, a belt, a greave, a pendant on a cord, a maul...)
take their materials and a few extras, so every piece of a kind has the same outline and a set reads by its surface."""
import math


def register(k):
    icon, M, view = k.icon, k.M, k.view
    box, cyl, sphere, ico, torus, tube, lathe = k.box, k.cyl, k.sphere, k.ico, k.torus, k.curve_tube, k.lathe
    displace, subsurf, bevel, group, extrude, solidify = k.displace, k.subsurf, k.bevel, k.group, k.extrude_outline, k.solidify

    def ring(n, rx, rz, wob=0.0, f=5, ph=0.0):
        return [(math.cos(a) * rx * (1 + wob * math.sin(a * f + ph)), math.sin(a) * rz * (1 + wob * math.cos(a * (f - 1) + ph)))
                for a in [i * 2 * math.pi / n for i in range(n)]]

    def rock(m, r=0.6, loc=(0, 0, 0), scale=(1, 1, 1), rough=0.25, size=0.6, seed=1, rot=(0, 0, 0)):
        ob = ico(m, r, loc, rot, scale, sub=4)
        displace(ob, rough, size, seed=seed)
        k.smooth(ob)
        return ob

    def rivets(m, pts, r=0.045):
        return [sphere(m, r, p, scale=(1, 1, 0.7), seg=16) for p in pts]

    def link(m, loc=(0, 0, 0), rot=(0, 0, 0), R=0.32, r=0.09, stretch=1.5):
        return torus(m, R, r, loc, rot, scale=(stretch, 1, 1), maj=40, mino=14)

    def cord(m, top=(0, 0, 0.5), w=0.55, h=0.75, r=0.03):
        x, y, z = top
        return tube(m, [(x - w, y + 0.12, z + h), (x - w * 0.8, y + 0.05, z + h * 0.35), (x - 0.12, y, z),
                        (x + 0.12, y, z), (x + w * 0.8, y + 0.05, z + h * 0.35), (x + w, y + 0.12, z + h)], r)

    def worked(kind="pale_stone", tint=None):
        """Dressed stone: its scan's low places darkened (dirt in the tool marks and along the edges)."""
        base = tint or {"pale_stone": (146, 140, 128), "stone": (118, 110, 100)}[kind]
        return k.mat(kind + "_worked", base, rough=0.85, sc="stone", scale=1.3, bump=1.4, detail=0.55,
                     cavity=(58, 52, 44))

    def chisel(ob, s=0.03, seed=3, lv=2):
        """Chisel marks: shallow scoops over a surface (it is subdivided first so they show)."""
        subsurf(ob, lv)
        displace(ob, s, 0.2, kind="VORONOI", seed=seed)
        return ob

    def arc_pts(r, z, a0, a1, step, sx=1.0, sy=1.0):
        """Points every `step` degrees from a0 to a1 on a ring of radius r at height z (scaled sx, sy)."""
        out = []
        a = a0
        while a <= a1 + 1e-6:
            out.append((math.cos(math.radians(a)) * r * sx, math.sin(math.radians(a)) * r * sy, z))
            a += step
        return out

    def band(m, r, z, h=0.16, angle=360.0, rot=0.0, sx=1.0, sy=1.0, t=0.03):
        """A strap round a lathe-shaped piece: a short ring of radius r at height z."""
        b = lathe(m, [(r, z - h / 2), (r, z + h / 2)], steps=48, angle=angle, rot=(0, 0, rot), scale=(sx, sy, 1.0))
        solidify(b, t)
        return b

    def buckle(m, loc, s=1.0, rz=0.0):
        """A small square buckle on a strap."""
        return [box(m, (0.2 * s, 0.05 * s, 0.22 * s), loc=loc, rot=(0, 0, rz), bev=0.02),
                box(k.M("dark_iron", (24, 22, 20)), (0.1 * s, 0.07 * s, 0.12 * s), loc=loc, rot=(0, 0, rz), bev=0.01)]

    # ================================================================== materials (items)

    @icon("item.iron_ingot")
    def _(rid):
        ingot(M("iron"))

    def ingot(m, loc=(0, 0, 0), rot=(0, 0, -18), s=1.0):
        ob = box(m, (1.6 * s, 0.7 * s, 0.42 * s), loc=loc, rot=rot, bev=0.1 * s)
        for v in ob.data.vertices:
            if v.co.z > 0:
                v.co.x *= 0.82
                v.co.y *= 0.72
        return ob

    @icon("item.titan_iron")
    def _(rid):
        m = M("dark_iron", (66, 70, 82))
        ingot(m, (0, 0, 0), (0, 0, -18))
        ingot(m, (0.25, 0.3, 0.42), (0, 0, -8))
        ingot(m, (-0.35, 0.55, 0.0), (0, 0, -30), 0.9)

    @icon("item.quarry_iron")
    def _(rid):
        rock(M("stone", (118, 110, 100)), 0.7, scale=(1.2, 0.9, 0.8), rough=0.3, seed=2)
        for i, (x, z) in enumerate([(-0.3, 0.35), (0.25, 0.42), (0.45, 0.05), (-0.1, 0.55)]):
            rock(M("iron", (128, 120, 112)), 0.16, loc=(x, -0.42, z), scale=(1.3, 0.6, 0.8), rough=0.08, seed=5 + i)

    @icon("item.stoneback_slab")
    def _(rid):
        view(34)
        sl = box(worked("stone"), (1.8, 1.1, 0.34), rot=(0, 0, -16), bev=0.06)
        chisel(sl, 0.035, seed=6, lv=3)
        displace(sl, 0.06, 0.5)
        box(M("dark_iron"), (0.16, 1.16, 0.4), loc=(0.35, 0.1, 0.0), rot=(0, 0, -16), bev=0.03)
        box(M("dark_iron"), (0.16, 1.16, 0.4), loc=(-0.45, -0.12, 0.0), rot=(0, 0, -16), bev=0.03)

    def tool_lines(m, w, d, z, n, along="x"):
        """The tooled face of a dressed stone: n shallow parallel chisel lines over a top face w x d at height z."""
        out = []
        for i in range(n):
            t = ((i + 0.5) / n - 0.5) * 0.84
            if along == "x":
                out.append(box(m, (w * 0.8, 0.028, 0.014), loc=(0, t * d, z), bev=0.0))
            else:
                out.append(box(m, (0.028, d * 0.8, 0.014), loc=(t * w, 0, z), bev=0.0))
        return out

    @icon("item.warden_ashlar")
    def _(rid):
        view(30)
        b = box(worked(), (1.4, 0.9, 0.8), bev=0.06)
        chisel(b, 0.025, seed=4, lv=3)
        groove = M("pale_stone", (92, 86, 78))
        parts = [b] + tool_lines(groove, 1.4, 0.9, 0.405, 7)
        # the mason's mark on the front: a little arrow cut in
        parts += [box(groove, (0.04, 0.02, 0.36), loc=(0.2, -0.455, -0.05), bev=0.0),
                  box(groove, (0.04, 0.02, 0.2), loc=(0.14, -0.455, 0.07), rot=(0, 40, 0), bev=0.0),
                  box(groove, (0.04, 0.02, 0.2), loc=(0.26, -0.455, 0.07), rot=(0, -40, 0), bev=0.0)]
        group(parts, rot=(0, 0, -24))

    @icon("item.warden_keystone")
    def _(rid):
        view(12)
        ks = extrude(worked(), [(-0.75, 0.7), (-0.42, -0.7), (0.42, -0.7), (0.75, 0.7)], depth=0.8, bev=0.06)
        chisel(ks, 0.025, seed=5, lv=3)
        groove = M("pale_stone", (92, 86, 78))
        # a drafted margin round the front face and a ring carved in its middle
        parts = [ks, torus(groove, 0.2, 0.025, loc=(0, -0.405, 0.05), rot=(90, 0, 0))]
        parts += [box(groove, (1.2, 0.02, 0.03), loc=(0, -0.405, 0.58), bev=0.0),
                  box(groove, (0.7, 0.02, 0.03), loc=(0, -0.405, -0.58), bev=0.0)]
        group(parts, rot=(0, 0, -20))

    @icon("item.cairn_capstone")
    def _(rid):
        view(30)
        cap = box(worked("pale_stone", (150, 156, 160)), (1.9, 1.4, 0.42), rot=(0, 0, -12), bev=0.12)
        chisel(cap, 0.05, seed=3, lv=3)
        displace(cap, 0.08, 0.6, seed=8)
        # rime in the hollows of its top and a cairn stone still sitting on it
        rock(M("ice"), 0.34, loc=(0.35, -0.15, 0.22), scale=(1.5, 1, 0.3), rough=0.06, seed=4)
        rock(M("pale_stone", (124, 128, 130)), 0.3, loc=(-0.45, 0.1, 0.36), scale=(1.2, 1, 0.7), rough=0.15, seed=7)

    @icon("item.stoneback_heart_stone")
    def _(rid):
        rock(M("stone", (124, 112, 98)), 0.75, scale=(1, 0.9, 1.05), rough=0.25, seed=6)
        for i in range(5):
            a = i * 1.25
            ob = cyl(M("amber", (190, 150, 90)), 0.08, 0.4, r2=0.01, verts=6,
                     loc=(math.cos(a) * 0.2, -0.62, 0.1 + math.sin(a) * 0.2), rot=(80 + i * 6, 0, i * 30), bev=0)

    @icon("item.rimestone")
    def _(rid):
        rock(M("rimestone"), 0.62, scale=(1.15, 0.95, 0.9), rough=0.22, seed=9)
        rock(M("rimestone", (176, 190, 198)), 0.36, loc=(0.72, -0.2, -0.28), scale=(1, 0.9, 0.8), rough=0.12, seed=10)
        for i in range(4):
            cyl(M("ice"), 0.05, 0.22, r2=0.0, verts=6, loc=(-0.2 + i * 0.16, -0.55, 0.32 + (i % 2) * 0.1),
                rot=(70, 0, i * 25), bev=0)

    @icon("item.hoarfrost_shard")
    def _(rid):
        m = M("ice")
        a = cyl(m, r=0.34, depth=2.0, r2=0.03, verts=6, rot=(0, 18, 8), bev=0.0)
        b = cyl(m, r=0.2, depth=1.1, r2=0.02, verts=6, loc=(0.48, 0.1, -0.38), rot=(0, -34, 20), bev=0.0)
        c = cyl(m, r=0.16, depth=0.8, r2=0.02, verts=6, loc=(-0.42, 0.05, -0.55), rot=(0, 40, -10), bev=0.0)

    @icon("item.frostbound_heart")
    def _(rid):
        m = M("crystal")
        for i, (r, d, loc, rot) in enumerate([(0.34, 1.5, (0, 0, 0), (0, 0, 0)), (0.22, 1.0, (0.36, 0, -0.2), (0, -28, 0)),
                                              (0.2, 0.9, (-0.36, 0.05, -0.25), (0, 30, 0)),
                                              (0.16, 0.7, (0.1, -0.3, -0.35), (-30, 0, 0))]):
            ob = cyl(m, r, d, r2=0.02, verts=6, loc=loc, rot=rot, bev=0)
        rock(M("ice"), 0.45, loc=(0, 0.1, -0.7), scale=(1.4, 1, 0.5), rough=0.1, seed=11)

    @icon("item.cinder_heart")
    def _(rid):
        rock(M("ember"), 0.72, scale=(1, 0.9, 0.95), rough=0.2, seed=12)
        crust = M("slag")
        for i, (x, z, sd) in enumerate([(-0.35, 0.35, 13), (0.35, 0.3, 17), (-0.3, -0.35, 19), (0.3, -0.38, 23),
                                        (0.0, 0.05, 29)]):
            rock(crust, 0.42, loc=(x, -0.32, z), scale=(1.0, 0.55, 0.9), rough=0.22, seed=sd)

    @icon("item.cinder_slag")
    def _(rid):
        view(30)
        sl = box(M("slag"), (1.7, 1.1, 0.4), rot=(0, 0, -14), bev=0.12)
        subsurf(sl, 2)
        displace(sl, 0.2, 0.45)
        crack = box(M("ember"), (1.2, 0.06, 0.38), loc=(0.0, -0.1, 0.06), rot=(0, 0, -30), bev=0.02)
        displace(crack, 0.04, 0.3)

    @icon("item.cinder_horn", "item.ogre_tusk")
    def _(rid):
        view(20, 10)
        if rid == "item.ogre_tusk":
            m, tip = M("bone", (214, 200, 168)), M("bone", (170, 150, 120))
        else:
            m, tip = M("slag", (36, 32, 32)), M("ember")
        pts = [(-1.0, 0, -0.5), (-0.6, 0, 0.05), (0.0, 0, 0.45), (0.65, 0, 0.55), (1.05, 0, 0.3)]
        tube(m, pts, 0.32, taper=[1.0, 0.85, 0.6, 0.35, 0.05])
        tube(tip, pts[3:] + [(1.12, 0, 0.22)], 0.32, taper=[0.36, 0.06, 0.02])

    @icon("item.trophy_bone")
    def _(rid):
        view(30)
        m = M("bone")
        cyl(m, 0.17, 1.7, rot=(0, 90, -20), bev=0)
        for sx in (-1, 1):
            for dy in (-0.14, 0.14):
                sphere(m, 0.22, loc=(sx * 0.82 * math.cos(math.radians(20)), sx * -0.82 * math.sin(math.radians(20)) + dy, 0),
                       seg=24)
        for i in range(4):
            box(M("dark_wood", (60, 40, 30)), (0.03, 0.36, 0.08), loc=(-0.3 + i * 0.18, -0.1 + i * 0.06, 0.16),
                rot=(0, 0, -20), bev=0.0)

    @icon("item.warden_bark")
    def _(rid):
        view(40, 20)
        sh = lathe(M("bark"), [(1.0, -0.8), (1.02, 0.0), (1.0, 0.8)], steps=12, angle=110.0, rot=(0, 0, 200))
        solidify(sh, 0.16)
        subsurf(sh, 1)
        displace(sh, 0.08, 0.3)
        rock(M("moss"), 0.3, loc=(-0.2, -0.72, 0.4), scale=(1.4, 0.6, 0.5), rough=0.1, seed=14)

    @icon("item.warden_heartwood")
    def _(rid):
        view(26, 30)
        log = cyl(M("bark", (86, 66, 50)), 0.7, 1.4, rot=(0, 90, -10), bev=0.02, verts=40)
        displace(log, 0.03, 0.2)
        face = cyl(M("dark_wood", (112, 70, 42)), 0.64, 0.04, loc=(0.71 * math.cos(math.radians(-10)),
                   0.71 * math.sin(math.radians(-10)), 0), rot=(0, 90, -10), bev=0.0, verts=40)
        rock(M("amber"), 0.13, loc=(0.75, -0.15, 0.25), scale=(1, 1, 1), rough=0.03, seed=15)

    @icon("item.amber_sap")
    def _(rid):
        rock(M("amber"), 0.6, scale=(1.2, 0.9, 0.8), rough=0.12, seed=16)
        rock(M("amber", (190, 110, 30)), 0.3, loc=(0.75, -0.15, -0.25), rough=0.06, seed=17)

    @icon("item.troll_tallow")
    def _(rid):
        view(30)
        b = box(M("tallow"), (1.1, 0.8, 0.6), rot=(0, 0, -20), bev=0.18)
        subsurf(b, 2)
        displace(b, 0.08, 0.5)
        cloth = box(M("cloth", (110, 96, 74)), (1.7, 1.3, 0.05), loc=(0, 0, -0.33), rot=(0, 0, -8), bev=0.02)
        subsurf(cloth, 2)
        displace(cloth, 0.1, 0.4)

    @icon("item.wood_scrap")
    def _(rid):
        view(32)
        for i, (x, y, z, rz, l) in enumerate([(0, 0, 0, -20, 1.9), (0.1, 0.35, 0.16, -5, 1.6), (-0.2, -0.3, 0.3, -35, 1.4)]):
            p = box(M("wood", (126 - i * 8, 92, 60)), (l, 0.34, 0.12), loc=(x, y, z), rot=(0, 0, rz), bev=0.02)
            displace(p, 0.04, 0.2)

    @icon("item.hide", "item.ogre_hide")
    def _(rid):
        # a pelt laid out flat, seen from above: body, four legs, neck and a short tail, its fur edge a shade lighter
        view(58, 18)
        ogre = rid == "item.ogre_hide"
        tint = (112, 120, 92) if ogre else (116, 86, 58)
        half = [(0.0, 1.35), (-0.22, 1.28), (-0.3, 1.02), (-0.62, 0.98), (-1.05, 1.12), (-1.18, 0.92), (-0.78, 0.66),
                (-0.62, 0.25), (-0.6, -0.3), (-0.74, -0.6), (-1.14, -0.8), (-1.08, -1.02), (-0.62, -0.92),
                (-0.3, -1.02), (-0.12, -1.3), (0.0, -1.55)]
        outline = half + [(-x, z) for x, z in reversed(half[1:-1])]
        pelt = extrude(M("hide", tint), outline, depth=0.06, bev=0.02)
        subsurf(pelt, 2)
        displace(pelt, 0.12, 0.45, seed=3)
        edge = [(x * 0.97, -0.05, z * 0.97) for x, z in outline]
        rim = tube(M("hide", tuple(min(255, int(c * 1.35)) for c in tint)), edge, 0.08, res=6)
        rim.data.splines[0].use_cyclic_u = True
        rim = k.join([rim], "rim")
        displace(rim, 0.07, 0.06, seed=5)
        # the darker fur down the back
        back = extrude(M("hide", tuple(int(c * 0.74) for c in tint)), [(x * 0.5, z * 0.78) for x, z in
                       [(0.0, 1.2), (-0.5, 0.75), (-0.62, 0.0), (-0.55, -0.75), (0.0, -1.2), (0.55, -0.75), (0.62, 0.0),
                        (0.5, 0.75)]], depth=0.03, loc=(0, -0.03, 0), bev=0.01)
        subsurf(back, 2)
        displace(back, 0.06, 0.45, seed=3)
        group([pelt, rim, back], rot=(-90, 0, -22))

    @icon("item.gate_iron")
    def _(rid):
        view(30)
        b = box(M("dark_iron"), (2.1, 0.42, 0.1), rot=(0, 0, -16), bev=0.02)
        bend = b.modifiers.new("bend", "SIMPLE_DEFORM")
        bend.deform_method = "BEND"
        bend.angle = math.radians(70)
        bend.deform_axis = "Y"
        displace(b, 0.02, 0.2)
        for x in (-0.7, 0.0, 0.7):
            sphere(M("iron"), 0.07, loc=(x * math.cos(math.radians(16)), -x * math.sin(math.radians(16)) - 0.05,
                                         0.08 - 0.12 * abs(x)), scale=(1, 1, 0.6), seg=16)

    @icon("item.fetter_iron", "item.chain_links")
    def _(rid):
        view(36, 20)
        big = rid == "item.fetter_iron"
        m = M("dark_iron") if big else M("iron", (100, 98, 94))
        s = 1.0 if big else 0.8
        link(m, (-0.55 * s, 0, 0), (0, 0, 0), 0.36 * s, (0.12 if big else 0.08) * s)
        link(m, (0.0, 0, 0.0), (90, 0, 0), 0.36 * s, (0.12 if big else 0.08) * s)
        link(m, (0.55 * s, 0, 0), (0, 0, 0), 0.36 * s, (0.12 if big else 0.08) * s)

    @icon("item.drowned_bronze", "item.hollow_gilt")
    def _(rid):
        view(36, 24)
        m = M("verdigris") if rid == "item.drowned_bronze" else M("gilt", (150, 118, 64))
        sh = lathe(m, [(1.0, -0.7), (1.05, 0.0), (1.0, 0.7)], steps=14, angle=95.0, rot=(0, 0, 222))
        solidify(sh, 0.07)
        subsurf(sh, 1)
        displace(sh, 0.03, 0.4)
        rv = M("dark_iron") if rid == "item.hollow_gilt" else M("bronze", (110, 80, 50))
        for a in (232, 260, 290):
            for z in (-0.5, 0.5):
                sphere(rv, 0.05, loc=(math.cos(math.radians(a)) * 1.06, math.sin(math.radians(a)) * 1.06, z), seg=12)

    @icon("item.storm_tine")
    def _(rid):
        view(16, 10)
        m = M("verdigris", (108, 150, 126))
        tube(m, [(0, 0, -1.0), (0, 0, -0.2), (0, 0, 0.3)], 0.12, taper=[1, 1, 0.9])
        tube(m, [(0, 0, 0.25), (-0.25, 0, 0.6), (-0.4, 0, 1.0)], 0.1, taper=[1, 0.6, 0.05])
        tube(m, [(0, 0, 0.25), (0.25, 0, 0.6), (0.42, 0, 1.0)], 0.1, taper=[1, 0.6, 0.05])

    @icon("item.drowned_copper")
    def _(rid):
        view(36)
        m = M("copper")
        pts = []
        for i in range(70):
            a = i * 0.45
            pts.append((math.cos(a) * 0.62, math.sin(a) * 0.62 * 0.8, -0.15 + i * 0.0045))
        tube(m, pts, 0.045, res=8)
        torus(M("verdigris"), 0.28, 0.07, loc=(0.85, -0.35, -0.12), rot=(80, 0, 20))
        box(M("verdigris"), (0.5, 0.2, 0.08), loc=(-0.75, -0.45, -0.18), rot=(0, 0, 30), bev=0.03)

    @icon("item.stormcaller_lodestone")
    def _(rid):
        rock(M("dark_stone"), 0.7, scale=(0.9, 0.85, 1.1), rough=0.2, seed=18)
        for z in (-0.35, 0.0, 0.35):
            torus(M("copper"), 0.66 * math.sqrt(1 - (z / 0.85) ** 2), 0.035, loc=(0, 0, z), scale=(0.95, 0.9, 1))

    @icon("item.hollow_crown")
    def _(rid):
        view(14, 20)
        m = M("gilt", (138, 118, 80))
        cyl(m, 0.24, 1.9, r2=0.0, verts=4, rot=(0, 12, 45), bev=0)
        box(M("dark_iron"), (0.62, 0.62, 0.22), loc=(0.17, 0, -0.85), rot=(0, 12, 45), bev=0.03)

    @icon("item.ogre_crown_iron", "item.barrow_arm_ring", "item.harrok_oath")
    def _(rid):
        view(42)
        m = {"item.ogre_crown_iron": M("dark_iron", (80, 76, 72)), "item.barrow_arm_ring": M("dark_iron", (66, 60, 52)),
             "item.harrok_oath": M("bronze")}[rid]
        R = 0.95 if rid == "item.ogre_crown_iron" else 0.75
        band = torus(m, R, 0.16, scale=(1, 1, 1.6), maj=56)
        if rid == "item.ogre_crown_iron":
            for a in range(0, 360, 45):
                box(M("dark_iron", (60, 58, 56)), (0.18, 0.16, 0.18),
                    loc=(math.cos(math.radians(a)) * R, math.sin(math.radians(a)) * R, 0.2), rot=(0, 0, a), bev=0.03)
        else:
            for a in range(0, 360, 30):
                sphere(M("gilt") if rid == "item.harrok_oath" else m, 0.06,
                       loc=(math.cos(math.radians(a)) * (R + 0.15), math.sin(math.radians(a)) * (R + 0.15), 0), seg=12)

    @icon("item.kings_bell_bronze")
    def _(rid):
        view(22, 30)
        bell = lathe(M("bronze", (136, 98, 56)), [(0.3, 1.0), (0.5, 0.85), (0.62, 0.3), (0.75, -0.3), (0.95, -0.7),
                                                   (0.98, -0.8)], steps=20, angle=200.0, rot=(0, 0, 250))
        solidify(bell, 0.08)
        subsurf(bell, 1)

    @icon("item.oath_knot")
    def _(rid):
        view(30)
        m = M("dark_iron", (60, 58, 58))
        for i in range(6):
            a = i * math.pi / 3
            link(m, (math.cos(a) * 0.55, math.sin(a) * 0.55 * 0.3, math.sin(a) * 0.5), (90 * (i % 2), 0, math.degrees(a)),
                 0.26, 0.075)

    @icon("item.heir_torc")
    def _(rid):
        view(40)
        pts = [(math.cos(a) * 0.85, math.sin(a) * 0.85, 0) for a in [math.radians(40 + i * 10) for i in range(29)]]
        tube(M("dark_iron"), pts, 0.11)
        tube(M("gilt"), pts, 0.06)
        for a in (40, 320):
            sphere(M("gilt"), 0.17, loc=(math.cos(math.radians(a)) * 0.85, math.sin(math.radians(a)) * 0.85, 0), seg=24)

    @icon("item.supply_cache")
    def _(rid):
        sack = sphere(M("cloth", (132, 112, 82)), 0.8, scale=(1, 0.9, 1.05))
        displace(sack, 0.12, 0.6)
        cyl(M("cloth", (120, 100, 72)), 0.22, 0.5, loc=(0, 0, 0.95), r2=0.14, bev=0)
        torus(M("leather", (80, 60, 40)), 0.22, 0.05, loc=(0, 0, 0.82))

    @icon("item.brannock_banner")
    def _(rid):
        view(14, 18)
        cyl(M("dark_wood"), 0.05, 2.2, rot=(0, 90, 0), loc=(0, 0, 0.95), bev=0)
        cl = box(M("cloth", (60, 104, 64)), (1.6, 0.04, 1.8), loc=(0, 0, 0.0), bev=0.01)
        subsurf(cl, 2)
        displace(cl, 0.12, 0.5)
        box(M("cloth", (196, 168, 96)), (1.6, 0.05, 0.16), loc=(0, -0.01, 0.62), bev=0.01)
        sym = torus(M("cloth", (220, 206, 170)), 0.32, 0.06, loc=(0, -0.04, -0.05), rot=(90, 0, 0))
        sphere(M("gilt"), 0.09, loc=(1.12, 0, 0.95), seg=16)
        sphere(M("gilt"), 0.09, loc=(-1.12, 0, 0.95), seg=16)

    @icon("item.crown_first_king")
    def _(rid):
        view(30)
        m = M("dark_iron", (84, 80, 76))
        torus(m, 0.85, 0.13, scale=(1, 1, 1.8))
        for a in range(0, 360, 60):
            cyl(m, 0.1, 0.5, r2=0.0, verts=8, loc=(math.cos(math.radians(a)) * 0.85, math.sin(math.radians(a)) * 0.85, 0.42),
                bev=0)

    @icon("item.first_king_epitaph")
    def _(rid):
        view(18)
        t = box(M("dark_stone", (96, 100, 106)), (1.2, 0.2, 1.7), rot=(0, 0, -18), bev=0.04)
        displace(t, 0.02, 0.3)
        for i in range(5):
            box(M("dark_stone", (52, 54, 58)), (0.8 - (i % 2) * 0.2, 0.05, 0.05),
                loc=(0.02, -0.11, 0.55 - i * 0.26), rot=(0, 0, -18), bev=0)

    @icon("item.kings_annals")
    def _(rid):
        view(28)
        box(M("leather", (110, 44, 40)), (1.4, 1.8, 0.4), rot=(0, 0, -20), bev=0.05)
        box(M("paper"), (1.32, 1.7, 0.3), loc=(0.06, 0, 0), rot=(0, 0, -20), bev=0.01)
        box(M("gilt"), (0.1, 1.82, 0.42), loc=(-0.5, 0.18, 0), rot=(0, 0, -20), bev=0.01)

    # ================================================================== armour archetypes

    def helm(dome_m, trim_m, kind="nasal", extra=None, stone=False):
        view(10, 26)
        prof = {"nasal": [(0.0, 1.05), (0.3, 1.0), (0.58, 0.86), (0.78, 0.6), (0.86, 0.25), (0.88, -0.2)],
                "great": [(0.0, 1.0), (0.42, 0.97), (0.72, 0.84), (0.86, 0.55), (0.9, 0.0), (0.9, -0.85)],
                "round": [(0.0, 0.95), (0.4, 0.9), (0.7, 0.72), (0.85, 0.4), (0.88, 0.0), (0.88, -0.3)],
                "hood": [(0.0, 1.1), (0.4, 1.05), (0.75, 0.8), (0.95, 0.3), (1.0, -0.4), (1.05, -0.8)]}[kind]
        dome = lathe(dome_m, prof, steps=48)
        solidify(dome, 0.06)
        subsurf(dome, 1)
        parts = [dome]
        if kind == "hood":
            displace(dome, 0.06, 0.4)
            return parts
        parts.append(torus(trim_m, 0.89, 0.06, loc=(0, 0, prof[-1][1] + 0.05), scale=(1, 1, 0.9)))
        if stone:
            chisel(dome, 0.05, seed=2)
            parts.append(torus(trim_m, 0.9, 0.06, loc=(0, 0, prof[-2][1] + 0.1), scale=(1, 1, 0.9)))
            rivets(k.M("iron", (150, 146, 140)), arc_pts(0.95, prof[-1][1] + 0.05, 200, 340, 20) +
                   arc_pts(0.96, prof[-2][1] + 0.1, 200, 340, 20), r=0.05)
        if kind == "nasal":
            parts.append(box(trim_m, (0.16, 0.1, 0.7), loc=(0, -0.9, -0.38), bev=0.03))
        if kind == "great":
            slit = box(k.M("dark_iron", (20, 18, 18)), (1.1, 0.4, 0.08), loc=(0, -0.78, 0.15), bev=0.0)
            parts.append(slit)
            parts.append(box(trim_m, (0.12, 0.25, 1.6), loc=(0, -0.82, -0.05), bev=0.02))
        return parts

    def crown(m, points, n=8, h=0.6, R=0.86, tilt=0.0, point_m=None):
        out = []
        for i in range(n):
            a = math.radians(i * 360 / n + 90)
            out.append(cyl(point_m or m, 0.12, h, r2=0.0, verts=points,
                           loc=(math.cos(a) * R, math.sin(a) * R, 0.75 + h / 2), rot=(0, 0, 0), bev=0))
        return out

    def horns(m, s=1.0):
        out = []
        for sx in (-1, 1):
            out.append(tube(m, [(sx * 0.7, 0, 0.5), (sx * 1.1, 0, 0.75), (sx * 1.3, 0, 1.2), (sx * 1.2, 0, 1.6)], 0.2 * s,
                            taper=[1, 0.8, 0.45, 0.05]))
        return out

    def pauldron(main_m, edge_m, lames=3, fur=None, stone=False):
        view(18, 32)
        out = []
        for i in range(lames):
            r = 1.0 - i * 0.12
            sh = lathe(main_m, [(0.0, r), (r * 0.6, r * 0.82), (r * 0.92, r * 0.4), (r, 0.0)], steps=36, angle=180.0,
                       loc=(0, 0, -i * 0.32), rot=(0, 0, 180), scale=(1.25, 1.0, 0.8))
            solidify(sh, 0.06)
            if stone:
                chisel(sh, 0.055, seed=i + 1)
            out.append(sh)
            lo, hi = (-0.08, 0.05) if stone else (-0.02, 0.02)
            out.append(lathe(edge_m, [(r * 1.0, lo), (r * 1.03, hi)], steps=36, angle=180.0, loc=(0, 0, -i * 0.32),
                             rot=(0, 0, 180), scale=(1.25, 1.0, 0.8)))
            solidify(out[-1], 0.06)
            if stone:
                rivets(k.M("iron", (150, 146, 140)), [(x, y, z - i * 0.32 - 0.01) for x, y, z in
                                                      arc_pts(r * 1.06, 0.0, 196, 344, 21, 1.25, 1.0)], r=0.045)
        if stone:
            # a leather strap down the front, buckled
            st = lathe(k.M("leather", (84, 60, 40)), [(0.0, 1.04), (0.62, 0.86), (0.96, 0.43), (1.05, 0.0), (0.93, -0.38),
                                                      (0.81, -0.8)], steps=2, angle=10.0, rot=(0, 0, 238),
                       scale=(1.25, 1.0, 0.8))
            solidify(st, 0.03)
            a = math.radians(243)
            buckle(k.M("iron", (140, 136, 130)), (math.cos(a) * 1.0 * 1.25, math.sin(a) * 1.0, 0.33), rz=-25)
        if fur is not None:
            f = torus(fur, 0.95, 0.24, loc=(0, 0.1, 0.62), scale=(1.25, 0.9, 0.5), rot=(0, 0, 0))
            displace(f, 0.06, 0.2)
        return out

    def mantle(main_m, edge_m, hood=False):
        view(16, 26)
        sh = lathe(main_m, [(0.35, 0.9), (0.7, 0.75), (1.1, 0.35), (1.3, -0.4), (1.35, -0.9)], steps=36, angle=240.0,
                   rot=(0, 0, 150), scale=(1.1, 0.8, 1.0))
        solidify(sh, 0.08)
        subsurf(sh, 1)
        displace(sh, 0.06, 0.4)
        torus(edge_m, 0.4, 0.14, loc=(0, 0, 0.9), scale=(1.2, 0.95, 0.7))
        if hood:
            h = lathe(main_m, [(0.0, 1.7), (0.35, 1.6), (0.52, 1.3), (0.55, 0.9)], steps=36, angle=360.0,
                      loc=(0, 0.12, 0))
            solidify(h, 0.06)
            displace(h, 0.05, 0.3)
        return sh

    def cuirass(main_m, trim_m, plates=None, mail=False, stone=False):
        view(12, 26)
        prof = [(0.62, 1.05), (0.95, 0.9), (1.05, 0.55), (0.98, 0.1), (0.86, -0.4), (0.9, -0.8), (0.95, -0.95)]
        sh = lathe(main_m, prof, steps=40, angle=200.0, rot=(0, 0, 170), scale=(1.0, 0.62, 1.0))
        solidify(sh, 0.07)
        if stone:
            chisel(sh, 0.05, seed=4)
            iron = k.M("iron", (150, 146, 140))
            rivets(iron, arc_pts(0.67, 1.0, 196, 344, 21, 1.0, 0.62) + arc_pts(1.0, -0.98, 192, 348, 17, 1.0, 0.62),
                   r=0.045)
        else:
            subsurf(sh, 1)
        if mail:
            displace(sh, 0.025, 0.05, kind="VORONOI")
        lathe(trim_m, [(0.62, 1.04), (0.66, 1.1)], steps=40, angle=200.0, rot=(0, 0, 170), scale=(1.0, 0.62, 1.0))
        lathe(trim_m, [(0.95, -0.96), (0.97, -1.02)], steps=40, angle=200.0, rot=(0, 0, 170), scale=(1.0, 0.62, 1.0))
        # a ridge down the middle
        tube(trim_m, [(0, -0.66, 0.95), (0, -0.67, 0.4), (0, -0.6, -0.3), (0, -0.58, -0.9)], 0.05)
        if plates:
            plates()
        return sh

    def bracer(main_m, trim_m, studs=None, fur=None, stone=False):
        view(14, 30)
        out = [lathe(main_m, [(0.42, -1.0), (0.46, -0.4), (0.56, 0.4), (0.6, 1.0)], steps=40)]
        solidify(out[0], 0.08)
        if stone:
            chisel(out[0], 0.05, seed=5)
            iron = k.M("iron", (150, 146, 140))
            out.append(band(k.M("leather", (84, 60, 40)), 0.5, -0.5, 0.2))
            out += buckle(iron, (0, -0.53, -0.5))
            out += rivets(iron, arc_pts(0.66, 0.95, 0, 330, 30) + arc_pts(0.48, -0.95, 0, 330, 30), r=0.045)
        out.append(torus(trim_m, 0.43, 0.06, loc=(0, 0, -0.95)))
        out.append(torus(trim_m, 0.61, 0.06, loc=(0, 0, 0.95)))
        out.append(torus(trim_m, 0.52, 0.045, loc=(0, 0, 0.1)))
        if fur is not None:
            f = torus(fur, 0.62, 0.16, loc=(0, 0, 1.0))
            displace(f, 0.05, 0.2)
            out.append(f)
        group(out, rot=(0, -64, 20))
        return out[0]

    def belt(main_m, buckle_m, kilt=None, tassets=None, stone=False):
        view(18, 22)
        band = lathe(main_m, [(0.95, -0.18), (0.97, 0.0), (0.95, 0.18)], steps=56, scale=(1.0, 0.7, 1.0))
        solidify(band, 0.06)
        box(buckle_m, (0.42, 0.1, 0.42), loc=(0, -0.72, 0), bev=0.04)
        box(k.M("dark_iron", (30, 28, 26)), (0.24, 0.12, 0.24), loc=(0, -0.73, 0), bev=0.02)
        if kilt is not None:
            sk = lathe(kilt, [(0.95, -0.2), (1.05, -0.7), (1.18, -1.3)], steps=40, angle=220.0, rot=(0, 0, 160),
                       scale=(1.0, 0.72, 1.0))
            solidify(sk, 0.05)
            displace(sk, 0.05, 0.3)
        if tassets is not None:
            for i, a in enumerate((230, 270, 310)):
                t = box(tassets, (0.5, 0.06, 0.85), loc=(math.cos(math.radians(a)) * 0.98, math.sin(math.radians(a)) * 0.7,
                                                         -0.62), rot=(-8, 0, a - 270), bev=0.03)
                if stone:
                    chisel(t, 0.02, seed=6 + i, lv=3)
                    x, y = math.cos(math.radians(a)) * 1.02, math.sin(math.radians(a)) * 0.74
                    ux = math.cos(math.radians(a - 270)) * 0.15
                    uy = math.sin(math.radians(a - 270)) * 0.15
                    rivets(k.M("iron", (150, 146, 140)), [(x - ux, y - uy, -0.3), (x + ux, y + uy, -0.3)], r=0.045)
        return band

    def greave(main_m, trim_m, knee_m=None, stone=False):
        view(10, 30)
        g = lathe(main_m, [(0.5, -1.3), (0.44, -0.9), (0.5, -0.2), (0.58, 0.4), (0.55, 0.9), (0.5, 1.1)], steps=40,
                  angle=210.0, rot=(0, 0, 165), scale=(1, 0.8, 1))
        solidify(g, 0.07)
        if stone:
            chisel(g, 0.05, seed=7)
            iron = k.M("iron", (150, 146, 140))
            for z, r in ((-0.6, 0.48), (0.25, 0.57)):
                band(k.M("leather", (84, 60, 40)), r + 0.05, z, 0.18, angle=210.0, rot=165.0, sy=0.8)
                buckle(iron, (0, -(r + 0.07) * 0.8, z))
            rivets(iron, arc_pts(0.55, -1.25, 200, 340, 28, 1.0, 0.8), r=0.045)
        else:
            subsurf(g, 1)
        knee = sphere(knee_m or trim_m, 0.42, loc=(0, -0.38, 0.95), scale=(1, 0.7, 0.85))
        lathe(trim_m, [(0.5, -1.29), (0.53, -1.22)], steps=40, angle=210.0, rot=(0, 0, 165), scale=(1, 0.8, 1))
        return g

    def pendant(stone, cord_m, setting=None):
        view(20, 18)
        cord(cord_m, top=(0, 0, 0.6), w=0.2, h=0.2, r=0.035)
        if setting is not None:
            torus(setting, 0.12, 0.04, loc=(0, 0, 0.64), rot=(90, 0, 0))
        stone()

    # ------------------------------------------------------------------ the sets

    SET_MATS = {
        "hide": lambda: (M("hide"), M("leather")),
        "iron": lambda: (M("iron"), M("dark_iron")),
        "quarry": lambda: (M("stone"), M("dark_iron")),
        "kingsfall": lambda: (M("leather", (96, 92, 66)), M("bronze")),
        "warden": lambda: (M("bark"), M("moss")),
        "bastion": lambda: (M("pale_stone"), M("dark_iron")),
        "frostbound": lambda: (M("ice"), M("pale_stone", (140, 150, 156))),
        "storm": lambda: (M("verdigris"), M("bronze")),
        "fetter": lambda: (M("dark_iron"), M("bone")),
        "hollow": lambda: (M("gilt", (150, 120, 70)), M("dark_iron")),
        "cinder": lambda: (M("slag"), M("ember")),
    }

    def armour(rid, fn):
        icon(rid)(fn)

    # helms
    armour("armour.hide_hooded_mantle", lambda rid: mantle(M("hide"), M("hide", (120, 96, 70)), hood=True))
    armour("armour.iron_nasal_helm", lambda rid: helm(M("iron"), M("dark_iron"), "nasal"))

    def _kingsfall_helm(rid):
        helm(M("dark_iron", (78, 74, 70)), M("bronze"), "round")
        crown(M("dark_iron", (70, 66, 62)), 4, n=8, h=0.32, R=0.8)
    armour("armour.kingsfall_helm", _kingsfall_helm)

    def _bastion_helm(rid):
        helm(worked(), M("dark_iron"), "great", stone=True)
    armour("armour.bastion_helm", _bastion_helm)

    def _frost_crown(rid):
        helm(M("pale_stone", (138, 148, 156)), M("ice"), "round")
        crown(M("ice"), 6, n=7, h=0.75, R=0.82)
    armour("armour.frostbound_crown", _frost_crown)

    def _storm_crown(rid):
        helm(M("verdigris"), M("bronze"), "round")
        crown(M("copper"), 3, n=5, h=0.7, R=0.82)
    armour("armour.storm_crown", _storm_crown)

    def _fetter_helm(rid):
        helm(M("dark_iron"), M("bone"), "nasal")
        horns(M("bone"), 0.9)
    armour("armour.fetter_helm", _fetter_helm)

    def _hollow_helm(rid):
        helm(M("gilt", (150, 120, 70)), M("dark_iron"), "great")
        crown(M("gilt", (130, 108, 70)), 4, n=6, h=0.55, R=0.8)
    armour("armour.hollow_helm", _hollow_helm)

    def _cinder_helm(rid):
        helm(M("slag"), M("ember"), "round")
        horns(M("slag", (34, 30, 30)), 1.1)
    armour("armour.cinder_helm", _cinder_helm)

    # shoulders
    armour("armour.quarry_pauldrons", lambda rid: pauldron(worked("stone"), M("dark_iron"), stone=True))
    armour("armour.bastion_pauldrons", lambda rid: pauldron(worked(), M("dark_iron"), stone=True))
    armour("armour.frostbound_pauldrons", lambda rid: pauldron(M("ice"), M("pale_stone", (140, 150, 156)), fur=M("hide", (170, 166, 156))))
    armour("armour.storm_pauldrons", lambda rid: pauldron(M("verdigris"), M("bronze")))
    armour("armour.fetter_spaulders", lambda rid: pauldron(M("bone"), M("dark_iron"), lames=2, fur=M("hide", (90, 74, 58))))
    armour("armour.hollow_pauldrons", lambda rid: pauldron(M("gilt", (150, 120, 70)), M("dark_iron")))
    armour("armour.cinder_pauldrons", lambda rid: pauldron(M("slag"), M("ember")))
    armour("armour.warden_mantle", lambda rid: mantle(M("bark"), M("moss")))

    # chest
    armour("armour.iron_hauberk", lambda rid: cuirass(M("iron", (104, 102, 100)), M("leather"), mail=True))
    armour("armour.kingsfall_cuirass", lambda rid: cuirass(M("leather", (96, 92, 66)), M("bronze"),
           plates=lambda: lathe(M("bronze"), [(0.86, 0.5), (0.95, 0.1), (0.9, -0.2)], steps=24, angle=90.0,
                                rot=(0, 0, 225), scale=(1.05, 0.68, 1.0))))
    armour("armour.bastion_cuirass", lambda rid: cuirass(worked(), M("dark_iron"), stone=True))
    armour("armour.frostbound_cuirass", lambda rid: cuirass(M("ice"), M("pale_stone", (140, 150, 156)),
           plates=lambda: ico(M("crystal"), 0.2, loc=(0, -0.7, 0.45), scale=(1, 0.6, 1.3), sub=1)))
    armour("armour.storm_cuirass", lambda rid: cuirass(M("verdigris"), M("bronze")))
    armour("armour.fetter_harness", lambda rid: cuirass(M("leather", (70, 54, 42)), M("dark_iron"),
           plates=lambda: [link(M("dark_iron"), (x, -0.68, z), (90, 0, 0), 0.16, 0.05) for x, z in
                           ((-0.4, 0.5), (0.0, 0.2), (0.4, -0.1))]))
    armour("armour.hollow_cuirass", lambda rid: cuirass(M("gilt", (150, 120, 70)), M("dark_iron")))
    armour("armour.cinder_coat", lambda rid: cuirass(M("slag"), M("ember"),
           plates=lambda: displace(box(M("ember"), (0.8, 0.05, 0.06), loc=(0.1, -0.66, 0.1), rot=(0, 30, 0), bev=0), 0.03, 0.3)))

    # arms
    armour("armour.hide_bracers", lambda rid: bracer(M("hide"), M("leather")))
    armour("armour.quarry_bracers", lambda rid: bracer(worked("stone"), M("dark_iron"), stone=True))
    armour("armour.kingsfall_bracers", lambda rid: bracer(M("leather", (96, 92, 66)), M("bronze")))
    armour("armour.warden_bracers", lambda rid: displace(bracer(M("bark"), M("moss")), 0.04, 0.3))
    armour("armour.bastion_bracers", lambda rid: bracer(worked(), M("dark_iron"), stone=True))
    armour("armour.frostbound_bracers", lambda rid: bracer(M("ice"), M("pale_stone", (140, 150, 156))))
    armour("armour.storm_bracers", lambda rid: bracer(M("verdigris"), M("bronze")))
    armour("armour.fetter_vambraces", lambda rid: bracer(M("dark_iron"), M("bone")))
    armour("armour.hollow_vambraces", lambda rid: bracer(M("gilt", (150, 120, 70)), M("dark_iron")))
    armour("armour.cinder_vambraces", lambda rid: bracer(M("slag"), M("ember")))

    # waist
    armour("armour.hide_kilt", lambda rid: belt(M("leather"), M("iron"), kilt=M("hide")))
    armour("armour.iron_war_belt", lambda rid: belt(M("leather", (84, 58, 38)), M("iron")))
    armour("armour.kingsfall_tassets", lambda rid: belt(M("leather", (96, 92, 66)), M("bronze"), tassets=M("leather", (96, 92, 66))))
    armour("armour.bastion_girdle", lambda rid: belt(M("dark_iron"), M("pale_stone"), tassets=worked(), stone=True))
    armour("armour.frostbound_girdle", lambda rid: belt(M("pale_stone", (140, 150, 156)), M("ice"), tassets=M("ice")))
    armour("armour.storm_girdle", lambda rid: belt(M("leather", (70, 60, 46)), M("verdigris"), tassets=M("verdigris")))

    # legs
    armour("armour.iron_greaves", lambda rid: greave(M("iron"), M("dark_iron")))
    armour("armour.quarry_greaves", lambda rid: greave(worked("stone"), M("dark_iron"), stone=True))
    armour("armour.warden_greaves", lambda rid: displace(greave(M("bark"), M("moss")), 0.04, 0.3))
    armour("armour.bastion_greaves", lambda rid: greave(worked(), M("dark_iron"), stone=True))
    armour("armour.frostbound_greaves", lambda rid: greave(M("ice"), M("pale_stone", (140, 150, 156))))
    armour("armour.storm_greaves", lambda rid: greave(M("verdigris"), M("bronze")))
    armour("armour.fetter_greaves", lambda rid: greave(M("dark_iron"), M("leather", (70, 54, 42)), M("bone")))
    armour("armour.hollow_greaves", lambda rid: greave(M("gilt", (150, 120, 70)), M("dark_iron")))
    armour("armour.cinder_greaves", lambda rid: greave(M("slag"), M("ember"), M("slag", (34, 30, 30))))

    # trinkets: the sets' keepsakes
    gold_cord = lambda: M("leather", (70, 50, 34))
    armour("armour.quarry_heart_stone", lambda rid: pendant(lambda: rock(M("stone", (124, 112, 98)), 0.45, scale=(1, 0.7, 1.1),
           rough=0.15, seed=6), M("dark_iron"), M("dark_iron")))
    armour("armour.warden_heart", lambda rid: pendant(lambda: (cyl(M("dark_wood", (112, 70, 42)), 0.48, 0.18, rot=(90, 0, 0),
           verts=40), rock(M("amber"), 0.16, loc=(0, -0.12, 0.0), rough=0.03, seed=15)), gold_cord()))
    armour("armour.bastion_keystone", lambda rid: pendant(lambda: (chisel(extrude(worked(), [(-0.5, 0.45), (-0.29, -0.55),
           (0.29, -0.55), (0.5, 0.45)], depth=0.3, bev=0.04), 0.02, seed=8, lv=3), torus(M("pale_stone", (92, 86, 78)), 0.13,
           0.025, loc=(0, -0.155, 0.0), rot=(90, 0, 0))), M("dark_iron")))
    armour("armour.frostbound_heart", lambda rid: pendant(lambda: [cyl(M("crystal"), 0.2 - i * 0.04, 0.9 - i * 0.2, r2=0.01,
           verts=6, loc=(i * 0.18 - 0.18, 0, -0.1 - i * 0.05), rot=(0, (i - 1) * 25, 0), bev=0) for i in range(3)],
           M("pale_stone", (140, 150, 156)), M("ice")))
    armour("armour.storm_lodestone", lambda rid: pendant(lambda: (rock(M("dark_stone"), 0.42, scale=(0.9, 0.8, 1.1), rough=0.12,
           seed=18), [torus(M("copper"), 0.4 * math.sqrt(1 - (z / 0.5) ** 2), 0.025, loc=(0, 0, z)) for z in (-0.2, 0.0, 0.2)]),
           M("copper")))
    armour("armour.cinder_heartcoal", lambda rid: pendant(lambda: rock(M("ember"), 0.45, scale=(1, 0.8, 1.05), rough=0.18,
           seed=12), M("dark_iron"), M("dark_iron")))

    def _signet(rid):
        view(36)
        torus(M("gilt", (150, 120, 70)), 0.6, 0.13, rot=(70, 0, 0), scale=(1, 1, 1))
        cyl(M("dark_iron"), 0.32, 0.12, loc=(0, -0.2, 0.62), rot=(-20, 0, 0), bev=0.02)
        cyl(M("gilt"), 0.22, 0.14, loc=(0, -0.22, 0.64), rot=(-20, 0, 0), bev=0.02, verts=6)
    armour("armour.hollow_signet", _signet)
    armour("armour.heir_torc", lambda rid: ICONS_ITEM("item.heir_torc"))
    armour("armour.harrok_oath_ring", lambda rid: ICONS_ITEM("item.harrok_oath"))

    def ICONS_ITEM(iid):
        k.ICONS[iid](iid)

    # trinkets: the hunting charms (C5)
    hide_cord = lambda: M("leather", (82, 60, 40))

    # each charm's token says what it does: a weighted river stone (steady), a thick studded hide disc, a leaf on
    # bark, a shield boss, a frost crystal in a claw, a chain link, a copper coil round a storm stone, a caged ember,
    # an iron ring with its link, the last chain's rimestone
    iron = lambda: M("iron", (112, 108, 102))

    def _steady(rid):
        rock(M("stone", (128, 120, 108)), 0.55, loc=(0, 0, -0.12), scale=(1.0, 0.62, 0.92), rough=0.06, seed=21)
        # bound crosswise with two iron bands, a weight to hang on
        n = 40
        for pts in ([(0.0, math.cos(t) * 0.37, -0.12 + math.sin(t) * 0.54) for t in [i * 2 * math.pi / n for i in range(n)]],
                    [(math.cos(t) * 0.58, math.sin(t) * 0.37, -0.12) for t in [i * 2 * math.pi / n for i in range(n)]]):
            b = tube(M("dark_iron"), pts, 0.05, res=4)
            b.data.splines[0].use_cyclic_u = True
    armour("armour.charm_steady", lambda rid: pendant(lambda: _steady(rid), hide_cord()))

    def _thick_hide(rid):
        cyl(M("leather", (120, 92, 62)), 0.6, 0.16, loc=(0, 0, -0.1), rot=(90, 0, 0), verts=48, bev=0.05)
        cyl(M("hide", (104, 80, 58)), 0.44, 0.08, loc=(0, -0.1, -0.1), rot=(90, 0, 0), verts=40, bev=0.03)
        rivets(M("dark_wood"), [(math.cos(a) * 0.52, -0.08, -0.1 + math.sin(a) * 0.52)
                                for a in [i * math.pi / 6 for i in range(12)]], r=0.04)
        sphere(M("dark_wood"), 0.2, loc=(0, -0.16, -0.1), scale=(1, 0.6, 1))
    armour("armour.charm_thick_hide", lambda rid: pendant(lambda: _thick_hide(rid), hide_cord()))

    def _greenwood(rid):
        cyl(M("bark", (150, 140, 120)), 0.58, 0.16, loc=(0, 0, -0.1), rot=(90, 0, 0), verts=48)
        leaf = extrude(M("moss", (96, 124, 60)), [(0.0, -0.42), (0.2, -0.22), (0.28, 0.05), (0.18, 0.3), (0.0, 0.45),
                       (-0.18, 0.3), (-0.28, 0.05), (-0.2, -0.22)], depth=0.05, loc=(0, -0.12, -0.1), rot=(0, 30, 0),
                       bev=0.02)
        tube(M("moss", (70, 90, 44)), [(-0.2, -0.16, -0.43), (-0.05, -0.16, -0.2), (0.1, -0.16, 0.12),
                                       (0.2, -0.16, 0.26)], 0.018)
    armour("armour.charm_greenwood", lambda rid: pendant(lambda: _greenwood(rid), hide_cord()))

    def _shield(rid):
        cyl(M("leather", (96, 72, 50)), 0.62, 0.08, loc=(0, 0, -0.1), rot=(90, 0, 0), verts=48, bev=0.02)
        torus(iron(), 0.6, 0.05, loc=(0, -0.03, -0.1), rot=(90, 0, 0))
        lathe(M("iron"), [(0.0, 0.0), (0.2, -0.02), (0.36, -0.1), (0.45, -0.18)], steps=40, loc=(0, -0.26, -0.1),
              rot=(-90, 0, 0))
        rivets(M("dark_iron"), [(math.cos(a) * 0.52, -0.06, -0.1 + math.sin(a) * 0.52)
                                for a in [i * math.pi / 4 for i in range(8)]])
    armour("armour.charm_shield", lambda rid: pendant(lambda: _shield(rid), hide_cord()))

    def _frost(rid):
        # one clear frost crystal, pointed both ends, held in an iron claw
        cr = lathe(M("ice", (176, 214, 238)), [(0.0, -0.62), (0.3, -0.22), (0.3, 0.12), (0.0, 0.5)], steps=6,
                   loc=(0, 0, -0.08), rot=(0, 0, 15))
        for p in cr.data.polygons:
            p.use_smooth = False
        iron_m = M("dark_iron")
        torus(iron_m, 0.33, 0.05, loc=(0, 0, -0.12))
        for a in (210, 330, 90):
            r = math.radians(a)
            tube(iron_m, [(math.cos(r) * 0.33, math.sin(r) * 0.33, -0.12), (math.cos(r) * 0.34, math.sin(r) * 0.34, 0.04),
                          (math.cos(r) * 0.22, math.sin(r) * 0.22, 0.2)], 0.04, taper=[1, 0.8, 0.3])
        tube(iron_m, [(0, 0, 0.42), (0, 0, 0.62)], 0.03)
    armour("armour.charm_frost", lambda rid: pendant(lambda: _frost(rid), hide_cord()))

    def _chain(rid):
        link(iron(), (0, 0, -0.12), (90, 90, 0), 0.32, 0.11, 1.4)
        link(iron(), (0, 0, -0.72), (0, 90, 0), 0.27, 0.1, 1.4)
    armour("armour.charm_chain", lambda rid: pendant(lambda: _chain(rid), hide_cord()))

    def _lightning(rid):
        rock(M("dark_stone"), 0.34, loc=(0, 0, -0.15), scale=(0.9, 0.8, 1.6), rough=0.08, seed=18)
        tube(M("copper"), [(math.cos(i * 0.55) * 0.34, math.sin(i * 0.55) * 0.3, 0.3 - i * 0.028) for i in range(34)],
             0.035, res=8)
        extrude(M("copper", (190, 120, 70)), [(0.04, 0.38), (-0.16, 0.0), (0.0, 0.02), (-0.12, -0.38), (0.16, 0.08),
                                              (0.0, 0.06), (0.14, 0.38)], depth=0.06, loc=(0, -0.36, -0.12), bev=0.01)
    armour("armour.charm_lightning", lambda rid: pendant(lambda: _lightning(rid), hide_cord()))

    def _fire(rid):
        rock(M("ember"), 0.34, loc=(0, 0, -0.12), scale=(1, 0.9, 1.1), rough=0.12, seed=12)
        cage = M("dark_iron")
        torus(cage, 0.36, 0.045, loc=(0, 0, 0.26))
        torus(cage, 0.36, 0.045, loc=(0, 0, -0.5))
        for a in range(0, 360, 60):
            r = math.radians(a + 15)
            tube(cage, [(math.cos(r) * 0.36, math.sin(r) * 0.36, 0.26), (math.cos(r) * 0.42, math.sin(r) * 0.42, -0.12),
                        (math.cos(r) * 0.36, math.sin(r) * 0.36, -0.5)], 0.035)
        cyl(cage, 0.2, 0.12, loc=(0, 0, 0.34), r2=0.08, bev=0.01)
    armour("armour.charm_fire", lambda rid: pendant(lambda: _fire(rid), hide_cord()))

    def _iron_will(rid):
        torus(iron(), 0.46, 0.13, rot=(90, 0, 0), loc=(0, 0, -0.1))
        cyl(M("dark_iron"), 0.34, 0.14, loc=(0, 0, -0.1), rot=(90, 0, 0), bev=0.03)
        # a raised cross on it, hammered on
        box(iron(), (0.1, 0.08, 0.52), loc=(0, -0.09, -0.1), bev=0.02)
        box(iron(), (0.52, 0.08, 0.1), loc=(0, -0.09, -0.1), bev=0.02)
    armour("armour.charm_iron_will", lambda rid: pendant(lambda: _iron_will(rid), hide_cord()))

    armour("armour.charm_last_chain", lambda rid: pendant(lambda: (rock(M("rimestone"), 0.38, loc=(0, 0, -0.12), rough=0.06,
           seed=19), link(M("dark_iron"), (-0.36, -0.08, -0.12), (0, 80, 0), 0.28, 0.085),
           link(M("dark_iron"), (0.36, -0.08, -0.12), (0, 80, 0), 0.28, 0.085)), hide_cord()))

    # ================================================================== weapons

    def haft(m, length=2.6, r=0.08, wrap=None):
        h = cyl(m, r, length, loc=(0, 0, 0), bev=0.01)
        if wrap is not None:
            cyl(wrap, r * 1.25, length * 0.28, loc=(0, 0, -length * 0.32), bev=0.01)
        return h

    def weapon(parts, rot=(0, -38, 0)):
        view(8, 0)
        group(parts if isinstance(parts, list) else [parts], rot=rot)

    def maul(head_fn, haft_m, wrap):
        out = [haft(haft_m, 2.8, 0.08, wrap)]
        out += head_fn()
        weapon(out)

    icon("weapon.quarry_maul")(lambda rid: maul(lambda: [displace(box(M("stone"), (1.2, 0.7, 0.7), loc=(0, 0, 1.25),
         bev=0.08), 0.05, 0.4), box(M("dark_iron"), (0.12, 0.76, 0.76), loc=(0.3, 0, 1.25), bev=0.02),
         box(M("dark_iron"), (0.12, 0.76, 0.76), loc=(-0.3, 0, 1.25), bev=0.02)], M("wood"), M("leather")))
    icon("weapon.rime_maul")(lambda rid: maul(lambda: [displace(box(M("ice"), (1.2, 0.7, 0.75), loc=(0, 0, 1.25), bev=0.1),
         0.06, 0.4), box(M("pale_stone", (140, 150, 156)), (0.3, 0.6, 0.6), loc=(0, 0, 1.25), bev=0.05)],
         M("dark_wood"), M("hide", (150, 140, 124))))
    icon("weapon.cinder_maul")(lambda rid: maul(lambda: [displace(box(M("slag"), (1.25, 0.75, 0.75), loc=(0, 0, 1.25),
         bev=0.1), 0.08, 0.4), displace(box(M("ember"), (0.9, 0.05, 0.05), loc=(0, -0.38, 1.3), rot=(0, 20, 0), bev=0),
         0.03, 0.3)], M("dark_iron"), M("leather", (60, 44, 34))))

    def _gate_bar(rid):
        b = box(M("dark_iron"), (0.22, 0.22, 3.0), bev=0.03)
        displace(b, 0.02, 0.2)
        out = [b] + [box(M("iron"), (0.3, 0.3, 0.12), loc=(0, 0, z), bev=0.02) for z in (-0.9, 0.2, 1.2)]
        weapon(out)
    icon("weapon.gate_bar")(_gate_bar)

    def _heir_axe(rid):
        out = [haft(M("dark_wood"), 2.9, 0.08, M("leather", (70, 54, 42)))]
        out.append(extrude(M("dark_iron"), [(0.05, 0.85), (0.6, 1.25), (0.95, 1.6), (1.0, 0.9), (0.95, 0.3), (0.6, 0.55),
                                            (0.05, 0.6)], depth=0.12, bev=0.02))
        out.append(extrude(M("dark_iron"), [(-0.05, 0.85), (-0.05, 0.6), (-0.45, 0.62), (-0.6, 1.0), (-0.45, 1.2)],
                           depth=0.12, bev=0.02))
        weapon(out, rot=(0, -38, 0))
    icon("weapon.heir_axe")(_heir_axe)

    def _bell_hammer(rid):
        out = [haft(M("dark_wood"), 2.8, 0.08, M("leather"))]
        bell = lathe(M("bronze"), [(0.0, 0.55), (0.25, 0.5), (0.35, 0.2), (0.45, -0.25), (0.58, -0.45)], steps=36,
                     loc=(0.25, 0, 1.25), rot=(0, 90, 0))
        solidify(bell, 0.05)
        out.append(bell)
        out.append(cyl(M("bronze", (120, 86, 50)), 0.18, 0.5, loc=(-0.35, 0, 1.25), rot=(0, 90, 0), bev=0.02))
        weapon(out)
    icon("weapon.bell_hammer")(_bell_hammer)

    def _oathblade(rid):
        blade = extrude(M("iron", (150, 152, 158)), [(-0.2, -0.4), (0.2, -0.4), (0.17, 1.8), (0.0, 2.15), (-0.17, 1.8)],
                        depth=0.07, bev=0.02)
        guard = box(M("gilt"), (1.1, 0.2, 0.16), loc=(0, 0, -0.45), bev=0.03)
        grip = cyl(M("leather", (60, 44, 34)), 0.07, 0.7, loc=(0, 0, -0.85), bev=0.01)
        pommel = sphere(M("gilt"), 0.13, loc=(0, 0, -1.25), seg=24)
        weapon([blade, guard, grip, pommel], rot=(0, -38, 0))
    icon("weapon.oathblade")(_oathblade)

    # ----------------------------------------------------------------- the generated gear sets and their wool
    # The four sets the valley's weavers, tanners, bonewrights and smiths make are the giant's own wardrobe pieces
    # (assets/wardrobe/<garment>.glb: generated, fitted to his body - see assets/wardrobe/PROVENANCE.md). Their pictures
    # are those pieces themselves, in their own paint, under this file's light: nothing is modelled for them here.

    @icon("item.homespun")
    def _(rid):
        # a bolt of homespun wool lying on its side, its loose end unrolled toward the viewer, tied with two thongs
        view(30, 24)
        m = M("cloth", (182, 166, 132))
        roll = cyl(m, 0.5, 1.9, rot=(0, 90, 0), loc=(0, 0.1, 0.5), bev=0.06, verts=48)
        displace(roll, 0.025, 0.3, seed=2)
        flap = box(m, (1.84, 1.1, 0.035), loc=(0, -0.62, 0.02), bev=0.01)
        subsurf(flap, 2)
        displace(flap, 0.05, 0.5, seed=4)
        cyl(M("cloth", (150, 134, 104)), 0.36, 1.92, rot=(0, 90, 0), loc=(0, 0.1, 0.5), bev=0.0, verts=48)
        for x in (-0.55, 0.55):
            torus(M("leather", (88, 64, 42)), 0.52, 0.035, loc=(x, 0.1, 0.5), rot=(0, 90, 0))

    def gear(names, elev=10.0, azim=-24.0, turn=0.0, pair=0.0):
        """The pieces (and their sleeves, <name>_limbs.glb) as the giant wears them, in their rest pose, without him:
        centred and scaled to this file's still-life size. pair > 0: each side's half (bracers, two forearms 2 m apart
        in his A-pose) is slid in until its middle stands `pair` metres off the centre line."""
        import os
        import bpy
        view(elev, azim)
        roots = []
        for n in names:
            for f in (n, n + "_limbs"):
                p = os.path.join(k.ROOT, "assets", "wardrobe", f + ".glb")
                if not os.path.exists(p):
                    continue
                before = set(bpy.data.objects)
                bpy.ops.import_scene.gltf(filepath=p)
                for o in list(bpy.data.objects):
                    if o in before:
                        continue
                    # (the importer's bone-display shape, an Icosphere at the origin, would be framed and drawn too)
                    if o.type == "MESH" and not o.vertex_groups:
                        bpy.data.objects.remove(o, do_unlink=True)
                        continue
                    if o.type == "ARMATURE":
                        o.data.pose_position = "REST"
                    if o.parent is None:
                        roots.append(o)
        # (a piece's COLOR_0 holds the skin's build weights and region for the game's shader, not paint: glTF's rule
        # multiplies it into the base colour, which tinted the chests teal; the picture alone is the paint)
        for m in bpy.data.materials:
            if not m.use_nodes:
                continue
            nt = m.node_tree
            for mx in [n for n in nt.nodes if n.bl_idname == "ShaderNodeMix"]:
                srcs = {l.to_socket.name: l.from_socket for l in nt.links if l.to_node == mx}
                b = srcs.get("B")
                if b is None or b.node.bl_idname not in ("ShaderNodeAttribute", "ShaderNodeVertexColor") or "A" not in srcs:
                    continue
                outs = [l.to_socket for l in nt.links if l.from_node == mx]
                for s in outs:
                    nt.links.new(srcs["A"], s)
        if pair > 0:
            for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
                for md in [md for md in o.modifiers if md.type == "ARMATURE"]:
                    o.modifiers.remove(md)
                mw = o.matrix_world
                mi = mw.inverted()
                pts = [mw @ v.co for v in o.data.vertices]
                for side in (-1.0, 1.0):
                    idx = [i for i, q in enumerate(pts) if q.x * side > 0]
                    if not idx:
                        continue
                    dx = side * pair - sum(pts[i].x for i in idx) / len(idx)
                    for i in idx:
                        q = pts[i].copy()
                        q.x += dx
                        o.data.vertices[i].co = mi @ q
                o.data.update()
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        lo = [1e9] * 3
        hi = [-1e9] * 3
        for o in bpy.context.scene.objects:
            if o.type != "MESH":
                continue
            ev = o.evaluated_get(dg)
            me = ev.to_mesh()
            for v in me.vertices:
                q = o.matrix_world @ v.co
                for i in range(3):
                    lo[i] = min(lo[i], q[i])
                    hi[i] = max(hi[i], q[i])
            ev.to_mesh_clear()
        c = [(a + b) / 2 for a, b in zip(lo, hi)]
        s = 2.4 / max(b - a for a, b in zip(lo, hi))
        e = bpy.data.objects.new("gear", None)
        k._link(e)
        for o in roots:
            o.parent = e
        e.rotation_euler = (0.0, 0.0, math.radians(turn))
        e.scale = (s, s, s)
        bpy.context.view_layer.update()
        e.location = (-c[0] * s, -c[1] * s, -c[2] * s)
        bpy.context.view_layer.update()

    GEAR = {
        "armour.wayfarer_hood": (["cloth_hood"], 12.0, -30.0),
        "armour.wayfarer_tunic": (["cloth_tunic"], 8.0, -24.0),
        "armour.wayfarer_trousers": (["cloth_trousers"], 8.0, -24.0),
        "armour.wayfarer_wraps": (["cloth_wraps"], 14.0, -24.0),
        "armour.tanner_jerkin": (["leather_jerkin", "leather_shirt"], 8.0, -24.0),
        "armour.tanner_bracers": (["leather_bracers"], 14.0, -24.0),
        "armour.tanner_trousers": (["leather_trousers"], 8.0, -24.0),
        "armour.tanner_boots": (["leather_boots"], 14.0, -24.0),
        "armour.bonewright_cuirass": (["bone_cuirass", "bone_tunic"], 8.0, -24.0),
        "armour.bonewright_bracers": (["bone_bracers"], 14.0, -24.0),
        "armour.bonewright_trousers": (["bone_trousers"], 8.0, -24.0),
        "armour.bonewright_greaves": (["bone_greaves", "bone_boots"], 14.0, -24.0),
        "armour.plate_cuirass": (["forged_cuirass"], 8.0, -24.0),
        "armour.plate_bracers": (["forged_bracers"], 14.0, -24.0),
        "armour.plate_trousers": (["forged_trousers"], 8.0, -24.0),
        "armour.plate_greaves": (["forged_greaves", "forged_boots"], 14.0, -24.0),
    }

    def _gear(rid):
        names, elev, azim = GEAR[rid]
        gear(names, elev, azim, pair=0.22 if rid.endswith("_bracers") else 0.0)
    for _rid in GEAR:
        icon(_rid)(_gear)
