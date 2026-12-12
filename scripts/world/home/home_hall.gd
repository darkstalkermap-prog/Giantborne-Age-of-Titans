class_name HomeHall
extends Node3D
## LATE1 (docs/systems/LATE1.md, owner decision E), HOME2 (docs/systems/HOME2.md), HOME3 (docs/systems/HOME3.md): the
## trophy hall in the giant's home - ten plinths in the castle's colonnades, one for each titan in the roster's order:
## the first five between the south row's columns, the next four between the north row's (west to east, where no
## fallen drum lies), and the last - the Worldbreaker's - on the old kings' dais by their table.
##
## HOME2 made it a hall worth coming home to, at a giant's scale:
##   * each plinth of the castle's dressed stone with a gilt rim, a bronze plaque framed in gilt on its face toward the
##     nave - the titan's name in gold and under it what stands there ("?" and "Still out there" for a titan still to
##     hunt) - and behind it a tall standard: a gilt pole and crossbar hung with a banner in the gods' colours (the deep
##     blue of the heavens, their gilt sun, a band of cloud); the Worldbreaker's plinth on the dais has none: his two
##     banners, in royal purple, flank the kings' carving behind it (FIX2);
##   * flare(i): a trophy newly set on its plinth flares - a burst of gold light, a ring of light running out over the
##     plinth and the harp's chime (HomeSite calls it the first time he sees each trophy at home);
##   * his great hearth by the gate: a raised ring of dressed stone with a gilt rim, logs and a bed of embers, tall
##     flames, a giant's iron cauldron on its tripod over it, a warm light and a glow on the floor round it; two great
##     banners on the gate's piers and two flanking the kings' carving;
##   * by the gate a ring of gold light on the floor (the way back down).
## HOME3: the castle is 1.8 times as big (JackPlaces.CASTLE_SCALE), and the hall with it - its plinths 1.45 times
## HOME2's (their tops 28.6 m up: a full-grown giant's chest), the standards and banners 1.8 times - and the trophy is
## the slain titan's own head (HomeHeads: cut from his model at the neck), mounted like a hunter's trophy on his
## plinth: a heavy carved board of dark stone edged in gilt with a field of his own colour (ice, ember, storm, root...)
## stands at the plinth's back, and the head is set before it on a gilt-bronze collar, hiding the cut, on a bronze
## post, turned down the nave toward the gate. Lit like a treasure (home_trophy.gdshader's key and rim, the shaft of
## the gods' light falling on it), still: nothing turns. A titan still to hunt has the dim silhouette of his head on
## the waiting collar. The relic he left (TitanTrophy: the wearable piece) stands small on a block at the plinth's foot
## while he does not wear it; the plaque says "Slain" and what became of the relic.
## FIX2: what of the hall (its stone, standards, boards, hearth and banners) stands between the camera and the giant
## fades out of his way, as the trees do (hall_fade.gdshaderinc: fading_stone(), home_banner.gdshader), so a plinth's
## standard never hides him; nothing behind him fades.
## HomeSite makes it and refreshes it (refresh()); its fire moves only while he is home (set_awake).
##
## Cost: one stone mesh (the castle's own material: plinths, boards, collars, standards, hearth), one banner mesh, one
## mesh for the shafts of light, a mesh a head (one or a few surfaces), the relics' few small meshes, two lights.

## Castle-plan (JackPlaces.castle_at) plinth places, in the roster's order; y is the floor under it. HOME3: the
## Worldbreaker's stands at the head of the hall behind the kings' table (by its side his head crowded the north
## row's last), his head over the table looking down the nave, the kings' carving behind him for his board.
const PLINTHS := [Vector3(46, 0, -22), Vector3(62, 0, -22), Vector3(78, 0, -22), Vector3(94, 0, -22), Vector3(110, 0, -22),
	Vector3(62, 0, 14), Vector3(78, 0, 14), Vector3(94, 0, 14), Vector3(110, 0, 14), Vector3(130, 0, -4)]
## On the plan: the hearth (by the gate, south of the arrival) and the ring of the way down (outside the gate).
const HEARTH := Vector3(33.0, 0.0, -13.0)
const RING := Vector3(12.0, 0.0, -4.0)
## HOME3: the castle's scale (the hall's places and its standards), the plinths' over HOME2's, the hearth's.
const K := JackPlaces.CASTLE_SCALE
const PK := 1.45
const HK := 1.25
const FOOT := Vector3(11.02, 2.32, 11.02)
const BASE := Vector3(10.15, 1.45, 10.15)
const SHAFT := Vector3(8.41, 21.75, 8.41)
const CAP := Vector3(10.44, 1.74, 10.44)
const TOP_Y := 28.565
## A relic's size at the plinth's foot (m across), and a lost head's stand-in, the relic over the plinth.
const RELIC_M := 4.2
const TROPHY_M := 12.0
const RELIC_K := 1.75
const STAND_DEG := 70.0
const FLOAT_M := 7.0
## The block at the plinth's foot the relic stands on: its size and how far out in front of the foot.
const RELIC_STAND := Vector3(5.6, 3.0, 4.0)
## The board behind the head: its thickness, how far it rises over the head's crown, its least width.
const BOARD_D := 1.8
const BOARD_OVER := 3.0
const BOARD_MIN_W := 12.0
## The head over the plinth's top: the least height of the cut, the collar's height, a beard's clearance.
const LIFT_M := 3.0
const COLLAR_H := 2.4
## How far the heads turn from the nave's middle toward the gate (on the side rows).
const TURN_TO_GATE := 0.5
## The plaque's centre over the plinth's foot, and its size.
const PLAQUE_Y := 13.05
## The line under the name: its letters' size (two lines at most on the plate).
const NAME_PX := 0.018
const SUB_PX := 0.0167
const PLAQUE := Vector2(7.83, 5.51)
## The standard behind each plinth: how far behind it, its pole's height, the banner's width and length.
const STANDARD_BACK := 9.3
const POLE_H := 79.2
const BANNER := Vector2(18.0, 48.6)
const STONE := Color(0.8, 0.77, 0.7)
const STONE_DARK := Color(0.62, 0.6, 0.56)
const BOARD_STONE := Color(0.3, 0.27, 0.24)
const BRONZE := Color(0.28, 0.2, 0.13)
const GILT := Color(0.86, 0.68, 0.3)
## The castle stone's kinds (castle_stone.gdshader: the vertex colour's alpha).
const DRESSED := 0.85
const ROUGH := 0.5
const GILDED := 0.15
## The gods' colours: the heavens' deep blue (every titan's banner) and a royal purple (the last titan's).
const HEAVEN_BLUE := Color(0.11, 0.17, 0.42)
const ROYAL := Color(0.3, 0.09, 0.26)
const PLAQUE_TEXT := Color(1.0, 0.84, 0.42)
const PLAQUE_OUTLINE := Color(0.1, 0.06, 0.02)
const GHOST := Color(0.36, 0.42, 0.56, 0.5)
const LIGHT_GOLD := Color(1.0, 0.84, 0.5)
const FLARE_S := 1.8
const FLARE_CUE := "sfx.j1.harp"
const STILL_OUT := "Still out there"
## The lines under a slain titan's name: "Slain" over the relic's name while it stands at the foot, WORN while he
## wears it, SLAIN alone for a titan who left none.
const SLAIN := "Slain"
const WORN := "Slain\nyou wear his relic"
## Trophy colours by what the part's mesh name says it is made of (the giant's parts load plain white).
const TINTS := [
	["gilded", Color(0.95, 0.74, 0.3), 0.9, 0.3, 0.0], ["bronze", Color(0.78, 0.48, 0.22), 0.9, 0.35, 0.0],
	["iron", Color(0.38, 0.39, 0.42), 0.8, 0.45, 0.0], ["frost", Color(0.72, 0.9, 1.0), 0.1, 0.12, 0.35],
	["storm", Color(0.36, 0.44, 0.72), 0.4, 0.3, 0.45], ["warden", Color(0.42, 0.62, 0.3), 0.0, 0.6, 0.3],
	["keystone", Color(0.76, 0.72, 0.62), 0.0, 0.8, 0.0], ["quarry", Color(0.6, 0.56, 0.5), 0.0, 0.85, 0.0],
	["jaw", Color(0.9, 0.86, 0.74), 0.0, 0.6, 0.0], ["tooth", Color(0.92, 0.88, 0.76), 0.0, 0.6, 0.0],
	["horn", Color(0.58, 0.42, 0.28), 0.0, 0.5, 0.0]]

## Per plinth (roster order): {"titan", "at" (world, its foot's centre), "plaque": Label3D, "sub": Label3D,
## "trophy": the head (Node3D) or null, "ghost": the head's silhouette or null, "relic": the relic at the foot or null,
## "mount": Transform3D (where the head's cut sits, turned as the head faces), "kind": "head" | "statue" | "" (none)}.
var plinths: Array = []
var hearth_at := Vector3.ZERO
var ring_at := Vector3.ZERO
var fire: Node3D = null
var banners: MeshInstance3D = null
var shafts: MeshInstance3D = null
var _material: Material = null
var _t := 0.0
var _fire_mat: StandardMaterial3D = null
var _fire_light: OmniLight3D = null
var _flames: Array[Node3D] = []
var _shaft_mat: ShaderMaterial = null
var _ghost_mat: StandardMaterial3D = null
var _shafts_for := ""
## Plinths whose head was mounted since its last flare (the flare brings it down onto its collar).
var _fresh := {}


## `stone`: the castle's stone material (CloudCastle.stone_mesh's), so the plinths are of its stone.
func _init(stone: Material = null) -> void:
	_material = stone


func _ready() -> void:
	name = "HomeHall"
	_build()
	set_process(false)


## Moves the fire while he is home; still (no per-frame work) while he is away.
func set_awake(on: bool) -> void:
	set_process(on)


func _build() -> void:
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cloth: Array = []
	var roster := ExpansionState.roster()
	_ghost_mat = _plain(Color(GHOST, 1.0), 0.0, 1.0)
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.albedo_color = GHOST
	for i in PLINTHS.size():
		var at := place(PLINTHS[i])
		var aisle := _aisle(i)
		var across := aisle.cross(Vector3.UP).abs()
		_box(st, at + Vector3(0, FOOT.y * 0.5, 0), FOOT, STONE_DARK, DRESSED)
		_box(st, at + Vector3(0, FOOT.y + BASE.y * 0.5, 0), BASE, STONE, DRESSED)
		_box(st, at + Vector3(0, FOOT.y + BASE.y + SHAFT.y * 0.5, 0), SHAFT, STONE, DRESSED)
		var cap_y := FOOT.y + BASE.y + SHAFT.y
		_box(st, at + Vector3(0, cap_y + 0.43, 0), Vector3(CAP.x - 0.87, 0.87, CAP.z - 0.87), STONE, DRESSED)
		_box(st, at + Vector3(0, cap_y + 0.87 + CAP.y * 0.5, 0), CAP, STONE, DRESSED)
		# its top a gilt plate the head is mounted over
		_box(st, at + Vector3(0, TOP_Y - 0.22, 0), Vector3(CAP.x + 0.3, 0.44, CAP.z + 0.3), GILT, GILDED)
		# the plaque: a bronze plate in a gilt frame on the face toward the aisle
		var face := at + Vector3(0, PLAQUE_Y, 0) + aisle * (SHAFT.z * 0.5)
		_box(st, face + aisle * 0.12, _flat(across, aisle, PLAQUE.x + 0.7, PLAQUE.y + 0.7, 0.24), GILT, GILDED)
		_box(st, face + aisle * 0.29, _flat(across, aisle, PLAQUE.x, PLAQUE.y, 0.17), BRONZE, ROUGH)
		# the relic's block before the foot (the Worldbreaker's beside it: the table is before him), gilt on top
		var side := _stand_dir(i)
		var side_x := side.cross(Vector3.UP).abs()
		var stand := stand_at(i)
		var block := _flat(side_x, side, RELIC_STAND.x, RELIC_STAND.y, RELIC_STAND.z)
		_box(st, stand + Vector3(0, RELIC_STAND.y * 0.5, 0), block, STONE_DARK, DRESSED)
		_box(st, stand + Vector3(0, RELIC_STAND.y + 0.12, 0), _flat(side_x, side, RELIC_STAND.x + 0.3, 0.24, RELIC_STAND.z + 0.3),
			GILT, GILDED)
		_collide(body, at + Vector3(0, TOP_Y * 0.5, 0), Vector3(FOOT.x, TOP_Y, FOOT.z))
		_collide(body, stand + Vector3(0, RELIC_STAND.y * 0.5, 0), block)
		var plaque := _label(at + Vector3(0, PLAQUE_Y + 1.16, 0) + aisle * (SHAFT.z * 0.5 + 0.44), aisle, 96, NAME_PX)
		plaque.name = "Plaque%d" % i
		var sub := _label(at + Vector3(0, PLAQUE_Y - 0.07, 0) + aisle * (SHAFT.z * 0.5 + 0.44), aisle, 64, SUB_PX)
		sub.name = "Sub%d" % i
		sub.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		sub.modulate = Color(0.95, 0.86, 0.66)
		var titan := str((roster[i] as Dictionary).get("id", "")) if i < roster.size() else ""
		var pl := {"titan": titan, "at": at, "plaque": plaque, "sub": sub, "trophy": null, "ghost": null, "relic": null,
			"mount": Transform3D(Basis(), at + Vector3(0, TOP_Y + LIFT_M, 0)), "kind": HomeHeads.kind_of(titan)}
		plinths.append(pl)
		_build_mount(st, pl, aisle, across, i != PLINTHS.size() - 1)
		if i == PLINTHS.size() - 1:
			continue   # FIX2: the Worldbreaker's banners hang either side of the kings' carving behind him instead
		# the standard behind it: a gilt pole and crossbar, the banner hung from the bar toward the aisle
		var pole := at - aisle * STANDARD_BACK
		_box(st, pole + Vector3(0, 1.0 * K, 0), Vector3(3.0, 2.0, 3.0) * K, STONE_DARK, DRESSED)
		_box(st, pole + Vector3(0, POLE_H * 0.5, 0), Vector3(0.9, POLE_H / K, 0.9) * K, BRONZE, ROUGH)
		var bar := pole + Vector3(0, POLE_H - 2.2 * K, 0) + aisle * 0.7 * K
		_box(st, bar, across * (BANNER.x + 2.0 * K) + (Vector3.ONE - across) * 0.6 * K, GILT, GILDED)
		_box(st, pole + Vector3(0, POLE_H + 1.2 * K, 0), Vector3(1.6, 2.4, 1.6) * K, GILT, GILDED, Basis(Vector3.UP, PI * 0.25))
		_collide(body, pole + Vector3(0, POLE_H * 0.5, 0), Vector3(2.0 * K, POLE_H, 2.0 * K))
		cloth.append({"top": bar + Vector3(0, -0.4 * K, 0) + aisle * 0.5 * K, "n": aisle, "size": BANNER,
			"col": HEAVEN_BLUE, "phase": float(i) * 1.7})
	# the great banners: on the gate's piers, facing into the gateway, and flanking the kings' carving (FIX2: those
	# two are the Worldbreaker's, in royal purple - his standard on the dais stood in front of the carving)
	for b: Array in [[Vector3(22.0, 39.0, -17.3), Vector3(0, 0, 1)], [Vector3(22.0, 39.0, 9.3), Vector3(0, 0, -1)],
			[Vector3(147.4, 46.0, -31.0), Vector3(-1, 0, 0)], [Vector3(147.4, 44.0, 23.0), Vector3(-1, 0, 0)]]:
		var top := place(b[0])
		var n: Vector3 = b[1]
		var big := (Vector2(7.5, 28.0) if float(b[0].x) < 30.0 else Vector2(10.0, 34.0)) * K
		var along := n.cross(Vector3.UP).abs()
		_box(st, top + Vector3(0, 0.3 * K, 0) + n * 0.4 * K, along * (big.x + 1.6 * K) + (Vector3.ONE - along) * 0.5 * K, GILT, GILDED)
		cloth.append({"top": top + n * 0.5 * K, "n": n, "size": big, "col": HEAVEN_BLUE if float(b[0].x) < 30.0 else ROYAL,
			"phase": top.x * 0.13 + top.z})
	_build_hearth(st)
	ring_at = JackPlaces.castle_point(RING)
	var mesh := MeshInstance3D.new()
	mesh.name = "Plinths"
	mesh.mesh = st.commit()
	mesh.material_override = fading_stone(_material) if _material != null else _plain(STONE, 0.0, 0.9)
	add_child(mesh)
	_build_banners(cloth)
	_build_fire()
	_build_ring()
	_shaft_mat = ShaderMaterial.new()
	_shaft_mat.shader = load("res://assets/shaders/jack_light_shaft.gdshader") as Shader
	_shaft_mat.set_shader_parameter("tint", Color(1.0, 0.82, 0.5))
	_shaft_mat.set_shader_parameter("strength", 0.2)
	shafts = MeshInstance3D.new()
	shafts.name = "TrophyLight"
	shafts.material_override = _shaft_mat
	shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shafts.visibility_range_end = 420.0 * K
	add_child(shafts)
	var glow := OmniLight3D.new()
	glow.name = "HallGlow"
	glow.light_color = Color(1.0, 0.8, 0.52)
	glow.light_energy = 1.7
	glow.position = place(Vector3(78, 30, -4))
	glow.omni_range = 80.0 * K
	glow.omni_attenuation = 1.4
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 260.0 * K
	glow.distance_fade_length = 60.0 * K
	add_child(glow)


static func _collide(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = at
	body.add_child(cs)


## HOME3: the mount on plinth `pl`'s top, in the stone mesh: the carved board at its back - a gilt edge, a face of
## dark stone, a field of the titan's own colour, a gilt sun over his crown - and the head before it, its cut in a
## gilt-bronze collar held out from the board on a bronze bracket (and on a post from the plinth's top when the collar
## is over it), as a hunter's trophy hangs on its board; a statue stands on the gilt plate itself. The head stands
## high enough that nothing of it over the plinth's top goes into the stone (a beard or braid hanging out in front
## may hang lower). Sets the plinth's "mount": where the head's cut goes and the way it faces (toward the nave,
## turned toward the gate).
func _build_mount(st: SurfaceTool, pl: Dictionary, aisle: Vector3, across: Vector3, board := true) -> void:
	var at: Vector3 = pl.at
	var titan := str(pl.titan)
	var head := HomeHeads.mesh_of(titan)
	var statue := str(pl.kind) == "statue"
	var face := aisle
	if aisle.x > -0.5:
		face = (aisle + Vector3(-TURN_TO_GATE, 0, 0)).normalized()
	var turn := Basis.looking_at(-face, Vector3.UP)   # (its +Z toward `face`)
	var box := head.get_aabb() if head != null else AABB(Vector3(-6, -2, -6), Vector3(12, 14, 12))
	# the board's front face, from the plinth's middle along the aisle
	var board_at := at + Vector3(0, TOP_Y, 0) - aisle * (CAP.z * 0.5 - 0.3)
	var front := -(CAP.z * 0.5 - 0.3) + BOARD_D + 0.9
	# the head as it stands turned (every third corner of it): its half width across, how far it reaches back, and how
	# high it must stand for nothing of it over the plinth's top to go into the stone
	var pts := PackedVector3Array()
	if head != null:
		for s in head.get_surface_count():
			var v: PackedVector3Array = head.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for vi in range(0, v.size(), 3):
				pts.append(turn * v[vi])
	else:
		for k in 8:
			pts.append(turn * box.get_endpoint(k))
	var half_w := 0.0
	var back := 0.0
	for q: Vector3 in pts:
		half_w = maxf(half_w, absf(q.dot(across)))
		back = minf(back, q.dot(aisle))
	var out := front - back + 0.6
	var lift := 0.0
	if head != null and not statue:
		lift = LIFT_M
		var cap := CAP * 0.5 + Vector3(0.3, 0, 0.3)
		for q: Vector3 in pts:
			if absf(q.dot(across)) < cap.x and absf(q.dot(aisle) + out) < cap.z:
				lift = maxf(lift, -q.y + 0.8)
	var w := maxf(BOARD_MIN_W, half_w * 2.0 * 0.9)
	var h := lift + box.end.y + BOARD_OVER
	var motif := Color(HomeHeads.MOTIF.get(titan, Color(0.5, 0.5, 0.5)))
	# (the castle's stone is tinted warm at home: the field's colour is set so that it shows as his own)
	var field := Color(clampf(motif.r / HomeSite.HOME_STONE.r, 0, 1), clampf(motif.g / HomeSite.HOME_STONE.g, 0, 1),
		clampf(motif.b / HomeSite.HOME_STONE.b, 0, 1)) * 0.78
	if board:
		_slab(st, board_at, across, aisle, _shield(w * 0.5 + 0.8, h + 0.8), BOARD_D, GILT, GILDED)
		_slab(st, board_at + aisle * BOARD_D, across, aisle, _shield(w * 0.5, h), 0.45, BOARD_STONE, DRESSED)
		_slab(st, board_at + aisle * (BOARD_D + 0.45) + Vector3(0, 1.4, 0), across, aisle, _shield(w * 0.5 - 1.4, h - 2.8),
			0.4, field, DRESSED)
		# a gilt sun in the arch over his crown, and the board's foot moulding
		var sun := board_at + aisle * (BOARD_D + 0.85) + Vector3(0, h - minf(w * 0.5, h * 0.5) * 0.55, 0)
		_disc(st, sun, aisle, minf(w * 0.1, 2.0), 0.4, GILT, GILDED)
		_box(st, board_at + Vector3(0, 0.7, 0) + aisle * (BOARD_D * 0.5 + 0.3), _flat(across, aisle, w + 2.4, 1.4, BOARD_D + 1.2),
			STONE_DARK, DRESSED)
	var origin := at + aisle * out + Vector3(0, TOP_Y + lift, 0)
	pl.mount = Transform3D(turn, origin)
	if statue or head == null:
		return
	# the collar: a gilt-bronze drum round the cut, its top inside the neck, gilt bands at its rim and foot
	var r := clampf(float(head.get_meta("collar_r", 3.0)), box.end.y * 0.17, box.end.y * 0.26)
	var foot := origin + Vector3(0, 0.5 - COLLAR_H, 0)
	_drum(st, foot, r, COLLAR_H, BRONZE, ROUGH)
	_drum(st, origin + Vector3(0, 0.2, 0), r * 1.07, 0.5, GILT, GILDED)
	_drum(st, foot - Vector3(0, 0.3, 0), r * 0.92, 0.6, GILT, GILDED)
	_drum(st, foot - Vector3(0, 1.0, 0), r * 0.6, 0.8, BRONZE, ROUGH)
	# under it a post down to the plinth's top - out over the plinth's edge, a stone shelf on a stepped corbel carries it
	var reach := out + r * 0.75
	if reach > CAP.z * 0.5:
		var sw := minf(CAP.x - 1.0, r * 2.2)
		var mid := (CAP.z * 0.5 - 1.0 + reach) * 0.5
		var run := reach - (CAP.z * 0.5 - 1.0)
		_box(st, at + aisle * mid + Vector3(0, TOP_Y - 0.9, 0), _flat(across, aisle, sw, 1.8, run), STONE, DRESSED)
		_box(st, at + aisle * mid + Vector3(0, TOP_Y - 0.1, 0), _flat(across, aisle, sw + 0.3, 0.3, run + 0.3), GILT, GILDED)
		_box(st, at + aisle * (mid - run * 0.2) + Vector3(0, TOP_Y - 2.6, 0), _flat(across, aisle, sw * 0.8, 1.6, run * 0.6),
			STONE_DARK, DRESSED)
		_box(st, at + aisle * (mid - run * 0.35) + Vector3(0, TOP_Y - 4.0, 0), _flat(across, aisle, sw * 0.6, 1.2, run * 0.3),
			STONE_DARK, DRESSED)
	var post_h := foot.y - 1.0 - (at.y + TOP_Y)
	if post_h > 0.2:
		_drum(st, at + aisle * out + Vector3(0, TOP_Y, 0), r * 0.4, post_h, BRONZE, ROUGH)
		_drum(st, at + aisle * out + Vector3(0, TOP_Y, 0), r * 0.7, 0.6, GILT, GILDED)
	# the bracket from the board's face to the collar's back, and a gilt boss where it meets the board
	var arm_from := front - BOARD_D * 0.2 - 0.9
	var arm_to := out - r * 0.8
	if board and arm_to > arm_from:
		var arm_y := TOP_Y + lift - COLLAR_H * 0.55
		_box(st, at + aisle * ((arm_from + arm_to) * 0.5) + Vector3(0, arm_y, 0),
			_flat(across, aisle, r * 0.55, r * 0.6, arm_to - arm_from), BRONZE, ROUGH)
		_box(st, at + aisle * (arm_from + 0.25) + Vector3(0, arm_y, 0), _flat(across, aisle, r * 1.1, r * 1.1, 0.5), GILT, GILDED)


## A shield's outline (x across, y up, from its foot's middle): straight sides up to a round arch, `hw` half wide,
## `h` high.
static func _shield(hw: float, h: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var spring := maxf(h - hw, h * 0.5)
	pts.append(Vector2(-hw, 0.0))
	pts.append(Vector2(hw, 0.0))
	var steps := 14
	for k in steps + 1:
		var a := PI * float(k) / float(steps)
		pts.append(Vector2(cos(a) * hw, spring + sin(a) * (h - spring)))
	pts.remove_at(2)   # (the arch's first point is the right side's top)
	pts.insert(2, Vector2(hw, spring))
	return pts


## A slab of outline `pts` (x along `across`, y up) standing at `at` (its foot's middle, its back face), `d` thick
## toward `aisle`.
static func _slab(st: SurfaceTool, at: Vector3, across: Vector3, aisle: Vector3, pts: PackedVector2Array, d: float,
		col: Color, kind: float) -> void:
	var tris := Geometry2D.triangulate_polygon(pts)
	if tris.is_empty():
		return
	var c := Color(col, kind)
	var w := func(v: Vector2, dd: float) -> Vector3: return at + across * v.x + Vector3.UP * v.y + aisle * dd
	for i in range(0, tris.size(), 3):
		var a2: Vector2 = pts[tris[i]]
		var b2: Vector2 = pts[tris[i + 1]]
		var c2: Vector2 = pts[tris[i + 2]]
		_tri(st, w.call(a2, d), w.call(b2, d), w.call(c2, d), aisle, c)
		_tri(st, w.call(a2, 0.0), w.call(b2, 0.0), w.call(c2, 0.0), -aisle, c)
	var mid := Vector2.ZERO
	for v: Vector2 in pts:
		mid += v
	mid /= float(pts.size())
	for k in pts.size():
		var a := pts[k]
		var b := pts[(k + 1) % pts.size()]
		var e := (b - a).normalized()
		var n2 := Vector2(e.y, -e.x)
		if n2.dot((a + b) * 0.5 - mid) < 0.0:
			n2 = -n2
		var n := (across * n2.x + Vector3.UP * n2.y).normalized()
		_tri(st, w.call(a, 0.0), w.call(b, 0.0), w.call(b, d), n, c)
		_tri(st, w.call(a, 0.0), w.call(b, d), w.call(a, d), n, c)


## One triangle facing `n` (its corners put in the order the engine draws as the front, whichever way they came).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	var order := [a, b, c] if (b - a).cross(c - a).dot(n) < 0.0 else [a, c, b]
	for p: Vector3 in order:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(p)


## A disc standing out from a board at `at`, facing `n`, `r` in radius, `depth` thick, with rays (the gilt sun).
static func _disc(st: SurfaceTool, at: Vector3, n: Vector3, r: float, depth: float, col: Color, kind: float) -> void:
	var sides := 20
	var u := n.cross(Vector3.UP).normalized()
	var v := Vector3.UP
	var front := at + n * depth
	var c := Color(col, kind)
	for s in sides:
		var a0 := TAU * float(s) / float(sides)
		var a1 := TAU * float(s + 1) / float(sides)
		var e0 := (u * cos(a0) + v * sin(a0)) * r
		var e1 := (u * cos(a1) + v * sin(a1)) * r
		_tri(st, front, front + e0, front + e1, n, c)
		if s % 2 == 0:
			var ray := (u * cos(a0) + v * sin(a0))
			var side := ray.cross(n) * r * 0.16
			_tri(st, front + ray * r * 0.9 + side, at + n * depth * 0.5 + ray * r * 1.7, front + ray * r * 0.9 - side, n, c)
		var sn := (u * cos((a0 + a1) * 0.5) + v * sin((a0 + a1) * 0.5))
		_tri(st, at + e0, at + e1, front + e1, sn, c)
		_tri(st, at + e0, front + e1, front + e0, sn, c)


## An upright drum (a collar, a post) from `at` up `h`, `r` in radius, with its top and foot closed.
static func _drum(st: SurfaceTool, at: Vector3, r: float, h: float, col: Color, kind: float) -> void:
	var sides := 22
	var c := Color(col, kind)
	var top := at + Vector3(0, h, 0)
	for s in sides:
		var a0 := TAU * float(s) / float(sides)
		var a1 := TAU * float(s + 1) / float(sides)
		var e0 := Vector3(cos(a0), 0, sin(a0)) * r
		var e1 := Vector3(cos(a1), 0, sin(a1)) * r
		var sn := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
		_tri(st, at + e0, top + e1, at + e1, sn, c)
		_tri(st, at + e0, top + e0, top + e1, sn, c)
		_tri(st, top, top + e1, top + e0, Vector3.UP, c)
		_tri(st, at, at + e0, at + e1, Vector3.DOWN, c)


## FIX2: the hall's copy of the castle's stone `stone` (its parameters - HOME2's warm tint - as they are), drawn with
## HALL_FADE: what of the plinths, standards and hearth stands between the camera and the giant fades out of the way
## (hall_fade.gdshaderinc). One shader made per run; the castle keeps its own.
static func fading_stone(stone: Material) -> Material:
	var sm := stone as ShaderMaterial
	if sm == null or sm.shader == null:
		return stone
	if _fade_shader == null:
		_fade_shader = Shader.new()
		_fade_shader.code = sm.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define HALL_FADE")
	var m := sm.duplicate() as ShaderMaterial
	m.shader = _fade_shader
	# (HOME3: the hall's furniture is not on the castle's plan: its blocks keep their own size)
	m.set_shader_parameter("stone_k", PK)
	return m


static var _fade_shader: Shader = null


## A flat box's size: `w` along `across`, `h` up, `d` along the aisle.
static func _flat(across: Vector3, aisle: Vector3, w: float, h: float, d: float) -> Vector3:
	return across * w + Vector3.UP * h + aisle.abs() * d


## A plaque's text: gold letters with a dark edge on the bronze, facing the aisle.
func _label(at: Vector3, aisle: Vector3, size: int, px: float) -> Label3D:
	var l := Label3D.new()
	l.font_size = size
	l.pixel_size = px
	l.outline_size = 14
	l.modulate = PLAQUE_TEXT
	l.outline_modulate = PLAQUE_OUTLINE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.double_sided = false
	l.position = at
	l.basis = Basis.looking_at(-aisle, Vector3.UP)
	l.visibility_range_end = 240.0 * PK
	add_child(l)
	return l


## His hearth: a raised ring of dressed stone with a gilt rim round a bed of embers and logs, and over it a giant's
## iron cauldron on its tripod (HOME3: HK times HOME2's).
func _build_hearth(st: SurfaceTool) -> void:
	hearth_at = JackPlaces.castle_point(HEARTH)
	var blocks := 16
	for k in blocks:
		var a := TAU * (float(k) + 0.5) / float(blocks)
		var b := Basis(Vector3.UP, -a)
		var p := hearth_at + Vector3(cos(a) * 7.4, 0, sin(a) * 7.4) * HK
		_box(st, p + Vector3(0, 0.9, 0) * HK, Vector3(2.6, 1.8, 3.2) * HK, STONE_DARK, DRESSED, b)
		_box(st, p + Vector3(0, 2.05, 0) * HK, Vector3(3.2, 0.5, 3.4) * HK, STONE, DRESSED, b)
		_box(st, p + Vector3(0, 2.4, 0) * HK, Vector3(3.3, 0.2, 1.0) * HK, GILT, GILDED, b)
	# the hearthstone under the fire
	_box(st, hearth_at + Vector3(0, 0.25, 0) * HK, Vector3(11.0, 0.5, 11.0) * HK, STONE_DARK, ROUGH, Basis(Vector3.UP, PI * 0.125))
	# the tripod's three iron legs (gilt-shod feet) meeting over the fire
	var apex := hearth_at + Vector3(0, 15.0, 0) * HK
	for k in 3:
		var a := TAU * float(k) / 3.0 + 0.4
		var foot := hearth_at + Vector3(cos(a) * 7.8, 2.4, sin(a) * 7.8) * HK
		var mid := (foot + apex) * 0.5
		var dir := (apex - foot).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		_box(st, mid, Vector3(0.8 * HK, foot.distance_to(apex) + 1.0 * HK, 0.8 * HK), BRONZE, ROUGH, Basis(side, dir, side.cross(dir)))
		_box(st, foot, Vector3(1.4, 1.0, 1.4) * HK, GILT, GILDED)
	_box(st, apex + Vector3(0, 0.4, 0) * HK, Vector3(1.8, 1.2, 1.8) * HK, GILT, GILDED)


## The fire, the logs and the cauldron (HOME2's, the node HK times as big).
func _build_fire() -> void:
	fire = Node3D.new()
	fire.name = "Hearth"
	fire.position = hearth_at
	fire.scale = Vector3.ONE * HK
	add_child(fire)
	var embers := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 5.6
	disc.bottom_radius = 5.8
	disc.height = 0.4
	embers.mesh = disc
	embers.position = Vector3(0, 0.6, 0)
	embers.material_override = _plain(Color(0.25, 0.08, 0.03), 0.0, 0.9, Color(1.0, 0.33, 0.07), 2.2)
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.add_child(embers)
	# logs laid across the embers, crossing
	var wood := _plain(Color(0.2, 0.12, 0.07), 0.0, 0.95, Color(0.9, 0.28, 0.05), 0.35)
	for k in 4:
		var timber := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.75
		cyl.bottom_radius = 0.85
		cyl.height = 8.5
		cyl.radial_segments = 10
		timber.mesh = cyl
		timber.material_override = wood
		timber.position = Vector3(0, 1.3 + 0.5 * float(k / 2), 0)
		timber.rotation = Vector3(0, PI * 0.25 * float(k) + 0.2, PI * 0.5)
		fire.add_child(timber)
	# the cauldron hanging from the tripod: a great iron pot, its rim rolled, the broth in it simmering
	var iron := _plain(Color(0.14, 0.13, 0.13), 0.7, 0.55)
	iron.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pot := MeshInstance3D.new()
	var bowl := SphereMesh.new()
	bowl.radius = 3.4
	bowl.height = 3.4
	bowl.is_hemisphere = true
	bowl.radial_segments = 20
	bowl.rings = 6
	pot.mesh = bowl
	pot.position = Vector3(0, 10.2, 0)
	pot.rotation = Vector3(PI, 0, 0)
	pot.material_override = iron
	fire.add_child(pot)
	var rim := MeshInstance3D.new()
	var lip := TorusMesh.new()
	lip.inner_radius = 3.2
	lip.outer_radius = 3.75
	lip.rings = 24
	rim.mesh = lip
	rim.position = Vector3(0, 10.2, 0)
	rim.material_override = iron
	fire.add_child(rim)
	var broth := MeshInstance3D.new()
	var top := CylinderMesh.new()
	top.top_radius = 3.25
	top.bottom_radius = 3.25
	top.height = 0.1
	broth.mesh = top
	broth.position = Vector3(0, 9.7, 0)
	broth.material_override = _plain(Color(0.3, 0.17, 0.08), 0.0, 0.3, Color(0.6, 0.3, 0.1), 0.4)
	fire.add_child(broth)
	for k in 3:
		var a := TAU * float(k) / 3.0 + 0.4
		var chain := MeshInstance3D.new()
		var link := CylinderMesh.new()
		link.top_radius = 0.16
		link.bottom_radius = 0.16
		link.height = 5.4
		chain.mesh = link
		var from := Vector3(cos(a) * 3.4, 10.2, sin(a) * 3.4)
		var to := Vector3(0, 15.0, 0)
		chain.position = (from + to) * 0.5
		var d := (to - from).normalized()
		var side := d.cross(Vector3.UP).normalized()
		chain.basis = Basis(side, d, side.cross(d))
		chain.material_override = iron
		fire.add_child(chain)
	_fire_mat = _plain(Color(1.0, 0.6, 0.2), 0.0, 1.0, Color(1.0, 0.52, 0.14), 3.2)
	_fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fire_mat.albedo_color.a = 0.85
	_fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in 7:
		var tongue := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 1.9 - 0.15 * k
		cone.height = 6.4 - 0.55 * k
		cone.radial_segments = 8
		cone.rings = 1
		tongue.mesh = cone
		tongue.name = "Flame%d" % k
		var a := TAU * float(k) / 6.0
		var r := 2.2 * float(k > 0)
		tongue.position = Vector3(cos(a) * r, cone.height * 0.5 + 1.2, sin(a) * r)
		tongue.material_override = _fire_mat
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire.add_child(tongue)
		_flames.append(tongue)
	# the glow on the floor round it (added light, no lamp)
	var pool := MeshInstance3D.new()
	pool.name = "HearthGlow"
	var pq := QuadMesh.new()
	pq.size = Vector2(40.0, 40.0)
	pq.orientation = PlaneMesh.FACE_Y
	pool.mesh = pq
	pool.position = Vector3(0, 0.12, 0)
	pool.material_override = _glow_mat(Color(1.0, 0.5, 0.18), 0.5)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.add_child(pool)
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(1.0, 0.58, 0.26)
	_fire_light.light_energy = 3.0
	_fire_light.omni_range = 46.0   # (times the node's HK)
	_fire_light.omni_attenuation = 1.3
	_fire_light.position = Vector3(0, 6.0, 0)
	_fire_light.distance_fade_enabled = true
	_fire_light.distance_fade_begin = 220.0
	_fire_light.distance_fade_length = 40.0
	fire.add_child(_fire_light)


static var _glow_shader: Shader = null


## A soft round glow laid on the floor: unshaded, added, never written to depth.
static func _glow_mat(col: Color, strength: float) -> ShaderMaterial:
	if _glow_shader == null:
		_glow_shader = Shader.new()
		_glow_shader.code = "shader_type spatial;\n" \
			+ "render_mode blend_add, depth_draw_never, unshaded, cull_disabled, shadows_disabled;\n" \
			+ "uniform vec3 col : source_color = vec3(1.0);\nuniform float strength = 0.5;\n" \
			+ "void fragment() {\n\tfloat r = length(UV * 2.0 - 1.0);\n\tfloat k = 1.0 - smoothstep(0.0, 1.0, r);\n" \
			+ "\tALBEDO = col * strength * k * k;\n}\n"
	var m := ShaderMaterial.new()
	m.shader = _glow_shader
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("strength", strength)
	return m


## The banners: one mesh (home_banner.gdshader), each a strip of quads hanging from its top's middle, facing `n`.
func _build_banners(cloth: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 12
	for c: Dictionary in cloth:
		var n: Vector3 = c.n
		var across := Vector3.UP.cross(n).normalized()
		var size: Vector2 = c.size
		var top: Vector3 = c.top
		for r in rows:
			var v0 := float(r) / float(rows)
			var v1 := float(r + 1) / float(rows)
			for uv: Vector2 in [Vector2(0.0, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.0, v0), Vector2(1.0, v1),
					Vector2(0.0, v1)]:
				st.set_color(c.col)
				st.set_normal(n)
				st.set_uv(uv)
				st.set_uv2(Vector2(float(c.phase), 0.0))
				st.add_vertex(top + across * (uv.x - 0.5) * size.x + Vector3.DOWN * uv.y * size.y)
	banners = MeshInstance3D.new()
	banners.name = "Banners"
	banners.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/home_banner.gdshader") as Shader
	m.set_shader_parameter("aspect", BANNER.y / BANNER.x)
	banners.material_override = m
	banners.visibility_range_end = 900.0 * K
	add_child(banners)


func _build_ring() -> void:
	var ring := MeshInstance3D.new()
	ring.name = "WayDown"
	var torus := TorusMesh.new()
	torus.inner_radius = 6.6 * PK
	torus.outer_radius = 7.6 * PK
	torus.rings = 48
	ring.mesh = torus
	ring.position = ring_at + Vector3(0, 0.25, 0)
	ring.scale = Vector3(1.0, 0.35, 1.0)
	ring.material_override = _plain(GILT, 0.9, 0.3, Color(1.0, 0.8, 0.4), 1.4)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var beam := MeshInstance3D.new()
	beam.name = "WayDownLight"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 6.8 * PK
	cyl.bottom_radius = 7.1 * PK
	cyl.height = 40.0 * PK
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	beam.position = ring_at + Vector3(0, 20.0 * PK, 0)
	var bm := _plain(Color(1.0, 0.86, 0.5, 0.16), 0.0, 1.0, Color(1.0, 0.82, 0.45), 0.6)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)


## A castle-plan point (x and z from the stalk's root, y up from the castle's floor) in the world (HOME3: scaled).
static func place(local: Vector3) -> Vector3:
	return JackPlaces.castle_at(local)


## Shows what GiantHome.hall says: each plinth's plaque, the heads of the slain on their mounts, the silhouettes of
## those still to hunt, each relic not worn at its plinth's foot, and the gods' light on each head. Returns the plinths
## where something appeared now (a head newly mounted, a relic put back).
func refresh(flags: Dictionary, eq: Dictionary) -> PackedInt32Array:
	var rows := GiantHome.hall(flags, eq)
	var appeared := PackedInt32Array()
	for i in mini(rows.size(), plinths.size()):
		var row: Dictionary = rows[i]
		var pl: Dictionary = plinths[i]
		var trophy: Dictionary = row.trophy
		var slain := bool(row.slain)
		if not slain:
			_set_text(pl.plaque as Label3D, "?", NAME_PX, 150)
			_set_sub(pl.sub as Label3D, STILL_OUT)
		else:
			_set_text(pl.plaque as Label3D, str(row.name).to_upper(), NAME_PX, 96)
			_set_sub(pl.sub as Label3D, sub_line(row))
		var have: Node3D = pl.trophy
		if slain and have == null:
			pl.trophy = _head_for(i, false)
			_fresh[i] = true
			appeared.append(i)
		elif not slain and have != null:
			have.queue_free()
			pl.trophy = null
		var ghost: Node3D = pl.ghost
		if not slain and ghost == null:
			pl.ghost = _head_for(i, true)
		elif slain and ghost != null:
			ghost.queue_free()
			pl.ghost = null
		var relic: Node3D = pl.relic
		if bool(row.shown) and relic == null:
			pl.relic = _relic_at_foot(i, trophy)
			if not appeared.has(i):
				appeared.append(i)
		elif not bool(row.shown) and relic != null:
			relic.queue_free()
			pl.relic = null
	_refresh_shafts()
	return appeared


## The lines under a slain titan's name (GiantHome.hall's row): "Slain" and his relic's name while it stands at the
## foot, WORN while he wears it, "Slain" alone when the titan left none.
static func sub_line(row: Dictionary) -> String:
	var trophy: Dictionary = row.get("trophy", {})
	if trophy.is_empty():
		return SLAIN
	if bool(row.get("worn", false)):
		return WORN
	return "%s\n%s" % [SLAIN, str(trophy.get("name", ""))]


## The plaque's second line(s): its letters cut down so the longest line stays on the plate.
static func _set_sub(l: Label3D, text: String) -> void:
	l.text = text
	var longest := 1
	for line in text.split("\n"):
		longest = maxi(longest, line.length())
	l.pixel_size = minf(SUB_PX, (PLAQUE.x - 0.9) / (float(longest) * float(l.font_size) * 0.55))


## A plaque line: its text at `size`, its pixel size cut down so a long name stays on the plate.
static func _set_text(l: Label3D, text: String, px: float, size: int) -> void:
	l.text = text
	l.font_size = size
	var width_m := PLAQUE.x - 0.9
	# (a capital is about 0.62 of the font's size wide)
	l.pixel_size = minf(px, width_m / (float(maxi(text.length(), 1)) * float(size) * 0.62))


## How many heads (or statues) stand on their plinths now.
func shown_count() -> int:
	var n := 0
	for pl: Dictionary in plinths:
		if pl.trophy != null:
			n += 1
	return n


## How many silhouettes of heads still to win stand on their plinths now.
func ghost_count() -> int:
	var n := 0
	for pl: Dictionary in plinths:
		if pl.ghost != null:
			n += 1
	return n


## How many relics stand at their plinths' feet now (not worn).
func relic_count() -> int:
	var n := 0
	for pl: Dictionary in plinths:
		if pl.relic != null:
			n += 1
	return n


## Plinth `i`'s place for the giant to stand and press E (on the nave's side, before the relic's block).
func spot_at(i: int) -> Vector3:
	var at: Vector3 = plinths[i].at
	return at + _stand_dir(i) * (FOOT.z * 0.5 + RELIC_STAND.z + 4.0)


## Where plinth `i`'s relic block stands (its foot's middle).
func stand_at(i: int) -> Vector3:
	return place(PLINTHS[i]) + _stand_dir(i) * (FOOT.z * 0.5 + RELIC_STAND.z * 0.5 + 0.4)


## Which side of plinth `i` its relic block and its spot are on: the aisle's, the Worldbreaker's north (the kings'
## table is before him).
static func _stand_dir(i: int) -> Vector3:
	return Vector3(0, 0, 1) if i == PLINTHS.size() - 1 else _aisle(i)


## Where plinth `i`'s head is (its middle).
func trophy_point(i: int) -> Vector3:
	var pl: Dictionary = plinths[i]
	var m := HomeHeads.mesh_of(str(pl.titan))
	var mount: Transform3D = pl.mount
	if m == null:
		return (pl.at as Vector3) + Vector3(0, TOP_Y + FLOAT_M, 0)
	return mount * m.get_aabb().get_center()


## The way plinth `i`'s plaque faces: toward the nave's middle line (the dais's, west down the hall).
static func _aisle(i: int) -> Vector3:
	if i == PLINTHS.size() - 1:
		return Vector3(-1, 0, 0)
	return Vector3(0, 0, 1) if PLINTHS[i].z < -4.0 else Vector3(0, 0, -1)


## The gods' light falling on each head shown: one mesh of crossed quads (jack_light_shaft.gdshader), made again only
## when the shown set changes.
func _refresh_shafts() -> void:
	var key := ""
	for pl: Dictionary in plinths:
		key += "1" if pl.trophy != null else "0"
	if key == _shafts_for:
		return
	_shafts_for = key
	if not key.contains("1"):
		shafts.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in plinths.size():
		if plinths[i].trophy == null:
			continue
		var foot := (plinths[i].at as Vector3) + Vector3(0, TOP_Y, 0)
		var from := foot + Vector3(-5.0, 64.0, 0.0) * K + _aisle(i) * 3.0 * K
		var up := (from - foot).normalized()
		for k in 2:
			var side := up.cross(Vector3.UP).normalized().rotated(up, PI * 0.5 * float(k)) * 4.6 * PK * 1.3
			var n := side.cross(up).normalized()
			var corners := [from - side, from + side, foot + side, foot - side]
			var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for idx: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(n)
				st.set_uv(uvs[idx])
				st.add_vertex(corners[idx])
	shafts.mesh = st.commit()


## Plinth `i`'s head on its mount (HomeHeads: his own head, or his statue): a holder at the head's middle with the head
## under it. `ghost`: its dim see-through silhouette (a titan still to hunt). Without a head file, his relic as HOME2
## showed it, floating over the plinth.
func _head_for(i: int, ghost: bool) -> Node3D:
	var pl: Dictionary = plinths[i]
	var titan := str(pl.titan)
	var head := HomeHeads.make(titan, ghost, _ghost_mat)
	if head == null:
		var trophy := TitanTrophy.of(titan)
		return _trophy_for(trophy, pl.at as Vector3, ghost) if not trophy.is_empty() else null
	var mount: Transform3D = pl.mount
	var mid := head.mesh.get_aabb().get_center()
	var holder := Node3D.new()
	holder.name = "Ghost" if ghost else "Trophy"
	holder.transform = Transform3D(mount.basis, mount * mid)
	head.position = -mid
	holder.add_child(head)
	add_child(holder)
	return holder


## The relic he left (TitanTrophy), small and still on the block at plinth `i`'s foot.
func _relic_at_foot(i: int, trophy: Dictionary) -> Node3D:
	if trophy.is_empty():
		return null
	var aisle := _aisle(i)
	var stand := stand_at(i) + Vector3(0, RELIC_STAND.y + 0.24, 0)
	var holder := _trophy_for(trophy, stand, false, RELIC_M)
	holder.name = "Relic"
	holder.position = stand + Vector3(0, RELIC_M * 0.42, 0)
	holder.basis = Basis.looking_at(-aisle, Vector3.UP)
	var halo := holder.get_node_or_null("Halo") as Node3D
	if halo != null:
		halo.position = Vector3(0, -RELIC_M * 0.42 + 0.05, 0)
		halo.scale = Vector3.ONE * 0.6
	return holder


## A relic as HOME2 showed it: the titan's relic as a great faceted stone at its middle and each ring, torc or bone (the
## giant's own part mesh) stood up round it, `span` m across. `ghost`: its still, dark silhouette, with no glow under it.
func _trophy_for(trophy: Dictionary, at: Vector3, ghost: bool, span := TROPHY_M) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Ghost" if ghost else "Trophy"
	holder.position = at + Vector3(0, TOP_Y + FLOAT_M, 0)
	add_child(holder)
	var k := span / TROPHY_M
	var rec := Armour.piece(str(trophy.get("piece", "")))
	var look: Dictionary = rec.get("look", {}) if typeof(rec.get("look")) == TYPE_DICTIONARY else {}
	var rings: Array = []
	for m: Variant in look.get("meshes", []):
		var mesh_name := str(m)
		if mesh_name.begins_with("Armour_"):
			var relic := _relic(mesh_name)
			relic.scale = Vector3.ONE * RELIC_K * k
			if ghost:
				relic.material_override = _ghost_mat
				relic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(relic)
			continue
		var mesh := TrophyMeshes.part(mesh_name)
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _ghost_mat if ghost else _tint(mesh_name)
		if ghost:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rings.append(mi)
	for r in rings.size():
		var mi: MeshInstance3D = rings[r]
		var box := mi.mesh.get_aabb()
		var big := maxf(box.size.x, maxf(box.size.y, box.size.z))
		var b := Basis(Vector3.RIGHT, deg_to_rad(STAND_DEG)).scaled(Vector3.ONE * span / maxf(big, 0.01))
		var side := Vector3((float(r) - float(rings.size() - 1) * 0.5) * span * 0.55, 0, 0)
		mi.transform = Transform3D(b, side - b * box.get_center())
		holder.add_child(mi)
	holder.rotation.y = at.x * 0.37
	if ghost:
		return holder
	# a soft gold glow under it
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	var q := QuadMesh.new()
	q.size = Vector2(9.0, 9.0) * k
	q.orientation = PlaneMesh.FACE_Y
	halo.mesh = q
	halo.position = Vector3(0, -FLOAT_M + 0.12, 0)
	halo.material_override = _glow_mat(Color(1.0, 0.78, 0.4), 0.9)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(halo)
	return holder


## A head newly set on plinth `i`: a burst of gold light on it, a ring of light running out over the plinth, the head
## coming down onto its collar and settling there, and the harp's chime. Engine tweens only; its nodes go when it is
## done.
func flare(i: int) -> void:
	if i < 0 or i >= plinths.size() or not is_inside_tree():
		return
	var at := trophy_point(i)
	var burst := OmniLight3D.new()
	burst.name = "Flare%d" % i
	burst.light_color = LIGHT_GOLD
	burst.light_energy = 0.0
	burst.omni_range = 34.0 * PK
	burst.position = at
	add_child(burst)
	var ring := MeshInstance3D.new()
	ring.name = "FlareRing%d" % i
	var torus := TorusMesh.new()
	torus.inner_radius = 3.6 * PK
	torus.outer_radius = 4.2 * PK
	torus.rings = 32
	ring.mesh = torus
	ring.position = (plinths[i].at as Vector3) + Vector3(0, TOP_Y + 0.5, 0)
	var rm := _plain(LIGHT_GOLD, 0.0, 1.0, LIGHT_GOLD, 3.0)
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(burst, "light_energy", 7.0, FLARE_S * 0.2)
	tw.tween_property(ring, "scale", Vector3(3.2, 1.0, 3.2), FLARE_S)
	tw.tween_property(rm, "albedo_color:a", 0.0, FLARE_S)
	tw.tween_property(burst, "light_energy", 0.0, FLARE_S * 0.8).set_delay(FLARE_S * 0.2)
	tw.chain().tween_callback(func() -> void:
		burst.queue_free()
		ring.queue_free())
	var trophy: Node3D = plinths[i].trophy
	if trophy != null and _fresh.has(i):
		_fresh.erase(i)
		# (it comes down onto its collar from a little over it, a touch small, and settles)
		var rest := trophy.position
		trophy.position = rest + Vector3(0, 5.0 * PK, 0)
		trophy.scale = Vector3.ONE * 0.85
		var t2 := create_tween()
		t2.set_parallel(true)
		t2.tween_property(trophy, "position", rest, FLARE_S * 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		t2.tween_property(trophy, "scale", Vector3.ONE, FLARE_S * 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var a := get_node_or_null("/root/Audio")
	if a != null and a.has_method("play"):
		a.call("play", FLARE_CUE, at, {"reason": "home", "pitch": 0.9 + 0.04 * float(i % 4)})


func _process(delta: float) -> void:
	_t += delta
	for k in _flames.size():
		_flames[k].scale = Vector3(1.0, 0.82 + 0.28 * sin(_t * (5.0 + k) + k * 1.7), 1.0)
	if _fire_light != null:
		_fire_light.light_energy = 2.8 + 0.5 * sin(_t * 7.3) * sin(_t * 3.1)


## A titan's relic as a great faceted stone (a crystal for ice, storm and the warden's heart; a dressed block for
## the Bastion's keystone; a rough boulder for Stoneback's quarry heart), coloured as the part it stands for.
static func _relic(mesh_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Relic"
	var n := mesh_name.to_lower()
	if n.contains("keystone"):
		var b := PrismMesh.new()
		b.size = Vector3(3.6, 3.0, 2.2)
		b.left_to_right = 0.5
		mi.mesh = b
		mi.rotation = Vector3(PI, 0, 0)
	elif n.contains("quarry"):
		var r := SphereMesh.new()
		r.radius = 2.0
		r.height = 3.4
		r.radial_segments = 7
		r.rings = 4
		mi.mesh = r
	else:
		var g := SphereMesh.new()
		g.radius = 1.7
		g.height = 4.4
		g.radial_segments = 6
		g.rings = 2
		mi.mesh = g
	mi.material_override = _tint(mesh_name)
	return mi


## A trophy part's material: its colour by what it is made of, with a little light of its own so it reads in the
## evening's shade, and a soft rim.
static func _tint(mesh_name: String) -> StandardMaterial3D:
	var n := mesh_name.to_lower()
	var m: StandardMaterial3D = null
	for t: Array in TINTS:
		if n.contains(str(t[0])):
			var col: Color = t[1]
			m = _plain(col, float(t[2]), float(t[3]), col, maxf(float(t[4]), 0.12))
			break
	if m == null:
		m = _plain(Color(0.7, 0.68, 0.64), 0.0, 0.7, Color(0.7, 0.68, 0.64), 0.12)
	m.rim_enabled = true
	m.rim = 0.6
	m.rim_tint = 0.7
	return m


static func _plain(col: Color, metal: float, rough: float, emit := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	return m


static func _box(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, kind: float, basis := Basis()) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	var c := Color(col, kind)
	for f: Array in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var centre := nrm * h
		var du := u * h
		var dv := v * h
		var corners := [centre - du - dv, centre - du + dv, centre + du + dv, centre + du - dv]
		var wn := (basis * nrm).normalized()
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(c)
			st.set_normal(wn)
			st.add_vertex(at + basis * (corners[idx] as Vector3))
