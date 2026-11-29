class_name WorldbreakerClips
extends RefCounted
## F1 (decision F1-2): the Worldbreaker's clips, made when his model is - key poses (where the feet stand, where each
## wrist is and how the hand turns on it, which way the elbows and knees point, how the spine, neck and head bend, how
## far the hips drop) solved onto the Stormcaller's 23 bones (the legs and arms by two-bone IK toward a pole) and baked at
## FPS into an AnimationLibrary (LIBRARY). No file: plain numbers. Every clip is his own (none of another titan's); each
## starts from and returns to his stance.
##
## The keys are joined by a cubic spline (as E5's HollowClips: a key flows through unless it says "io" (stops there),
## "in" (an impact: arrives fast and stops dead) or "out" (eases in to rest)). His weight is a mountain's: everything
## gathers long before it moves (anticipation), a blow carries on past where it lands and drags his body after it
## (follow-through), and he settles heavily after. His feet stay planted unless a key lifts one and sets it down.
##   idle     (4.0, loop) his stance: hunched, the weight forward on bent knees, the arms hanging heavy before his thighs,
##            breathing slow and deep (the chest lifting, the shoulders rising with it), the head turning a little
##   dormant  (4.0, loop) crouched at the foot of the cliff like an outcrop of it: down on his right knee, the left
##            forearm across the left knee, the right hand on the ground, the head bowed
##   wake     (5.2) the head lifts; the right hand pushes off the ground; he rises, straightens, throws his head back and
##            his arms out and roars; settles into his stance
##   walk     (2.6, loop) a gait made per frame: the planted foot carried back at the stride's speed, heel-strike and
##            toe-off, the hips dropping onto each step and over the standing foot, the shoulders against the hips, both
##            arms swinging heavy against the legs
##   run      (1.6, loop) the same, longer and lower, leaning into it
##   hammer   (3.0) both hands lifted together over his head, his back arched - and brought down as one into the ground
##            ahead, his body following them down; he heaves himself up off them
##   backhand (2.6) the right arm wound across his body to his left hip, swung out and round low at knee height, carried
##            on behind him, his weight turning after it
##   stomp    (2.4) the right knee lifted high (the arms out for balance), the foot driven down; he settles onto it
##   heave    (3.2) he stoops, tears a boulder out of the ground with both hands, lifts it to his chest and up over his
##            right shoulder and throws it overhand; follows through bent over it
##   cast     (2.6) the last chain swung round over his head on his left arm and thrown at the giant
##   haul     (2.6) the chain hauled in hand over hand, his weight sitting back on it
##   grasp    (3.4) he leans in with both hands reaching wide and low, closes them on what the chain holds and slams it
##            down; he straightens
##   rupture  (2.8) the right fist raised and driven into the ground beside him: the ground splits away from it
##   roar     (3.0) his wrath: curled in over himself, then reared up, his head thrown back and his arms flung wide
##   sunder   (3.4) both hands clawed into the rock on his breast and the breaststone torn off and flung aside; a roar
##   reel     (2.0) rocked back onto a step, the arms thrown out, swaying back over his feet
##   kneel    (0.9) a fetter broken (or pulled down by his chain): the right leg goes and he drops onto that knee, the
##            right hand slapped down onto the ground
##   rise     (1.4) the hand pushes off the ground; he gets up
##   death    (4.5) the knees go; down onto them, onto his hands, his head sinking; he settles as still as the stone he
##            came out of
## Model space: the Stormcaller's (34 m, facing +Z, his left +X). Presentation only: the clips' times are mapped from his
## actions' phases (StormcallerRig._strike through KEYS), so no hit frame or telegraph in the simulation depends on them.

const LIBRARY := &"worldbreaker"
const FPS := 30.0
## The strikes' keys [start, wound, hit, past, end] (WorldbreakerRig maps his actions' phases onto them).
const KEYS := {"hammer": [0.0, 1.5, 1.95, 2.3, 3.0], "backhand": [0.0, 1.1, 1.45, 1.8, 2.6],
	"stomp": [0.0, 1.0, 1.25, 1.5, 2.4], "heave": [0.0, 2.1, 2.35, 2.7, 3.2], "cast": [0.0, 1.2, 1.5, 1.8, 2.6],
	"haul": [0.0, 0.35, 0.4, 2.0, 2.6], "grasp": [0.0, 2.0, 2.4, 2.75, 3.4], "rupture": [0.0, 1.2, 1.5, 1.8, 2.8],
	"kneel_hit": 0.6, "roar_peak": 1.4, "sunder_peak": 1.6}
const STRIKES := ["hammer", "backhand", "stomp", "heave", "cast", "haul", "grasp", "rupture"]
const LOOPS := ["idle", "dormant", "walk", "run"]
const GAITS := {"walk": {"length": 2.6, "stride": 17.0, "duty": 0.64, "drop": 1.35, "bob": 0.5, "lift": 1.9,
		"lean": 15.0, "twist": 8.0, "arm": 2.6, "sway": 0.75},
	"run": {"length": 1.6, "stride": 24.0, "duty": 0.46, "drop": 2.3, "bob": 0.9, "lift": 3.0,
		"lean": 22.0, "twist": 11.0, "arm": 4.4, "sway": 0.55}}
const BONES := ["Root", "pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "clavicle_l", "upperarm_l",
	"lowerarm_l", "hand_l", "thigh_l", "calf_l", "foot_l", "ball_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_r", "calf_r", "foot_r", "ball_r"]
const BALL := Vector3(0.0, -1.45, 3.0)
const HEEL := Vector3(0.0, -1.45, -0.9)

## The stance every clip starts from and returns to. Every field a key may set is here.
const STANCE := {"pelvis": Vector3(0, -0.85, 0.2), "pelvis_rot": Vector3(4, 0, 0), "spine": Vector3(8, 0, 0),
	"neck": Vector3(-4, 0, 0), "head": Vector3(-7, 0, 0),
	"foot_l": Vector3(4.3, 1.57, 1.0), "foot_r": Vector3(-4.2, 1.57, -0.8), "foot_yaw_l": 12.0, "foot_yaw_r": -14.0,
	"foot_pitch_l": 0.0, "foot_pitch_r": 0.0, "knee_l": Vector3(0.3, 0, 1), "knee_r": Vector3(-0.3, 0, 1),
	"hand_l": Vector3(6.5, 18.8, 3.7), "pole_l": Vector3(0.6, -0.1, -0.8), "wrist_l": Vector3(0, 0, 0),
	"hand_r": Vector3(-6.5, 18.7, 3.5), "pole_r": Vector3(-0.6, -0.1, -0.8), "wrist_r": Vector3(0, 0, 0),
	"clav_l": Vector3.ZERO, "clav_r": Vector3.ZERO}

static var _cache: Dictionary = {}


static func install(model: WorldbreakerModel) -> void:
	if model == null or model.player == null or model.skeleton == null:
		return
	var lib: AnimationLibrary = _cache.get("lib")
	if lib == null:
		lib = AnimationLibrary.new()
		var solver := WorldbreakerClips.new(model.skeleton)
		for name: String in clips():
			lib.add_animation(StringName(name), solver.bake(name))
		_cache["lib"] = lib
	if not model.player.has_animation_library(LIBRARY):
		model.player.add_animation_library(LIBRARY, lib)


static func clips() -> PackedStringArray:
	return PackedStringArray(["idle", "dormant", "wake", "walk", "run", "hammer", "backhand", "stomp", "heave", "cast",
		"haul", "grasp", "rupture", "roar", "sunder", "reel", "kneel", "rise", "death"])


static func has(model: StormcallerModel, name: String) -> bool:
	return model != null and model.player != null and model.player.has_animation(StringName(String(LIBRARY) + "/" + name))


static func length_of(model: StormcallerModel, name: String) -> float:
	if not has(model, name):
		return 0.0
	return model.player.get_animation(StringName(String(LIBRARY) + "/" + name)).length


static func stride(gait: String) -> float:
	return float((GAITS.get(gait, {}) as Dictionary).get("stride", 0.0))


static func _with(base: Dictionary, fields: Dictionary) -> Dictionary:
	var d := base.duplicate()
	d.merge(fields, true)
	return d


## The kneel's last pose (the topple's held frame; the builder carries his hurtboxes down by it).
static func kneel_pose() -> Dictionary:
	var k: Array = keys_of("kneel")
	return _full((k[k.size() - 1] as Array)[1])


static func keys_of(name: String) -> Array:
	var S := STANCE
	# down on the right knee, the left foot planted before him (the dormant crouch, the kneel and the death share it)
	# (G1: his head lifted to glare at the giant over his breast, so a blow at his lowered breast meets it, not his head)
	var knelt := _with(S, {"pelvis": Vector3(0, -8.9, -1.2), "pelvis_rot": Vector3(8, 0, 0), "spine": Vector3(24, 0, 0),
		"neck": Vector3(-14, 0, 0), "head": Vector3(-16, 0, 0),
		"foot_l": Vector3(4.0, 1.57, 6.0), "foot_yaw_l": 8.0, "foot_r": Vector3(-3.0, 1.05, -9.3), "foot_yaw_r": -4.0,
		"foot_pitch_r": -62.0, "knee_l": Vector3(0.2, 0.4, 1), "knee_r": Vector3(-0.1, -0.4, 1),
		"hand_l": Vector3(4.4, 13.6, 6.8), "pole_l": Vector3(1, 0.1, -0.4), "wrist_l": Vector3(40, 0, 0),
		"hand_r": Vector3(-6.4, 2.4, 8.4), "pole_r": Vector3(-1, 0.3, -0.5), "wrist_r": Vector3(-30, 0, 0)})
	match name:
		"idle":
			var inhale := _with(S, {"spine": Vector3(9.5, 1.0, 0.4), "neck": Vector3(-5, -2, 0), "head": Vector3(-8.5, -3, 0),
				"pelvis": Vector3(0.06, -1.0, 0.22), "hand_l": Vector3(6.75, 19.2, 3.55), "hand_r": Vector3(-6.7, 19.1, 3.4),
				"clav_l": Vector3(0, 0, 3), "clav_r": Vector3(0, 0, -3)})
			var hold := _with(inhale, {"spine": Vector3(10.0, 0.5, 0.2), "head": Vector3(-8, -1, 0)})
			var exhale := _with(S, {"spine": Vector3(13.5, -1.0, -0.3), "neck": Vector3(-6.5, 1.5, 0), "head": Vector3(-9.5, 2.5, 0),
				"pelvis": Vector3(-0.05, -1.2, 0.27), "hand_l": Vector3(6.4, 18.55, 3.85), "hand_r": Vector3(-6.4, 18.5, 3.6)})
			return [[0.0, S, "s"], [1.4, inhale, "s"], [2.0, hold, "s"], [3.3, exhale, "s"], [4.0, S, "s"]]
		"dormant":
			var crouch := _with(knelt, {"spine": Vector3(40, 0, 3), "neck": Vector3(14, 0, 0), "head": Vector3(26, 4, 0),
				"pelvis": Vector3(0, -9.3, -1.6), "hand_l": Vector3(3.2, 11.6, 6.4), "wrist_l": Vector3(20, 0, 10),
				"hand_r": Vector3(-5.6, 2.3, 7.6), "clav_l": Vector3(0, -6, -6), "clav_r": Vector3(0, 6, 6)})
			var deep := _with(crouch, {"spine": Vector3(41.5, 0, 3), "head": Vector3(27, 3, 0), "pelvis": Vector3(0, -9.45, -1.6)})
			return [[0.0, crouch, "s"], [2.2, deep, "s"], [4.0, crouch, "s"]]
		"wake":
			var crouch := _with(knelt, {"spine": Vector3(40, 0, 3), "neck": Vector3(14, 0, 0), "head": Vector3(26, 4, 0),
				"pelvis": Vector3(0, -9.3, -1.6), "hand_l": Vector3(3.2, 11.6, 6.4), "wrist_l": Vector3(20, 0, 10),
				"hand_r": Vector3(-5.6, 2.3, 7.6), "clav_l": Vector3(0, -6, -6), "clav_r": Vector3(0, 6, 6)})
			var lift := _with(crouch, {"neck": Vector3(-4, 0, 0), "head": Vector3(-14, -6, 0), "spine": Vector3(34, 0, 2)})
			var press := _with(crouch, {"spine": Vector3(46, 0, -2), "neck": Vector3(-6, 0, 0), "head": Vector3(-16, 0, 0),
				"pelvis": Vector3(0, -8.4, -0.8), "hand_r": Vector3(-5.8, 2.4, 8.2), "hand_l": Vector3(4.6, 12.6, 7.4),
				"clav_r": Vector3(0, 10, 4)})
			var half := {"pelvis": Vector3(0, -4.8, -0.6), "pelvis_rot": Vector3(10, 0, 0), "spine": Vector3(30, 0, 0),
				"neck": Vector3(-6, 0, 0), "head": Vector3(-12, 0, 0),
				"foot_l": Vector3(4.2, 1.57, 4.2), "foot_r": Vector3(-3.6, 1.57, -4.4), "foot_pitch_r": -25.0,
				"knee_l": Vector3(0.25, 0.2, 1), "knee_r": Vector3(-0.2, 0.2, 1),
				"hand_l": Vector3(5.8, 15.4, 7.0), "hand_r": Vector3(-7.0, 11.0, 7.0), "wrist_r": Vector3(-20, 0, 0)}
			var tall := _with(S, {"pelvis": Vector3(0, -0.6, -0.2), "pelvis_rot": Vector3(-2, 0, 0), "spine": Vector3(-6, 0, 0),
				"neck": Vector3(-10, 0, 0), "head": Vector3(-14, 0, 0), "hand_l": Vector3(7.2, 19.6, 2.4),
				"hand_r": Vector3(-7.2, 19.6, 2.4)})
			var roar := _with(tall, {"spine": Vector3(-16, 0, 0), "neck": Vector3(-14, 0, 0), "head": Vector3(-26, 0, 0),
				"pelvis": Vector3(0, -1.5, 0.3), "hand_l": Vector3(11.6, 22.0, 1.2), "pole_l": Vector3(0.2, -1, -0.3),
				"hand_r": Vector3(-11.6, 22.0, 1.2), "pole_r": Vector3(-0.2, -1, -0.3), "wrist_l": Vector3(0, 0, -30),
				"wrist_r": Vector3(0, 0, 30), "clav_l": Vector3(0, 8, 10), "clav_r": Vector3(0, -8, -10)})
			var shake := _with(roar, {"head": Vector3(-28, 3, 2), "spine": Vector3(-17, 1, 1)})
			var settle := _with(S, {"pelvis": Vector3(0, -1.6, 0.4), "spine": Vector3(15, 0, 0), "head": Vector3(-6, 0, 0)})
			return [[0.0, crouch, "io"], [1.3, lift, "s"], [2.0, press, "out"], [2.9, _with(knelt, half), "s"],
				[3.6, tall, "s"], [4.05, roar, "in"], [4.35, shake, "s"], [4.7, roar, "s"], [5.0, settle, "s"], [5.2, S, "io"]]
		"hammer":
			# both hands lifted together, the back arched over them, his weight going back onto the right foot; then the
			# whole of him thrown down after them into the ground ahead; they bite; he heaves himself up
			var gather := _with(S, {"pelvis": Vector3(0, -2.0, -0.2), "spine": Vector3(20, 0, 0), "head": Vector3(-14, 0, 0),
				"hand_l": Vector3(1.6, 22.6, 6.6), "hand_r": Vector3(-1.6, 22.6, 6.6), "pole_l": Vector3(1, -0.4, -0.3),
				"pole_r": Vector3(-1, -0.4, -0.3), "wrist_l": Vector3(-20, 0, 40), "wrist_r": Vector3(-20, 0, -40),
				"foot_l": Vector3(4.3, 3.4, 3.2), "foot_pitch_l": 10.0})
			var raised := _with(S, {"pelvis": Vector3(0, -1.0, -1.4), "pelvis_rot": Vector3(-4, 0, 0),
				"spine": Vector3(-20, 0, 0), "neck": Vector3(-6, 0, 0), "head": Vector3(-14, 0, 0),
				"hand_l": Vector3(1.9, 37.6, -1.0), "hand_r": Vector3(-1.9, 37.6, -1.0), "pole_l": Vector3(1, 0.3, 0.2),
				"pole_r": Vector3(-1, 0.3, 0.2), "wrist_l": Vector3(-30, 0, 50), "wrist_r": Vector3(-30, 0, -50),
				"clav_l": Vector3(0, 0, 30), "clav_r": Vector3(0, 0, -30), "foot_l": Vector3(4.3, 1.57, 5.4),
				"foot_yaw_l": 6.0, "knee_l": Vector3(0.3, 0, 1), "foot_pitch_r": 8.0})
			var hit := _with(raised, {"pelvis": Vector3(0, -5.0, 2.4), "pelvis_rot": Vector3(16, 0, 0),
				"spine": Vector3(56, 0, 0), "neck": Vector3(-24, 0, 0), "head": Vector3(-20, 0, 0),
				"hand_l": Vector3(1.4, 2.2, 14.6), "hand_r": Vector3(-1.4, 2.2, 14.6), "pole_l": Vector3(1, 0.4, -0.2),
				"pole_r": Vector3(-1, 0.4, -0.2), "wrist_l": Vector3(20, 0, 50), "wrist_r": Vector3(20, 0, -50),
				"clav_l": Vector3(0, -4, -6), "clav_r": Vector3(0, 4, 6), "foot_pitch_r": 26.0})
			var bite := _with(hit, {"pelvis": Vector3(0, -5.4, 2.6), "spine": Vector3(60, 0, 1), "hand_l": Vector3(1.4, 1.7, 14.8),
				"hand_r": Vector3(-1.4, 1.7, 14.8)})
			var heave_up := _with(hit, {"pelvis": Vector3(0, -3.6, 1.2), "spine": Vector3(38, 0, 0), "neck": Vector3(-14, 0, 0),
				"hand_l": Vector3(3.4, 9.0, 11.6), "hand_r": Vector3(-3.4, 9.0, 11.6), "wrist_l": Vector3(0, 0, 10),
				"wrist_r": Vector3(0, 0, -10), "clav_l": Vector3.ZERO, "clav_r": Vector3.ZERO, "foot_pitch_r": 10.0})
			var step_back := _with(S, {"pelvis": Vector3(0, -1.8, 0.4), "spine": Vector3(18, 0, 0),
				"foot_l": Vector3(4.3, 3.2, 3.0), "foot_pitch_l": 10.0})
			return [[0.0, S, "io"], [0.55, gather, "s"], [1.5, raised, "out"], [1.95, hit, "in"], [2.3, bite, "io"],
				[2.6, heave_up, "s"], [2.85, step_back, "s"], [3.0, S, "io"]]
		"backhand":
			# F2: the wind-up as a backhand is thrown - the right arm drawn across his chest to his left shoulder, the
			# elbow up and the back of the fist leading, the trunk coiled away from the blow over a bent left knee while
			# the head stays on the giant; the left arm drawn back low for balance (F1's had the fist parked at his hip)
			var gather := _with(S, {"pelvis": Vector3(0.4, -1.6, 0.0), "pelvis_rot": Vector3(4, 10, 0), "spine": Vector3(12, 18, 2),
				"neck": Vector3(-4, -10, 0), "head": Vector3(-8, -10, 0),
				"hand_r": Vector3(0.6, 21.0, 6.2), "pole_r": Vector3(-0.4, 0.4, -0.8), "wrist_r": Vector3(0, -20, 0),
				"hand_l": Vector3(7.4, 18.0, 1.0)})
			var wind := _with(S, {"pelvis": Vector3(1.0, -2.6, -0.3), "pelvis_rot": Vector3(5, 24, 2), "spine": Vector3(14, 40, 6),
				"neck": Vector3(-6, -24, 0), "head": Vector3(-10, -26, 0),
				"hand_r": Vector3(7.2, 25.8, 0.8), "pole_r": Vector3(0.3, 0.7, -0.7), "wrist_r": Vector3(0, -40, 10),
				"clav_r": Vector3(0, 8, 6), "hand_l": Vector3(8.2, 16.4, -3.6), "pole_l": Vector3(0.7, -0.2, -0.7),
				"knee_l": Vector3(0.5, 0, 1), "foot_pitch_r": 16.0, "foot_yaw_r": -2.0})
			var hit := _with(S, {"pelvis": Vector3(-0.6, -3.2, 1.0), "pelvis_rot": Vector3(8, -8, 0), "spine": Vector3(30, -18, -6),
				"neck": Vector3(-14, 8, 0), "head": Vector3(-10, 8, 0),
				"hand_r": Vector3(-13.6, 10.4, 6.4), "pole_r": Vector3(0, 1, -0.4), "wrist_r": Vector3(0, 20, 0),
				"hand_l": Vector3(6.6, 17.6, 5.4), "clav_r": Vector3(0, -6, 0), "foot_pitch_l": 12.0})
			var past := _with(S, {"pelvis": Vector3(-1.0, -2.8, 0.2), "pelvis_rot": Vector3(6, -26, 0), "spine": Vector3(24, -46, -4),
				"neck": Vector3(-10, 22, 0), "head": Vector3(-10, 18, 0),
				"hand_r": Vector3(-10.4, 13.2, -5.4), "pole_r": Vector3(0, 1, 0.5), "wrist_r": Vector3(0, 10, 0),
				"hand_l": Vector3(4.4, 18.6, 7.2), "foot_pitch_l": 18.0, "foot_yaw_l": 24.0})
			var drift := _with(past, {"spine": Vector3(20, -38, -3), "hand_r": Vector3(-9.2, 14.6, -3.6),
				"pelvis": Vector3(-0.8, -2.2, 0.2)})
			var turn := _with(S, {"pelvis": Vector3(-0.2, -1.5, 0.3), "spine": Vector3(14, -12, 0),
				"hand_r": Vector3(-7.0, 17.6, 2.2)})
			return [[0.0, S, "io"], [0.55, gather, "s"], [1.1, wind, "out"], [1.45, hit, "s"], [1.8, past, "s"],
				[2.05, drift, "s"], [2.35, turn, "s"], [2.6, S, "io"]]
		"stomp":
			var shift := _with(S, {"pelvis": Vector3(1.4, -1.6, 0.2), "pelvis_rot": Vector3(5, 0, 5), "spine": Vector3(10, 0, -6),
				"hand_l": Vector3(8.6, 20.4, 3.0), "hand_r": Vector3(-8.0, 20.0, 3.0)})
			var lifted := _with(S, {"pelvis": Vector3(1.6, -0.8, -0.4), "pelvis_rot": Vector3(-4, 0, 6), "spine": Vector3(4, 0, -8),
				"neck": Vector3(-4, 0, 0), "head": Vector3(-6, 0, 0),
				"foot_r": Vector3(-3.6, 10.4, 4.8), "foot_pitch_r": 10.0, "knee_r": Vector3(-0.2, 0.6, 1),
				"hand_l": Vector3(11.0, 23.6, 2.4), "pole_l": Vector3(0.3, -1, -0.3),
				"hand_r": Vector3(-10.6, 23.2, 2.0), "pole_r": Vector3(-0.3, -1, -0.3), "wrist_l": Vector3(0, 0, -20),
				"wrist_r": Vector3(0, 0, 20)})
			var hit := _with(S, {"pelvis": Vector3(-0.3, -3.6, 1.4), "pelvis_rot": Vector3(10, 0, -2), "spine": Vector3(26, 0, 2),
				"neck": Vector3(-14, 0, 0), "head": Vector3(-14, 0, 0),
				"foot_r": Vector3(-4.0, 1.57, 6.2), "foot_pitch_r": 0.0, "knee_r": Vector3(-0.3, 0, 1),
				"hand_l": Vector3(8.0, 15.6, 6.6), "hand_r": Vector3(-8.0, 15.2, 7.0), "foot_pitch_l": 14.0})
			var sink := _with(hit, {"pelvis": Vector3(-0.3, -4.0, 1.5), "spine": Vector3(28, 0, 2)})
			var settle := _with(S, {"pelvis": Vector3(-0.2, -1.8, 0.6), "foot_r": Vector3(-4.0, 1.57, 3.0),
				"spine": Vector3(16, 0, 0)})
			return [[0.0, S, "io"], [0.45, shift, "s"], [1.0, lifted, "out"], [1.25, hit, "in"], [1.5, sink, "io"],
				[2.0, settle, "s"], [2.4, _with(S, {"foot_r": Vector3(-4.0, 1.57, 3.0)}), "io"]]
		"heave":
			# F2: the stoop as a man lifts a stone - feet split, the hips pushed back and the back hinged over them
			# (not a frog's squat), the head up on the ground ahead, both hands down at the ground between his feet;
			# the tear drives up from the legs with the rock hugged in
			var stoop := _with(S, {"pelvis": Vector3(-0.4, -4.8, -1.8), "pelvis_rot": Vector3(26, -8, 0), "spine": Vector3(40, -8, 0),
				"neck": Vector3(-26, 4, 0), "head": Vector3(-18, 4, 0),
				"foot_l": Vector3(4.6, 1.57, 4.2), "foot_r": Vector3(-4.8, 1.57, -2.6), "foot_yaw_l": 10.0, "foot_yaw_r": -18.0,
				"knee_l": Vector3(0.6, 0, 1), "knee_r": Vector3(-0.6, 0, 1),
				"hand_l": Vector3(2.2, 2.6, 9.8), "hand_r": Vector3(-3.4, 2.4, 9.2), "wrist_l": Vector3(40, 0, 30),
				"wrist_r": Vector3(40, 0, -30), "pole_l": Vector3(1, 0.1, -0.3), "pole_r": Vector3(-1, 0.1, -0.3)})
			var tear := _with(stoop, {"pelvis": Vector3(-0.4, -4.0, -1.4), "pelvis_rot": Vector3(18, -8, 0), "spine": Vector3(30, -8, 0),
				"neck": Vector3(-18, 4, 0), "hand_l": Vector3(3.0, 6.8, 8.4), "hand_r": Vector3(-4.2, 6.6, 8.0),
				"wrist_l": Vector3(20, 0, 40), "wrist_r": Vector3(20, 0, -40)})
			var chest := _with(S, {"pelvis": Vector3(-0.4, -2.6, -0.6), "pelvis_rot": Vector3(4, -14, 0), "spine": Vector3(8, -18, 0),
				"neck": Vector3(-6, 10, 0), "head": Vector3(-10, 12, 0),
				"hand_l": Vector3(2.6, 22.4, 7.0), "hand_r": Vector3(-5.4, 22.0, 6.4), "wrist_l": Vector3(0, 0, 50),
				"wrist_r": Vector3(0, 0, -50)})
			var wound := _with(S, {"pelvis": Vector3(0.6, -1.4, -1.6), "pelvis_rot": Vector3(-6, -24, 0),
				"spine": Vector3(-14, -36, -6), "neck": Vector3(-4, 22, 0), "head": Vector3(-14, 24, 0),
				"hand_r": Vector3(-6.4, 36.0, -4.4), "pole_r": Vector3(-1, -0.2, -0.4), "wrist_r": Vector3(-40, 0, 0),
				"hand_l": Vector3(7.4, 25.6, 6.6), "pole_l": Vector3(1, -0.6, -0.3), "clav_r": Vector3(0, 0, -14),
				"foot_l": Vector3(4.3, 1.57, 3.6), "foot_pitch_r": 6.0})
			var release := _with(S, {"pelvis": Vector3(-0.4, -3.4, 2.4), "pelvis_rot": Vector3(10, 16, 0),
				"spine": Vector3(30, 26, 4), "neck": Vector3(-16, -12, 0), "head": Vector3(-14, -10, 0),
				"hand_r": Vector3(-1.6, 27.6, 15.6), "pole_r": Vector3(-1, -0.4, 0.2), "wrist_r": Vector3(20, 0, 0),
				"hand_l": Vector3(8.6, 16.6, -2.6), "pole_l": Vector3(0.6, -0.6, 0.2), "clav_r": Vector3(0, 10, 4),
				"foot_l": Vector3(4.3, 1.57, 3.6), "foot_pitch_r": 30.0, "foot_yaw_r": -26.0})
			var follow := _with(release, {"spine": Vector3(42, 30, 4), "pelvis": Vector3(-0.4, -4.0, 2.6),
				"hand_r": Vector3(3.6, 11.6, 12.4), "pole_r": Vector3(-1, 0.3, 0.2), "wrist_r": Vector3(30, 0, 0)})
			var back := _with(S, {"pelvis": Vector3(-0.2, -2.0, 1.0), "spine": Vector3(18, 8, 0),
				"foot_l": Vector3(4.3, 1.57, 2.4), "hand_r": Vector3(-5.6, 17.6, 5.0)})
			return [[0.0, S, "io"], [0.8, stoop, "out"], [1.15, tear, "s"], [1.6, chest, "s"], [2.1, wound, "out"],
				[2.35, release, "in"], [2.7, follow, "io"], [3.0, back, "s"], [3.2, _with(S, {"foot_l": Vector3(4.3, 1.57, 2.4)}), "io"]]
		"cast":
			var swing1 := _with(S, {"pelvis": Vector3(-0.4, -1.8, -0.4), "pelvis_rot": Vector3(2, 14, 0), "spine": Vector3(6, 22, 2),
				"hand_l": Vector3(10.4, 29.6, -3.0), "pole_l": Vector3(0.4, -1, -0.2), "wrist_l": Vector3(0, 0, -40),
				"clav_l": Vector3(0, 0, 14), "head": Vector3(-12, -10, 0)})
			var swing2 := _with(S, {"pelvis": Vector3(-0.2, -1.6, -0.6), "pelvis_rot": Vector3(0, 6, 0), "spine": Vector3(0, 10, 2),
				"hand_l": Vector3(4.6, 37.0, 2.8), "pole_l": Vector3(1, -0.2, 0.3), "wrist_l": Vector3(-40, 0, 0),
				"clav_l": Vector3(0, 0, 20), "head": Vector3(-16, -4, 0)})
			var wound := _with(S, {"pelvis": Vector3(-0.4, -1.4, -1.4), "pelvis_rot": Vector3(-4, 24, 0), "spine": Vector3(-8, 32, 4),
				"hand_l": Vector3(9.6, 33.0, -6.4), "pole_l": Vector3(0.6, -0.6, 0.4), "wrist_l": Vector3(-30, 0, -20),
				"clav_l": Vector3(0, 0, 16), "head": Vector3(-14, -20, 0), "foot_r": Vector3(-4.2, 1.57, -1.6),
				"foot_pitch_r": 10.0})
			var throw := _with(S, {"pelvis": Vector3(0.4, -3.2, 2.2), "pelvis_rot": Vector3(8, -14, 0), "spine": Vector3(24, -24, -2),
				"neck": Vector3(-14, 10, 0), "head": Vector3(-10, 10, 0),
				"hand_l": Vector3(3.6, 25.0, 17.6), "pole_l": Vector3(1, -0.2, 0.2), "wrist_l": Vector3(10, 0, 0),
				"hand_r": Vector3(-8.2, 18.0, -1.0), "clav_l": Vector3(0, -10, 4), "foot_l": Vector3(4.3, 1.57, 4.6),
				"foot_pitch_r": 24.0})
			var follow := _with(throw, {"spine": Vector3(28, -28, -2), "hand_l": Vector3(1.0, 20.0, 16.4),
				"pelvis": Vector3(0.4, -3.6, 2.4)})
			var settle := _with(S, {"pelvis": Vector3(0.2, -1.8, 1.0), "foot_l": Vector3(4.3, 1.57, 3.0), "spine": Vector3(14, -6, 0),
				"hand_l": Vector3(6.6, 19.6, 6.4)})
			return [[0.0, S, "io"], [0.4, swing1, "s"], [0.8, swing2, "s"], [1.2, wound, "out"], [1.5, throw, "in"],
				[1.8, follow, "s"], [2.3, settle, "s"], [2.6, _with(S, {"foot_l": Vector3(4.3, 1.57, 3.0)}), "io"]]
		"haul":
			var set_feet := _with(S, {"pelvis": Vector3(0, -3.0, -1.2), "pelvis_rot": Vector3(-2, 0, 0), "spine": Vector3(2, 0, 0),
				"foot_l": Vector3(4.4, 1.57, 3.8), "foot_r": Vector3(-4.4, 1.57, -2.4), "head": Vector3(-10, 0, 0),
				"hand_l": Vector3(4.4, 20.6, 12.6), "hand_r": Vector3(-1.0, 21.0, 10.2), "wrist_l": Vector3(0, 0, 40),
				"wrist_r": Vector3(0, 0, -40), "pole_l": Vector3(1, -0.6, 0), "pole_r": Vector3(-1, -0.6, 0)})
			var pull1 := _with(set_feet, {"pelvis": Vector3(0, -3.4, -2.2), "spine": Vector3(-6, 8, 0),
				"hand_l": Vector3(5.6, 20.2, 2.0), "hand_r": Vector3(0.6, 21.4, 12.8), "pole_r": Vector3(-1, -0.4, 0.2)})
			var pull2 := _with(set_feet, {"pelvis": Vector3(0, -3.2, -2.4), "spine": Vector3(-6, -8, 0),
				"hand_l": Vector3(3.0, 21.4, 13.0), "hand_r": Vector3(-5.6, 20.4, 1.8), "pole_l": Vector3(1, -0.4, 0.2)})
			var pull3 := _with(pull1, {"pelvis": Vector3(0, -3.4, -2.6), "spine": Vector3(-8, 8, 0)})
			var ease := _with(S, {"pelvis": Vector3(0, -2.0, -0.4), "foot_l": Vector3(4.4, 1.57, 2.6), "spine": Vector3(10, 0, 0)})
			return [[0.0, S, "io"], [0.4, set_feet, "out"], [0.85, pull1, "s"], [1.3, pull2, "s"], [1.75, pull3, "s"],
				[2.1, set_feet, "s"], [2.4, ease, "s"], [2.6, _with(S, {"foot_l": Vector3(4.4, 1.57, 2.6)}), "io"]]
		"grasp":
			var lean := _with(S, {"pelvis": Vector3(0, -3.2, 0.6), "pelvis_rot": Vector3(10, 0, 0), "spine": Vector3(34, 0, 0),
				"neck": Vector3(-20, 0, 0), "head": Vector3(-14, 0, 0), "foot_l": Vector3(4.4, 1.57, 4.2),
				"hand_l": Vector3(11.6, 14.0, 11.0), "pole_l": Vector3(0.4, 1, -0.4), "wrist_l": Vector3(0, 0, -30),
				"hand_r": Vector3(-11.6, 14.0, 11.0), "pole_r": Vector3(-0.4, 1, -0.4), "wrist_r": Vector3(0, 0, 30),
				"clav_l": Vector3(0, 10, 6), "clav_r": Vector3(0, -10, -6)})
			var reach := _with(lean, {"pelvis": Vector3(0, -4.6, 1.6), "spine": Vector3(46, 0, 0), "neck": Vector3(-26, 0, 0),
				"hand_l": Vector3(9.6, 6.6, 15.4), "hand_r": Vector3(-9.6, 6.6, 15.4)})
			var seize := _with(reach, {"pelvis": Vector3(0, -6.0, 2.4), "spine": Vector3(58, 0, 0),
				"hand_l": Vector3(2.0, 2.6, 16.6), "hand_r": Vector3(-2.0, 2.6, 16.6), "wrist_l": Vector3(20, 0, 40),
				"wrist_r": Vector3(20, 0, -40), "pole_l": Vector3(1, 0.4, -0.2), "pole_r": Vector3(-1, 0.4, -0.2),
				"clav_l": Vector3(0, -6, -4), "clav_r": Vector3(0, 6, 4), "foot_pitch_r": 20.0})
			var slam := _with(seize, {"pelvis": Vector3(0, -6.4, 2.5), "spine": Vector3(62, 0, 1),
				"hand_l": Vector3(2.0, 1.8, 16.0), "hand_r": Vector3(-2.0, 1.8, 16.0)})
			var up := _with(S, {"pelvis": Vector3(0, -2.4, 1.2), "spine": Vector3(24, 0, 0), "foot_l": Vector3(4.4, 1.57, 3.0),
				"hand_l": Vector3(6.4, 14.0, 9.0), "hand_r": Vector3(-6.4, 14.0, 9.0)})
			return [[0.0, S, "io"], [0.9, lean, "s"], [2.0, reach, "out"], [2.4, seize, "in"], [2.75, slam, "io"],
				[3.1, up, "s"], [3.4, _with(S, {"foot_l": Vector3(4.4, 1.57, 3.0)}), "io"]]
		"rupture":
			var raise := _with(S, {"pelvis": Vector3(-0.6, -2.4, 0.0), "pelvis_rot": Vector3(2, -12, 0), "spine": Vector3(4, -20, -6),
				"head": Vector3(-10, 14, 0), "hand_r": Vector3(-6.6, 35.6, 0.6), "pole_r": Vector3(-1, 0, -0.3),
				"wrist_r": Vector3(-20, 0, 0), "clav_r": Vector3(0, 0, -16), "hand_l": Vector3(8.0, 20.0, 4.8)})
			var drive := _with(S, {"pelvis": Vector3(-0.8, -6.0, 1.4), "pelvis_rot": Vector3(14, 10, -4), "spine": Vector3(50, 12, -10),
				"neck": Vector3(-20, -6, 0), "head": Vector3(-16, -6, 0),
				"hand_r": Vector3(-7.4, 1.8, 11.6), "pole_r": Vector3(-1, 0.6, -0.2), "wrist_r": Vector3(30, 0, 0),
				"hand_l": Vector3(7.6, 12.6, 9.4), "foot_r": Vector3(-4.6, 1.57, 1.4), "knee_r": Vector3(-0.5, 0, 1)})
			var held := _with(drive, {"pelvis": Vector3(-0.8, -6.3, 1.5), "spine": Vector3(52, 12, -10),
				"hand_r": Vector3(-7.4, 1.4, 11.7)})
			var up := _with(S, {"pelvis": Vector3(-0.4, -2.6, 0.8), "spine": Vector3(22, 6, -2), "hand_r": Vector3(-7.2, 12.6, 6.6),
				"foot_r": Vector3(-4.6, 1.57, 0.4)})
			return [[0.0, S, "io"], [1.2, raise, "out"], [1.5, drive, "in"], [1.8, held, "io"], [2.4, up, "s"],
				[2.8, S, "io"]]
		"roar":
			var curl := _with(S, {"pelvis": Vector3(0, -2.6, -0.4), "spine": Vector3(32, 0, 0), "neck": Vector3(10, 0, 0),
				"head": Vector3(12, 0, 0), "hand_l": Vector3(3.0, 18.0, 8.6), "hand_r": Vector3(-3.0, 18.0, 8.6),
				"wrist_l": Vector3(0, 0, 40), "wrist_r": Vector3(0, 0, -40), "clav_l": Vector3(0, -8, -6),
				"clav_r": Vector3(0, 8, 6)})
			var reared := _with(S, {"pelvis": Vector3(0, -1.2, 0.8), "pelvis_rot": Vector3(-6, 0, 0), "spine": Vector3(-22, 0, 0),
				"neck": Vector3(-16, 0, 0), "head": Vector3(-30, 0, 0),
				"hand_l": Vector3(12.4, 24.6, -0.6), "pole_l": Vector3(0, -1, -0.4), "wrist_l": Vector3(0, 0, -40),
				"hand_r": Vector3(-12.4, 24.6, -0.6), "pole_r": Vector3(0, -1, -0.4), "wrist_r": Vector3(0, 0, 40),
				"clav_l": Vector3(0, 10, 12), "clav_r": Vector3(0, -10, -12)})
			var shake := _with(reared, {"spine": Vector3(-24, 2, 1.5), "head": Vector3(-32, 3, 2),
				"hand_l": Vector3(12.8, 24.0, -1.0), "hand_r": Vector3(-12.8, 24.2, -1.0)})
			var down := _with(S, {"pelvis": Vector3(0, -2.0, 0.4), "spine": Vector3(18, 0, 0), "head": Vector3(-4, 0, 0)})
			return [[0.0, S, "io"], [0.95, curl, "out"], [1.4, reared, "in"], [1.75, shake, "s"], [2.05, reared, "s"],
				[2.6, down, "s"], [3.0, S, "io"]]
		"sunder":
			var claw := _with(S, {"pelvis": Vector3(0, -2.4, -0.2), "spine": Vector3(22, 0, 0), "neck": Vector3(6, 0, 0),
				"head": Vector3(10, 0, 0), "hand_l": Vector3(2.0, 24.6, 7.6), "hand_r": Vector3(-2.0, 24.6, 7.6),
				"pole_l": Vector3(1, -0.4, -0.4), "pole_r": Vector3(-1, -0.4, -0.4), "wrist_l": Vector3(-30, 0, 60),
				"wrist_r": Vector3(-30, 0, -60), "clav_l": Vector3(0, -10, -4), "clav_r": Vector3(0, 10, 4)})
			var strain := _with(claw, {"spine": Vector3(28, 0, 0), "pelvis": Vector3(0, -3.0, -0.4), "head": Vector3(16, 0, 0),
				"hand_l": Vector3(1.6, 24.2, 7.4), "hand_r": Vector3(-1.6, 24.2, 7.4)})
			var torn := _with(S, {"pelvis": Vector3(0, -1.6, 0.4), "pelvis_rot": Vector3(-4, 0, 0), "spine": Vector3(-14, 0, 0),
				"neck": Vector3(-10, 0, 0), "head": Vector3(-20, 0, 0),
				"hand_l": Vector3(11.2, 25.2, 4.6), "pole_l": Vector3(0, -1, -0.4), "wrist_l": Vector3(0, 0, -30),
				"hand_r": Vector3(-11.2, 25.2, 4.6), "pole_r": Vector3(0, -1, -0.4), "wrist_r": Vector3(0, 0, 30),
				"clav_l": Vector3(0, 10, 8), "clav_r": Vector3(0, -10, -8)})
			var roar := _with(torn, {"head": Vector3(-30, 0, 0), "spine": Vector3(-20, 0, 0), "neck": Vector3(-14, 0, 0)})
			var down := _with(S, {"pelvis": Vector3(0, -2.0, 0.4), "spine": Vector3(16, 0, 0)})
			return [[0.0, S, "io"], [0.8, claw, "s"], [1.3, strain, "out"], [1.6, torn, "in"], [2.2, roar, "s"],
				[2.9, down, "s"], [3.4, S, "io"]]
		"reel":
			var struck := _with(S, {"pelvis": Vector3(0.4, -1.4, -1.8), "pelvis_rot": Vector3(-6, 6, -3), "spine": Vector3(-12, 10, -5),
				"neck": Vector3(-8, -4, 0), "head": Vector3(-20, -8, -4),
				"hand_l": Vector3(11.0, 22.6, 1.4), "pole_l": Vector3(0, -1, -0.2), "hand_r": Vector3(-10.6, 23.6, 0.6),
				"pole_r": Vector3(0, -1, -0.2), "foot_l": Vector3(4.4, 3.8, -2.6), "foot_pitch_l": -10.0})
			var caught := _with(struck, {"pelvis": Vector3(0.3, -2.8, -2.8), "spine": Vector3(-2, 6, -3), "head": Vector3(-10, -4, 0),
				"foot_l": Vector3(4.4, 1.57, -4.4), "foot_pitch_l": 0.0, "hand_l": Vector3(9.0, 20.2, 2.6),
				"hand_r": Vector3(-9.0, 20.6, 2.2)})
			var rock := _with(caught, {"pelvis": Vector3(0.1, -2.6, -1.8), "spine": Vector3(20, 0, 0), "head": Vector3(-6, 0, 0),
				"hand_l": Vector3(6.8, 18.0, 4.8), "hand_r": Vector3(-6.8, 18.0, 4.6)})
			var lift := _with(S, {"pelvis": Vector3(0, -1.6, -0.6), "spine": Vector3(14, 0, 0),
				"foot_l": Vector3(4.4, 3.4, -1.6), "foot_pitch_l": -6.0})
			return [[0.0, S, "io"], [0.24, struck, "in"], [0.65, caught, "s"], [1.15, rock, "s"], [1.6, lift, "s"],
				[2.0, S, "io"]]
		"kneel":
			var buckle := _with(S, {"pelvis": Vector3(-0.6, -4.6, -0.4), "pelvis_rot": Vector3(6, 0, -6), "spine": Vector3(26, 0, -6),
				"head": Vector3(-4, 0, 0), "foot_r": Vector3(-3.6, 3.2, -4.6), "foot_pitch_r": -30.0,
				"hand_r": Vector3(-9.0, 10.6, 6.0), "hand_l": Vector3(8.2, 17.0, 4.4)})
			var down := _with(knelt, {"spine": Vector3(10, 0, -3), "head": Vector3(-30, 0, 0), "neck": Vector3(-24, 0, 0),
				"pelvis": Vector3(-0.2, -9.2, -0.6), "pelvis_rot": Vector3(-2, 0, 0), "hand_l": Vector3(4.6, 13.6, 6.0)})
			var settle := _with(down, {"pelvis": Vector3(-0.2, -9.0, -0.6), "spine": Vector3(8, 0, -2),
				"head": Vector3(-24, 0, 0)})
			return [[0.0, S, "io"], [0.3, buckle, "s"], [0.6, down, "in"], [0.9, settle, "io"]]
		"rise":
			var settle := _with(knelt, {"spine": Vector3(8, 0, -2), "head": Vector3(-30, 0, 0), "neck": Vector3(-24, 0, 0),
				"pelvis": Vector3(-0.2, -9.0, -0.6), "pelvis_rot": Vector3(-2, 0, 0), "hand_l": Vector3(4.6, 13.6, 6.0)})
			var push := _with(settle, {"spine": Vector3(38, 0, -2), "pelvis": Vector3(-0.2, -6.2, -0.4),
				"foot_r": Vector3(-3.4, 2.4, -5.2), "foot_pitch_r": -18.0, "hand_r": Vector3(-6.8, 3.2, 7.6)})
			var up := _with(S, {"pelvis": Vector3(0, -2.2, 0.0), "spine": Vector3(18, 0, 0), "hand_r": Vector3(-7.4, 15.0, 5.2)})
			return [[0.0, settle, "io"], [0.55, push, "s"], [1.05, up, "s"], [1.4, S, "io"]]
		"death":
			var sag := _with(S, {"pelvis": Vector3(0, -3.6, -0.4), "spine": Vector3(22, 3, 4), "neck": Vector3(10, 0, 0),
				"head": Vector3(14, 0, 6), "hand_l": Vector3(6.4, 15.6, 4.4), "hand_r": Vector3(-6.4, 15.4, 4.2),
				"knee_l": Vector3(0.3, 0, 1), "knee_r": Vector3(-0.3, 0, 1)})
			var knees := _with(knelt, {"spine": Vector3(30, 2, 4), "neck": Vector3(10, 0, 0), "head": Vector3(10, 0, 4),
				"foot_l": Vector3(3.6, 1.05, -9.0), "foot_pitch_l": -62.0, "knee_l": Vector3(0.1, -0.4, 1),
				"pelvis": Vector3(0, -9.0, -1.8), "hand_l": Vector3(6.2, 8.6, 6.6), "hand_r": Vector3(-6.2, 8.4, 6.4),
				"wrist_l": Vector3(0, 0, 0), "wrist_r": Vector3(0, 0, 0)})
			var hands := _with(knees, {"spine": Vector3(52, 2, 4), "neck": Vector3(16, 0, 0), "head": Vector3(30, 0, 6),
				"pelvis": Vector3(0, -9.6, -1.2), "hand_l": Vector3(5.0, 2.3, 9.8), "hand_r": Vector3(-5.0, 2.3, 9.6),
				"wrist_l": Vector3(-30, 0, 0), "wrist_r": Vector3(-30, 0, 0), "pole_l": Vector3(1, 0.4, -0.4),
				"pole_r": Vector3(-1, 0.4, -0.4)})
			var still := _with(hands, {"spine": Vector3(56, 2, 5), "head": Vector3(36, 0, 8), "pelvis": Vector3(0, -9.8, -1.3)})
			return [[0.0, S, "io"], [1.1, sag, "s"], [2.2, knees, "in"], [2.6, _with(knees, {"spine": Vector3(34, 2, 4)}), "s"],
				[3.5, hands, "in"], [4.0, still, "s"], [4.5, still, "io"]]
	return [[0.0, S, "io"], [1.0, S, "io"]]


## A gait's pose at `p` (0..1 of its cycle): the planted foot carried back flat along the ground (so it does not slide),
## then lifted and swung forward; the heel struck with the toe up and rolled off the toe; the hips lowest just after each
## heel strike, swaying over the standing foot and turning toward the leading leg against the shoulders; the arms
## swinging against the legs, heavy, a beat late.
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
		var x := -3.9 if side == "r" else 3.9
		var reach := stride_m * duty * 0.5
		var z := 0.0
		var lift := 0.0
		var pitch := 0.0
		if q < duty:
			var u := q / duty
			z = lerpf(reach, -reach, u) + 0.6
			if u < 0.16:
				pitch = lerpf(-12.0, 0.0, u / 0.16)
			elif u > 0.7:
				pitch = lerpf(0.0, 34.0 if not run else 44.0, (u - 0.7) / 0.3)
		else:
			var w := (q - duty) / (1.0 - duty)
			var e := w * w * (3.0 - 2.0 * w)
			z = lerpf(-reach, reach, e) + 0.6
			lift = float(g.lift) * sin(PI * pow(w, 0.8))
			pitch = lerpf(34.0 if not run else 44.0, -12.0, clampf(w * 1.25, 0.0, 1.0))
		var ankle := Vector3(x, 1.57 + lift, z)
		var turn := Basis(Vector3.RIGHT, deg_to_rad(pitch))
		if q < duty and pitch > 0.0:
			var ball := Vector3(x, 1.57, z) + BALL
			ankle = ball - turn * BALL
		elif q < duty and pitch < 0.0:
			var heel := Vector3(x, 1.57, z) + HEEL
			ankle = heel - turn * HEEL
		pose["foot_" + side] = ankle
		pose["foot_pitch_" + side] = pitch
		pose["foot_yaw_" + side] = 9.0 if side == "l" else -10.0
		pose["knee_" + side] = Vector3(0.22 if side == "l" else -0.2, 0, 1)
	var drop := float(g.drop) + float(g.bob) * (0.5 + 0.5 * cos(TAU * 2.0 * (p - 0.09)))
	var side_shift := -float(g.sway) * sin(TAU * (p + 0.03))
	pose["pelvis"] = Vector3(side_shift, -drop, 0.5 if run else 0.25)
	var twist := float(g.twist)
	pose["pelvis_rot"] = Vector3(6.0 if run else 4.0, twist * c, 3.0 * sn)
	pose["spine"] = Vector3(float(g.lean) + 1.5 * cos(TAU * 2.0 * (p - 0.12)), -twist * 1.3 * c, -2.0 * sn)
	pose["neck"] = Vector3(-4.0 - float(g.lean) * 0.25, twist * 0.6 * c, 1.0 * sn)
	pose["head"] = Vector3(-6.0 - float(g.lean) * 0.35, 0.0, 0.0)
	var arm := float(g.arm)
	var lag := cos(TAU * (p - 0.08))
	pose["hand_l"] = Vector3(6.6, 18.9 + 0.5 * absf(lag), 3.8 + arm * lag)
	pose["hand_r"] = Vector3(-6.6, 18.8 + 0.5 * absf(lag), 3.6 - arm * lag)
	pose["wrist_l"] = Vector3(-8.0 * lag, 0, 0)
	pose["wrist_r"] = Vector3(8.0 * lag, 0, 0)
	return pose


# --------------------------------------------------------------------------- the solver

var _sk: Skeleton3D
var _rest_local: Dictionary = {}
var _rest_global: Dictionary = {}
var _parent: Dictionary = {}
var _len: Dictionary = {}


func _init(skeleton: Skeleton3D) -> void:
	_sk = skeleton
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


## The pose at `time`: every field on a cubic (Hermite) curve through the keys (see the header for the key kinds).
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


## A pose's bones as global (model) transforms.
func solve_global(pose: Dictionary) -> Dictionary:
	var g := {}
	g["Root"] = _rest_global["Root"]
	var pr: Transform3D = _rest_global["pelvis"]
	var pb := _euler(pose.get("pelvis_rot", Vector3.ZERO)) * pr.basis
	g["pelvis"] = Transform3D(pb, pr.origin + (pose.get("pelvis", Vector3.ZERO) as Vector3))
	var spine: Vector3 = pose.get("spine", Vector3.ZERO)
	var shares := {"spine_01": 0.3, "spine_02": 0.3, "spine_03": 0.4}
	for b: String in ["spine_01", "spine_02", "spine_03"]:
		_fk(g, b, _euler(spine * float(shares[b])))
	_fk(g, "neck_01", _euler(pose.get("neck", Vector3.ZERO)))
	_fk(g, "head", _euler(pose.get("head", Vector3.ZERO)))
	_fk(g, "clavicle_l", _euler(pose.get("clav_l", Vector3.ZERO)))
	_fk(g, "clavicle_r", _euler(pose.get("clav_r", Vector3.ZERO)))
	for s: String in ["l", "r"]:
		var foot_at: Vector3 = pose.get("foot_" + s, (_rest_global["foot_" + s] as Transform3D).origin)
		_limb(g, "thigh_" + s, "calf_" + s, foot_at, pose.get("knee_" + s, Vector3.BACK))
		var turn := _euler(Vector3(float(pose.get("foot_pitch_" + s, 0.0)), float(pose.get("foot_yaw_" + s, 0.0)), 0.0))
		var fr: Transform3D = _rest_global["foot_" + s]
		g["foot_" + s] = Transform3D(turn * fr.basis, ((g["calf_" + s] as Transform3D) * (_rest_local["foot_" + s] as Transform3D)).origin)
		_fk(g, "ball_" + s, Basis())
		var wrist: Vector3 = pose.get("hand_" + s, (_rest_global["hand_" + s] as Transform3D).origin)
		_limb(g, "upperarm_" + s, "lowerarm_" + s, wrist, pose.get("pole_" + s, Vector3(1 if s == "l" else -1, -0.5, -0.5)))
		var low: Transform3D = g["lowerarm_" + s]
		var h0 := low * (_rest_local["hand_" + s] as Transform3D)
		var w: Vector3 = pose.get("wrist_" + s, Vector3.ZERO)
		var wb := low.basis * _euler(w) * low.basis.inverse()
		g["hand_" + s] = Transform3D(wb * h0.basis, h0.origin)
	return g


## A pose's bones: {bone: local Transform3D}.
func solve(pose: Dictionary) -> Dictionary:
	var g := solve_global(pose)
	var out := {}
	for b: String in BONES:
		if not g.has(b):
			continue
		var p := str(_parent.get(b, ""))
		out[b] = (g[p] as Transform3D).affine_inverse() * (g[b] as Transform3D) if p != "" and g.has(p) else g[b]
	return out


func _fk(g: Dictionary, b: String, turn: Basis) -> void:
	var p := str(_parent[b])
	var t := (g[p] as Transform3D) * (_rest_local[b] as Transform3D)
	g[b] = Transform3D(turn * t.basis, t.origin)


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
