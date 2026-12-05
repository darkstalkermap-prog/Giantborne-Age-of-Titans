extends Node
## The titans' look pilot: the Cinder Titan before and after, side by side, in the game's own renderer and shaders.
##
##   godot --path . --resolution 1600x900 res://tools/titans/compare_cinder.tscn -- --out=<folder>
##
## Left: the Stormcaller's body burned by cinder_skin (as shipped). Right: his own generated body (cinder.glb) under
## cinder_body. Same skeleton, clips, slag and gear. Writes cinder_compare_<shot>.png and quits.

const SHOTS := [
	# [name, clip, time, camera position, look-at, heat]
	["front", "idle", 0.0, Vector3(0, 19, 86), Vector3(0, 17, 0), 1.0],
	["chest", "idle", 0.0, Vector3(0, 27, 40), Vector3(0, 26, 0), 1.0],
	["three_quarter", "walk", 0.4, Vector3(46, 22, 74), Vector3(0, 17, 0), 1.0],
	["quenched", "idle", 0.0, Vector3(0, 19, 86), Vector3(0, 17, 0), 0.0],
	["back", "idle", 0.0, Vector3(0, 19, -86), Vector3(0, 17, 0), 1.0],
	["side", "idle", 0.0, Vector3(110, 19, 0), Vector3(17, 17, 0), 1.0],
]

var out := "user://"
var models: Array = []
var cam: Camera3D


func _ready() -> void:
	var root := get_tree().root
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var world := Node3D.new()
	add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.20, 0.21, 0.24)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.62, 0.64, 0.7)
	env.environment.ambient_light_energy = 0.9
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 28, 0)
	sun.light_energy = 1.5
	world.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.far = 400.0
	world.add_child(cam)
	for k in 2:
		var m := CinderModel.new()
		m.wear_own_body = k == 1
		m.position = Vector3(-17.0 if k == 0 else 17.0, 0, 0)
		world.add_child(m)
		models.append(m)
	var layer := CanvasLayer.new()
	add_child(layer)
	var texts := ["BEFORE",
		"the Stormcaller's body, burned by a shader  |  8,933 triangles  |  512 px",
		"AFTER  -  generated from the owner's sheet",
		"Hunyuan3D-2 body and head, the rig's hands  |  same skeleton and animations"]
	for k in 4:
		var l := Label.new()
		l.text = texts[k]
		l.add_theme_font_size_override("font_size", 26 if k % 2 == 0 else 16)
		l.add_theme_color_override("font_color", [Color(0.5, 0.71, 1.0), Color(0.75, 0.78, 0.85), Color(1.0, 0.72, 0.42), Color(0.75, 0.78, 0.85)][k])
		l.position = Vector2(40 if k < 2 else 680, 18 if k % 2 == 0 else 56)
		layer.add_child(l)
	_run()


func _run() -> void:
	await get_tree().process_frame
	# (to see which mesh a flaw belongs to: CINDER_HIDE=head or CINDER_HIDE=body in the environment)
	match OS.get_environment("CINDER_HIDE"):
		"head":
			if models[1].own_head != null:
				models[1].own_head.visible = false
		"body":
			models[1].body.visible = false
	var report := []
	for m: CinderModel in models:
		report.append("own_body=%s clips=%d body_tris=%d" % [m.own_body, m.clips().size(), _tris(m.body.mesh)])
	print("COMPARE ", " | ".join(report))
	print("CLIPS ", models[1].clips())
	if OS.get_environment("CINDER_HEAD_ONLY") != "":
		await _head_close()
		get_tree().quit()
		return
	# every clip at its middle, the new body alone and close: how the grip and the joints hold when he moves
	var solo: CinderModel = models[1]
	models[0].visible = false
	for clip: String in solo.clips():
		solo.pose(clip, 0.5 * solo.clip_length(clip))
		solo.set_heat(1.0)
		solo.update_fire(0.016)
		cam.position = solo.position + Vector3(0, 22, 78)
		cam.look_at(solo.position + Vector3(0, 20, 0))
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_tree().root.get_texture().get_image().save_png(out.path_join("cinder_clip_%s.png" % clip))
	models[0].visible = true
	for shot: Array in SHOTS:
		for m: CinderModel in models:
			var clip := str(shot[1]) if m.has_clip(str(shot[1])) else "idle"
			m.pose(clip, float(shot[2]) * m.clip_length(clip))
			m.set_heat(float(shot[5]))
			m.update_fire(0.016)
		cam.position = shot[3]
		cam.look_at(shot[4])
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path := out.path_join("cinder_compare_%s.png" % shot[0])
		get_tree().root.get_texture().get_image().save_png(path)
		print("SHOT ", path)
	# the grip, close: each titan's weapon hand from the front and from his side
	var texts := ["before", "after"]
	for k in 2:
		var m: CinderModel = models[k]
		m.pose("idle", 0.0)
		m.set_heat(1.0)
		for bone: String in ["hand_r", "hand_l", "head"]:
			var at: Vector3 = m.skeleton.global_transform * m.skeleton.get_bone_global_pose(m.skeleton.find_bone(bone)).origin
			var views := {"front": Vector3(0, 1, 20), "side": Vector3(-20 if bone == "hand_r" else 20, 1, 0)}
			if bone == "head":
				at += Vector3(0, 1.5, 0)
				views = {"front": Vector3(0, 0, 17), "side": Vector3(12, 0, 12)}
			for view: String in views:
				cam.position = at + views[view]
				cam.look_at(at)
				for i in 3:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_tree().root.get_texture().get_image().save_png(out.path_join("cinder_grip_%s_%s_%s.png" % [texts[k], bone, view]))
	get_tree().quit()


func _tris(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		n += (idx.size() if idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n

## The new head and neck alone and close, from six sides, at rest and in four clips (CINDER_HEAD_ONLY=1 in the
## environment runs only this): cinder_head_<clip>_<view>.png.
func _head_close() -> void:
	var m: CinderModel = models[1]
	models[0].visible = false
	var views := {"front": Vector3(0, 1, 30), "three_quarter": Vector3(21, 2, 21), "profile": Vector3(30, 1, 0),
		"back": Vector3(0, 4, -30), "below": Vector3(8, -12, 26), "above": Vector3(-10, 16, 24)}
	for clip: String in ["idle", "walk", "roar2", "slam", "reel"]:
		if not m.has_clip(clip):
			continue
		m.pose(clip, 0.5 * m.clip_length(clip))
		m.set_heat(1.0)
		m.update_fire(0.016)
		await get_tree().process_frame
		var at: Vector3 = m.skeleton.global_transform * m.skeleton.get_bone_global_pose(m.skeleton.find_bone("head")).origin
		at += Vector3(0, -2.5, 0)
		for view: String in views:
			if clip != "idle" and view not in ["front", "profile", "below"]:
				continue
			cam.position = at + views[view]
			cam.look_at(at)
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png(out.path_join("cinder_head_%s_%s.png" % [clip, view]))
