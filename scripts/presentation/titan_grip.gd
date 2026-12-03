class_name TitanGrip
extends RefCounted
## W2: the titans' rear hand on the haft. Their clips (tools/giant/kit/*.py, baked to assets/creatures/*_clips.glb) were
## authored with the weapon rigid on the right hand; where a clip takes a long haft in both hands (an overhead smash, a
## two-handed sweep, a raised guard) its left fist was keyed beside the haft, often a forearm or more off it, and read
## as an empty hand waving by the weapon. After the clip is posed, this puts the left fist on the haft's line where the
## clip's own left fist comes near it, at the nearest point on the haft a fist's breadth or more from the right fist,
## by a two-bone solve that keeps the clip's elbow plane (PersonRig.solve_arm). The clip's left hand far from the haft
## (the idle carry, a free hand swung wide, a shield arm) is left as the clip has it. Weighted in and out at RATE so a
## hand passing the haft does not snap. Presentation only: the clips' timing, the actors' telegraphs and every hit
## stay as they are.
##
## Distances are in shares of the creature's own forearm (its lower arm bone, in the skeleton's space), so one table
## serves every titan whatever its size: the clip's left fist within NEAR forearms of the haft takes it fully, beyond
## FAR not at all.

const NEAR := 1.1
const FAR := 2.2
## The fist's centre in the hand bone's frame, as a share of the forearm (PersonRig.FIST_LOCAL over a person's 0.26 m
## forearm, as BruteRig scales it).
const FIST_SHARE := 0.29
## The two fists' centres never closer along the haft than this many forearms (a fist's breadth and a little).
const GAP := 0.55
## How far the haft is taken to run back past the right fist when only its head is known (shares of its length).
const BUTT_SHARE := 0.12
const RATE := 5.0

var w := 0.0
## The last frame's numbers (tests and the grip study): the clip's left fist from the haft and after the correction
## (both in forearms), and the weight used.
var clip_gap := INF
var held_gap := INF
var _bones := {}
var _sk: Skeleton3D = null


## Puts the left fist on the haft from `butt` to `head` (world points) on `sk`, already posed by the clip this frame.
## `enabled` false lets go (an action that wants the hand free); `always` takes the haft wherever the clip's hand is
## (a blow its rig knows is two-handed, whose clip keyed the left fist beside the weapon rather than near it).
func apply(sk: Skeleton3D, butt: Vector3, head: Vector3, delta: float, enabled := true, always := false) -> void:
	clip_gap = INF
	held_gap = INF
	if sk == null or not butt.is_finite() or not head.is_finite():
		return
	if sk != _sk:
		_sk = sk
		_bones.clear()
		for b: String in ["upperarm_l", "lowerarm_l", "hand_l", "hand_r"]:
			var i := sk.find_bone(b)
			if i < 0:
				_bones.clear()
				return
			_bones[b] = i
	if _bones.is_empty():
		return
	var inv := sk.global_transform.affine_inverse()
	var a := inv * butt
	var b := inv * head
	var gu := sk.get_bone_global_pose(_bones.upperarm_l)
	var gl := sk.get_bone_global_pose(_bones.lowerarm_l)
	var gh := sk.get_bone_global_pose(_bones.hand_l)
	var fore := maxf(gl.origin.distance_to(gh.origin), 1e-4)
	var fist_local := Vector3(0.0, FIST_SHARE * fore, 0.0)
	var fist_l := gh * fist_local
	var fist_r := sk.get_bone_global_pose(_bones.hand_r) * fist_local
	var on := _on_haft(a, b, fist_l, fist_r, GAP * fore)
	clip_gap = fist_l.distance_to(on) / fore
	if always:
		on = _on_haft(a, b, gu.origin, fist_r, GAP * fore)   # (the haft's point nearest the shoulder: in reach)
	var want := (1.0 if always else 1.0 - smoothstep(NEAR, FAR, clip_gap)) if enabled else 0.0
	# within the arm's reach of the shoulder (a hand stretched past it would pull the arm straight)
	var reach := (gu.origin.distance_to(gl.origin) + fore + fist_local.length()) * 0.97
	if gu.origin.distance_to(on) > reach and not always:
		want = 0.0
	w = move_toward(w, want, delta * RATE)
	if w <= 0.0:
		held_gap = clip_gap
		return
	var u := (b - a).normalized()
	var hand_dir := u.slerp((on - gu.origin).normalized(), 0.4).normalized()
	# the clip's elbow plane: the pole from the shoulder-to-target line's middle out through the clip's elbow
	var mid := (gu.origin + on) * 0.5
	var pole := gl.origin - mid
	pole -= (on - gu.origin).normalized() * pole.dot((on - gu.origin).normalized())
	PersonRig.solve_arm(sk, _bones, "l", Transform3D.IDENTITY, Transform3D.IDENTITY, on, hand_dir, w, 1.0, fist_local,
		pole.normalized() if pole.length_squared() > 1e-8 else Vector3.ZERO)
	held_gap = (sk.get_bone_global_pose(_bones.hand_l) * fist_local).distance_to(on) / fore


## Moves the fist of `side` toward `target` (skeleton space) by `w`, the hand along `hand_dir`, keeping the clip's elbow
## plane (`bones` the arm's indices, `fist_local` the fist's centre in the hand's frame).
static func move_fist(sk: Skeleton3D, bones: Dictionary, side: String, target: Vector3, hand_dir: Vector3, w: float,
		fist_local: Vector3) -> void:
	if w <= 0.0:
		return
	var sh := sk.get_bone_global_pose(bones["upperarm_" + side]).origin
	var el := sk.get_bone_global_pose(bones["lowerarm_" + side]).origin
	var line := (target - sh).normalized()
	var pole := el - (sh + target) * 0.5
	pole -= line * pole.dot(line)
	PersonRig.solve_arm(sk, bones, side, Transform3D.IDENTITY, Transform3D.IDENTITY, target, hand_dir, w, 1.0, fist_local,
		pole.normalized() if pole.length_squared() > 1e-8 else Vector3.ZERO)


## The point of the haft (a -> b) nearest `p`, kept `gap` or more from the right fist's point on it.
static func _on_haft(a: Vector3, b: Vector3, p: Vector3, fist_r: Vector3, gap: float) -> Vector3:
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 1e-8)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	var tr := clampf((fist_r - a).dot(ab) / len2, 0.0, 1.0)
	var g := gap / sqrt(len2)
	if absf(t - tr) < g:
		var below := tr - g
		var above := tr + g
		t = below if (t <= tr and below >= 0.0) or above > 1.0 else above
		t = clampf(t, 0.0, 1.0)
	return a + ab * t


## A haft known by its head only (a point in the right hand's frame, the skeleton's units): from BUTT_SHARE of the
## hand-to-head distance behind the right hand's origin to the head, in the world.
static func haft_from_head(sk: Skeleton3D, head_local: Vector3) -> Array:
	var i := sk.find_bone("hand_r") if sk != null else -1
	if i < 0:
		return [Vector3.INF, Vector3.INF]
	var hand := sk.global_transform * sk.get_bone_global_pose(i)
	var head := hand * head_local
	var back := hand * (-head_local * BUTT_SHARE)
	return [back, head]
