class_name ActorRig
extends Node3D
## Procedural low-poly animation for humanoid actors (the giant and soldiers).
##
## Reads the actor's combat state through get_rig_state() and poses limb pivots. During an
## attack's active window the weapon arm uses AttackGeometry exactly, so the swing on screen
## is the swing the hit sweep tests. Purely presentational: never changes gameplay state.
##
## Poses by hit shape: weapon_arc (exact arc), cylinder_pulse (stomp; a roar - a pulse with
## morale damage - flings both arms wide), sector_pulse (a wide horizontal sweep), projectile
## (a one-hand cast, or a two-hand overhead throw for boulders and bodies) and none (a two-arm
## flex for self buffs). A rig state may carry "pose_override": {"arm": Vector2, "off":
## Vector2, "exact": bool} (yaw, pitch in degrees) from a player component's rig_state(), which
## wins over every pose (P07 holding). set_status_tint() keeps a status colour on the materials
## (HitFeedback); hit flashes still play on top of it.
##
## P22 (decision 9): the rig's parts are merged per pivot into vertex-coloured meshes that share
## one material, which the rig copies once per actor (RigPaint): a hit flash sets that material's
## emission and a status tint multiplies its albedo. render_lod_m swaps the rig for its one-box
## proxy by distance (RigPaint.apply_render_lod; set by the builder for people, by EnemyActor from
## the enemy record).

@export var weapon_arm_path: NodePath
@export var off_arm_path: NodePath
@export var leg_left_path: NodePath
@export var leg_right_path: NodePath
@export var torso_path: NodePath
@export var body_path: NodePath
@export var idle_arm_pose := Vector2(12.0, -78.0)    ## (yaw, pitch) of the weapon arm at rest
@export var off_idle_pose := Vector2(-10.0, -80.0)
@export var block_pose := Vector2(-45.0, 12.0)
@export var off_block_pose := Vector2(30.0, 8.0)
@export var stride_length_m := 1.6
@export var leg_swing_rad := 0.55
## P22: beyond this distance (m) the renderer draws the one-box proxy instead of the rig (AI LOD
## tiers 0 and 1; RigPaint.apply_render_lod). 0 = never.
@export var render_lod_m := 0.0

var actor: Node3D
var weapon_arm: Node3D
var off_arm: Node3D
var leg_left: Node3D
var leg_right: Node3D
var torso: Node3D
var body: Node3D
var _walk_phase := 0.0
var _flash := 0.0
var _flash_color := Color(1.0, 0.95, 0.85)
var _materials: Array[StandardMaterial3D] = []
var _base_colors: Array[Color] = []
var _material_copies: Dictionary = {}   ## source material -> this rig's copy (RigPaint)
## The copy of Visual/LodProxy under Body that the renderer shows beyond render_lod_m (P22).
var far_proxy: MeshInstance3D = null
## P49: the model's shadows-only mesh when it has one (RigPaint.use_shadow_proxy), else null.
var shadow_proxy: MeshInstance3D = null
var _fall := 0.0
var _stagger_time := 0.0
var _arm := Vector2.ZERO
var _off := Vector2.ZERO


func _ready() -> void:
	actor = get_parent() as Node3D
	weapon_arm = get_node_or_null(weapon_arm_path) as Node3D
	off_arm = get_node_or_null(off_arm_path) as Node3D
	leg_left = get_node_or_null(leg_left_path) as Node3D
	leg_right = get_node_or_null(leg_right_path) as Node3D
	torso = get_node_or_null(torso_path) as Node3D
	body = get_node_or_null(body_path) as Node3D
	_arm = idle_arm_pose
	_off = off_idle_pose
	_make_materials_unique(self)
	if render_lod_m > 0.0:
		set_render_lod(render_lod_m)
	# P49 (plan M11 §2.2): a skinned model with a ShadowProxy casts its shadow through that one mesh.
	shadow_proxy = RigPaint.use_shadow_proxy(self)


## P22: the distance LOD (see RigPaint): beyond lod_m metres the renderer draws the one-box proxy
## instead of the rig (0 = never). Callable again (EnemyActor applies its record's value).
func set_render_lod(lod_m: float) -> void:
	render_lod_m = maxf(0.0, lod_m)
	far_proxy = RigPaint.apply_render_lod(self, body, render_lod_m)
	_p30_apply_mid()   # P30: the merged rest-pose mesh at mid distance (low preset)


## Places the weapon shoulder exactly where the data says the hit sweep pivots. `pivot_local`
## is in the actor's space; the shoulders live in the (scaled) Body, so it is divided by the
## body scale (P05).
func set_weapon_pivot(pivot_local: Vector3) -> void:
	_pivot_local = pivot_local
	_pivot_set = true
	var p := pivot_local / body_scale
	if weapon_arm != null:
		weapon_arm.position = p
	if off_arm != null:
		off_arm.position = Vector3(-p.x, p.y, p.z)


func flash(strength: float, color := Color(1.0, 0.95, 0.85)) -> void:
	_flash = maxf(_flash, strength * float(Settings.get_value("hit_flash")))
	_flash_color = color


## Gives the meshes under `node` this rig's copies of their materials: one per source material,
## so a merged rig (one shared material) gets one material per actor (P22, RigPaint).
func _make_materials_unique(node: Node) -> void:
	RigPaint.make_unique(node, _materials, _base_colors, _material_copies)


static func _aim(node: Node3D, pose: Vector2) -> void:
	if node == null:
		return
	var dir := AttackGeometry.local_direction(pose.x, clampf(pose.y, -AttackGeometry.MAX_PITCH_DEG, AttackGeometry.MAX_PITCH_DEG))
	node.basis = Basis.looking_at(dir, Vector3.UP)


func _process(delta: float) -> void:
	if actor == null or not actor.has_method("get_rig_state"):
		return
	var s: Dictionary = actor.get_rig_state()
	var state: int = s.get("state", 0)
	var action: ActionDef = s.get("action")
	var phase: int = s.get("phase", ActionDef.Phase.NONE)
	var f: float = s.get("phase_fraction", 0.0)
	var speed: float = s.get("speed", 0.0)
	var arm := idle_arm_pose
	var off := off_idle_pose
	var exact := false
	var twist := 0.0
	var override: Variant = s.get("pose_override")
	if typeof(override) == TYPE_DICTIONARY:
		arm = override.get("arm", arm)
		off = override.get("off", off)
		exact = bool(override.get("exact", false))
	elif action != null and (action.hit_shape in ["sector_pulse", "projectile", "none", "foot_stamp"] \
			or is_weapon_chop(action)) and action.is_attack():
		var pose := ability_pose(action, phase, f)
		arm = pose[0]
		off = pose[1]
		twist = deg_to_rad(pose[2])
	elif action != null and action.hit_shape == "weapon_arc":
		# C3b: a combo's next blow winds up from where the last one left the arm (_link_pose), not from rest
		arm = AttackGeometry.pose_for(action, phase, f, _link_pose(action, phase))
		# P05: the growth stage's downward arc tilt, exact during ACTIVE like the hit sweep.
		arm.y += float(s.get("arc_pitch_offset_deg", 0.0)) * arc_offset_weight(phase, f)
		exact = phase == ActionDef.Phase.ACTIVE
		off = off_swing_pose(phase, f)
		twist = -deg_to_rad(arm.x) * 0.3
	elif action != null and action.hit_shape == "cylinder_pulse" \
			and float(action.param("morale_damage", 0.0)) > 0.0:
		var pose := ability_pose(action, phase, f)
		arm = pose[0]
		off = pose[1]
	elif action != null and action.hit_shape == "cylinder_pulse":
		var raised := Vector2(20.0, 70.0)
		var slammed := Vector2(10.0, -70.0)
		match phase:
			ActionDef.Phase.WINDUP:
				arm = idle_arm_pose.lerp(raised, f)
				off = off_idle_pose.lerp(Vector2(-raised.x, raised.y), f)
			ActionDef.Phase.ACTIVE:
				arm = slammed
				off = Vector2(-slammed.x, slammed.y)
			_:
				arm = slammed.lerp(idle_arm_pose, f)
				off = Vector2(-slammed.x, slammed.y).lerp(off_idle_pose, f)
	elif state == CombatController.State.BLOCKING or s.get("guarding", false):
		arm = block_pose
		off = off_block_pose
	elif state == CombatController.State.DODGING:
		var dodge_arms := dodge_arm_pose(str(s.get("dodge_style", "roll")))
		arm = dodge_arms[0]
		off = dodge_arms[1]
	var moving := speed > 0.3 and state in [CombatController.State.LOCOMOTION, CombatController.State.BLOCKING]
	if moving:
		_walk_phase += delta * speed / (walk_stride_m(speed) * body_scale) * PI
		_count_footfalls()
	var swing := sin(_walk_phase) * clampf(speed / 5.0, 0.0, 1.2) if moving else 0.0
	_last_state = s          # P43: the brain's outputs, read by SkinnedRig (read accessors below)
	_last_walking = moving
	_last_swing_share = 0.0
	if state == CombatController.State.LOCOMOTION and action == null:
		arm.y += swing * 16.0
		off.y -= swing * 16.0
		_last_swing_share = clampf(speed / 5.0, 0.0, 1.2) if moving else 0.0
	if exact:
		_arm = arm
	else:
		_arm = _arm.lerp(arm, 1.0 - exp(-25.0 * delta))
	_off = _off.lerp(off, 1.0 - exp(-15.0 * delta))
	if _box_posed():
		_aim(weapon_arm, _arm)
		_aim(off_arm, _off)
		var leg_target := swing * leg_swing_rad
		if leg_left != null:
			leg_left.rotation.x = lerpf(leg_left.rotation.x, leg_target, 1.0 - exp(-20.0 * delta))
		if leg_right != null:
			leg_right.rotation.x = lerpf(leg_right.rotation.x, -leg_target, 1.0 - exp(-20.0 * delta))
		if torso != null:
			torso.rotation.y = lerpf(torso.rotation.y, twist, 1.0 - exp(-12.0 * delta))
			_twist_now = torso.rotation.y
	elif torso != null:
		_twist_now = lerpf(_twist_now, twist, 1.0 - exp(-12.0 * delta))
	_update_body(s, delta)
	_update_flash(delta)
	_p30_promote(s)   # P30: an acting rig keeps its full detail out to render_lod_m


## C3b (decision C3b-3): the body's weight in its motion (SkinnedRig turns it on: the giants) - the whole body leans
## from the ankles into its acceleration (forward as he sets off, back as he stops, inward on a curve: LEAN_ACCEL_GAIN of
## the acceleration in stage-1 metres a second squared over g), at most LEAN_MAX_DEG each way, the acceleration smoothed
## over LEAN_SMOOTH_S. Presentation only.
const LEAN_ACCEL_GAIN := 0.55
const LEAN_MAX_DEG := 6.0
const LEAN_SMOOTH_S := 0.12
var motion_lean := false
## W1 (the follow-up): the lean into a tree he shoulders over (PlayerTrees.shove_lean, 0..1): forward and a little
## onto a shoulder, eased in and out by the body's own easing.
const SHOVE_LEAN_DEG := 11.0
const SHOVE_ROLL_DEG := 3.5
var _ml_vel := Vector3.ZERO
var _ml_acc := Vector3.ZERO
var _ml_yaw := 0.0
var _ml_set := false


func _motion_lean(delta: float) -> Vector3:
	if actor == null or delta <= 0.0 or not ("velocity" in actor):
		return Vector3.ZERO
	var v: Vector3 = actor.get("velocity")
	v.y = 0.0
	var yaw := actor.global_rotation.y
	if not _ml_set:
		_ml_set = true
		_ml_vel = v
		_ml_yaw = yaw
	var k := maxf(body_scale, 0.01)
	var a := (v - _ml_vel) / delta
	var dy := wrapf(yaw - _ml_yaw, -PI, PI)
	var smooth := 1.0 - exp(-delta / LEAN_SMOOTH_S)
	if a.length() > 60.0 * k or absf(dy) > deg_to_rad(30.0):
		a = Vector3.ZERO   # (a teleport, a respawn: no lean)
		dy = 0.0
	_ml_acc = _ml_acc.lerp(a, smooth)
	_ml_vel = v
	_ml_yaw = yaw
	var local := actor.global_transform.basis.orthonormalized().inverse() * _ml_acc / k
	var lim := deg_to_rad(LEAN_MAX_DEG)
	# (the top of the body toward the acceleration: about +X a negative angle leans it forward (-Z), about +Z a negative
	# one to the right; a turn's centripetal acceleration is in the velocity's change, so a curve leans him inward)
	return Vector3(clampf(local.z / 9.8 * LEAN_ACCEL_GAIN, -lim, lim), 0.0, clampf(-local.x / 9.8 * LEAN_ACCEL_GAIN, -lim, lim))


func _shove_lean() -> float:
	var trees: Variant = actor.get("trees") if actor != null and "trees" in actor else null
	return (trees as PlayerTrees).shove_lean() if trees is PlayerTrees else 0.0


## C3b (decision C3b-3): the arm a weapon swing winds up from - where the arm was as it began (a combo's next blow flows
## out of the last one's follow-through instead of starting from the rest pose); the rest pose outside a windup.
var _link_action: ActionDef = null
var _link_phase := -1
var _link_arm := Vector2.ZERO


func _link_pose(action: ActionDef, phase: int) -> Vector2:
	if phase == ActionDef.Phase.WINDUP and (action != _link_action or _link_phase != ActionDef.Phase.WINDUP):
		_link_arm = _arm
	_link_action = action
	_link_phase = phase
	return _link_arm if phase == ActionDef.Phase.WINDUP else idle_arm_pose


func _update_body(s: Dictionary, delta: float) -> void:
	if body == null:
		return
	if s.get("dead", false):
		# Play 1: the body falls away from the killing blow (recoil), forward without one
		if _fall <= 0.0:
			_fall_dir = _recoil.normalized() if _recoil.length_squared() > 1e-4 else Vector2(0.0, -1.0)
		_fall = move_toward(_fall, 1.0, delta * 1.6)
		var e := _fall * _fall * (3.0 - 2.0 * _fall)
		body.rotation = Vector3(_fall_dir.y * e * PI * 0.48, 0.0, -_fall_dir.x * e * PI * 0.48)
		body.position = Vector3(-_fall_dir.x * e * 0.4, -e * 0.15, -_fall_dir.y * e * 0.4) * body_scale
		_recoil = Vector2.ZERO
		return
	_fall = 0.0
	var target_rot := recoil_rotation()
	var target_pos := recoil_offset()
	_decay_recoil(delta)
	var rate := 18.0
	if s.get("staggered", false):
		_stagger_time += delta
		target_rot += Vector3(0.14 + sin(_stagger_time * 16.0) * 0.06, 0.0, sin(_stagger_time * 9.0) * 0.05)
	else:
		_stagger_time = 0.0
		if s.get("dodging", false):
			var lean := dodge_lean(str(s.get("dodge_style", "roll")), s.get("dodge_local", Vector3.ZERO))
			target_rot += lean[0]
			rate = lean[1]
		elif motion_lean:
			# (only walking or standing free: a held body, a swing or a cast keeps the body upright - their arms aim in
			# the actor's frame; the lean's acceleration keeps its track meanwhile)
			var lean := _motion_lean(delta)
			if s.get("action") == null and typeof(s.get("pose_override")) != TYPE_DICTIONARY \
					and int(s.get("state", 0)) == CombatController.State.LOCOMOTION:
				var shove := _shove_lean()
				if shove > 0.0:
					# W1 (the follow-up): shouldering a tree over he leans into it, his weight forward - not back,
					# as the slowing alone would lean him - and a little onto the leading shoulder
					target_rot += Vector3(-deg_to_rad(SHOVE_LEAN_DEG) * shove, 0.0, deg_to_rad(SHOVE_ROLL_DEG) * shove)
					rate = 7.0
				else:
					target_rot += lean
	body.rotation = body.rotation.lerp(target_rot, 1.0 - exp(-rate * delta))
	body.position = body.position.lerp(target_pos, 1.0 - exp(-18.0 * delta))


# --------------------------------------------------------------------------- Play 1: a hit's recoil

## A hit knocks the body away from the blow: the whole body (Visual/Body) tips RECOIL_DEG and shifts RECOIL_PUSH_M
## (stage-1 metres, x body_scale) away from the attacker at strength 1, reached in a few frames (the body's own
## easing) and gone at RECOIL_DECAY / s - more for a heavy blow and a heavy weapon (HitFeedback.recoil_strength). A
## second blow adds to the first. A killing blow's way is the way the body falls. Presentation only: called by
## HitFeedback, read by nothing (the giant's own rig flinches instead: SkinnedRig.flinch).
const RECOIL_DEG := 10.0
const RECOIL_PUSH_M := 0.08
const RECOIL_DECAY := 6.5
const RECOIL_MAX := 1.6

var _recoil := Vector2.ZERO   ## away from the blow (actor x, z) x strength
var _fall_dir := Vector2(0.0, -1.0)


func recoil(from_local: Vector3, strength: float) -> void:
	if strength <= 0.0:
		return
	var d := Vector2(from_local.x, from_local.z)
	var away := -d.normalized() if d.length_squared() > 1e-6 else Vector2(0.0, 1.0)
	_recoil = (_recoil + away * strength).limit_length(RECOIL_MAX)


## The recoil now: {"x", "z"} away from the blow x strength (tests).
func recoil_now() -> Vector2:
	return _recoil


## The body's tip away from the blow (about +X a positive angle tips it back, +Z; about +Z a negative one to +X).
func recoil_rotation() -> Vector3:
	var a := deg_to_rad(RECOIL_DEG)
	return Vector3(_recoil.y * a, 0.0, -_recoil.x * a)


func recoil_offset() -> Vector3:
	return Vector3(_recoil.x, 0.0, _recoil.y) * RECOIL_PUSH_M * body_scale


func _decay_recoil(delta: float) -> void:
	if _recoil != Vector2.ZERO:
		_recoil *= exp(-RECOIL_DECAY * delta)
		if _recoil.length_squared() < 1e-5:
			_recoil = Vector2.ZERO


var _flash_applied := 0.0
var _tint := Color(0.0, 0.0, 0.0, 0.0)   ## rgb = status colour, a = strength (0 = none)
var _tint_dirty := false


## A lasting status colour (alpha = strength, 0 removes it), e.g. stone grey under Stone Skin.
func set_status_tint(color: Color) -> void:
	if color.is_equal_approx(_tint):
		return
	_tint = color
	_tint_dirty = true


func status_tint() -> Color:
	return _tint


func _update_flash(delta: float) -> void:
	if _flash <= 0.0 and _flash_applied <= 0.0 and not _tint_dirty:
		return  # nothing to fade: do not touch the materials every frame
	_tint_dirty = false
	_flash = maxf(0.0, _flash - delta * 6.0)
	# P22: the tint multiplies the albedo, the flash is emission (RigPaint).
	RigPaint.paint(_materials, _base_colors, _tint, _flash, _flash_color)
	_flash_applied = _flash


## Arm poses (yaw, pitch in degrees) and the torso twist (degrees) of the ability shapes:
## [weapon arm, off arm, twist] at `phase` and phase fraction `f`.
func ability_pose(action: ActionDef, phase: int, f: float) -> Array:
	var idle := idle_arm_pose
	var off_idle := off_idle_pose
	var t := clampf(f, 0.0, 1.0)
	var e := 1.0 - (1.0 - t) * (1.0 - t)
	var settle := smoothstep(0.0, 1.0, t)
	match action.hit_shape:
		"line_pulse":
			# P64c: the overhead chop (the rival giants' crack along a line): both arms raised over the head across
			# the windup, brought down ahead in the active phase, held low while the crack runs, then the recovery
			var up := Vector2(8.0, 82.0)
			var down := Vector2(4.0, -38.0)
			match phase:
				ActionDef.Phase.WINDUP:
					return [idle.lerp(up, e), off_idle.lerp(Vector2(-up.x, up.y), e), 0.0]
				ActionDef.Phase.ACTIVE:
					var hit := smoothstep(0.0, 0.45, t)
					return [up.lerp(down, hit), Vector2(-up.x, up.y).lerp(Vector2(-down.x, down.y), hit), 0.0]
			return [down.lerp(idle, settle), Vector2(-down.x, down.y).lerp(off_idle, settle), 0.0]
		"sector_pulse":
			var wound := Vector2(110.0, 5.0)
			var swept := Vector2(-110.0, 0.0)
			var guard := Vector2(-30.0, 20.0)
			match phase:
				ActionDef.Phase.WINDUP:
					return [idle.lerp(wound, e), off_idle.lerp(guard, e), 25.0 * e]
				ActionDef.Phase.ACTIVE:
					return [wound.lerp(swept, t), guard, lerpf(25.0, -25.0, t)]
			return [swept.lerp(idle, settle), guard.lerp(off_idle, settle), lerpf(-25.0, 0.0, t)]
		"projectile":
			var spec: Variant = action.param("projectile", {})
			var visual := str((spec as Dictionary).get("visual", "bolt")) if typeof(spec) == TYPE_DICTIONARY else "bolt"
			if visual in ["boulder", "thrown_body"]:
				var up := Vector2(15.0, 85.0)
				var down := Vector2(10.0, 5.0)
				match phase:
					ActionDef.Phase.WINDUP:
						return [idle.lerp(up, e), off_idle.lerp(Vector2(-up.x, up.y), e), 0.0]
					ActionDef.Phase.ACTIVE:
						return [down, Vector2(-down.x, down.y), 0.0]
				return [down.lerp(idle, settle), Vector2(-down.x, down.y).lerp(off_idle, settle), 0.0]
			var raised := Vector2(-25.0, 55.0)
			var thrust := Vector2(-5.0, 5.0)
			match phase:
				ActionDef.Phase.WINDUP:
					return [idle, off_idle.lerp(raised, e), -10.0 * e]
				ActionDef.Phase.ACTIVE:
					return [idle, thrust, -10.0]
			return [idle, thrust.lerp(off_idle, settle), lerpf(-10.0, 0.0, t)]
		"cylinder_pulse":
			var pulled := Vector2(30.0, -40.0)
			var wide := Vector2(85.0, 20.0)
			match phase:
				ActionDef.Phase.WINDUP:
					return [idle.lerp(pulled, e), off_idle.lerp(Vector2(-pulled.x, pulled.y), e), 0.0]
				ActionDef.Phase.ACTIVE:
					return [wide, Vector2(-wide.x, wide.y), 0.0]
			return [wide.lerp(idle, settle), Vector2(-wide.x, wide.y).lerp(off_idle, settle), 0.0]
		"foot_stamp":
			# C3b: the stamp and the stomp - the arms go out for balance as the foot lifts (the weapon arm back and
			# out, the off arm forward and out), are thrown down as it is driven down, then settle; the torso turns a
			# little toward the stamping side (the legs are PoseBrainModifier's)
			var heavy := action.kind == "heavy"
			var out_w := Vector2(105.0, -12.0) if heavy else Vector2(95.0, -30.0)
			var out_o := Vector2(-70.0, 6.0) if heavy else Vector2(-62.0, -14.0)
			var down_w := Vector2(115.0, -48.0)
			var down_o := Vector2(-80.0, -38.0)
			match phase:
				ActionDef.Phase.WINDUP:
					if t < PoseBrainModifier.STAMP_DRIVE_FROM:
						var u := 1.0 - pow(1.0 - t / PoseBrainModifier.STAMP_DRIVE_FROM, 2.0)
						return [idle.lerp(out_w, u), off_idle.lerp(out_o, u), 8.0 * u]
					var v := (t - PoseBrainModifier.STAMP_DRIVE_FROM) / (1.0 - PoseBrainModifier.STAMP_DRIVE_FROM)
					return [out_w.lerp(down_w, v * v), out_o.lerp(down_o, v * v), lerpf(8.0, -4.0, v)]
				ActionDef.Phase.ACTIVE:
					return [down_w, down_o, -4.0]
			return [down_w.lerp(idle, settle), down_o.lerp(off_idle, settle), lerpf(-4.0, 0.0, settle)]
	var flex := Vector2(45.0, 35.0)
	match phase:
		ActionDef.Phase.WINDUP:
			return [idle.lerp(flex, e), off_idle.lerp(Vector2(-flex.x, flex.y), e), 0.0]
		ActionDef.Phase.ACTIVE:
			return [flex, Vector2(-flex.x, flex.y), 0.0]
	return [flex.lerp(idle, settle), Vector2(-flex.x, flex.y).lerp(off_idle, settle), 0.0]


# --------------------------------------------------------------------------- package extensions
# Later packages add their members directly below their own anchor (plan §1.5): P05 the body
# scale k of a growth stage (pivots in Body space are pivot / k), P07 holding and throwing a
# body (a component's rig_state() can also set "pose_override"), P08 the weapon visual per
# weapon record.

## P64c: a chop along a line with the weapon (the rival giants' overhead chop: a line pulse that uses the weapon; the
## player's Earthquake, a line pulse without one, keeps its pose).
## W1: the free off arm through a weapon swing (yaw, pitch in degrees): brought up before the chest as the windup
## draws the weapon back (a guard, and the body's counterweight), swept back and out as the blow goes through, let
## down over the recovery. A two-handed swing puts this hand on the haft instead (PoseBrainModifier).
const OFF_GUARD := Vector2(-15.0, -35.0)
const OFF_BALANCE := Vector2(-50.0, -55.0)


func off_swing_pose(phase: int, f: float) -> Vector2:
	var t := clampf(f, 0.0, 1.0)
	match phase:
		ActionDef.Phase.WINDUP:
			return off_idle_pose.lerp(OFF_GUARD, smoothstep(0.0, 0.7, t))
		ActionDef.Phase.ACTIVE:
			return OFF_GUARD.lerp(OFF_BALANCE, smoothstep(0.0, 1.0, t))
		ActionDef.Phase.RECOVERY:
			return OFF_BALANCE.lerp(off_idle_pose, smoothstep(0.1, 1.0, t))
	return off_idle_pose


static func is_weapon_chop(action: ActionDef) -> bool:
	return action != null and action.hit_shape == "line_pulse" and action.uses_weapon


## @anchor P05
# Growth (P05). The giant's Visual/Body is scaled uniformly by k = height / 3.6576, so the
# authored stage-1 rig keeps exactly the profile's proportions: the pivots in data are divided
# by k (set_weapon_pivot), and the club mesh (1.85 m in Body space) scales to the profile's
# weapon_scale. Collision never uses node scale (PlayerGrowth resizes the shapes). Rig-state
# keys read here: "arc_pitch_offset_deg" (the stage's downward arc tilt, added to the weapon
# arm exactly as the hit sweep adds it) and "dodge_style" (roll | sidestep).

## Emitted on every footfall of the walk cycle (each half stride); the giant shakes its camera
## on it at stage 2 and above (presentation only).
signal footfall

var body_scale := 1.0
var footfalls := 0                 ## footfalls counted so far (tests, debug)
var _pivot_local := Vector3.ZERO   ## the last set_weapon_pivot argument (actor space)
var _pivot_set := false
var _last_step := 0


## Scales Visual/Body uniformly by k and re-places the shoulders (pivots stay in actor space).
func set_body_scale(k: float) -> void:
	body_scale = maxf(k, 0.01)
	if body != null:
		body.scale = Vector3.ONE * body_scale
	if _pivot_set:
		set_weapon_pivot(_pivot_local)


## How much of the arc pitch offset the weapon arm shows at `phase` / fraction `f`: all of it
## during ACTIVE (the swept arc), easing in over the windup and out over the recovery, so the
## arm never jumps at the start or the end of a swing.
static func arc_offset_weight(phase: int, f: float) -> float:
	match phase:
		ActionDef.Phase.WINDUP:
			return clampf(f, 0.0, 1.0)
		ActionDef.Phase.ACTIVE:
			return 1.0
		ActionDef.Phase.RECOVERY:
			return 1.0 - smoothstep(0.0, 1.0, clampf(f, 0.0, 1.0))
	return 0.0


## Arm poses (weapon arm, off arm) while dodging: arms tucked for the stage-1 roll, held lower
## and wider for the heavier sidestep of stages 2-3.
static func dodge_arm_pose(style: String) -> Array:
	if style == "sidestep":
		return [Vector2(35.0, -62.0), Vector2(-35.0, -62.0)]
	return [Vector2(25.0, -50.0), Vector2(-25.0, -50.0)]


## Body lean while dodging toward `dodge_local` (actor space) and how fast it is reached:
## [rotation: Vector3, rate: float]. The roll pitches into the direction of travel; the
## sidestep mostly leans sideways, less and more slowly (the same i-frames and distance).
static func dodge_lean(style: String, dodge_local: Vector3) -> Array:
	if style == "sidestep":
		return [Vector3(-dodge_local.z * 0.08, 0.0, -dodge_local.x * 0.14), 8.0]
	return [Vector3(-dodge_local.z * 0.25, 0.0, -dodge_local.x * 0.25), 18.0]


## The ground a half stride covers at `speed` (stage-1 metres; a footfall each): stride_length_m here. C3b: SkinnedRig
## matches it to the clips' own strides, so the planted foot does not slide.
func walk_stride_m(_speed: float) -> float:
	return stride_length_m


## Emits `footfall` once for every half stride (pi of walk phase) since the last call.
func _count_footfalls() -> void:
	var step := int(floor(_walk_phase / PI))
	if step == _last_step:
		return
	_last_step = step
	footfalls += 1
	footfall.emit()

## @anchor P07
# Grabbing, holding and throwing a body (P07). PlayerGrab.rig_state() writes "holding" (the held
# body's attachment profile, "" when the hand is empty) and "grab_phase" ("reach", "hold",
# "crush", "throw" or ""), and puts grab_pose() into "pose_override". The hand that holds - the
# off hand, the club stays in the right; both hands for a two_hand hold in third person - points
# at the socket where PlayerGrab places the held body, so the visible grip is the simulated one.
# In first person the socket is low and to the left, so neither the arm nor the body covers the
# crosshair.

const GRAB_REACH_POSE := Vector2(-8.0, -20.0)        ## off arm at the end of a grab windup
const THROW_RELEASE_POSE := Vector2(-6.0, 12.0)      ## off arm as a throw lets go
const CRUSH_SHAKE_DEG := 2.5


## (yaw, pitch) in degrees that point an arm from `shoulder` at `point` (both in actor space;
## the inverse of AttackGeometry.local_direction).
static func aim_pose(shoulder: Vector3, point: Vector3) -> Vector2:
	var d := point - shoulder
	if d.length_squared() < 1e-10:
		return Vector2.ZERO
	d = d.normalized()
	return Vector2(rad_to_deg(atan2(d.x, -d.z)), rad_to_deg(asin(clampf(d.y, -1.0, 1.0))))


## The arm poses of a grab phase, as a "pose_override": {"arm": weapon arm, "off": off arm,
## "exact": false}. `socket` is the hand socket and `pivot` the weapon shoulder (the off shoulder
## mirrors it), both in actor space; `two_hands` puts the weapon hand on the socket too (a two_hand
## hold in third person; in first person every hold is the off hand's, low and to the left);
## `phase` / `f` are the running action's phase and fraction; `time_s` drives the squeeze.
##   reach  the off hand reaches forward over the windup
##   hold   the off hand (two hands: both) on the socket
##   crush  the hold, squeezing
##   throw  the hold while it winds back (the socket moves), then the arm follows through
##   eat    (N1) the hand empty at the mouth after the bite, back to rest across the recovery
static func grab_pose(grab_phase: String, two_hands: bool, socket: Vector3, pivot: Vector3,
		idle_arm: Vector2, idle_off: Vector2, phase: int, f: float, time_s: float) -> Dictionary:
	var off_shoulder := Vector3(-pivot.x, pivot.y, pivot.z)
	var hold_off := aim_pose(off_shoulder, socket)
	var hold_arm := aim_pose(pivot, socket) if two_hands else idle_arm
	var t := clampf(f, 0.0, 1.0)
	match grab_phase:
		"reach":
			return {"arm": idle_arm, "off": idle_off.lerp(GRAB_REACH_POSE, 1.0 - (1.0 - t) * (1.0 - t)),
				"exact": false}
		"crush":
			var shake := Vector2(sin(time_s * 55.0), cos(time_s * 47.0)) * CRUSH_SHAKE_DEG
			return {"arm": hold_arm + shake * 0.5, "off": hold_off + shake, "exact": false}
		"eat":
			# N1: the mouthful taken, the empty hand comes back from the mouth to rest across the recovery
			var back := smoothstep(0.0, 1.0, t) if phase == ActionDef.Phase.RECOVERY else 0.0
			return {"arm": idle_arm, "off": hold_off.lerp(idle_off, back), "exact": false}
		"throw":
			if phase == ActionDef.Phase.ACTIVE or phase == ActionDef.Phase.RECOVERY:
				var settle := smoothstep(0.0, 1.0, t) if phase == ActionDef.Phase.RECOVERY else 0.0
				return {"arm": idle_arm, "off": THROW_RELEASE_POSE.lerp(idle_off, settle), "exact": false}
	return {"arm": hold_arm, "off": hold_off, "exact": false}

## @anchor P08
# Weapon visuals (P08). PlayerEquipment builds the mesh of the equipped weapon (WeaponVisuals) and
# hands it to set_weapon_visual(): it goes under the weapon arm at the hand, replaces (hides) the
# generated Club mesh, and its materials join the rig's flash and status-tint list (the previous
# weapon's leave it). The caller sets the node's scale (effective_weapon_scale / body_scale) and,
# for the tree, idle_arm_pose.

var weapon_visual: Node3D = null


## Puts `node` ("Weapon") in the weapon hand at `hand_offset` (weapon-arm space) instead of the
## current weapon mesh; null puts the generated Club back.
func set_weapon_visual(node: Node3D, hand_offset := Vector3(0.0, 0.0, -1.5)) -> void:
	if weapon_visual != null and is_instance_valid(weapon_visual):
		_forget_materials(weapon_visual)
		if weapon_visual.get_parent() != null:
			weapon_visual.get_parent().remove_child(weapon_visual)
		weapon_visual.queue_free()
	weapon_visual = node
	var club := weapon_arm.get_node_or_null("Club") as Node3D if weapon_arm != null else null
	if club != null:
		club.visible = node == null
	if node == null or weapon_arm == null:
		return
	node.position = hand_offset
	weapon_arm.add_child(node)
	_make_materials_unique(node)
	_tint_dirty = true


func _forget_materials(node: Node) -> void:
	RigPaint.forget(node, _materials, _base_colors, _material_copies)


# --- the mid distance (P30, FOLLOWUPS: Valley views at low under 250 draw calls) -------------------
# Hook lines: set_render_lod (_p30_apply_mid) and _process (_p30_promote). At the `low` preset the
# rig draws as one merged mesh of its rest pose between 0.45 x render_lod_m and render_lod_m
# (RigPaint's mid distance); while it acts (an action, staggered, dead, held) it is promoted to its
# full rig out to render_lod_m.

## The rig's mid-distance mesh (null when none: not at `low`, or no render_lod_m).
var mid_proxy: MeshInstance3D = null
var _p30_promoted := false


func _p30_apply_mid() -> void:
	if render_lod_m > 0.0 and RigPaint.mid_lod_wanted(self):
		var key := actor.scene_file_path if actor != null else ""
		mid_proxy = RigPaint.apply_mid_lod(body, render_lod_m, _materials[0] if not _materials.is_empty() else null, key)
		_p30_promoted = false
	elif mid_proxy != null:
		RigPaint.remove_mid_lod(body, render_lod_m)
		mid_proxy = null


func _p30_promote(s: Dictionary) -> void:
	if mid_proxy == null:
		return
	var acting := s.get("action") != null or bool(s.get("staggered", false)) or bool(s.get("dead", false)) \
		or (actor != null and actor.has_method("is_held") and bool(actor.call("is_held")))
	if acting != _p30_promoted:
		_p30_promoted = acting
		RigPaint.set_mid_active(body, not acting, render_lod_m)


# --- read accessors (P43, plan M10 §2.9) ------------------------------------------------------------
# The skinned body (SkinnedRig, a subclass) follows the brain: it reads what the brain computed this frame,
# after ActorRig._process. Read only; nothing here changes a pose. Hook lines: _process stores the state it
# read and the walk's arm swing.

var _last_state: Dictionary = {}
var _last_walking := false
var _last_swing_share := 0.0


## The rig state the brain read this frame (actor.get_rig_state(); {} before the first frame).
func rig_state() -> Dictionary:
	return _last_state


## The weapon arm's pose (yaw, pitch in degrees; AttackGeometry's exact arc during ACTIVE).
func arm_pose() -> Vector2:
	return _arm


## The off arm's pose (yaw, pitch in degrees).
func off_pose() -> Vector2:
	return _off


## The walk phase (radians; one footfall every pi), advanced only while the brain walks.
func walk_phase() -> float:
	return _walk_phase


## True while the brain walks this frame (speed over 0.3 m/s in LOCOMOTION or BLOCKING).
func is_walking() -> bool:
	return _last_walking


## The share of the walk's arm swing the brain added to both arms this frame: the arms swing by
## 16 degrees x sin(walk phase) x this share (the speed / 5 m/s, at most 1.2); 0 when it added none (an
## action, a block, standing).
func arm_swing_share() -> float:
	return _last_swing_share


## The torso's twist (radians about Body's Y).
func torso_twist() -> float:
	if torso == null:
		return 0.0
	return torso.rotation.y if _box_posed() else _twist_now


## P64b: whether the box rig's arm, leg and torso pivots are posed this frame (true here). BruteRig answers false
## while its creature shows: the brain's arm poses (arm_pose, off_pose) and the torso's twist (torso_twist) are kept
## as values and the hidden pivots are left alone; Body (the lean, the stagger, the fall) is always posed.
func _box_posed() -> bool:
	return true


var _twist_now := 0.0


## How far the death fall has gone (0 standing ... 1 down).
func fall_fraction() -> float:
	return _fall
