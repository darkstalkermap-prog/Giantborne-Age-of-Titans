class_name PoseBrainModifier
extends SkeletonModifier3D
## The pose brain on the realistic skeleton (P43; plan M10 §2.9 step 3, decision 3). A run-time child of the
## model's Skeleton3D, created by SkinnedRig when the skinned layers are on (never saved). It runs after
## the AnimationTree has put the clips on the bones, in the skeleton's update, and moves only bones of its
## own skeleton and the rig's WeaponSocket (Visual/Body/WeaponSocket); it reads the brain (ActorRig's
## outputs this frame) and the actor's gameplay geometry, and writes nothing else (plan §2.7: the skin may
## read gameplay state, never the other way round).
##
##   1. the brain's torso twist, spread over spine_01..03 (each a third, about the skeleton's up axis);
##   2. the weapon arm: during a weapon arc by tip matching (TipMatching.match_swing_at from the shoulder
##      where the clips put it: the visible weapon aims from a grip the real arm reaches at the tested
##      segment's tip), otherwise by the generic mapping (the palm at shoulder + direction x 0.9 x reach,
##      the wrist straight, the weapon GRIP_AXIS_DEG off the hand toward the front - toward the sky for the
##      tree and the pine), blended over ARC_BLEND_S so the hand never jumps; the walk's arm swing is put
##      in phase with the clips' legs (the brain's swing peaks a quarter cycle after the heel strikes the
##      clips' time is set for);
##   3. the off arm: the clip's arm in plain locomotion; while an action, a block, a dodge or a pose
##      override (a grab) runs, the brain's off pose by the generic mapping; during a grab's hold the off
##      palm on the hand socket when in reach, else its farthest point toward it, and `held_gap` (the palm
##      minus the socket, at most HELD_GAP_MAX x k) for SkinnedRig to move the held body's visual by;
##   4. WeaponSocket in the fist along the weapon's direction (its local -Z), the weapon's own scale left
##      as PlayerEquipment sets it (effective_weapon_scale / k);
##   5. at death the arms go back to the death clip's (the drive fades with the brain's fall).
## P50 (plan M11 §2.3): the weapon hand is placed by its fist, not its knuckle line: the fist's centre (the
## index's `grip_local_r`, in the hand bone's own space) goes where tip matching or the generic mapping puts the
## grip, the hand turned so the handle's line through the fist (`grip_axis_r`) lies along the weapon, rolled
## about it so the wrist bends least and tilted off it only past MAX_WRIST_DEG; WeaponSocket sits on the fist's
## centre, so the handle passes through the closed fist in every pose. The off hand under the generic mapping
## keeps its wrist straight (the hand along the forearm: it never droops). In first person at rest the
## weapon arm fades to the clip's (`fp_rest`, the weapon in the fist's own line). A weapon carried past its fit
## stage reaches with the clavicle, the spine's lean and the pelvis (TipMatching.match_swing_reach; the feet
## kept where they stand by a two-bone solve of each leg).
## Gate A: outside a tested swing no arm bone (the upper arm, the forearm, the hand) turns faster than ARM_STEP_DEG_S
## in its parent's frame (_limit_arm: a block's press and release, an action's first frame, the off arm handed back
## to its clip; the weapon turns with the hand so the handle stays in the fist). Presentation only.
## P64c: the overhead chop (a line pulse with the weapon) is keyed on the action's own clock (CHOP_KEYS: raised over the
## head across the windup, brought down onto the line in the first part of the active phase and held there while the
## crack runs, the spine bent into it).
## W1: the grip (WeaponGrip, by the weapon's shape, for every actor on this rig): where on the weapon each hand holds it
## (the lead hand sliding along a haft), when the off hand holds it too (its fist placed on the haft like the weapon
## fist: centre on the handle's line, the handle's axis through it), the carry at rest, the guard, the windup's load
## and the body's turn into the swing; see the section "W1: the grip" below. The blade's edge leads the stroke.
## Every arm is placed by an analytic two-bone solve (TipMatching.two_bone, the elbow toward
## TipMatching.pole_for) and set as whole frames: the upper arm and the forearm keep the rest arm's plane
## (the elbow bends about its own hinge), the hand's long axis (wrist to the knuckles) and its across axis
## (index to little finger) are set together. Everything is computed in Visual/Body space (stage-1 metres,
## the game frame: +X the giant's right, -Z his front), converted to the skeleton's space (the glTF is
## turned 180 degrees inside the model) when set.

const SPINE := ["spine_01", "spine_02", "spine_03"]
## The generic mapping: the palm at the shoulder + direction x this share of the palm's reach.
const GENERIC_REACH_USE := 0.9
## The most the held body's visual moves toward the palm (stage-1 metres; x k in the world).
const HELD_GAP_MAX := 0.33
## How fast the weapon arm crosses between the generic mapping and tip matching, and the off arm and the
## death's drive fade (1 / s of weight).
const ARC_BLEND_RATE := 12.0
const OFF_BLEND_RATE := 9.0
const DEATH_BLEND_RATE := 5.0
## The most a wrist bends (degrees between the forearm and the hand's long axis; the animation brief).
const MAX_WRIST_DEG := 45.0
## How many times the arm is solved again to bring a wrist bend under MAX_WRIST_DEG (the elbow moves with the
## wrist, so the forearm turns a little each time).
const WRIST_PASSES := 4
## The walk's arm swing (degrees at full swing), as the brain adds it (ActorRig._process).
const SWING_DEG := 16.0
## A hold beyond the arm's reach (the gameplay socket is the stylized arm's, 1.5·k out, about 0.33 m past
## the real palm's reach): the clavicle turns the shoulder toward it by up to this much, as a reaching
## shoulder protracts, and the arm reaches straight (TipMatching.SOLVE_MARGIN of the palm's reach).
const PROTRACT_MAX_DEG := 18.0
## How fast the weapon arm fades to the first-person rest clip (1 / s of weight).
const FP_BLEND_RATE := 8.0
## The knee's pole for the legs' solve (Body space: forward and a little down).
const KNEE_POLE := Vector3(0.0, -0.2, -1.0)
## The most the pelvis moves for a reach (stage-1 metres; TipMatching.REACH_PELVIS_M).
const REACH_PELVIS_MAX := TipMatching.REACH_PELVIS_M
## No reach extension (reach_ext's value outside a past-fit swing; read-only).
const REACH_NONE := {"clavicle_m": 0.0, "lean_deg": 0.0, "pelvis_m": 0.0}
## The fastest an arm bone turns in its parent's frame outside a tested swing (degrees a second: 20 a frame at 60 fps;
## _limit_arm), and the bones it holds.
const ARM_STEP_DEG_S := 1200.0
const ARM_LIMITED := {"r": ["upperarm_r", "lowerarm_r", "hand_r"], "l": ["upperarm_l", "lowerarm_l", "hand_l"]}
## TipMatching's poles for the right arm (_pole_r).
const POLE_R: Vector3 = TipMatching.POLES.r
const CROSS_POLE_R: Vector3 = TipMatching.CROSS_POLES.r
## Halvings of the search for the share of the grip's turn the wrist allows.
const ALIGN_STEPS := 4
## P64c: the chop's key (see the class notes): [the weapon fist's elevation from the front (degrees:
## 0 ahead, 90 straight up, 180 behind), its lateral lean (actor space, toward -X: the body's middle), its share of the
## palm's reach, the haft's elevation, the spine's bend forward (degrees)].
const CHOP_KEYS := {
	"lift": [10.0, -0.25, 0.8, 70.0, 0.0],
	"raised": [104.0, -0.4, 0.86, 205.0, -9.0],
	"over": [62.0, -0.35, 0.92, 95.0, 6.0],
	"hit": [-52.0, -0.3, 0.94, -70.0, 36.0],   # (W1: lower, the lead hand slid down the haft at the blow)
	"settle": [-48.0, -0.2, 0.86, -25.0, 8.0],
}
## How fast the keyed weapon arm comes in and out (1 / s of weight), and the blade's edge turns.
const KEY_BLEND_RATE := 6.0
const EDGE_RATE := 10.0
## Below this angle (radians) the blade's edge turns by a normalized lerp, not a slerp (C3b).
const EDGE_LERP_RAD := 0.1

var rig: SkinnedRig = null
var tm: TipMatching = null
## Runs of _process_modification_with_delta (this modifier's; SkinnedRig.totals counts the run's).
var runs := 0
## After a run, in Body space: each palm where it is, the weapon's direction, the target the weapon hand
## was solved for (the tip-matched grip during an arc), and the held body's gap.
var palm := {"r": Vector3.ZERO, "l": Vector3.ZERO}
var palm_target := {"r": Vector3.ZERO, "l": Vector3.ZERO}
var weapon_dir := Vector3.FORWARD
var holding := false
var held_gap := Vector3.ZERO
## The last run's numbers: "arc" (the tip-matching weight), "fist_error_m" (world metres between the weapon
## palm and its target), "wrist_deg" (the weapon wrist's bend), "off_w", "us" (the run's microseconds).
var stats := {}
## The reach extension in use this frame (stage-1 metres and degrees, weighted by the arc's blend).
var reach_ext: Dictionary = REACH_NONE

var _bi := {}
## Each arm's bones as _limit_arm left them last frame ("r"/"l" -> [Quaternion]), and the rig's teleports then.
var _arm_prev := {}
var _arm_teleports := -1
## The last _solve's elbow and end.
var _sv_elbow := Vector3.ZERO
var _sv_end := Vector3.ZERO
var _grip_local := {"r": Vector3.ZERO, "l": Vector3.ZERO}
var _grip_axis := {"r": Vector3.ZERO, "l": Vector3.ZERO}
var _leg_len := {}
var _w_fp := 0.0
var _body_from_skel := Transform3D.IDENTITY
var _skel_from_body := Transform3D.IDENTITY
var _rest := {}
var _w_arc := 0.0
var _w_off := 0.0
## W1: the off hand's weight on the haft, the keyed weapon arm's weight (see "W1: the grip"), the blade edge's way
## (Body space) and the weapon fist placed (Body space).
var two_w := 0.0
var _w_key := 0.0
var _edge := Vector3.UP
var _fist_r := Vector3.ZERO
var _w_live := 1.0
var _ok := false


## Called by SkinnedRig once the modifier is under the skeleton: the bones, the frames between the
## skeleton and Visual/Body, the rest arms, and tip matching from the model's landmarks.
func setup(p_rig: SkinnedRig, index: Dictionary, body: Node3D) -> void:
	rig = p_rig
	tm = TipMatching.for_fist(index)
	var sk := get_skeleton()
	if sk == null or body == null:
		return
	for i in sk.get_bone_count():
		_bi[sk.get_bone_name(i)] = i
	for b: String in SPINE + ["clavicle_r", "clavicle_l", "upperarm_r", "lowerarm_r", "hand_r", "upperarm_l", "lowerarm_l", "hand_l",
			"index_01_r", "middle_01_r", "ring_01_r", "pinky_01_r", "index_01_l", "middle_01_l", "ring_01_l", "pinky_01_l",
			"pelvis", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]:
		if not _bi.has(b):
			push_warning("PoseBrainModifier: the skeleton has no bone %s" % b)
			return
	_body_from_skel = relative_transform(sk, body)
	_skel_from_body = _body_from_skel.affine_inverse()
	for side: String in ["r", "l"]:
		var up := sk.get_bone_global_rest(_bi["upperarm_" + side])
		var lo := sk.get_bone_global_rest(_bi["lowerarm_" + side])
		var ha := sk.get_bone_global_rest(_bi["hand_" + side])
		var palm0 := (sk.get_bone_global_rest(_bi["index_01_" + side]).origin
			+ sk.get_bone_global_rest(_bi["middle_01_" + side]).origin
			+ sk.get_bone_global_rest(_bi["ring_01_" + side]).origin) / 3.0
		var along0 := (palm0 - ha.origin).normalized()
		var across0 := sk.get_bone_global_rest(_bi["pinky_01_" + side]).origin - sk.get_bone_global_rest(_bi["index_01_" + side]).origin
		_rest[side] = {"up": up.basis, "lo": lo.basis, "ha": ha.basis,
			"frame_up": _frame(lo.origin - up.origin, (ha.origin - up.origin).cross(lo.origin - up.origin)),
			"frame_lo": _frame(ha.origin - lo.origin, (ha.origin - up.origin).cross(lo.origin - up.origin)),
			"frame_ha": _frame(along0, across0),
			"palm_local": ha.basis.inverse() * (palm0 - ha.origin), "hand_len": (palm0 - ha.origin).length()}
		# the fist's centre and the handle's line through it, in the hand bone's own space (P48's landmarks;
		# without them the knuckle line and the hand's across axis)
		var lm: Dictionary = index.get("landmarks", {})
		var gl: Variant = lm.get("grip_local_" + side)
		var ga: Variant = lm.get("grip_axis_" + side)
		_grip_local[side] = Vector3(gl[0], gl[1], gl[2]) if typeof(gl) == TYPE_ARRAY and (gl as Array).size() == 3 \
			else (_rest[side].palm_local as Vector3)
		_grip_axis[side] = (Vector3(ga[0], ga[1], ga[2]) if typeof(ga) == TYPE_ARRAY and (ga as Array).size() == 3 \
			else -(ha.basis.inverse() * across0)).normalized()
		var th := sk.get_bone_global_rest(_bi["thigh_" + side]).origin
		var ca := sk.get_bone_global_rest(_bi["calf_" + side]).origin
		var fo := sk.get_bone_global_rest(_bi["foot_" + side]).origin
		_leg_len[side] = [th.distance_to(ca), ca.distance_to(fo)]
	_ok = true


## `node`'s transform in `ancestor`'s space (the local transforms between them; outside the tree too).
static func relative_transform(node: Node3D, ancestor: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != ancestor:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## An orthonormal frame: x along `d`, y along `f` made perpendicular to d, z = x cross y.
static func _frame(d: Vector3, f: Vector3) -> Basis:
	var x := d.normalized()
	var y := f - x * f.dot(x)
	if y.length_squared() < 1e-10:
		y = Vector3.UP - x * Vector3.UP.dot(x)
		if y.length_squared() < 1e-10:
			y = Vector3.BACK - x * Vector3.BACK.dot(x)
	y = y.normalized()
	return Basis(x, y, x.cross(y))


func _process_modification_with_delta(delta: float) -> void:
	if not _ok or rig == null or not is_instance_valid(rig):
		return
	var t0 := Time.get_ticks_usec()
	var sk := get_skeleton()
	runs += 1
	SkinnedRig.totals["modifier_runs"] = int(SkinnedRig.totals.get("modifier_runs", 0)) + 1
	var s := rig.rig_state()
	var dead := bool(s.get("dead", false))
	_w_live = move_toward(_w_live, 0.0 if dead else 1.0, delta * DEATH_BLEND_RATE)
	_twist_now = rig.torso_twist() * _w_live
	var swinging := _is_arc(s)
	if swinging:
		_twist_now *= grip().twist_gain()
		var brain_twist := _twist_now
		_twist_now = _swing_twist(s, _twist_now, delta)
		_twist_extra = _twist_now - brain_twist
	else:
		_w_twist = 0.0
		_twist_extra = 0.0
	_twist_spine(sk, _twist_now, WeaponGrip.HIP_SHARE if swinging else 0.0)
	var actor := rig.actor
	var k := maxf(rig.body_scale, 0.01)
	var body: Node3D = rig.body
	# actor space -> Body space (the body's own lean, stagger and fall included)
	var to_body := (rig.transform * body.transform).affine_inverse()
	_stamp_legs(sk, s, actor, to_body, delta)   # C3b: the stamp's and the stomp's legs (the pelvis, then the arms)
	_lock_feet(sk, actor as Node3D, to_body, delta)   # C3b: a planted foot stays where it was set down
	_fit_ground(sk, actor as Node3D, to_body, delta)   # MOVE1: the feet on the ground under them, not the capsule's plane
	_weapon_arm(sk, s, actor, k, to_body, delta)
	_eat_head(sk, s, actor, to_body)   # N1: the head bows to the bite; the mouth found on the head bone
	_off_arm(sk, s, actor, k, to_body, delta)
	_look_up(sk, actor, dead, delta)   # G1: the giant looks up at a titan that towers over it
	stats["us"] = Time.get_ticks_usec() - t0


# --------------------------------------------------------------------------- G1: looking up at him

## G1 (decision G1-2): while its camera frames a titan as towering (CameraRig.tower_foe), the giant's neck and head turn
## up toward his face (LOOK_NECK_SHARE of the turn in the neck, the rest in the head), at most LOOK_PITCH_MAX_DEG up and
## LOOK_YAW_MAX_DEG aside, eased in and out at LOOK_RATE (the camera's weight with it); none once he is behind it.
const LOOK_PITCH_MAX_DEG := 30.0
const LOOK_YAW_MAX_DEG := 40.0
const LOOK_NECK_SHARE := 0.4
const LOOK_RATE := 1.5
## His face: this share of his height as he stands now (CameraRig._tower_height).
const LOOK_FACE_SHARE := 0.93
var look_w := 0.0
## The turn put on the head last (degrees: x up, y toward the giant's left) - tests.
var look_turn := Vector2.ZERO


func _look_up(sk: Skeleton3D, actor: Node, dead: bool, delta: float) -> void:
	var cam: CameraRig = _prop(actor, "camera_rig", null) as CameraRig
	var foe: TitanEnemy = null
	var want := 0.0
	if cam != null and not dead and cam.tower_foe != null and is_instance_valid(cam.tower_foe) and not cam.is_first_person():
		foe = cam.tower_foe
		want = cam.tower_weight
	look_w = move_toward(look_w, want, LOOK_RATE * maxf(delta, 0.0))
	if look_w < 1e-3 or foe == null or not _bi.has("head") or not _bi.has("neck_01") or rig.body == null:
		look_turn = Vector2.ZERO
		return
	var body := rig.body as Node3D
	var face := foe.global_position + Vector3.UP * float(foe.record.get("height_m", 16.8)) * LOOK_FACE_SHARE \
		* (float((foe.record.get("camera_framing", {}) as Dictionary).get("down_share", 0.72)) if foe.is_down() else 1.0)
	var head := _to_body(sk.get_bone_global_pose(_bi["head"]).origin)
	var to := body.global_transform.affine_inverse() * face - head
	var flat := Vector2(to.x, to.z).length()
	if flat < 0.01:
		return
	var yaw := atan2(-to.x, -to.z)
	if absf(yaw) > deg_to_rad(100.0):
		look_turn = Vector2.ZERO
		return
	var up_deg := clampf(rad_to_deg(atan2(to.y, flat)), 0.0, LOOK_PITCH_MAX_DEG) * look_w
	var side_deg := clampf(rad_to_deg(yaw), -LOOK_YAW_MAX_DEG, LOOK_YAW_MAX_DEG) * look_w
	look_turn = Vector2(up_deg, side_deg)
	var b := _skel_from_body.basis.orthonormalized()
	for pair: Array in [["neck_01", LOOK_NECK_SHARE], ["head", 1.0 - LOOK_NECK_SHARE]]:
		var share := float(pair[1])
		var q_body := Basis(Vector3.UP, deg_to_rad(side_deg) * share) * Basis(Vector3.RIGHT, deg_to_rad(up_deg) * share)
		var q := b * q_body * b.inverse()
		var i: int = _bi[str(pair[0])]
		var gp := sk.get_bone_global_pose(i)
		gp.basis = q * gp.basis
		sk.set_bone_global_pose(i, gp)


# --------------------------------------------------------------------------- the spine

## W1: the body's turn this frame (radians about Body's Y: the brain's twist, times the grip's gain in a swing).
var _twist_now := 0.0


## Turns the body by `twist` (radians about Body's Y): `hips` of it at the pelvis (the feet kept where they stand by a
## two-bone solve of each leg), the rest spread over the spine.
func _twist_spine(sk: Skeleton3D, twist: float, hips := 0.0) -> void:
	if absf(twist) < 1e-6:
		return
	if hips > 0.0:
		var feet := {}
		for side: String in ["l", "r"]:
			feet[side] = sk.get_bone_global_pose(_bi["foot_" + side])
		var ip: int = _bi.pelvis
		var gp := sk.get_bone_global_pose(ip)
		gp.basis = Basis(Vector3.UP, twist * hips) * gp.basis
		sk.set_bone_global_pose(ip, gp)
		for side: String in ["l", "r"]:
			_keep_foot(sk, side, feet[side])
		twist *= 1.0 - hips
	var q := Basis(Vector3.UP, twist / 3.0)   # a turn about +Y is the same in both frames (180 degrees about Y apart)
	for b: String in SPINE:
		var i: int = _bi[b]
		var gp := sk.get_bone_global_pose(i)
		gp.basis = q * gp.basis
		sk.set_bone_global_pose(i, gp)


# --------------------------------------------------------------------------- the weapon arm

## Swing 2: a swing's recovery cut short (the next swing's windup, a dodge, a block) leaves the weight's shift and the
## spine's lean where they were and eases them out at CUT_BLEND_RATE (1 / s) onto what the new action wants, so the cut
## never pops; a recovery run to its end (where both are back at nothing) carries nothing.
const CUT_BLEND_RATE := 14.0
const CUT_FROM_SHARE := 0.97
var _cut_shift := Vector3.ZERO
var _cut_lean := Vector3.ZERO
var _was_shift := Vector3.ZERO
var _was_lean := Vector3.ZERO
var _was_action: ActionDef = null
var _was_phase := -1
var _was_f := 1.0


## The lean (degrees, toward a direction; ZERO: forward, as _bend_spine reads it) as one vector.
static func _lean_vector(deg: float, toward: Vector3) -> Vector3:
	return (toward.normalized() if toward.length_squared() > 1e-6 else Vector3.FORWARD) * deg


func _carry_cut(s: Dictionary, delta: float) -> void:
	var a: ActionDef = s.get("action")
	var phase := int(s.get("phase", ActionDef.Phase.NONE))
	var lean := _lean_vector(_lean_now, _lean_toward)
	if _was_action != null and _was_phase == ActionDef.Phase.RECOVERY and _was_f < CUT_FROM_SHARE \
			and (a != _was_action or phase != ActionDef.Phase.RECOVERY):
		_cut_shift = _was_shift - _shift_now
		_cut_lean = _was_lean - lean
	else:
		var fade := exp(-CUT_BLEND_RATE * delta)
		_cut_shift *= fade
		_cut_lean *= fade
	if _cut_shift.length_squared() < 1e-10 and _cut_lean.length_squared() < 1e-8:
		_cut_shift = Vector3.ZERO
		_cut_lean = Vector3.ZERO
	else:
		_shift_now += _cut_shift
		lean += _cut_lean
		_lean_now = lean.length()
		_lean_toward = lean.normalized() if _lean_now > 1e-6 else Vector3.ZERO
	_was_shift = _shift_now
	_was_lean = lean
	_was_action = a
	_was_phase = phase
	_was_f = float(s.get("phase_fraction", 0.0))


func _weapon_arm(sk: Skeleton3D, s: Dictionary, actor: Node, k: float, to_body: Transform3D, delta: float) -> void:
	var pose := rig.arm_pose()
	var act: ActionDef = s.get("action")
	if act != null and _is_arc(s) and int(s.get("phase", 0)) == ActionDef.Phase.WINDUP \
			and float(s.get("phase_fraction", 0.0)) >= LOAD_SHARE and not act.arc.is_empty():
		# W1: the windup's release swings from the load straight onto the tested swing's start (the brain's arm would
		# pass through its windup pose, the arm held out to the side)
		pose = AttackGeometry.arc_point(act, 0.0) + Vector2(0.0, float(s.get("arc_pitch_offset_deg", 0.0)))
	# the walk's swing in phase with the clips' legs: the clips' heel strikes fall on the brain's footfalls
	# (walk phase 0, pi) while the brain's own swing peaks at pi/2; cos() moves the peak onto the strike
	var share := rig.arm_swing_share()
	if share > 0.0:
		pose.y += SWING_DEG * share * (cos(rig.walk_phase()) - sin(rig.walk_phase()))
	var dir_actor := AttackGeometry.local_direction(pose.x, clampf(pose.y, -AttackGeometry.MAX_PITCH_DEG, AttackGeometry.MAX_PITCH_DEG))
	var dir := (to_body.basis * dir_actor).normalized()
	var sh := _to_body(sk.get_bone_global_pose(_bi.upperarm_r).origin)
	# W1: the grip's keyed pose, the hands' places on the weapon and the body's bend into a blow from above
	if actor != null and "weapon_length" in actor:
		grip().body_m = float(actor.get("weapon_length")) / k
		# (the player's weapon is sized by its fit stage: past it, smaller than the record at the body's scale; another
		# giant's record is its own size)
		grip().fit = grip().body_m / _fit_length_m(actor) if actor.has_method("current_weapon_scale") else 1.0
	_grip_state(s, sh, _twist_now, delta)
	if act != null and _is_arc(s) and not act.arc.is_empty() and not grip().worn() \
			and (_shift_now.length_squared() > 1e-8 or absf(_lean_now) > 1e-3 or absf(_twist_extra) > 1e-4):
		# W2: the weight's shift, the spine's lean and the sweep's turn only as far as the drawn swing keeps to the tested one
		var body_share := _body_share(sk, s, sh, dir, actor, k, to_body)
		_shift_now *= body_share
		_lean_now *= body_share
		if body_share < 1.0 and absf(_twist_extra) > 1e-4:
			_twist_spine(sk, -_twist_extra * (1.0 - body_share), WeaponGrip.HIP_SHARE)
			_twist_now -= _twist_extra * (1.0 - body_share)
			sh = _to_body(sk.get_bone_global_pose(_bi.upperarm_r).origin)
	_carry_cut(s, delta)
	if _shift_now.length_squared() > 1e-8 and _w_live > 0.0:
		_shift_pelvis(sk, _shift_now * _w_live)
		sh = _to_body(sk.get_bone_global_pose(_bi.upperarm_r).origin)
	if absf(_lean_now) > 1e-3:
		_bend_spine(sk, deg_to_rad(_lean_now) * _w_live, _lean_toward)
		var sh_bent := _to_body(sk.get_bone_global_pose(_bi.upperarm_r).origin)
		if not _key.is_empty():
			_key = _key.duplicate()
			_key["fist"] = (_key.fist as Vector3) + (sh_bent - sh)   # (the keyed fist rides with the bent shoulder)
		sh = sh_bent
	var arc := _is_arc(s)
	_w_arc = move_toward(_w_arc, 1.0 if arc else 0.0, delta * ARC_BLEND_RATE)
	_w_fp = move_toward(_w_fp, rig.first_person_rest_weight(), delta * FP_BLEND_RATE)
	# the generic mapping
	var target := sh + dir * (GENERIC_REACH_USE * tm.palm_reach("r"))
	var hand_dir := dir
	var wdir := _carried_weapon_dir(hand_dir, actor)
	var tip := Vector3.INF
	if not is_same(reach_ext, REACH_NONE):
		reach_ext = REACH_NONE
	if _w_arc > 0.0:
		var pivot := to_body * (_prop(actor, "weapon_pivot", Vector3(0.82, 2.9, 0.0) * k) as Vector3)
		var arm_m := float(_prop(actor, "arm_length", 1.5 * k)) / k
		# W1: tip matching aims the part of the weapon ahead of the fist (the hand holds it grip_main from the butt)
		var weapon_m := float(_prop(actor, "weapon_length", 1.85 * k)) / k * (1.0 - grip_main)
		if grip().worn():
			weapon_m = WORN_REACH_M   # (worn: the arm punches along the swing, the knuckles leading)
		var radius_m := float(_prop(actor, "weapon_radius", 0.45 * k)) / k
		var m := tm.match_swing_reach(sh, pivot, dir, arm_m, weapon_m, radius_m, "r")
		if float(m.clavicle_m) + float(m.lean_deg) + float(m.pelvis_m) > 0.0:
			_extend(sk, m, _w_arc)
			var predicted: Vector3 = m.shoulder
			sh = _to_body(sk.get_bone_global_pose(_bi.upperarm_r).origin)
			stats["reach_miss_m"] = sh.distance_to(predicted)
			m = tm.match_swing_at(sh, pivot, dir, arm_m, weapon_m, "r")
		if not grip().worn() and act != null and not act.arc.is_empty():
			m = _shape_swing(s, act, sh, m, pivot, dir, to_body, arm_m, weapon_m, radius_m)
		target = target.lerp(m.grip, _w_arc)
		hand_dir = hand_dir.slerp(m.hand_dir, _w_arc).normalized()
		wdir = wdir.slerp(m.weapon_dir, _w_arc).normalized()
		if _w_arc >= 1.0:
			tip = m.tip
	if _w_key > 0.0 and not _key.is_empty():
		target = target.lerp(_key.fist as Vector3, _w_key)
		hand_dir = _turn(hand_dir, _key.hand, _w_key)
		wdir = _turn(wdir, _key.weapon, _w_key)
		tip = Vector3.INF
	var weight := _w_live * (1.0 - _w_fp)
	# the point placed on the target: the fist's centre (tip matching is built for the fist: TipMatching.for_fist)
	var anchor: Vector3 = _grip_local.r
	var placed := _place_weapon_hand(sk, sh, target, wdir, hand_dir, tip, weight, anchor, maxf(1.0 - _w_arc, _w_key))
	target = placed.target
	wdir = placed.weapon_dir
	palm_target["r"] = target
	# Gate A: no arm bone turns faster than ARM_STEP_DEG_S outside a tested swing (a block's press and release moved
	# the brain's arm 37 degrees in one frame and the hand up to 81); the weapon turns with the hand, in the fist
	var computed := sk.get_bone_global_pose(_bi.hand_r).basis
	if _limit_arm("r", delta, _w_arc <= 0.0 and not _keyed_stroke()):
		var turn := sk.get_bone_global_pose(_bi.hand_r).basis.orthonormalized() * computed.orthonormalized().inverse()
		wdir = _to_body_dir(turn * _to_skel_dir(wdir))
	var hand := sk.get_bone_global_pose(_bi.hand_r)
	palm["r"] = _to_body(hand.origin + hand.basis * (_rest.r.palm_local as Vector3))
	var fist := _to_body(hand.origin + hand.basis * (_grip_local.r as Vector3))
	var placed_at := _to_body(hand.origin + hand.basis * anchor)
	var axis := _to_body_dir(hand.basis * (_grip_axis.r as Vector3))
	if weight < 1.0:
		wdir = axis.slerp(wdir, weight).normalized()   # where the clip's arm shows, the weapon lies in the fist's line
	weapon_dir = wdir
	_fist_r = fist
	_last_pose = {"fist": fist - sh, "weapon": wdir, "hand": _to_body_dir(hand.basis * (_rest.r.palm_local as Vector3)),
		"edge": _edge}
	var fore := _to_body_dir(hand.origin - sk.get_bone_global_pose(_bi.lowerarm_r).origin)
	var socket := rig.weapon_socket()
	if socket != null:
		var up := Vector3.UP if absf(wdir.y) < 0.98 else Vector3.BACK
		# the head's edge leads the stroke (the head's blade is the weapon's +X: wdir x up), and faces out on the carry
		# and the guard (C3b: a near-parallel slerp's axis loses its length in single precision - the engine's "must be
		# normalized" error once the body's lean moved `want` a hair a frame: a small turn is a normalized lerp)
		var want: Vector3 = _edge_want
		var edge_ang := _edge.angle_to(want)
		if edge_ang >= PI - 1e-3:
			_edge = want
		else:
			_edge = _turn(_edge, want, 1.0 - exp(-EDGE_RATE * delta))
		if absf(wdir.normalized().dot(_edge)) < 0.97:
			up = _edge
		var vis := rig.weapon_visual
		var mine := vis != null and is_instance_valid(vis) and vis.get_parent() == socket
		if mine and grip().worn():
			# W1: worn on the forearm - from the elbow along the forearm to just past the knuckles, fitted to the arm
			var elbow := _to_body(sk.get_bone_global_pose(_bi.lowerarm_r).origin)
			var along := fist + fore * WORN_PAST_FIST_M - elbow
			var fit := along.length() / maxf(grip().length_m * vis.scale.z, 1e-3)
			var girth := WORN_GIRTH / maxf(vis.scale.x, 1e-3)
			var wup := _to_body_dir(hand.basis * (_grip_axis.r as Vector3))
			socket.transform = Transform3D(Basis.looking_at(along.normalized(), wup if absf(wup.dot(along.normalized())) < 0.97
				else Vector3.UP) * Basis.from_scale(Vector3(girth, girth, fit)), elbow)
			vis.position = Vector3.ZERO
		else:
			socket.transform = Transform3D(Basis.looking_at(wdir, up), fist)
			if mine:
				# W1: the weapon sits in the fist grip_main of its length from the butt (the actor's length in the body's
				# metres: a visual built at another size and scaled, as Orrik's axe, is placed by what it shows)
				vis.position = Vector3(0.0, 0.0, grip_main * grip().body_m)
	stats["arc"] = _w_arc
	stats["fp"] = _w_fp
	stats["key"] = _w_key
	stats["grip_main"] = grip_main
	stats["fist_error_m"] = placed_at.distance_to(target) * k
	stats["grip_axis_deg"] = rad_to_deg(axis.angle_to(wdir))
	stats["wrist_deg"] = rad_to_deg(fore.angle_to(_to_body_dir(hand.basis * (_rest.r.palm_local as Vector3))))
	stats["reach"] = reach_ext   # (a new Dictionary whenever it changes: _extend makes one, REACH_NONE is read-only)


## Places the weapon hand by its fist (P50; see the class notes): the point `anchor` of the hand (the hand bone's
## own space: the fist's centre, or the knuckle line in a tested swing) on `target` (Body space),
## the handle's line through the fist along `wdir`, the hand rolled about it so the wrist bends least and
## tilted off it past MAX_WRIST_DEG. A target beyond the arm is pulled in along the shoulder line (and, given the
## tested `tip`, the weapon re-aimed at it, as TipMatching's own pull-in does). `weight` < 1 blends the fist and
## the hand from the clip's arm. Returns {"target" (where the fist was solved for), "weapon_dir"}.
func _place_weapon_hand(sk: Skeleton3D, sh: Vector3, target: Vector3, wdir: Vector3, hint: Vector3, tip: Vector3,
		weight: float, anchor: Vector3, align: float, side := "r") -> Dictionary:
	var r: Dictionary = _rest[side]
	var gl: Vector3 = anchor
	var ga: Vector3 = _grip_axis[side]
	var l1: float = tm.upper[side]
	var l2: float = tm.fore[side]
	var reach := (l1 + l2) * TipMatching.SOLVE_MARGIN
	var w_s := _to_skel_dir(wdir)
	var lim := deg_to_rad(MAX_WRIST_DEG) - 1e-3
	var across := -w_s
	# 1. M10's hand (the long axis along `hint`, the knuckles across the handle), bent at the wrist by at most
	#    the limit: the hand's axis comes toward the forearm and the arm is solved again (the fist stays put)
	var hand_dir := hint.normalized()
	var hs := _frame(_to_skel_dir(hand_dir), across) * (r.frame_ha as Basis).inverse() * (r.ha as Basis)
	for i in WRIST_PASSES:
		if sh.distance_to(target - _to_body_vec(hs * gl)) > reach:
			target = _pulled_in(sh, target, _to_body_vec(hs * gl), reach)
			if tip != Vector3.INF:
				wdir = (tip - target).normalized()
				w_s = _to_skel_dir(wdir)
				across = -w_s
		var wrist_t := target - _to_body_vec(hs * gl)
		_solve(sh, wrist_t, l1, l2, _pole(side, wrist_t))
		var fore := (_sv_end - _sv_elbow).normalized()
		var bend := fore.angle_to(hand_dir)
		if bend <= lim + 1e-4:
			break
		hand_dir = fore.slerp(hand_dir, lim / bend).normalized()
		hs = _frame(_to_skel_dir(hand_dir), across) * (r.frame_ha as Basis).inverse() * (r.ha as Basis)
	# W1: a fist close in by the shoulder (a keyed load or carry) can leave the passes still past the limit (each
	# solve swings the folded forearm on): the arm stays as last solved and the hand is laid within the limit of
	# that forearm, the fist where the hand then puts it (the wrist stays in line; the fist moves a little)
	var wrist_last := target - _to_body_vec(hs * gl)
	_solve(sh, wrist_last, l1, l2, _pole(side, wrist_last))
	var fore_last := (_sv_end - _sv_elbow).normalized()
	var bend_last := fore_last.angle_to(hand_dir)
	if bend_last > lim + deg_to_rad(0.5) and tip == Vector3.INF:
		hand_dir = fore_last.slerp(hand_dir, lim / bend_last).normalized()
		hs = _frame(_to_skel_dir(hand_dir), across) * (r.frame_ha as Basis).inverse() * (r.ha as Basis)
		target = _sv_end + _to_body_vec(hs * gl)
	# 2. the handle's line through the fist: as much of the turn that lays the fist's own axis along the weapon
	#    as the wrist's limit allows (all of it in most poses), up to `align` of it (a tested swing keeps M10's
	#    hand: tip matching decides the hand's place and aim)
	var full := _aligned_hand(hs, ga, w_s)
	var best := hs
	var lo := 0.0
	var hi := clampf(align, 0.0, 1.0)
	var q_from := hs.get_rotation_quaternion()
	var q_to := full.get_rotation_quaternion()
	var palm_local: Vector3 = r.palm_local
	var lim_align := lim + deg_to_rad(0.4)
	for i in (ALIGN_STEPS + 1 if hi > 0.0 else 0):
		var t := hi if i == 0 else (lo + hi) * 0.5
		var cand := Basis(q_from.slerp(q_to, t))
		var wt := target - _to_body_vec(cand * gl)
		if sh.distance_to(wt) > reach:
			hi = t
			continue
		_solve(sh, wt, l1, l2, _pole(side, wt))
		var fore_s := _to_skel_dir(_sv_end - _sv_elbow)
		if fore_s.angle_to((cand * palm_local).normalized()) <= lim_align:
			best = cand
			if i == 0:
				break
			lo = t
		else:
			hi = t
	hs = best
	# the final solve for the hand as turned
	var wrist_t2 := target - _to_body_vec(hs * gl)
	if weight < 1.0:
		var now := sk.get_bone_global_pose(_bi["hand_" + side])
		var clip_fist := _to_body(now.origin + now.basis * gl)
		target = clip_fist.lerp(target, weight)
		hs = Basis(now.basis.get_rotation_quaternion().slerp(hs.get_rotation_quaternion(), weight)).scaled(now.basis.get_scale())
		wrist_t2 = target - _to_body_vec(hs * gl)
	_solve(sh, wrist_t2, l1, l2, _pole(side, wrist_t2))
	_set_arm(sk, side, sh, _sv_elbow, _sv_end, hs)
	return {"target": target, "weapon_dir": wdir}


## TipMatching.two_bone into _sv_elbow and _sv_end: the same arithmetic without a Dictionary a solve (the weapon hand
## runs up to ten a frame; Gate A, lens 6).
func _solve(sh: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> void:
	var d := target - sh
	var lo := absf(l1 - l2) * 1.001 + 1e-4
	var hi := (l1 + l2) * TipMatching.SOLVE_MARGIN
	var dist := clampf(d.length(), lo, hi)
	var dn := d.normalized() if d.length_squared() > 1e-10 else Vector3.DOWN
	var pv := pole - dn * pole.dot(dn)
	if pv.length_squared() < 1e-8:
		pv = Vector3.DOWN - dn * Vector3.DOWN.dot(dn)
	if pv.length_squared() < 1e-8:
		pv = Vector3.BACK - dn * Vector3.BACK.dot(dn)
	pv = pv.normalized()
	var a := (l1 * l1 + dist * dist - l2 * l2) / (2.0 * dist)
	var h := sqrt(maxf(0.0, l1 * l1 - a * a))
	_sv_elbow = sh + dn * a + pv * h
	_sv_end = sh + dn * dist


## The elbow's pole of `side` for a wrist at `target` (the right arm's by _pole_r's arithmetic).
func _pole(side: String, target: Vector3) -> Vector3:
	var p := _pole_r(target) if side == "r" else tm.pole_for(side, target)
	if guard_pole_w > 0.0:
		# W2: the fists' guard keeps the elbows down and in over the ribs
		var g := GUARD_POLE if side == "r" else Vector3(-GUARD_POLE.x, GUARD_POLE.y, GUARD_POLE.z)
		p = p.lerp(g, guard_pole_w).normalized()
	return p


## TipMatching.pole_for("r", target), the same arithmetic.
static func _pole_r(target: Vector3) -> Vector3:
	var t := clampf(-target.x / TipMatching.CROSS_BLEND_M, 0.0, 1.0)
	return POLE_R.lerp(CROSS_POLE_R, t).normalized()


## The fist's target pulled in along the shoulder line until its wrist (the target less `offset`, the fist's
## place from the wrist) is `reach` from the shoulder `sh`.
static func _pulled_in(sh: Vector3, target: Vector3, offset: Vector3, reach: float) -> Vector3:
	var e := (target - sh).normalized()
	var c := offset.dot(e)
	var rr := c + sqrt(maxf(0.0, reach * reach - (offset.length_squared() - c * c)))
	return sh + e * minf(rr, sh.distance_to(target))


## `hand` turned by the shortest arc that lays its handle axis `grip_axis` (hand bone space) along `w_s`
## (skeleton space).
static func _aligned_hand(hand: Basis, grip_axis: Vector3, w_s: Vector3) -> Basis:
	var g := (hand * grip_axis).normalized()
	if g.angle_to(w_s) < 1e-5:
		return hand
	return Basis(Quaternion(g, w_s.normalized())) * hand


## Sets an arm's upper arm and forearm from the shoulder `sh`, `elbow` and `wrist` (Body space; the bones keep
## the rest arm's plane) and the hand's basis `hand_basis` (skeleton space).
func _set_arm(sk: Skeleton3D, side: String, sh: Vector3, elbow: Vector3, wrist: Vector3, hand_basis: Basis) -> void:
	var r: Dictionary = _rest[side]
	var iu: int = _bi["upperarm_" + side]
	var il: int = _bi["lowerarm_" + side]
	var ih: int = _bi["hand_" + side]
	var sh_s := _to_skel(sh)
	var el_s := _to_skel(elbow)
	var wr_s := _to_skel(wrist)
	var normal := (wr_s - sh_s).cross(el_s - sh_s)
	if normal.length_squared() < 1e-10:
		normal = (wr_s - sh_s).cross(_to_skel_dir(tm.pole_for(side, wrist)))
	var up_b := _frame(el_s - sh_s, normal) * (r.frame_up as Basis).inverse() * (r.up as Basis)
	sk.set_bone_global_pose(iu, Transform3D(up_b, sk.get_bone_global_pose(iu).origin))
	var lo_rot := _frame(wr_s - el_s, normal) * (r.frame_lo as Basis).inverse()
	sk.set_bone_global_pose(il, Transform3D(lo_rot * (r.lo as Basis), sk.get_bone_global_pose(il).origin))
	sk.set_bone_global_pose(ih, Transform3D(hand_basis, sk.get_bone_global_pose(ih).origin))


## The reach extension on the bones (Body space amounts from TipMatching.match_swing_reach, x `weight`): the
## pelvis shifted (the feet kept where they stand), the spine leaned, the clavicle protracted.
func _extend(sk: Skeleton3D, m: Dictionary, weight: float) -> void:
	var lean := deg_to_rad(float(m.lean_deg)) * weight
	var cla := float(m.clavicle_m) * weight
	var sh0 := _to_body(sk.get_bone_global_pose(_bi.upperarm_r).origin)
	if lean > 0.0:
		var axis := _to_skel_dir(m.lean_axis as Vector3)
		for b: String in SPINE:
			var i: int = _bi[b]
			var g := sk.get_bone_global_pose(i)
			g.basis = Basis(axis, lean / float(SPINE.size())) * g.basis
			sk.set_bone_global_pose(i, g)
	if cla > 0.0:
		var shn := _to_body(sk.get_bone_global_pose(_bi.upperarm_r).origin)
		_protract(sk, "r", shn + (m.clavicle_dir as Vector3), cla, 1.0)
	# the pelvis: its own share, and what the clavicle's and the spine's joints fell short of the shoulder the
	# extension was solved for (the bones turn about their own joints, the solve about the pelvis), within its
	# bound; the feet stay where they stand
	var want := sh0.lerp(m.shoulder as Vector3, weight)
	var now := _to_body(sk.get_bone_global_pose(_bi.upperarm_r).origin)
	var shift := (want - now).limit_length(REACH_PELVIS_MAX * weight)
	reach_ext = {"clavicle_m": cla, "lean_deg": rad_to_deg(lean), "pelvis_m": shift.length()}
	if shift.length() > 1e-5:
		var feet := {}
		for side: String in ["l", "r"]:
			feet[side] = sk.get_bone_global_pose(_bi["foot_" + side])
		var ip: int = _bi.pelvis
		var gp := sk.get_bone_global_pose(ip)
		gp.origin += _to_skel_vec(shift)
		sk.set_bone_global_pose(ip, gp)
		for side: String in ["l", "r"]:
			_keep_foot(sk, side, feet[side])


## Brings a foot back to `was` (its global pose before the pelvis moved) by a two-bone solve of the leg, the knee
## kept in its own plane toward KNEE_POLE.
func _keep_foot(sk: Skeleton3D, side: String, was: Transform3D) -> void:
	var it: int = _bi["thigh_" + side]
	var ic: int = _bi["calf_" + side]
	var ifo: int = _bi["foot_" + side]
	var hip := sk.get_bone_global_pose(it).origin
	var knee := sk.get_bone_global_pose(ic).origin
	var ankle := sk.get_bone_global_pose(ifo).origin
	var bend := knee - (hip + ankle) * 0.5
	var pole := bend if bend.length_squared() > 1e-8 else _to_skel_dir(KNEE_POLE)
	var lens: Array = _leg_len[side]
	var solve := TipMatching.two_bone(hip, was.origin, float(lens[0]), float(lens[1]), pole)
	var tg := sk.get_bone_global_pose(it)
	var from_t := (knee - hip).normalized()
	var to_t := ((solve.elbow as Vector3) - hip).normalized()
	if from_t.angle_to(to_t) > 1e-6:
		tg.basis = Basis(Quaternion(from_t, to_t)) * tg.basis
		sk.set_bone_global_pose(it, tg)
	var cg := sk.get_bone_global_pose(ic)
	var knee2 := cg.origin
	var ankle2 := sk.get_bone_global_pose(ifo).origin
	var from_c := (ankle2 - knee2).normalized()
	var to_c := ((solve.end as Vector3) - knee2).normalized()
	if from_c.angle_to(to_c) > 1e-6:
		cg.basis = Basis(Quaternion(from_c, to_c)) * cg.basis
		sk.set_bone_global_pose(ic, cg)
	var fg := sk.get_bone_global_pose(ifo)
	sk.set_bone_global_pose(ifo, Transform3D(was.basis, fg.origin))


## A weapon arc's arm (the tested swing): an action with a weapon_arc hit and no pose override (a grab).
static func _is_arc(s: Dictionary) -> bool:
	var a: ActionDef = s.get("action")
	return a != null and a.hit_shape == "weapon_arc" and typeof(s.get("pose_override")) != TYPE_DICTIONARY


## The carried weapon's direction for a hand along `hand_dir` (the generic mapping, as
## TipMatching.idle_grip holds it): GRIP_AXIS_DEG off the hand toward the front, toward the sky for the
## tree and the pine.
static func _carried_weapon_dir(hand_dir: Vector3, actor: Node) -> Vector3:
	var w: Variant = _prop(actor, "weapon", {})
	var shape := WeaponVisuals.shape_of(w) if typeof(w) == TYPE_DICTIONARY else "club"
	var toward := Vector3.UP if shape == "tree" or shape == "pine" else Vector3.FORWARD
	var h := hand_dir.normalized()
	var perp := toward - h * toward.dot(h)
	if perp.length_squared() < 1e-8:
		perp = Vector3.FORWARD - h * Vector3.FORWARD.dot(h)
	var a := deg_to_rad(TipMatching.GRIP_AXIS_DEG)
	return (h * cos(a) + perp.normalized() * sin(a)).normalized()


# --------------------------------------------------------------------------- W1: the grip (both hands, the carry, the guard)
# How the weapon is held (WeaponGrip, a table by weapon shape): this decides, each frame, a keyed pose of the weapon arm
# (`_key`: the weapon fist's place, the weapon's and the hand's directions and the way the head's edge faces, Body space)
# and its weight (_w_key) over what the brain's arm and tip matching give; where the weapon fist holds the weapon
# (grip_main, a share of its length from the butt: WeaponSocket carries the weapon that far behind the fist, and tip
# matching aims the part ahead of the fist); and the off hand's weight on the haft (two_w) and its place (_off_share).
#   at rest      the carry: on the right shoulder (the hand in front of it, the head behind: CARRY_SHOULDER), or the
#                brain's own hanging arm ("low": the sword);
#   on guard     a block (or a guard): the haft across the chest in both hands (BLOCK_BAR), or the blade upright before
#                the body (BLOCK_BLADE), eased in and out at KEY_BLEND_RATE;
#   a swing      (a weapon arc) the windup draws the weapon back to its load (LOAD_*: over the shoulder the stroke comes
#                from, or over the head for a blow from above) from wherever the arm was (a combo's last follow-through,
#                the carry), the body coiling with it; over the windup's last LOAD_RELEASE the keyed pose gives way,
#                accelerating, to the tested swing's start, and the lead hand slides from the load's place to the
#                strike's; ACTIVE is the tested swing exactly (tip matching on the part of the weapon ahead of the
#                fist); in the recovery the follow-through runs on and the weapon settles into the carry;
#   the chop     (P64c: a line pulse with the weapon) CHOP_KEYS on the action's clock, the hands sliding the same way;
#   otherwise    (a cast, a stomp, a roar, a grab) the key lets go at KEY_BLEND_RATE and the brain's arms show.
# The off hand joins the haft through the windup of a two-handed swing (WeaponGrip.two_handed_in) and on a bar guard,
# and lets go as the recovery settles into a one-handed carry. The hips and the shoulders turn into the swing by the
# grip's twist gain (the brain's twist x it; the hips WeaponGrip.HIP_SHARE of it, the feet kept). All of it is the
# presentation of the same tested swing: no hit, length or timing changes.

# --------------------------------------------------------------------------- W2: the swing's body
# The tested swing pivots at the stylized shoulder with the arm at full stretch; a person makes the same arc of the
# weapon's head with the elbow bent and leading at the start, the arm reaching out only through the strike, the wrist
# whipping the head through, the weight moving into the blow and the follow-through wrapping across the body. On the
# tested swing (ACTIVE, and the windup's release onto its start) the weapon fist is drawn at SWING_EXT of the reach tip
# matching gives (along the arc's progress: bent at the start and the end, full through SWING_STRIKE) and led by
# SWING_LEAD_DEG along the arc's travel (the hand ahead of the head at the start, behind it after the strike), the weapon
# still aimed at the tested tip - by no more than keeps the drawn weapon within SWING_MAX_ANGLE_DEG of the tested
# direction and its outer half within SWING_FILL of the capsule's radius (never worse than tip matching's own grip): a
# bisection toward tip matching's grip finds the least it must give up. With both hands on the haft the rear hand's
# place must be within the off arm's reach too (the same search). The hips carry the weight back over the windup and
# into the blow through the strike (SWING_SHIFT_M, sinking SWING_SINK_M; the feet stay planted) and the spine bends a
# little into a low sweep (SWING_LEAN_DEG). The recovery follows through (FOLLOW_*): the arc carried on past its end, the
# elbow folding, before the weapon settles into its carry. Presentation only: the hit, its timing and the tested
# geometry are the simulation's and do not change.
const SWING_EXT := {"start": 0.78, "end": 0.76}
const SWING_LEAD_DEG := {"start": 24.0, "end": -14.0}
const SWING_STRIKE := [0.32, 0.62]
const SWING_MAX_ANGLE_DEG := 12.0
const SWING_FILL := 0.85
const SWING_SEARCH := 6
const SWING_SHIFT_M := 0.09
const SWING_BACK_SHARE := 0.45
const SWING_SINK_M := 0.05
const SWING_LEAN_DEG := 6.0
## The follow-through: the arc carried on past its end by this share of its sweep (the hand) and more (the weapon),
## the fist drawn in to FOLLOW_EXT of the reach, over the recovery's first part; then the carry takes it.
const FOLLOW_HAND := 0.22
const FOLLOW_WEAPON := 0.45
const FOLLOW_MAX_YAW_DEG := 115.0
const FOLLOW_EXT := 0.62
## The follow-through rises as it wraps (degrees at the weapon's share; the hand half of it).
const FOLLOW_RISE_DEG := 35.0
const FOLLOW_SETTLE := [0.35, 1.0]
## The off arm's reach on a haft, as a share of its palm's reach (the rear hand kept on in a sweep).
const OFF_HAFT_REACH := 0.97
## The weight's shift this frame (Body space, stage-1 metres) and the last shaping's numbers (tests).
var _shift_now := Vector3.ZERO
var _lean_toward := Vector3.ZERO
var _w_follow := 0.0
var swing_shape := {}


## The shaping's extension (a share of tip matching's reach) and lead (degrees along the travel) at the arc's progress
## `s` (0 the start, 1 the end).
static func swing_profile(s: float) -> Vector2:
	var rise := smoothstep(0.0, float(SWING_STRIKE[0]), s)
	var fall := smoothstep(float(SWING_STRIKE[1]), 1.0, s)
	var ext := lerpf(lerpf(float(SWING_EXT.start), 1.0, rise), float(SWING_EXT.end), fall)
	var lead := float(SWING_LEAD_DEG.start) * (1.0 - rise) + float(SWING_LEAD_DEG.end) * fall
	return Vector2(ext, lead)


## The arc's progress drawn now: the windup's release aims at its start, ACTIVE runs it, past it the end.
static func _arc_progress(s: Dictionary) -> float:
	match int(s.get("phase", 0)):
		ActionDef.Phase.ACTIVE:
			return clampf(float(s.get("phase_fraction", 0.0)), 0.0, 1.0)
		ActionDef.Phase.RECOVERY:
			return 1.0
	return 0.0


## The arc's direction at progress `p` (Body space; the stage's pitch offset included).
static func _arc_dir(act: ActionDef, p: float, offset_deg: float, to_body: Transform3D) -> Vector3:
	var a := AttackGeometry.arc_point(act, clampf(p, 0.0, 1.0))
	return (to_body.basis * AttackGeometry.local_direction(a.x, clampf(a.y + offset_deg, -AttackGeometry.MAX_PITCH_DEG,
		AttackGeometry.MAX_PITCH_DEG))).normalized()


## W2: on a sweep's tested swing (ACTIVE, the windup's release; not a blow from above) the body's turn follows the arc itself, not the brain's
## smoothed twist (which lags a fast stroke by a good part of it): the brain's arithmetic (-0.3 x the arm's yaw, x the
## grip's gain) at the arc's progress TWIST_LEAD ahead of the weapon - the hips and the shoulders lead the arm.
const TWIST_LEAD := 0.15
## Both hands on a haft: the shoulders stay this much closed (turned toward the weapon side) through the stroke, so the
## rear arm reaches across to the haft and the lead arm need not stretch (a batter's or a woodcutter's leading shoulder).
const TWO_CLOSE_DEG := 12.0
const TWIST_ARC_RATE := 14.0
var _w_twist := 0.0
## The turn this frame beyond the brain's (radians; _body_share may take some of it back).
var _twist_extra := 0.0


func _swing_twist(s: Dictionary, brain: float, delta: float) -> float:
	var a: ActionDef = s.get("action")
	var phase := int(s.get("phase", 0))
	var drawn := a != null and not a.arc.is_empty() and float(a.arc.get("pitch_start_deg", 0.0)) < OVERHEAD_PITCH \
		and (phase == ActionDef.Phase.ACTIVE
		or (phase == ActionDef.Phase.WINDUP and float(s.get("phase_fraction", 0.0)) >= LOAD_SHARE))
	_w_twist = move_toward(_w_twist, 1.0 if drawn else 0.0, delta * TWIST_ARC_RATE)
	if _w_twist <= 0.0 or a == null or a.arc.is_empty():
		return brain
	var yaw := AttackGeometry.arc_point(a, minf(_arc_progress(s) + TWIST_LEAD, 1.0)).x
	var close := deg_to_rad(TWO_CLOSE_DEG) if grip().two_handed_in(a.kind) else 0.0
	return lerpf(brain, (-deg_to_rad(yaw) * 0.3 * grip().sweep_twist_gain() - close) * _w_live, _w_twist)


## Tip matching's swing `m` drawn as a person swings it (see the section's notes): returns `m` with its "grip",
## "weapon_dir" and "hand_dir" moved.
func _shape_swing(s: Dictionary, act: ActionDef, sh: Vector3, m: Dictionary, pivot: Vector3, dir: Vector3,
		to_body: Transform3D, arm_m: float, weapon_m: float, radius_m: float) -> Dictionary:
	var p := _arc_progress(s)
	var prof := swing_profile(p)
	var offset := float(s.get("arc_pitch_offset_deg", 0.0))
	var d0 := _arc_dir(act, p - 0.03 if p >= 0.97 else p, offset, to_body)
	var d1 := _arc_dir(act, p if p >= 0.97 else p + 0.03, offset, to_body)
	var travel := d1 - d0
	var seg := TipMatching.tested_segment(pivot, dir, arm_m, weapon_m)
	var tip: Vector3 = m.tip
	var g0: Vector3 = m.grip
	var r0 := sh.distance_to(g0)
	var u0 := (g0 - sh) / maxf(r0, 1e-6)
	var axis := u0.cross(travel)
	var dev0 := TipMatching.outer_half_deviation(g0, m.weapon_dir, weapon_m, seg[0], seg[1])
	var ang0 := TipMatching.angle_deg(m.weapon_dir, dir)
	var max_ang := maxf(SWING_MAX_ANGLE_DEG, ang0)
	var max_dev := maxf(SWING_FILL * radius_m, dev0)
	var two := two_w > 0.0
	var sh_l := _to_body(get_skeleton().get_bone_global_pose(_bi.upperarm_l).origin) if two else Vector3.ZERO
	var reach_l := tm.palm_reach("l") * OFF_HAFT_REACH
	var off_back := FIST_GAP_M if two else 0.0
	var check := func(g: Vector3, w: Vector3) -> bool:
		return TipMatching.angle_deg(w, dir) <= max_ang + 1e-3 \
			and TipMatching.outer_half_deviation(g, w, weapon_m, seg[0], seg[1]) <= max_dev + 1e-4
	var try := func(b: float) -> Dictionary:
		var ext := lerpf(prof.x, 1.0, b)
		var lead := deg_to_rad(lerpf(prof.y, 0.0, b))
		var u := u0.rotated(axis.normalized(), lead) if axis.length_squared() > 1e-10 else u0
		var g := sh + u * r0 * ext
		var w := (tip - g).normalized()
		var ok: bool = check.call(g, w)
		var off_short := 0.0
		if two and ok:
			# (the rear hand's place brought within the off arm's reach: the hands come in toward it, the head re-aimed -
			# as far as the tested swing allows)
			var hp := g - w * off_back
			var gap := sh_l.distance_to(hp) - reach_l
			if gap > 0.0:
				var pull := (sh_l - hp).normalized() * gap
				var lo := 0.0
				var hi := 1.0
				if not check.call(g + pull, (tip - g - pull).normalized()):
					for i in SWING_SEARCH:
						var mid := (lo + hi) * 0.5
						if check.call(g + pull * mid, (tip - g - pull * mid).normalized()):
							lo = mid
						else:
							hi = mid
					hi = lo
				g += pull * hi
				w = (tip - g).normalized()
				off_short = maxf(0.0, sh_l.distance_to(g - w * off_back) - reach_l)
		return {"grip": g, "weapon_dir": w, "ok": ok, "off_short": off_short}
	var best: Dictionary = try.call(0.0)
	var b_used := 0.0
	if not bool(best.ok):
		var lo := 0.0
		var hi := 1.0
		best = try.call(1.0)
		b_used = 1.0
		for i in SWING_SEARCH:
			var mid := (lo + hi) * 0.5
			var t: Dictionary = try.call(mid)
			if bool(t.ok):
				hi = mid
				best = t
				b_used = mid
			else:
				lo = mid
	var out := m.duplicate()
	out["grip"] = best.grip
	out["weapon_dir"] = best.weapon_dir
	out["hand_dir"] = TipMatching.hand_axis(best.weapon_dir, (best.grip - sh).normalized())
	swing_shape = {"p": p, "b": b_used, "ext": lerpf(prof.x, 1.0, b_used), "off_short": float(best.off_short)}
	return out


## The share of this frame's weight shift and the spine's lean (a sweep's, or a blow's from above) the tested swing allows: on its drawn part (ACTIVE, the
## windup's release) the shoulder they carry must not take tip matching's weapon further than SWING_MAX_ANGLE_DEG off the
## tested direction nor its outer half past SWING_FILL of the capsule (never worse than without them); a bisection.
func _body_share(sk: Skeleton3D, s: Dictionary, sh: Vector3, dir: Vector3, actor: Node, k: float, to_body: Transform3D) -> float:
	var phase := int(s.get("phase", 0))
	if not (phase == ActionDef.Phase.ACTIVE or (phase == ActionDef.Phase.WINDUP and float(s.get("phase_fraction", 0.0)) >= LOAD_SHARE)):
		return 1.0
	var pivot := to_body * (_prop(actor, "weapon_pivot", Vector3(0.82, 2.9, 0.0) * k) as Vector3)
	var arm_m := float(_prop(actor, "arm_length", 1.5 * k)) / k
	var weapon_m := float(_prop(actor, "weapon_length", 1.85 * k)) / k * (1.0 - grip_main)
	var radius_m := float(_prop(actor, "weapon_radius", 0.45 * k)) / k
	var seg := TipMatching.tested_segment(pivot, dir, arm_m, weapon_m)
	var spine := _to_body(sk.get_bone_global_pose(_bi.spine_01).origin)
	# (the lean as _bend_spine turns it: toward _lean_toward, or forward about the body's side axis)
	var lean_axis := Vector3.UP.cross(_lean_toward).normalized() if _lean_toward != Vector3.ZERO else Vector3.LEFT
	var pc := _to_body(sk.get_bone_global_pose(_bi.pelvis).origin)
	var sh0 := pc + (sh - pc).rotated(Vector3.UP, -_twist_extra)
	var at := func(t: float) -> Array:
		var p := pc + (sh0 - pc).rotated(Vector3.UP, _twist_extra * t) + _shift_now * t
		if absf(_lean_now) > 1e-3:
			var c := spine + _shift_now * t
			p = c + (p - c).rotated(lean_axis, deg_to_rad(_lean_now) * t)
		var m := tm.match_swing_at(p, pivot, dir, arm_m, weapon_m, "r")
		return [TipMatching.angle_deg(m.weapon_dir, dir), TipMatching.outer_half_deviation(m.grip, m.weapon_dir, weapon_m, seg[0], seg[1])]
	var base: Array = at.call(0.0)
	var max_ang := maxf(SWING_MAX_ANGLE_DEG, float(base[0]))
	var max_dev := maxf(SWING_FILL * radius_m, float(base[1]))
	var ok := func(t: float) -> bool:
		var r: Array = at.call(t)
		return float(r[0]) <= max_ang + 1e-3 and float(r[1]) <= max_dev + 1e-4
	if ok.call(1.0):
		return 1.0
	var lo := 0.0
	var hi := 1.0
	for i in SWING_SEARCH:
		var mid := (lo + hi) * 0.5
		if ok.call(mid):
			lo = mid
		else:
			hi = mid
	return lo


## Moves the pelvis by `shift` (Body space), the feet kept where they stand.
func _shift_pelvis(sk: Skeleton3D, shift: Vector3) -> void:
	var feet := {}
	for side: String in ["l", "r"]:
		feet[side] = sk.get_bone_global_pose(_bi["foot_" + side])
	var ip: int = _bi.pelvis
	var gp := sk.get_bone_global_pose(ip)
	gp.origin += _to_skel_vec(shift)
	sk.set_bone_global_pose(ip, gp)
	for side: String in ["l", "r"]:
		_keep_foot(sk, side, feet[side])


## The weight's way through a swing at `phase` / `f`: SWING_BACK_SHARE onto the side the windup draws the weapon to,
## 1 with the weapon through the strike, back to the stance over the recovery.
static func swing_weight(phase: int, f: float) -> float:
	match phase:
		ActionDef.Phase.WINDUP:
			return SWING_BACK_SHARE * smoothstep(0.0, LOAD_SHARE, f)
		ActionDef.Phase.ACTIVE:
			return lerpf(SWING_BACK_SHARE, 1.0, smoothstep(0.0, 0.5, f))
		ActionDef.Phase.RECOVERY:
			return 1.0 - smoothstep(0.2, 0.9, f)
	return 0.0


## The follow-through's key at the recovery's `f` (Body space, from the right shoulder `sh`): the arc carried on past
## its end, the hand by FOLLOW_HAND of the sweep, the weapon by FOLLOW_WEAPON, both rising (FOLLOW_RISE_DEG), the fist
## drawn in.
func _follow_key(act: ActionDef, sh: Vector3, f: float, offset_deg: float, to_body: Transform3D, edge: Vector3) -> Dictionary:
	var arc := act.arc
	var e := smoothstep(0.0, 0.6, f)
	var ys := float(arc.get("yaw_start_deg", 0.0))
	var ye := float(arc.get("yaw_end_deg", 0.0))
	var p1 := AttackGeometry.arc_point(act, 1.0)
	var p0 := AttackGeometry.arc_point(act, 0.9)
	var sweep := ye - ys
	var pitch_rate := (p1.y - p0.y) / 0.1
	var at := func(share: float) -> Vector3:
		var yaw := clampf(ye + sweep * share * e, -FOLLOW_MAX_YAW_DEG, FOLLOW_MAX_YAW_DEG)
		var pitch := clampf(p1.y + offset_deg + (pitch_rate * share * 0.5 + FOLLOW_RISE_DEG * share / FOLLOW_WEAPON) * e,
			-75.0, 75.0)
		return (to_body.basis * AttackGeometry.local_direction(yaw, pitch)).normalized()
	var hand: Vector3 = at.call(FOLLOW_HAND)
	var weapon: Vector3 = at.call(FOLLOW_WEAPON)
	var ext := lerpf(float(SWING_EXT.end), FOLLOW_EXT, e)
	return {"fist": sh + hand * tm.grip_reach("r") * ext, "weapon": weapon, "hand": hand, "edge": edge}


## The keyed poses: "fist" from the right shoulder's joint (stage-1 metres), "weapon", "hand" and "edge" directions,
## all in the chest's frame (Body space turned by the body's twist). The carry's fist rises by the haft's radius.
const CARRY_SHOULDER := {"fist": Vector3(-0.08, -0.19, -0.38), "weapon": Vector3(0.1, 0.55, 0.83),
	"hand": Vector3(0.0, -0.1, -1.0), "edge": Vector3(1.0, 0.0, 0.0)}
const CARRY_UPRIGHT := {"fist": Vector3(0.2, -0.6, -0.32), "weapon": Vector3(0.22, 0.95, -0.05),
	"hand": Vector3(0.0, 0.0, -1.0), "edge": Vector3(1.0, 0.0, 0.0)}
## The worn weapon (the fists): its far end this far past the fist's centre along the forearm, its girth this share of
## the record's, and the reach tip matching aims it by (stage-1 metres: the knuckles' block ahead of the fist).
const WORN_PAST_FIST_M := 0.1
const WORN_GIRTH := 0.62
const WORN_REACH_M := 0.12
const BLOCK_BAR := {"fist": Vector3(0.06, -0.42, -0.6), "weapon": Vector3(1.0, 0.3, -0.12),
	"hand": Vector3(0.0, 0.0, -1.0), "edge": Vector3(0.0, 0.0, -1.0)}
## A long haft or a trunk is held more upright across the body on guard.
const BLOCK_BAR_LONG := {"fist": Vector3(0.0, -0.3, -0.55), "weapon": Vector3(0.62, 0.78, -0.08),
	"hand": Vector3(0.0, 0.0, -1.0), "edge": Vector3(0.0, 0.0, -1.0)}
const BLOCK_BLADE := {"fist": Vector3(-0.17, -0.4, -0.52), "weapon": Vector3(-0.3, 0.9, -0.3),
	"hand": Vector3(0.0, 0.3, -1.0), "edge": Vector3(0.0, 0.0, -1.0)}
## W2: the fists' guard (a boxer's high guard): each fist before its cheek, a little in from the shoulder, the
## forearm upright and the elbow down over the ribs; the knuckles up and forward, the fist's grip line upright. The off
## fist mirrors it (FREE_GUARD_FIST, from the left shoulder).
const GUARD_FIST := {"fist": Vector3(-0.14, 0.13, -0.42), "weapon": Vector3(0.15, 0.9, -0.4),
	"hand": Vector3(-0.1, 0.6, -0.8), "edge": Vector3(0.0, 0.0, -1.0)}
## The elbows' pole on the fists' guard (Body space, the right arm's; the left mirrors it), and its weight now.
const GUARD_POLE := Vector3(0.25, -1.0, 0.2)
var guard_pole_w := 0.0
const FREE_GUARD_FIST := {"palm": Vector3(0.15, 0.18, -0.4), "hand": Vector3(0.1, 0.65, -0.75)}
const LOAD_OVERHEAD := {"fist": Vector3(-0.24, 0.82, 0.14), "weapon": Vector3(0.02, -0.42, 0.9),
	"hand": Vector3(0.0, 1.0, 0.1), "edge": Vector3(1.0, 0.0, 0.0)}
const LOAD_RIGHT := {"fist": Vector3(0.04, -0.02, 0.1), "weapon": Vector3(0.3, 0.76, 0.58),
	"hand": Vector3(0.1, 0.9, -0.3), "edge": Vector3(0.0, -1.0, 0.0)}
const LOAD_LEFT := {"fist": Vector3(-0.7, -0.04, -0.12), "weapon": Vector3(-0.32, 0.76, 0.56),
	"hand": Vector3(-0.5, 0.8, -0.2), "edge": Vector3(0.0, 1.0, 0.0)}
## The stroke's edge: from the right, from the left, from above (Body space).
const EDGE_FROM_RIGHT := Vector3.DOWN
const EDGE_FROM_LEFT := Vector3.UP
const EDGE_FROM_ABOVE := Vector3.RIGHT
## A blow whose arc starts this high (degrees of pitch) comes from above: its load is over the head.
const OVERHEAD_PITCH := 40.0
## The windup's share spent drawing the weapon to its load; the rest releases it into the tested swing.
const LOAD_SHARE := 0.75
## The carry's key settles at this share of KEY_BLEND_RATE (taking up the weapon, putting it down).
const CARRY_BLEND_SHARE := 0.5
## W1: the off hand lets go of a haft beyond its reach over this shortfall (stage-1 metres) at this rate (1 / s), and
## `off_hold` is its hold on the haft this frame (two_w less what it let go of).
const OFF_LET_GO_M := 0.12
const OFF_REACH_RATE := 10.0
var off_hold := 0.0
var _off_reach := 1.0
## The two fists on one haft never closer than this (stage-1 metres between their centres: a fist's breadth).
const FIST_GAP_M := WeaponGrip.FIST_GAP_M
## The body's bend into a blow from above at its strike (degrees forward) and back at its load.
const OVERHEAD_LEAN_DEG := 12.0
const OVERHEAD_ARCH_DEG := -5.0
## Swing 2: a heavy's windup reaches its load by HEAVY_LOAD_AT of it and holds it to LOAD_SHARE, the weapon coiling
## HEAVY_COIL_DEG deeper meanwhile (over the shoulder for a blow from above, round toward the back for one from the side)
## and the body arching back HEAVY_ARCH_DEG at its load. Presentation only (the windup's length is the action's).
const HEAVY_LOAD_AT := 0.5
const HEAVY_COIL_DEG := 16.0
const HEAVY_ARCH_DEG := -9.0


## Swing 2: the load `k` (Body space, from the right shoulder `sh`) coiled `deg` deeper: turned about the chest's side axis
## (a blow from above: the weapon further down the back) or its up axis (from the side: further round toward the back).
static func _coil_key(k: Dictionary, sh: Vector3, chest: Basis, overhead: bool, from_left: bool, deg: float) -> Dictionary:
	if absf(deg) < 1e-4:
		return k
	var axis := (chest * (Vector3.RIGHT if overhead else Vector3.UP)).normalized()
	var r := Basis(axis, deg_to_rad(deg if overhead or from_left else -deg))
	return {"fist": sh + r * ((k.fist as Vector3) - sh), "weapon": (r * (k.weapon as Vector3)).normalized(),
		"hand": (r * (k.hand as Vector3)).normalized(), "edge": (r * (k.get("edge", Vector3.UP) as Vector3)).normalized()}

## Where the weapon fist holds the weapon now (a share of its length from the butt) and the off fist (when on it).
var grip_main := 0.0
var _off_share := 0.0
var _key: Dictionary = {}
var _grip: WeaponGrip = null
var _grip_id := "-"
var _key_action: ActionDef = null
var _key_phase := -1
## The weapon arm's pose last frame (the fist from the shoulder, the weapon's and the hand's directions; Body space),
## the windup's start (a snapshot of it), and the hand's share then.
var _last_pose := {"fist": Vector3(0.0, -0.8, -0.1), "weapon": Vector3.FORWARD, "hand": Vector3.DOWN, "edge": Vector3.UP}
var _snap: Dictionary = {}
var _snap_main := 0.0
var _snap_two := 0.0
var _lean_now := 0.0
var _edge_want := Vector3.UP


## The length (stage-1 metres) the player's weapon has where it fits: its record's for one that grows with the giant;
## a fixed-size one (an uprooted oak: scales_with_growth false, its length the world's) is its record's length at the
## body's scale of its required stage, so it fits there and only grows small for a bigger giant (it was read as past
## its fit at every stage above 1, and held at its butt in one hand).
func _fit_length_m(actor: Object) -> float:
	var g := grip()
	var w: Variant = _prop(actor, "weapon", {})
	var rec: Dictionary = w if typeof(w) == TYPE_DICTIONARY else {}
	if rec.is_empty() or bool(rec.get("scales_with_growth", true)):
		return g.length_m
	var stage := int(rec.get("required_stage", 1))
	if stage != _fit_stage:
		_fit_stage = stage
		var prof := PlayerGrowth.find_profile(GameData.records_of_type("growth_profile"), stage)
		_fit_k = PlayerGrowth.body_scale_for(prof) if not prof.is_empty() else 1.0
	return g.length_m / maxf(_fit_k, 0.01)


var _fit_stage := -1
var _fit_k := 1.0


## The grip of the weapon the actor holds now (cached by the weapon's id).
func grip() -> WeaponGrip:
	var w: Variant = _prop(rig.actor if rig != null else null, "weapon", {})
	var rec: Dictionary = w if typeof(w) == TYPE_DICTIONARY else {}
	var id := str(rec.get("id", ""))
	if _grip == null or id != _grip_id:
		_grip = WeaponGrip.of(rec)
		_grip_id = id
	return _grip


## The weapon arm's keyed pose, its weight, the hands' places on the weapon and the off hand's weight this frame (see
## the section's notes). `sh` is the right shoulder's joint and `twist` the body's turn (Body space).
func _grip_state(s: Dictionary, sh: Vector3, twist: float, delta: float) -> void:
	var g := grip()
	var a: ActionDef = s.get("action")
	var phase := int(s.get("phase", ActionDef.Phase.NONE))
	var f := clampf(float(s.get("phase_fraction", 0.0)), 0.0, 1.0)
	var dead := bool(s.get("dead", false))
	var override := typeof(s.get("pose_override")) == TYPE_DICTIONARY
	var state := int(s.get("state", 0))
	var chest := Basis(Vector3.UP, twist)
	var rest := _carry_key(g, sh) if not _view_close() else {}
	var ease := 1.0 - exp(-KEY_BLEND_RATE * delta)
	_lean_now = 0.0
	_lean_toward = Vector3.ZERO
	if a != null:
		guard_pole_w = move_toward(guard_pole_w, 0.0, delta * KEY_BLEND_RATE)
	_shift_now = Vector3.ZERO
	if a != null and not dead and not override and (a.hit_shape == "weapon_arc" or _is_chop(a)):
		if a != _key_action or (phase == ActionDef.Phase.WINDUP and _key_phase != ActionDef.Phase.WINDUP):
			_snap = _last_pose.duplicate()
			_snap["fist"] = sh + (_last_pose.fist as Vector3)
			_snap_main = grip_main
			_snap_two = two_w
		_key_action = a
		_key_phase = phase
		var two := g.two_handed_in(a.kind)
		var m_load := g.main_at("load")
		var m_strike := g.main_at("strike")
		_off_share = g.off_at("strike")
		if _is_chop(a):
			var ck := chop_key(phase, f)
			var kd: Dictionary = ck[0]
			var to_body := (rig.transform * rig.body.transform).affine_inverse()
			var kf := (to_body.basis * (kd.fist as Vector3)).normalized()
			_key = {"fist": sh + kf * float(kd.share) * tm.palm_reach("r"), "weapon": (to_body.basis * (kd.weapon as Vector3)).normalized(),
				"hand": kf, "edge": (to_body.basis * (kd.edge as Vector3)).normalized()}
			_w_key = move_toward(_w_key, 1.0, delta * KEY_BLEND_RATE * 2.0) if phase != ActionDef.Phase.RECOVERY \
				else 1.0 - smoothstep(0.6, 1.0, f) * (0.0 if not rest.is_empty() else 1.0)
			if phase == ActionDef.Phase.RECOVERY and not rest.is_empty():
				_key = _mix_key(_key, rest, smoothstep(0.5, 1.0, f))
			_lean_now = float(kd.lean)
			two_w = float(ck[1]) if two else 0.0
			grip_main = lerpf(_snap_main, m_load, smoothstep(0.0, 0.6, f)) if phase == ActionDef.Phase.WINDUP \
				else (m_strike if phase == ActionDef.Phase.ACTIVE else lerpf(m_strike, g.main_at("rest"), smoothstep(0.5, 1.0, f)))
			_edge_want = _key.edge
			return
		var arc: Dictionary = a.arc
		var from_left := float(arc.get("yaw_start_deg", 0.0)) < float(arc.get("yaw_end_deg", 0.0))
		var overhead := float(arc.get("pitch_start_deg", 0.0)) >= OVERHEAD_PITCH
		var load := _chest_key(LOAD_OVERHEAD if overhead else (LOAD_LEFT if from_left else LOAD_RIGHT), sh, chest)
		_edge_want = chest * (EDGE_FROM_ABOVE if overhead else (EDGE_FROM_LEFT if from_left else EDGE_FROM_RIGHT))
		# W2: the weight onto the side the weapon is drawn back to, then carried with the weapon into the blow; the spine
		# bent toward a low sweep
		var tb := (rig.transform * rig.body.transform).affine_inverse()
		var at := _arc_dir(a, _arc_progress(s), float(s.get("arc_pitch_offset_deg", 0.0)), tb)
		var flat := Vector3(at.x, 0.0, at.z)
		var sw := swing_weight(phase, f)
		if flat.length_squared() > 1e-6:
			_shift_now = flat.normalized() * SWING_SHIFT_M * sw + Vector3.DOWN * SWING_SINK_M * sw
			if not overhead:
				_lean_now = SWING_LEAN_DEG * sw
				_lean_toward = flat.normalized()
		match phase:
			ActionDef.Phase.WINDUP:
				# Swing 2: a heavy reaches its load sooner (HEAVY_LOAD_AT) and holds it to LOAD_SHARE, coiling deeper
				# (HEAVY_COIL_DEG) as it holds, the body arched further back (HEAVY_ARCH_DEG); a light's is as it was
				var heavy := a.kind == "heavy"
				var load_at := HEAVY_LOAD_AT if heavy else LOAD_SHARE
				if f < load_at:
					var t := f / load_at
					var e := 1.0 - (1.0 - t) * (1.0 - t)
					_key = _mix_key(_snap, load, smoothstep(0.0, 1.0, e))
					_w_key = 1.0
					grip_main = lerpf(_snap_main, m_load, smoothstep(0.0, 1.0, e))
				elif f < LOAD_SHARE:
					_key = _coil_key(load, sh, chest, overhead, from_left, HEAVY_COIL_DEG * smoothstep(load_at, LOAD_SHARE, f))
					_w_key = 1.0
					grip_main = m_load
				else:
					var u := (f - LOAD_SHARE) / (1.0 - LOAD_SHARE)
					_key = _coil_key(load, sh, chest, overhead, from_left, HEAVY_COIL_DEG) if heavy else load
					_w_key = 1.0 - u * u   # the release accelerates into the tested swing
					grip_main = lerpf(m_load, m_strike, smoothstep(0.0, 1.0, u))
				two_w = maxf(_snap_two * (1.0 - smoothstep(0.0, 0.3, f)), smoothstep(0.0, 0.35, f) if two else 0.0)
				if overhead:
					_lean_now = (HEAVY_ARCH_DEG if heavy else OVERHEAD_ARCH_DEG) * smoothstep(0.2, 0.75, f)
			ActionDef.Phase.ACTIVE:
				_key = load
				_w_key = 0.0
				_w_follow = 0.0
				grip_main = m_strike
				two_w = 1.0 if two else 0.0
				if overhead:
					_lean_now = lerpf(OVERHEAD_ARCH_DEG, OVERHEAD_LEAN_DEG, smoothstep(0.0, 1.0, f))
			_:
				# W2: the follow-through carries the arc on, the elbow folding, then the carry takes the weapon
				var r := smoothstep(float(FOLLOW_SETTLE[0]), float(FOLLOW_SETTLE[1]), f)
				var ft := _follow_key(a, sh, f, float(s.get("arc_pitch_offset_deg", 0.0)), tb, _edge_want)
				# (both hands on a haft: eased in at half the rate, the rear arm keeping its grip as the lead folds)
				_w_follow = move_toward(_w_follow, 1.0, delta * ARC_BLEND_RATE * (0.5 if two else 1.0))
				_key = _mix_key(ft, rest, r) if not rest.is_empty() else ft
				_w_key = _w_follow if not rest.is_empty() else _w_follow * (1.0 - r)
				grip_main = lerpf(m_strike, g.main_at("rest"), r)
				two_w = (1.0 - smoothstep(0.45, 0.9, f)) if two else 0.0
				if overhead:
					_lean_now = OVERHEAD_LEAN_DEG * (1.0 - smoothstep(0.1, 0.8, f))
				if not rest.is_empty():
					_edge_want = (_edge_want as Vector3).slerp(rest.edge, r).normalized()
		return
	_key_action = null
	_key_phase = -1
	var blocking := (state == CombatController.State.BLOCKING or bool(s.get("guarding", false))) and not dead and not override \
		and a == null
	var guard_fists := false
	var want: Dictionary = {}
	var want_main := g.main_at("rest")
	var want_two := 0.0
	if blocking and g.block_style() != "":
		var long := g.shape in ["pine", "tree"]
		var bk: Dictionary = BLOCK_BLADE if g.block_style() == "blade" else (BLOCK_BAR_LONG if long else BLOCK_BAR)
		if g.block_style() == "fists":
			bk = GUARD_FIST
			guard_fists = true
		want = _chest_key(bk, sh, chest)
		want_main = g.main_at("block")
		if g.block_style() == "bar":
			want_two = 1.0
			_off_share = g.off_at("block")
	elif a == null and not dead and not override and not rest.is_empty():
		want = rest
	# (the guard comes up at KEY_BLEND_RATE; the carry settles at half of it, within the arms' ARM_STEP_DEG_S)
	var rate := KEY_BLEND_RATE * (1.0 if blocking else CARRY_BLEND_SHARE)
	guard_pole_w = move_toward(guard_pole_w, 1.0 if guard_fists else 0.0, delta * KEY_BLEND_RATE)
	if want.is_empty():
		# (into first person the carry goes at once: the view's cut hides the change, and the carried weapon would
		# stand in the view's lower corner meanwhile)
		_w_key = 0.0 if _first_person() and not blocking else move_toward(_w_key, 0.0, delta * rate)
		if _w_key > 0.0 and not _key.is_empty():
			_key = _mix_key(_key, _key, 0.0)
	else:
		_key = want if _key.is_empty() or _w_key <= 0.0 else _mix_key(_key, want, ease)
		_w_key = move_toward(_w_key, 1.0, delta * rate)
	if _key.is_empty():
		_w_key = 0.0
	if _first_person():
		want_main = 0.0   # (first person at rest: held at its butt, the weapon low at the view's right edge, as before)
	grip_main = lerpf(grip_main, want_main, ease)
	two_w = move_toward(two_w, want_two, delta * KEY_BLEND_RATE)
	_edge_want = _key.get("edge", Vector3.UP) if _w_key > 0.5 else Vector3.UP


## True while the camera is in first person or pressed close behind the head (its head hidden): a weapon carried on the
## shoulder would stand in the view there, so the brain's own arm holds it instead.
func _view_close() -> bool:
	if _first_person():
		return true
	var cam: Variant = _prop(rig.actor if rig != null else null, "camera_rig", null)
	return cam != null and is_instance_valid(cam) and "head_hidden" in cam and bool((cam as Object).get("head_hidden"))


func _first_person() -> bool:
	var cam: Variant = _prop(rig.actor if rig != null else null, "camera_rig", null)
	return cam != null and is_instance_valid(cam) and (cam as Object).has_method("is_first_person") \
		and bool((cam as Object).call("is_first_person"))


## The carry on the shoulder or stood up against it (WeaponGrip carry "shoulder", "upright"), its fist raised by the
## haft's radius; {} for the brain's own.
func _carry_key(g: WeaponGrip, sh: Vector3) -> Dictionary:
	if g.carry() != "shoulder" and g.carry() != "upright":
		return {}
	var key := _chest_key(CARRY_SHOULDER if g.carry() == "shoulder" else CARRY_UPRIGHT, sh, Basis.IDENTITY)
	key.fist = (key.fist as Vector3) + Vector3(0.0, g.haft_radius(), 0.0)
	return key


## A keyed pose (from the right shoulder, in the chest's frame) in Body space.
static func _chest_key(k: Dictionary, sh: Vector3, chest: Basis) -> Dictionary:
	return {"fist": sh + chest * (k.fist as Vector3), "weapon": (chest * (k.weapon as Vector3)).normalized(),
		"hand": (chest * (k.hand as Vector3)).normalized(), "edge": (chest * (k.edge as Vector3)).normalized()}


## Two keyed poses mixed by `t` (the fist along the line, the directions turned).
static func _mix_key(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	if a.is_empty():
		return b
	if b.is_empty():
		return a
	return {"fist": (a.fist as Vector3).lerp(b.fist, t), "weapon": _turn(a.weapon, b.weapon, t),
		"hand": _turn(a.hand, b.hand, t), "edge": _turn(a.get("edge", Vector3.UP), b.get("edge", Vector3.UP), t)}


## A direction turned toward another by `t` (a normalized lerp near parallel or opposite: no slerp's lost axis).
static func _turn(u: Vector3, v: Vector3, t: float) -> Vector3:
	var a := u.normalized()
	var b := v.normalized()
	var ang := a.angle_to(b)
	if ang < EDGE_LERP_RAD or ang > PI - 1e-2:
		var m := a.lerp(b, t)
		return m.normalized() if m.length_squared() > 1e-8 else (b if t > 0.5 else a)
	return a.slerp(b, t).normalized()


## The chop's key at `phase` / `f` ([key, the off hand's weight]): CHOP_KEYS mixed on the action's clock.
static func chop_key(phase: int, f: float) -> Array:
	var t := clampf(f, 0.0, 1.0)
	match phase:
		ActionDef.Phase.WINDUP:
			var e := 1.0 - (1.0 - t) * (1.0 - t)
			var k := _chop_mix(CHOP_KEYS.lift, CHOP_KEYS.raised, smoothstep(0.0, 1.0, e)) if t > 0.15 \
				else _chop_mix(CHOP_KEYS.settle, CHOP_KEYS.lift, t / 0.15)
			return [_chop_dirs(k), smoothstep(0.0, 0.3, t)]
		ActionDef.Phase.ACTIVE:
			var u := smoothstep(0.0, 0.45, t)
			var k2 := _chop_mix(CHOP_KEYS.raised, CHOP_KEYS.over, u * 2.0) if u < 0.5 \
				else _chop_mix(CHOP_KEYS.over, CHOP_KEYS.hit, u * 2.0 - 1.0)
			return [_chop_dirs(k2), 1.0]
		ActionDef.Phase.RECOVERY:
			return [_chop_dirs(_chop_mix(CHOP_KEYS.hit, CHOP_KEYS.settle, smoothstep(0.0, 0.8, t))), 1.0 - smoothstep(0.35, 0.9, t)]
	return [_chop_dirs(CHOP_KEYS.settle), 0.0]


static func _chop_mix(a: Array, b: Array, t: float) -> Array:
	var out: Array = []
	for i in a.size():
		out.append(lerpf(float(a[i]), float(b[i]), t))
	return out


## A chop key's directions (actor space: -Z the front): the fist and the haft in the body's middle plane, leaning in.
static func _chop_dirs(k: Array) -> Dictionary:
	var fe := deg_to_rad(float(k[0]))
	var we := deg_to_rad(float(k[3]))
	return {"fist": Vector3(float(k[1]), sin(fe), -cos(fe)).normalized(), "share": float(k[2]),
		"weapon": Vector3(-0.06, sin(we), -cos(we)).normalized(), "lean": float(k[4]), "edge": Vector3.RIGHT}


## The chop's key plays for a weapon's line pulse (P64c: the rival giants' and Harrok's chop) and, W1, for a giant's
## titan shock struck with the weapon (Orrik's chop into the ground: his arm hung by his side through it).
static func _is_chop(a: ActionDef) -> bool:
	return ActorRig.is_weapon_chop(a) or (a != null and a.hit_shape == "titan_shock" and a.uses_weapon)


## True while a keyed stroke or a tested swing moves the arms on the action's own clock (the chop's active phase, a
## two-handed swing's windup release and active phase): their arms are not held to ARM_STEP_DEG_S.
func _keyed_stroke() -> bool:
	var s := rig.rig_state()
	var a: ActionDef = s.get("action")
	if a == null:
		return false
	var phase := int(s.get("phase", 0))
	if _is_chop(a):
		return _w_key > 0.0 and phase == ActionDef.Phase.ACTIVE
	return a.hit_shape == "weapon_arc" and (phase == ActionDef.Phase.ACTIVE or (phase == ActionDef.Phase.WINDUP
		and float(s.get("phase_fraction", 0.0)) >= LOAD_SHARE))


## Bends the spine forward (+) or back (-) by `ang` radians over its three bones, about the body's own side axis (W2:
## or toward `toward`, a level direction in Body space).
func _bend_spine(sk: Skeleton3D, ang: float, toward := Vector3.ZERO) -> void:
	var axis := _to_skel_dir(Vector3.RIGHT)
	var a := -ang
	if toward.length_squared() > 1e-6:
		axis = _to_skel_dir(Vector3.UP.cross(toward.normalized()))
		a = ang
	for b: String in SPINE:
		var i: int = _bi[b]
		var gp := sk.get_bone_global_pose(i)
		gp.basis = Basis(axis, a / float(SPINE.size())) * gp.basis
		sk.set_bone_global_pose(i, gp)


# --------------------------------------------------------------------------- C3b: the stamp's legs (decision C3b-1)
# A stamp or a stomp (PlayerAttack.stamp_state: the point the foot comes down on, the foot) is keyed on the action's
# clock over the clip's stance, every length in Body space (stage-1 metres):
#   windup    to DRIVE_FROM of it the foot lifts (STAMP_LIFT of the leg: the stomp's higher) and swings forward to hang
#             COCK_SHARE of the way to the point, the knee up, the pelvis rising a little; then it is driven down onto
#             the point, accelerating (the square of the clock), the pelvis following it (PELVIS_SHARE of the foot's
#             way, at most PELVIS_MAX) and dropping (STAMP_DROP, and what the standing leg needs to keep its foot),
#             the spine bent over it (LEAN_DEG; the stomp more);
#   active    planted as the blow lands (the pulse strikes on its first tick), the body sinking into it (IMPACT_SINK);
#   recovery  held planted for HOLD_SHARE of it, then the foot comes back to its place with a small lift and the
#             pelvis rises back.
# The standing foot never moves (a two-bone solve of its leg); the stamping foot keeps the clip's foot's turn (flat on
# the ground). Ended early (a cancel), the offsets ease out at STAMP_RELEASE_RATE. Presentation only.
const STAMP_LIFT := {"light": 0.34, "heavy": 0.56}
const STAMP_COCK_SHARE := 0.45
const STAMP_PELVIS_SHARE := 0.45
const STAMP_PELVIS_MAX := 0.8
const STAMP_RISE := 0.04
const STAMP_DROP := {"light": 0.08, "heavy": 0.16}
const STAMP_LEAN_DEG := {"light": 10.0, "heavy": 16.0}
const STAMP_HOLD_SHARE := 0.4
const STAMP_DRIVE_FROM := 0.62
const STAMP_IMPACT_SINK := 0.35
const STAMP_RELEASE_RATE := 10.0
## The share of a leg's length the solve may stretch it to (the knee never locks straight).
const STAMP_LEG_USE := 0.985

## The stamp now (tests, the film): {"w" (1 while one runs, easing out after), "foot", "ankle" (Body space, the
## stamping foot's target), "point" (Body space, the ground point), "pelvis" (Body-space shift)}.
var stamp := {"w": 0.0}
var _st_foot_off := Vector3.ZERO
var _st_pelvis := Vector3.ZERO
var _st_lean := 0.0
var _st_side := "r"


func _stamp_legs(sk: Skeleton3D, s: Dictionary, actor: Node, to_body: Transform3D, delta: float) -> void:
	var att: Variant = _prop(actor, "attack", null)
	var st: Dictionary = (att as Object).call("stamp_state") if att != null and (att as Object).has_method("stamp_state") else {}
	var a: ActionDef = s.get("action")
	var feet := {}
	for side: String in ["l", "r"]:
		feet[side] = sk.get_bone_global_pose(_bi["foot_" + side])
	if st.is_empty() or a == null or bool(s.get("dead", false)):
		# no stamp (or one ended early): what is left of the last one eases out
		var ease := exp(-STAMP_RELEASE_RATE * delta)
		_st_foot_off *= ease
		_st_pelvis *= ease
		_st_lean *= ease
		if _st_foot_off.length() + _st_pelvis.length() < 1e-4 and absf(_st_lean) < 1e-3:
			stamp = {"w": 0.0}
			return
		stamp["w"] = float(stamp.get("w", 0.0)) * ease
		_apply_stamp(sk, feet, _st_side, (_to_body(feet[_st_side].origin) as Vector3) + _st_foot_off, _st_pelvis, _st_lean)
		return
	var kind := "heavy" if a.kind == "heavy" else "light"
	var side := str(st.get("foot", "r"))
	_st_side = side
	var phase := int(s.get("phase", ActionDef.Phase.NONE))
	var f := clampf(float(s.get("phase_fraction", 0.0)), 0.0, 1.0)
	var p0: Vector3 = _to_body(feet[side].origin)       # the stance's ankle (planted)
	var other := "l" if side == "r" else "r"
	var ground := to_body * (actor as Node3D).to_local(st.point as Vector3)
	var g0 := to_body * Vector3.ZERO
	var ankle_h := p0.y - g0.y
	var target := Vector3(ground.x, ground.y + ankle_h, ground.z)
	var lens: Array = _leg_len[side]
	var leg := float(lens[0]) + float(lens[1])
	var lift := float(STAMP_LIFT[kind]) * leg
	var cock := p0.lerp(target, STAMP_COCK_SHARE) + Vector3.UP * lift
	var ankle := p0
	var envelope := 0.0   # the pelvis's and the spine's share (0 at the stance, 1 at the strike)
	var rise := 0.0
	match phase:
		ActionDef.Phase.WINDUP:
			if f < STAMP_DRIVE_FROM:
				var w := f / STAMP_DRIVE_FROM
				var u := smoothstep(0.0, 1.0, w)
				ankle = Vector3(lerpf(p0.x, cock.x, u), p0.y + lift * (1.0 - (1.0 - w) * (1.0 - w)), lerpf(p0.z, cock.z, u))
				envelope = 0.35 * u
				rise = STAMP_RISE * u
			else:
				var v := (f - STAMP_DRIVE_FROM) / (1.0 - STAMP_DRIVE_FROM)
				ankle = cock.lerp(target, v * v)
				envelope = lerpf(0.35, 1.0, v * v)
				rise = lerpf(STAMP_RISE, 0.0, v)
		ActionDef.Phase.ACTIVE:
			ankle = target   # (the foot lands as the action's blow begins: its pulse, the hit-stop, the camera's kick)
			envelope = 1.0 + STAMP_IMPACT_SINK * sin(PI * f)
		ActionDef.Phase.RECOVERY:
			if f < STAMP_HOLD_SHARE:
				ankle = target
				envelope = 1.0
			else:
				var t := (f - STAMP_HOLD_SHARE) / (1.0 - STAMP_HOLD_SHARE)
				var e := smoothstep(0.0, 1.0, t)
				ankle = target.lerp(p0, e) + Vector3.UP * (0.3 * lift * sin(PI * t))
				envelope = 1.0 - e
	var flat := Vector3(ankle.x - p0.x, 0.0, ankle.z - p0.z)
	var shift := (flat * STAMP_PELVIS_SHARE * envelope).limit_length(STAMP_PELVIS_MAX)
	shift.y = rise - float(STAMP_DROP[kind]) * envelope
	# the standing leg keeps its foot: the pelvis comes down as far as it needs
	var hip := _to_body(sk.get_bone_global_pose(_bi["thigh_" + other]).origin) + shift
	var stand: Vector3 = _to_body(feet[other].origin)
	var lo: Array = _leg_len[other]
	var use := (float(lo[0]) + float(lo[1])) * STAMP_LEG_USE
	var hz := Vector2(hip.x - stand.x, hip.z - stand.z).length()
	if hz < use:
		var need := hip.y - (stand.y + sqrt(use * use - hz * hz))
		if need > 0.0:
			shift.y -= need
	_st_foot_off = ankle - p0
	_st_pelvis = shift
	_st_lean = deg_to_rad(float(STAMP_LEAN_DEG[kind])) * envelope
	stamp = {"w": 1.0, "foot": side, "ankle": ankle, "point": ground, "pelvis": shift}
	_apply_stamp(sk, feet, side, ankle, shift, _st_lean)


## Puts the stamp's pose on the bones: the pelvis moved by `shift` (Body space), the spine bent by `lean`, the
## stamping foot's ankle on `ankle` (Body space, the clip's foot's turn kept) and the other foot where it stood.
func _apply_stamp(sk: Skeleton3D, feet: Dictionary, side: String, ankle: Vector3, shift: Vector3, lean: float) -> void:
	var ip: int = _bi.pelvis
	var gp := sk.get_bone_global_pose(ip)
	gp.origin += _to_skel_vec(shift)
	sk.set_bone_global_pose(ip, gp)
	if absf(lean) > 1e-4:
		_bend_spine(sk, lean)
	var other := "l" if side == "r" else "r"
	_keep_foot(sk, other, feet[other])
	_keep_foot(sk, side, Transform3D((feet[side] as Transform3D).basis, _to_skel(ankle)))


# --------------------------------------------------------------------------- C3b: the planted feet (decision C3b-3)
# While the legs walk, turn, stand or brace (SkinnedRig.legs_source), a foot the clips set down (its ankle within
# LOCK_ON_M of its standing height, Body space) is held on the ground where it landed - a two-bone solve of its leg to
# that world point - until the clips lift it past LOCK_OFF_M; the hold comes in at LOCK_IN_RATE and lets go at
# LOCK_OUT_RATE (the lift takes the foot back to the clip's), and lets go at once beyond LOCK_MAX_M of the clip's foot
# (a teleport, a shove). With the strides matched (SkinnedRig.walk_stride_m) what it corrects is small: what is left
# of the clips' slide at a turn, a start, a stop and a slow walk. Presentation only.
const LOCK_ON_M := 0.03
const LOCK_OFF_M := 0.06
const LOCK_IN_RATE := 30.0
const LOCK_OUT_RATE := 12.0
const LOCK_MAX_M := 0.45
const LOCK_LEGS := ["walking", "turning", "stance", "bracing"]

## The feet's holds now ("l" / "r" -> {"on", "w", "world"}; tests and the film).
var foot_lock := {"l": {"on": false, "w": 0.0, "world": Vector3.ZERO}, "r": {"on": false, "w": 0.0, "world": Vector3.ZERO}}
var _ankle_rest_y := {}


func _lock_feet(sk: Skeleton3D, actor: Node3D, to_body: Transform3D, delta: float) -> void:
	if actor == null or not rig.has_method("legs_source"):
		return
	var ok := str(rig.call("legs_source")) in LOCK_LEGS and float(stamp.get("w", 0.0)) <= 0.0 \
		and not bool(rig.rig_state().get("dead", false))
	var ground_y := (to_body * Vector3.ZERO).y
	var from_body := to_body.affine_inverse()
	for side: String in ["l", "r"]:
		var lk: Dictionary = foot_lock[side]
		if not ok and float(lk.w) <= 0.0:
			lk.on = false
			continue
		var fi: int = _bi["foot_" + side]
		if not _ankle_rest_y.has(side):
			_ankle_rest_y[side] = _to_body(sk.get_bone_global_rest(fi).origin).y
		var clip := sk.get_bone_global_pose(fi)
		var cb := _to_body(clip.origin)
		var h := cb.y - ground_y - float(_ankle_rest_y[side])
		if ok and h < LOCK_ON_M:
			if not bool(lk.on):
				lk.on = true
				lk.world = actor.to_global(from_body * cb)
		elif not ok or h > LOCK_OFF_M:
			lk.on = false
		var lb := to_body * actor.to_local(lk.world as Vector3)
		if bool(lk.on) and Vector2(lb.x - cb.x, lb.z - cb.z).length() > LOCK_MAX_M:
			lk.on = false
			lk.w = 0.0
		lk.w = move_toward(float(lk.w), 1.0 if bool(lk.on) else 0.0, delta * (LOCK_IN_RATE if bool(lk.on) else LOCK_OUT_RATE))
		if float(lk.w) <= 0.0:
			continue
		var t := Vector3(lerpf(cb.x, lb.x, float(lk.w)), cb.y, lerpf(cb.z, lb.z, float(lk.w)))
		_keep_foot(sk, side, Transform3D(clip.basis, _to_skel(t)))


# --------------------------------------------------------------------------- MOVE1: the feet on the ground
# The clips put the soles on a flat plane through the actor's origin; on a slope (most of the Old Kingdom) the foot
# facing uphill buried its toes in the ground with its heel in the air - the giant stood on tiptoe - and the downhill
# foot hung over it. While the legs walk, turn, stand or brace (LOCK_LEGS), each foot is fitted to the ground under it
# (two rays on the world layer, under its heel and under its toe: sole_points; a wall's or a cliff's hit ignored,
# FIT_MIN_UP): a foot on or near the ground (its lowest sole point within FIT_TURN_FADE_M of the clips' floor) turns
# with the ground (pitched by the two heights, so a crease between the flat and a slope is followed; rolled by the
# normals; at most FIT_MAX_DEG) under the clips' own heel strike and toe off, a lifted one keeps the clips' turn; then
# the ankle is set so the sole's lowest point stands as high over the ground under it as the clips' stood over their
# floor (at most FIT_MAX_M either way), never under it - the run's stance had pressed the sole 3-4 cm into the floor.
# The pelvis comes down as far as the lower planted foot needs (eased at FIT_PELVIS_RATE) and both legs are solved to
# their feet. Standing on flat ground it changes nothing. Presentation only.
const FIT_MAX_M := 0.45
const FIT_MAX_DEG := 30.0
const FIT_MIN_UP := 0.6
const FIT_TURN_FADE_M := Vector2(0.04, 0.22)
const FIT_PELVIS_RATE := 12.0
const FIT_RATE := 10.0
## Under these the ground counts as the actor's own plane (stage-1 metres; degrees), eased in up to twice them: the
## capsule's floor margin and a mesh's facets change nothing.
const FIT_DEAD_M := 0.015
const FIT_DEAD_DEG := 2.0
## The ray: from this far over the actor's origin down to this far under it (stage-1 metres, x k).
const FIT_RAY_UP_M := 1.2
const FIT_RAY_DOWN_M := 1.2

## The sole's heel and toe tip from the ankle and the ball, along the foot, at the bind pose's sole (stage-1 metres).
const SOLE_HEEL_M := 0.13
const SOLE_TOE_M := 0.14

## The fit now (tests, the film): {"w", "drop" (the pelvis, Body space), "l" / "r": {"dy" (the ground under the foot
## over the actor's plane, Body space), "deg" (the ground's slope there), "turn" (the share of it the foot takes)}}.
var ground_fit := {"w": 0.0, "drop": 0.0, "l": {"dy": 0.0, "deg": 0.0, "turn": 0.0}, "r": {"dy": 0.0, "deg": 0.0, "turn": 0.0}}
var _fit_drop := 0.0


## The sole's heel and toe tip of `side`'s foot as the bones hold it now (Body space): the bind pose's points under
## the ankle's back (SOLE_HEEL_M) and ahead of the ball (SOLE_TOE_M), carried by the foot and the ball bones.
func sole_points(sk: Skeleton3D, side: String) -> Array:
	var fi: int = _bi["foot_" + side]
	var bi: int = _bi.get("ball_" + side, fi)
	var fr := sk.get_bone_global_rest(fi)
	var br := sk.get_bone_global_rest(bi)
	var fwd := _to_body_vec(br.origin - fr.origin)
	fwd = Vector3(fwd.x, 0.0, fwd.z).normalized()
	var fb := _to_body(fr.origin)
	var bb := _to_body(br.origin)
	var heel := _to_skel(Vector3(fb.x, 0.0, fb.z) - fwd * SOLE_HEEL_M)   # (Body's y = 0: the bind pose's sole)
	var toe := _to_skel(Vector3(bb.x, 0.0, bb.z) + fwd * SOLE_TOE_M)
	return [_to_body(sk.get_bone_global_pose(fi) * (fr.affine_inverse() * heel)),
		_to_body(sk.get_bone_global_pose(bi) * (br.affine_inverse() * toe))]


func _fit_ground(sk: Skeleton3D, actor: Node3D, to_body: Transform3D, delta: float) -> void:
	if actor == null or not actor.is_inside_tree() or not rig.has_method("legs_source"):
		return
	var ok := str(rig.call("legs_source")) in LOCK_LEGS and float(stamp.get("w", 0.0)) <= 0.0 \
		and not bool(rig.rig_state().get("dead", false))
	ground_fit.w = move_toward(float(ground_fit.w), 1.0 if ok else 0.0, delta * FIT_RATE)
	var w := float(ground_fit.w)
	var world := actor.get_world_3d()
	if w <= 0.0 or world == null:
		_fit_drop = 0.0
		ground_fit.drop = 0.0
		return
	var space := world.direct_space_state
	var k := maxf(rig.body_scale, 0.01)
	var ground_y := (to_body * Vector3.ZERO).y
	var from_body := to_body.affine_inverse()
	var up_actor := actor.global_transform.basis.orthonormalized()
	var feet := {}
	var targets := {}
	var turns := {}
	var drop_want := 0.0
	for side: String in ["l", "r"]:
		var pose := sk.get_bone_global_pose(_bi["foot_" + side])
		feet[side] = pose
		var a := _to_body(pose.origin)
		var pts := sole_points(sk, side)
		# the ground under the heel and under the toe (over the actor's plane, Body space; a missing or a wall's hit
		# takes the other's, none at all the actor's plane), and the ground's normal along the foot
		var g: Array = []
		var ns: Array = []
		for pt: Vector3 in pts:
			var at := actor.to_global(from_body * Vector3(pt.x, ground_y, pt.z))
			var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * FIT_RAY_UP_M * k, at + Vector3.DOWN * FIT_RAY_DOWN_M * k,
				HitQueryAdapter.LAYER_WORLD)
			q.collide_with_areas = false
			var hit := space.intersect_ray(q)
			if hit.is_empty() or (hit.normal as Vector3).y < FIT_MIN_UP:
				g.append(NAN)
				continue
			var off := (to_body * actor.to_local(hit.position as Vector3)).y - ground_y
			g.append(clampf(off * smoothstep(FIT_DEAD_M, 2.0 * FIT_DEAD_M, absf(off)), -FIT_MAX_M, FIT_MAX_M))
			ns.append((to_body.basis * (up_actor.inverse() * (hit.normal as Vector3))).normalized())
		if is_nan(float(g[0])) and is_nan(float(g[1])):
			g = [0.0, 0.0]
		elif is_nan(float(g[0])):
			g[0] = g[1]
		elif is_nan(float(g[1])):
			g[1] = g[0]
		var n := Vector3.UP
		for v: Vector3 in ns:
			n += v - Vector3.UP
		n = n.normalized()
		var along := Vector3((pts[1] as Vector3).x - (pts[0] as Vector3).x, 0.0, (pts[1] as Vector3).z - (pts[0] as Vector3).z)
		if along.length() > 0.05:
			# the pitch from the two heights (a crease: the heel on the flat, the toe on the slope), the roll from the normals
			var sl := (along + Vector3.UP * (float(g[1]) - float(g[0]))).normalized()
			n = (n - sl * n.dot(sl)).normalized()
		var ang := n.angle_to(Vector3.UP)
		var dead := deg_to_rad(FIT_DEAD_DEG)
		var keep := minf(ang * smoothstep(dead, 2.0 * dead, ang), deg_to_rad(FIT_MAX_DEG))
		n = Vector3.UP.slerp(n, keep / ang).normalized() if ang > 1e-6 else Vector3.UP
		# the clips' lowest sole point over their flat ground: a foot on or near it (a heel strike, a roll off the toes
		# included) takes the ground's turn under the clips' own, a lifted one keeps the clips'
		var clip_low := INF
		for pt: Vector3 in pts:
			clip_low = minf(clip_low, pt.y - ground_y)
		var planted := 1.0 - smoothstep(FIT_TURN_FADE_M.x, FIT_TURN_FADE_M.y, clip_low)
		var turn := planted * w
		var nt := Vector3.UP.slerp(n, turn).normalized()
		var rot := Quaternion(Vector3.UP, nt) if nt.angle_to(Vector3.UP) > 1e-4 else Quaternion.IDENTITY
		# the ankle set so the turned sole's lowest point stands as high over the ground under it as the clips' stood
		# over theirs - never under it (the run's stance pressed the sole 3-4 cm into the floor)
		var low := INF
		for i in 2:
			var moved := a + rot * ((pts[i] as Vector3) - a)
			# (the ground where the turn moved the point: the ground's plane from under it)
			var dx := moved - (pts[i] as Vector3)
			var rise := -(n.x * dx.x + n.z * dx.z) / maxf(n.y, 0.5)
			low = minf(low, moved.y - (ground_y + (float(g[i]) + rise) * w))
		var y := a.y + lerpf(clip_low, maxf(clip_low, 0.0), w) - low
		targets[side] = Vector3(a.x, y, a.z)
		turns[side] = rot
		drop_want = minf(drop_want, (y - a.y) * planted)
		ground_fit[side] = {"dy": (float(g[0]) + float(g[1])) * 0.5, "deg": rad_to_deg(n.angle_to(Vector3.UP)), "turn": turn}
	_fit_drop = lerpf(_fit_drop, drop_want, 1.0 - exp(-FIT_PELVIS_RATE * delta)) if delta > 0.0 else drop_want
	ground_fit.drop = _fit_drop
	var still := absf(_fit_drop) < 1e-4
	for side: String in ["l", "r"]:
		still = still and (targets[side] as Vector3).distance_to(_to_body((feet[side] as Transform3D).origin)) < 1e-4 \
			and (turns[side] as Quaternion).is_equal_approx(Quaternion.IDENTITY)
	if still:
		return   # flat ground: the clips' legs as they are
	if absf(_fit_drop) >= 1e-4:
		var ip: int = _bi.pelvis
		var gp := sk.get_bone_global_pose(ip)
		gp.origin += _to_skel_vec(Vector3(0.0, _fit_drop, 0.0))
		sk.set_bone_global_pose(ip, gp)
	var b := _skel_from_body.basis.orthonormalized()
	for side: String in ["l", "r"]:
		var turn_s := b * Basis(turns[side] as Quaternion) * b.inverse()
		var was: Transform3D = feet[side]
		_keep_foot(sk, side, Transform3D(turn_s * was.basis, _to_skel(targets[side] as Vector3)))


# --------------------------------------------------------------------------- the off arm

func _off_arm(sk: Skeleton3D, s: Dictionary, actor: Node, k: float, to_body: Transform3D, delta: float) -> void:
	var override: Variant = s.get("pose_override")
	var state := int(s.get("state", 0))
	var acting := s.get("action") != null or typeof(override) == TYPE_DICTIONARY \
		or state == CombatController.State.BLOCKING or state == CombatController.State.DODGING or bool(s.get("guarding", false))
	_w_off = move_toward(_w_off, 1.0 if acting else 0.0, delta * OFF_BLEND_RATE)
	var sh := _to_body(sk.get_bone_global_pose(_bi.upperarm_l).origin)
	var grab_phase := str(s.get("grab_phase", ""))
	holding = grab_phase in SkinnedRig.GRIP_PHASES and str(s.get("holding", "")) != ""
	var hold := grab_phase == "hold" or grab_phase == "crush"
	# N1: a body held in the fist (a person) is carried there, its visual in the fist (_carry_weight)
	in_fist = holding and str(s.get("holding", "")) == FIST_ATTACH and str(s.get("hauling", "")) == ""
	carry_w = _carry_weight(s, grab_phase) if in_fist else 0.0
	fp_carry = (in_fist or grab_phase == "eat") and _first_person()
	if not in_fist:
		carry_big = 0.0
	var throwing := in_fist and grab_phase == "throw" and int(s.get("phase", 0)) == ActionDef.Phase.WINDUP
	var target: Vector3
	var carry_palm := CARRY_PALM
	var carry_hand := CARRY_HAND
	var hand_dir: Vector3
	var across := Vector3.ZERO
	# (read only in a grab: outside one nothing below uses it)
	var grab: Variant = _prop(actor, "grab", null) if grab_phase != "" else null
	if hold and str(s.get("hauling", "")) != "":
		grab = _prop(actor, "haul", grab)   # Cgate: a carried load's hands are on the load (its socket dips with his steps)
	if (hold or throwing) and grab != null and (grab as Object).has_method("socket_local"):
		var socket := to_body * ((grab as Object).call("socket_local") as Vector3)
		if eat_w > 0.0 and eat_mouth_live:
			if eat_fp:
				socket = socket.lerp(eat_palm, eat_w)   # N1: up into the view (on its own clock, FP_SHOWN_AT)
			else:
				socket += (eat_palm - eat_socket_mouth) * eat_w   # N1: onto the mouth where it is now
		var reach := tm.palm_reach("l") * TipMatching.SOLVE_MARGIN
		if in_fist:
			carry_big = smoothstep(CARRY_BIG_RISE.x, CARRY_BIG_RISE.y, _held_rise(grab, k))
			carry_palm = CARRY_PALM.lerp(CARRY_PALM_BIG, carry_big)
			carry_hand = CARRY_HAND.normalized().slerp(CARRY_HAND_BIG.normalized(), carry_big)
			var cam: CameraRig = _prop(actor, "camera_rig", null) as CameraRig
			if cam != null and cam.is_first_person():
				# N1: in first person the carry is held out low on the off side of the view (FP_CARRY_PALM)
				var view := _fp_view(actor, cam, to_body, FP_CARRY_PITCH_DEG)
				carry_palm = view.origin + view.basis * FP_CARRY_PALM.lerp(FP_CARRY_PALM_BIG, carry_big)
				carry_hand = view.basis * FP_CARRY_HAND
		var aim := socket.lerp(carry_palm, carry_w)
		if carry_w > 0.0 and eat_w > 0.0:
			# (the eat from the carry: the hand straight up from the belly to the mouth)
			aim = carry_palm.lerp(eat_palm if eat_mouth_live else socket, eat_w)
		if sh.distance_to(aim) > reach:
			_protract(sk, "l", aim, sh.distance_to(aim) - reach, _w_off * _w_live)
			sh = _to_body(sk.get_bone_global_pose(_bi.upperarm_l).origin)
		target = aim if sh.distance_to(aim) <= reach else sh + (aim - sh).normalized() * reach
		hand_dir = (target - sh).normalized()
		if carry_w > 0.0:
			hand_dir = hand_dir.slerp(carry_hand.normalized(), carry_w * (1.0 - eat_w)).normalized()
		if in_fist:
			# (the thumb up, the body upright in the fist; a big body's shoulder: the hand over it, the thumb forward)
			across = Vector3.DOWN.slerp(CARRY_ACROSS_BIG, carry_big * carry_w * (1.0 - eat_w)).normalized()
			if eat_w > 0.0 and eat_mouth_live and not eat_fp:
				# N1: the fist to the mouth as one holds a roll to it: the knuckles up and in across the chin, the thumb's
				# side (the body's head) toward the mouth
				hand_dir = hand_dir.slerp(EAT_HAND.normalized(), eat_w).normalized()
				across = across.slerp((eat_palm - eat_into).normalized(), eat_w).normalized()
	else:
		var off := rig.off_pose()
		var dir := (to_body.basis * AttackGeometry.local_direction(off.x, clampf(off.y, -80.0, 80.0))).normalized()
		target = sh + dir * (GENERIC_REACH_USE * tm.palm_reach("l"))
		hand_dir = dir
		var free := _free_hand_key(s, sh)
		if not free.is_empty():
			var fw := float(free.w)
			target = target.lerp(free.palm, fw)
			hand_dir = _turn(hand_dir, free.hand, fw)
	var w := _w_off * _w_live
	if grab_phase == "eat" and not hold:
		# N1: after the bite the empty hand stays at the mouth and is handed back to the clip's arm (at rest) as the eat
		# weight falls across the recovery: the arm comes down the way it hangs, not through the brain's reach pose
		target = eat_palm if eat_mouth_live else eat_socket_mouth
		var reach_e := tm.palm_reach("l") * TipMatching.SOLVE_MARGIN
		if sh.distance_to(target) > reach_e:
			target = sh + (target - sh).normalized() * reach_e
		hand_dir = (target - sh).normalized()
		across = Vector3.DOWN   # (as it came up: the thumb up)
		w *= eat_w
	var haft_at := Vector3.INF
	if two_w > 0.0 and not hold and not throwing:
		# W1: the off fist on the haft at the grip's place for it (WeaponGrip: near the butt in a swing, where it braces
		# the haft on guard), its centre on the handle's line and the handle's axis through it, as the weapon fist's;
		# a haft beyond the arm's reach brings the shoulder forward (the clavicle), and the hand takes the nearest
		# place on the haft it can reach (never within a fist's breadth of the weapon fist)
		var on_haft := _off_haft_point(sk, k, actor)
		sh = _to_body(sk.get_bone_global_pose(_bi.upperarm_l).origin)
		var across_h := (on_haft - sh) - weapon_dir * (on_haft - sh).dot(weapon_dir)
		var hd := across_h.normalized() if across_h.length_squared() > 1e-6 else (on_haft - sh).normalized()
		# a haft wholly beyond the off arm (the far end of a wide sweep, the tested swing's arm at full stretch) is let
		# go of, not reached after: the hand comes off it over OFF_LET_GO_M of shortfall and takes it again as it comes
		# back within reach (at OFF_REACH_RATE), as a swinger's rear hand slips the haft at full extension
		var short := sh.distance_to(on_haft) - tm.palm_reach("l") * TipMatching.SOLVE_MARGIN
		_off_reach = move_toward(_off_reach, 1.0 - smoothstep(0.0, OFF_LET_GO_M, short), delta * OFF_REACH_RATE)
		off_hold = two_w * _off_reach
		var wt := _w_live * off_hold
		if w > wt and wt < 1.0:
			# (between the free arm's pose and the haft: the free pose first, then the fist onto the haft from it)
			_place_arm(sk, "l", target, hand_dir, Vector3.ZERO, w, not hold)
		_place_weapon_hand(sk, sh, on_haft, weapon_dir, hd, Vector3.INF, wt, _grip_local.l, 1.0, "l")
		target = target.lerp(on_haft, off_hold)
		_w_off = maxf(_w_off, off_hold)
		haft_at = on_haft
	elif w > 0.0:
		_place_arm(sk, "l", target, hand_dir, across, w, not hold and across == Vector3.ZERO)
	palm_target["l"] = target
	# (a guard's hands come onto the haft within ARM_STEP_DEG_S too; in a swing the off arm moves with the weapon arm)
	_limit_arm("l", delta, not _keyed_stroke() and _w_arc <= 0.0)
	stats["off_haft_m"] = 0.0
	if haft_at == Vector3.INF:
		off_hold = 0.0
		_off_reach = 1.0
	if off_hold >= 1.0:
		# (measured as drawn, after the limit: the off fist's centre from its place on the haft, world metres)
		var hand_l := sk.get_bone_global_pose(_bi.hand_l)
		stats["off_haft_m"] = (_to_body(hand_l.origin + hand_l.basis * (_grip_local.l as Vector3)) - haft_at).length() * k
	var hand := sk.get_bone_global_pose(_bi.hand_l)
	palm["l"] = _to_body(hand.origin + hand.basis * (_rest.l.palm_local as Vector3))
	stats["off_w"] = w
	held_gap = Vector3.ZERO
	fist_l = _to_body(hand.origin + hand.basis * (_grip_local.l as Vector3))
	held_centre = fist_l
	grip_up = _to_body_dir(hand.basis * (_grip_axis.l as Vector3))
	if in_fist:
		_wrap_fingers(sk, hand, _held_rise(grab, k))   # N1: the fingers closed on the body as wide as it is
	else:
		held_r = 0.0
		finger_curl.clear()
		finger_clear.clear()
	if holding and grab != null and (grab as Object).has_method("socket_local"):
		var socket := to_body * ((grab as Object).call("socket_local") as Vector3)
		if in_fist:
			held_gap = held_centre - socket   # N1: in the fist, wherever the hand carries it (presentation only)
		else:
			held_gap = (palm.l as Vector3) - socket
			if held_gap.length() > HELD_GAP_MAX:
				held_gap = held_gap.normalized() * HELD_GAP_MAX


## W2: the free hand through a one-handed swing (in the chest's frame, from the left shoulder's joint: the palm and the
## hand's direction). The elbow stays bent: before a forehand the fist comes up before the chest (a guard, and the
## counterweight to the weapon arm drawn back), and as the blow goes through it pulls back to the hip (the chest opens,
## the shoulders turn into the blow); a backhand starts with it drawn back at the hip, out of the weapon arm's way, and
## lets it swing forward a little for balance. The recovery hands it back to the brain's arm.
const FREE_GUARD := {"palm": Vector3(0.22, -0.2, -0.48), "hand": Vector3(0.3, 0.6, -0.75)}
const FREE_PULL := {"palm": Vector3(-0.1, -0.6, 0.06), "hand": Vector3(0.15, -0.35, -0.92)}
const FREE_BALANCE := {"palm": Vector3(-0.22, -0.55, -0.3), "hand": Vector3(-0.1, -0.5, -0.86)}


## The free hand's key now ({"palm", "hand" (Body space), "w" (its weight over the brain's arm)}), or {} outside a
## one-handed weapon swing and the fists' guard.
func _free_hand_key(s: Dictionary, sh: Vector3) -> Dictionary:
	var a: ActionDef = s.get("action")
	var state := int(s.get("state", 0))
	if a == null and grip().block_style() == "fists" and not bool(s.get("dead", false)) \
			and (state == CombatController.State.BLOCKING or bool(s.get("guarding", false))):
		var c := Basis(Vector3.UP, _twist_now)
		return {"palm": sh + c * (FREE_GUARD_FIST.palm as Vector3), "hand": (c * (FREE_GUARD_FIST.hand as Vector3)).normalized(), "w": 1.0}
	if a == null or not _is_arc(s) or two_w > 0.0 or bool(s.get("dead", false)) or a.arc.is_empty():
		return {}
	var from_left := float(a.arc.get("yaw_start_deg", 0.0)) < float(a.arc.get("yaw_end_deg", 0.0))
	var f := clampf(float(s.get("phase_fraction", 0.0)), 0.0, 1.0)
	var phase := int(s.get("phase", 0))
	var first: Dictionary = FREE_PULL if from_left else FREE_GUARD
	var second: Dictionary = FREE_BALANCE if from_left else FREE_PULL
	var k: Dictionary = first
	var w := 1.0
	match phase:
		ActionDef.Phase.WINDUP:
			k = first
		ActionDef.Phase.ACTIVE:
			k = _mix_free(first, second, smoothstep(0.0, 0.7, f))
		_:
			k = second
			w = 1.0 - smoothstep(0.25, 1.0, f)
	var chest := Basis(Vector3.UP, _twist_now)
	return {"palm": sh + chest * (k.palm as Vector3), "hand": (chest * (k.hand as Vector3)).normalized(), "w": w}


static func _mix_free(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	return {"palm": (a.palm as Vector3).lerp(b.palm, t), "hand": _turn(a.hand, b.hand, t)}


## W1: where the off fist goes on the haft (Body space): the grip's place for it (_off_share of the weapon's length from
## the butt), or, beyond the off arm's reach once the clavicle has brought the shoulder forward, the nearest place on
## the haft within reach - from the butt to a fist's breadth short of the weapon fist (beyond it, on the other side,
## for a guard braced above it).
func _off_haft_point(sk: Skeleton3D, k: float, actor: Node) -> Vector3:
	var length := float(_prop(actor, "weapon_length", 1.85 * k)) / k
	var u := weapon_dir.normalized()
	var butt := _fist_r - u * grip_main * length
	var gap := FIST_GAP_M / maxf(length, 0.1)
	var lo := 0.02
	var hi := maxf(grip_main - gap, lo)
	if _off_share > grip_main:
		lo = minf(grip_main + gap, 0.95)
		hi = 0.95
	var want := clampf(_off_share, lo, hi)
	var sh := _to_body(sk.get_bone_global_pose(_bi.upperarm_l).origin)
	var reach := tm.palm_reach("l") * TipMatching.SOLVE_MARGIN
	var p := butt + u * want * length
	if sh.distance_to(p) > reach:
		_protract(sk, "l", p, sh.distance_to(p) - reach, two_w * _w_live)
		sh = _to_body(sk.get_bone_global_pose(_bi.upperarm_l).origin)
	if sh.distance_to(p) <= reach * 0.97:
		return p
	# the haft's points within reach: |butt + u t - sh| <= r, t in metres along the haft
	var r := reach * 0.97
	var c := butt - sh
	var bq := c.dot(u)
	var disc := bq * bq - (c.length_squared() - r * r)
	var t_lo := lo * length
	var t_hi := hi * length
	var t := clampf(-bq, t_lo, t_hi)   # (out of reach everywhere: the place on the haft nearest the shoulder)
	if disc >= 0.0:
		var a0 := maxf(-bq - sqrt(disc), t_lo)
		var a1 := minf(-bq + sqrt(disc), t_hi)
		if a0 <= a1:
			t = clampf(want * length, a0, a1)
	return butt + u * t


## Holds the arm of `side` (the upper arm, the forearm and the hand, in their parents' frames) within ARM_STEP_DEG_S
## of where it was last frame when `limit` is true (Gate A: the pop on a block's press and release, and the off arm
## handed back to its clip); remembers where it is now either way. Forgets on a teleport or a respawn. Presentation
## only: what the bones show, never when anything happens. True when it moved a bone.
func _limit_arm(side: String, delta: float, limit: bool) -> bool:
	var sk := get_skeleton()
	if rig.teleports != _arm_teleports:
		_arm_teleports = rig.teleports
		_arm_prev.clear()
	var prev: Array = _arm_prev.get(side, [])
	var bones: Array = ARM_LIMITED[side]
	var max_step := deg_to_rad(ARM_STEP_DEG_S) * maxf(delta, 1.0 / 240.0)
	var moved := false
	var now: Array = []
	for i in bones.size():
		var b: int = _bi[bones[i]]
		var q := sk.get_bone_pose_rotation(b)
		if limit and not prev.is_empty():
			var was: Quaternion = prev[i]
			var ang := was.angle_to(q)
			if ang > max_step:
				q = was.slerp(q, max_step / ang)
				sk.set_bone_pose_rotation(b, q)
				moved = true
		now.append(q)
	_arm_prev[side] = now
	if moved:
		stats["arm_limited"] = int(stats.get("arm_limited", 0)) + 1
	return moved


## Turns the clavicle of `side` about its own joint so the shoulder moves toward `toward` (Body space) by
## about `short_m`, at most PROTRACT_MAX_DEG, scaled by `weight`.
func _protract(sk: Skeleton3D, side: String, toward: Vector3, short_m: float, weight: float) -> void:
	var ic: int = _bi["clavicle_" + side]
	var cl := sk.get_bone_global_pose(ic)
	var arm := sk.get_bone_global_pose(_bi["upperarm_" + side]).origin - cl.origin
	var to := _to_skel(toward) - cl.origin
	var axis := arm.cross(to)
	if axis.length_squared() < 1e-10 or arm.length() < 1e-4:
		return
	var ang := minf(minf(short_m / arm.length(), deg_to_rad(PROTRACT_MAX_DEG)), arm.angle_to(to)) * weight
	cl.basis = Basis(axis.normalized(), ang) * cl.basis
	sk.set_bone_global_pose(ic, cl)


# --------------------------------------------------------------------------- placing an arm

## Puts the palm of `side` on `palm_target` (Body space) with the hand's long axis along `hand_dir`; the
## hand's across axis (index to little finger) toward `across` made perpendicular to it (Vector3.ZERO:
## the wrist straight, the hand as the forearm carries it). `weight` < 1 blends the target and the hand's
## direction from the clip's own arm.
func _place_arm(sk: Skeleton3D, side: String, palm_target: Vector3, hand_dir: Vector3, across: Vector3, weight: float,
		straight := false) -> void:
	var r: Dictionary = _rest[side]
	var iu: int = _bi["upperarm_" + side]
	var il: int = _bi["lowerarm_" + side]
	var ih: int = _bi["hand_" + side]
	var sh := _to_body(sk.get_bone_global_pose(iu).origin)
	if weight < 1.0:
		var hand_now := sk.get_bone_global_pose(ih)
		var clip_palm := _to_body(hand_now.origin + hand_now.basis * (r.palm_local as Vector3))
		var clip_dir := _to_body_dir(hand_now.basis * (r.palm_local as Vector3))
		palm_target = clip_palm.lerp(palm_target, weight)
		hand_dir = clip_dir.slerp(hand_dir.normalized(), weight)
	hand_dir = hand_dir.normalized()
	var l1: float = tm.upper[side]
	var l2: float = tm.fore[side]
	var wrist := palm_target - hand_dir * float(r.hand_len)
	var solve := TipMatching.two_bone(sh, wrist, l1, l2, _pole(side, wrist) if side == "l" else tm.pole_for(side, wrist))
	var elbow: Vector3 = solve.elbow
	wrist = solve.end
	# the wrist bends at most MAX_WRIST_DEG: the hand turns toward the forearm and the arm is solved again (the
	# palm stays on its target; only the hand's angle around the grip changes)
	for i in WRIST_PASSES:
		var fore := (wrist - elbow).normalized()
		var bend := fore.angle_to(hand_dir)
		if straight and bend > 1e-3:
			hand_dir = fore   # P50: the relaxed off hand along its forearm (it never droops)
		elif bend <= deg_to_rad(MAX_WRIST_DEG) + 1e-4:
			break
		else:
			hand_dir = fore.slerp(hand_dir, (deg_to_rad(MAX_WRIST_DEG) - 1e-3) / bend).normalized()
		wrist = palm_target - hand_dir * float(r.hand_len)
		solve = TipMatching.two_bone(sh, wrist, l1, l2, _pole(side, wrist) if side == "l" else tm.pole_for(side, wrist))
		elbow = solve.elbow
		wrist = solve.end
	# skeleton space from here
	var sh_s := _to_skel(sh)
	var el_s := _to_skel(elbow)
	var wr_s := _to_skel(wrist)
	var normal := (wr_s - sh_s).cross(el_s - sh_s)
	if normal.length_squared() < 1e-10:
		normal = (wr_s - sh_s).cross(_to_skel_dir(tm.pole_for(side, wrist)))
	var up_b := _frame(el_s - sh_s, normal) * (r.frame_up as Basis).inverse() * (r.up as Basis)
	sk.set_bone_global_pose(iu, Transform3D(up_b, sk.get_bone_global_pose(iu).origin))
	var lo_rot := _frame(wr_s - el_s, normal) * (r.frame_lo as Basis).inverse()
	sk.set_bone_global_pose(il, Transform3D(lo_rot * (r.lo as Basis), sk.get_bone_global_pose(il).origin))
	var along := _to_skel_dir(hand_dir)
	var acr := _to_skel_dir(across) if across != Vector3.ZERO else lo_rot * (r.frame_ha as Basis).y
	var ha_b := _frame(along, acr) * (r.frame_ha as Basis).inverse() * (r.ha as Basis)
	sk.set_bone_global_pose(ih, Transform3D(ha_b, sk.get_bone_global_pose(ih).origin))


# --------------------------------------------------------------------------- frames and reads

func _to_body(p: Vector3) -> Vector3:
	return _body_from_skel * p


func _to_body_dir(v: Vector3) -> Vector3:
	return (_body_from_skel.basis * v).normalized()


func _to_skel(p: Vector3) -> Vector3:
	return _skel_from_body * p


func _to_skel_dir(v: Vector3) -> Vector3:
	return (_skel_from_body.basis * v).normalized()


func _to_body_vec(v: Vector3) -> Vector3:
	return _body_from_skel.basis * v


func _to_skel_vec(v: Vector3) -> Vector3:
	return _skel_from_body.basis * v


## A Body-space direction in the skeleton's space (SecondaryMotion's front; tests).
func skeleton_dir(v: Vector3) -> Vector3:
	return _to_skel_dir(v)


## A skeleton-space direction in Body space (the eyes' look: SkinnedRig).
func body_dir(v: Vector3) -> Vector3:
	return _to_body_dir(v)


## The weapon fist's centre and the handle's line through it now (Body space; valid inside SkinnedRig.posed):
## {"centre", "axis"} from the posed hand bone and the index's grip landmarks.
func fist(side := "r") -> Dictionary:
	var sk := get_skeleton()
	if sk == null or not _ok:
		return {}
	var hand := sk.get_bone_global_pose(_bi["hand_" + side])
	return {"centre": _to_body(hand.origin + hand.basis * (_grip_local[side] as Vector3)),
		"axis": _to_body_dir(hand.basis * (_grip_axis[side] as Vector3))}


static func _prop(o: Variant, name: String, fallback: Variant) -> Variant:
	if o == null or not is_instance_valid(o) or not (name in o):
		return fallback
	var v: Variant = (o as Object).get(name)
	return fallback if v == null else v


## @anchor N1
# --------------------------------------------------------------------------- N1: the hold in the fist

## A body held by this attachment (a person, PlayerGrab's "torso_fist") is carried in the off fist: in third person the
## hand comes in from the gameplay socket (out at arm's length before the belt, where the hand could only dangle the
## body under it) to CARRY_PALM - the elbow bent at the side, the forearm forward, the fist before the belly with the
## thumb up - and the held body's visual sits with its grab point in the fist's middle (fist_l; `held_gap` the whole
## way from the socket, not HELD_GAP_MAX), so the fingers close round its waist. In first person the hand keeps the
## socket (low at the view's left) and the body is in the fist there. The simulation's socket, reach and timings are
## untouched: only the drawn hand and body move. The eat takes the hand from the carry to the mouth (eat_w); a throw's
## windup takes it from the carry to the socket's wind-back (the hand reaching back over the shoulder, the body in
## it), so at the release the body is where the throw starts.
const FIST_ATTACH := "torso_fist"
## The carried palm (Body space, stage-1 metres: -Z his front, -X his off side) and the hand's long axis there.
const CARRY_PALM := Vector3(-0.5, 2.45, -0.72)
const CARRY_HAND := Vector3(0.1, -0.05, -1.0)
## A body big beside him (a man to a stage-2 giant comes up past his belt) is tucked under the arm instead: the arm
## down at the side, the fist at the hip with the knuckles down and the forearm across the body's waist, the body
## lying flat along his side, face down and head forward, like a sack carried under the arm (the fist before the belly
## would bury the body against his front; a hand over its near shoulder, tried, read as a hand on a standing man's
## shoulder, and a dangle by the collar as a hand on the back of his head). CARRY_PALM_BIG, taken by how high the
## body's grab point stands over its feet (Body space) between CARRY_BIG_RISE's two heights (carry_big).
const CARRY_PALM_BIG := Vector3(-0.72, 2.2, -0.06)
const CARRY_HAND_BIG := Vector3(0.15, -1.0, -0.15)
const CARRY_ACROSS_BIG := Vector3(0.0, 0.0, 1.0)
const CARRY_BIG_RISE := Vector2(0.43, 0.48)
var carry_big := 0.0
## N1: the carry in first person, from the camera as drawn (Body space, stage-1 metres: x right, y up, z back along
## the view, its pitch followed FP_CARRY_PITCH_DEG down and up): the fist low on the off side of the view and out
## before the shoulders (the first-person fade round them, giant_first_person.gdshaderinc, stays behind it), the person
## standing in it in the view's lower corner clear of its middle; a big body (carry_big), hung from the hand, lower.
const FP_CARRY_PALM := Vector3(-0.3, -0.36, -0.7)
const FP_CARRY_PALM_BIG := Vector3(-0.36, -0.3, -0.72)
const FP_CARRY_HAND := Vector3(0.1, -0.35, -1.0)
const FP_CARRY_PITCH_DEG := Vector2(55.0, 30.0)
## Carrying (or just having eaten) in first person now: SkinnedRig keeps that arm out of the shoulder fade.
var fp_carry := false
## Holding a body in the fist now (the off hand; set by _off_arm) and how much of the carry's pose the hand takes.
var in_fist := false
var carry_w := 0.0
## The off fist's middle now (Body space): where a body held in it has its grab point.
var fist_l := Vector3.ZERO


## How high the held body's grab point stands over its feet, in Body space (stage-1 metres): its size beside him.
func _held_rise(grab: Variant, k: float) -> float:
	if grab == null or not (grab as Object).has_method("held_entity") or k <= 0.0:
		return 0.0
	var e: Variant = (grab as Object).call("held_entity")
	if not (e is CombatEntity) or not ((e as CombatEntity).actor is Node3D):
		return 0.0
	var a := (e as CombatEntity).actor as Node3D
	if not is_instance_valid(a) or not a.has_method("grab_anchor_local"):
		return 0.0
	return float((a.call("grab_anchor_local") as Vector3).y) * a.global_transform.basis.get_scale().y / k


## The carry's share of the hand's place now: all of it in a hold (the eat then takes the hand from it to the mouth by
## eat_w), less as a throw's windup takes it to the wind-back; none in a crush or after a release.
func _carry_weight(s: Dictionary, grab_phase: String) -> float:
	match grab_phase:
		"hold":
			return 1.0
		"throw":
			if int(s.get("phase", 0)) == ActionDef.Phase.WINDUP:
				return 1.0 - smoothstep(0.0, 0.85, clampf(float(s.get("phase_fraction", 0.0)), 0.0, 1.0))
	return 0.0


# --------------------------------------------------------------------------- N1: the fingers round the body

## The fist's grip clip closes on a haft; a person in it is wider. The part of the body the fist holds (its waist, or
## a big body's waist under the arm: carry_big) is taken as a round section of HELD_R_SHARE (WAIST, BIG) of the grab point's
## height over its feet, about the fist's own grip axis; its middle (held_centre, Body space) stands that far out from
## the palm, and each finger and the thumb close from the hand's rest (open) toward the clip's grip only until the
## finger (its two outer joints and its tip, FINGER_R thick) meets that section's surface: the hand wraps the body and
## no finger sinks into it. A body no wider than the clip's haft keeps the clip's grip. Presentation only.
const HELD_R_SHARE := Vector2(0.125, 0.1)
const FINGER_R := 0.011
const FINGER_TIP := 0.8
const FINGER_CLOSE_DEG := 40.0
## How far a digit that lies in the body even open turns out at its root (see _wrap_fingers).
const FINGER_OPEN_DEG := 60.0
## The body narrows from the waist to the hips under the hand's little-finger side: those fingers close further.
const FINGER_TAPER := {"ring": 0.92, "pinky": 0.8}
const FINGERS_L := ["index", "middle", "ring", "pinky", "thumb"]
## The held section's radius now (Body space, stage-1 metres; 0 outside a hold in the fist) and its middle (Body
## space: where the held body's grip point goes; fist_l when it is no wider than the clip's haft).
var held_r := 0.0
var held_centre := Vector3.ZERO
## Each finger's share of the clip's curl now (0 open, 1 the clip's grip; tests).
var finger_curl := {}
var finger_clear := {}
## The fist's grip axis now (Body space, out of the thumb's side): a body in the fist stands along it (SkinnedRig).
var grip_up := Vector3.UP


func _wrap_fingers(sk: Skeleton3D, hand: Transform3D, rise: float) -> void:
	var share := lerpf(HELD_R_SHARE.x, HELD_R_SHARE.y, carry_big)
	var to_s := _skel_from_body.basis.get_scale().x
	var r := rise * share * to_s
	var fist := hand.origin + hand.basis * (_grip_local.l as Vector3)
	var axis := (hand.basis * (_grip_axis.l as Vector3)).normalized()
	# (the palm's normal: from the hand's long line out to the fist's middle, square to the grip axis)
	var along := (hand.basis * (_rest.l.palm_local as Vector3)).normalized()
	var out := fist - hand.origin
	out -= along * out.dot(along)
	out -= axis * out.dot(axis)
	out = out.normalized() if out.length_squared() > 1e-10 else hand.basis.x.normalized()
	# (the clip's own hole: the nearest its fingers come to the grip axis)
	var digits := {}
	var haft := INF
	for f: String in FINGERS_L:
		var ids: Array[int] = []
		var clip: Array[Quaternion] = []
		var rest: Array[Quaternion] = []
		for j in 3:
			var b := "%s_0%d_l" % [f, j + 1]
			if not _bi.has(b):
				break
			ids.append(_bi[b])
			clip.append(sk.get_bone_pose_rotation(_bi[b]))
			rest.append(sk.get_bone_rest(_bi[b]).basis.get_rotation_quaternion())
		if ids.size() < 3:
			continue
		digits[f] = [ids, clip, rest]
		if f == "thumb":
			continue
		for p in _finger_points(sk, hand, ids, rest, clip, 1.0, Quaternion.IDENTITY):
			var d := p - fist
			haft = minf(haft, (d - axis * d.dot(axis)).length() / float(FINGER_TAPER.get(f, 1.0)) - FINGER_R * to_s)
	# (the eat's tuck slides the body out of the fist into the mouth: the fingers close after it)
	var w := 1.0 - smoothstep(SkinnedRig.EAT_TUCK.x, SkinnedRig.EAT_TUCK.y, eat_reach)
	held_r = maxf(r, haft) / to_s * w
	stats["held_haft"] = haft / to_s
	if rise <= 0.0:
		held_r = 0.0
		finger_curl.clear()
		finger_clear.clear()
		return
	# (a body no wider than the clip's haft: the clip's grip, the digits that stand off closed on it; as the eat's tuck
	# slides the body out, the hand closes to that)
	r = lerpf(haft, maxf(r, haft), w)
	var centre := fist + out * (r - haft)
	held_centre = _to_body(centre)
	for f: String in digits:
		var ids: Array[int] = digits[f][0]
		var clip: Array[Quaternion] = digits[f][1]
		var rest: Array[Quaternion] = digits[f][2]
		var need := r * float(FINGER_TAPER.get(f, 1.0)) + FINGER_R * to_s
		var lo := 0.0
		var hi := 1.0
		var extra := Quaternion.IDENTITY
		if _finger_clear(sk, hand, ids, rest, clip, 1.0, centre, axis, need):
			# (the clip's grip stands off the body - most often the thumb: the digit turns on in at its root until it
			# meets the body, at most FINGER_CLOSE_DEG)
			lo = 1.0
			var root := hand * Transform3D(Basis(clip[0]), sk.get_bone_pose_position(ids[0]))
			var tip := _finger_points(sk, hand, ids, rest, clip, 1.0, Quaternion.IDENTITY)[-1]
			var to_c := centre - root.origin
			to_c -= axis * to_c.dot(axis)
			var turn_axis := (tip - root.origin).cross(to_c)
			if turn_axis.length_squared() > 1e-12:
				var local_axis := (root.basis.inverse() * turn_axis).normalized()
				var a_lo := 0.0
				var a_hi := deg_to_rad(FINGER_CLOSE_DEG)
				for it in 6:
					var mid := (a_lo + a_hi) * 0.5
					if _finger_clear(sk, hand, ids, rest, clip, 1.0, centre, axis, need, Quaternion(local_axis, mid)):
						a_lo = mid
					else:
						a_hi = mid
				extra = Quaternion(local_axis, a_lo)
		elif not _finger_clear(sk, hand, ids, rest, clip, 0.0, centre, axis, need):
			# (even open the digit lies in the body - the thumb of a hand tucked knuckles down round a big body: it turns
			# out at its root until it clears, at most FINGER_OPEN_DEG)
			var root := hand * Transform3D(Basis(rest[0]), sk.get_bone_pose_position(ids[0]))
			var tip := _finger_points(sk, hand, ids, rest, clip, 0.0, Quaternion.IDENTITY)[-1]
			var to_c := centre - root.origin
			to_c -= axis * to_c.dot(axis)
			var turn_axis := (tip - root.origin).cross(to_c)
			if turn_axis.length_squared() > 1e-12:
				var local_axis := (root.basis.inverse() * turn_axis).normalized()
				var a_lo := 0.0
				var a_hi := deg_to_rad(FINGER_OPEN_DEG)
				for it in 6:
					var mid := (a_lo + a_hi) * 0.5
					if _finger_clear(sk, hand, ids, rest, clip, 0.0, centre, axis, need, Quaternion(local_axis, -mid)):
						a_hi = mid
					else:
						a_lo = mid
				extra = Quaternion(local_axis, -a_hi)
		else:
			for it in 7:
				var mid := (lo + hi) * 0.5
				if _finger_clear(sk, hand, ids, rest, clip, mid, centre, axis, need):
					lo = mid
				else:
					hi = mid
		var c := lo
		finger_curl[f] = c
		for n in ids.size():
			var q := rest[n].slerp(clip[n], c)
			sk.set_bone_pose_rotation(ids[n], q * extra if n == 0 else q)
		# (tests: how far the digit as drawn stands off the held section's surface, or into it: Body space)
		var worst := INF
		for p in _finger_points(sk, hand, ids, rest, clip, c, extra):
			var d := p - centre
			worst = minf(worst, (d - axis * d.dot(axis)).length() - need)
		finger_clear[f] = worst / to_s


## True when the finger `ids` curled to share `c` of its clip pose (from its rest) keeps its outer joints and its tip
## at least `need` from the line through `centre` along `axis` (skeleton space).
func _finger_clear(sk: Skeleton3D, hand: Transform3D, ids: Array[int], rest: Array[Quaternion], clip: Array[Quaternion],
		c: float, centre: Vector3, axis: Vector3, need: float, extra := Quaternion.IDENTITY) -> bool:
	for p in _finger_points(sk, hand, ids, rest, clip, c, extra):
		var d := p - centre
		d -= axis * d.dot(axis)
		if d.length() < need:
			return false
	return true


## The finger's two outer joints and its tip (skeleton space) curled to share `c`, its root turned on by `extra`.
func _finger_points(sk: Skeleton3D, hand: Transform3D, ids: Array[int], rest: Array[Quaternion], clip: Array[Quaternion],
		c: float, extra: Quaternion) -> Array[Vector3]:
	var g := hand
	var pts: Array[Vector3] = []
	for n in ids.size():
		var q := rest[n].slerp(clip[n], c)
		g = g * Transform3D(Basis(q * extra if n == 0 else q), sk.get_bone_pose_position(ids[n]))
		if n > 0:
			pts.append(g.origin)
	pts.append(g * Vector3(0.0, sk.get_bone_pose_position(ids[2]).length() * FINGER_TIP, 0.0))
	return pts


# --------------------------------------------------------------------------- N1: the eat

## The mouth in the head bone's frame: from the head bone as the giant stands, this far (Body space, stage-1 metres)
## to the middle of the lips (the head mesh's front is at -0.34, the bone at -0.09; the lips a nose's depth behind
## the front, a third of the way up from the chin).
const MOUTH_FROM_HEAD := Vector3(-0.005, -0.085, -0.21)
## Where the palm holds a person to the mouth from it (Body space): a hand's breadth before it, a little below and to
## the off side (PlayerGrab.MOUTH is this from the mouth at rest).
const PALM_FROM_MOUTH := Vector3(-0.05, -0.06, -0.2)
## The hand's long axis as it holds the person to the mouth (Body space): up and in across the chin.
const EAT_HAND := Vector3(0.6, 0.75, -0.25)
## The bow of the head into the bite (degrees down, the neck NOD_NECK_SHARE of it), at its deepest at the bite.
const NOD_DEG := 9.0
const NOD_NECK_SHARE := 0.4
## The eat's weight now (0 outside it): up with the hand through the windup, 1 at the bite, down across the recovery.
var eat_w := 0.0
## The eat's windup share (0..1 on the action's clock, not eased; 1 from the bite on): SkinnedRig turns the person head
## first and tucks them by it.
var eat_reach := 0.0
## The mouth on the head bone now (Body space) and the gameplay socket's mouth (Body space; PlayerGrab.MOUTH x k).
var eat_mouth := Vector3.ZERO
var eat_socket_mouth := Vector3.ZERO
var eat_mouth_live := false
var _mouth_local := Vector3.INF
## Where the palm holds the person for the bite (Body space; with eat_mouth_live) and where the person goes in (the
## tuck's end): in third person a hand's breadth before the mouth (PALM_FROM_MOUTH) and the mouth. In first person
## (eat_fp; the head is not drawn there, the camera is in it) the palm comes to just under the view's centre
## (FP_VIEW_PALM from the camera, its pitch held to FP_VIEW_PITCH_DEG) so the person is seen, and they go in toward
## FP_VIEW_INTO, below the view's bottom edge and nearer the eye: down out of the view, bigger as they near, the hand
## going down FP_HAND_DROP with them (straight down, not nearer: first person dithers a limb out round the shoulders,
## giant_first_person.gdshaderinc).
var eat_palm := Vector3.ZERO
var eat_into := Vector3.ZERO
var eat_fp := false
## The camera's place in a first-person eat (Body space): the person is shown facing it.
var eat_eye := Vector3.ZERO
## (forward along the view, down across it: Body space, stage-1 metres)
const FP_VIEW_PALM := Vector2(0.95, 0.17)
const FP_VIEW_INTO := Vector2(0.3, 0.32)
const FP_VIEW_PITCH_DEG := 25.0
const FP_HAND_DROP := 0.45
## The windup's share by which the hand has the person up in the view in first person (the tuck starts after it).
const FP_SHOWN_AT := 0.66
## How far the mouth is open now (0..1, GiantJaw's shape; SkinnedRig puts it on the head and the beard): it opens as
## the hand comes up (MOUTH_OPEN of the windup), stands open for the bite and shuts in the first MOUTH_SHUT of the
## recovery - the swallow.
var mouth_open := 0.0
const MOUTH_OPEN := Vector2(0.45, 0.85)
const MOUTH_SHUT := 0.4
## The gape for a body too big for the plain open mouth (a man to a stage-6 or -7 giant; 0 from stage 8): how far
## the jaw goes on toward GiantJaw.GAPE_DEG with the upper lip lifted (GiantJaw.SHAPE_GAPE), the head tipping back
## (TIP_BACK_DEG instead of the bow) and the body taken down the swallow's line (eat_throat) instead of straight in.
## eat_gape: the share the held body needs (0..1, kept from the windup through the recovery, when the body is gone);
## mouth_gape: the shape's value now (mouth_open x eat_gape).
var eat_gape := 0.0
var mouth_gape := 0.0
const TIP_BACK_DEG := 10.0
## How far the head is tipped back now (0..1 of TIP_BACK_DEG; SkinnedRig puts it on long hair: GiantNape).
var tip_back := 0.0
## The swallow's line (Body space at rest, in the head bone's frame after: back and down into the throat).
const THROAT_DIR := Vector3(0.0, -0.47, 0.88)
## The swallow's line and the head's up now (Body space; with eat_mouth_live).
var eat_throat := Vector3.BACK
var eat_up := Vector3.UP
var _throat_local := Vector3.INF
var _up_local := Vector3.INF


## N1: the eat's weights from the action's clock; the head bowed into the bite; the mouth found on the head bone (in
## first person the gameplay socket's own mouth is kept: the camera is at the eye).
func _eat_head(sk: Skeleton3D, s: Dictionary, actor: Node, to_body: Transform3D) -> void:
	var a: ActionDef = s.get("action")
	eat_w = 0.0
	eat_reach = 0.0
	eat_mouth_live = false
	eat_fp = false
	mouth_open = 0.0
	mouth_gape = 0.0
	tip_back = 0.0
	if a == null or a.id != NaturalAbilities.EAT_ID or bool(s.get("dead", false)):
		eat_gape = 0.0
		_eat_rise = 0.0
		return
	var phase := int(s.get("phase", ActionDef.Phase.NONE))
	var f := clampf(float(s.get("phase_fraction", 0.0)), 0.0, 1.0)
	var nod := 0.0
	match phase:
		ActionDef.Phase.WINDUP:
			eat_reach = maxf(f, 1e-3)
			eat_w = smoothstep(0.0, 1.0, f)
			nod = smoothstep(0.55, 1.0, f)
			mouth_open = smoothstep(MOUTH_OPEN.x, MOUTH_OPEN.y, f)
		ActionDef.Phase.ACTIVE:
			eat_reach = 1.0
			eat_w = 1.0
			nod = 1.0
			mouth_open = 1.0
		ActionDef.Phase.RECOVERY:
			eat_reach = 1.0
			eat_w = 1.0 - smoothstep(0.0, 1.0, f)
			nod = 1.0 - smoothstep(0.0, 0.8, f)
			mouth_open = 1.0 - smoothstep(0.0, MOUTH_SHUT, f)
	var k := maxf(rig.body_scale, 0.01)
	var cam: CameraRig = _prop(actor, "camera_rig", null) as CameraRig
	var fp := cam != null and cam.is_first_person()
	if fp and phase == ActionDef.Phase.WINDUP:
		eat_w = smoothstep(0.0, FP_SHOWN_AT, f)   # (first person: up in the view before the tuck, to be seen there)
	eat_socket_mouth = to_body * ((PlayerGrab.MOUTH_FP if fp else PlayerGrab.MOUTH) * k)
	# (the gape the held body needs, from its size beside the mouth: kept once the body is gone)
	var grab: Variant = _prop(actor, "grab", null)
	var rise := _held_rise(grab, k) if grab != null and phase != ActionDef.Phase.RECOVERY else 0.0
	if rise > 0.0:
		eat_gape = gape_for(rise) if not fp else 0.0
		_eat_rise = rise
	mouth_gape = mouth_open * eat_gape
	if not _bi.has("head"):
		return
	var b := _skel_from_body.basis.orthonormalized()
	# (a gape tips the head back a little instead of bowing it: the mouth opens up to the body coming in)
	var nod_deg := lerpf(NOD_DEG, -TIP_BACK_DEG, eat_gape)
	if nod > 0.0 and _bi.has("neck_01") and not fp:
		tip_back = clampf(-nod_deg * nod / TIP_BACK_DEG, 0.0, 1.0)
		for pair: Array in [["neck_01", NOD_NECK_SHARE], ["head", 1.0 - NOD_NECK_SHARE]]:
			var q := b * Basis(Vector3.RIGHT, -deg_to_rad(nod_deg * nod * float(pair[1]))) * b.inverse()
			var i: int = _bi[str(pair[0])]
			var gp := sk.get_bone_global_pose(i)
			gp.basis = q * gp.basis
			sk.set_bone_global_pose(i, gp)
	var head_i: int = _bi["head"]
	if _mouth_local == Vector3.INF:
		var rest := sk.get_bone_global_rest(head_i)
		_mouth_local = rest.basis.inverse() * _to_skel_vec(MOUTH_FROM_HEAD)
	var hp := sk.get_bone_global_pose(head_i)
	eat_mouth = _to_body(hp.origin + hp.basis * _mouth_local)
	if _throat_local == Vector3.INF:
		var rest_b := sk.get_bone_global_rest(head_i).basis
		_throat_local = rest_b.inverse() * _to_skel_dir(THROAT_DIR.normalized())
		_up_local = rest_b.inverse() * _to_skel_dir(Vector3.UP)
	eat_throat = _to_body_dir(hp.basis * _throat_local).normalized()
	eat_up = _to_body_dir(hp.basis * _up_local).normalized()
	eat_mouth_live = true
	eat_palm = eat_mouth + PALM_FROM_MOUTH
	eat_into = eat_mouth
	eat_fp = fp
	if not fp:
		_eat_path()
	if fp:
		var view := _fp_view(actor, cam, to_body)
		eat_eye = view.origin
		eat_into = view.origin + view.basis * Vector3(0.0, -FP_VIEW_INTO.y, -FP_VIEW_INTO.x)
		var shown := view.origin + view.basis * Vector3(0.0, -FP_VIEW_PALM.y, -FP_VIEW_PALM.x)
		var tuck := smoothstep(SkinnedRig.EAT_TUCK.x, SkinnedRig.EAT_TUCK.y, eat_reach)
		eat_palm = shown + Vector3.DOWN * FP_HAND_DROP * tuck


## N1: the body's way into the mouth in third person, through the tuck (SkinnedRig.EAT_TUCK of the windup): head first
## on a line through the lips (eat_line, Body space) that starts from the hand's place before the mouth and, for a gape,
## turns on to the swallow's line (eat_throat) as the body goes in; the crown from about the fist (CROWN_OVER_FIST of
## the body's height above it) to EAT_DEPTH past the lips (a gape's EAT_THROAT_DEPTH: eat_depth, Body space), the body
## drawn at eat_size of its height (SkinnedRig.eat_fit_for: 1 when it fits). The hand goes in after it, its palm on the
## legs (LEG_GRIP of the body's height up from the feet), pushing, never nearer the lips than HAND_CLEAR: the feet go
## in last, past the knuckles.
const CROWN_OVER_FIST := 0.45
const LEG_GRIP := 0.3
const HAND_CLEAR := 0.075
const PUSH_BELOW := Vector3(0.0, -0.025, 0.0)
var eat_line := Vector3.BACK
var eat_depth := 0.0
var eat_size := 1.0
var _eat_rise := 0.0


func _eat_path() -> void:
	var tuck := smoothstep(SkinnedRig.EAT_TUCK.x, SkinnedRig.EAT_TUCK.y, eat_reach)
	var start := eat_palm
	var to_mouth := eat_into - start
	var d0 := to_mouth.normalized() if to_mouth.length_squared() > 1e-10 else eat_throat
	eat_line = d0.slerp(eat_throat, tuck * eat_gape).normalized() if eat_gape > 0.0 else d0
	# (folded, he is shorter from crown to feet: SkinnedRig.EAT_FOLD)
	var fold := smoothstep(SkinnedRig.EAT_FOLD.x, SkinnedRig.EAT_FOLD.y, eat_reach)
	var h_full := _eat_rise * SkinnedRig.HEIGHT_PER_ANCHOR
	var h := h_full * (1.0 - SkinnedRig.EAT_FOLD_SHORT * fold)
	eat_size = lerpf(1.0, SkinnedRig.eat_fit_for(_eat_rise, 1.0, eat_gape), tuck)
	var s1 := lerpf(SkinnedRig.EAT_DEPTH, SkinnedRig.EAT_THROAT_DEPTH, eat_gape)
	eat_depth = lerpf(h_full * CROWN_OVER_FIST - to_mouth.length(), s1, tuck)
	if h <= 0.0 or tuck <= 0.0:
		return
	var feet := h * eat_size - eat_depth   # (how far before the lips the feet are now)
	var pushed := eat_into - eat_line * maxf(HAND_CLEAR, feet - LEG_GRIP * h * eat_size) + PUSH_BELOW
	eat_palm = start.lerp(pushed, smoothstep(0.0, 0.5, tuck))


## The gape (0..1) a held body whose grab point stands `rise` over its feet (Body space, stage-1 metres) needs to go in
## at its size: by its shoulders against the plain and the gaped mouth's width (SkinnedRig.EAT_MOUTH_W, EAT_GAPE_W)
## and its length against the plain and the swallow's depth (EAT_DEPTH, EAT_THROAT_DEPTH), the larger.
static func gape_for(rise: float) -> float:
	if rise <= 0.0:
		return 0.0
	var by_w := inverse_lerp(SkinnedRig.EAT_MOUTH_W, SkinnedRig.EAT_GAPE_W, rise * SkinnedRig.SHOULDERS_PER_ANCHOR)
	var by_d := inverse_lerp(SkinnedRig.EAT_DEPTH, SkinnedRig.EAT_THROAT_DEPTH, rise * SkinnedRig.HEIGHT_PER_ANCHOR)
	return clampf(maxf(by_w, by_d), 0.0, 1.0)


## The first-person camera in Body space as drawn (its pitch held to FP_VIEW_PITCH_DEG; Body space is stage-1 metres,
## so the basis is scaled back to unit length).
## pitch_deg: how far down and up it is followed (FP_VIEW_PITCH_DEG both ways when not given).
func _fp_view(actor: Node, cam: CameraRig, to_body: Transform3D, pitch_deg := Vector2.INF) -> Transform3D:
	var at := to_body * (MotionSmoothing.drawn_transform(actor as Node3D).affine_inverse() * cam.camera.global_transform)
	var fwd := (-at.basis.z).normalized()
	var flat := Vector3(fwd.x, 0.0, fwd.z)
	flat = flat.normalized() if flat.length_squared() > 1e-6 else Vector3.FORWARD
	if pitch_deg == Vector2.INF:
		pitch_deg = Vector2(FP_VIEW_PITCH_DEG, FP_VIEW_PITCH_DEG)
	var pitch := clampf(atan2(fwd.y, Vector2(fwd.x, fwd.z).length()), -deg_to_rad(pitch_deg.x), deg_to_rad(pitch_deg.y))
	fwd = (flat * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
	return Transform3D(Basis.looking_at(fwd, Vector3.UP), at.origin)
