class_name HomeSky
extends Node3D
## HOME2 (docs/systems/HOME2.md): what the giant sees from his home - the world far below his castle under a sea of
## clouds, open here and there so the land shows through the gaps, the world's own far peaks and cliffs standing up
## out of it. One mesh, one draw call (home_cloud_sea.gdshader), shown only while he is home
## (HomeSite.set_home_view): from the ground the sky stays as it was. Built once, in code; no per-frame script.

const SEA_BELOW_M := 105.0
const SEA_INNER_M := 700.0
const SEA_OUTER_M := 2300.0
## The cumulus banks heaped round below the castle (JackClouds' own puffs and material): how many, how far out, how
## big, and how far under the floor their bases and tops are (HOME3: the ring pushed out past the bigger castle, whose
## east end is 135 m from its middle).
const BANKS := 12
const BANK_RING_M := Vector2(380.0, 1400.0)
const BANK_SIZE_M := Vector2(200.0, 380.0)
const BANK_BASE_M := 150.0
const BANK_TOP_M := Vector2(60.0, 20.0)

var sea: MeshInstance3D = null
var banks: MeshInstance3D = null
var bank_material: ShaderMaterial = null
var centre := Vector3.ZERO


func _ready() -> void:
	name = "HomeSky"
	_build()
	visible = false


func _build() -> void:
	centre = JackPlaces.castle_point(JackPlaces.CASTLE_OFFSET)
	var sea_y := centre.y - SEA_BELOW_M
	sea = MeshInstance3D.new()
	sea.name = "CloudSea"
	sea.mesh = _ring(Vector3(centre.x, sea_y, centre.z), SEA_INNER_M, SEA_OUTER_M, 64, 10)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/home_cloud_sea.gdshader") as Shader
	sm.set_shader_parameter("centre", centre)
	sm.set_shader_parameter("inner_m", SEA_INNER_M)
	sm.set_shader_parameter("outer_m", SEA_OUTER_M)
	var to_sun := -HomeLook.SUN_DIR.normalized()
	sm.set_shader_parameter("sun_xz", Vector2(to_sun.x, to_sun.z))
	sea.material_override = sm
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.custom_aabb = AABB(Vector3(-SEA_OUTER_M, -10, -SEA_OUTER_M) + Vector3(centre.x, sea_y, centre.z),
		Vector3(SEA_OUTER_M * 2.0, 20.0, SEA_OUTER_M * 2.0))
	add_child(sea)
	# the near sea: cumulus banks heaped round under the castle, open between them so the world shows far below
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var puffs: Array = []
	for k in BANKS:
		var yaw := TAU * (float(k) + rng.randf_range(-0.25, 0.25)) / float(BANKS)
		var dist := rng.randf_range(BANK_RING_M.x, BANK_RING_M.y)
		var c := Vector2(centre.x + cos(yaw) * dist, centre.z + sin(yaw) * dist)
		var half := Vector2(rng.randf_range(BANK_SIZE_M.x, BANK_SIZE_M.y), rng.randf_range(BANK_SIZE_M.x, BANK_SIZE_M.y)) * 0.5
		var top := centre.y - rng.randf_range(BANK_TOP_M.y, BANK_TOP_M.x)
		puffs.append_array(JackClouds.cumulus(c - half, c + half, centre.y - BANK_BASE_M, top, rng, 8, 0.5))
	banks = MeshInstance3D.new()
	banks.name = "CloudBanks"
	banks.mesh = JackClouds.bank(puffs, 4243)
	bank_material = JackClouds.material(0.0, 1.0, true)   # (FIX2: clear of the world's fog, as the sea is)
	banks.material_override = bank_material
	banks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(banks)


## Shown while he is home (the banks lit from the sun as it is then: the evening's, when HomeLook has set it).
func set_shown(on: bool) -> void:
	visible = on
	if on and is_inside_tree():
		JackClouds.light_from_sun(bank_material, get_tree())


## A flat ring of quads at `at`, from radius r0 to r1 (`seg` round, `rings` out, closer near the middle), facing up.
static func _ring(at: Vector3, r0: float, r1: float, seg: int, rings: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rings:
		var a0 := r0 + (r1 - r0) * pow(float(j) / float(rings), 1.6)
		var a1 := r0 + (r1 - r0) * pow(float(j + 1) / float(rings), 1.6)
		for i in seg:
			var t0 := TAU * float(i) / float(seg)
			var t1 := TAU * float(i + 1) / float(seg)
			var p00 := at + Vector3(cos(t0) * a0, 0, sin(t0) * a0)
			var p01 := at + Vector3(cos(t1) * a0, 0, sin(t1) * a0)
			var p10 := at + Vector3(cos(t0) * a1, 0, sin(t0) * a1)
			var p11 := at + Vector3(cos(t1) * a1, 0, sin(t1) * a1)
			for p: Vector3 in [p00, p10, p11, p00, p11, p01]:
				st.set_normal(Vector3.UP)
				st.add_vertex(p)
	return st.commit()
