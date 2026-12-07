extends Node
## The titans' look: a titan before and after, side by side, in the game's own renderer and shaders.
##
##   godot --path . --resolution 1600x900 res://tools/titans/compare_cinder.tscn -- --out=<folder> [--titan=cinder|stormcaller|hollow|bastion|frostbound|rootwarden|ogre_king|stoneback|worldbreaker]
##
## Left: the titan as shipped before (the Cinder Titan: the Stormcaller's body burned by cinder_skin; the Stormcaller:
## his modelled body and bronze). Right: his own generated body (tools/titans/fit_body.py). Same skeleton, clips and
## gear. Writes <titan>_compare_<shot>.png, <titan>_clip_<clip>.png, <titan>_grip_*.png and quits.
## In the environment: TITAN_HEAD_ONLY=1 (the new head alone and close), TITAN_SKIN_CLOSE=1 (a limb close through the
## walk: what is laid on the skin must not slide), TITAN_HIDE=head|body (which mesh a flaw is on), TITAN_BREAK=all or
## plate names with commas (those plates gone), TITAN_CRACK=0..1 (every plate split that far). The older CINDER_*
## names work too.

const SHOTS := [
	# [name, clip, time, camera position, look-at, heat (the Cinder Titan) or charge (the Stormcaller)]
	["front", "idle", 0.0, Vector3(0, 19, 86), Vector3(0, 17, 0), 1.0],
	["chest", "idle", 0.0, Vector3(0, 27, 40), Vector3(0, 26, 0), 1.0],
	["three_quarter", "walk", 0.4, Vector3(46, 22, 74), Vector3(0, 17, 0), 1.0],
	["quenched", "idle", 0.0, Vector3(0, 19, 86), Vector3(0, 17, 0), 0.0],
	["back", "idle", 0.0, Vector3(0, 19, -86), Vector3(0, 17, 0), 1.0],
	["side", "idle", 0.0, Vector3(110, 19, 0), Vector3(17, 17, 0), 1.0],
]
const TITANS := {
	"cinder": ["the Stormcaller's body, burned by a shader  |  8,933 triangles  |  512 px",
		"Hunyuan3D-2 body and head, the rig's hands  |  same skeleton and animations"],
	"stormcaller": ["the modelled body and bronze  |  512 px",
		"Hunyuan3D-2 body and head, the rig's hands  |  same skeleton and animations"],
	"hollow": ["the harness made in code  |  no picture",
		"Hunyuan3D-2 armour cut into the same rigid pieces  |  same skeleton, animations and plates"],
	"bastion": ["the modelled body, stone and iron  |  512 px",
		"Hunyuan3D-2 body and head, the rig's hands  |  same skeleton, animations, shield and bar"],
	"frostbound": ["the modelled body and ice  |  512 px",
		"Hunyuan3D-2 body and head, the rig's hands  |  same skeleton, animations and ice fist"],
	"rootwarden": ["the modelled body, bark and roots  |  512 px",
		"Hunyuan3D-2 body and head, its root-arm on the left hand  |  same skeleton and animations"],
	"ogre_king": ["the modelled body and trophies  |  512 px",
		"Hunyuan3D-2 body and head, its trophies cut from it  |  same skeleton, animations and ram"],
	"stoneback": ["the modelled body and stone plates  |  512 px",
		"Hunyuan3D-2 body and head, its plates cut from it  |  same skeleton, animations, club and boulder"],
	"worldbreaker": ["the modelled body, crags and iron  |  baked atlas",
		"Hunyuan3D-2 body and head, its plates cut from it  |  same skeleton, fingers, animations and heart"],
}
## A titan's size against the Stormcaller's (the cameras stand that much nearer).
const SIZES := {"bastion": 0.66, "frostbound": 0.82, "rootwarden": 0.64, "ogre_king": 0.27, "stoneback": 0.56}

var out := "user://"
var titan := "cinder"
var models: Array = []
var cam: Camera3D
var size := 1.0


func _env(name: String) -> String:
	var v := OS.get_environment("TITAN_" + name)
	return v if v != "" else OS.get_environment("CINDER_" + name)


## (a StormcallerModel or, the Bastion Titan, a BastionModel: the same members by name, no class in common)
func _make() -> Node3D:
	match titan:
		"stormcaller":
			return StormcallerModel.new()
		"hollow":
			return HollowModel.new()
		"bastion":
			return BastionModel.new()
		"frostbound":
			return FrostboundModel.new()
		"rootwarden":
			return RootwardenModel.new()
		"ogre_king":
			return OgreKingModel.new()
		"stoneback":
			return StonebackRig.new()
		"worldbreaker":
			return WorldbreakerModel.new()
	return CinderModel.new()


## A titan's state for a shot: the Cinder Titan's heat (and his fire placed), the Stormcaller's charge.
func _light(m: Node3D, amount: float) -> void:
	if m is CinderModel:
		(m as CinderModel).set_heat(amount)
		(m as CinderModel).update_fire(0.016)
	elif m.has_method("set_charge"):
		m.call("set_charge", amount)
	elif m.has_method("set_heart_pulse"):
		m.call("set_heart_pulse", amount)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--titan="):
			titan = a.substr(8)
	if not TITANS.has(titan):
		push_error("compare: no titan %s (%s)" % [titan, ", ".join(TITANS.keys())])
		get_tree().quit(2)
		return
	size = float(SIZES.get(titan, 1.0))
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
		var m := _make()
		m.set("wear_own_body", k == 1)
		m.position = Vector3(-17.0 if k == 0 else 17.0, 0, 0) * size
		world.add_child(m)
		models.append(m)
	var layer := CanvasLayer.new()
	add_child(layer)
	var texts := ["BEFORE", str(TITANS[titan][0]), "AFTER  -  generated from the owner's sheet", str(TITANS[titan][1])]
	for k in 4:
		var l := Label.new()
		l.text = texts[k]
		l.add_theme_font_size_override("font_size", 26 if k % 2 == 0 else 16)
		l.add_theme_color_override("font_color", [Color(0.5, 0.71, 1.0), Color(0.75, 0.78, 0.85), Color(1.0, 0.72, 0.42), Color(0.75, 0.78, 0.85)][k])
		l.position = Vector2(40 if k < 2 else 680, 18 if k % 2 == 0 else 56)
		layer.add_child(l)
	_run()


func _shot(path: String, frames := 3) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png(path)


func _run() -> void:
	await get_tree().process_frame
	var solo = models[1]
	match _env("HIDE"):
		"head":
			if solo.own_head != null:
				solo.own_head.visible = false
		"body":
			solo.body.visible = false
	# TITAN_BREAK=all|<plate,plate>: those plates gone, on both (what is under a cut plate shows); TITAN_CRACK=<0..1>:
	# every plate split that far
	# (the Ogre King's breakable pieces are trophies: the same switches under their own names)
	var broke := _env("BREAK")
	for m in models:
		var trophies: bool = m is OgreKingModel
		for n: String in (m.trophy_names() if trophies else m.plate_names()):
			if broke == "all" or n in broke.split(","):
				if trophies:
					m.set_trophy_visible(n, false)
				else:
					m.set_plate_visible(n, false)
			if _env("CRACK") != "":
				if trophies:
					m.set_trophy_crack(n, float(_env("CRACK")))
				else:
					m.set_plate_crack(n, float(_env("CRACK")))
		# (the Worldbreaker's heart shows only when the fight bares it: with his breaststone gone, so does it here)
		if m is WorldbreakerModel and not (m as WorldbreakerModel).plate_visible("breaststone"):
			(m as WorldbreakerModel).set_heart_bare(true)
	# TITAN_MAIL=mark: the Hollow Titan's mail in a flat bright colour (where it shows through his harness);
	# TITAN_MAIL=off: none of it
	if _env("MAIL") != "" and solo is HollowModel:
		var flat := StandardMaterial3D.new()
		flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flat.albedo_color = Color(1.0, 0.1, 0.8)
		for n: String in (solo as HollowModel).mail:
			var mail := (solo as HollowModel).mail[n] as MeshInstance3D
			mail.visible = _env("MAIL") != "off"
			mail.material_override = flat
	var report := []
	for m in models:
		if m is HollowModel:
			report.append("own_harness=%s clips=%d triangles=%d" % [(m as HollowModel).own_harness, m.clips().size(),
				(m as HollowModel).triangle_count])
			continue
		report.append("own_body=%s clips=%d body_tris=%d" % [m.own_body, m.clips().size(), _tris(m.body.mesh)])
	print("COMPARE ", titan, " ", " | ".join(report))
	print("CLIPS ", solo.clips())
	if _env("HEAD_ONLY") != "":
		await _head_close()
		get_tree().quit()
		return
	if _env("SKIN_CLOSE") != "":
		await _skin_close()
		get_tree().quit()
		return
	# every clip at its middle, the new body alone and close: how the grip and the joints hold when he moves
	models[0].visible = false
	for clip: String in solo.clips():
		solo.pose(clip, 0.5 * solo.clip_length(clip))
		_light(solo, 1.0)
		cam.position = solo.position + Vector3(0, 22, 78) * size
		cam.look_at(solo.position + Vector3(0, 20, 0) * size)
		await _shot(out.path_join("%s_clip_%s.png" % [titan, clip]))
	models[0].visible = true
	for shot: Array in SHOTS:
		for m in models:
			var clip := str(shot[1]) if m.has_clip(str(shot[1])) else "idle"
			m.pose(clip, float(shot[2]) * m.clip_length(clip))
			_light(m, float(shot[5]))
		cam.position = (shot[3] as Vector3) * size
		cam.look_at((shot[4] as Vector3) * size)
		var path := out.path_join("%s_compare_%s.png" % [titan, shot[0]])
		await _shot(path, 4)
		print("SHOT ", path)
	# the grip, close: each titan's weapon hand from the front and from his side
	var texts := ["before", "after"]
	for k in 2:
		var m = models[k]
		m.pose("idle", 0.0)
		_light(m, 1.0)
		for bone: String in ["hand_r", "hand_l", "head"]:
			var at: Vector3 = m.skeleton.global_transform * m.skeleton.get_bone_global_pose(m.skeleton.find_bone(bone)).origin
			var views := {"front": Vector3(0, 1, 20), "side": Vector3(-20 if bone == "hand_r" else 20, 1, 0)}
			if bone == "head":
				at += Vector3(0, 1.5, 0) * size
				views = {"front": Vector3(0, 0, 17), "side": Vector3(12, 0, 12)}
			for view: String in views:
				cam.position = at + (views[view] as Vector3) * size
				cam.look_at(at)
				await _shot(out.path_join("%s_grip_%s_%s_%s.png" % [titan, texts[k], bone, view]))
	get_tree().quit()


func _tris(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		n += (idx.size() if idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n

## The new head and neck alone and close, from six sides, at rest and in four clips (TITAN_HEAD_ONLY=1 in the
## environment runs only this): <titan>_head_<clip>_<view>.png.
func _head_close() -> void:
	var m = models[1]
	models[0].visible = false
	var views := {"front": Vector3(0, 1, 30), "three_quarter": Vector3(21, 2, 21), "profile": Vector3(30, 1, 0),
		"back": Vector3(0, 4, -30), "below": Vector3(8, -12, 26), "above": Vector3(-10, 16, 24)}
	for clip: String in ["idle", "walk", "roar2", "slam", "reel"]:
		if not m.has_clip(clip):
			continue
		m.pose(clip, 0.5 * m.clip_length(clip))
		_light(m, 1.0)
		await get_tree().process_frame
		var at: Vector3 = m.skeleton.global_transform * m.skeleton.get_bone_global_pose(m.skeleton.find_bone("head")).origin
		at += Vector3(0, -2.5, 0) * size
		for view: String in views:
			if clip != "idle" and view not in ["front", "profile", "below"]:
				continue
			cam.position = at + (views[view] as Vector3) * size
			cam.look_at(at)
			await _shot(out.path_join("%s_head_%s_%s.png" % [titan, clip, view]))


## A limb of the new body close, through the walk (TITAN_SKIN_CLOSE=1 runs only this): the camera rides the bone, so
## the limb stands still in the picture - and so must everything laid on its skin (the Cinder Titan's net of thin
## cracks, the grafted hands' mottle). <titan>_skin_<bone>_<k>.png, k = 0..3 through the clip.
func _skin_close() -> void:
	var m = models[1]
	models[0].visible = false
	var limbs := {"thigh_r": "calf_r", "upperarm_l": "lowerarm_l", "lowerarm_l": "hand_l"}
	for bone: String in limbs:
		var i: int = m.skeleton.find_bone(bone)
		var j: int = m.skeleton.find_bone(str(limbs[bone]))
		if i < 0 or j < 0:
			continue
		var from: Vector3 = m.skeleton.global_transform * m.skeleton.get_bone_global_rest(i).origin
		var to: Vector3 = m.skeleton.global_transform * m.skeleton.get_bone_global_rest(j).origin
		var mid := from.lerp(to, 0.6)
		var eye := Transform3D(Basis.IDENTITY, mid + Vector3(0, 0, 15) * size).looking_at(mid, Vector3.UP)
		for k in 4:
			m.pose("walk", float(k) / 4.0 * m.clip_length("walk"))
			_light(m, 1.0)
			await get_tree().process_frame
			cam.global_transform = m.bone_motion(bone) * eye
			await _shot(out.path_join("%s_skin_%s_%d.png" % [titan, bone, k]))
