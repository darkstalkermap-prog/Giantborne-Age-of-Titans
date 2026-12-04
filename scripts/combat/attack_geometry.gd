class_name AttackGeometry
extends RefCounted
## Shared attack geometry. The hit sweep (gameplay) and the procedural arm animation
## (presentation) both call these functions, so the swing the player sees is the swing that
## is tested for hits. Angles: yaw > 0 turns toward the actor's right, pitch > 0 points up.

const MAX_PITCH_DEG := 80.0


## Actor-local unit direction (Godot convention: forward is -Z, right is +X, up is +Y).
static func local_direction(yaw_deg: float, pitch_deg: float) -> Vector3:
	var y := deg_to_rad(yaw_deg)
	var p := deg_to_rad(clampf(pitch_deg, -89.0, 89.0))
	return Vector3(sin(y) * cos(p), sin(p), -cos(y) * cos(p))


## (yaw, pitch) along the active arc, f in 0..1. Yaw is linear in f. Pitch is linear from
## pitch_start_deg to pitch_end_deg, unless the arc has pitch_mid_deg: then it follows the
## quadratic through the start, pitch_mid_deg at f = 0.5 and the end, so a swing can dip through
## the front (where a small target stands at the giant's feet) and rise again toward its far
## end (where a tall target stands farther from the shoulder).
static func arc_point(action: ActionDef, f: float) -> Vector2:
	var arc := action.arc
	var p0 := float(arc.get("pitch_start_deg", 0.0))
	var p1 := float(arc.get("pitch_end_deg", 0.0))
	var pitch := lerpf(p0, p1, f)
	if arc.has("pitch_mid_deg"):
		var pm := float(arc.pitch_mid_deg)
		pitch = p0 * (1.0 - f) * (1.0 - 2.0 * f) + pm * 4.0 * f * (1.0 - f) + p1 * f * (2.0 * f - 1.0)
	return Vector2(lerpf(float(arc.get("yaw_start_deg", 0.0)), float(arc.get("yaw_end_deg", 0.0)), f), pitch)


## Arm pose for presentation at any point of an action's timeline.
static func pose_for(action: ActionDef, phase: int, phase_fraction: float, idle: Vector2) -> Vector2:
	if action == null or action.arc.is_empty():
		return idle
	var arc := action.arc
	var windup := Vector2(float(arc.windup_yaw_deg), float(arc.windup_pitch_deg))
	var start := Vector2(float(arc.yaw_start_deg), float(arc.pitch_start_deg))
	var finish := Vector2(float(arc.yaw_end_deg), float(arc.pitch_end_deg))
	var f := clampf(phase_fraction, 0.0, 1.0)
	match phase:
		ActionDef.Phase.WINDUP:
			# Play 1: the anticipation - drawn back fast (eased out) a little past the windup (COIL of the way on from
			# the arc's start), held there as it tightens back to the windup, then driven into the arc's start
			# accelerating (eased in: the arm reaches the blow at speed, not easing into it)
			if action.kind == "heavy":
				# Swing 2: a heavy coils deeper (COIL_HEAVY), drawn back by COIL_AT_HEAVY, and holds there - still
				# tightening a little (HOLD_CREEP) - to HOLD_TO_HEAVY, settles to the windup by DRIVE_AT_HEAVY, then drives
				var deep := windup + (windup - start) * COIL_HEAVY
				if f < COIL_AT_HEAVY:
					var th := f / COIL_AT_HEAVY
					return idle.lerp(deep, 1.0 - (1.0 - th) * (1.0 - th))
				if f < HOLD_TO_HEAVY:
					return deep + (windup - start) * HOLD_CREEP * smoothstep(COIL_AT_HEAVY, HOLD_TO_HEAVY, f)
				var held := windup + (windup - start) * (COIL_HEAVY + HOLD_CREEP)
				if f < DRIVE_AT_HEAVY:
					return held.lerp(windup, smoothstep(HOLD_TO_HEAVY, DRIVE_AT_HEAVY, f))
				var uh := (f - DRIVE_AT_HEAVY) / (1.0 - DRIVE_AT_HEAVY)
				return windup.lerp(start, uh * uh)
			var coil := windup + (windup - start) * COIL
			if f < COIL_AT:
				var t := f / COIL_AT
				return idle.lerp(coil, 1.0 - (1.0 - t) * (1.0 - t))
			if f < DRIVE_AT:
				return coil.lerp(windup, smoothstep(COIL_AT, DRIVE_AT, f))
			var u := (f - DRIVE_AT) / (1.0 - DRIVE_AT)
			return windup.lerp(start, u * u)
		ActionDef.Phase.ACTIVE:
			return arc_point(action, f)
		ActionDef.Phase.RECOVERY:
			# C3b (decision C3b-3): the follow-through - the blow carries on past the arc's end along its own way
			# (FOLLOW_THROUGH of the arc's last fifth, peaking at FOLLOW_PEAK of the recovery), then settles back
			var way := finish - arc_point(action, 0.8)
			var carry := way * FOLLOW_THROUGH * sin(PI * clampf(f / (2.0 * FOLLOW_PEAK), 0.0, 1.0)) * (1.0 - smoothstep(0.0, 1.0, f))
			return finish.lerp(idle, smoothstep(0.0, 1.0, f)) + carry
	return idle


## Play 1: the windup's anticipation (pose_for): drawn back to COIL past the windup pose by COIL_AT of the windup,
## settling to the windup by DRIVE_AT, then driven into the arc. Presentation only: the windup's length is the
## action's, and the tested arc (ACTIVE) is unchanged.
const COIL := 0.12
const COIL_AT := 0.55
const DRIVE_AT := 0.78
## Swing 2: a heavy's anticipation - deeper (COIL_HEAVY past the windup pose, then HOLD_CREEP more as it holds), reached
## by COIL_AT_HEAVY of its (longer) windup, held to HOLD_TO_HEAVY, settled to the windup by DRIVE_AT_HEAVY, then driven
## into the arc. A light's is Play 1's.
const COIL_HEAVY := 0.2
const HOLD_CREEP := 0.04
const COIL_AT_HEAVY := 0.42
const HOLD_TO_HEAVY := 0.66
const DRIVE_AT_HEAVY := 0.82


## C3b: how far a blow carries past its arc's end (a share of the arc's last fifth) and when the carry peaks (a share
## of the recovery). Presentation only: the tested arc is the ACTIVE phase's.
const FOLLOW_THROUGH := 1.1
const FOLLOW_PEAK := 0.22


## Weapon segment in actor-local space: from r0 to r1 metres along `direction` from `pivot`.
static func segment_local(pivot: Vector3, direction: Vector3, r0: float, r1: float) -> PackedVector3Array:
	return PackedVector3Array([pivot + direction * r0, pivot + direction * r1])


static func closest_point_on_segment(a: Vector3, b: Vector3, p: Vector3) -> Vector3:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 1e-10:
		return a
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return a + ab * t
