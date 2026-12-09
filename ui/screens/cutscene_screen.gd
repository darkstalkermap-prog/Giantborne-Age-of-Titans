class_name CutsceneScreen
extends UiScreen
## The cutscene player (A4): ScreenStack SCREENS["cutscene"], opened with {"cutscene": a cutscene record id, "level":
## the level it plays in (the world)}. A reusable player of data: the record's shot list (CutsceneRules - camera
## travels, actors' clips and places, subtitles, sound cues, shakes, dust, fades and a title card, all in ticks)
## played one tick a physics frame (60 a second; deterministic: a --write-movie run at a fixed fps films the same
## frames every time). It is a screen so the stack pauses the world, hides the HUD and shows its footer, which here is
## the skip hint with the device's glyphs ("A / B: skip" or "Enter / Esc: skip"); any confirm or cancel (Enter,
## Space, Esc, pad A, B or Start) skips at once (OPEN1: as does any other key, mouse click or pad button - is_skip_press;
## the hint reads "Any key: skip"). Its 3D part (a camera, the actors, the dust) lives under the level
## (a Node3D running while paused) and is freed when it ends; the camera that was current comes back.
## Before its first tick it streams the world round the record's `focus` (WorldRoot's streamer: the ring loaded,
## behind black), so every shot stands on loaded ground. close() returns {"cutscene", "skipped", "ticks"}.
## A5: the level's own titans (TitanEnemy: the real Stoneback at home in his pit) are hidden while it plays, so its
## Stoneback is the only one in the shot; and when it ends it streams the ring round the giant back in, behind
## black, before it closes (a replay from far away - the Character menu's Watch the intro - may have moved the
## streamer's focus far enough for the giant's own chunks to unload).
##
##   actors  "stoneback": his model (StonebackRig: StonebackRig.pose(clip, t)); "giant": the player's own giant -
##           the giant model with the session's look (Appearance.to_look), at the stage the record names, in its idle;
##           "villager": one of the people (PersonModel, the villager role's `variant`) in its clip (idle, walk,
##           run, flee, cower); "ogre_king" (B2): the Ogre King's model (OgreKingModel) in his clip; "rootwarden"
##           (B3): the Rootwarden's model (RootwardenModel) in his clip
## OPEN1: "giant" actors play the giant's own clips by name (airborne, land, roar, idle: SkinnedRig's library) from
## their keys; the record's "beams" stand columns of golden light (HeavenLight) in the world, its "dim" darkens the
## level's sun, sky and ambient under them (put back when it ends), and its "handover" moves the camera onto the play
## camera's place over its last ticks, so the game goes on from where it leaves off (the opening: cutscene.descent).
## B2: closed by any path (ScreenStack.close_all(), a level change) it puts back what it took - the camera that was
## current, the hidden giant and titans, its stage - as a skip does (_exit_tree: _restore).

const SKIP_ACTIONS := ["ui_accept", "ui_cancel", "pause", "interact", "jump", "dodge"]
const LETTERBOX_PX := 74.0
const GIANT_MODEL := "res://scenes/player/giant_model.tscn"

var rec: Dictionary = {}
var cutscene_id := ""
## The timeline's tick (0 at its start; -1 while the world still streams).
var tick := -1
var skipped := false
var level: Node = null
var camera: Camera3D = null
var stage: Node3D = null
## Actor id -> its node (a holder Node3D placed and turned; its model under it).
var actors: Dictionary = {}
var cues_played: Array[String] = []
var dust_raised := 0
## C1b: the rockfalls - one MultiMeshInstance3D a record "rocks" entry, and each rock's resting place once it has
## landed ([entry][k] -> Transform3D, or null while it falls).
var rockfalls: Array[MultiMeshInstance3D] = []
var rocks_landed := 0
## OPEN1: the columns of light (one HeavenLight a record "beams" entry), the light the record dims and its own values.
var beams: Array[HeavenLight] = []
var _env: Environment = null
var _sun: DirectionalLight3D = null
var _light_base: Dictionary = {}
var _rest: Array = []
var _prev_camera: Camera3D = null
var _subtitle: Label
var _title: Label
var _sub: Label
var _fade: ColorRect
var _bars: Array[ColorRect] = []
var _stream_wait := 0
var _done := false
## The level's own giant, hidden while the cutscene plays (its actors stand in for it), and shown again after.
var _hidden_player: Node3D = null
## A5: the level's titans hidden while it plays, and whether it waits for the giant's ring before it closes.
var _hidden_titans: Array[Node3D] = []
var _returning := false
var _return_wait := 0
## A5: the most physics frames it waits for the giant's ring at its end (then it closes anyway).
const RETURN_WAIT_LIMIT := 900


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		if top:
			bar.offset_bottom = LETTERBOX_PX
		else:
			bar.anchor_top = 1.0
			bar.anchor_bottom = 1.0
			bar.offset_top = -LETTERBOX_PX
		add_child(bar)
		_bars.append(bar)
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)
	_subtitle = UiKit.label("", 26)
	_subtitle.name = "Subtitle"
	_subtitle.add_theme_constant_override("outline_size", 8)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.anchor_left = 0.5
	_subtitle.anchor_right = 0.5
	_subtitle.anchor_top = 1.0
	_subtitle.anchor_bottom = 1.0
	_subtitle.offset_left = -520
	_subtitle.offset_right = 520
	_subtitle.offset_top = -LETTERBOX_PX - 96
	_subtitle.offset_bottom = -LETTERBOX_PX - 8
	add_child(_subtitle)
	var card := VBoxContainer.new()
	card.name = "TitleCard"
	# (in the picture's upper third: the last shot's giants stand in its middle)
	card.anchor_left = 0.0
	card.anchor_right = 1.0
	card.anchor_top = 0.0
	card.anchor_bottom = 0.0
	card.offset_top = LETTERBOX_PX + 34.0
	card.offset_bottom = LETTERBOX_PX + 190.0
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	_title = UiKit.label("", 76, Color(0.96, 0.90, 0.74))
	_title.add_theme_constant_override("outline_size", 10)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(_title)
	_sub = UiKit.label("", 30, Color(0.86, 0.80, 0.66))
	_sub.add_theme_constant_override("outline_size", 6)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(_sub)


## The skip hint with the device's glyphs (the stack's footer).
func nav_hint(pad: bool) -> String:
	return "Any button: skip" if pad else "Any key or click: skip"


func on_open() -> void:
	cutscene_id = str(args.get("cutscene", ExpansionState.INTRO_ID))
	rec = GameData.get_record(cutscene_id)
	level = args.get("level") as Node
	if level == null and is_inside_tree():
		level = get_tree().current_scene
	if rec.is_empty() or level == null or not level.is_inside_tree():
		_finish(true)
		return
	stage = Node3D.new()
	stage.name = "Cutscene"
	stage.process_mode = Node.PROCESS_MODE_ALWAYS
	level.add_child(stage)
	_prev_camera = get_viewport().get_camera_3d()
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p != null and p.visible and level.is_ancestor_of(p):
		_hidden_player = p
		p.visible = false
	for t in level.find_children("*", "TitanEnemy", true, false):
		var titan := t as Node3D
		if titan != null and titan.visible:
			titan.visible = false
			_hidden_titans.append(titan)
	camera = Camera3D.new()
	camera.name = "CutsceneCamera"
	camera.near = 0.2
	camera.far = 4000.0
	stage.add_child(camera)
	camera.make_current()
	for a: Variant in rec.get("actors", []):
		if typeof(a) == TYPE_DICTIONARY:
			_spawn_actor(a)
	_spawn_rocks()
	_spawn_beams()
	_find_light()
	_apply(0)
	_update_ui()


func first_focus() -> Control:
	return null


func cancel() -> void:
	skip()


## Ends it at once (any confirm or cancel).
func skip() -> void:
	_finish(true)


func _unhandled_input(event: InputEvent) -> void:
	if _done or stack == null or stack.top() != self:
		return
	if is_skip_press(event):
		get_viewport().set_input_as_handled()
		skip()


## OPEN1: a click on the picture (the screen stops the mouse, so it never reaches _unhandled_input) skips too.
func _gui_input(event: InputEvent) -> void:
	if _done or stack == null or stack.top() != self:
		return
	if event is InputEventMouseButton and is_skip_press(event):
		accept_event()
		skip()


## OPEN1: true for a press that skips: a skip action, or any key (not a repeat), mouse button or pad button pressed.
static func is_skip_press(event: InputEvent) -> bool:
	for a: String in SKIP_ACTIONS:
		if InputMap.has_action(a) and event.is_action_pressed(a):
			return true
	if event is InputEventKey:
		return (event as InputEventKey).pressed and not (event as InputEventKey).echo
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
	if event is InputEventJoypadButton:
		return event.is_pressed()
	return false


func _physics_process(_delta: float) -> void:
	if _returning:
		_return_step()
		return
	if _done or rec.is_empty():
		return
	if tick < 0:
		if _streamed() or _stream_wait > 600:
			tick = 0
			_fire(0, 1)
			# (the video export cuts the movie from this frame: tools/export_cinematic.sh)
			print("CUTSCENE_START %s frame %d" % [cutscene_id, Engine.get_frames_drawn()])
		else:
			_stream_wait += 1
		return
	var before := tick
	tick += 1
	_fire(before + 1, tick + 1)
	if tick >= CutsceneRules.ticks_of(rec):
		_finish(false)
		return
	_apply(tick)


func _process(_delta: float) -> void:
	_update_ui()


# --------------------------------------------------------------------------- the world

## Streams the ring round the record's focus (a world level): true once its chunks are loaded (or there is no
## streamer: a plain level).
func _streamed() -> bool:
	var f: Variant = rec.get("focus")
	var w := level as WorldRoot
	if w == null or w.streamer == null or typeof(f) != TYPE_ARRAY or (f as Array).size() != 3:
		return true
	var at := Vector3(float(f[0]), 0.0, float(f[2]))
	w.streamer.load_ring_slice(at)
	for id in w.streamer.ring_ids(at):
		if not w.streamer.is_loaded(id):
			return false
	return true


func _spawn_actor(a: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "Actor_" + str(a.get("id", "actor"))
	stage.add_child(holder)
	match str(a.get("kind", "")):
		"stoneback":
			var rig := StonebackRig.new()
			rig.name = "Stoneback"
			holder.add_child(rig)
			rig.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
			holder.set_meta("rig", rig)
		"ogre_king":
			# B2: his model (OgreKingModel.pose(clip, t)), turned to face the holder's -Z as his actor does
			var king := OgreKingModel.new()
			king.name = "OgreKing"
			holder.add_child(king)
			king.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
			holder.set_meta("king", king)
		"rootwarden":
			# B3: his model (RootwardenModel.pose(clip, t)), turned to face the holder's -Z as his actor does
			var warden := RootwardenModel.new()
			warden.name = "Rootwarden"
			holder.add_child(warden)
			warden.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
			holder.set_meta("warden", warden)
		"giant":
			var scene := load(GIANT_MODEL) as PackedScene
			var model := scene.instantiate() as GiantModel if scene != null else null
			if model != null:
				holder.add_child(model)
				var look := giant_look()
				if GiantLook.materials(model).is_empty():
					GiantLook.build_materials(model, model.index, "auto")
				GiantLook.apply(model, model.index, look)
				model.play_idle()
				var prof := TitanDuel.profile(int(a.get("stage", 1)))
				holder.scale = Vector3.ONE * GiantPreview.stage_scale(prof)
				holder.set_meta("model", model)
		"villager":
			var person := PersonModel.acquire("villager", str(a.get("variant", "")))
			if person != null:
				holder.add_child(person)
				holder.scale = Vector3.ONE * person.natural_scale()
				holder.set_meta("person", person)
	actors[str(a.get("id", ""))] = holder
	holder.set_meta("spec", a)


## OPEN1: a HeavenLight for each record "beams" entry, hidden until its start.
func _spawn_beams() -> void:
	var list: Array = rec.get("beams", []) if typeof(rec.get("beams")) == TYPE_ARRAY else []
	for e: Variant in list:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var b := HeavenLight.new()
		b.name = "Beam%d" % beams.size()
		b.setup(float((e as Dictionary).get("radius", 4.0)), float((e as Dictionary).get("height", 160.0)))
		stage.add_child(b)
		b.global_position = CutsceneRules.vec3((e as Dictionary).get("at"))
		beams.append(b)


## OPEN1: the level's WorldEnvironment and sun the record's "dim" darkens (only when it has one), and their values.
func _find_light() -> void:
	if (rec.get("dim", []) as Array).is_empty() if typeof(rec.get("dim")) == TYPE_ARRAY else true:
		return
	var envs := level.find_children("*", "WorldEnvironment", true, false)
	if not envs.is_empty():
		_env = (envs[0] as WorldEnvironment).environment
	var suns := level.find_children("*", "DirectionalLight3D", true, false)
	if not suns.is_empty():
		_sun = suns[0] as DirectionalLight3D
	if _env != null:
		_light_base["ambient"] = _env.ambient_light_energy
		_light_base["background"] = _env.background_color
		_light_base["fog"] = _env.fog_light_color
	if _sun != null:
		_light_base["sun"] = _sun.light_energy


func _apply_dim(t: int) -> void:
	if _light_base.is_empty():
		return
	var f := 1.0 - 0.8 * CutsceneRules.dim_at(rec, t)
	if _env != null:
		_env.ambient_light_energy = float(_light_base.ambient) * f
		var bg: Color = _light_base.background
		_env.background_color = Color(bg.r * f, bg.g * f, bg.b * f, bg.a)
		var fog: Color = _light_base.fog
		_env.fog_light_color = Color(fog.r * f, fog.g * f, fog.b * f, fog.a)
	if _sun != null and is_instance_valid(_sun):
		_sun.light_energy = float(_light_base.get("sun", 1.0)) * f


func _restore_light() -> void:
	if _light_base.is_empty():
		return
	if _env != null:
		_env.ambient_light_energy = float(_light_base.ambient)
		_env.background_color = _light_base.background
		_env.fog_light_color = _light_base.fog
	if _sun != null and is_instance_valid(_sun) and _light_base.has("sun"):
		_sun.light_energy = float(_light_base.sun)
	_light_base.clear()
	_env = null
	_sun = null


## C1b: one MultiMesh of ProjectileSystem's faceted rock a rockfall, every rock hidden until it breaks away.
func _spawn_rocks() -> void:
	var list: Array = rec.get("rocks", []) if typeof(rec.get("rocks")) == TYPE_ARRAY else []
	if list.is_empty():
		return
	var mesh := ProjectileSystem.rock_mesh()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.4, 0.39, 0.37)
	mat.roughness = 1.0
	for e: Variant in list:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = clampi(int((e as Dictionary).get("count", 8)), 1, 48)
		mm.visible_instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Rockfall%d" % rockfalls.size()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-4000, -1000, -4000), Vector3(8000, 3000, 8000))
		stage.add_child(mmi)
		rockfalls.append(mmi)
		var rest: Array = []
		rest.resize(mm.instance_count)
		_rest.append(rest)


## C1b: each rock of each rockfall at tick `t` (CutsceneRules.rock_at), laid on the ground it reaches (a world's
## height) and kept there; a rock that lands raises a puff of dust.
func _apply_rocks(t: int) -> void:
	var list: Array = rec.get("rocks", []) if typeof(rec.get("rocks")) == TYPE_ARRAY else []
	for e in mini(list.size(), rockfalls.size()):
		var entry: Dictionary = list[e]
		var mm := rockfalls[e].multimesh
		var shown := 0
		for k in mm.instance_count:
			var r := CutsceneRules.rock_at(entry, k, t)
			var xf := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
			if _rest[e][k] != null:
				xf = _rest[e][k]
			elif bool(r.visible):
				var size := float(r.size)
				var at: Vector3 = r.at
				xf = Transform3D(Basis(r.axis as Vector3, float(r.spin) * float(r.s)).scaled(Vector3.ONE * size * 0.6), at)
				var gy := (level as WorldRoot).height_at(at) if level is WorldRoot else NAN
				if not is_nan(gy) and at.y - size * 0.3 <= gy:
					xf.origin.y = gy + size * 0.15
					_rest[e][k] = xf
					rocks_landed += 1
					if size > 4.0 and stage != null:
						DustBurst.puff(stage, xf.origin, size * 2.2, 8, size * 0.8)
			if bool(r.visible) or _rest[e][k] != null:
				shown = k + 1
			mm.set_instance_transform(k, xf)
		mm.visible_instance_count = shown


func _apply(t: int) -> void:
	_apply_rocks(t)
	var cam := CutsceneRules.camera_at(rec, t)
	if not cam.is_empty() and camera != null:
		var at: Vector3 = cam.at
		var look: Vector3 = cam.look
		camera.fov = float(cam.fov)
		if at.distance_to(look) > 0.01:
			camera.global_transform = Transform3D(Basis(), at).looking_at(look, Vector3.UP)
		# OPEN1: the hand-over - onto the play camera's place over the record's last ticks
		var h := CutsceneRules.handover_at(rec, t)
		if h > 0.0 and _prev_camera != null and is_instance_valid(_prev_camera) and _prev_camera.is_inside_tree():
			var to := _prev_camera.global_transform
			var from := camera.global_transform
			camera.global_transform = Transform3D(from.basis.orthonormalized().slerp(to.basis.orthonormalized(), h),
				from.origin.lerp(to.origin, h))
			camera.fov = lerpf(camera.fov, _prev_camera.fov, h)
	var list: Array = rec.get("beams", []) if typeof(rec.get("beams")) == TYPE_ARRAY else []
	for i in mini(list.size(), beams.size()):
		var bs := CutsceneRules.beam_at(list[i], t)
		beams[i].set_state(float(bs.strength), float(bs.reach), float(bs.lift))
		if bool(bs.impact):
			beams[i].ring(float((list[i] as Dictionary).get("ring_m", 14.0)))
	_apply_dim(t)
	for id: String in actors:
		var holder := actors[id] as Node3D
		var spec: Dictionary = holder.get_meta("spec")
		var st := CutsceneRules.actor_at(spec, t)
		holder.visible = bool(st.visible)
		var at: Vector3 = st.at
		if bool(spec.get("on_ground", false)) and level is WorldRoot:
			var gy := (level as WorldRoot).height_at(at)
			if not is_nan(gy):
				at.y = gy
		holder.global_position = at
		holder.rotation = Vector3(0.0, deg_to_rad(float(st.yaw)), 0.0)
		var rig := holder.get_meta("rig") as StonebackRig if holder.has_meta("rig") else null
		if rig != null and str(st.clip) != "" and rig.model != null:
			var length := rig.clip_length(str(st.clip))
			var ct := float(st.clip_s)
			ct = fposmod(ct, maxf(length, 0.01)) if bool(st.get("loop", false)) else clampf(ct, 0.0, length)
			rig.pose(str(st.clip), ct)
		var king := holder.get_meta("king") as OgreKingModel if holder.has_meta("king") else null
		if king != null and str(st.clip) != "" and king.model != null:
			var klen := king.clip_length(str(st.clip))
			var kt := float(st.clip_s)
			kt = fposmod(kt, maxf(klen, 0.01)) if bool(st.get("loop", false)) else clampf(kt, 0.0, klen)
			king.pose(str(st.clip), kt)
		var warden := holder.get_meta("warden") as RootwardenModel if holder.has_meta("warden") else null
		if warden != null and str(st.clip) != "" and warden.model != null:
			var wlen := warden.clip_length(str(st.clip))
			var wt := float(st.clip_s)
			wt = fposmod(wt, maxf(wlen, 0.01)) if bool(st.get("loop", false)) else clampf(wt, 0.0, wlen)
			warden.pose(str(st.clip), wt)
		var model := holder.get_meta("model") as GiantModel if holder.has_meta("model") else null
		if model != null and str(st.clip) != "":
			_pose_giant(model, str(st.clip), float(st.clip_s), bool(st.get("loop", false)))
		var person := holder.get_meta("person") as PersonModel if holder.has_meta("person") else null
		if person != null and str(st.clip) != "" and person.player() != null:
			var ap := person.player()
			var full := StringName(String(PersonModel.LIBRARY) + "/" + str(st.clip))
			if ap.has_animation(full):
				if ap.current_animation != String(full):
					ap.play(full)
				ap.seek(fposmod(float(st.clip_s), maxf(ap.get_animation(full).length, 0.01)), true)


## OPEN1: a giant actor in clip `clip` (SkinnedRig's library: airborne, land, roar, idle...) at `clip_s` seconds
## (wrapped when it loops, else held at its end).
func _pose_giant(model: GiantModel, clip: String, clip_s: float, loop: bool) -> void:
	var ap := model.get_node_or_null(GiantModel.IDLE_PLAYER) as AnimationPlayer
	if ap == null:
		return
	var full := StringName(String(SkinnedRig.LIBRARY) + "/" + clip)
	if not ap.has_animation(full):
		return
	if ap.current_animation != String(full):
		ap.play(full)
	var length := maxf(ap.get_animation(full).length, 0.01)
	ap.seek(fposmod(clip_s, length) if loop else clampf(clip_s, 0.0, length - 0.001), true)
	ap.pause()


## The cues, shakes and dust whose tick lies in [t0, t1).
func _fire(t0: int, t1: int) -> void:
	for c: Dictionary in CutsceneRules.due(rec, "cues", t0, t1):
		cues_played.append(str(c.cue))
		if Audio != null and Audio.has_method("play"):
			Audio.play(str(c.cue), Vector3.INF, {"volume_db": float(c.get("volume_db", 0.0)), "reason": "cutscene"})
	for d: Dictionary in CutsceneRules.due(rec, "dust", t0, t1):
		if DustBurst.puff(stage, CutsceneRules.vec3(d.get("at")), float(d.get("size", 8.0)), int(d.get("count", 20)),
				float(d.get("speed", 8.0))) != null:
			dust_raised += 1


func _update_ui() -> void:
	if rec.is_empty() or _subtitle == null:
		return
	var t := maxi(tick, 0)
	_subtitle.text = CutsceneRules.line_at(rec, t) if tick >= 0 and not _returning else ""
	var fade := 1.0 if tick < 0 or _returning else CutsceneRules.fade_at(rec, t)
	_fade.color.a = fade
	var ta := 0.0 if _returning else CutsceneRules.title_at(rec, t)
	var card: Dictionary = rec.get("title", {}) if typeof(rec.get("title")) == TYPE_DICTIONARY else {}
	_title.text = str(card.get("text", ""))
	_sub.text = str(card.get("sub", ""))
	_title.modulate.a = ta
	_sub.modulate.a = ta
	# OPEN1: the black bars slide away as the camera hands over to the play camera
	var h := 0.0 if _returning or tick < 0 else CutsceneRules.handover_at(rec, t)
	for i in _bars.size():
		if i == 0:
			_bars[i].offset_bottom = LETTERBOX_PX * (1.0 - h)
		else:
			_bars[i].offset_top = -LETTERBOX_PX * (1.0 - h)


## The subtitle shown now (tests).
func subtitle() -> String:
	return _subtitle.text if _subtitle != null else ""


func _finish(was_skipped: bool) -> void:
	if _done:
		return
	_done = true
	skipped = was_skipped
	print("CUTSCENE_END %s frame %d%s" % [cutscene_id, Engine.get_frames_drawn(), " skipped" if was_skipped else ""])
	_restore()
	var w := level as WorldRoot if level != null and is_instance_valid(level) else null
	if w != null and w.streamer != null and w.player() != null:
		w.streamer.focus(w.player().global_position)
		if not w.streamer.ring_ready(w.player().global_position):
			# (A5: the giant's own ground back in, behind black, before the world runs again)
			_returning = true
			_update_ui()
			return
	_close_now()


## B2 (B1's last-pass row): freed without a skip (ScreenStack.close_all(), the level going) it still gives back
## what it took.
func _exit_tree() -> void:
	if not _done:
		_done = true
		print("CUTSCENE_END %s frame %d closed" % [cutscene_id, Engine.get_frames_drawn()])
	_restore()


## Gives back the camera that was current, the hidden giant and titans, and frees its stage (once).
func _restore() -> void:
	_restore_light()
	beams.clear()
	if _prev_camera != null and is_instance_valid(_prev_camera) and _prev_camera.is_inside_tree():
		_prev_camera.make_current()
	_prev_camera = null
	if _hidden_player != null and is_instance_valid(_hidden_player):
		_hidden_player.visible = true
	for id: String in actors:
		var h := actors[id] as Node3D
		var person := h.get_meta("person") as PersonModel if is_instance_valid(h) and h.has_meta("person") else null
		if person != null:
			PersonModel.release(person)
	if stage != null and is_instance_valid(stage):
		stage.queue_free()
	stage = null
	actors.clear()
	rockfalls.clear()
	_rest.clear()
	for titan in _hidden_titans:
		if is_instance_valid(titan):
			titan.visible = true
	_hidden_titans.clear()


## A5: one frame of the wait for the giant's ring at the end (a ring slice a frame), then the close.
func _return_step() -> void:
	var w := level as WorldRoot if level != null and is_instance_valid(level) else null
	_return_wait += 1
	if w == null or w.streamer == null or w.player() == null or _return_wait > RETURN_WAIT_LIMIT:
		_close_now()
		return
	var at := w.player().global_position
	w.streamer.load_ring_slice(at)
	if w.streamer.ring_ready(at):
		_close_now()


func _close_now() -> void:
	_returning = false
	close({"cutscene": cutscene_id, "skipped": skipped, "ticks": maxi(tick, 0)})


## B4 (the milestone B gate): the giant actor's look - the player's own as it is drawn now (its armour worn and shown
## over its record: PlayerAppearance.look), else the session's character in the equipment saved with it.
static func giant_look() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var p := tree.get_first_node_in_group("player") as GiantPlayer if tree != null else null
	if p != null and p.appearance != null and not p.appearance.look().is_empty():
		return p.appearance.look()
	var character: Dictionary = GameSession.character
	var record: Dictionary = character.get("appearance", {}) if typeof(character.get("appearance")) == TYPE_DICTIONARY else {}
	var eq: Variant = GameSession.expansion.get("equipment", {}) if typeof(GameSession.expansion) == TYPE_DICTIONARY else {}
	return Armour.look_of(record, eq if typeof(eq) == TYPE_DICTIONARY else {}, str(character.get("ancestry", "")))

