class_name HollowClips
extends RefCounted
## E3, reworked in E5: the Hollow Titan's clips (decisions E3-1, E5-1), made when his model is: key poses (where the feet
## stand, where the sword's grip is and which way its blade points, where the left hand is, how the spine, neck and head
## bend, how far the hips drop) solved onto the Stormcaller's 23 bones - the legs and arms by two-bone IK with a knee or
## elbow pole, the sword hand turned so the blade points where the key says - and baked at FPS into an AnimationLibrary
## (LIBRARY). No file: the library is plain numbers. Every clip he plays is his own (E5: none of the Stormcaller's), so
## each starts from and returns to the same stance and nothing pops between them.
##
## The keys are joined by a cubic spline (E5), not eased stop to stop: the motion flows through a key unless the key
## says it stops there ("io"), lands an impact ("in": arrives fast and stops dead) or eases in to rest ("out"). His
## weight is an empty suit of iron's: he gathers before a blow (anticipation), the blow runs past where it struck
## (follow-through) and the shell settles after it; his feet stay where they stand unless a key lifts one and sets it
## down again.
##   idle     (3.0, a loop) the king's stance: the feet set wide, the Kingsword held up before his right shoulder, the
##            shell swaying a little, as a thing hung on chains sways
##   dormant  (4.0, a loop) his vigil: down on his right knee, both hands on the pommel of the planted Kingsword
##   wake     (3.6) he lifts his head, rises and draws the sword out of the ground, lifts it and settles into his stance
##   walk     (2.0, a loop) an armoured gait made per frame: the planted foot carried back at the stride's speed, the
##            heel set down and rolled off the toe, the hips dropping onto each step and swaying over the standing foot,
##            the shoulders turning against the hips, the empty left arm swinging
##   run      (1.3, a loop) the same, longer and lower, with a moment off the ground
##   slam     (2.8) the cleave: a step in, the sword lifted two-handed over his right shoulder, brought down into the ground
##   sweep    (2.4) the reap: wound back to his right, the sword swung round low before him and on round to his left
##   chain    (2.8) the thrust: drawn back at his hip, a lunge onto the front foot, the point driven out level
##   call     (3.6) the lash: his arms flung up and wide (gathering the oath-chains), torn down; held while the lash runs
##   roar2    (2.6) the Hollow Call and the unbinding: drawn in, then the helm thrown back and the arms flung down and wide
##   draw     (2.4) his arms drawn in across his breast, then flung wide and back, his breast thrust out (the chains lash
##            out of it: DRAW_HIT), held while they haul, then back
##   embrace  (2.05) a step in, his arms swung wide, then closed low before him (EMBRACE_HIT)
##   echo     (2.75) the sword raised two-handed high, point down, and driven into the ground before him (ECHO_HIT); the
##            shell rings; he wrenches it out
##   reel     (2.0) rocked back onto a step, the sword arm thrown out, the shell rocking before it settles
##   kneel    (0.8) the greave broken: the leg goes and he drops onto that knee, the sword planted at his side
##   rise     (1.2) pushing up off the planted sword back into his stance
##   death    (3.0) the knees go, the arms hang, he sinks onto his knees and his helm drops - then his harness comes apart
##            (HollowRig: the pieces fall from the bones)
## Model space: the Stormcaller's (34 m, facing +Z, his left +X). Presentation only: the clips' times are mapped from
## his actions' phases (StormcallerRig._strike), so no hit frame or telegraph in the simulation depends on them.

const LIBRARY := &"hollow"
const FPS := 30.0
const DRAW_HIT := 1.5
const EMBRACE_HIT := 1.15
const ECHO_HIT := 1.6
## The strikes' keys [start, wound, hit, past, end] (HollowRig reads them as the Stormcaller's manifest keys are read;
## the slam, sweep, chain and call keep the Stormcaller's times, so his actions map onto them as before).
const KEYS := {"draw": [0.0, 1.4, DRAW_HIT, 1.7, 2.4], "embrace": [0.0, 0.7, EMBRACE_HIT, 1.3, 2.05],
	"echo": [0.0, 1.4, ECHO_HIT, 1.75, 2.75], "slam": [0.0, 1.2, 1.65, 2.0, 2.8], "sweep": [0.0, 0.9, 1.25, 1.65, 2.4],
	"chain": [0.0, 1.1, 1.5, 2.0, 2.8], "call": [0.0, 1.2, 1.3, 2.8, 3.6], "kneel_hit": 0.55, "roar2_peak": 1.45}
const LOOPS := ["idle", "dormant", "walk", "run"]
## The gaits (made per frame, not from keys): the clip's length, the ground covered in one cycle (model metres: the rig
## turns distance into the clip's time with it), the share of the cycle a foot stands, how far the hips drop.
const GAITS := {"walk": {"length": 2.0, "stride": 19.0, "duty": 0.63, "drop": 1.1, "bob": 0.42, "lift": 1.7,
		"lean": 5.0, "twist": 7.0, "arm": 2.4, "sway": 0.6},
	"run": {"length": 1.3, "stride": 25.0, "duty": 0.44, "drop": 2.0, "bob": 0.8, "lift": 2.8,
		"lean": 13.0, "twist": 10.0, "arm": 4.0, "sway": 0.5}}
const BONES := ["Root", "pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "clavicle_l", "upperarm_l",
	"lowerarm_l", "hand_l", "thigh_l", "calf_l", "foot_l", "ball_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_r", "calf_r", "foot_r", "ball_r"]
## The ankle to the ball of the foot, and to the heel (model space, the rest pose).
const BALL := Vector3(0.0, -1.45, 3.0)
const HEEL := Vector3(0.0, -1.45, -0.9)

## The stance every clip starts from and returns to (the pose's fields: see solve()). Every field a key may set is here,
## so a field a key leaves out eases back to the stance instead of jumping.
const STANCE := {"pelvis": Vector3(0, -0.75, -0.1), "pelvis_rot": Vector3(0, -4, 0), "spine": Vector3(3, 6, 0),
	"neck": Vector3(-2, -3, 0), "head": Vector3(-4, 0, 0),
	"foot_l": Vector3(4.0, 1.57, 1.6), "foot_r": Vector3(-4.1, 1.57, -1.4), "foot_yaw_l": 10.0, "foot_yaw_r": -18.0,
	"foot_pitch_l": 0.0, "foot_pitch_r": 0.0,
	"knee_l": Vector3(0.25, 0, 1), "knee_r": Vector3(-0.2, 0, 1),
	"grip_r": Vector3(-6.0, 19.6, 5.2), "blade_r": Vector3(0.12, 0.86, 0.5), "pole_r": Vector3(-0.6, -0.6, -0.5),
	"hand_l": Vector3(7.4, 17.6, 2.4), "pole_l": Vector3(0.5, -0.5, -0.7), "two_hand": 0.0, "clav_l": Vector3.ZERO,
	"clav_r": Vector3.ZERO}

static var _cache: Dictionary = {}


## Adds his library to `model`'s AnimationPlayer (made once a run: the same numbers every time).
static func install(model: HollowModel) -> void:
	if model == null or model.player == null or model.skeleton == null:
		return
	var lib: AnimationLibrary = _cache.get("lib")
	if lib == null:
		lib = AnimationLibrary.new()
		var solver := HollowClips.new(model)
		for name: String in clips():
			lib.add_animation(StringName(name), solver.bake(name))
		_cache["lib"] = lib
	if not model.player.has_animation_library(LIBRARY):
		model.player.add_animation_library(LIBRARY, lib)


static func clips() -> PackedStringArray:
	return PackedStringArray(["idle", "dormant", "wake", "walk", "run", "slam", "sweep", "chain", "call", "roar2", "draw",
		"embrace", "echo", "reel", "kneel", "rise", "death"])


static func has(model: StormcallerModel, name: String) -> bool:
	return model != null and model.player != null and model.player.has_animation(StringName(String(LIBRARY) + "/" + name))


static func length_of(model: StormcallerModel, name: String) -> float:
	if not has(model, name):
		return 0.0
	return model.player.get_animation(StringName(String(LIBRARY) + "/" + name)).length


## A gait's ground covered in one cycle, in the model's metres.
static func stride(gait: String) -> float:
	return float((GAITS.get(gait, {}) as Dictionary).get("stride", 0.0))


static func _with(base: Dictionary, fields: Dictionary) -> Dictionary:
	var d := base.duplicate()
	d.merge(fields, true)
	return d


## The keys: [time s, pose (fields over STANCE), how the motion meets the key: "s" flows through it (the default for
## anything else), "io" stops there, "in" arrives fast and stops dead (an impact), "out" eases in to rest there].
static func keys_of(name: String) -> Array:
	var vigil := {"pelvis": Vector3(0, -9.0, -1.4), "pelvis_rot": Vector3(4, 0, 0), "spine": Vector3(12, 0, 0),
		"neck": Vector3(10, 0, 0), "head": Vector3(22, 0, 0),
		"foot_l": Vector3(3.2, 1.57, 6.2), "foot_r": Vector3(-2.7, 1.0, -9.4), "foot_yaw_l": 6.0, "foot_yaw_r": 0.0,
		"foot_pitch_r": -62.0, "knee_l": Vector3(0.1, 0.4, 1), "knee_r": Vector3(0, -0.4, 1),
		"grip_r": Vector3(-0.4, 17.6, 8.6), "blade_r": Vector3(0, -1, 0.04), "pole_r": Vector3(-1, -0.4, -0.4),
		"hand_l": Vector3(0.5, 19.0, 8.6), "pole_l": Vector3(1, -0.4, -0.4), "two_hand": 0.0,
		"clav_l": Vector3(0, 0, -6), "clav_r": Vector3(0, 0, 6)}
	vigil = _with(STANCE, vigil)
	match name:
		"idle":
			# a thing hung on chains: the shell swings a little forward and to his left, lags, comes back
			var sway := _with(STANCE, {"spine": Vector3(4.4, 7.0, 1.3), "neck": Vector3(-1.4, -2.0, -0.9),
				"pelvis": Vector3(0.12, -0.82, -0.06), "grip_r": Vector3(-6.1, 19.9, 5.35),
				"blade_r": Vector3(0.1, 0.87, 0.48), "hand_l": Vector3(7.55, 17.35, 2.75)})
			var back := _with(STANCE, {"spine": Vector3(2.4, 5.4, -0.5), "neck": Vector3(-2.4, -3.6, 0.4),
				"pelvis": Vector3(-0.08, -0.72, -0.12), "grip_r": Vector3(-5.95, 19.5, 5.1), "hand_l": Vector3(7.3, 17.7, 2.25)})
			return [[0.0, STANCE, "s"], [1.2, sway, "s"], [2.2, back, "s"], [3.0, STANCE, "s"]]
		"dormant":
			var still := _with(vigil, {"head": Vector3(24, 1.5, 0), "spine": Vector3(13, 0, 0.6),
				"pelvis": Vector3(0, -9.12, -1.42)})
			return [[0.0, vigil, "s"], [2.0, still, "s"], [4.0, vigil, "s"]]
		"wake":
			var lift := _with(vigil, {"head": Vector3(-6, 0, 0), "neck": Vector3(0, 0, 0), "spine": Vector3(4, 0, 0)})
			var push := _with(vigil, {"head": Vector3(-2, 0, 0), "neck": Vector3(2, 0, 0), "spine": Vector3(20, 0, 0),
				"pelvis": Vector3(0, -8.4, -0.2), "grip_r": Vector3(-0.4, 16.8, 8.9), "hand_l": Vector3(0.5, 18.2, 8.9)})
			var rise := {"pelvis": Vector3(0, -4.6, -0.8), "pelvis_rot": Vector3(2, 0, 0), "spine": Vector3(8, 2, 0),
				"neck": Vector3(0, 0, 0), "head": Vector3(-8, 0, 0),
				"foot_l": Vector3(3.6, 1.57, 4.0), "foot_r": Vector3(-3.4, 1.57, -4.2), "foot_yaw_l": 6.0,
				"foot_pitch_r": -20.0, "knee_l": Vector3(0.1, 0.2, 1), "knee_r": Vector3(0, 0.2, 1),
				"grip_r": Vector3(-1.2, 21.5, 8.2), "blade_r": Vector3(0, -0.97, 0.2), "pole_r": Vector3(-1, -0.4, -0.4),
				"hand_l": Vector3(0.8, 22.6, 8.2), "pole_l": Vector3(1, -0.4, -0.4)}
			var up := _with(STANCE, {"grip_r": Vector3(-3.6, 26.0, 7.0), "blade_r": Vector3(0.05, 0.95, 0.3),
				"hand_l": Vector3(-1.4, 24.4, 7.4), "two_hand": 1.0, "head": Vector3(-10, 0, 0), "spine": Vector3(-5, 2, 0),
				"pelvis": Vector3(0, -0.4, -0.1)})
			var settle := _with(STANCE, {"pelvis": Vector3(0, -1.2, -0.1), "spine": Vector3(5, 6, 0),
				"grip_r": Vector3(-6.0, 19.2, 5.3)})
			return [[0.0, vigil, "io"], [0.9, lift, "s"], [1.25, push, "s"], [1.95, _with(vigil, rise), "s"],
				[2.75, up, "s"], [3.25, settle, "s"], [3.6, STANCE, "io"]]
		"slam":
			# the cleave: a step in on the left foot, the sword lifted two-handed over his right shoulder (his weight
			# back), then the whole shell thrown down after it into the ground; it bites, he wrenches it up and steps back
			var gather := _with(STANCE, {"pelvis": Vector3(0, -1.7, -0.3), "spine": Vector3(9, -6, 0),
				"grip_r": Vector3(-5.0, 18.4, 6.0), "blade_r": Vector3(0.2, 0.7, 0.68), "hand_l": Vector3(-1.0, 18.6, 6.4),
				"two_hand": 0.8, "foot_l": Vector3(4.0, 3.4, 3.4), "foot_pitch_l": 12.0})
			var raised := _with(STANCE, {"pelvis": Vector3(0, -0.9, -1.0), "pelvis_rot": Vector3(-3, -10, 0),
				"spine": Vector3(-12, -18, -3), "neck": Vector3(-2, 8, 0), "head": Vector3(-6, 6, 0),
				"grip_r": Vector3(-3.0, 33.6, -1.6), "blade_r": Vector3(0.15, 0.3, -0.94), "pole_r": Vector3(-1, 0.2, -0.4),
				"hand_l": Vector3(-1.0, 32.0, -0.8), "two_hand": 1.0, "pole_l": Vector3(1, 0.2, -0.4),
				"foot_l": Vector3(3.8, 1.57, 5.6), "foot_yaw_l": 4.0, "foot_pitch_r": 10.0,
				"knee_l": Vector3(0.3, 0, 1)})
			var hit := _with(raised, {"pelvis": Vector3(0, -3.6, 2.2), "pelvis_rot": Vector3(8, 4, 0),
				"spine": Vector3(34, 4, 0), "neck": Vector3(-10, 0, 0), "head": Vector3(-14, 0, 0),
				"grip_r": Vector3(-0.6, 12.4, 12.0), "blade_r": Vector3(0, -0.66, 0.75), "pole_r": Vector3(-1, -0.3, -0.4),
				"pole_l": Vector3(1, -0.3, -0.4), "foot_pitch_r": 22.0, "clav_l": Vector3(0, 0, -4),
				"clav_r": Vector3(0, 0, 4)})
			var bite := _with(hit, {"pelvis": Vector3(0, -4.0, 2.4), "spine": Vector3(38, 4, 0),
				"grip_r": Vector3(-0.6, 11.4, 12.2), "blade_r": Vector3(0, -0.75, 0.66)})
			var wrench := _with(raised, {"pelvis": Vector3(0, -2.2, 1.0), "pelvis_rot": Vector3(2, -4, 0),
				"spine": Vector3(14, -4, 0), "neck": Vector3(-4, 0, 0), "head": Vector3(-6, 0, 0),
				"grip_r": Vector3(-4.0, 18.4, 9.0), "blade_r": Vector3(0.1, 0.55, 0.83), "two_hand": 0.4,
				"hand_l": Vector3(4.0, 17.0, 5.0), "foot_pitch_r": 6.0})
			var step_back := _with(STANCE, {"pelvis": Vector3(0, -1.5, 0.0), "spine": Vector3(5, 4, 0),
				"foot_l": Vector3(4.0, 3.2, 3.6), "foot_pitch_l": 10.0, "grip_r": Vector3(-6.2, 19.0, 5.6)})
			return [[0.0, STANCE, "io"], [0.5, gather, "s"], [1.2, raised, "out"], [1.65, hit, "in"], [2.0, bite, "io"],
				[2.3, wrench, "s"], [2.55, step_back, "s"], [2.8, STANCE, "io"]]
		"sweep":
			# the reap: wound round to his right on his back foot, the sword swung low round before him two-handed and
			# carried on round to his left, his weight following it over onto the front foot
			var wind := _with(STANCE, {"pelvis": Vector3(-1.0, -2.2, -0.6), "pelvis_rot": Vector3(0, -16, 2),
				"spine": Vector3(10, -42, -4), "neck": Vector3(0, 14, 0), "head": Vector3(-6, 16, 0),
				"grip_r": Vector3(-10.0, 21.0, -2.6), "blade_r": Vector3(-0.4, 0.5, -0.77), "pole_r": Vector3(-0.4, -1, 0.2),
				"hand_l": Vector3(-6.6, 20.6, -0.6), "two_hand": 1.0, "pole_l": Vector3(0.6, -1, 0),
				"foot_yaw_r": -30.0, "foot_pitch_l": 8.0})
			var hit := _with(STANCE, {"pelvis": Vector3(0.4, -2.8, 0.8), "pelvis_rot": Vector3(2, 4, 0),
				"spine": Vector3(18, 2, 2), "neck": Vector3(-6, 0, 0), "head": Vector3(-8, -4, 0),
				"grip_r": Vector3(-1.6, 15.8, 11.6), "blade_r": Vector3(0.45, -0.2, 0.87), "pole_r": Vector3(-1, -0.6, 0),
				"hand_l": Vector3(0.0, 15.0, 10.0), "two_hand": 1.0, "pole_l": Vector3(1, -0.6, 0), "foot_yaw_r": -24.0})
			var past := _with(STANCE, {"pelvis": Vector3(1.3, -2.6, 0.9), "pelvis_rot": Vector3(2, 18, -2),
				"spine": Vector3(14, 46, 4), "neck": Vector3(-4, -16, 0), "head": Vector3(-6, -14, 0),
				"grip_r": Vector3(8.4, 16.4, 4.0), "blade_r": Vector3(0.82, -0.12, -0.56), "pole_r": Vector3(0, -1, -0.3),
				"hand_l": Vector3(7.6, 15.4, 2.0), "two_hand": 0.9, "pole_l": Vector3(1, -0.6, -0.4),
				"foot_yaw_r": -8.0, "foot_pitch_r": 14.0, "foot_yaw_l": 18.0})
			var drift := _with(past, {"spine": Vector3(10, 38, 2), "pelvis": Vector3(1.0, -2.0, 0.5),
				"grip_r": Vector3(6.4, 15.0, 3.0), "blade_r": Vector3(0.6, -0.5, -0.6), "two_hand": 0.3,
				"hand_l": Vector3(8.0, 16.4, 2.4)})
			var turn := _with(STANCE, {"pelvis": Vector3(0.3, -1.3, 0.1), "spine": Vector3(5, 14, 0),
				"grip_r": Vector3(-4.0, 18.0, 6.6), "blade_r": Vector3(0.2, 0.6, 0.78)})
			return [[0.0, STANCE, "io"], [0.9, wind, "out"], [1.25, hit, "s"], [1.65, past, "s"], [1.9, drift, "s"],
				[2.2, turn, "s"], [2.4, STANCE, "io"]]
		"chain":
			# the thrust: the sword drawn back level at his right hip, his weight back; a lunge onto the left foot with
			# the point driven out level before him; held; recovered back onto the stance
			var draw_back := _with(STANCE, {"pelvis": Vector3(-0.4, -2.0, -1.4), "pelvis_rot": Vector3(-2, -14, 0),
				"spine": Vector3(2, -30, -2), "neck": Vector3(0, 12, 0), "head": Vector3(-4, 14, 0),
				"grip_r": Vector3(-7.0, 18.0, -4.2), "blade_r": Vector3(0.18, 0.08, 0.98), "pole_r": Vector3(-1, -0.4, -0.6),
				"hand_l": Vector3(5.6, 21.0, 8.0), "pole_l": Vector3(1, -0.6, -0.2), "foot_pitch_l": 6.0})
			var lunge_air := _with(draw_back, {"foot_l": Vector3(4.0, 3.6, 4.8), "foot_pitch_l": 14.0,
				"pelvis": Vector3(-0.2, -1.6, -0.4)})
			var hit := _with(STANCE, {"pelvis": Vector3(0.2, -3.4, 3.4), "pelvis_rot": Vector3(6, 12, 0),
				"spine": Vector3(16, 20, 0), "neck": Vector3(-8, -8, 0), "head": Vector3(-10, -8, 0),
				"grip_r": Vector3(-1.4, 21.0, 15.6), "blade_r": Vector3(0.03, -0.04, 1.0), "pole_r": Vector3(-1, -0.6, 0),
				"hand_l": Vector3(8.6, 19.0, -2.4), "pole_l": Vector3(1, -0.4, 0.2), "clav_r": Vector3(0, 8, 0),
				"foot_l": Vector3(4.0, 1.57, 7.2), "foot_yaw_l": 6.0, "foot_pitch_r": 24.0, "foot_yaw_r": -24.0,
				"knee_l": Vector3(0.3, 0, 1)})
			var held := _with(hit, {"grip_r": Vector3(-1.2, 20.6, 16.2), "pelvis": Vector3(0.2, -3.6, 3.6),
				"spine": Vector3(18, 22, 0)})
			var pull := _with(hit, {"pelvis": Vector3(0, -2.4, 1.6), "spine": Vector3(8, 6, 0),
				"grip_r": Vector3(-5.0, 19.6, 8.0), "blade_r": Vector3(0.1, 0.45, 0.88), "hand_l": Vector3(7.4, 18.0, 1.6),
				"clav_r": Vector3.ZERO, "foot_pitch_r": 8.0})
			var step_back := _with(STANCE, {"pelvis": Vector3(0, -1.4, 0.2), "foot_l": Vector3(4.0, 3.2, 4.0),
				"foot_pitch_l": 10.0, "spine": Vector3(4, 4, 0)})
			return [[0.0, STANCE, "io"], [0.75, draw_back, "s"], [1.1, lunge_air, "out"], [1.5, hit, "in"], [2.0, held, "io"],
				[2.3, pull, "s"], [2.55, step_back, "s"], [2.8, STANCE, "io"]]
		"call":
			# the lash: his arms flung up and wide as if he gathered the oath-chains in his fists, then torn down and in;
			# hunched over, hauling, while the chains whip along the ground; then he straightens
			var gather := _with(STANCE, {"pelvis": Vector3(0, -2.0, -0.4), "spine": Vector3(14, 0, 0),
				"neck": Vector3(6, 0, 0), "head": Vector3(8, 0, 0), "grip_r": Vector3(-3.6, 17.0, 6.6),
				"blade_r": Vector3(0.3, -0.5, 0.8), "hand_l": Vector3(3.6, 17.6, 6.4), "clav_l": Vector3(0, -6, -4),
				"clav_r": Vector3(0, 6, 4)})
			var spread := _with(STANCE, {"pelvis": Vector3(0, -0.2, -0.6), "spine": Vector3(-16, 0, 0),
				"neck": Vector3(-8, 0, 0), "head": Vector3(-14, 0, 0), "grip_r": Vector3(-12.6, 31.0, 1.0),
				"blade_r": Vector3(-0.5, 0.8, -0.3), "pole_r": Vector3(0, -1, -0.4), "hand_l": Vector3(12.0, 31.4, 1.2),
				"pole_l": Vector3(0, -1, -0.4), "clav_l": Vector3(0, 0, 12), "clav_r": Vector3(0, 0, -12),
				"foot_pitch_l": 4.0})
			var tear := _with(STANCE, {"pelvis": Vector3(0, -3.6, 1.0), "pelvis_rot": Vector3(6, 0, 0),
				"spine": Vector3(32, 0, 0), "neck": Vector3(-10, 0, 0), "head": Vector3(-12, 0, 0),
				"grip_r": Vector3(-7.0, 13.2, 7.6), "blade_r": Vector3(-0.4, -0.45, 0.8), "pole_r": Vector3(-1, 0.2, -0.3),
				"hand_l": Vector3(6.8, 13.0, 7.2), "pole_l": Vector3(1, 0.2, -0.3), "clav_l": Vector3(0, 0, -8),
				"clav_r": Vector3(0, 0, 8)})
			var haul := _with(tear, {"pelvis": Vector3(0, -3.2, 0.2), "spine": Vector3(24, 0, 0),
				"grip_r": Vector3(-7.6, 14.6, 4.0), "hand_l": Vector3(7.4, 14.4, 3.6)})
			var haul2 := _with(haul, {"pelvis": Vector3(0, -3.0, -0.3), "spine": Vector3(20, 0, 1),
				"grip_r": Vector3(-7.8, 15.2, 2.6), "hand_l": Vector3(7.6, 15.0, 2.2)})
			var rise := _with(STANCE, {"pelvis": Vector3(0, -1.6, -0.2), "spine": Vector3(8, 4, 0),
				"grip_r": Vector3(-6.4, 18.0, 5.0), "blade_r": Vector3(0, 0.6, 0.8)})
			return [[0.0, STANCE, "io"], [0.4, gather, "s"], [1.2, spread, "out"], [1.3, tear, "in"], [2.0, haul, "s"],
				[2.8, haul2, "s"], [3.25, rise, "s"], [3.6, STANCE, "io"]]
		"roar2":
			# the Hollow Call: drawn in over himself, then the helm thrown back and the arms flung down and wide, the
			# breast thrust out; it shakes in him; he comes back to his stance
			var curl := _with(STANCE, {"pelvis": Vector3(0, -2.2, -0.4), "spine": Vector3(24, 0, 0),
				"neck": Vector3(10, 0, 0), "head": Vector3(16, 0, 0), "grip_r": Vector3(-3.0, 18.2, 7.0),
				"blade_r": Vector3(0.4, 0.6, 0.7), "hand_l": Vector3(2.6, 18.4, 7.0), "clav_l": Vector3(0, -8, -4),
				"clav_r": Vector3(0, 8, 4)})
			var thrown := _with(STANCE, {"pelvis": Vector3(0, -1.0, 0.8), "pelvis_rot": Vector3(-6, 0, 0),
				"spine": Vector3(-22, 0, 0), "neck": Vector3(-14, 0, 0), "head": Vector3(-28, 0, 0),
				"grip_r": Vector3(-12.2, 18.6, -2.4), "blade_r": Vector3(-0.6, -0.5, -0.5), "pole_r": Vector3(0, -1, 0.3),
				"hand_l": Vector3(12.0, 18.8, -2.4), "pole_l": Vector3(0, -1, 0.3), "clav_l": Vector3(0, 10, 6),
				"clav_r": Vector3(0, -10, -6)})
			var shake := _with(thrown, {"spine": Vector3(-24, 1.5, 1), "head": Vector3(-30, 2, 0),
				"grip_r": Vector3(-12.6, 18.2, -2.8), "hand_l": Vector3(12.4, 18.4, -2.8)})
			var back := _with(STANCE, {"pelvis": Vector3(0, -1.5, 0.2), "spine": Vector3(8, 4, 0),
				"head": Vector3(2, 0, 0), "grip_r": Vector3(-6.6, 18.4, 4.6)})
			return [[0.0, STANCE, "io"], [0.9, curl, "out"], [1.45, thrown, "in"], [1.75, shake, "s"], [2.0, thrown, "s"],
				[2.35, back, "s"], [2.6, STANCE, "io"]]
		"draw":
			var gather := _with(STANCE, {"spine": Vector3(18, 0, 0), "neck": Vector3(6, 0, 0), "head": Vector3(10, 0, 0),
				"pelvis": Vector3(0, -2.4, -0.3), "grip_r": Vector3(-1.8, 21.6, 6.0), "blade_r": Vector3(0.6, -0.7, 0.3),
				"hand_l": Vector3(2.2, 22.6, 5.8), "pole_l": Vector3(1, -0.2, -0.5), "pole_r": Vector3(-1, -0.2, -0.5),
				"clav_l": Vector3(0, -8, -4), "clav_r": Vector3(0, 8, 4)})
			var coil := _with(gather, {"spine": Vector3(22, 0, 0), "pelvis": Vector3(0, -2.8, -0.5),
				"head": Vector3(12, 0, 0)})
			var fling := _with(STANCE, {"spine": Vector3(-20, 0, 0), "neck": Vector3(-8, 0, 0), "head": Vector3(-16, 0, 0),
				"pelvis": Vector3(0, -1.2, 1.0), "pelvis_rot": Vector3(-6, 0, 0),
				"grip_r": Vector3(-9.6, 26.5, -2.6), "blade_r": Vector3(-0.55, -0.75, -0.35), "pole_r": Vector3(0, -1, -0.2),
				"hand_l": Vector3(9.8, 27.2, -2.4), "pole_l": Vector3(0, -1, -0.2),
				"clav_l": Vector3(0, 10, 8), "clav_r": Vector3(0, -10, -8), "foot_pitch_l": 6.0})
			var held := _with(fling, {"spine": Vector3(-22, 0, 0), "grip_r": Vector3(-9.8, 26.2, -3.0),
				"hand_l": Vector3(10.0, 26.8, -2.8)})
			var haul := _with(fling, {"spine": Vector3(-14, 0, 0), "grip_r": Vector3(-8.0, 24.0, -4.6),
				"hand_l": Vector3(8.4, 24.6, -4.4), "pelvis": Vector3(0, -2.2, -0.8), "foot_pitch_l": 12.0})
			var settle := _with(STANCE, {"pelvis": Vector3(0, -1.6, -0.3), "spine": Vector3(7, 5, 0),
				"grip_r": Vector3(-6.4, 19.0, 4.8)})
			return [[0.0, STANCE, "io"], [0.6, gather, "s"], [1.2, coil, "s"], [1.4, fling, "in"], [1.5, held, "s"],
				[1.9, haul, "s"], [2.2, settle, "s"], [2.4, STANCE, "io"]]
		"embrace":
			var step := _with(STANCE, {"spine": Vector3(14, 0, 0), "pelvis": Vector3(0, -1.6, 0.4),
				"foot_l": Vector3(4.4, 3.2, 4.0), "foot_pitch_l": 12.0, "grip_r": Vector3(-8.0, 20.0, 5.6),
				"hand_l": Vector3(8.6, 19.6, 4.4)})
			var wide := _with(STANCE, {"spine": Vector3(22, 0, 0), "neck": Vector3(-6, 0, 0), "head": Vector3(-10, 0, 0),
				"pelvis": Vector3(0, -2.6, 0.8), "grip_r": Vector3(-10.4, 20.5, 5.0), "blade_r": Vector3(-0.6, 0.2, 0.75),
				"hand_l": Vector3(10.4, 20.8, 5.0), "pole_l": Vector3(0.6, 0.2, -1), "pole_r": Vector3(-0.6, 0.2, -1),
				"foot_l": Vector3(4.6, 1.57, 5.4), "foot_r": Vector3(-4.6, 1.57, -1.2), "foot_pitch_r": 10.0,
				"clav_l": Vector3(0, 8, 6), "clav_r": Vector3(0, -8, -6)})
			var close := _with(wide, {"spine": Vector3(40, 0, 0), "neck": Vector3(-12, 0, 0), "head": Vector3(-14, 0, 0),
				"pelvis": Vector3(0, -4.4, -0.2), "grip_r": Vector3(-1.6, 12.6, 11.4), "blade_r": Vector3(0.85, -0.1, -0.5),
				"hand_l": Vector3(1.8, 12.8, 11.2), "pole_l": Vector3(1, 0.3, -0.3), "pole_r": Vector3(-1, 0.3, -0.3),
				"clav_l": Vector3(0, -8, -6), "clav_r": Vector3(0, 8, 6), "foot_pitch_r": 18.0})
			var crush := _with(close, {"spine": Vector3(42, 0, 0), "pelvis": Vector3(0, -4.7, -0.3)})
			var open := _with(wide, {"spine": Vector3(16, 0, 0), "pelvis": Vector3(0, -2.2, 0.3),
				"grip_r": Vector3(-7.0, 17.0, 7.0), "blade_r": Vector3(0.2, 0.4, 0.9), "hand_l": Vector3(7.0, 17.0, 6.0),
				"clav_l": Vector3.ZERO, "clav_r": Vector3.ZERO})
			var step_back := _with(STANCE, {"pelvis": Vector3(0, -1.4, 0.1), "foot_l": Vector3(4.2, 3.0, 3.6),
				"foot_pitch_l": 10.0, "spine": Vector3(6, 4, 0)})
			return [[0.0, STANCE, "io"], [0.35, step, "s"], [0.7, wide, "out"], [1.15, close, "in"], [1.3, crush, "io"],
				[1.6, open, "s"], [1.85, step_back, "s"], [2.05, STANCE, "io"]]
		"echo":
			var gather := _with(STANCE, {"pelvis": Vector3(0, -2.0, -0.2), "spine": Vector3(10, 0, 0),
				"grip_r": Vector3(-2.6, 19.0, 7.4), "blade_r": Vector3(0.1, 0.9, 0.4), "hand_l": Vector3(-0.6, 18.0, 7.2),
				"two_hand": 0.9})
			var high := _with(STANCE, {"spine": Vector3(-12, 0, 0), "neck": Vector3(-4, 0, 0), "head": Vector3(-8, 0, 0),
				"pelvis": Vector3(0, -0.2, 0), "grip_r": Vector3(-0.8, 34.5, 5.2), "blade_r": Vector3(0, -0.9, 0.42),
				"hand_l": Vector3(0.6, 33.2, 5.0), "two_hand": 1.0, "pole_l": Vector3(1, 0, -0.3),
				"pole_r": Vector3(-1, 0, -0.3)})
			var drive := _with(high, {"spine": Vector3(26, 0, 0), "neck": Vector3(4, 0, 0), "head": Vector3(6, 0, 0),
				"pelvis": Vector3(0, -3.6, -1.2), "grip_r": Vector3(-0.6, 16.6, 10.6), "blade_r": Vector3(0, -1, 0.1),
				"pole_l": Vector3(1, -0.2, -0.5), "pole_r": Vector3(-1, -0.2, -0.5),
				"foot_l": Vector3(4.4, 1.57, 3.2), "foot_r": Vector3(-4.2, 1.57, -2.2)})
			var sunk := _with(drive, {"pelvis": Vector3(0, -4.0, -1.3), "spine": Vector3(29, 0, 0),
				"grip_r": Vector3(-0.6, 16.0, 10.7)})
			var wrench := _with(drive, {"pelvis": Vector3(0, -2.4, -1.4), "spine": Vector3(4, 0, 0), "head": Vector3(-6, 0, 0),
				"grip_r": Vector3(-1.0, 23.0, 9.0), "blade_r": Vector3(0, -0.6, 0.8)})
			var settle := _with(STANCE, {"pelvis": Vector3(0, -1.5, -0.4), "spine": Vector3(6, 4, 0),
				"grip_r": Vector3(-5.4, 19.8, 5.8)})
			return [[0.0, STANCE, "io"], [0.55, gather, "s"], [1.4, high, "out"], [1.6, drive, "in"], [1.75, sunk, "io"],
				[2.15, wrench, "s"], [2.5, settle, "s"], [2.75, STANCE, "io"]]
		"reel":
			# rocked back: the shell thrown back and to his right, a step back onto the right foot to catch it, the sword
			# arm flung out; it rocks forward past the stance and settles
			var struck := _with(STANCE, {"pelvis": Vector3(-0.6, -1.0, -1.6), "pelvis_rot": Vector3(-6, -8, 4),
				"spine": Vector3(-16, -14, 6), "neck": Vector3(-8, 4, 2), "head": Vector3(-16, 8, 4),
				"grip_r": Vector3(-11.8, 22.0, 1.0), "blade_r": Vector3(-0.6, 0.6, 0.5), "pole_r": Vector3(0, -1, -0.2),
				"hand_l": Vector3(10.0, 22.0, 1.6), "pole_l": Vector3(0, -1, -0.2), "foot_r": Vector3(-4.3, 3.6, -3.6),
				"foot_pitch_r": -10.0, "foot_pitch_l": -10.0})
			var caught := _with(struck, {"pelvis": Vector3(-0.4, -2.4, -2.8), "spine": Vector3(-6, -8, 3),
				"head": Vector3(-6, 4, 2), "foot_r": Vector3(-4.4, 1.57, -5.4), "foot_pitch_r": 0.0, "foot_pitch_l": 0.0,
				"grip_r": Vector3(-10.0, 20.0, 3.0)})
			var rock := _with(caught, {"pelvis": Vector3(-0.1, -2.2, -2.0), "spine": Vector3(12, 2, 0),
				"neck": Vector3(2, 0, 0), "head": Vector3(4, 0, 0), "grip_r": Vector3(-7.0, 18.4, 5.2),
				"blade_r": Vector3(0.1, 0.8, 0.6), "hand_l": Vector3(7.6, 17.0, 3.0)})
			var lift := _with(STANCE, {"pelvis": Vector3(0, -1.5, -0.8), "spine": Vector3(5, 4, 0),
				"foot_r": Vector3(-4.2, 3.2, -3.2), "foot_pitch_r": -6.0})
			return [[0.0, STANCE, "io"], [0.22, struck, "in"], [0.6, caught, "s"], [1.1, rock, "s"], [1.55, lift, "s"],
				[2.0, STANCE, "io"]]
		"kneel":
			var buckle := _with(STANCE, {"pelvis": Vector3(-0.4, -4.4, -0.8), "pelvis_rot": Vector3(4, 0, -4),
				"spine": Vector3(16, 0, -4), "head": Vector3(6, 0, 0), "foot_r": Vector3(-3.4, 3.0, -4.6),
				"foot_pitch_r": -30.0, "grip_r": Vector3(-8.6, 15.4, 4.8), "blade_r": Vector3(-0.2, -0.7, 0.68)})
			var down := _with(vigil, {"head": Vector3(-4, 0, 0), "neck": Vector3(2, 0, 0), "spine": Vector3(16, 0, -3),
				"pelvis": Vector3(-0.2, -9.4, -1.6), "grip_r": Vector3(-8.0, 12.4, 4.4), "blade_r": Vector3(-0.12, -1, 0.1),
				"pole_r": Vector3(-1, 0.2, -0.4), "hand_l": Vector3(4.2, 12.6, 6.6), "pole_l": Vector3(1, 0, -0.2)})
			var settle := _with(down, {"pelvis": Vector3(-0.2, -9.7, -1.5), "spine": Vector3(20, 0, -3),
				"head": Vector3(0, 0, 0), "grip_r": Vector3(-8.0, 12.0, 4.4)})
			return [[0.0, STANCE, "io"], [0.3, buckle, "s"], [0.55, down, "in"], [0.8, settle, "io"]]
		"rise":
			var settle := _with(vigil, {"head": Vector3(0, 0, 0), "neck": Vector3(2, 0, 0), "spine": Vector3(20, 0, -3),
				"pelvis": Vector3(-0.2, -9.7, -1.5), "grip_r": Vector3(-8.0, 12.0, 4.4), "blade_r": Vector3(-0.12, -1, 0.1),
				"pole_r": Vector3(-1, 0.2, -0.4), "hand_l": Vector3(4.2, 12.6, 6.6), "pole_l": Vector3(1, 0, -0.2)})
			var push := _with(settle, {"spine": Vector3(30, 0, -2), "pelvis": Vector3(-0.2, -6.0, -0.4),
				"foot_r": Vector3(-3.4, 2.4, -5.0), "foot_pitch_r": -18.0, "grip_r": Vector3(-8.0, 13.6, 4.4)})
			var up := _with(STANCE, {"pelvis": Vector3(0, -1.6, -0.2), "spine": Vector3(8, 4, 0),
				"grip_r": Vector3(-6.4, 18.6, 5.2), "blade_r": Vector3(0.1, 0.8, 0.6)})
			return [[0.0, settle, "io"], [0.5, push, "s"], [0.95, up, "s"], [1.2, STANCE, "io"]]
		"death":
			var sag := _with(STANCE, {"pelvis": Vector3(0, -3.0, -0.6), "spine": Vector3(14, 3, 3), "neck": Vector3(10, 0, 0),
				"head": Vector3(18, 0, 6), "grip_r": Vector3(-6.4, 14.8, 4.6), "blade_r": Vector3(-0.3, -0.6, 0.75),
				"hand_l": Vector3(6.2, 15.0, 2.4), "knee_l": Vector3(0.3, 0, 1), "knee_r": Vector3(-0.3, 0, 1)})
			var kneel := _with(vigil, {"spine": Vector3(30, 4, 6), "neck": Vector3(16, 0, 0), "head": Vector3(30, 0, 10),
				"foot_l": Vector3(3.6, 1.0, -7.8), "foot_pitch_l": -62.0, "knee_l": Vector3(0, -0.4, 1),
				"pelvis": Vector3(0, -9.6, -2.6), "grip_r": Vector3(-6.0, 6.0, 5.0), "blade_r": Vector3(-0.5, -0.1, 0.85),
				"hand_l": Vector3(5.6, 7.0, 4.4), "pole_l": Vector3(1, 0, -0.5), "pole_r": Vector3(-1, 0, -0.5),
				"two_hand": 0.0})
			var slump := _with(kneel, {"spine": Vector3(33, 4, 7), "head": Vector3(34, 0, 12), "pelvis": Vector3(0, -9.8, -2.7)})
			return [[0.0, STANCE, "io"], [0.9, sag, "s"], [2.0, kneel, "in"], [2.4, slump, "s"], [3.0, kneel, "io"]]
	return [[0.0, STANCE, "io"], [1.0, STANCE, "io"]]


## A gait's pose at `p` (0..1 of its cycle): each foot carried back flat along the ground while it stands (so it does
## not slide: the ground moves under him at the stride's speed), then lifted and swung forward; the heel set down with
## the toe up and rolled off the toe; the hips lowest just after each heel strikes and over the standing foot; the hips
## and the shoulders turning against each other; the left arm swinging against the left leg; the sword carried at his
## shoulder, lagging the body's bob.
static func gait_pose(gait: String, p: float) -> Dictionary:
	var g: Dictionary = GAITS[gait]
	var stride_m := float(g.stride)
	var duty := float(g.duty)
	var run := gait == "run"
	var pose := STANCE.duplicate()
	var c := cos(TAU * p)
	var sn := sin(TAU * p)
	for side: String in ["r", "l"]:
		var q := fposmod(p - (0.0 if side == "r" else 0.5), 1.0)
		var x := -3.3 if side == "r" else 3.3
		var reach := stride_m * duty * 0.5
		var z := 0.0
		var lift := 0.0
		var pitch := 0.0   # + toe down (the heel up), - toe up
		if q < duty:
			var u := q / duty
			z = lerpf(reach, -reach, u) + 0.4
			if u < 0.16:
				pitch = lerpf(-14.0, 0.0, u / 0.16)
			elif u > 0.7:
				pitch = lerpf(0.0, 38.0 if not run else 46.0, (u - 0.7) / 0.3)
		else:
			var w := (q - duty) / (1.0 - duty)
			var e := w * w * (3.0 - 2.0 * w)
			z = lerpf(-reach, reach, e) + 0.4
			lift = float(g.lift) * sin(PI * pow(w, 0.8))
			pitch = lerpf(38.0 if not run else 46.0, -14.0, clampf(w * 1.25, 0.0, 1.0))
		var ankle := Vector3(x, 1.57 + lift, z)
		var turn := Basis(Vector3.RIGHT, deg_to_rad(pitch))
		if q < duty and pitch > 0.0:
			# rolled off the toe: the ball stays where it stands, the ankle rises round it
			var ball := Vector3(x, 1.57, z) + BALL
			ankle = ball - turn * BALL
		elif q < duty and pitch < 0.0:
			var heel := Vector3(x, 1.57, z) + HEEL
			ankle = heel - turn * HEEL
		pose["foot_" + side] = ankle
		pose["foot_pitch_" + side] = pitch
		pose["foot_yaw_" + side] = 7.0 if side == "l" else -9.0
		pose["knee_" + side] = Vector3(0.18 if side == "l" else -0.14, 0, 1)
	# the hips: down onto each heel, up over the standing foot; over to the standing side; turned toward the leading leg
	var drop := float(g.drop) + float(g.bob) * (0.5 + 0.5 * cos(TAU * 2.0 * (p - 0.09)))
	var side_shift := -float(g.sway) * sin(TAU * (p + 0.03))
	pose["pelvis"] = Vector3(side_shift, -drop, 0.3 if run else 0.0)
	var twist := float(g.twist)
	pose["pelvis_rot"] = Vector3(2.0 if run else 0.0, twist * c, 3.0 * sn)
	pose["spine"] = Vector3(float(g.lean) + 1.5 * cos(TAU * 2.0 * (p - 0.12)), -twist * 1.2 * c + 3.0, -2.0 * sn)
	pose["neck"] = Vector3(-2.0 - float(g.lean) * 0.4, twist * 0.5 * c - 2.0, 1.0 * sn)
	pose["head"] = Vector3(-4.0 - float(g.lean) * 0.3, 0.0, 0.0)
	# the left arm against the left leg (forward with the right foot); the sword at his shoulder, bobbing a beat late
	var arm := float(g.arm)
	pose["hand_l"] = Vector3(7.2, 17.2 + 0.5 * absf(c), 2.0 + arm * c)
	pose["pole_l"] = Vector3(0.6, -0.5, -0.6)
	var lag := 0.5 * cos(TAU * 2.0 * (p - 0.2))
	if run:
		pose["grip_r"] = Vector3(-5.4, 18.6 + lag, 7.0 - 1.4 * c)
		pose["blade_r"] = Vector3(0.18, 0.62, 0.76)
	else:
		pose["grip_r"] = Vector3(-6.0, 19.4 + lag, 5.4 - 0.9 * c)
		pose["blade_r"] = Vector3(0.12, 0.84, 0.52)
	return pose


# --------------------------------------------------------------------------- the solver

var _sk: Skeleton3D
var _rest_local: Dictionary = {}   # bone -> Transform3D
var _rest_global: Dictionary = {}
var _parent: Dictionary = {}
var _len: Dictionary = {}
var _grip_local := Vector3.ZERO
var _axis_local := Vector3.UP


func _init(model: HollowModel) -> void:
	_sk = model.skeleton
	for b: String in BONES:
		var i := _sk.find_bone(b)
		if i < 0:
			continue
		_rest_local[b] = _sk.get_bone_rest(i)
		_rest_global[b] = _sk.get_bone_global_rest(i)
		var p := _sk.get_bone_parent(i)
		_parent[b] = _sk.get_bone_name(p) if p >= 0 else ""
	for pair: Array in [["upperarm_l", "lowerarm_l"], ["lowerarm_l", "hand_l"], ["upperarm_r", "lowerarm_r"],
			["lowerarm_r", "hand_r"], ["thigh_l", "calf_l"], ["calf_l", "foot_l"], ["thigh_r", "calf_r"], ["calf_r", "foot_r"]]:
		_len[pair[0]] = ((_rest_global[pair[1]] as Transform3D).origin - (_rest_global[pair[0]] as Transform3D).origin).length()
	var rod: Dictionary = (StormcallerModel.entry().get("pieces", {}) as Dictionary).get("rod", {})
	var hl: Array = rod.get("head_local", [7.3, 7.4, 13.8])
	var bl: Array = rod.get("butt_local", [-9.4, -3.5, -15.8])
	var head := Vector3(float(hl[0]), float(hl[1]), float(hl[2]))
	var butt := Vector3(float(bl[0]), float(bl[1]), float(bl[2]))
	_axis_local = (head - butt).normalized()
	_grip_local = butt + _axis_local * (Vector3(0, 1.3, 0) - butt).dot(_axis_local)


## Bakes clip `name`: its keys joined into a pose a frame (or a gait's pose made per frame), solved, written as rotation
## tracks (and the pelvis's position).
func bake(name: String) -> Animation:
	var gait := GAITS.has(name)
	var keys := [] if gait else keys_of(name)
	var anim := Animation.new()
	var length := float((GAITS[name] as Dictionary).length) if gait else float((keys[keys.size() - 1] as Array)[0])
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if name in LOOPS else Animation.LOOP_NONE
	var tracks := {}
	for b: String in BONES:
		if b == "Root":
			continue
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, NodePath("Skeleton3D:" + b))
		anim.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
		tracks[b] = t
	var pos_track := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pos_track, NodePath("Skeleton3D:pelvis"))
	var frames := int(round(length * FPS))
	var loop := name in LOOPS
	for f in frames + 1:
		var time := minf(float(f) / FPS, length)
		var pose := gait_pose(name, time / length) if gait else pose_at(keys, time, loop)
		var locals := solve(pose)
		for b: String in tracks:
			anim.rotation_track_insert_key(int(tracks[b]), time, (locals[b] as Transform3D).basis.get_rotation_quaternion())
		anim.position_track_insert_key(pos_track, time, (locals["pelvis"] as Transform3D).origin)
	return anim


## The pose at `time`: every field on a cubic (Hermite) curve through the keys. A key's tangents: "io" and "lin" stop
## there (0 in and out); "in" arrives at the speed it left the key before at (a little faster: an impact) and stops dead;
## "out" eases in to rest (0 in) and leaves on the curve; anything else ("s") flows through (Catmull-Rom). The first and
## last keys stop, unless the clip loops.
static func pose_at(keys: Array, time: float, loop := false) -> Dictionary:
	var n := keys.size()
	var i := 0
	while i < n - 2 and float((keys[i + 1] as Array)[0]) < time:
		i += 1
	var j := mini(i + 1, n - 1)
	var t0 := float((keys[i] as Array)[0])
	var t1 := float((keys[j] as Array)[0])
	var span := maxf(t1 - t0, 1e-4)
	var u := clampf((time - t0) / span, 0.0, 1.0)
	var a := _full(keys[i][1])
	var b := _full(keys[j][1])
	var out := {}
	for key: String in a:
		var m0: Variant = _tangent(keys, i, key, false, loop)
		var m1: Variant = _tangent(keys, j, key, true, loop)
		var va: Variant = a[key]
		var vb: Variant = b.get(key, va)
		var u2 := u * u
		var u3 := u2 * u
		var h00 := 2.0 * u3 - 3.0 * u2 + 1.0
		var h10 := u3 - 2.0 * u2 + u
		var h01 := -2.0 * u3 + 3.0 * u2
		var h11 := u3 - u2
		if typeof(va) == TYPE_VECTOR3:
			out[key] = (va as Vector3) * h00 + (m0 as Vector3) * (h10 * span) + (vb as Vector3) * h01 + (m1 as Vector3) * (h11 * span)
		else:
			out[key] = float(va) * h00 + float(m0) * h10 * span + float(vb) * h01 + float(m1) * h11 * span
	return out


static func _full(pose: Dictionary) -> Dictionary:
	var d := STANCE.duplicate()
	d.merge(pose, true)
	return d


static func _value(keys: Array, k: int, key: String) -> Variant:
	return _full(keys[k][1]).get(key, STANCE.get(key, 0.0))


## The tangent (per second) of field `key` at key `k`: arriving there (`arriving`) or leaving it.
static func _tangent(keys: Array, k: int, key: String, arriving: bool, loop: bool) -> Variant:
	var n := keys.size()
	var zero: Variant = Vector3.ZERO if typeof(_value(keys, k, key)) == TYPE_VECTOR3 else 0.0
	var kind := str(keys[k][2])
	var first := k == 0
	var last := k == n - 1
	if (first or last) and not loop:
		return zero
	if kind in ["io", "lin"]:
		return zero
	if kind == "out" and arriving:
		return zero
	if kind == "in":
		if not arriving or first:
			return zero
		var dt := maxf(float(keys[k][0]) - float(keys[k - 1][0]), 1e-4)
		return (_sub(_value(keys, k, key), _value(keys, k - 1, key))) * (1.5 / dt)
	# Catmull-Rom through the neighbours (a loop's first and last keys are one pose: its neighbours wrap)
	var kp := k - 1
	var kn := k + 1
	var tp := 0.0
	var tn := 0.0
	var length := float(keys[n - 1][0])
	if first:
		kp = n - 2
		tp = float(keys[kp][0]) - length
	else:
		tp = float(keys[kp][0])
	if last:
		kn = 1
		tn = length + float(keys[kn][0])
	else:
		tn = float(keys[kn][0])
	return _sub(_value(keys, kn, key), _value(keys, kp, key)) * (1.0 / maxf(tn - tp, 1e-4))


static func _sub(a: Variant, b: Variant) -> Variant:
	if typeof(a) == TYPE_VECTOR3:
		return (a as Vector3) - (b as Vector3)
	return float(a) - float(b)


static func _euler(v: Vector3) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(v.x), deg_to_rad(v.y), deg_to_rad(v.z)), EULER_ORDER_YXZ)


## The shortest turn taking direction `a` onto `b`.
static func _arc(a: Vector3, b: Vector3) -> Basis:
	a = a.normalized()
	b = b.normalized()
	var axis := a.cross(b)
	var s := axis.length()
	var c := a.dot(b)
	if s < 1e-6:
		if c > 0.0:
			return Basis()
		var ortho := a.cross(Vector3.RIGHT if absf(a.x) < 0.9 else Vector3.UP).normalized()
		return Basis(ortho, PI)
	return Basis(axis / s, atan2(s, c))


## A pose's bones: {bone: local Transform3D} (the skeleton's rest locals for what the pose does not move).
func solve(pose: Dictionary) -> Dictionary:
	var g := {}   # bone -> global (model) transform
	g["Root"] = _rest_global["Root"]
	# the pelvis: dropped and turned about its own head
	var pr: Transform3D = _rest_global["pelvis"]
	var pb := _euler(pose.get("pelvis_rot", Vector3.ZERO)) * pr.basis
	g["pelvis"] = Transform3D(pb, pr.origin + (pose.get("pelvis", Vector3.ZERO) as Vector3))
	# the spine: the bend shared out over its three bones, then the neck and the head (model-space turns at each joint)
	var spine: Vector3 = pose.get("spine", Vector3.ZERO)
	var shares := {"spine_01": 0.3, "spine_02": 0.3, "spine_03": 0.4}
	for b: String in ["spine_01", "spine_02", "spine_03"]:
		_fk(g, b, _euler(spine * float(shares[b])))
	_fk(g, "neck_01", _euler(pose.get("neck", Vector3.ZERO)))
	_fk(g, "head", _euler(pose.get("head", Vector3.ZERO)))
	_fk(g, "clavicle_l", _euler(pose.get("clav_l", Vector3.ZERO)))
	_fk(g, "clavicle_r", _euler(pose.get("clav_r", Vector3.ZERO)))
	# the legs: the ankles where the pose sets them, the knees toward their poles, the feet level (turned by yaw, pitch)
	for s: String in ["l", "r"]:
		var foot_at: Vector3 = pose.get("foot_" + s, (_rest_global["foot_" + s] as Transform3D).origin)
		_limb(g, "thigh_" + s, "calf_" + s, foot_at, pose.get("knee_" + s, Vector3.BACK))
		var turn := _euler(Vector3(float(pose.get("foot_pitch_" + s, 0.0)), float(pose.get("foot_yaw_" + s, 0.0)), 0.0))
		var fr: Transform3D = _rest_global["foot_" + s]
		g["foot_" + s] = Transform3D(turn * fr.basis, ((g["calf_" + s] as Transform3D) * (_rest_local["foot_" + s] as Transform3D)).origin)
		_fk(g, "ball_" + s, Basis())
	# the sword arm: its grip where the pose sets it, the blade along blade_r (a few passes: the hand's turn moves the
	# grip off the wrist)
	var grip: Vector3 = pose.get("grip_r", Vector3(-6, 19, 5))
	var blade: Vector3 = (pose.get("blade_r", Vector3.UP) as Vector3).normalized()
	var wrist := grip - blade * 1.4
	for _pass in 4:
		_limb(g, "upperarm_r", "lowerarm_r", wrist, pose.get("pole_r", Vector3(-1, -0.5, -0.5)))
		var h0 := (g["lowerarm_r"] as Transform3D) * (_rest_local["hand_r"] as Transform3D)
		var hb := _arc(h0.basis * _axis_local, blade) * h0.basis
		g["hand_r"] = Transform3D(hb, h0.origin)
		var got := (g["hand_r"] as Transform3D) * _grip_local
		wrist += grip - got
	# the left hand: on the grip below the right (two_hand), else where the pose sets it
	var two := float(pose.get("two_hand", 0.0))
	var lh: Vector3 = pose.get("hand_l", (_rest_global["hand_l"] as Transform3D).origin)
	if two > 0.0:
		var hr: Transform3D = g["hand_r"]
		var on_grip := hr * (_grip_local - _axis_local * 1.7) + (hr.basis * _axis_local).cross(Vector3.UP).normalized() * 0.4
		lh = lh.lerp(on_grip, two)
	_limb(g, "upperarm_l", "lowerarm_l", lh, pose.get("pole_l", Vector3(1, -0.5, -0.5)))
	var hl := (g["lowerarm_l"] as Transform3D) * (_rest_local["hand_l"] as Transform3D)
	if two > 0.0:
		var hr2: Transform3D = g["hand_r"]
		hl.basis = _arc(hl.basis * _axis_local, hr2.basis * _axis_local).slerp(Basis(), 1.0 - two) * hl.basis
	g["hand_l"] = hl
	var out := {}
	for b: String in BONES:
		if not g.has(b):
			continue
		var p := str(_parent.get(b, ""))
		out[b] = (g[p] as Transform3D).affine_inverse() * (g[b] as Transform3D) if p != "" and g.has(p) else g[b]
	return out


## A bone posed from its parent by its rest local, then turned by `turn` (model space) about its own head.
func _fk(g: Dictionary, b: String, turn: Basis) -> void:
	var p := str(_parent[b])
	var t := (g[p] as Transform3D) * (_rest_local[b] as Transform3D)
	g[b] = Transform3D(turn * t.basis, t.origin)


## A two-bone limb (upper, lower) reaching `target` with its middle joint toward `pole` (model directions).
func _limb(g: Dictionary, upper: String, lower: String, target: Vector3, pole: Vector3) -> void:
	var p := str(_parent[upper])
	var u0 := (g[p] as Transform3D) * (_rest_local[upper] as Transform3D)
	var s := u0.origin
	var a := float(_len[upper])
	var b := float(_len[lower])
	var to := target - s
	var d := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.01)
	var along := to.normalized()
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var perp := pole - along * pole.dot(along)
	if perp.length() < 1e-4:
		perp = along.cross(Vector3.RIGHT).normalized()
	perp = perp.normalized()
	var elbow := s + along * a * cos_a + perp * a * sqrt(1.0 - cos_a * cos_a)
	var ub := _arc(u0.basis.y, elbow - s) * u0.basis
	g[upper] = Transform3D(ub, s)
	var l0 := (g[upper] as Transform3D) * (_rest_local[lower] as Transform3D)
	var end := s + along * d
	var lb := _arc(l0.basis.y, end - l0.origin) * l0.basis
	g[lower] = Transform3D(lb, l0.origin)
