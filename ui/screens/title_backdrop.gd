class_name TitleBackdrop
extends Node3D
## OPEN1: the title's backdrop - a small 3D scene behind the menu instead of a grey void: the giant standing in the
## column of golden light the gods sent him down in (HeavenLight), at dusk, on a hill of the Hollow with cliffs and
## pines round it and a few of the Valley's people at his feet looking up, the camera low and drifting slowly
## (DRIFT_S a sway). The giant wears the look a New Game starts with (TitleScreen.starter_appearance()). main.gd adds
## it in title mode when there is a display (wanted()); it has its own environment, sun and camera and is freed with
## the title's scene. Presentation only: nothing reads it, it saves nothing.

const GROUP := "title_backdrop"
## The giant's size against the people at his feet: a titan to come (stage 3's height).
const GIANT_STAGE := 3
const DRIFT_S := 46.0
const DRIFT_DEG := 7.0
const CAMERA_FOV := 42.0
## Where the camera looks from, and at, round the giant at the origin (his height: about 8 m).
const EYE := Vector3(6.5, 1.1, 21.0)
const LOOK := Vector3(-4.2, 6.2, 0.0)
const GRASS := Color(0.30, 0.36, 0.22)
const CLIFF := Color(0.42, 0.38, 0.34)
const PINE := Color(0.16, 0.30, 0.18)
const BARK := Color(0.30, 0.22, 0.15)
## The people at his feet, their backs to the camera, looking up at him: [variant, place, yaw].
## (A person faces +Z: 180 turns him to the giant.)
const PEOPLE := [["villager_a", Vector3(-2.4, 0.0, 6.2), 195.0], ["villager_c", Vector3(1.4, 0.0, 7.6), 170.0],
	["villager_e", Vector3(-5.2, 0.0, 8.8), 200.0], ["villager_b", Vector3(3.8, 0.0, 5.0), 150.0]]
## How strong the column of light is behind the menu (the giant must still read in it).
const LIGHT_STRENGTH := 0.42

## Tests make it without a display. Reset it after use.
static var force := false

var camera: Camera3D
var giant: GiantModel = null
var light: HeavenLight
var people: Array[PersonModel] = []
var _t := 0.0


## True when the title should have it (a display, or `force`).
static func wanted() -> bool:
	return force or DisplayServer.get_name() != "headless"


func _ready() -> void:
	name = "TitleBackdrop"
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_environment()
	_ground()
	_scenery()
	_giant()
	_people()
	light = HeavenLight.new()
	light.name = "GoldenLight"
	light.setup(5.5, 150.0)
	add_child(light)
	light.set_state(LIGHT_STRENGTH, 1.0)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = CAMERA_FOV
	camera.near = 0.2
	camera.far = 1200.0
	add_child(camera)
	camera.make_current()
	_place_camera(0.0)


func _process(delta: float) -> void:
	_t += delta
	_place_camera(_t)


## The camera at time `t`: a slow sway round the giant and a slight rise and fall.
func _place_camera(t: float) -> void:
	if camera == null:
		return
	var a := deg_to_rad(DRIFT_DEG) * sin(TAU * t / DRIFT_S)
	var eye := Basis(Vector3.UP, a) * EYE + Vector3(0.0, 0.35 * sin(TAU * t / (DRIFT_S * 0.7)), 0.0)
	camera.global_transform = Transform3D(Basis(), eye).looking_at(LOOK, Vector3.UP)


func _environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.13, 0.17, 0.30)
	sky_mat.sky_horizon_color = Color(0.86, 0.58, 0.36)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_horizon_color = Color(0.55, 0.42, 0.30)
	sky_mat.ground_bottom_color = Color(0.14, 0.12, 0.10)
	sky_mat.sun_angle_max = 18.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.70, 0.52, 0.40)
	env.fog_depth_begin = 60.0
	env.fog_depth_end = 420.0
	env.fog_density = 0.9
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-14.0, -128.0, 0.0)
	sun.light_color = Color(1.0, 0.72, 0.48)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)


func _ground() -> void:
	var g := MeshInstance3D.new()
	g.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	g.mesh = plane
	g.material_override = _mat(GRASS)
	add_child(g)
	# the Cradle's ring of dark stone he stands on
	var ring := MeshInstance3D.new()
	ring.name = "Cradle"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 7.5
	cyl.bottom_radius = 7.8
	cyl.height = 0.2
	cyl.radial_segments = 10
	ring.mesh = cyl
	ring.material_override = _mat(Color(0.34, 0.33, 0.31))
	add_child(ring)


func _scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# cliffs: a ring of broken walls round the Hollow, far enough for the haze
	for i in 11:
		var ang := deg_to_rad(-80.0 + i * 26.0)
		var r := rng.randf_range(70.0, 110.0)
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var h := rng.randf_range(22.0, 48.0)
		bm.size = Vector3(rng.randf_range(30.0, 55.0), h, rng.randf_range(14.0, 24.0))
		box.mesh = bm
		box.material_override = _mat(CLIFF.darkened(rng.randf_range(0.0, 0.25)))
		box.position = Vector3(sin(ang) * r, h * 0.5 - 1.0, -cos(ang) * r)
		box.rotation = Vector3(0.0, -ang + rng.randf_range(-0.3, 0.3), 0.0)
		add_child(box)
	# far mountains
	for i in 7:
		var ang := deg_to_rad(-70.0 + i * 24.0 + rng.randf_range(-8.0, 8.0))
		var m := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = rng.randf_range(70.0, 120.0)
		cone.height = rng.randf_range(90.0, 160.0)
		cone.radial_segments = 7
		m.mesh = cone
		m.material_override = _mat(Color(0.36, 0.34, 0.38))
		m.position = Vector3(sin(ang) * 330.0, cone.height * 0.5 - 4.0, -cos(ang) * 330.0)
		add_child(m)
	# pines on the slopes, nearer ones small beside him
	for i in 34:
		var ang := rng.randf_range(-PI * 0.55, PI * 0.55)
		var r := rng.randf_range(16.0, 60.0)
		var at := Vector3(sin(ang) * r, 0.0, -cos(ang) * r)
		if at.distance_to(EYE) < 14.0:
			continue
		_pine(at, rng.randf_range(4.5, 8.5))


func _pine(at: Vector3, h: float) -> void:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = h * 0.04
	tm.bottom_radius = h * 0.06
	tm.height = h * 0.3
	tm.radial_segments = 6
	trunk.mesh = tm
	trunk.material_override = _mat(BARK)
	trunk.position = Vector3(0.0, h * 0.15, 0.0)
	root.add_child(trunk)
	for k in 3:
		var tier := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = h * (0.34 - k * 0.08)
		cm.height = h * 0.42
		cm.radial_segments = 7
		tier.mesh = cm
		tier.material_override = _mat(PINE.lightened(k * 0.04))
		tier.position = Vector3(0.0, h * (0.42 + k * 0.2), 0.0)
		root.add_child(tier)


func _giant() -> void:
	var scene := load(CutsceneScreen.GIANT_MODEL) as PackedScene
	giant = scene.instantiate() as GiantModel if scene != null else null
	if giant == null:
		return
	var holder := Node3D.new()
	holder.name = "Giant"
	add_child(holder)
	holder.add_child(giant)
	var record := TitleScreen.starter_appearance()
	var look := Appearance.to_look(record if not record.is_empty() else Appearance.default_record())
	if GiantLook.materials(giant).is_empty():
		GiantLook.build_materials(giant, giant.index, "auto")
	GiantLook.apply(giant, giant.index, look)
	giant.play_idle()
	holder.scale = Vector3.ONE * GiantPreview.stage_scale(GiantPreview.stage_profile(GIANT_STAGE))
	holder.rotation_degrees = Vector3(0.0, 168.0, 0.0)


func _people() -> void:
	for spec: Array in PEOPLE:
		var p := PersonModel.acquire("villager", str(spec[0]))
		if p == null:
			continue
		var holder := Node3D.new()
		holder.position = spec[1]
		holder.rotation_degrees = Vector3(0.0, float(spec[2]), 0.0)
		add_child(holder)
		holder.add_child(p)
		holder.scale = Vector3.ONE * p.natural_scale()
		people.append(p)
		var ap := p.player()
		var idle := StringName(String(PersonModel.LIBRARY) + "/idle")
		if ap != null and ap.has_animation(idle):
			ap.play(idle)
			ap.seek(randf() * 1.5, true)


func _exit_tree() -> void:
	for p in people:
		PersonModel.release(p)
	people.clear()


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m
