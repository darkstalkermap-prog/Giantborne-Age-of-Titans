extends Node
## The grip study (W1): how the giant holds and swings each of his weapons, frame by frame. For each subject it
## spawns the real giant (the skinned body, the pose brain, the game's own weapon records and movesets) on a bare
## floor, plays one action a row through the giant's InputRouter (as a player's hands would) and draws chosen frames
## of each from two cameras: a front three-quarter view of the whole body and a close view that follows the hands.
## The frames are chosen on the action's own clock (the windup's, the active's and the recovery's fractions), so the
## same frames are drawn before and after a change. Nothing here ships: it lives under tools/.
##
##   xvfb-run -a -s "-screen 0 640x480x24" tools/gd.sh --path . --rendering-driver opengl3 --resolution 64x64 \
##     --audio-driver Dummy --fixed-fps 60 res://tools/grip_study/grip_study.tscn -- --no-user-settings \
##     --out=<dir> [--only=club,sword] [--rows=idle,light_1] [--list]
##
## Writes <out>/<subject>__<row>__<frame>__<camera>.png (camera "wide" or "hands") and prints GRIP_STUDY lines.
## tools/grip_study/make_sheets.py puts a before and an after run side by side, a sheet a subject.

const PREFIX := "GRIP_STUDY "
const GIANT := "res://scenes/player/giant.tscn"
const WATCHDOG_S := 3000.0
const WIDE := Vector2i(400, 400)
const HANDS := Vector2i(400, 300)
## The camera's side (degrees: 0 in front of the giant, + to his right) and its pitch.
const CAM_YAW := 38.0
const CAM_PITCH := 8.0

## The subjects: the weapon, the growth stage it is shown at, the rows.
const ATTACK_ROWS := ["idle", "walk", "light_1", "light_2", "light_3", "heavy", "block"]
const SUBJECTS := {
	"club": {"weapon": "weapon.club", "stage": 1},
	"sword": {"weapon": "weapon.sword", "stage": 1},
	"hammer": {"weapon": "weapon.hammer", "stage": 1},
	"axe": {"weapon": "weapon.axe", "stage": 1},
	"quarry_maul": {"weapon": "weapon.quarry_maul", "stage": 1},
	"cinder_maul": {"weapon": "weapon.cinder_maul", "stage": 1},
	"fists": {"weapon": "weapon.fists", "stage": 4},
	"tree_oak": {"weapon": "weapon.tree_oak", "stage": 3, "yaw": -35.0},
	"tree_pine": {"weapon": "weapon.tree_pine", "stage": 4, "yaw": -35.0},
	"club_great_s8": {"weapon": "weapon.club_greatforged", "stage": 8},
	"sword_s6_pastfit": {"weapon": "weapon.sword", "stage": 6},
}
## The other people and creatures that carry weapons: the scene, the actions drawn (forced on the controller), the
## growth of nothing (they are their record's size).
const ENEMIES := {
	"rival_giant": {"scene": "res://scenes/enemies/rival_giant.tscn",
		"actions": ["ability.giant_axe_combo_1", "ability.giant_axe_combo_2", "ability.giant_axe_chop"]},
	"harrok": {"scene": "res://scenes/enemies/harrok.tscn", "actions": ["ability.harrok_combo_1", "ability.harrok_chop"]},
	"soldier": {"scene": "res://scenes/enemies/soldier.tscn", "actions": ["ability.soldier_slash", "ability.soldier_chop"]},
	"pikeman": {"scene": "res://scenes/enemies/pikeman.tscn", "actions": ["ability.pike_thrust"]},
	"shieldman": {"scene": "res://scenes/enemies/shieldman.tscn", "actions": ["ability.shield_bash"]},
	"ogre": {"scene": "res://scenes/enemies/ogre.tscn", "actions": ["ability.ogre_smash", "ability.ogre_sweep"]},
	"troll": {"scene": "res://scenes/enemies/troll.tscn", "actions": ["ability.troll_club"]},
	"ogre_king": {"scene": "res://scenes/enemies/ogre_king.tscn", "actions": ["ability.boss_combo_1", "ability.boss_slam"]},
	"stoneback": {"scene": "res://scenes/enemies/stoneback.tscn", "actions": ["ability.stoneback_smash", "ability.stoneback_sweep"]},
	"hollow": {"scene": "res://scenes/enemies/hollow.tscn",
		"actions": ["ability.hollow_cleave", "ability.hollow_reap", "ability.hollow_thrust"]},
	"stormcaller": {"scene": "res://scenes/enemies/stormcaller.tscn", "actions": ["ability.stormcaller_slam", "ability.stormcaller_sweep"]},
	"cinder": {"scene": "res://scenes/enemies/cinder.tscn", "actions": ["ability.cinder_slam", "ability.cinder_sweep"]},
	"bastion": {"scene": "res://scenes/enemies/bastion.tscn", "actions": ["ability.bastion_hammer", "ability.bastion_sweep"]},
	"orrik": {"scene": "res://scenes/enemies/orrik.tscn", "actions": ["ability.orrik_combo_1", "ability.orrik_chop"]},
}
## The frames of an action: [phase, fraction] (ActionDef.Phase: 1 windup, 2 active, 3 recovery).
const ACTION_FRAMES := [[1, 0.0], [1, 0.45], [1, 0.85], [2, 0.0], [2, 0.5], [2, 0.95], [3, 0.3], [3, 0.75]]
## Rows without an action: the frames' ticks from the row's start.
const IDLE_TICKS := [0, 20, 40, 60, 80, 100]
const WALK_TICKS := [40, 47, 54, 61, 68, 75, 82, 89]
const BLOCK_TICKS := [1, 4, 8, 14, 24, 40]

var out_dir := ""
var only: PackedStringArray = []
var rows_only: PackedStringArray = []
var _written := 0
var _world: Node3D = null
var _player: GiantPlayer = null
## The actor the cameras follow (the giant, or an enemy).
var _actor: Node3D = null
var _vp := {}
## The cameras' side for this subject (degrees; CAM_YAW unless the subject names one: the trees, carried upright at
## the right shoulder, hide the hands from the right).
var _yaw := CAM_YAW
var _cam := {}


func _ready() -> void:
	get_tree().create_timer(WATCHDOG_S).timeout.connect(func() -> void:
		print(PREFIX + JSON.stringify({"error": "timed out", "written": _written}))
		get_tree().quit(3))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			only = arg.substr(7).split(",", false)
		elif arg.begins_with("--rows="):
			rows_only = arg.substr(7).split(",", false)
		elif arg == "--list":
			for s: String in SUBJECTS.keys() + ENEMIES.keys():
				print(PREFIX + "subject " + s)
			get_tree().quit(0)
			return
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://grip_study")
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().disable_3d = true   # only the study's own viewports draw
	SkinnedRig.enable_for_tests()
	_make_viewports()
	await get_tree().process_frame
	_run.call_deferred()


func _make_viewports() -> void:
	for cam_name: String in ["wide", "hands"]:
		var vp := SubViewport.new()
		vp.size = WIDE if cam_name == "wide" else HANDS
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.msaa_3d = Viewport.MSAA_2X
		var cam := Camera3D.new()
		cam.current = true
		cam.near = 0.05
		cam.far = 400.0
		vp.add_child(cam)
		add_child(vp)
		_vp[cam_name] = vp
		_cam[cam_name] = cam


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	for subject: String in SUBJECTS:
		if not only.is_empty() and not subject in only:
			continue
		await _study(subject, SUBJECTS[subject])
	for subject: String in ENEMIES:
		if not only.is_empty() and not subject in only:
			continue
		await _study_enemy(subject, ENEMIES[subject])
	print(PREFIX + JSON.stringify({"written": _written, "ms": Time.get_ticks_msec() - t0}))
	get_tree().quit(0)


# --------------------------------------------------------------------------- the world

func _build_world() -> void:
	Sim.clear_pending()
	WorldState.clear()
	Settings.session["camera_mode"] = 0
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	_world = Node3D.new()
	_world.name = "StudyWorld"
	add_child(_world)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = HitQueryAdapter.LAYER_WORLD
	floor_body.collision_mask = 0
	floor_body.position = Vector3(0, -0.5, 0)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	cs.shape = box
	floor_body.add_child(cs)
	_world.add_child(floor_body)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.26, 0.28, 0.25)
	gm.roughness = 1.0
	ground.material_override = gm
	_world.add_child(ground)
	# a grid of lines a metre apart, so the feet's weight shifts read
	for i in range(-20, 21, 2):
		for axis in 2:
			var line := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.03, 0.01, 40.0) if axis == 0 else Vector3(40.0, 0.01, 0.03)
			line.mesh = bm
			line.position = Vector3(float(i), 0.005, 0.0) if axis == 0 else Vector3(0.0, 0.005, float(i))
			var lm := StandardMaterial3D.new()
			lm.albedo_color = Color(0.16, 0.17, 0.15)
			line.material_override = lm
			_world.add_child(line)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	_world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20.0, 200.0, 0.0)
	fill.light_energy = 0.45
	_world.add_child(fill)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.68, 0.74)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.82)
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	_world.add_child(env)


func _free_world() -> void:
	if _world != null:
		_world.queue_free()
		_world = null
	_player = null
	_actor = null
	await get_tree().process_frame
	await get_tree().process_frame
	Sim.clear_pending()


func _ticks(n: int) -> void:
	var target := Sim.tick + n
	var guard := 0
	while Sim.tick < target and guard < n * 4 + 20:
		await get_tree().process_frame
		guard += 1


func _spawn(subject: Dictionary) -> bool:
	_build_world()
	_player = (load(GIANT) as PackedScene).instantiate() as GiantPlayer
	_player.position = Vector3(0, 0.05, 0)
	_world.add_child(_player)
	_actor = _player
	_player.router.use_injection = true
	_player.camera_rig.yaw = 0.0
	for i in 60:
		await _ticks(1)
		if _player.is_on_floor():
			break
	var stage := int(subject.get("stage", 1))
	if stage != 1 and not bool(_player.growth.debug_set_stage(stage).get("ok", false)):
		print(PREFIX + "stage %d refused" % stage)
		return false
	await _ticks(10)
	var r: Dictionary = _player.equipment.grant_weapon(str(subject.weapon), true)
	if not bool(r.get("ok", false)):
		print(PREFIX + "equip %s refused: %s" % [subject.weapon, r])
		return false
	await _ticks(40)
	return true


# --------------------------------------------------------------------------- the rows

func _study(subject_name: String, subject: Dictionary) -> void:
	var t1 := Time.get_ticks_msec()
	_yaw = float(subject.get("yaw", CAM_YAW))
	if not await _spawn(subject):
		await _free_world()
		return
	for row: String in ATTACK_ROWS:
		if not rows_only.is_empty() and not row in rows_only:
			continue
		if subject_name == "fists" and row == "light_3":
			continue   # the fists' third blow is a grab, not a weapon swing
		await _row(subject_name, row)
		_reset_inputs()
		await _ticks(70)
	print(PREFIX + "drawn %s in %d ms" % [subject_name, Time.get_ticks_msec() - t1])
	await _free_world()


func _study_enemy(subject_name: String, spec: Dictionary) -> void:
	var t1 := Time.get_ticks_msec()
	_yaw = float(spec.get("yaw", CAM_YAW))
	_build_world()
	var e := (load(str(spec.scene)) as PackedScene).instantiate() as EnemyActor
	e.entity_id = "study." + subject_name
	e.ai_enabled = false
	e.position = Vector3(0, 0.05, 0)
	_world.add_child(e)
	_actor = e
	await _ticks(20)
	if e.has_method("wake") and bool(e.get("dormant")):
		e.call("wake", "study")
		await _ticks(400)   # (the waking's own clip)
	await _ticks(60)
	if rows_only.is_empty() or "idle" in rows_only:
		await _timed(subject_name, "idle", IDLE_TICKS)
	for id: String in spec.actions:
		var row := id.trim_prefix("ability.")
		if not rows_only.is_empty() and not row in rows_only:
			continue
		var act := GameData.get_action(id)
		if act == null:
			print(PREFIX + "no action " + id)
			continue
		e.controller.force_action(act)
		await _frames_of(subject_name, row, act)
		await _ticks(90)
	print(PREFIX + "drawn %s in %d ms" % [subject_name, Time.get_ticks_msec() - t1])
	await _free_world()


## Draws ACTION_FRAMES of `act` on its own clock as the actor's rig shows it.
func _frames_of(subject: String, row: String, act: ActionDef) -> void:
	var i := 0
	var guard := 0
	var seen := false
	while guard < 900 and i < ACTION_FRAMES.size():
		guard += 1
		await get_tree().process_frame
		var s := _rig_state()
		var a: ActionDef = s.get("action")
		if a == null or a.id != act.id:
			if seen:
				break
			continue
		seen = true
		var phase := int(s.get("phase", 0))
		var f := float(s.get("phase_fraction", 0.0))
		while i < ACTION_FRAMES.size():
			var want: Array = ACTION_FRAMES[i]
			if phase > int(want[0]) or (phase == int(want[0]) and f >= float(want[1])):
				await _capture(subject, row, i, "%s %d %.2f" % [a.id, phase, f])
				i += 1
			else:
				break
	if i < ACTION_FRAMES.size():
		print(PREFIX + "%s %s: only %d frames" % [subject, row, i])


func _rig_state() -> Dictionary:
	var rig: Variant = _actor.get("rig") if "rig" in _actor else _actor.get_node_or_null("Visual")
	if rig != null and (rig as Object).has_method("rig_state"):
		return (rig as Object).call("rig_state")
	return _actor.call("get_rig_state") if _actor.has_method("get_rig_state") else {}


func _reset_inputs() -> void:
	var r := _player.router
	r.set_injected_move(Vector2.ZERO)
	r.set_injected_hold(&"block", false)
	r.set_injected_hold(&"sprint", false)
	_player.controller.cooldowns.clear()
	var pools := _player.entity.combatant.pools
	pools.stamina = pools.stamina_max


func _row(subject: String, row: String) -> void:
	var r := _player.router
	_reset_inputs()
	match row:
		"idle":
			await _timed(subject, row, IDLE_TICKS)
		"walk":
			r.set_injected_move(Vector2(0, 1))
			await _timed(subject, row, WALK_TICKS)
			r.set_injected_move(Vector2.ZERO)
		"block":
			r.set_injected_hold(&"block", true)
			r.inject_edge(&"block_press")
			await _timed(subject, row, BLOCK_TICKS)
			r.set_injected_hold(&"block", false)
			r.inject_edge(&"block_release")
		"light_1", "light_2", "light_3":
			var n := int(row.substr(6))
			if _chain_length(str(_player.controller.loadout.get("light", ""))) >= n:
				await _chain(subject, row, n, &"light")
		"heavy":
			await _chain(subject, row, 1, &"heavy")


## How many blows a light chain has (its chain_next links).
static func _chain_length(id: String) -> int:
	var n := 0
	var seen := {}
	while id != "" and not seen.has(id):
		seen[id] = true
		var a := GameData.get_action(id)
		if a == null:
			break
		n += 1
		id = a.chain_next
	return n


## Frames at the given ticks from the row's start.
func _timed(subject: String, row: String, ticks: Array) -> void:
	var start := Sim.tick
	var i := 0
	var guard := 0
	while i < ticks.size() and guard < 400:
		guard += 1
		if Sim.tick - start >= int(ticks[i]):
			await _capture(subject, row, i)
			i += 1
		else:
			await get_tree().process_frame


## Presses `edge` `count` times as a combo (each press as the last blow's recovery starts) and draws the last blow's
## ACTION_FRAMES on its own clock.
func _chain(subject: String, row: String, count: int, edge: StringName) -> void:
	var r := _player.router
	var rig := _player.get_node("Visual") as SkinnedRig
	r.inject_edge(edge)
	var pressed := 1
	var started: ActionDef = null
	var i := 0
	var guard := 0
	var last_action: ActionDef = null
	var pressed_in: ActionDef = null
	while guard < 600:
		guard += 1
		await get_tree().process_frame
		var s := rig.rig_state()
		var a: ActionDef = s.get("action")
		var phase := int(s.get("phase", 0))
		var f := float(s.get("phase_fraction", 0.0))
		if a != null and a != last_action:
			last_action = a
			started = a if pressed >= count else null
		if a != null and pressed < count and phase == ActionDef.Phase.RECOVERY and a != pressed_in:
			pressed_in = a
			var pools := _player.entity.combatant.pools
			pools.stamina = pools.stamina_max
			r.inject_edge(edge)
			pressed += 1
			continue
		if started == null:
			if a == null and pressed >= count and last_action != null:
				break
			continue
		if a != started:
			break
		while i < ACTION_FRAMES.size():
			var want: Array = ACTION_FRAMES[i]
			if phase > int(want[0]) or (phase == int(want[0]) and f >= float(want[1])):
				await _capture(subject, row, i, "%s %d %.2f" % [a.id, phase, f])
				i += 1
			else:
				break
		if i >= ACTION_FRAMES.size():
			break
	if i < ACTION_FRAMES.size():
		print(PREFIX + "%s %s: only %d frames" % [subject, row, i])


# --------------------------------------------------------------------------- drawing

## Draws both cameras on this frame (the frame's pose: the viewports draw at the end of it).
func _capture(subject: String, row: String, i: int, note := "") -> void:
	_place_cameras()
	for cam_name: String in _vp:
		(_vp[cam_name] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	for cam_name: String in _vp:
		var img := (_vp[cam_name] as SubViewport).get_texture().get_image()
		var path := out_dir.path_join("%s__%s__%d__%s.png" % [subject, row, i, cam_name])
		if img.save_png(path) == OK:
			_written += 1
	var rig := _actor.get_node_or_null("Visual")
	if rig is SkinnedRig and (rig as SkinnedRig).modifier() != null:
		var mod := (rig as SkinnedRig).modifier()
		var st := (rig as SkinnedRig).rig_state()
		var act: ActionDef = st.get("action")
		note += " | state %d action %s key %.2f main %.2f two %.2f off_haft %.3f m" % [int(st.get("state", 0)),
			act.id if act != null else "-", float(mod.stats.get("key", 0.0)), float(mod.get("grip_main") if "grip_main" in mod else 0.0), float(mod.get("two_w") if "two_w" in mod else 0.0),
			float(mod.stats.get("off_haft_m", 0.0))]
	var tg: Variant = rig.get("grip") if rig != null and "grip" in rig else null
	if tg is TitanGrip:
		note += " | titan grip w %.2f clip %.2f held %.2f forearms" % [(tg as TitanGrip).w, (tg as TitanGrip).clip_gap,
			(tg as TitanGrip).held_gap]
	if rig is PersonRig:
		note += " | level %s posed %d" % [(rig as PersonRig).level_name(), (rig as PersonRig).skinned_frames]
	if note != "":
		print(PREFIX + "%s %s %d: %s" % [subject, row, i, note])


func _place_cameras() -> void:
	var rig := _actor.get_node_or_null("Visual") as ActorRig
	var k := maxf(rig.body_scale, 0.01) if rig != null and _player != null else 1.0
	if _player == null:
		var rec: Dictionary = _actor.get("record")
		k = float(rec.get("height_m", 3.6576)) / 3.6576
	var xf := _actor.global_transform
	var reach := 1.5 * k + float(_actor.get("weapon_length"))
	var half := maxf(1.95 * k, reach * 0.85)
	var yaw := deg_to_rad(_yaw)
	var pitch := deg_to_rad(CAM_PITCH)
	var dir_local := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	var dir := xf.basis * dir_local
	var wide: Camera3D = _cam.wide
	wide.fov = 38.0
	var target := xf * Vector3(0.0, maxf(half * 0.9, 1.9 * k), 0.0)
	var dist := half / tan(deg_to_rad(wide.fov * 0.5))
	wide.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), target + dir * dist)
	# the hands' camera: both palms (and the weapon fist) in view, from the same side
	var hands: Camera3D = _cam.hands
	hands.fov = 34.0
	var centre := xf * Vector3(0.0, 2.4 * k, 0.0)
	var span := 0.8 * k
	var palms := _palms()
	if palms.size() == 2:
		var pr: Vector3 = palms[0]
		var pl: Vector3 = palms[1]
		centre = (pr + pl) * 0.5
		span = maxf(pr.distance_to(pl) * 0.5 + 0.55 * k, 0.75 * k)
	var hd := span / tan(deg_to_rad(hands.fov * 0.5))
	hands.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), centre + dir * hd)


## The right and the left palm in the world: the giant's modifier's, else the first skeleton's hand bones.
func _palms() -> Array:
	var rig := _actor.get_node_or_null("Visual")
	if rig is SkinnedRig and (rig as SkinnedRig).modifier() != null:
		var mod := (rig as SkinnedRig).modifier()
		var body := (rig as SkinnedRig).body as Node3D
		return [body.global_transform * (mod.palm.r as Vector3), body.global_transform * (mod.palm.l as Vector3)]
	var sk := _find_skeleton(_actor)
	if sk == null:
		return []
	var out: Array = []
	for side: String in ["r", "l"]:
		var i := -1
		for n: String in ["hand_" + side, "Hand_" + side.to_upper(), "hand." + side.to_upper(), "hand_" + side.to_upper()]:
			i = sk.find_bone(n)
			if i >= 0:
				break
		if i < 0:
			return []
		out.append(sk.global_transform * sk.get_bone_global_pose(i).origin)
	return out


static func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skeleton(c)
		if s != null:
			return s
	return null
