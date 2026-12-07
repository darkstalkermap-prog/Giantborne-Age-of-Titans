extends Node
## Stills of the default giant (the Wanderer preset) with a few fields of his record changed, to try a look before
## the preset is edited. Run as a scene under a real renderer:
##
##   godot --path . --resolution 1280x720 res://tools/wanderer_look_stills.tscn -- --out=<dir> --variants=<file.json>
##
## The file holds [{"name": "a", "set": {"hair": {"color": "haircolor.dark_brown"}, "face": {"jaw": 0.4}}}, ...]:
## each entry's "set" is laid over Appearance.default_record(), dictionaries merged at every depth ("accessories": index
## mesh ids added to the look, e.g. a forged armour set's Armour_* plates). Every variant is drawn at the
## framings of FRAMINGS in the creator's studio light and saved as <out>/<name>_<framing>.png.
## Prints WANDERER_STILLS {...} and quits.

const PREFIX := "WANDERER_STILLS "
const SIZE := Vector2i(640, 800)
## [file tag, GiantPreview framing, turn in degrees]
const FRAMINGS := [["full", "full", 0.0], ["face", "face", 0.0], ["side", "face", 70.0], ["back", "hair", 40.0],
	["rear", "back", 0.0], ["chest", "chest", 0.0], ["waist", "waist", 0.0], ["legs", "legs", 0.0], ["feet", "feet", 0.0]]
const FRAMES := 8


func _ready() -> void:
	var out_dir := "user://wanderer_stills"
	var variants_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--variants="):
			variants_path = arg.substr(11)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var variants: Array = [{"name": "current", "set": {}}]
	if variants_path != "":
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(variants_path))
		if typeof(parsed) == TYPE_ARRAY:
			variants = parsed
	var p := GiantPreview.new()
	p.still = true
	p.stretch = false
	add_child(p)
	p.custom_minimum_size = Vector2(SIZE)
	p.size = Vector2(SIZE)
	p.viewport.size = SIZE
	p.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await get_tree().process_frame
	var written := []
	for v: Dictionary in variants:
		var rec: Dictionary = Appearance.preset_record(str(v.preset)) if v.has("preset") else Appearance.default_record()
		var changes: Dictionary = v.get("set", {})
		_lay(rec, changes)
		var clean: Dictionary = Appearance.sanitize(rec)
		var look := Appearance.to_look(clean.get("record", rec), "")
		# "accessories": index meshes worn on top, as Armour.look_of adds a forged armour set's plates
		look["accessories"] = (look.get("accessories", []) as Array) + (v.get("accessories", []) as Array)
		p.apply_look(look)
		_extra_part(p, str(v.get("extra_part", "")))
		_clip(p, str(v.get("clip", "")), float(v.get("clip_at", 0.0)))
		for f: Array in FRAMINGS:
			p.turn_deg = 0.0
			p.frame(str(f[1]))
			if float(f[2]) != 0.0:
				p.turn(float(f[2]))
			for i in FRAMES:
				await RenderingServer.frame_post_draw
			var path := out_dir.path_join("%s_%s.png" % [str(v.name), str(f[0])])
			if p.viewport.get_texture().get_image().save_png(path) == OK:
				written.append(path)
	print(PREFIX + JSON.stringify({"written": written.size(), "out": out_dir}))
	get_tree().quit()


## Lays `changes` over `rec`: dictionaries are merged at every depth, anything else replaces.
func _lay(rec: Dictionary, changes: Dictionary) -> void:
	for k: String in changes:
		if typeof(changes[k]) == TYPE_DICTIONARY and typeof(rec.get(k)) == TYPE_DICTIONARY:
			_lay(rec[k], changes[k])
		else:
			rec[k] = changes[k]



var _extra: Node3D = null


## A variant's "extra_part": the path of a .glb skinned to the giant's bones (a piece generated outside the kit, on trial):
## its meshes are drawn on the preview's skeleton with their own materials. "" takes the last one away.
func _extra_part(p: Node, path: String) -> void:
	if _extra != null:
		_extra.queue_free()
		_extra = null
	if path == "":
		return
	var skels := p.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		push_error("extra_part: no skeleton in the preview")
		return
	var skel: Skeleton3D = skels[0]
	_extra = Node3D.new()
	skel.add_child(_extra)
	for one in path.split(";", false):            # (several pieces: their paths with ; between them)
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(one, state) != OK:
			push_error("extra_part: cannot read " + one)
			continue
		var scene := doc.generate_scene(state)
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var mi := MeshInstance3D.new()
			mi.mesh = m.mesh
			mi.skin = m.skin
			_extra.add_child(mi)
			mi.skeleton = NodePath("../..")
		scene.free()


## A variant's "clip" and "clip_at": the giant held at that second of one of his clips (a walk's stride, say), to see
## how a piece moves with him. "" puts him back in the relaxed pose.
func _clip(p: Node, clip: String, at: float) -> void:
	var model: Node = p.model
	var old := model.get_node_or_null("StillsClip")
	if old != null:
		model.remove_child(old)
		old.queue_free()
		model.pose_rest()
		model.pose_relaxed()
	if clip == "":
		return
	var sk: Skeleton3D = model.skeleton()
	var lib := SkinnedRig.clip_library()
	if sk == null or lib == null or not lib.has_animation(clip):
		push_error("clip: no '%s' among %s" % [clip, str(lib.get_animation_list()) if lib != null else "no clips"])
		return
	var player := AnimationPlayer.new()
	player.name = "StillsClip"
	model.add_child(player)
	player.root_node = player.get_path_to(sk.get_parent().get_parent())
	player.add_animation_library(SkinnedRig.LIBRARY, lib)
	player.play(String(SkinnedRig.LIBRARY) + "/" + clip)
	player.seek(at, true)
	player.pause()
