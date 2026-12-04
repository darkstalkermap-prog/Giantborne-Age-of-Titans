extends Node
## U1: the pictures' driver (docs/systems/U1.md §3.1) - run by tools/u1_stills.gd with --u1-driver=pictures in the
## sandbox. For every shot of SHOTS it stages the giant (his growth stage, the ability learned and put in slot 1, his
## pools full and his cooldowns clear), stands a few soldiers (their AI off) before him, frames him with a camera of
## its own from the shot's angle, presses the shot's input through the router and saves raw frames at four moments of
## the move (mid wind-up, the strike, and two after it) as <out>/<shot>_<0..3>.png at the window's size (720 x 720).
## tools/u1_pictures.py then picks a moment, crops, grades and shrinks each into assets/ui/pictures/.
##
##   xvfb-run -a -s "-screen 0 720x720x24" tools/gd.sh --path . --rendering-driver opengl3 --resolution 720x720 \
##     --audio-driver Dummy -s res://tools/u1_stills.gd -- --no-user-settings --mode=sandbox --no-cutscenes \
##     --u1-driver=pictures --u1-out=<dir> [--u1-shots=heavy_footfall,block,...]
##
## --u1-shots=titans renders the titans' portraits instead: every titan of data/titans/titan_roster.json from its own
## enemy scene (its AI off, idle), three-quarter and a little from below on a stage of its own world with a clear
## ground (only the floor under its feet holds it up), saved as <out>/portrait_<name>.png at PORTRAIT
## (tools/u1_pictures.py shrinks them into assets/ui/titans/).
##
## Prints U1_PICTURES {"shots": [...]} when done.

const PREFIX := "U1_PICTURES "
const SOLDIER := "res://scenes/enemies/soldier.tscn"
const LIB_PATH := "res://data/progression/progression_default.json"
## The poses that are no ability: [edge (or hold), angle].
const POSES := {
	"pose_light": {"edges": [[0, &"light"], [14, &"light"]], "angle": "left"},
	"pose_heavy": {"edges": [[0, &"heavy"]], "angle": "low"},
	"pose_fury": {"edges": [[0, &"heavy"]], "angle": "right"},
	"pose_block": {"hold": &"block", "edges": [[0, &"block_press"]], "angle": "front"},
	"pose_stand": {"edges": [], "angle": "low"},
	"pose_unaligned": {"edges": [], "angle": "front"},
	"pose_sprint": {"move": true, "angle": "right"},
}
## Each ability's extra shot from another angle (the pictures of the talents that are its passive kin: SkillPictures),
## as "<id>@<angle>".
const ALTS := ["ability.stone_skin@low", "ability.ancestral_mend@front", "ability.ancestral_mend@low",
	"ability.thunder_roar@right", "ability.runic_bolt@right", "ability.titan_surge@low", "ability.primal_regrowth@low",
	"ability.rune_lance@low", "ability.storm_call@right", "ability.bulwark@right", "ability.boulder_hurl@right",
	"ability.titan_stomp@low", "ability.shoulder_charge@right"]
const MAX_FRAMES := 150
## The pictures' own stage, far from the sandbox's arena: a wide field of dark earth under a pale overcast sky.
const STAGE_AT := Vector3(2400.0, 0.0, 2400.0)
## The moves that show nothing on the giant (a ward, a heal, a surge) are shown by a glow over his skin, for the
## picture only: id -> colour.
const GLOWS := {
	"ability.stone_skin": Color(0.72, 0.7, 0.62), "ability.ancestral_mend": Color(0.45, 1.0, 0.55),
	"ability.titan_surge": Color(1.0, 0.72, 0.28), "ability.bulwark": Color(0.6, 0.75, 1.0),
	"ability.stonewall_stance": Color(0.78, 0.74, 0.66), "ability.primal_regrowth": Color(0.55, 0.95, 0.35),
	"ability.bedrock_ward": Color(0.85, 0.6, 0.32), "ability.wild_surge": Color(1.0, 0.32, 0.2),
}
const GLOW_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back;
uniform vec4 glow : source_color = vec4(1.0);
void vertex() {
	VERTEX += NORMAL * 0.025;   // (over the skin, never fighting it for depth)
}
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = glow.rgb * (0.07 + rim * 1.3);
	ALPHA = 1.0;
}
"""
const ROSTER := "res://data/titans/titan_roster.json"
const PORTRAIT := Vector2i(640, 800)

var out_dir := ""
var only := PackedStringArray()
var _written := PackedStringArray()
var _p: GiantPlayer
var _cam: Camera3D
var _soldiers: Array[Node3D] = []
var _home := Vector3.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--u1-out="):
			out_dir = arg.substr(9)
		elif arg.begins_with("--u1-shots="):
			only = arg.substr(11).split(",", false)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://u1_pictures")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Every shot: [name, ability id or "", stage, angle].
func shots() -> Array:
	var out: Array = []
	var lib: Array = (JSON.parse_string(FileAccess.get_file_as_string(LIB_PATH)) as Dictionary).ability_library
	for id: String in lib:
		out.append([id.trim_prefix("ability."), id, _stage_of(id), _angle_of(id)])
	for alt: String in ALTS:
		var id := alt.get_slice("@", 0)
		out.append([id.trim_prefix("ability.") + "_" + alt.get_slice("@", 1), id, _stage_of(id), alt.get_slice("@", 1)])
	for k: String in POSES:
		out.append([k, "", 1, str(POSES[k].angle)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) < int(b[2]))
	return out


func _stage_of(id: String) -> int:
	var def := GameData.get_action(id)
	return maxi(1, def.unlock_stage) if def != null else 1


func _angle_of(id: String) -> String:
	var def := GameData.get_action(id)
	if def == null:
		return "left"
	match def.hit_shape:
		"grab":
			return "left"
		"projectile":
			return "left"
		"none":
			return "front"
	return "left"


func _run() -> void:
	_p = get_tree().get_first_node_in_group("player") as GiantPlayer
	await _frames(90)
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	if only.has("titans"):
		await _titans()
		print(PREFIX + JSON.stringify({"shots": Array(_written)}))
		get_tree().quit(0)
		return
	Settings.set_value("damage_numbers", false, false)
	_p.router.use_injection = true
	_p.camera_rig.yaw = 0.0
	_build_stage()
	_home = STAGE_AT
	_p.global_position = _home
	await _frames(20)
	_cam = Camera3D.new()
	_p.get_parent().add_child(_cam)
	_cam.fov = 40.0
	_cam.make_current()
	for s: Array in shots():
		if not only.is_empty() and not only.has(str(s[0])):
			continue
		await _shot(str(s[0]), str(s[1]), int(s[2]), str(s[3]))
	print(PREFIX + JSON.stringify({"shots": Array(_written)}))
	get_tree().quit(0)


func _build_stage() -> void:
	var root := Node3D.new()
	root.name = "U1PictureStage"
	_p.get_parent().add_child(root)
	root.global_position = STAGE_AT
	for n in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		(n as Node3D).visible = false
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.37, 0.46)
	sm.sky_horizon_color = Color(0.6, 0.62, 0.62)
	sm.ground_horizon_color = Color(0.36, 0.34, 0.3)
	sm.ground_bottom_color = Color(0.2, 0.19, 0.17)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.63, 0.64)
	env.fog_density = 0.004
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		(n as WorldEnvironment).environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -35, 0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1200, 1200)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	var noise := NoiseTexture2D.new()
	noise.width = 512
	noise.height = 512
	noise.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	fn.fractal_octaves = 5
	noise.noise = fn
	var grad := Gradient.new()
	grad.set_color(0, Color(0.16, 0.17, 0.12))
	grad.set_color(1, Color(0.34, 0.34, 0.24))
	noise.color_ramp = grad
	gm.albedo_texture = noise
	gm.uv1_scale = Vector3(60, 60, 1)
	gm.roughness = 1.0
	ground.material_override = gm
	root.add_child(ground)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1200, 2, 1200)
	shape.shape = box
	shape.position = Vector3(0, -1.0, 0)
	body.add_child(shape)
	root.add_child(body)


## The picture-only glow over the giant's skin (null colour: none).
func _glow(c: Variant) -> void:
	var mat: ShaderMaterial = null
	if c is Color:
		var sh := Shader.new()
		sh.code = GLOW_SHADER
		mat = ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("glow", c)
	for m in _p.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).material_overlay = mat


func _reset_giant(stage: int) -> void:
	if _p.growth != null and _p.growth.stage() != stage:
		_p.growth.debug_set_stage(stage)
		await _frames(30)
	_p.global_position = _home
	_p.velocity = Vector3.ZERO
	_p.rotation.y = 0.0
	var pools := _p.entity.combatant.pools
	pools.health = pools.health_max
	pools.stamina = pools.stamina_max
	pools.essence = pools.essence_max
	_p.controller.cooldowns.clear()
	_p.router.set_injected_move(Vector2.ZERO)
	for s in _soldiers:
		if is_instance_valid(s):
			s.queue_free()
	_soldiers.clear()
	await _frames(12)


func _place_soldiers(h: float, angle: String) -> void:
	var fwd := -_p.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	# beside his line of blows on the far side from the camera, never between it and him
	var away := -1.0 if angle == "right" else 1.0
	var spots := [[0.55, 0.3 * away], [0.8, 0.6 * away], [1.1, 0.4 * away]]
	if angle == "front":
		spots = [[0.9, 0.95], [1.3, 1.25], [1.1, -1.4]]   # (aside: the camera looks at him from the front)
	for k in spots.size():
		var s := (load(SOLDIER) as PackedScene).instantiate() as Node3D
		s.set("entity_id", "u1.picture_soldier_%d" % k)
		s.set("ai_enabled", false)
		_p.get_parent().add_child(s)
		s.global_position = _home + fwd * h * float(spots[k][0]) + side * h * float(spots[k][1])
		s.look_at(_home, Vector3.UP)
		_soldiers.append(s)


func _frame_camera(angle: String, h: float) -> void:
	var fwd := -_p.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var at := _home + Vector3.UP * h * 0.55 + fwd * h * 0.35
	var from := Vector3.ZERO
	h *= 0.82   # (the camera's distances below; the aim above keeps his full height)
	match angle:
		"left":
			from = _home + fwd * h * 1.25 - side * h * 2.0 + Vector3.UP * h * 0.6
			at = _home + Vector3.UP * h * 0.5 + fwd * h * 0.28
		"right":
			from = _home + fwd * h * 1.25 + side * h * 2.0 + Vector3.UP * h * 0.6
			at = _home + Vector3.UP * h * 0.5 + fwd * h * 0.28
		"front":
			from = _home + fwd * h * 2.0 - side * h * 0.6 + Vector3.UP * h * 0.6
			at = _home + Vector3.UP * h * 0.55
		"low":
			from = _home + fwd * h * 1.5 - side * h * 0.9 + Vector3.UP * h * 0.15
			at = _home + Vector3.UP * h * 0.6 + fwd * h * 0.2
		"close":
			from = _home + fwd * h * 1.1 - side * h * 0.95 + Vector3.UP * h * 0.85
			at = _home + Vector3.UP * h * 0.5 + fwd * h * 0.55
		"behind":
			from = _home - fwd * h * 1.2 - side * h * 1.1 + Vector3.UP * h * 0.95
			at = _home + Vector3.UP * h * 0.45 + fwd * h * 0.8
		"high":
			from = _home + fwd * h * 1.6 - side * h * 1.7 + Vector3.UP * h * 1.9
			at = _home + fwd * h * 0.7
	_cam.global_position = from
	_cam.look_at(at, Vector3.UP)


func _shot(name: String, id: String, stage: int, angle: String) -> void:
	await _reset_giant(stage)
	var h := _p.entity.combatant.height_m
	var pose: Dictionary = POSES.get(name, {})
	if id != "":
		if not _p.known_abilities.has(id):
			_p.progression.learn_ability(id, "u1_pictures")
		_p.set_loadout_slot("slot_1", id)
	_place_soldiers(h, angle)
	var def := GameData.get_action(id) if id != "" else null
	if def != null and def.hit_shape == "grab" and not _soldiers.is_empty():
		await _frames(4)
		var ent: Variant = _soldiers[0].get("entity")
		if ent != null:
			ent.call("stagger", 4.0, "u1_pictures")   # (a grab takes a staggered foe)
	_frame_camera(angle, h)
	_glow(GLOWS.get(id))
	if id != "" and _p.grab != null:
		var why := str(_p.grab.ability_reason(GameData.get_action(id)))
		if why != "":
			print("%sREFUSED %s %s" % [PREFIX, name, why])
	await _frames(10)
	var edges: Array = pose.get("edges", []) if id == "" else [[0, &"slot_1"]]
	if pose.has("hold"):
		_p.router.set_injected_hold(pose.hold, true)
	if pose.get("move", false):
		_p.router.set_injected_hold(&"sprint", true)
		_p.router.set_injected_move(Vector2(0.3, -1.0))
	var cam_offset := _cam.global_position - _home
	var struck := -1
	var saved := {}
	var started := false
	for f in MAX_FRAMES:
		for e: Array in edges:
			if int(e[0]) == f:
				_p.router.inject_edge(e[1])
		await get_tree().process_frame
		_cam.global_position = Vector3(_p.global_position.x, _home.y, _p.global_position.z) + cam_offset   # (he moves)
		var a := _p.controller.action
		started = started or a != null
		var phase := int(_p.controller.phase()) if a != null else -1
		var frac := float(_p.controller.phase_fraction()) if a != null else 0.0
		if not started and f >= 20:   # a hold (the block), a run, a stance, or nothing to do: four moments in time
			for m in 4:
				await _save(name, m)
				await _frames(6)
			break
		if a != null and phase == ActionDef.Phase.WINDUP:
			if frac >= 0.45 and not saved.has(0):
				saved[0] = true
				await _save(name, 0)
			elif frac >= 0.85 and not saved.has(1):
				saved[1] = true
				await _save(name, 1)
		if struck < 0 and a != null and phase >= ActionDef.Phase.ACTIVE:
			struck = f
			for m in [0, 1]:
				if not saved.has(m):
					saved[m] = true
					await _save(name, m)
			await _save(name, 2)
		if struck >= 0 and f == struck + 4:
			await _save(name, 3)
			break
		if started and a == null and struck < 0:
			for m in 4:
				await _save(name, m)
			break
	_p.router.set_injected_hold(&"block", false)
	_p.router.set_injected_hold(&"sprint", false)
	print("%sSHOT %s stage=%d struck=%d" % [PREFIX, name, _p.growth.stage() if _p.growth != null else -1, struck])


func _save(name: String, moment: int) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join("%s_%d.png" % [name, moment])
	img.save_png(path)
	_written.append(path)


# --------------------------------------------------------------------------- the titans' portraits

func _titans() -> void:
	var stage := SubViewport.new()
	stage.own_world_3d = true
	stage.size = PORTRAIT
	stage.msaa_3d = Viewport.MSAA_4X
	stage.transparent_bg = true   # (the card draws the ground; an unseen titan is the portrait as a dark silhouette)
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)
	var root := Node3D.new()
	stage.add_child(root)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.6, 0.68)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	root.add_child(we)
	var key := DirectionalLight3D.new()   # the key: warm, from his right front and above
	key.rotation_degrees = Vector3(-38, 28, 0)
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = 1.25
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 400.0
	root.add_child(key)
	var rim := DirectionalLight3D.new()   # the rim: cool, from behind on his left
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_color = Color(0.7, 0.8, 1.0)
	rim.light_energy = 0.9
	root.add_child(rim)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(800, 1, 800)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	body.add_child(shape)
	root.add_child(body)
	var cam := Camera3D.new()
	cam.fov = 30.0
	root.add_child(cam)
	cam.current = true
	var roster: Array = (JSON.parse_string(FileAccess.get_file_as_string(ROSTER)) as Dictionary).titans
	for t: Dictionary in roster:
		var scene_path := "res://scenes/enemies/%s.tscn" % str(t.enemy).trim_prefix("enemy.")
		var e := (load(scene_path) as PackedScene).instantiate() as Node3D
		e.set("entity_id", "u1.portrait." + str(t.id))
		e.set("ai_enabled", false)
		e.rotation.y = PI   # its front toward +Z
		root.add_child(e)
		await _frames(20)
		var h := _visual_height(e, float(t.height_m))
		var dist := h * 0.62 / tan(deg_to_rad(cam.fov * 0.5))
		var dir := Vector3(0.55, 0.0, 1.0).normalized()
		cam.position = dir * dist + Vector3.UP * h * 0.28
		cam.look_at(Vector3.UP * h * 0.5, Vector3.UP)
		cam.far = dist * 4.0
		await _frames(6)
		await RenderingServer.frame_post_draw
		var img := stage.get_texture().get_image()
		var path := out_dir.path_join("portrait_%s.png" % str(t.id).trim_prefix("titan."))
		img.save_png(path)
		_written.append(path)
		print("%sTITAN %s height=%.1f" % [PREFIX, t.id, h])
		e.queue_free()
		await _frames(4)


## The titan's height as drawn: the top of its meshes' bounds (its roster height when it has none).
func _visual_height(e: Node3D, fallback: float) -> float:
	var top := 0.0
	for m in e.find_children("*", "VisualInstance3D", true, false):
		if not (m as VisualInstance3D).visible or not (m is MeshInstance3D):
			continue
		var bb := (m as VisualInstance3D).get_aabb()
		var xf := (m as Node3D).global_transform
		for i in 8:
			top = maxf(top, (xf * bb.get_endpoint(i)).y)
	return top if top > 1.0 else fallback
