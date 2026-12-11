class_name HomeHall
extends Node3D
## LATE1 (docs/systems/LATE1.md, owner decision E), HOME2 (docs/systems/HOME2.md): the trophy hall in the giant's
## home - ten plinths in the castle's colonnades, one for each titan in the roster's order: the first five between the
## south row's columns, the next four between the north row's (west to east, where no fallen drum lies), and the
## last - the Worldbreaker's - on the old kings' dais by their table.
##
## HOME2 made it a hall worth coming home to, at a giant's scale:
##   * each plinth stands half his height (19 m), of the castle's dressed stone with a gilt rim, a bronze plaque framed
##     in gilt on its face toward the nave - the titan's name in gold and under it what the trophy is ("?" and "Still
##     out there" for a titan still to hunt) - and behind it a tall standard: a gilt pole and crossbar hung with a
##     banner in the gods' colours (the deep blue of the heavens, their gilt sun, a band of cloud); the Worldbreaker's
##     plinth on the dais has none: his two banners, in royal purple, flank the kings' carving behind it (FIX2);
##   * a slain titan's trophy floats over his plinth, large (10 m across), turning slowly in a shaft of the gods' gold
##     light falling on it from the sky, on a gold glow; a titan still to hunt has his trophy's dim silhouette there
##     instead, still and dark, so the giant knows what he is hunting for; a trophy he wears leaves its plinth and the
##     plaque says so;
##   * flare(i): a trophy newly set on its plinth flares - a burst of gold light, a ring of light running out over the
##     plinth and the harp's chime (HomeSite calls it the first time he sees each trophy at home);
##   * his great hearth in the nave by the gate: a raised ring of dressed stone with a gilt rim, logs and a bed of
##     embers, tall flames, a giant's iron cauldron on its tripod over it, a warm light and a glow on the floor round
##     it; two great banners on the gate's piers and two flanking the kings' carving;
##   * by the gate a ring of gold light on the floor (the way back down).
## FIX2: what of the hall (its stone, standards, hearth and banners) stands between the camera and the giant fades out of
## his way, as the trees do (hall_fade.gdshaderinc: fading_stone(), home_banner.gdshader), so a plinth's standard never
## hides him; nothing behind him fades.
## HomeSite makes it and refreshes it (refresh()); it turns its trophies and fire only while he is home (set_awake).
##
## Cost: one stone mesh (the castle's own material), one banner mesh, one mesh for the shafts of light, the trophies'
## few small meshes, two lights. Built in code from primitives and the project's own shaders; no new assets.

## Castle-local (JackPlaces.castle_point offsets) plinth places, in the roster's order; y is the floor under it (the
## dais is 2.8 m up).
const PLINTHS := [Vector3(46, 0, -22), Vector3(62, 0, -22), Vector3(78, 0, -22), Vector3(94, 0, -22), Vector3(110, 0, -22),
	Vector3(62, 0, 14), Vector3(78, 0, 14), Vector3(94, 0, 14), Vector3(110, 0, 14), Vector3(112, 2.8, 5.5)]
const HEARTH := Vector3(34.0, 0.0, -11.0)
const RING := Vector3(12.0, 0.0, -4.0)
const FOOT := Vector3(7.6, 1.6, 7.6)
const BASE := Vector3(7.0, 1.0, 7.0)
const SHAFT := Vector3(5.8, 15.0, 5.8)
const CAP := Vector3(7.2, 1.2, 7.2)
const TOP_Y := 19.7
const TROPHY_M := 12.0
const RELIC_K := 1.75
const STAND_DEG := 70.0
const FLOAT_M := 7.0
const SPIN := 0.25
## The plaque's centre over the plinth's foot, and its size.
const PLAQUE_Y := 9.0
## The line under the name: its letters' size (two lines at most on the plate).
const SUB_PX := 0.0115
const PLAQUE := Vector2(5.4, 3.8)
## The standard behind each plinth: how far behind it, its pole's height, the banner's width and length.
const STANDARD_BACK := 6.4
const POLE_H := 44.0
const BANNER := Vector2(10.0, 27.0)
const STONE := Color(0.8, 0.77, 0.7)
const STONE_DARK := Color(0.62, 0.6, 0.56)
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
const WORN := "You wear it"
## Trophy colours by what the part's mesh name says it is made of (the giant's parts load plain white).
const TINTS := [
	["gilded", Color(0.95, 0.74, 0.3), 0.9, 0.3, 0.0], ["bronze", Color(0.78, 0.48, 0.22), 0.9, 0.35, 0.0],
	["iron", Color(0.38, 0.39, 0.42), 0.8, 0.45, 0.0], ["frost", Color(0.72, 0.9, 1.0), 0.1, 0.12, 0.35],
	["storm", Color(0.36, 0.44, 0.72), 0.4, 0.3, 0.45], ["warden", Color(0.42, 0.62, 0.3), 0.0, 0.6, 0.3],
	["keystone", Color(0.76, 0.72, 0.62), 0.0, 0.8, 0.0], ["quarry", Color(0.6, 0.56, 0.5), 0.0, 0.85, 0.0],
	["jaw", Color(0.9, 0.86, 0.74), 0.0, 0.6, 0.0], ["tooth", Color(0.92, 0.88, 0.76), 0.0, 0.6, 0.0],
	["horn", Color(0.58, 0.42, 0.28), 0.0, 0.5, 0.0]]

## Per plinth (roster order): {"titan", "at" (world, its foot's centre), "plaque": Label3D, "sub": Label3D,
## "trophy": Node3D or null, "ghost": Node3D or null}.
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


## `stone`: the castle's stone material (CloudCastle.stone_mesh's), so the plinths are of its stone.
func _init(stone: Material = null) -> void:
	_material = stone


func _ready() -> void:
	name = "HomeHall"
	_build()
	set_process(false)


## Turns the trophies and the fire while he is home; still (no per-frame work) while he is away.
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
		_box(st, at + Vector3(0, cap_y + 0.3, 0), Vector3(CAP.x - 0.6, 0.6, CAP.z - 0.6), STONE, DRESSED)
		_box(st, at + Vector3(0, cap_y + 0.6 + CAP.y * 0.5, 0), CAP, STONE, DRESSED)
		# its top a gilt plate the trophy stands over
		_box(st, at + Vector3(0, TOP_Y - 0.15, 0), Vector3(CAP.x + 0.2, 0.3, CAP.z + 0.2), GILT, GILDED)
		# the plaque: a bronze plate in a gilt frame on the face toward the aisle
		var face := at + Vector3(0, PLAQUE_Y, 0) + aisle * (SHAFT.z * 0.5)
		_box(st, face + aisle * 0.08, _flat(across, aisle, PLAQUE.x + 0.5, PLAQUE.y + 0.5, 0.16), GILT, GILDED)
		_box(st, face + aisle * 0.2, _flat(across, aisle, PLAQUE.x, PLAQUE.y, 0.12), BRONZE, ROUGH)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(FOOT.x, TOP_Y, FOOT.z)
		cs.shape = shape
		cs.position = at + Vector3(0, TOP_Y * 0.5, 0)
		body.add_child(cs)
		var plaque := _label(at + Vector3(0, PLAQUE_Y + 0.8, 0) + aisle * (SHAFT.z * 0.5 + 0.3), aisle, 96, 0.0125)
		plaque.name = "Plaque%d" % i
		var sub := _label(at + Vector3(0, PLAQUE_Y - 0.05, 0) + aisle * (SHAFT.z * 0.5 + 0.3), aisle, 64, SUB_PX)
		sub.name = "Sub%d" % i
		sub.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.width = (PLAQUE.x - 0.6) / SUB_PX
		sub.modulate = Color(0.95, 0.86, 0.66)
		var titan := str((roster[i] as Dictionary).get("id", "")) if i < roster.size() else ""
		plinths.append({"titan": titan, "at": at, "plaque": plaque, "sub": sub, "trophy": null, "ghost": null})
		if i == PLINTHS.size() - 1:
			continue   # FIX2: the Worldbreaker's banners hang either side of the kings' carving behind him instead
		# the standard behind it: a gilt pole and crossbar, the banner hung from the bar toward the aisle
		var pole := at - aisle * STANDARD_BACK
		_box(st, pole + Vector3(0, 1.0, 0), Vector3(3.0, 2.0, 3.0), STONE_DARK, DRESSED)
		_box(st, pole + Vector3(0, POLE_H * 0.5, 0), Vector3(0.9, POLE_H, 0.9), BRONZE, ROUGH)
		var bar := pole + Vector3(0, POLE_H - 2.2, 0) + aisle * 0.7
		_box(st, bar, across * (BANNER.x + 2.0) + (Vector3.ONE - across) * 0.6, GILT, GILDED)
		_box(st, pole + Vector3(0, POLE_H + 1.2, 0), Vector3(1.6, 2.4, 1.6), GILT, GILDED, Basis(Vector3.UP, PI * 0.25))
		var pcs := CollisionShape3D.new()
		var pshape := BoxShape3D.new()
		pshape.size = Vector3(2.0, POLE_H, 2.0)
		pcs.shape = pshape
		pcs.position = pole + Vector3(0, POLE_H * 0.5, 0)
		body.add_child(pcs)
		cloth.append({"top": bar + Vector3(0, -0.4, 0) + aisle * 0.5, "n": aisle, "size": BANNER,
			"col": HEAVEN_BLUE, "phase": float(i) * 1.7})
	# the great banners: on the gate's piers, facing into the gateway, and flanking the kings' carving (FIX2: those
	# two are the Worldbreaker's, in royal purple - his standard on the dais stood in front of the carving)
	for b: Array in [[Vector3(22.0, 39.0, -17.3), Vector3(0, 0, 1)], [Vector3(22.0, 39.0, 9.3), Vector3(0, 0, -1)],
			[Vector3(147.4, 46.0, -31.0), Vector3(-1, 0, 0)], [Vector3(147.4, 44.0, 23.0), Vector3(-1, 0, 0)]]:
		var top := place(b[0])
		var n: Vector3 = b[1]
		var big := Vector2(7.5, 28.0) if float(b[0].x) < 30.0 else Vector2(10.0, 34.0)
		var along := n.cross(Vector3.UP).abs()
		_box(st, top + Vector3(0, 0.3, 0) + n * 0.4, along * (big.x + 1.6) + (Vector3.ONE - along) * 0.5, GILT, GILDED)
		cloth.append({"top": top + n * 0.5, "n": n, "size": big, "col": HEAVEN_BLUE if float(b[0].x) < 30.0 else ROYAL,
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
	_shaft_mat.set_shader_parameter("strength", 0.22)
	shafts = MeshInstance3D.new()
	shafts.name = "TrophyLight"
	shafts.material_override = _shaft_mat
	shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shafts.visibility_range_end = 420.0
	add_child(shafts)
	var glow := OmniLight3D.new()
	glow.name = "HallGlow"
	glow.light_color = Color(1.0, 0.8, 0.52)
	glow.light_energy = 1.6
	glow.position = place(Vector3(78, 30, -4))
	glow.omni_range = 80.0
	glow.omni_attenuation = 1.4
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 260.0
	glow.distance_fade_length = 60.0
	add_child(glow)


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
	l.visibility_range_end = 240.0
	add_child(l)
	return l


## His hearth: a raised ring of dressed stone with a gilt rim round a bed of embers and logs, and over it a giant's
## iron cauldron on its tripod.
func _build_hearth(st: SurfaceTool) -> void:
	hearth_at = JackPlaces.castle_point(HEARTH)
	var blocks := 16
	for k in blocks:
		var a := TAU * (float(k) + 0.5) / float(blocks)
		var b := Basis(Vector3.UP, -a)
		var p := hearth_at + Vector3(cos(a) * 7.4, 0, sin(a) * 7.4)
		_box(st, p + Vector3(0, 0.9, 0), Vector3(2.6, 1.8, 3.2), STONE_DARK, DRESSED, b)
		_box(st, p + Vector3(0, 2.05, 0), Vector3(3.2, 0.5, 3.4), STONE, DRESSED, b)
		_box(st, p + Vector3(0, 2.4, 0), Vector3(3.3, 0.2, 1.0), GILT, GILDED, b)
	# the hearthstone under the fire
	_box(st, hearth_at + Vector3(0, 0.25, 0), Vector3(11.0, 0.5, 11.0), STONE_DARK, ROUGH, Basis(Vector3.UP, PI * 0.125))
	# the tripod's three iron legs (gilt-shod feet) meeting over the fire
	var apex := hearth_at + Vector3(0, 15.0, 0)
	for k in 3:
		var a := TAU * float(k) / 3.0 + 0.4
		var foot := hearth_at + Vector3(cos(a) * 7.8, 2.4, sin(a) * 7.8)
		var mid := (foot + apex) * 0.5
		var dir := (apex - foot).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		_box(st, mid, Vector3(0.8, foot.distance_to(apex) + 1.0, 0.8), BRONZE, ROUGH, Basis(side, dir, side.cross(dir)))
		_box(st, foot, Vector3(1.4, 1.0, 1.4), GILT, GILDED)
	_box(st, apex + Vector3(0, 0.4, 0), Vector3(1.8, 1.2, 1.8), GILT, GILDED)


func _build_fire() -> void:
	fire = Node3D.new()
	fire.name = "Hearth"
	fire.position = hearth_at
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
	_fire_light.omni_range = 46.0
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
	banners.visibility_range_end = 900.0
	add_child(banners)


func _build_ring() -> void:
	var ring := MeshInstance3D.new()
	ring.name = "WayDown"
	var torus := TorusMesh.new()
	torus.inner_radius = 6.6
	torus.outer_radius = 7.6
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
	cyl.top_radius = 6.8
	cyl.bottom_radius = 7.1
	cyl.height = 40.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	beam.position = ring_at + Vector3(0, 20.0, 0)
	var bm := _plain(Color(1.0, 0.86, 0.5, 0.16), 0.0, 1.0, Color(1.0, 0.82, 0.45), 0.6)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)


## A castle-local point (x and z from the stalk's root, y up from the castle's floor) in the world.
static func place(local: Vector3) -> Vector3:
	return JackPlaces.castle_point(local) + Vector3(0, local.y, 0)


## Shows what GiantHome.hall says: each plinth's plaque, the trophies standing on theirs, the silhouettes of those
## still to win, and the gods' light on each trophy shown. Returns the plinths whose trophy appeared now.
func refresh(flags: Dictionary, eq: Dictionary) -> PackedInt32Array:
	var rows := GiantHome.hall(flags, eq)
	var appeared := PackedInt32Array()
	for i in mini(rows.size(), plinths.size()):
		var row: Dictionary = rows[i]
		var pl: Dictionary = plinths[i]
		var trophy: Dictionary = row.trophy
		if not bool(row.slain):
			_set_text(pl.plaque as Label3D, "?", 0.0125, 150)
			(pl.sub as Label3D).text = STILL_OUT
		else:
			_set_text(pl.plaque as Label3D, str(row.name).to_upper(), 0.0125, 96)
			(pl.sub as Label3D).text = WORN if bool(row.worn) else str(trophy.get("name", ""))
		var have: Node3D = pl.trophy
		if bool(row.shown) and have == null:
			pl.trophy = _trophy_for(trophy, pl.at as Vector3, false)
			appeared.append(i)
		elif not bool(row.shown) and have != null:
			have.queue_free()
			pl.trophy = null
		var ghost_want := not bool(row.slain) and not trophy.is_empty()
		var ghost: Node3D = pl.ghost
		if ghost_want and ghost == null:
			pl.ghost = _trophy_for(trophy, pl.at as Vector3, true)
		elif not ghost_want and ghost != null:
			ghost.queue_free()
			pl.ghost = null
	_refresh_shafts()
	return appeared


## A plaque line: its text at `size`, its pixel size cut down so a long name stays on the plate.
static func _set_text(l: Label3D, text: String, px: float, size: int) -> void:
	l.text = text
	l.font_size = size
	var width_m := PLAQUE.x - 0.6
	# (a capital is about 0.62 of the font's size wide)
	l.pixel_size = minf(px, width_m / (float(maxi(text.length(), 1)) * float(size) * 0.62))


## How many trophies stand on their plinths now.
func shown_count() -> int:
	var n := 0
	for pl: Dictionary in plinths:
		if pl.trophy != null:
			n += 1
	return n


## How many silhouettes of trophies still to win stand on their plinths now.
func ghost_count() -> int:
	var n := 0
	for pl: Dictionary in plinths:
		if pl.ghost != null:
			n += 1
	return n


## Plinth `i`'s place for the giant to stand and press E (on the nave's side).
func spot_at(i: int) -> Vector3:
	var at: Vector3 = plinths[i].at
	return at + _aisle(i) * (FOOT.z * 0.5 + 3.0)


## Where plinth `i`'s trophy floats (its middle).
func trophy_point(i: int) -> Vector3:
	return (plinths[i].at as Vector3) + Vector3(0, TOP_Y + FLOAT_M, 0)


## The way plinth `i`'s plaque faces: toward the nave's middle line (the dais's, west down the hall).
static func _aisle(i: int) -> Vector3:
	if PLINTHS[i].y > 0.0:
		return Vector3(-1, 0, 0)
	return Vector3(0, 0, 1) if PLINTHS[i].z < -4.0 else Vector3(0, 0, -1)


## The gods' light falling on each trophy shown: one mesh of crossed quads (jack_light_shaft.gdshader), made again
## only when the shown set changes.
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
		var from := foot + Vector3(-5.0, 64.0, 0.0) + _aisle(i) * 3.0
		var up := (from - foot).normalized()
		for k in 2:
			var side := up.cross(Vector3.UP).normalized().rotated(up, PI * 0.5 * float(k)) * 4.6
			var n := side.cross(up).normalized()
			var corners := [from - side, from + side, foot + side, foot - side]
			var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for idx: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(n)
				st.set_uv(uvs[idx])
				st.add_vertex(corners[idx])
	shafts.mesh = st.commit()


## A trophy over its plinth: the titan's relic as a great faceted stone at its middle and each ring, torc or bone (the
## giant's own part mesh) stood up round it to face the hall. `ghost`: its still, dark silhouette (a trophy still to
## win), with no glow under it.
func _trophy_for(trophy: Dictionary, at: Vector3, ghost: bool) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Ghost" if ghost else "Trophy"
	holder.position = at + Vector3(0, TOP_Y + FLOAT_M, 0)
	add_child(holder)
	var rec := Armour.piece(str(trophy.get("piece", "")))
	var look: Dictionary = rec.get("look", {}) if typeof(rec.get("look")) == TYPE_DICTIONARY else {}
	var rings: Array = []
	for m: Variant in look.get("meshes", []):
		var mesh_name := str(m)
		if mesh_name.begins_with("Armour_"):
			var relic := _relic(mesh_name)
			relic.scale = Vector3.ONE * RELIC_K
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
	for k in rings.size():
		var mi: MeshInstance3D = rings[k]
		var box := mi.mesh.get_aabb()
		var big := maxf(box.size.x, maxf(box.size.y, box.size.z))
		var b := Basis(Vector3.RIGHT, deg_to_rad(STAND_DEG)).scaled(Vector3.ONE * TROPHY_M / maxf(big, 0.01))
		var side := Vector3((float(k) - float(rings.size() - 1) * 0.5) * TROPHY_M * 0.55, 0, 0)
		mi.transform = Transform3D(b, side - b * box.get_center())
		holder.add_child(mi)
	holder.rotation.y = at.x * 0.37
	if ghost:
		return holder
	# a soft gold glow under it, on the plinth's gilt
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	var q := QuadMesh.new()
	q.size = Vector2(9.0, 9.0)
	q.orientation = PlaneMesh.FACE_Y
	halo.mesh = q
	halo.position = Vector3(0, -FLOAT_M + 0.12, 0)
	halo.material_override = _glow_mat(Color(1.0, 0.78, 0.4), 0.9)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(halo)
	return holder


## A trophy newly set on plinth `i`: a burst of gold light on it, a ring of light running out over the plinth and the
## harp's chime. Engine tweens only; its nodes go when it is done.
func flare(i: int) -> void:
	if i < 0 or i >= plinths.size() or not is_inside_tree():
		return
	var at := trophy_point(i)
	var burst := OmniLight3D.new()
	burst.name = "Flare"
	burst.light_color = LIGHT_GOLD
	burst.light_energy = 0.0
	burst.omni_range = 34.0
	burst.position = at
	add_child(burst)
	var ring := MeshInstance3D.new()
	ring.name = "FlareRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 3.6
	torus.outer_radius = 4.2
	torus.rings = 32
	ring.mesh = torus
	ring.position = (plinths[i].at as Vector3) + Vector3(0, TOP_Y + 0.4, 0)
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
	if trophy != null:
		trophy.scale = Vector3.ONE * 0.6
		create_tween().tween_property(trophy, "scale", Vector3.ONE, FLARE_S * 0.5).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
	var a := get_node_or_null("/root/Audio")
	if a != null and a.has_method("play"):
		a.call("play", FLARE_CUE, at, {"reason": "home", "pitch": 0.9 + 0.04 * float(i % 4)})


func _process(delta: float) -> void:
	_t += delta
	for pl: Dictionary in plinths:
		var tr: Node3D = pl.trophy
		if tr != null and is_instance_valid(tr):
			tr.rotation.y += SPIN * delta
			tr.position.y = (pl.at as Vector3).y + TOP_Y + FLOAT_M + sin(_t * 0.8 + (pl.at as Vector3).x) * 0.35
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
