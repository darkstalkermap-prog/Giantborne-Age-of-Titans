class_name CameraRig
extends Node3D
## Third-person and first-person camera for the player (spec section 5).
##
## One player entity owns both modes; switching never touches gameplay state. Third person
## uses a collision-tested follow arm: a sphere is swept from the pivot to the shoulder point
## and on to the desired camera position; the arm retracts instantly at obstacles and
## restores smoothly. First person sits at 92% of the giant's height with the head and the torso
## hidden (render layers 3 and 2 are culled; P43). Shake and head bob are independently scalable in
## Settings.
##
## Growth (P05): apply_profile() switches to another stage's profile, keeping the zoom fraction
## between the stage's zoom limits and never snapping the arm (it restores at RESTORE_SPEED).
## The lock orbit distances scale with the profile's camera_orbit_scale. In third person the
## camera also hides render layer 3 (the head, hair, beard and eyes; P43) while the arm is retracted
## so far that the giant's own head would cover the screen centre (hides_head()).

enum Mode { THIRD_PERSON, FIRST_PERSON }

## C3b (decision C3b-2): third person looks down to -84 degrees (it stopped at -70: a colossus could not put a man at
## his toes under the cursor); past LOOK_DOWN_FROM_DEG the view leans out over his feet (look_down_offset).
const TP_PITCH_MIN := -84.0
const TP_PITCH_MAX := 40.0
const FP_PITCH_MIN := -85.0
const FP_PITCH_MAX := 85.0
const COLLISION_RADIUS := 0.35
const RESTORE_SPEED := 6.0          ## m/s the arm extends back after an obstruction clears
const LOCK_PITCH_MIN := -35.0       ## lock framing never looks steeply up at big targets
const LOCK_PITCH_MAX := 8.0
const LOCK_SMALL_PITCH_MIN := -48.0 ## small targets at the giant's feet may be viewed from above
const LOCK_ORBIT_DEG := 32.0        ## side orbit so a small, close target is not hidden by the giant
const FP_ASSIST_DEG_S := 20.0
const FP_ASSIST_CONE_DEG := 25.0
## P43 (plan M10 decision 8): the realistic giant's render layers - its torso and the core of its garments
## on layer 2, its head, hair, beard and eyes on layer 3 (with whatever must also hide when the camera is
## pressed close: the tree's canopy, the pine's needles); arms, legs and the weapon on layer 1. First
## person culls layers 2 and 3; third person pressed close (hides_head) culls layer 3 (PRESSED_CULLS_TORSO:
## layer 2 too, decided by the render in the growth course's low passage, docs/systems/P43.md).
const TORSO_LAYER := 2
const HEAD_LAYER := 3
const FP_HIDDEN_LAYER := HEAD_LAYER   ## the layer of head geometry (first person and pressed close hide it)
const PRESSED_CULLS_TORSO := false
const LOCK_ORBIT_FAR_M := 12.0       ## the lock orbit ramps in between these target distances,
const LOCK_ORBIT_NEAR_M := 3.0       ## times the profile's camera_orbit_scale
## Third person hides layer 2 while the arm is shorter than this times the capsule radius (a
## wall right behind the giant) ...
const HEAD_HIDE_ARM_RADII := 1.2
## ... or while the screen-centre ray passes closer than this times the capsule radius beside
## the pivot (the camera is pressed close behind the head, e.g. under a low ceiling).
const HEAD_CLEAR_RADII := 0.5
const CULL_ALL := 0xFFFFF
## Third person pressed close: no head (layer 3), and no torso when PRESSED_CULLS_TORSO.
const CULL_NO_HEAD := CULL_ALL & ~(1 << (HEAD_LAYER - 1)) & ~((1 << (TORSO_LAYER - 1)) if PRESSED_CULLS_TORSO else 0)
## First person: neither the head (layer 3) nor the torso (layer 2).
const CULL_FIRST_PERSON := CULL_ALL & ~(1 << (HEAD_LAYER - 1)) & ~(1 << (TORSO_LAYER - 1))

var mode: int = Mode.THIRD_PERSON
var yaw := 0.0                       ## radians, Godot convention (0 faces -Z)
var pitch := deg_to_rad(-18.0)
var player: Node3D = null
var profile: Dictionary = {}
var desired_distance := 6.5
var current_distance := 6.5
var lock_target: CombatEntity = null
var obstructed := false
## True while third person hides the head's render layer (see hides_head()); always false in first
## person, where it is hidden anyway.
var head_hidden := false
var _shake := 0.0
var _time := 0.0
var _bob_phase := 0.0
var _sphere := SphereShape3D.new()
# The sweep's query, made once (_sweep sets only where it starts and how far it moves).
var _sweep_query: PhysicsShapeQueryParameters3D = null
## BUG2: how far beside the pivot the camera stood last frame (m); while the arm grows back the camera keeps it (up to
## the shoulder offset) instead of sliding in behind the head along the long arm.
var _side_m := 0.0
## BUG2: the camera's sideways distance is at most this share of the arm (the rest is behind him).
const SIDE_MAX_SHARE := 0.95

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	top_level = true
	# H3: moved in _process, never interpolated itself; it follows the giant where he is drawn (_pp)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = -10  # update before the HUD projects markers with this camera
	_sphere.radius = COLLISION_RADIUS
	Settings.changed.connect(_on_settings_changed)


func setup(p_player: Node3D, p_profile: Dictionary) -> void:
	player = p_player
	profile = p_profile
	desired_distance = float(profile.get("camera_distance_m", 6.5))
	current_distance = desired_distance
	camera.fov = float(Settings.get_value("fov_deg"))
	camera.near = 0.05
	camera.far = level_far_plane_m()   # P24a: the level's camera_far_m (800 m unless its preset says)
	camera.current = true
	set_mode(int(Settings.session.get("camera_mode", Mode.THIRD_PERSON)), false)
	_update_transform(0.0)


func toggle_mode() -> void:
	set_mode(Mode.FIRST_PERSON if mode == Mode.THIRD_PERSON else Mode.THIRD_PERSON)


func set_mode(new_mode: int, announce := true) -> void:
	mode = new_mode
	Settings.session["camera_mode"] = mode
	head_hidden = false
	if mode == Mode.FIRST_PERSON:
		camera.cull_mask = CULL_FIRST_PERSON
		pitch = clampf(pitch, deg_to_rad(FP_PITCH_MIN), deg_to_rad(FP_PITCH_MAX))
	else:
		camera.cull_mask = CULL_ALL
		pitch = clampf(pitch, deg_to_rad(TP_PITCH_MIN), deg_to_rad(TP_PITCH_MAX))
		current_distance = 0.5  # grow out smoothly instead of popping through geometry
	if announce:
		Events.camera_mode_changed.emit(mode)


func zoom(step: int) -> void:
	var lo := float(profile.get("camera_zoom_min_m", desired_distance))
	var hi := float(profile.get("camera_zoom_max_m", desired_distance))
	desired_distance = clampf(desired_distance + 0.75 * step, lo, hi)


## Switches to another growth stage's profile (P05). The zoom keeps its fraction between the
## old and the new stage's zoom limits; current_distance is never snapped: the arm grows out
## (or is cut by the next sweep) on its own. Everything else is read from the profile live.
func apply_profile(new_profile: Dictionary) -> void:
	desired_distance = zoomed_distance(profile, new_profile, desired_distance)
	profile = new_profile


## The camera distance on `to` that keeps the zoom fraction `distance` has between the zoom
## limits of `from` (an empty or degenerate `from` uses `to`'s camera_distance_m).
static func zoomed_distance(from: Dictionary, to: Dictionary, distance: float) -> float:
	var to_default := float(to.get("camera_distance_m", distance))
	var lo := float(to.get("camera_zoom_min_m", to_default))
	var hi := float(to.get("camera_zoom_max_m", to_default))
	if from.is_empty():
		return clampf(to_default, minf(lo, hi), maxf(lo, hi))
	var from_lo := float(from.get("camera_zoom_min_m", distance))
	var from_hi := float(from.get("camera_zoom_max_m", distance))
	if from_hi - from_lo < 1e-6:
		return clampf(to_default, minf(lo, hi), maxf(lo, hi))
	var t := clampf((distance - from_lo) / (from_hi - from_lo), 0.0, 1.0)
	return lerpf(lo, hi, t)


## The side orbit (radians) of the third-person lock on a small target `dist` metres away: none
## beyond LOCK_ORBIT_FAR_M x orbit_scale, LOCK_ORBIT_DEG within LOCK_ORBIT_NEAR_M x orbit_scale
## (the profile's camera_orbit_scale, so a bigger giant starts orbiting farther out).
static func lock_orbit_rad(dist: float, orbit_scale: float) -> float:
	var s := maxf(orbit_scale, 0.01)
	return deg_to_rad(LOCK_ORBIT_DEG) * clampf(inverse_lerp(LOCK_ORBIT_FAR_M * s, LOCK_ORBIT_NEAR_M * s, dist), 0.0, 1.0)


## Third person: hide the head's render layer (3) while the arm is shorter than
## HEAD_HIDE_ARM_RADII x the capsule radius, or while the screen-centre ray passes closer than
## HEAD_CLEAR_RADII x the capsule radius beside the pivot. The camera always looks along the
## arm's backward axis, so its centre ray passes the pivot's height at a sideways distance of
## shoulder_offset x arm / full_arm; the pivot sits in the head, so below that distance the
## back of the head covers the crosshair.
static func hides_head(arm_m: float, full_arm_m: float, shoulder_offset_m: float,
		capsule_radius_m: float) -> bool:
	if arm_m < HEAD_HIDE_ARM_RADII * capsule_radius_m:
		return true
	if full_arm_m < 1e-6:
		return false
	return absf(shoulder_offset_m) * arm_m / full_arm_m < HEAD_CLEAR_RADII * capsule_radius_m


## BUG2: hides_head() with the camera's sideways distance from the pivot given (`side_m`, the screen-centre ray passes
## the pivot that far to the side): the arm shorter than HEAD_HIDE_ARM_RADII radii, or the ray closer than
## HEAD_CLEAR_RADII radii.
static func hides_head_side(arm_m: float, side_m: float, capsule_radius_m: float) -> bool:
	return arm_m < HEAD_HIDE_ARM_RADII * capsule_radius_m or absf(side_m) < HEAD_CLEAR_RADII * capsule_radius_m


## C3b: the look down - from LOOK_DOWN_FROM_DEG to TP_PITCH_MIN the pivot moves ahead by up to LOOK_DOWN_FORWARD_RADII
## capsule radii and the shoulder offset narrows to LOOK_DOWN_SHOULDER_KEEP of itself (the camera over his head, not
## over his arm); past LOOK_DOWN_HIDE_HEAD of the way the head's layer is hidden (the camera looks down past it).
const LOOK_DOWN_FROM_DEG := -66.0
const LOOK_DOWN_FORWARD_RADII := 0.7
const LOOK_DOWN_SHOULDER_KEEP := 0.35
const LOOK_DOWN_HIDE_HEAD := 0.6


## How far into the look down `pitch_rad` is: 0 above LOOK_DOWN_FROM_DEG, 1 at TP_PITCH_MIN (eased).
static func look_down_share(pitch_rad: float) -> float:
	var t := clampf((LOOK_DOWN_FROM_DEG - rad_to_deg(pitch_rad)) / (LOOK_DOWN_FROM_DEG - TP_PITCH_MIN), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## D3: the giant's visual scale while a growth swells (GrowthMoment): the pivot and the shoulder ride the body as it
## rises, not the new stage's height at once (1 otherwise).
var view_scale := 1.0


func add_shake(amount: float) -> void:
	_shake = clampf(_shake + amount, 0.0, 1.0)


## World-space aim direction (camera forward).
func aim_forward() -> Vector3:
	return -camera.global_transform.basis.z


func is_first_person() -> bool:
	return mode == Mode.FIRST_PERSON


func _on_settings_changed(key: String) -> void:
	if key == "fov_deg" and camera != null:
		camera.fov = float(Settings.get_value("fov_deg"))


## H3 (decision H3-2): where the giant is drawn this frame - between his last two ticks with smooth motion on
## (MotionSmoothing), his tick's place without it. The camera follows what is drawn, so he never shakes in the frame.
func _pp() -> Vector3:
	return MotionSmoothing.drawn_position(player)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_time += delta
	_apply_look(delta)
	_update_transform(delta)
	_apply_tower_fov()


func _apply_look(delta: float) -> void:
	var router: InputRouter = player.get("router")
	var mouse := router.take_look_delta() if router != null else Vector2.ZERO
	var stick := Vector2.ZERO
	if InputRouter.context == InputRouter.Context.GAMEPLAY:
		stick = Input.get_vector("look_left", "look_right", "look_up", "look_down")
	var locked := lock_target != null and is_instance_valid(lock_target) and lock_target.is_alive()
	if locked and mode == Mode.THIRD_PERSON:
		_frame_lock_target(delta)
		return
	var sens := deg_to_rad(float(Settings.get_value("mouse_sensitivity")))
	var stick_speed := deg_to_rad(float(Settings.get_value("stick_look_speed_deg_s")))
	var invert := -1.0 if Settings.get_value("invert_y") else 1.0
	yaw -= mouse.x * sens + stick.x * stick_speed * delta
	pitch -= (mouse.y * sens + stick.y * stick_speed * delta) * invert
	if mouse.length_squared() > 0.0 or stick.length_squared() > 0.01:
		_look_input_s = _time
	elif mode == Mode.THIRD_PERSON and tower_weight > 0.0 and _time - _look_input_s > TOWER_RECENTRE_AFTER_S:
		pitch = lerp_angle(pitch, tower_pitch(), (1.0 - exp(-TOWER_RECENTRE_RATE * delta)) * tower_weight)   # F2
		if tower_foe != null:   # G1: the yaw drifts round the pair, so the two stand side by side
			var to := MotionSmoothing.drawn_position(tower_foe) - _pp()
			var k := (1.0 - exp(-TOWER_FREE_ORBIT_RATE * delta)) * tower_weight
			var at := TargetingRules.yaw_of(Vector3(to.x, 0.0, to.z)) if Vector2(to.x, to.z).length() > 1.0 else yaw
			if absf(TargetingRules.yaw_delta(yaw, at)) <= deg_to_rad(70.0):
				var off := TargetingRules.yaw_delta(at, tower_free_yaw())
				var cap := deg_to_rad(TOWER_CONTROL_ORBIT_DEG)
				var control := clampf(off, -cap, cap)
				yaw = lerp_angle(yaw, at + control, k)
				var vcap := deg_to_rad(TOWER_VIEW_ORBIT_DEG)
				view_yaw_extra = lerp_angle(view_yaw_extra, clampf(off - control, -vcap, vcap) * tower_weight, k)
			else:
				view_yaw_extra = lerp_angle(view_yaw_extra, 0.0, k)
	elif mode == Mode.THIRD_PERSON and not locked:
		view_yaw_extra = lerp_angle(view_yaw_extra, 0.0, 1.0 - exp(-3.0 * delta))
	if mode == Mode.FIRST_PERSON:
		pitch = clampf(pitch, deg_to_rad(FP_PITCH_MIN), deg_to_rad(FP_PITCH_MAX))
		if locked and Settings.get_value("fp_aim_assist"):
			_fp_aim_assist(delta)
	else:
		pitch = clampf(pitch, deg_to_rad(TP_PITCH_MIN), deg_to_rad(TP_PITCH_MAX))
	yaw = wrapf(yaw, -PI, PI)


## Third-person lock: keep player and target framed, aiming at lock_focus_point() - the
## target's torso, or a knee of a target much taller than the giant (P11a), so the camera never
## looks steeply up at a large target's head. A target much smaller than the giant and close to
## it would hide behind the giant's own body, so the camera orbits to the shoulder side and may
## look further down.
func _frame_lock_target(delta: float) -> void:
	var anchor := lock_focus_point()
	var to_target := anchor - _pp()
	to_target.y = 0.0
	var dist := to_target.length()
	var small := lock_target.combatant.height_m < float(profile.get("height_m", 3.66)) * 0.7
	var orbit := lock_orbit_rad(dist, float(profile.get("camera_orbit_scale", 1.0))) if small else 0.0
	var extra := 0.0
	if tower_weight > 0.0:
		# F2: the two side by side (G1: more when he is near, and turned further where the world is in the road); G1:
		# the controls' yaw (the swing's, the stick's) takes at most TOWER_CONTROL_ORBIT_DEG of the turn, the view the
		# rest (view_yaw_extra), so a blow still turns to the lock's plate (PlayerAttack: within 40 degrees)
		var total := (tower_orbit(dist) + tower_turn) * tower_weight
		var cap := deg_to_rad(TOWER_CONTROL_ORBIT_DEG)
		var control := clampf(total, -cap, cap)
		orbit += control
		extra = clampf(total - control, -deg_to_rad(TOWER_VIEW_ORBIT_DEG), deg_to_rad(TOWER_VIEW_ORBIT_DEG))
	view_yaw_extra = lerp_angle(view_yaw_extra, extra, 1.0 - exp(-8.0 * delta))
	if dist > 0.1:
		var want_yaw := TargetingRules.yaw_of(to_target) + orbit
		yaw = lerp_angle(yaw, want_yaw, 1.0 - exp(-8.0 * delta))
	var pivot := _pp() + Vector3.UP * float(profile.get("camera_pivot_height_m", 3.3)) * view_scale
	var focus := pivot.lerp(anchor, 0.6)
	var flat := Vector2(focus.x - pivot.x, focus.z - pivot.z).length()
	var min_pitch := LOCK_SMALL_PITCH_MIN if small else LOCK_PITCH_MIN
	var want_pitch := clampf(atan2(focus.y - pivot.y, maxf(flat, 0.5)) - deg_to_rad(10.0),
		deg_to_rad(min_pitch), deg_to_rad(LOCK_PITCH_MAX))
	if tower_weight > 0.0:
		want_pitch = lerp_angle(want_pitch, tower_pitch(), tower_weight * (1.0 - tower_fallback))   # F2: looks up at him
	pitch = lerp_angle(pitch, want_pitch, 1.0 - exp(-6.0 * delta))


## The point the lock frames on lock_target (P11a): CombatEntity.lock_anchor_position for this
## profile's height - a knee anchor of a target at least 1.3 x the giant's height (the Ogre King
## at stages 1 and 2), otherwise its torso. Vector3.INF without a lock target.
func lock_focus_point() -> Vector3:
	if p30_lock_group != null and not p30_lock_group.dissolved:
		return p30_lock_group.anchor()   # P30: a locked formation is framed at its anchor
	if lock_target == null or not is_instance_valid(lock_target) or lock_target.combatant == null:
		return Vector3.INF
	return lock_target.lock_anchor_position(float(profile.get("height_m", 3.66))) \
		+ MotionSmoothing.drawn_offset(lock_target.actor)   # H3: where the target is drawn


## Optional gentle first-person drift toward a locked target (never forced rotation).
func _fp_aim_assist(delta: float) -> void:
	var to_target := lock_focus_point() - camera.global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.01:
		return
	var want := TargetingRules.yaw_of(to_target)
	var diff := TargetingRules.yaw_delta(yaw, want)
	if absf(rad_to_deg(diff)) <= FP_ASSIST_CONE_DEG:
		yaw += clampf(diff, -deg_to_rad(FP_ASSIST_DEG_S) * delta, deg_to_rad(FP_ASSIST_DEG_S) * delta)


func _update_transform(delta: float) -> void:
	if mode == Mode.FIRST_PERSON or tower_weight <= 0.0:
		view_yaw_extra = move_toward(view_yaw_extra, 0.0, 1.5 * maxf(delta, 0.0)) if delta > 0.0 else 0.0
	var basis := Basis.from_euler(Vector3(pitch, yaw + (view_yaw_extra if mode == Mode.THIRD_PERSON else 0.0), 0.0))
	var height := float(profile.get("height_m", 3.66))
	if mode == Mode.FIRST_PERSON:
		var eye := _pp() + Vector3.UP * height * float(profile.get("eye_height_ratio", 0.92))
		var flat_fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
		eye += flat_fwd * 0.18
		var speed := Vector2(player.velocity.x, player.velocity.z).length() if "velocity" in player else 0.0
		var bob_amount := float(Settings.get_value("head_bob"))
		if speed > 0.5 and bob_amount > 0.0:
			_bob_phase += delta * (1.4 + speed * 0.12) * TAU
			eye.y += sin(_bob_phase) * 0.06 * bob_amount * clampf(speed / 5.0, 0.0, 1.5)
		global_transform = Transform3D(basis, eye)
		obstructed = false
	else:
		# One rigid arm from the pivot to the over-the-shoulder camera point, swept as a sphere.
		# (A separate lateral leg could end touching a door jamb and collapse the back leg to 0.)
		# current_distance is the arm length: it retracts instantly and restores smoothly, and it
		# never exceeds the swept safe length, so the camera cannot enter geometry.
		var pivot := _pp() + Vector3.UP * (float(profile.get("camera_pivot_height_m", 3.3)) * view_scale
			+ air_lag(delta))
		var vy := yaw + view_yaw_extra
		var right := Vector3(cos(vy), 0.0, -sin(vy))
		var shoulder := float(profile.get("camera_shoulder_offset_m", 0.85)) * view_scale
		var steep := look_down_share(pitch)
		if steep > 0.0:
			# C3b: looking down past LOOK_DOWN_FROM_DEG the camera comes in over his head - the shoulder offset narrows,
			# the pivot a little ahead - so the screen's centre falls past his chest onto the ground before his toes
			var cap := float(profile.get("capsule_radius_m", 0.85))
			pivot += Vector3(-sin(yaw), 0.0, -cos(yaw)) * (LOOK_DOWN_FORWARD_RADII * cap * steep)
			shoulder *= 1.0 - (1.0 - LOOK_DOWN_SHOULDER_KEEP) * steep
		var desired := pivot + right * shoulder + basis.z * desired_distance
		var space := player.get_world_3d().direct_space_state
		_tower_step(delta)
		if tower_weight > 0.0:
			var towering := tower_point()   # F2: low behind him and far back, so the titan towers over him
			if towering.is_finite():
				desired = desired.lerp(towering, tower_weight * (1.0 - _tower_fallback(space, pivot, desired, towering, delta)))
		var arm := desired - pivot
		var arm_length := arm.length()
		var safe_length := arm_length * _sweep(space, pivot, desired)
		obstructed = safe_length < arm_length - 0.01
		if safe_length < current_distance or delta <= 0.0:
			current_distance = safe_length
		else:
			var back_speed := restore_speed()
			if tower_weight > 0.0:
				back_speed = maxf(back_speed, arm_length * TOWER_RESTORE_SHARE)   # G1: the long arm restores as fast
			current_distance = move_toward(current_distance, safe_length, back_speed * delta)   # P26
		var at := pivot + arm / maxf(arm_length, 0.001) * current_distance
		var side := absf(shoulder) * current_distance / maxf(arm_length, 0.001)
		if tower_weight <= 0.0 and current_distance < safe_length - 0.01 and absf(shoulder) > 0.0:
			# BUG2: the arm growing back (a zoom out, a growth, a wall left behind) keeps the camera out over the
			# shoulder - it does not slide in along the long arm to stand right behind his head, which hid the head
			var want := minf(absf(shoulder), current_distance * SIDE_MAX_SHARE)
			var keep := minf(maxf(side, move_toward(_side_m, want, restore_speed() * delta)), want)
			var back := sqrt(maxf(current_distance * current_distance - keep * keep, 0.0))
			var held := pivot + right * signf(shoulder) * keep + basis.z * back
			if keep > side and _sweep(space, pivot, held) >= 0.999:
				at = held
				side = keep
		_side_m = side
		global_transform = Transform3D(basis, at)
		var hide := hides_head_side(current_distance, side, float(profile.get("capsule_radius_m", 0.85)) * view_scale) \
			or steep >= LOOK_DOWN_HIDE_HEAD
		if hide != head_hidden:
			head_hidden = hide
			camera.cull_mask = CULL_NO_HEAD if hide else CULL_ALL
	_apply_shake(delta)
	_update_scenery_fade()


## Fraction (0..1) of the segment a camera-sized sphere can travel without touching the world.
func _sweep(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> float:
	if from.distance_squared_to(to) < 1e-6:
		return 1.0
	if _sweep_query == null:
		_sweep_query = PhysicsShapeQueryParameters3D.new()
		_sweep_query.shape = _sphere
		_sweep_query.collision_mask = HitQueryAdapter.OCCLUDER_MASK
		_sweep_query.collide_with_areas = false
	var q := _sweep_query
	q.transform = Transform3D(Basis(), from)
	q.motion = to - from
	var result := space.cast_motion(q)
	if result.is_empty():
		return 1.0
	return clampf(result[0], 0.0, 1.0)


## H2 (decision H2-1): in the air the third-person camera follows his height a little behind (AIR_FOLLOW_RATE at stage 1,
## x k^-0.375 - the same share of his height at every stage), so a leap reads as him rising in the frame rather than the world dropping; on the ground the lag
## a jump or a fall left closes at LAND_CATCH_RATE (a short settle after the landing, never a lag on a slope or a
## step: on the ground no new lag builds). A move of more than AIR_SNAP_HEIGHTS of his height is a teleport.
const AIR_FOLLOW_RATE := 9.0
const LAND_CATCH_RATE := 9.0
const AIR_SNAP_HEIGHTS := 1.5
## The camera's height behind his (metres; 0 on the ground at rest).
var air_offset := 0.0
var _air_last_y := INF


## The pivot's height offset this frame (negative: below where his height would put it, as he rises).
func air_lag(delta: float) -> float:
	if player == null or delta <= 0.0:
		return air_offset
	var y := _pp().y
	var h := float(profile.get("height_m", 3.66))
	if not is_finite(_air_last_y) or absf(y - _air_last_y) > h * AIR_SNAP_HEIGHTS:
		_air_last_y = y
		air_offset = 0.0
		return 0.0
	var moved := y - _air_last_y
	_air_last_y = y
	var on_floor: bool = player.is_on_floor() if player is CharacterBody3D else true
	if on_floor:
		air_offset *= exp(-LAND_CATCH_RATE * delta)
	else:
		# he moved `moved`; the camera keeps up by its share of the gap
		air_offset -= moved
		air_offset *= exp(-AIR_FOLLOW_RATE * pow(maxf(h / CombatRules.REFERENCE_HEIGHT_M, 1.0), -0.375) * delta)
	air_offset = clampf(air_offset, -h, h)
	return air_offset


func _apply_shake(delta: float) -> void:
	var amount := _shake * _shake * float(Settings.get_value("camera_shake"))
	var kick := _kick * float(Settings.get_value("camera_shake"))
	if amount > 0.0001 or kick > 0.0001:
		var n := Vector3(sin(_time * 47.0), sin(_time * 39.0 + 1.3), sin(_time * 53.0 + 2.1))
		var rot := n * 0.035 * amount
		rot.x -= deg_to_rad(KICK_DEG) * kick   # C3b: the blow's kick dips the view, then it comes back
		camera.transform = Transform3D(Basis.from_euler(rot), Vector3.UP * (-KICK_DROP * kick * float(profile.get("height_m", 3.66)) * 0.01))
	else:
		camera.transform = Transform3D.IDENTITY
	_shake = maxf(0.0, _shake - delta * 1.8)
	_kick *= exp(-KICK_DECAY * delta)
	if _kick < 1e-3:
		_kick = 0.0


## C3b (decision C3b-4): a blow's camera kick - the view dips KICK_DEG and drops KICK_DROP % of the giant's height
## at its full strength (add_kick: PlayerAttack's hit-stop scales it by his size), easing back at KICK_DECAY / s.
## Presentation only: the aim (yaw, pitch) is untouched. The camera-shake comfort setting scales it (0 turns it off).
const KICK_DEG := 1.6
const KICK_DROP := 0.6
const KICK_DECAY := 9.0
var _kick := 0.0


func add_kick(amount: float) -> void:
	_kick = clampf(maxf(_kick, amount), 0.0, 1.0)


# --------------------------------------------------------------------------- package anchors (M6-M9)
# Written by P20 (plan M6-M9 §1.5): a package adds its code directly below its own anchor.

## @anchor P24a
# The far plane follows the level (P24a, plan M6-M9 §2.7, decision 12): 2,400 m in the world, so its
# fog and skyline reach the edge; DEFAULT_FAR_M (800 m) where the level's preset names none.

const DEFAULT_FAR_M := 800.0


## The far plane of the level the giant stands in: the camera_far_m() of its nearest LevelRoot
## ancestor (the render preset in effect), else DEFAULT_FAR_M.
func level_far_plane_m() -> float:
	var n: Node = player.get_parent() if player != null else get_parent()
	while n != null:
		if n.has_method("camera_far_m"):
			return float(n.call("camera_far_m"))
		n = n.get_parent()
	return DEFAULT_FAR_M


## Sets the camera's far plane (LevelRoot.apply_graphics, also on a graphics setting change).
func set_far_plane(far_m: float) -> void:
	if camera != null:
		camera.far = maxf(far_m, camera.near + 1.0)

## @anchor P26
# Stages 4-6 (P26, plan M6-M9 §2.9): the third-person arm reaches 32 m (stage 6's zoom limit). The
# existing sphere sweep keeps every length out of the world, the streamed terrain included (its
# height-map bodies are on the world layer: a camera pitched up behind a stage-6 giant stops at the
# ground instead of going under it). An arm that long restores faster: restore_speed() scales
# RESTORE_SPEED with the wanted arm beyond RESTORE_REFERENCE_ARM_M (stage 3's zoom limit), so stages
# 1-3 are unchanged and a 23.5 m stage-6 arm comes back in about two seconds instead of four.

const RESTORE_REFERENCE_ARM_M := 16.0
## The longest arm a profile's zoom may ask for. C1: the colossi's (stage 8's zoom limit 50 m); D3: stage 9's
## 60 m; E4: the track's last stage, 140 ft (stage 10's zoom limit 70 m).
const MAX_ARM_M := 70.0


## The speed (m/s) the arm extends back at after an obstruction clears or the mode changes.
func restore_speed() -> float:
	return RESTORE_SPEED * maxf(1.0, desired_distance / RESTORE_REFERENCE_ARM_M)

## @anchor P30
# A formation locked as a group (P30, plan M6-M9 §2.10, decision 19): PlayerTargeting keeps
# lock_target on the formation's focus member (a CombatEntity, as everything else expects) and
# sets p30_lock_group; lock_focus_point() (the hook at its start) frames the formation's anchor -
# the front rank's centre at chest height - so the camera holds on the group, not on whichever
# member is nearest at the moment.

## The formation locked as a group (null for a single target or no lock).
var p30_lock_group: Formation = null


func p30_set_lock_group(f: Formation) -> void:
	p30_lock_group = f

## @anchor M8 screenshot pass (V1)
# Trees fade out of the giant's way (SceneryFade; assets/shaders/scenery_fade.gdshader). The camera the
# player sees through sets the fade's three global shader parameters every frame, after it moved:
# itself with its near radius (third person SceneryFade.NEAR_ARM x the arm, first person
# SceneryFade.FP_NEAR_RADII x the giant's height), the giant's middle with his cone's radius (third
# person only: in first person the camera is in his head) and the lock point of the locked target or
# formation with its radius. A rig that leaves the tree, or a frame of a camera that is not current,
# clears them: nothing fades without the player's camera.

## True while this rig's camera writes the fade's parameters (it was current at its last update).
var scenery_fade_owner := false


func _exit_tree() -> void:
	if scenery_fade_owner:
		scenery_fade_owner = false
		SceneryFade.clear()


## What the fade keeps clear for this rig now: {"camera", "focus", "target"} (Vector4s as the shader's
## parameters: xyz a position, w a radius, 0 = none).
func scenery_fade_view() -> Dictionary:
	var h := float(profile.get("height_m", 3.66))
	var eye := camera.global_position
	var near := SceneryFade.FP_NEAR_RADII * h
	var foc := Vector4.ZERO
	if mode == Mode.THIRD_PERSON:
		near = maxf(SceneryFade.NEAR_MIN_M, SceneryFade.NEAR_ARM * current_distance)
		var mid := _pp() + Vector3.UP * h * SceneryFade.FOCUS_HEIGHT
		foc = Vector4(mid.x, mid.y, mid.z, SceneryFade.FOCUS_RADII * h)
	var tgt := Vector4.ZERO
	var locked := lock_target != null and is_instance_valid(lock_target) and lock_target.is_alive()
	var anchor := lock_focus_point() if locked else Vector3.INF
	if anchor.is_finite():
		var r := SceneryFade.TARGET_MIN_M
		if lock_target.combatant != null:
			r = maxf(r, SceneryFade.TARGET_RADII * lock_target.combatant.height_m)
		if p30_lock_group != null and not p30_lock_group.dissolved:
			r = maxf(r, 0.5 * p30_lock_group.files * p30_lock_group.file_spacing_m)
		tgt = Vector4(anchor.x, anchor.y, anchor.z, r)
	return {"camera": Vector4(eye.x, eye.y, eye.z, near), "focus": foc, "target": tgt}


func _update_scenery_fade() -> void:
	if camera == null or player == null or not is_instance_valid(player) or not camera.current:
		if scenery_fade_owner:
			scenery_fade_owner = false
			SceneryFade.clear()
		return
	scenery_fade_owner = true
	var v := scenery_fade_view()
	SceneryFade.set_view(v.camera, v.focus, v.target)

## @anchor F2
# The towering framing (F2, decision F2-1; G1, decision G1-2). Behind a giant's shoulder the nearer body is the bigger on
# the screen: a titan beyond a giant drew no bigger than it from the usual high arm. While a titan whose record asks for
# it (`camera_framing`) is awake within its range_m and at least TOWER_RATIO x the giant's height, the third-person camera
# eases (TOWER_BLEND_RATE) to a framing of its own: far back from the giant (arm_share of its height, plus
# arm_per_distance of the distance between them: the farther he stands, the farther back the camera, so he keeps his
# true size against the nearer giant; at most arm_max_share), shoulder_share to the side, and low - at the height that
# puts the titan's head head_margin_share of the giant's height above its own on the screen (between height_min_share
# and height_max_share of the giant's height; the horizon then lies across the giant's chest and the titan's belly,
# which is how size reads) - and the lens narrows by fov_scale. Locked on him, the yaw turns orbit_deg round the pair
# and the pitch looks up at a point between the giant's chest and the titan's focus_share of his height; free, the
# pitch drifts there after TOWER_RECENTRE_AFTER_S without look input, and (G1) the camera stands free_side_share to
# the side and its yaw drifts free_orbit_deg round the pair, so the two never stand one in front of the other.
# G1: the world in its road. Of a few framings - turned round the pair (locked only: the turn is the lock's), the arm
# shortened, the other side (free) - the first whose arm the camera's sphere travels clear and from which the giant's
# body and the titan's breast are in sight is taken and eased to (_tower_choose): at the Horns' foot, with the cliff
# behind him and rock walls about, it turns or comes in rather than climbing to the usual arm or pressing against the
# giant's back. Only when none is clear does it give way toward the usual arm (tower_fallback). The Settings option
# `boss_framing` (default on) turns it off. Nothing else changes: no record without `camera_framing` (no other titan),
# first person, or a dormant titan.

const TOWER_RATIO := 1.25
const TOWER_BLEND_RATE := 1.6
const TOWER_RECENTRE_AFTER_S := 1.5
const TOWER_RECENTRE_RATE := 1.2
const TOWER_PITCH_MAX_DEG := 28.0
## G2: the yaw the player sees along (the screen's forward): `yaw` and, in third person, the view's own turn.
func view_yaw() -> float:
	return wrapf(yaw + (view_yaw_extra if mode == Mode.THIRD_PERSON else 0.0), -PI, PI)


## G1: of the framing's turn round the pair, the most the controls' yaw takes (the rest is the view's: view_yaw_extra).
const TOWER_CONTROL_ORBIT_DEG := 12.0
## G1: and the most the view turns past it.
const TOWER_VIEW_ORBIT_DEG := 40.0
## G1: the view's yaw beyond the controls' (radians; third person only): the towering framing's turn past
## TOWER_CONTROL_ORBIT_DEG. The stick and the swing keep `yaw`; the camera looks along yaw + this.
var view_yaw_extra := 0.0
## G1: the towering arm extends back after an obstruction at this share of its length a second.
const TOWER_RESTORE_SHARE := 0.6
## G1: the free camera's yaw drifts round the pair at this rate (after TOWER_RECENTRE_AFTER_S without look input).
const TOWER_FREE_ORBIT_RATE := 0.8

## 0..1: how far the camera has eased into the towering framing.
var tower_weight := 0.0
## The titan framed (null when none).
var tower_foe: TitanEnemy = null
var _look_input_s := -100.0


## The awake titan this rig frames as towering, or null: the lock's target first, else the nearest in range.
func find_tower_foe() -> TitanEnemy:
	if mode != Mode.THIRD_PERSON or player == null or not player.is_inside_tree():
		return null
	if not bool(Settings.get_value("boss_framing")):   # G1: the player's choice
		return null
	var h := float(profile.get("height_m", 3.66))
	if lock_target != null and is_instance_valid(lock_target) and lock_target.actor is TitanEnemy:
		var lt := lock_target.actor as TitanEnemy
		if _towers(lt, h):
			return lt
	if not player.get_tree().has_group(OgreBoss.GROUP):
		return null   # (no titan in the level: no group array a frame)
	var best: TitanEnemy = null
	var best_d := INF
	for n in player.get_tree().get_nodes_in_group(OgreBoss.GROUP):
		var t := n as TitanEnemy
		if t == null or not _towers(t, h):
			continue
		var d := t.global_position.distance_to(_pp())
		if d < best_d:
			best = t
			best_d = d
	return best


func _towers(t: TitanEnemy, h: float) -> bool:
	if t == null or not is_instance_valid(t) or t.dormant or t.entity == null or not t.entity.is_alive():
		return false
	var cf: Variant = t.record.get("camera_framing")
	if typeof(cf) != TYPE_DICTIONARY:
		return false
	if t.entity.combatant.height_m < TOWER_RATIO * h:
		return false
	var flat := Vector2(t.global_position.x - _pp().x, t.global_position.z - _pp().z)
	return flat.length() <= float((cf as Dictionary).get("range_m", 200.0))


func _tower_step(delta: float) -> void:
	var foe := find_tower_foe()
	if foe != null:
		tower_foe = foe
	var want := 1.0 if foe != null else 0.0
	tower_weight = move_toward(tower_weight, want, TOWER_BLEND_RATE * maxf(delta, 0.0)) if delta > 0.0 else want
	if tower_weight <= 0.0:
		tower_foe = null


func _framing() -> Dictionary:
	if tower_foe == null or not is_instance_valid(tower_foe):
		return {}
	var cf: Variant = tower_foe.record.get("camera_framing")
	return cf as Dictionary if typeof(cf) == TYPE_DICTIONARY else {}


## The titan's height as it stands now (down on a knee: down_share of it).
func _tower_height() -> float:
	var cf := _framing()
	var tall := tower_foe.entity.combatant.height_m
	return tall * float(cf.get("down_share", 0.72)) if tower_foe.is_down() else tall


func _tower_locked() -> bool:
	return lock_target != null and is_instance_valid(lock_target) and lock_target.is_alive() \
		and tower_foe != null and lock_target.actor == tower_foe


## The towering framing's camera point (before the sweep), INF without a titan: the eased choice's (_tower_choose).
func tower_point() -> Vector3:
	if _framing().is_empty():
		return Vector3.INF
	return tower_candidate(tower_arm_k, tower_side)


## G1: the framing's point with the arm `arm_k` of its full length and the side `side` (+1 the giant's right, -1 its
## left), at the camera's yaw now.
func tower_candidate(arm_k: float, side: float, yaw_offset := 0.0) -> Vector3:
	var cf := _framing()
	if cf.is_empty():
		return Vector3.INF
	var h := float(profile.get("height_m", 3.66)) * view_scale
	var p := _pp()
	var flat := Vector2(MotionSmoothing.drawn_position(tower_foe).x - p.x, MotionSmoothing.drawn_position(tower_foe).z - p.z).length()
	var zoom := desired_distance / maxf(float(profile.get("camera_distance_m", desired_distance)), 0.01)
	var a := tower_full_arm(flat, h) * zoom * arm_k
	var tall := _tower_height()
	var d := maxf(flat, 0.25 * h)
	var hc := clampf(h - (tall - h) * a / d + float(cf.get("head_margin_share", 0.2)) * h,
		float(cf.get("height_min_share", 0.42)) * h, float(cf.get("height_max_share", 0.95)) * h)
	var y := yaw + view_yaw_extra + yaw_offset
	var back := Vector3(sin(y), 0.0, cos(y))
	var right := Vector3(cos(y), 0.0, -sin(y))
	var share := float(cf.get("shoulder_share", 0.4))
	if not _tower_locked():
		share = float(cf.get("free_side_share", share))
	return p + back * a + right * share * h * side + Vector3.UP * hc


## G1: the full arm (before the zoom) for a titan `flat` m away from a giant `h` m tall.
func tower_full_arm(flat: float, h: float) -> float:
	var cf := _framing()
	var a := float(cf.get("arm_share", 2.2)) * h + float(cf.get("arm_per_distance", 0.0)) * flat
	return minf(a, float(cf.get("arm_max_share", 99.0)) * h)


## The pitch (radians) the towering framing looks at: from the camera to a point between the giant's chest and the
## titan's focus_share of his height.
func tower_pitch() -> float:
	var cf := _framing()
	if cf.is_empty():
		return pitch
	var h := float(profile.get("height_m", 3.66))
	var p := _pp() + Vector3.UP * 0.5 * h
	var t := MotionSmoothing.drawn_position(tower_foe) + Vector3.UP * float(cf.get("focus_share", 0.55)) * _tower_height()
	var focus := p.lerp(t, float(cf.get("focus_mix", 0.5)))
	var eye := camera.global_position
	var flat := Vector2(focus.x - eye.x, focus.z - eye.z).length()
	return clampf(atan2(focus.y - eye.y, maxf(flat, 1.0)), deg_to_rad(LOCK_PITCH_MIN), deg_to_rad(TOWER_PITCH_MAX_DEG))


## G1: the yaw (radians) the free camera drifts to: turned free_orbit_deg round the pair from the giant's look at him,
## on the side the camera already stands (none when he stands behind the camera's view: the player looked away).
func tower_free_yaw() -> float:
	var cf := _framing()
	var to := MotionSmoothing.drawn_position(tower_foe) - _pp()
	to.y = 0.0
	if cf.is_empty() or to.length() < 1.0:
		return yaw
	var at := TargetingRules.yaw_of(to)
	if absf(TargetingRules.yaw_delta(yaw, at)) > deg_to_rad(70.0):
		return yaw
	var sd := 1.0 if float(_tower_want.get("side", tower_side)) >= 0.0 else -1.0   # (the side it keeps, not the easing)
	return at + (deg_to_rad(float(cf.get("free_orbit_deg", 0.0))) + tower_orbit(to.length()) - tower_orbit(INF)) * sd


## The locked turn round the pair (radians) with the titan `flat` m from the giant: orbit_deg, and up to orbit_near_deg
## more as he comes nearer than near_share of the giant's height (the nearer he stands, the more of the frame he fills).
func tower_orbit(flat: float) -> float:
	var cf := _framing()
	var h := float(profile.get("height_m", 3.66))
	var near := clampf(1.0 - flat / maxf(float(cf.get("near_share", 1.6)) * h, 1.0), 0.0, 1.0)
	return deg_to_rad(float(cf.get("orbit_deg", 0.0)) + float(cf.get("orbit_near_deg", 0.0)) * near)


## G1: how the framing meets the world in its road (_tower_choose): the arm's share of its full length, the side it
## stands on, the turn round the pair added to the lock's yaw (locked only), each eased; and the choice's index.
const TOWER_ARMS := [1.0, 0.8, 0.62, 0.48, 0.36]
const TOWER_TURNS_DEG := [0.0, 16.0, -16.0, 32.0, -32.0]
const TOWER_CHOOSE_EVERY_S := 0.3
const TOWER_EASE_RATE := 1.4
var tower_arm_k := 1.0
var tower_side := 1.0
var tower_turn := 0.0
var tower_choice := -1
var _tower_want := {"arm": 1.0, "side": 1.0, "turn": 0.0}
var _tower_choose_s := -100.0

## F2: how far (0..1) the towering framing gives way to the usual arm because none of its framings is clear (G1: the
## last resort). It climbs toward the usual camera fast and comes back down slowly.
const TOWER_FALLBACK_STEPS := [0.0, 0.3, 0.6, 1.0]
const TOWER_FALLBACK_UP := 3.0
const TOWER_FALLBACK_DOWN := 0.7
## The height (share of the giant's) the towering camera must see the giant's body at; and the titan's (of his).
const TOWER_SIGHT_SHARE := 0.3
const TOWER_SIGHT_TITAN_SHARE := 0.62
## G1: and his hips', and the giant's shins' (a rise of the ground before the camera must not hide their legs).
const TOWER_SIGHT_FEET_SHARE := 0.12
const TOWER_SIGHT_HIPS_SHARE := 0.3
var tower_fallback := 0.0
## G2: the sweeps the framing's search may make in a frame (a search that needs more goes on in the next frames), the
## shares of the eased way between two framings checked before easing, and the giant's height (share) it must see.
const TOWER_SWEEPS_PER_FRAME := 40
const TOWER_WAY_STEPS := [0.25, 0.5, 0.75]
const TOWER_WAY_SIGHT_SHARE := 0.55
## G2: this frame's sweeps, the cuts made (tests, the captures) and the search's cost so far: frames, sweeps, usec,
## the most sweeps and usec in one frame (tests, docs/PERFORMANCE.md).
var tower_sweeps_frame := 0
var tower_cuts := 0
var tower_cost := {"frames": 0, "sweeps": 0, "usec": 0, "sweeps_max": 0, "usec_max": 0}
var _tower_search := -1
var _tower_search_cur_ok := true
var _tower_want_fall := 0.0
## G2: after a cut the framing is held (while it is clear) and no other cut comes for this long.
const TOWER_CUT_HOLD_S := 1.5
var _tower_cut_s := -100.0


## G1: whether the framing at `at` is clear: the arm's sphere travels from the pivot to it, and the giant's body and the
## titan's breast are in sight from it.
func _tower_clear(space: PhysicsDirectSpaceState3D, pivot: Vector3, at: Vector3) -> bool:
	if not at.is_finite():
		return false
	var h := float(profile.get("height_m", 3.66))
	var body := _pp() + Vector3.UP * TOWER_SIGHT_SHARE * h
	# his breast's near side (he stands against cliffs: his middle may be in the rock behind him)
	var him := MotionSmoothing.drawn_position(tower_foe) + Vector3.UP * TOWER_SIGHT_TITAN_SHARE * _tower_height()
	var toward := Vector3(at.x - him.x, 0.0, at.z - him.z)
	if toward.length() > 1.0:
		him += toward.normalized() * float(tower_foe.record.get("capsule_radius_m", 3.0))
	var hips := him + Vector3.DOWN * (TOWER_SIGHT_TITAN_SHARE - TOWER_SIGHT_HIPS_SHARE) * _tower_height()
	var feet := _pp() + Vector3.UP * TOWER_SIGHT_FEET_SHARE * h
	return _tsweep(space, pivot, at) >= 0.97 and _tsweep(space, at, body) >= 0.97 and _tsweep(space, at, him) >= 0.9 \
		and _tsweep(space, at, hips) >= 0.9 and _tsweep(space, at, feet) >= 0.95


## G2: whether a point on the way (`at`) keeps the giant in view: the arm's sphere reaches it and the giant's body and
## chest are in sight from it (two sweeps; the titan's own sight lines are the framings' to keep, not the way's).
func _tower_way_clear(space: PhysicsDirectSpaceState3D, pivot: Vector3, at: Vector3) -> bool:
	if not at.is_finite():
		return false
	var h := float(profile.get("height_m", 3.66))
	var chest := _pp() + Vector3.UP * TOWER_WAY_SIGHT_SHARE * h
	return _tsweep(space, pivot, at) >= 0.97 and _tsweep(space, at, chest) >= 0.97


## G2: a sweep the framing's search makes, counted against the frame's budget (tower_sweeps_frame).
func _tsweep(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> float:
	tower_sweeps_frame += 1
	return _sweep(space, from, to)


## G2: the point `share` (0..1) of the way from the framing the camera is eased to now toward framing `f`
## ([arm, side, turn (degrees)]): its arm, side and turn eased together.
func tower_way_point(f: Array, share: float) -> Vector3:
	var turn := lerpf(0.0, deg_to_rad(float(f[2])) - tower_turn, share)
	return tower_candidate(lerpf(tower_arm_k, float(f[0]), share), lerpf(tower_side, float(f[1]), share), turn)


## G2: whether the eased way to framing `f` keeps the giant in view at each of TOWER_WAY_STEPS.
func _tower_way_ok(space: PhysicsDirectSpaceState3D, pivot: Vector3, f: Array) -> bool:
	for share: float in TOWER_WAY_STEPS:
		if not _tower_way_clear(space, pivot, tower_way_point(f, share)):
			return false
	return true


## G1: the framings in the order tried, the least changed first: [arm share, side, turn (degrees), its cost]. Locked,
## the arm shortened or turned round the pair; free, shortened or on the giant's other side.
func tower_framings() -> Array:
	var out := []
	if _tower_locked():
		# (and the pair seen from its other side: turned back past the line between them, the shoulder mirrored - where
		# the rock stands on the lock's own side of the pair)
		var to := MotionSmoothing.drawn_position(tower_foe) - _pp()
		var base := rad_to_deg(tower_orbit(Vector2(to.x, to.z).length()))
		for k: float in TOWER_ARMS:
			for t: float in TOWER_TURNS_DEG:
				out.append([k, 1.0, t, (1.0 - k) * 2.0 + absf(t) / 32.0])
				out.append([k, -1.0, -2.0 * base + t, (1.0 - k) * 2.0 + absf(t) / 32.0 + 1.0])
	else:
		var now := 1.0 if tower_side >= 0.0 else -1.0   # (the side it stands on, or is easing to)
		if not _tower_want.is_empty():
			now = 1.0 if float(_tower_want.side) >= 0.0 else -1.0
		for k: float in TOWER_ARMS:
			for sd: float in [now, -now]:
				out.append([k, sd, 0.0, (1.0 - k) * 2.0 + (0.0 if sd == now else 1.2)])   # (a side kept while it can be)
	out.sort_custom(func(x: Array, y: Array) -> bool: return float(x[3]) < float(y[3]))
	return out


## G1: picks the first clear framing (every TOWER_CHOOSE_EVERY_S, or at once when the one it eases to is blocked) and
## eases to it; returns the fallback toward the usual arm (1 when none is clear).
## G2 (decision G2-4): the way there is checked too - eased, the camera passes the points between (TOWER_WAY_STEPS); when
## one of them would lose the giant behind the ground (a crest between two framings), the camera cuts to the new framing
## instead of easing through it, and while it eases, a point of the way that loses the giant cuts it there at once. The
## search is bounded: at most TOWER_SWEEPS_PER_FRAME sweeps a frame - a search that needs more goes on in the next frames
## (the framing it eases to is kept meanwhile).
func _tower_choose(space: PhysicsDirectSpaceState3D, pivot: Vector3, usual: Vector3, delta: float) -> float:
	var started := Time.get_ticks_usec()
	tower_sweeps_frame = 0
	var list := tower_framings()
	var bounded := delta > 0.0
	var cur_ok := tower_choice >= 0 and tower_choice < list.size() and _tower_clear(space, pivot,
		_framing_point(list[tower_choice]))
	var held := bounded and _time - _tower_cut_s < TOWER_CUT_HOLD_S   # (just cut: the framing is kept while it is clear)
	# (the framing it eases to lost: search at once; none was clear at the last search: again after TOWER_CHOOSE_EVERY_S)
	var lost := not cur_ok and tower_choice >= 0
	if lost or (_time - _tower_choose_s >= TOWER_CHOOSE_EVERY_S and not held) or not bounded:
		if _tower_search < 0 or lost and _tower_search_cur_ok or not bounded:
			_tower_search = 0   # (a new search; or the current framing was lost while one ran: start again)
			_tower_choose_s = _time
		_tower_search_cur_ok = cur_ok
	if _tower_search >= 0:
		var found := -1
		var i := _tower_search
		while i < list.size():
			if bounded and tower_sweeps_frame >= TOWER_SWEEPS_PER_FRAME:
				break
			if i == tower_choice and cur_ok:
				found = i
				break
			if _tower_clear(space, pivot, _framing_point(list[i])):
				found = i
				break
			i += 1
		if found >= 0:
			_tower_search = -1
			var f: Array = list[found]
			var cut := false
			if found != tower_choice or not cur_ok:
				# G2: the eased way there must keep the giant in view, else the camera cuts
				cut = not _tower_way_ok(space, pivot, f)
			tower_choice = found
			_tower_want = {"arm": f[0], "side": f[1], "turn": deg_to_rad(float(f[2]))}
			_tower_want_fall = 0.0
			if cut:
				_tower_cut()
		elif i >= list.size():
			_tower_search = -1
			tower_choice = -1
			_tower_want_fall = 1.0
			# none clear: the steps toward the usual arm from the full framing, as F2
			var towering := tower_candidate(1.0, tower_side)
			for k: float in TOWER_FALLBACK_STEPS:
				var at := towering.lerp(usual, k)
				if _tsweep(space, pivot, at) >= 0.97:
					_tower_want_fall = k
					break
		else:
			_tower_search = i   # (the frame's sweeps spent: it goes on from here in the next)
	elif cur_ok:
		var f: Array = list[tower_choice]
		_tower_want = {"arm": f[0], "side": f[1], "turn": deg_to_rad(float(f[2]))}
	var rate := TOWER_EASE_RATE * maxf(delta, 0.0) * (3.0 if not cur_ok else 1.0)
	if delta <= 0.0:
		tower_arm_k = float(_tower_want.arm)
		tower_side = float(_tower_want.side)
		tower_turn = float(_tower_want.turn)
	else:
		tower_arm_k = move_toward(tower_arm_k, float(_tower_want.arm), rate)
		tower_side = move_toward(tower_side, float(_tower_want.side), rate * 2.0)
		tower_turn = move_toward(tower_turn, float(_tower_want.turn), rate * 0.6)
		# G2: on the way, the eased point keeps the giant in view, or the camera cuts to where it is going
		if _tower_easing() and not _tower_way_clear(space, pivot, tower_point()):
			_tower_cut()
	if delta <= 0.0:
		tower_fallback = _tower_want_fall
	elif _tower_want_fall > tower_fallback:
		tower_fallback = move_toward(tower_fallback, _tower_want_fall, TOWER_FALLBACK_UP * delta)
	else:
		tower_fallback = move_toward(tower_fallback, _tower_want_fall, TOWER_FALLBACK_DOWN * delta)
	var spent := Time.get_ticks_usec() - started
	tower_cost.frames += 1
	tower_cost.sweeps += tower_sweeps_frame
	tower_cost.usec += spent
	tower_cost.sweeps_max = maxi(int(tower_cost.sweeps_max), tower_sweeps_frame)
	tower_cost.usec_max = maxi(int(tower_cost.usec_max), spent)
	return tower_fallback


## G2: whether the camera is still easing to the framing it chose (its arm, side or turn not yet there).
func _tower_easing() -> bool:
	return absf(tower_arm_k - float(_tower_want.arm)) > 0.01 or absf(tower_side - float(_tower_want.side)) > 0.01 \
		or absf(tower_turn - float(_tower_want.turn)) > deg_to_rad(0.5)


## G2: the camera cuts to the framing it chose (no ease): its arm, side and turn at once, and the view's yaw with them.
func _tower_cut() -> void:
	if not _tower_easing() or _time - _tower_cut_s < TOWER_CUT_HOLD_S:
		return   # (at most one cut in TOWER_CUT_HOLD_S: after it, the camera eases)
	_tower_cut_s = _time
	var turn_by := float(_tower_want.turn) - tower_turn
	tower_arm_k = float(_tower_want.arm)
	tower_side = float(_tower_want.side)
	tower_turn = float(_tower_want.turn)
	if _tower_locked():
		# (the lock's yaw and the view's turn take the new turn now, as _frame_lock_target would over the next frames)
		var cap := deg_to_rad(TOWER_CONTROL_ORBIT_DEG)
		var to := MotionSmoothing.drawn_position(tower_foe) - _pp()
		var total := (tower_orbit(Vector2(to.x, to.z).length()) + tower_turn) * tower_weight
		var control := clampf(total, -cap, cap)
		yaw = wrapf(TargetingRules.yaw_of(Vector3(to.x, 0.0, to.z)) + control, -PI, PI)
		view_yaw_extra = clampf(total - control, -deg_to_rad(TOWER_VIEW_ORBIT_DEG), deg_to_rad(TOWER_VIEW_ORBIT_DEG))
	elif absf(turn_by) > 0.0:
		view_yaw_extra += turn_by
	tower_cuts += 1


## A framing's point (tower_framings' [arm, side, turn]) at the yaw it would bring.
func _framing_point(f: Array) -> Vector3:
	return tower_candidate(float(f[0]), float(f[1]), deg_to_rad(float(f[2])) - tower_turn)


## F2: kept for the callers that ask for the old name (the same as _tower_choose).
func _tower_fallback(space: PhysicsDirectSpaceState3D, pivot: Vector3, usual: Vector3, _towering: Vector3,
		delta: float) -> float:
	return _tower_choose(space, pivot, usual, delta)


## G1: the towering lens's eased share of the player's field of view (0 before the first frame).
var tower_lens := 0.0


func _apply_tower_fov() -> void:
	if camera == null:
		return
	var base := float(Settings.get_value("fov_deg"))
	var scale := 1.0
	if mode == Mode.THIRD_PERSON and tower_weight > 0.0:
		# G1: the lens fits the pair - the span from the giant's feet to his head fills fov_fill of the frame - between
		# fov_min_scale and fov_scale of the player's field of view (a shortened arm opens it back toward the usual one)
		var cf := _framing()
		var lens := float(cf.get("fov_scale", 1.0))
		if tower_foe != null and is_instance_valid(tower_foe) and cf.has("fov_fill"):
			var eye := camera.global_position
			var head := MotionSmoothing.drawn_position(tower_foe) + Vector3.UP * _tower_height() - eye
			var feet := _pp() - eye
			var span := rad_to_deg(head.angle_to(feet))
			lens = clampf(span / float(cf.fov_fill) / base, float(cf.get("fov_min_scale", lens)), lens)
		lens = lerpf(lens, 1.0, clampf((1.0 - tower_arm_k) * 0.9, 0.0, 0.5))
		tower_lens = lerpf(tower_lens, lens, 0.08) if tower_lens > 0.0 else lens
		scale = lerpf(1.0, tower_lens, tower_weight * (1.0 - tower_fallback))
	var want := base * scale
	if not is_equal_approx(camera.fov, want):
		camera.fov = want
