class_name TitanRemains
extends Interactable
## C5 fix-up (docs/systems/C5.md §1.7): what is left of a fallen titan where he was fought - a low heap of broken
## pieces in his own colour (stone, bark, ice, bronze...) that TitanSalvage sets down at his site. While there is
## something to take it glints: a few soft motes of light rise slowly over it, like dust in sunlight. Walking up to
## it the prompt reads "[E] Harvest Stoneback's remains"; once harvested the glint stops and the prompt says when it
## will be ready again ("Ready again in about 4 minutes", without a key: nothing to press). E calls
## TitanSalvage.harvest. Built in code (no scene): Visual/Heap (the pieces) and Visual/Glint (CPUParticles3D).

const RADIUS_M := 13.0
const HEAP_R := 7.0
## The heap's colour for each titan (his stone, bark, ice...); others a weathered grey-brown.
const TINTS := {"titan.stoneback": Color(0.52, 0.49, 0.44), "titan.ogre_king": Color(0.45, 0.36, 0.28),
	"titan.rootwarden": Color(0.36, 0.30, 0.22), "titan.bastion": Color(0.62, 0.58, 0.50),
	"titan.frostbound": Color(0.70, 0.78, 0.84), "titan.harrok": Color(0.34, 0.33, 0.32),
	"titan.stormcaller": Color(0.38, 0.46, 0.40), "titan.cinder": Color(0.24, 0.20, 0.19),
	"titan.hollow": Color(0.55, 0.48, 0.34), "titan.worldbreaker": Color(0.30, 0.29, 0.30)}
const GLINT := Color(1.0, 0.94, 0.78)

var titan_id := ""
## The play time now (WanderDirector.clock_s when not set; tests set their own).
var clock := Callable()
var _glint: CPUParticles3D


func _init() -> void:
	radius_m = RADIUS_M
	priority = 40


func _ready() -> void:
	interact_id = "salvage." + titan_id.get_slice(".", 1)
	_build()
	refresh()


func _titan() -> Dictionary:
	return CraftGuide.titan(titan_id)


func _now_s() -> float:
	return float(clock.call()) if clock.is_valid() else WanderDirector.clock_s()


func left_s() -> float:
	return TitanSalvage.left_s(_titan(), _now_s())


func is_ready() -> bool:
	return left_s() <= 0.0


## The glint on while there is something to take.
func refresh() -> void:
	if _glint != null:
		_glint.emitting = is_ready()


func glinting() -> bool:
	return _glint != null and _glint.emitting


func offered(_player: GiantPlayer) -> bool:
	return CraftGuide.is_defeated(_titan())


func can_interact(_player: GiantPlayer) -> bool:
	return is_ready()


## True when the prompt is a note only (nothing to press): not ready yet (InteractPrompt shows it without a key).
func note_only(_player: GiantPlayer) -> bool:
	return not is_ready()


func prompt_text(_player: GiantPlayer) -> String:
	if is_ready():
		return "Harvest %s's remains" % TextUtil.mid_sentence(str(_titan().get("display_name", "")))
	return CraftMarks.ready_text(left_s())


func blocked_reason(_player: GiantPlayer) -> String:
	return CraftMarks.ready_text(left_s())


func interact(_player: GiantPlayer) -> void:
	TitanSalvage.harvest(_titan(), _now_s())
	refresh()


# --------------------------------------------------------------------------- the heap and its glint

func _build() -> void:
	var visual := Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	var heap := Node3D.new()
	heap.name = "Heap"
	visual.add_child(heap)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(titan_id)
	var tint: Color = TINTS.get(titan_id, Color(0.48, 0.44, 0.38))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.92
	var dark := StandardMaterial3D.new()
	dark.albedo_color = tint.darkened(0.45)
	dark.roughness = 0.95
	# the broken pieces: low, flattened lumps round a middle, and a few slabs standing askew
	for k in 7:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radial_segments = 10
		s.rings = 6
		m.mesh = s
		var a := TAU * float(k) / 7.0 + rng.randf_range(-0.3, 0.3)
		var r := rng.randf_range(0.4, 1.0) * HEAP_R * (0.3 if k == 0 else 1.0)
		var w := rng.randf_range(1.8, 3.2) * (1.4 if k == 0 else 1.0)
		m.scale = Vector3(w, w * rng.randf_range(0.35, 0.55), w * rng.randf_range(0.7, 1.0))
		m.position = Vector3(cos(a) * r, m.scale.y * 0.25, sin(a) * r)
		m.rotation.y = rng.randf_range(0.0, TAU)
		m.material_override = mat if k % 3 != 2 else dark
		m.visibility_range_end = 700.0
		heap.add_child(m)
	for k in 3:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(rng.randf_range(2.4, 3.8), rng.randf_range(3.2, 5.0), rng.randf_range(0.5, 0.9))
		m.mesh = b
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(1.2, 4.0)
		m.position = Vector3(cos(a) * r, b.size.y * 0.3, sin(a) * r)
		m.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.0, TAU), rng.randf_range(-0.5, 0.5))
		m.material_override = mat
		m.visibility_range_end = 700.0
		heap.add_child(m)
	# the glint: a dozen soft motes rising slowly over the heap, fading in and out
	_glint = CPUParticles3D.new()
	_glint.name = "Glint"
	_glint.add_to_group(FarSleep.PARTICLE_GROUP)   # PERF5: a quarter of the work far from the giant
	_glint.amount = 18
	_glint.lifetime = 2.6
	_glint.preprocess = 2.6
	_glint.randomness = 0.6
	_glint.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_glint.emission_box_extents = Vector3(HEAP_R * 0.8, 0.8, HEAP_R * 0.8)
	_glint.position = Vector3(0.0, 2.0, 0.0)
	_glint.direction = Vector3.UP
	_glint.spread = 25.0
	_glint.gravity = Vector3(0.0, 0.25, 0.0)
	_glint.initial_velocity_min = 0.2
	_glint.initial_velocity_max = 0.6
	_glint.scale_amount_min = 0.7
	_glint.scale_amount_max = 1.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(GLINT, 0.0))
	ramp.set_color(1, Color(GLINT, 0.0))
	ramp.add_point(0.3, Color(GLINT, 0.85))
	ramp.add_point(0.65, Color(GLINT, 0.55))
	_glint.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.vertex_color_use_as_albedo = true
	pm.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
	pm.albedo_texture = _dot()
	pm.no_depth_test = false
	quad.material = pm
	_glint.mesh = quad
	_glint.visibility_range_end = 400.0
	visual.add_child(_glint)


## A soft round mote: white in the middle, nothing at the edge.
static func _dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 1, 1, 0.7))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 32
	t.height = 32
	return t
