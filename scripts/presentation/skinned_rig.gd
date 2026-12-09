class_name SkinnedRig
extends ActorRig
## The realistic giant in play (P43; plan M10 §2.9, decisions 2, 4, 5, 6, 8). The pose brain stays: this is
## an ActorRig, and ActorRig._process computes every pose on the frame clock as before (the stylized
## pivots under Visual/Body - HipL, HipR, Torso, ShoulderL, ShoulderR and their Hand markers - stay, with no
## meshes); the skinned body follows it. Every `is ActorRig` reader keeps working, and footfall audio and
## camera shake stay on the brain's `footfall`.
##
##   Visual (SkinnedRig)
##   └ Body (scale k)                  leans, staggers and falls as the brain says
##     ├ HipL, HipR, Torso, ShoulderL, ShoulderR (+ /Hand)   the brain's pivots
##     ├ Model (GiantModel)            giant_model.tscn: the glTF (turned 180 degrees inside), the index
##     │ ├ (imported) Skeleton3D
##     │ │ └ PoseBrainModifier         run time: the spine's twist, both arms, the weapon in the fist
##     │ ├ AnimationPlayer             run time: the clip library "giant" (assets/giant/giant_clips.glb)
##     │ └ AnimationTree               run time: the legs' sources and the hands (below)
##     └ WeaponSocket                  the weapon visual's parent, placed in the fist
##
## The skinned layers (materials, clips, tree, modifier) run where something is drawn (decision 6): with a
## display, with --skin, or after enable_for_tests(); never with --no-skin. Without them the run-time nodes
## are not made, the skeleton stays at rest, GiantLook only shows and hides meshes, and WeaponSocket
## follows the brain's ShoulderR/Hand marker exactly as the weapon followed the stylized arm.
##
## One frame (plan §2.9): ActorRig._process (the brain) -> _drive_tree (the legs' source from the brain's
## state, never from speed alone) and AnimationTree.advance -> the skeleton's update runs the
## PoseBrainModifier, then the springs and SecondaryMotion (P50) -> skeleton_updated: the held body's visual
## offset, then `posed` (final bone poses and the weapon are valid inside it). The legs' sources, first match
## wins (P50 added landing, stomp, roar, sprint, turning and bracing; plan M11 §2.3):
##   dead       the idle and locomotion stop; the death clip is seeked by the brain's fall fraction, under
##              the body's own fall;
##   airborne   not on the floor for more than AIR_FRAMES frames: the airborne pose;
##   landing    LAND_S after the floor returns from the airborne pose: `land`, on its own clock;
##   stomp      an action whose hit is a cylinder_pulse without morale damage (Heavy Footfall, Titan Stomp), or (H6)
##              a line_pulse without a weapon (Earthquake, Shattering Tread: the arms' slam above these legs):
##              `stomp_r`, the windup seeked onto the clip's lift and hold so the foot is planted as the
##              ACTIVE phase starts (STOMP_PLANT), the rest of the action onto its settle;
##   roar       a cylinder_pulse with morale damage (Thunder Roar): `roar` by the action's whole fraction;
##   motion     an action's `motion` block moving the giant in its phase (Shoulder Charge, the grab's
##              lunge): the run clip on the skin's own clock, advanced by ground speed / stride (at most the
##              sprint's cadence), the sprint clip above SPRINT_FROM of the sprint's speed;
##   walking    the brain walks (over 0.3 m/s in LOCOMOTION or BLOCKING): idle | walk | run | sprint by
##              normalized speed (speed / k; the sprint by speed / the sprint's speed), the clips' time from
##              the brain's walk phase, t = fposmod(walk_phase + pi/2, 2 pi) / 2 pi x length, so heel strikes
##              fall on footfalls;
##   turning    the actor's yaw changing faster than TURN_MIN_DEG_S while the brain does not walk: `turn_l` or
##              `turn_r` on a clock of the yaw travelled (a quarter turn a cycle; a snap of more than
##              SNAP_DEG in one frame is a teleport, not a turn);
##   bracing    blocking (or guarding) and standing: `brace`;
##   otherwise  the stance (the idle's legs) under the body's lean: dodges, staggers, knockbacks and
##              standing actions never glide in a frozen stride.
## Every change of source cross-fades by the rig's exponential easing (FADE_RATES; docs/systems/P50.md has the
## table). On top, additive, a flinch (`flinch_f`, `_b`, `_l`, `_r`, named by the side the hit came from) when
## HitFeedback passes one (flinch()), weighted by the flash's strength and never during an attack's ACTIVE
## phase. Then the hands: the right fist closed on the weapon by its family's grip (`grip_club`, `grip_sword`,
## ...), the left hand closed on a held body (grip_l), open while reaching or casting (open_l), both fists
## for the fists, else a relaxed curl (open_l with a share of grip_l: the off hand never droops); in first
## person at rest the arms take `fp_rest` (the weapon in the lower right of the view).
##
## Paint: GiantLook gives every surface its own ShaderMaterial; flash() and set_status_tint() reach them
## through RigPaint.paint_shaders (the `tint` and `flash` uniforms) beside the weapon's flat materials.
## Write-only (decision 5, plan §2.7): this rig and its modifier write under their own Visual node, and,
## during a hold, the held body's Visual.position (moved by the gap between the visible palm and the
## socket the simulation holds it at, at most 0.33 x k), restored when the hold ends or the body goes.
## SKIN_STATS (--skin-stats): run_stats(), printed by the Autopilot at exit, proves what ran.
##
## P62 (plan M11 §2.10): the rig is the player's no more than any actor's. A rival giant and Harrok are SkinnedRigs on
## their own instances of giant_model.tscn (the same meshes, maps and clips as the player's: nothing copied), their
## Body scaled by the scene's fixed_body_scale (their height / 3.6576 m), their look from their record's `appearance`
## (an npc appearance preset) and their axe from their record's weapon, both set up on the first frame
## (_setup_own); everything else - the clips from the brain, tip matching on their own weapon data, the hands,
## secondary motion, the flashes and tints - is the player's code. What reads the player (the camera's first person,
## the eyes' look at the lock, the grab's held body) finds nothing on an enemy and does nothing; SKIN_STATS' look is
## the player's rig's.

## After the modifier ran (from Skeleton3D.skeleton_updated): read final bone poses and the weapon here.
signal posed

const MODEL_PATH := NodePath("Body/Model")
const SOCKET_PATH := NodePath("Body/WeaponSocket")
const HAND_PATH := NodePath("Hand")
const CLIPS_PATH := "res://assets/giant/giant_clips.glb"
const LIBRARY := &"giant"
const LOOPS := ["idle", "walk", "run", "sprint"]
const FINGERS := ["thumb", "index", "middle", "ring", "pinky"]
const ARM_BONES := ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]
## The run blends in between these normalized speeds (m/s / k): stage 1 walks at 5.5 (a jog; MOVE1: 5.0 before) and
## sprints at 8.25 (a run); stage 6 walks at 1.72 (a walk).
const RUN_FROM := 3.5
const RUN_FULL := 6.5
## The sprint clip blends in between these shares of the sprint's speed (the profile's walk speed x the sprint
## action's speed_mult): stage 1 runs at 5.5 and sprints at 8.25 m/s (MOVE1: 10 % over 5.0 and 7.5).
const SPRINT_FROM := 0.8
const SPRINT_FULL := 0.95
## Frames off the floor before the airborne pose shows (a step down is not a jump); it then blends in at
## AIR_RATE, past half by the third frame off the ground.
const AIR_FRAMES := 1
## The landing clip's time after the floor returns (seconds).
const LAND_S := 0.25
## A landing needs this long off the ground (seconds): a step down or a spawn's drop is not a jump.
const LAND_MIN_AIR_S := 0.2
## H2: the landing's clock runs at k^-LAND_SCALE_POW (a stage-10 giant's landing takes about twice a stage-1's); the
## crouch before a jump seeks the land clip from its end back to CROUCH_DEEPEST of it (the clip's deepest point is at
## 0.3 of it: the crouch goes most of the way down, eased).
const LAND_SCALE_POW := 0.25
const CROUCH_DEEPEST := 0.36
## H2: where the land clip is seeked now (seconds).
var _land_seek := 0.0
## The stomp's foot is planted at this share of `stomp_r` (P48's clip: up by 0.34, held to 0.58, planted at
## 0.72): the windup is seeked onto [0, STOMP_PLANT], ACTIVE and RECOVERY onto [STOMP_PLANT, 1].
const STOMP_PLANT := 0.72
## Turning on the spot: the yaw rate that starts it (degrees a second), how long it holds after the yaw stops
## (seconds), the yaw a turn clip's cycle covers (degrees), and the most a frame may turn before it counts as a
## teleport's snap (degrees).
const TURN_MIN_DEG_S := 60.0
const TURN_HOLD_S := 0.12
const TURN_CYCLE_DEG := 90.0
const SNAP_DEG := 30.0
## A frame's move of the actor farther than this (stage-1 metres, x k) is a teleport: the springs reset.
const TELEPORT_M := 3.0
## The relaxed off hand: open_l's weight and grip_l's share on top of it (a loose curl, not the bind pose).
const RELAX_OPEN := 1.0
const RELAX_CURL := 0.05
## How fast each source's weight moves (1 / s, exponential): a fade reaches 95 % in 3 / rate seconds (0.12-0.2 s
## for every change of source - the airborne pose 0.125 s, still past half on the third frame off the ground
## (M10's 0.07 s turned a calf 30 degrees in a frame); the speed blends inside the gait M10's 0.37 s).
const FADE_RATES := {"move": 16.0, "run": 8.0, "sprint": 8.0, "charge": 12.0, "charge_sprint": 16.0, "air": 24.0,
	"dead": 20.0, "land": 20.0, "stomp": 20.0, "roar": 20.0, "turn": 18.0, "turn_side": 18.0, "brace": 16.0,
	"fp": 16.0, "open_l": 12.0, "grip_l": 12.0, "fist_l": 12.0}
const AIR_RATE := 24.0
const HAND_RATE := 12.0
## The eyes' look (_look_eyes): its largest (P51's shader clamps at a quarter of the iris's radius), the iris's
## radius in the eyeball's polar angle / pi (the shader's iris_r, which GiantLook leaves at its default), and its
## easing (1 / s).
const EYE_LOOK_MAX := 0.25
const EYE_IRIS_R := 0.168
const EYE_RATE := 10.0
## A flinch's weight: the flash's strength x this, eased in and out with the clip (which starts and ends at
## nothing); it fades out at FLINCH_CUT_RATE when an attack's ACTIVE phase starts. Gate A2: the clips' offsets
## (about 10 degrees of the torso) were hard to see at the game camera's distance, so they are added at more than
## their whole (the Add2 extrapolates an additive clip) and played slower than keyed (FLINCH_RATE: the 0.3 s clip
## over 0.5 s, its peak at 0.15 s, then the ease back).
const FLINCH_GAIN := 2.5
const FLINCH_RATE := 0.6
const FLINCH_CUT_RATE := 40.0
const FLINCH_SIDES := ["f", "b", "l", "r"]
## The grab's phases in which the off hand closes on the held body.
const GRIP_PHASES := ["hold", "crush", "throw"]
## A knockback faster than this (m/s) slides the giant on the stance, never on a walk.
const KNOCKBACK_STANCE_MPS := 0.5
## The held body's visual moves by at most this (stage-1 metres, x k).
const HELD_GAP_MAX := PoseBrainModifier.HELD_GAP_MAX
## The family of a weapon -> its grip clip (P48's one-frame finger poses).
## fp_rest is whole down to the first of these pitches (degrees) and gone by the second.
const FP_REST_PITCH_DEG := Vector2(-30.0, -48.0)
const GRIP_CLIPS := {"club": "grip_club", "sword": "grip_sword", "hammer": "grip_hammer", "axe": "grip_axe",
	"fists": "grip_fist", "fist": "grip_fist", "tree": "grip_tree"}

const P_RUN := &"parameters/gait/blend_amount"
const P_SPRINT := &"parameters/sprint/blend_amount"
const P_CHARGE_SPRINT := &"parameters/charge_gait/blend_amount"
const P_TURN_SIDE := &"parameters/turn_side/blend_amount"
const P_FP := &"parameters/fp/blend_amount"
const P_GRIP_R := &"parameters/hand_r/blend_amount"
const P_OPEN_L := &"parameters/open_l/blend_amount"
const P_GRIP_L := &"parameters/grip_l/blend_amount"
const P_FIST_L := &"parameters/fist_l/blend_amount"
const P_WALK_T := &"parameters/walk_seek/seek_request"
const P_RUN_T := &"parameters/run_seek/seek_request"
const P_SPRINT_T := &"parameters/sprint_seek/seek_request"
const P_CHARGE_T := &"parameters/charge_seek/seek_request"
const P_CHARGE_SPRINT_T := &"parameters/charge_sprint_seek/seek_request"
const P_DEATH_T := &"parameters/death_seek/seek_request"
const P_LAND_T := &"parameters/land_seek/seek_request"
const P_STOMP_T := &"parameters/stomp_r_seek/seek_request"
const P_ROAR_T := &"parameters/roar_seek/seek_request"
const P_TURN_L_T := &"parameters/turn_l_seek/seek_request"
const P_TURN_R_T := &"parameters/turn_r_seek/seek_request"
## The blend weights (_w) that are tree parameters as they stand (inside the gait, the turn, the charge, the hands
## and first person).
const BLEND_PARAMS := {"run": P_RUN, "sprint": P_SPRINT, "charge_sprint": P_CHARGE_SPRINT, "turn_side": P_TURN_SIDE,
	"fp": P_FP, "open_l": P_OPEN_L, "grip_l": P_GRIP_L, "fist_l": P_FIST_L}
## The legs' sources over the stance, from the lowest precedence to the highest (the weights' chain: each source's
## share of the legs is its weight times what the sources above it leave; source_weights()).
const SOURCE_CHAIN := ["brace", "turn", "move", "charge", "stomp", "roar", "land", "air", "dead"]
## Gate A (lens 6): the tree places the sources' shares by a balanced tree of Blend2 nodes over the leaves in
## SOURCE_LEAVES' order (the order P50's chain blended them in, so the mixer adds their clips in the same order), each
## node's amount its right half's share of the weight under it (_send_all), so each clip's weight is the chain's
## (source_weights()); and gates ("gate_*", Transitions) before the branches that are often at no weight: a gate is
## "on" while anything under it weighs, else "off" (an empty clip, GATE_CLIP), and its branch is not evaluated at
## all (behind a Blend2 at a weight of 0 it still is: about 1 microsecond a node). The tree's advance at the stance:
## about 0.025 ms, from 0.068 (docs/systems/P50.md, "Gate A").
const SOURCE_LEAVES := ["stance", "brace", "turn", "move", "charge", "stomp", "roar", "land", "air", "dead"]
const GATE_CLIP := "_gate_off"
## Every blend amount _send_all sets, in its slot order: BLEND_PARAMS' then the sources' nodes (sources, sources_lo,
## stance_brace, turn_move, sources_hi, charge_pulse, stomp_roar, land_fall, air_dead).
const SLOT_PARAMS := [P_RUN, P_SPRINT, P_CHARGE_SPRINT, P_TURN_SIDE, P_FP, P_OPEN_L, P_GRIP_L, P_FIST_L,
	&"parameters/sources/blend_amount", &"parameters/sources_lo/blend_amount", &"parameters/stance_brace/blend_amount",
	&"parameters/turn_move/blend_amount", &"parameters/sources_hi/blend_amount", &"parameters/charge_pulse/blend_amount",
	&"parameters/stomp_roar/blend_amount", &"parameters/land_fall/blend_amount", &"parameters/air_dead/blend_amount"]
## Every gate _send_all opens and closes, in its slot order.
const GATE_NAMES := ["gate_turn", "gate_move", "gate_turn_move", "gate_charge", "gate_pulse", "gate_fall", "gate_charge_pulse",
	"gate_land_fall", "gate_hi", "gate_walk", "gate_run", "gate_sprint", "gate_fist_l", "gate_fp"]
const GATE_PARAMS := [&"parameters/gate_turn/transition_request", &"parameters/gate_move/transition_request",
	&"parameters/gate_turn_move/transition_request", &"parameters/gate_charge/transition_request",
	&"parameters/gate_pulse/transition_request", &"parameters/gate_fall/transition_request",
	&"parameters/gate_charge_pulse/transition_request", &"parameters/gate_land_fall/transition_request",
	&"parameters/gate_hi/transition_request", &"parameters/gate_walk/transition_request",
	&"parameters/gate_run/transition_request", &"parameters/gate_sprint/transition_request",
	&"parameters/gate_fist_l/transition_request", &"parameters/gate_fp/transition_request"]
## The flinches: one Add2 ("flinch") by the sum of their weights over a blend of the four sides by their shares
## (each side's clip added at its own weight, as four Add2 nodes did, for one node evaluated without a flinch).
const P_FLINCH := &"parameters/flinch/add_amount"
const P_FLINCH_SIDES := &"parameters/flinch_sides/blend_amount"
const P_FLINCH_FB := &"parameters/flinch_fb/blend_amount"
const P_FLINCH_LR := &"parameters/flinch_lr/blend_amount"
const P_FLINCH_T := {"f": &"parameters/flinch_f_seek/seek_request", "b": &"parameters/flinch_b_seek/seek_request",
	"l": &"parameters/flinch_l_seek/seek_request", "r": &"parameters/flinch_r_seek/seek_request"}

## The run's counts over every SkinnedRig of the process (a sandbox reset makes a new rig), for SKIN_STATS.
static var totals := {"posed_frames": 0, "modifier_runs": 0, "held_visual_writes": 0, "rig_footfalls": 0, "rigs": 0,
	"flinches": 0, "flinches_refused": 0, "teleports": 0}
static var _forced := false
static var _cli := 2           # 2 unread, 1 --skin, -1 --no-skin, 0 neither
static var _clips: AnimationLibrary = null
static var _last: WeakRef = null

## P62: a body scale the scene fixes (a rival giant's k = its height / the stage-1 giant's; 0: growth sets it, as
## the player's).
@export var fixed_body_scale := 0.0
## P62: the appearance preset this rig's own actor wears ("" for the player, whose look PlayerAppearance applies).
var own_look := ""
var _own_done := false

var _model: GiantModel = null
var _socket: Node3D = null
var _skeleton: Skeleton3D = null
var _gltf: Node3D = null
var _player: AnimationPlayer = null
var _tree: AnimationTree = null
var _mod: PoseBrainModifier = null
var _layers := false
var _look: Dictionary = {}
var _lengths := {}
var _w := {"move": 0.0, "run": 0.0, "sprint": 0.0, "charge": 0.0, "charge_sprint": 0.0, "air": 0.0, "dead": 0.0, "land": 0.0,
	"stomp": 0.0, "roar": 0.0, "turn": 0.0, "turn_side": 0.0, "brace": 0.0, "fp": 0.0, "open_l": 0.0, "grip_l": 0.0,
	"fist_l": 0.0}
var _sent := {}
## _send_all's slots: the amounts and gates wanted this frame and those last set (-1 / 0: none yet, all closed).
var _want := PackedFloat64Array()
var _sent_v := PackedFloat64Array()
var _want_gate := PackedByteArray()
var _sent_gate := PackedByteArray()
## The flinches' gate (open while one plays).
var _gates := {}
## The hair's sway (_sway): its card meshes, the head bone, and the last frame's place, time and motion.
var _sway_meshes: Array[MeshInstance3D] = []
var _sway_bone := -1
var _sway_dirty := true
var _sway_has := false
var _sway_pos := Vector3.ZERO
var _sway_t := 0
var _sway_motion := Vector3.ZERO
## The eyes' look (_look_eyes): the Eyes material, the head bone and its rest, the eased look and the last written.
var _eye_mat: ShaderMaterial = null
var _head_bone := -1
var _head_rest := Basis()
var _eye_look := Vector2.ZERO
var _eye_sent := Vector2.ZERO
var _air := 0
var _legs := "stance"
var _charge_phase := 0.0
var _land_t := -1.0
var _was_air := false
var _air_t := 0.0
var _yaw := 0.0
var _yaw_set := false
var _turn_hold := 0.0
var _turn_travel := {"l": 0.0, "r": 0.0}
var _last_pos := Vector3.ZERO
var _was_dead := false
var _grip_clip := ""
## The running flinches: side -> {"t": seconds into the clip, "w": weight}.
var _flinch := {}
var _secondary: SecondaryMotion = null
var _held: Node3D = null
var _held_visual: Node3D = null
var _held_base := Vector3.ZERO
## This rig's own counts (skin_stats()).
var posed_frames := 0
var held_visual_writes := 0
var flinches := 0
var flinches_refused := 0
var teleports := 0


# --------------------------------------------------------------------------- the switch (decision 6)

## The skinned layers on in a headless test until reset_for_tests() (ResetHooks runs it after every test).
## Call it before the giant is spawned: a rig decides in its _ready.
static func enable_for_tests() -> void:
	_forced = true


static func reset_for_tests() -> void:
	_forced = false


## True where the skinned layers run: a display, --skin or enable_for_tests(); never with --no-skin.
static func layers_enabled() -> bool:
	var cli := _cli_mode()
	if cli < 0:
		return false
	if _forced or cli > 0:
		return true
	return DisplayServer.get_name() != "headless"


static func _cli_mode() -> int:
	if _cli == 2:
		var args := OS.get_cmdline_user_args()
		_cli = -1 if args.has("--no-skin") else (1 if args.has("--skin") else 0)
	return _cli


## The clip library (a copy of the imported one, loops set: imported clips have loop off), held for the
## process; null when the clips are missing.
static func clip_library() -> AnimationLibrary:
	if _clips == null and ResourceLoader.exists(CLIPS_PATH):
		var src := load(CLIPS_PATH) as AnimationLibrary
		if src != null:
			_clips = src.duplicate(true) as AnimationLibrary
			for n: String in LOOPS:
				if _clips.has_animation(n):
					_clips.get_animation(n).loop_mode = Animation.LOOP_LINEAR
			# the gates' empty clip (no track: a closed gate evaluates nothing)
			var none := Animation.new()
			none.length = 1.0 / 30.0
			_clips.add_animation(GATE_CLIP, none)
	return _clips


## The run's numbers for SKIN_STATS (every rig of the process; the look and meshes of the last one made).
static func run_stats() -> Dictionary:
	var rig: SkinnedRig = _last.get_ref() as SkinnedRig if _last != null else null
	var out := {"look": rig.look_name() if rig != null else "", "layers": rig._layers if rig != null else layers_enabled(),
		"posed_frames": int(totals.posed_frames), "modifier_runs": int(totals.modifier_runs),
		"held_visual_writes": int(totals.held_visual_writes), "shown_meshes": rig.shown_meshes() if rig != null else [],
		"rig_footfalls": int(totals.rig_footfalls), "rigs": int(totals.rigs),
		"secondary_frames": int(SecondaryMotion.totals.get("frames", 0)), "secondary_resets": int(SecondaryMotion.totals.get("resets", 0)),
		"chains": Array(rig._secondary.chains) if rig != null and rig._secondary != null else [],
		"flinches": int(totals.get("flinches", 0)), "flinches_refused": int(totals.get("flinches_refused", 0)),
		"teleports": int(totals.get("teleports", 0))}
	return out


# --------------------------------------------------------------------------- setup

func _ready() -> void:
	super._ready()
	motion_lean = true   # C3b: the giant's weight leans into his starts, stops and turns (ActorRig._motion_lean)
	_model = get_node_or_null(MODEL_PATH) as GiantModel
	_socket = get_node_or_null(SOCKET_PATH) as Node3D
	_skeleton = _model.skeleton() if _model != null else null
	if _model != null and _skeleton != null:
		_gltf = _skeleton.get_parent().get_parent() as Node3D if _skeleton.get_parent() != null else null
	totals.rigs = int(totals.rigs) + 1
	if not (actor is EnemyActor):
		_last = weakref(self)   # SKIN_STATS' look is the player's (P62: a rival giant is a SkinnedRig too)
	footfall.connect(_on_footfall)
	_layers = layers_enabled() and _model != null and _skeleton != null
	if fixed_body_scale > 0.0:
		set_body_scale(fixed_body_scale)
	if _layers:
		_build_layers()
		if not (actor is EnemyActor):
			add_child(WeaponTrail.new(self))   # Play 1: the player's blow leaves a faint smear
	_follow_brain_hand()


## P62 (plan M11 §2.10): an actor that is not the player - a rival giant, Harrok - is its own rig's owner: its look
## from its record's `appearance` (an appearance preset: Appearance.to_look of the preset's record, as the player's
## look comes from his), its weapon visual from its record's weapon (WeaponVisuals, scaled so the mesh is as long as
## the gameplay's sweep: the record's length_m in world metres under Body's k). Done once, on the first frame (the
## actor reads its record in its own _ready, after this rig's).
func _setup_own() -> void:
	_own_done = true
	if not (actor is EnemyActor):
		return
	var rec: Dictionary = actor.get("record") if typeof(actor.get("record")) == TYPE_DICTIONARY else {}
	var preset := str(rec.get("appearance", ""))
	if _layers and preset != "" and not Appearance.preset_record(preset).is_empty():
		apply_look(Appearance.to_look(Appearance.preset_record(preset)))
		own_look = preset
	var w: Variant = actor.get("weapon")
	if typeof(w) == TYPE_DICTIONARY and not (w as Dictionary).is_empty() and weapon_visual == null:
		var node := WeaponVisuals.build(w)
		node.scale = Vector3.ONE / maxf(body_scale, 0.01)
		set_weapon_visual(node)


func _exit_tree() -> void:
	_restore_held()


func _build_layers() -> void:
	GiantLook.build_materials(_model, _model.index, "auto")
	var lib := clip_library()
	if lib != null and _gltf != null:
		_player = AnimationPlayer.new()
		_player.name = "AnimationPlayer"
		_model.add_child(_player)
		_player.root_node = _player.get_path_to(_gltf)
		_player.add_animation_library(LIBRARY, lib)
		_player.active = false
		_tree = AnimationTree.new()
		_tree.name = "AnimationTree"
		_model.add_child(_tree)
		_tree.tree_root = _blend_tree(lib)
		_tree.anim_player = _tree.get_path_to(_player)
		_tree.root_node = _tree.get_path_to(_gltf)
		_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_tree.active = true
		_tree.set(P_GRIP_R, 1.0)
		_want.resize(SLOT_PARAMS.size())
		_sent_v.resize(SLOT_PARAMS.size())
		_sent_v.fill(-1.0)
		_want_gate.resize(GATE_NAMES.size())
		_sent_gate.resize(GATE_NAMES.size())
		_sent_gate.fill(0)
		for n: String in ["walk", "run", "sprint", "death", "land", "stomp_r", "roar", "turn_l", "turn_r", "flinch_f", "flinch_b",
				"flinch_l", "flinch_r"]:
			_lengths[n] = lib.get_animation(n).length if lib.has_animation(n) else 1.0
	_mod = PoseBrainModifier.new()
	_mod.name = "PoseBrainModifier"
	_skeleton.add_child(_mod)
	_mod.setup(self, _model.index, body)
	# P50: the springs and their limits after the brain (the giant's front is -Z in Body space)
	_secondary = SecondaryMotion.attach(_skeleton, _model.index, _mod.skeleton_dir(Vector3.FORWARD))
	_secondary.configure(SecondaryMotion.chains_for(_model.index, shown_meshes()))
	_skeleton.skeleton_updated.connect(_on_skeleton_updated)
	_tint_dirty = true


## The BlendTree of §2.9 step 2 with P50's sources (the class notes), built in code (the run-time nodes are
## never saved, plan §2.5): the sources' leaves under a balanced tree of Blend2 nodes with gates (SOURCE_LEAVES; each
## leaf weighs what SOURCE_CHAIN's chain gives it), the flinches added on top by one gated Add2, then the hands and
## first person's arms through filtered blends.
func _blend_tree(lib: AnimationLibrary) -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()
	var x := 0.0
	var has := func(clip: String) -> bool: return lib.has_animation(clip)
	var anim := func(node_name: StringName, clip: String) -> void:
		var a := AnimationNodeAnimation.new()
		a.animation = StringName(String(LIBRARY) + "/" + (clip if has.call(clip) else "idle"))
		bt.add_node(node_name, a, Vector2(x, 0))
	var seek := func(node_name: StringName, src: StringName) -> void:
		bt.add_node(node_name, AnimationNodeTimeSeek.new(), Vector2(x + 200, 0))
		bt.connect_node(node_name, 0, src)
	var clip_seek := func(clip: String) -> StringName:
		anim.call(StringName(clip + "_clip"), clip)
		seek.call(StringName(clip + "_seek"), StringName(clip + "_clip"))
		return StringName(clip + "_seek")
	var blend := func(node_name: StringName, a: StringName, b: StringName, filter: Array) -> void:
		var n := AnimationNodeBlend2.new()
		if not filter.is_empty():
			n.filter_enabled = true
			for path: NodePath in filter:
				n.set_filter_path(path, true)
		bt.add_node(node_name, n, Vector2(x + 400, 0))
		bt.connect_node(node_name, 0, a)
		bt.connect_node(node_name, 1, b)
	# a gate (GATE_NAMES) before a branch that is often at no weight: off, a Transition shows an empty clip and the branch
	# is not evaluated at all (a Blend2 still evaluates a branch at a weight of 0)
	var gate := func(node_name: StringName, branch: StringName) -> StringName:
		var t := AnimationNodeTransition.new()
		t.add_input("off")
		t.add_input("on")
		t.set_input_reset(1, false)
		bt.add_node(node_name, t, Vector2(x + 300, 0))
		var off := AnimationNodeAnimation.new()
		off.animation = StringName(String(LIBRARY) + "/" + GATE_CLIP)
		bt.add_node(StringName(String(node_name) + "_off"), off, Vector2(x + 100, 0))
		bt.connect_node(node_name, 0, StringName(String(node_name) + "_off"))
		bt.connect_node(node_name, 1, branch)
		return node_name
	# the leaves, in SOURCE_LEAVES' order
	anim.call(&"idle_clip", "idle")
	anim.call(&"brace_clip", "brace")
	blend.call(&"turn_side", clip_seek.call("turn_l"), clip_seek.call("turn_r"), [])
	blend.call(&"gait", gate.call(&"gate_walk", clip_seek.call("walk")), gate.call(&"gate_run", clip_seek.call("run")), [])
	blend.call(&"sprint", &"gait", gate.call(&"gate_sprint", clip_seek.call("sprint")), [])
	anim.call(&"charge_clip", "run")
	seek.call(&"charge_seek", &"charge_clip")
	anim.call(&"charge_sprint_clip", "sprint")
	seek.call(&"charge_sprint_seek", &"charge_sprint_clip")
	blend.call(&"charge_gait", &"charge_seek", &"charge_sprint_seek", [])
	var stomp_leaf: StringName = clip_seek.call("stomp_r")
	var roar_leaf: StringName = clip_seek.call("roar")
	var land_leaf: StringName = clip_seek.call("land")
	anim.call(&"air_clip", "airborne")
	var death_leaf: StringName = clip_seek.call("death")
	# the sources' balanced tree (SLOT_PARAMS), gated
	blend.call(&"stance_brace", &"idle_clip", &"brace_clip", [])
	blend.call(&"turn_move", gate.call(&"gate_turn", &"turn_side"), gate.call(&"gate_move", &"sprint"), [])
	blend.call(&"sources_lo", &"stance_brace", gate.call(&"gate_turn_move", &"turn_move"), [])
	blend.call(&"stomp_roar", stomp_leaf, roar_leaf, [])
	blend.call(&"charge_pulse", gate.call(&"gate_charge", &"charge_gait"), gate.call(&"gate_pulse", &"stomp_roar"), [])
	blend.call(&"air_dead", &"air_clip", death_leaf, [])
	blend.call(&"land_fall", land_leaf, gate.call(&"gate_fall", &"air_dead"), [])
	blend.call(&"sources_hi", gate.call(&"gate_charge_pulse", &"charge_pulse"), gate.call(&"gate_land_fall", &"land_fall"), [])
	blend.call(&"sources", &"sources_lo", gate.call(&"gate_hi", &"sources_hi"), [])
	# the flinches, added on top by their sum over the sides' shares
	blend.call(&"flinch_fb", clip_seek.call("flinch_f"), clip_seek.call("flinch_b"), [])
	blend.call(&"flinch_lr", clip_seek.call("flinch_l"), clip_seek.call("flinch_r"), [])
	blend.call(&"flinch_sides", &"flinch_fb", &"flinch_lr", [])
	var add := AnimationNodeAdd2.new()
	bt.add_node(&"flinch", add, Vector2(x + 600, 0))
	bt.connect_node(&"flinch", 0, &"sources")
	bt.connect_node(&"flinch", 1, gate.call(&"gate_flinch", &"flinch_sides"))
	var top := &"flinch"
	anim.call(&"grip_r_clip", "grip_r")
	blend.call(&"hand_r", top, &"grip_r_clip", _finger_paths("r"))
	anim.call(&"open_l_clip", "open_l")
	blend.call(&"open_l", &"hand_r", &"open_l_clip", _finger_paths("l"))
	anim.call(&"grip_l_clip", "grip_l")
	blend.call(&"grip_l", &"open_l", &"grip_l_clip", _finger_paths("l"))
	anim.call(&"fist_l_clip", "grip_fist")
	blend.call(&"fist_l", &"grip_l", gate.call(&"gate_fist_l", &"fist_l_clip"), _finger_paths("l"))
	anim.call(&"fp_clip", "fp_rest")
	blend.call(&"fp", &"fist_l", gate.call(&"gate_fp", &"fp_clip"), _bone_paths(ARM_BONES))
	bt.connect_node(&"output", 0, &"fp")
	return bt


## The track paths of `bones` ("Giant_rig/Skeleton3D:clavicle_l", ...).
func _bone_paths(bones: Array) -> Array[NodePath]:
	var out: Array[NodePath] = []
	var sk_path := String(_gltf.get_path_to(_skeleton))
	for b: Variant in bones:
		if _skeleton.find_bone(str(b)) >= 0:
			out.append(NodePath("%s:%s" % [sk_path, b]))
	return out


## The track paths of one hand's fingers ("Giant_rig/Skeleton3D:index_01_r", ...).
func _finger_paths(side: String) -> Array[NodePath]:
	var out: Array[NodePath] = []
	var sk_path := String(_gltf.get_path_to(_skeleton))
	for i in _skeleton.get_bone_count():
		var bn := _skeleton.get_bone_name(i)
		if bn.ends_with("_" + side):
			for f: String in FINGERS:
				if bn.begins_with(f):
					out.append(NodePath("%s:%s" % [sk_path, bn]))
	return out


# --------------------------------------------------------------------------- the frame

func _process(delta: float) -> void:
	super._process(delta)
	if actor == null:
		return
	if not _own_done:
		_setup_own()
	if _tree == null:
		_follow_brain_hand()
		return
	_drive_tree(delta)
	_tree.advance(delta)


## Without the layers: the socket where the weapon hung on the stylized arm (the brain's hand).
func _follow_brain_hand() -> void:
	if _socket == null or weapon_arm == null:
		return
	var hand := weapon_arm.get_node_or_null(HAND_PATH) as Node3D
	_socket.transform = weapon_arm.transform * (hand.transform if hand != null else Transform3D(Basis(), Vector3(0, 0, -1.5)))


## The legs' sources, the flinches and the hands from the brain's state this frame (see the class notes).
func _drive_tree(delta: float) -> void:
	var s := rig_state()
	var action: ActionDef = s.get("action")
	var phase := int(s.get("phase", 0))
	var speed := float(s.get("speed", 0.0))
	var k := maxf(body_scale, 0.01)
	var n := speed / k
	var dead := bool(s.get("dead", false))
	var on_floor := (actor as CharacterBody3D).is_on_floor() if actor is CharacterBody3D else true
	var yaw_rate := _track_yaw_and_place(delta, dead)
	_air = 0 if on_floor else _air + 1
	var airborne := not dead and _air > AIR_FRAMES
	if airborne:
		_was_air = true
		_air_t += delta
		_land_t = -1.0
	elif _was_air:
		_was_air = false
		_land_t = 0.0 if _air_t >= LAND_MIN_AIR_S else -1.0
		_air_t = 0.0
	if _land_t >= 0.0:
		# H2: a bigger giant's landing takes longer (its clock at k^-LAND_SCALE_POW: half speed at stage 10)
		_land_t += delta * land_rate(k)
		if _land_t > LAND_S or dead:
			_land_t = -1.0
	# H2: the jump's anticipation crouch is the land clip run backwards to its deepest (0..1 through the crouch)
	var crouch := float(s.get("jump_crouch", -1.0))
	var crouching := not dead and not airborne and crouch >= 0.0
	var landing := not dead and not airborne and (_land_t >= 0.0 or crouching)
	# H6: Earthquake and Shattering Tread (the player's line pulse, no weapon) stomp as Heavy Footfall does: the right
	# foot lifted through the windup and planted as the crack starts (their crush's foot, CrushRules.STOMP_ACTIONS)
	var pulse := action != null and (action.hit_shape == "cylinder_pulse" \
		or (action.hit_shape == "line_pulse" and not action.uses_weapon))
	var roaring := not dead and not airborne and not landing and pulse and float(action.param("morale_damage", 0.0)) > 0.0
	var stomping := not dead and not airborne and not landing and pulse and not roaring
	var charging := not dead and not airborne and not landing and not pulse and speed > 0.3 and motion_moves(action, phase)
	var knocked: bool = "knockback_velocity" in actor and (actor.get("knockback_velocity") as Vector3).length() > KNOCKBACK_STANCE_MPS
	var free := not dead and not airborne and not landing and not pulse and not charging and not knocked
	var walking := is_walking() and free
	var turning := free and not walking and _turn_hold > 0.0
	var state := int(s.get("state", 0))
	var bracing := free and not walking and not turning and (state == CombatController.State.BLOCKING or bool(s.get("guarding", false)))
	_legs = "dead" if dead else ("airborne" if airborne else ("landing" if landing else ("stomp" if stomping else (
		"roar" if roaring else ("motion" if charging else ("walking" if walking else ("turning" if turning else (
		"bracing" if bracing else "stance"))))))))
	var sprint_share := speed / maxf(sprint_speed(), 0.01)
	_ease("dead", 1.0 if dead else 0.0, float(FADE_RATES.dead), delta)
	_ease("air", 1.0 if airborne else 0.0, float(FADE_RATES.air), delta)
	_ease("land", 1.0 if landing else 0.0, float(FADE_RATES.land), delta)
	_ease("stomp", 1.0 if stomping else 0.0, float(FADE_RATES.stomp), delta)
	_ease("roar", 1.0 if roaring else 0.0, float(FADE_RATES.roar), delta)
	_ease("charge", 1.0 if charging else 0.0, float(FADE_RATES.charge), delta)
	if charging:   # a charge fading out keeps its gait (not a second fade, sprint to run, in the same frames)
		_ease("charge_sprint", 1.0 if sprint_share >= SPRINT_FROM else 0.0, float(FADE_RATES.charge_sprint), delta)
	_ease("move", move_weight(n) if walking else 0.0, float(FADE_RATES.move), delta)
	_ease("run", smoothstep(RUN_FROM, RUN_FULL, n), float(FADE_RATES.run), delta)
	_ease("sprint", smoothstep(SPRINT_FROM, SPRINT_FULL, sprint_share), float(FADE_RATES.sprint), delta)
	_ease("turn", 1.0 if turning else 0.0, float(FADE_RATES.turn), delta)
	if turning:
		_ease("turn_side", 0.0 if yaw_rate > 0.0 else (1.0 if yaw_rate < 0.0 else float(_w.turn_side)), float(FADE_RATES.turn_side), delta)
	_ease("brace", 1.0 if bracing else 0.0, float(FADE_RATES.brace), delta)
	# the hands: the off hand closed on a held body, open to reach or cast, a fist with the fists, else relaxed
	var grab_phase := str(s.get("grab_phase", ""))
	var gripping := (grab_phase in GRIP_PHASES and str(s.get("holding", "")) != "") \
		or (_mod != null and _mod.two_w > 0.5)   # P64c: the off hand on the haft
	var open := grab_phase == "reach" or casting(action)
	var family := weapon_family()
	var fists := (family == "fists" or family == "fist") and not gripping and not open
	_ease("grip_l", 1.0 if gripping else (0.0 if open or fists else RELAX_CURL), HAND_RATE, delta)
	_ease("open_l", 1.0 if open and not gripping else (0.0 if gripping or fists else RELAX_OPEN), HAND_RATE, delta)
	_ease("fist_l", 1.0 if fists else 0.0, HAND_RATE, delta)
	_ease("fp", first_person_rest_weight(), float(FADE_RATES.fp), delta)
	_set_grip_clip(str(GRIP_CLIPS.get(family, "grip_r")))
	if charging:
		# the stride's cadence at most the sprint's: a dash (Shoulder Charge at 26 m/s) would otherwise spin the legs
		# through a third of a cycle a frame
		_charge_phase += delta * minf(speed, sprint_speed()) / (stride_length_m * k) * PI
	# Seek a clip only while its branch shows: a seeking branch is evaluated even at weight 0 (the tree's
	# optimization skips only the branches that do not seek), and the brain sets the time of every shown one.
	var eff := source_weights()
	var walk_t := fposmod(walk_phase() + PI * 0.5, TAU) / TAU
	var gait: float = eff.move
	if gait * (1.0 - float(_w.run)) * (1.0 - float(_w.sprint)) > 0.0:
		_tree.set(P_WALK_T, walk_t * float(_lengths.get("walk", 1.0)))
	if gait * float(_w.run) * (1.0 - float(_w.sprint)) > 0.0:
		_tree.set(P_RUN_T, walk_t * float(_lengths.get("run", 1.0)))
	if gait * float(_w.sprint) > 0.0:
		_tree.set(P_SPRINT_T, walk_t * float(_lengths.get("sprint", 1.0)))
	var charge_t := fposmod(_charge_phase + PI * 0.5, TAU) / TAU
	if float(eff.charge) * (1.0 - float(_w.charge_sprint)) > 0.0:
		_tree.set(P_CHARGE_T, charge_t * float(_lengths.get("run", 1.0)))
	if float(eff.charge) * float(_w.charge_sprint) > 0.0:
		_tree.set(P_CHARGE_SPRINT_T, charge_t * float(_lengths.get("sprint", 1.0)))
	if float(eff.dead) > 0.0:
		_tree.set(P_DEATH_T, clampf(fall_fraction(), 0.0, 1.0) * float(_lengths.get("death", 1.0)))
	if float(eff.land) > 0.0:
		var land_len := float(_lengths.get("land", 1.0))
		if crouching:
			_land_seek = land_len * crouch_clip_fraction(crouch)
		elif _land_t >= 0.0:
			_land_seek = clampf(_land_t, 0.0, land_len)
		# (otherwise the clip holds where it was while its weight fades: the crouch's end never snaps to the landing's)
		_tree.set(P_LAND_T, _land_seek)
	if float(eff.stomp) > 0.0 and action != null:
		_tree.set(P_STOMP_T, stomp_fraction(action, phase, float(s.get("phase_fraction", 0.0))) * float(_lengths.get("stomp_r", 1.0)))
	if float(eff.roar) > 0.0 and action != null:
		_tree.set(P_ROAR_T, action_fraction(action, phase, float(s.get("phase_fraction", 0.0))) * float(_lengths.get("roar", 1.0)))
	if float(eff.turn) * (1.0 - float(_w.turn_side)) > 0.0:
		_tree.set(P_TURN_L_T, turn_time("l"))
	if float(eff.turn) * float(_w.turn_side) > 0.0:
		_tree.set(P_TURN_R_T, turn_time("r"))
	_send_all(eff, gait)
	_drive_flinches(delta, action, phase)
	_was_dead = dead


## C3b (decision C3b-3): the feet that do not slide. The walk's weight over the stance comes in by MOVE_FULL_N (m/s / k;
## it was the normalized speed itself, so a stage-8 giant at half his speed walked at 57 % of the clip's stride with his
## body at full speed: the planted foot slid at half his speed), at least MOVE_MIN while he walks; and the brain's walk
## phase covers, a half stride, the clips' own step (WALK_STRIDE_M, RUN_STRIDE_M, SPRINT_STRIDE_M by the gait's
## weights, measured on the clips) times the walk's weight - a slower walk takes shorter steps at nearly the same
## cadence, as people do - so the planted foot stays where it is set down (the film's slide: under 3 % of his speed).
const MOVE_FULL_N := 0.9
const MOVE_MIN := 0.35
## Play 1: the run's and the sprint's clips step 1.4 and 1.85 times the walk's (tools/giant/kit/clips.py,
## GIANT_STEP_SCALE: they took the walk's step at a run's speed, short quick steps on the toes).
const WALK_STRIDE_M := 1.45
const RUN_STRIDE_M := 1.45 * 1.4
const SPRINT_STRIDE_M := 1.45 * 1.85


## H2: the landing clip's rate at body scale `k`.
static func land_rate(k: float) -> float:
	return pow(maxf(k, 0.01), -LAND_SCALE_POW)


## H2: the land clip's time (a share of it) at `c` (0..1) through the jump's crouch: from its standing end back
## toward its deepest, eased in and out.
static func crouch_clip_fraction(c: float) -> float:
	return lerpf(1.0, CROUCH_DEEPEST, smoothstep(0.0, 1.0, clampf(c, 0.0, 1.0)))


## The walk's weight over the stance at normalized speed `n` (m/s / k).
static func move_weight(n: float) -> float:
	return clampf(n / MOVE_FULL_N, MOVE_MIN, 1.0) if n > 0.0 else 0.0


func walk_stride_m(speed: float) -> float:
	if _tree == null:
		return stride_length_m
	var n := speed / maxf(body_scale, 0.01)
	var run := float(_w.get("run", 0.0))
	var spr := float(_w.get("sprint", 0.0))
	var clip := lerpf(lerpf(WALK_STRIDE_M, RUN_STRIDE_M, run), SPRINT_STRIDE_M, spr)
	return clip * move_weight(n)


## Each source's share of the final legs this frame (the chain's weights multiplied down from the death):
## {"dead", "air", "land", "roar", "stomp", "charge", "move", "turn", "brace", "stance"}.
func source_weights() -> Dictionary:
	var out := {}
	var rest := 1.0
	for i in range(SOURCE_CHAIN.size() - 1, -1, -1):
		var key: String = SOURCE_CHAIN[i]
		out[key] = rest * float(_w[key])
		rest *= 1.0 - float(_w[key])
	out["stance"] = rest
	return out


func _ease(key: String, target: float, rate: float, delta: float) -> void:
	var w: float = _w[key]
	if w == target:
		return   # (lerpf of a weight already at its target is that target)
	w = lerpf(w, target, 1.0 - exp(-rate * delta))
	_w[key] = target if absf(w - target) < 1e-3 else w


## The actor's yaw this frame: the turn's clock and hold (a snap of more than SNAP_DEG, or a move of more than
## TELEPORT_M x k, is a teleport: the springs reset and nothing turns), and a respawn's reset. Returns the yaw
## rate (radians a second; positive turns left).
func _track_yaw_and_place(delta: float, dead: bool) -> float:
	var yaw := actor.global_rotation.y
	var pos := actor.global_position
	var rate := 0.0
	if not _yaw_set:
		_yaw_set = true
	else:
		var dy := wrapf(yaw - _yaw, -PI, PI)
		var moved := pos.distance_to(_last_pos)
		if absf(dy) > deg_to_rad(SNAP_DEG) or moved > TELEPORT_M * maxf(body_scale, 0.01):
			_teleported()
			_turn_hold = 0.0
		elif delta > 0.0:
			rate = dy / delta
			if absf(rate) > deg_to_rad(TURN_MIN_DEG_S):
				_turn_hold = TURN_HOLD_S
				_turn_travel["l" if dy > 0.0 else "r"] = float(_turn_travel["l" if dy > 0.0 else "r"]) + absf(dy)
			else:
				_turn_hold = maxf(0.0, _turn_hold - delta)
				rate = 0.0
	_yaw = yaw
	_last_pos = pos
	if _was_dead and not dead:
		_teleported()   # a respawn
	return rate


func _teleported() -> void:
	teleports += 1
	totals["teleports"] = int(totals.get("teleports", 0)) + 1
	if _secondary != null:
		_secondary.reset()


## A turn clip's time from the yaw travelled that way (a quarter turn a cycle).
func turn_time(side: String) -> float:
	var cyc := deg_to_rad(TURN_CYCLE_DEG)
	return fposmod(float(_turn_travel[side]), cyc) / cyc * float(_lengths.get("turn_" + side, 1.0))


## The sprint's speed for this actor (m/s): its profile's walk speed x the sprint action's speed_mult (8.25 at
## stage 1); 1.5 x k x 5 without a profile.
func sprint_speed() -> float:
	var profile: Variant = actor.get("profile") if actor != null and "profile" in actor else null
	var walk := float((profile as Dictionary).get("walk_speed_mps", 5.0)) if typeof(profile) == TYPE_DICTIONARY else 5.0 * body_scale
	var def: Variant = actor.get("sprint_def") if actor != null and "sprint_def" in actor else null
	var mult := float((def as ActionDef).param("speed_mult", 1.5)) if def is ActionDef else 1.5
	return walk * mult


## The fraction of the whole of `action` at `phase` / `f` (windup, active and recovery by their ticks).
static func action_fraction(action: ActionDef, phase: int, f: float) -> float:
	var w := float(action.windup_ticks)
	var a := float(action.active_ticks)
	var r := float(action.recovery_ticks)
	var total := maxf(w + a + r, 1.0)
	match phase:
		ActionDef.Phase.WINDUP:
			return clampf(f, 0.0, 1.0) * w / total
		ActionDef.Phase.ACTIVE:
			return (w + clampf(f, 0.0, 1.0) * a) / total
		ActionDef.Phase.RECOVERY:
			return (w + a + clampf(f, 0.0, 1.0) * r) / total
	return 1.0 if phase == ActionDef.Phase.DONE else 0.0


## The stomp clip's share (0..1) at `phase` / `f`: the windup onto the lift and the hold, [0, STOMP_PLANT], so
## the foot comes down as ACTIVE starts; ACTIVE and RECOVERY onto the plant's settle, [STOMP_PLANT, 1].
static func stomp_fraction(action: ActionDef, phase: int, f: float) -> float:
	if phase == ActionDef.Phase.WINDUP:
		return clampf(f, 0.0, 1.0) * STOMP_PLANT
	var a := float(action.active_ticks)
	var r := float(action.recovery_ticks)
	var after := 0.0
	if phase == ActionDef.Phase.ACTIVE:
		after = clampf(f, 0.0, 1.0) * a / maxf(a + r, 1.0)
	elif phase == ActionDef.Phase.RECOVERY:
		after = (a + clampf(f, 0.0, 1.0) * r) / maxf(a + r, 1.0)
	elif phase == ActionDef.Phase.DONE:
		after = 1.0
	return STOMP_PLANT + (1.0 - STOMP_PLANT) * after


## P64c, W1: true where the arms hold the weapon in both hands in some swing (WeaponGrip: a hammer, an axe, a maul, the
## trees, the club's heavy blow) - the player's weapon and a rival giant's or Harrok's axe alike.
func two_handed() -> bool:
	var w: Variant = actor.get("weapon") if actor != null and "weapon" in actor else null
	if typeof(w) != TYPE_DICTIONARY or (w as Dictionary).is_empty():
		return false   # (the actor reads its record after this rig is ready)
	return WeaponGrip.of(w).ever_two_handed()


## The family of the weapon the actor carries ("club", "sword", "fists", "tree", ...; "club" without one).
func weapon_family() -> String:
	var w: Variant = actor.get("weapon") if actor != null and "weapon" in actor else null
	if typeof(w) != TYPE_DICTIONARY:
		return "club"
	var fam := str((w as Dictionary).get("family", ""))
	return fam if fam != "" else WeaponVisuals.shape_of(w)


func _set_grip_clip(clip: String) -> void:
	if clip == _grip_clip or _tree == null:
		return
	var lib := clip_library()
	if lib == null or not lib.has_animation(clip):
		clip = "grip_r"
	_grip_clip = clip
	var node := (_tree.tree_root as AnimationNodeBlendTree).get_node(&"grip_r_clip") as AnimationNodeAnimation
	node.animation = StringName(String(LIBRARY) + "/" + clip)


## The grip clip the right fist takes now ("grip_club", ...).
func grip_clip() -> String:
	return _grip_clip


## How much of fp_rest the arms take: all of it in first person at rest looking ahead, fading out as the view
## turns down from FP_REST_PITCH_DEG.x to .y degrees (looking down, the arm hangs as in M10 and the lower corners
## stay clear: test_first_person_shoulders); 0 otherwise.
func first_person_rest_weight() -> float:
	if not first_person_rest():
		return 0.0
	var cam: Variant = actor.get("camera_rig")
	var pitch := rad_to_deg(float((cam as Object).get("pitch"))) if cam != null and "pitch" in cam else 0.0
	return clampf((pitch - FP_REST_PITCH_DEG.y) / (FP_REST_PITCH_DEG.x - FP_REST_PITCH_DEG.y), 0.0, 1.0)


## True in first person while the brain is at rest: no action, no block, dodge or hold (the arms take fp_rest).
func first_person_rest() -> bool:
	var cam: Variant = actor.get("camera_rig") if actor != null and "camera_rig" in actor else null
	if cam == null or not (cam as Object).has_method("is_first_person") or not bool((cam as Object).call("is_first_person")):
		return false
	var s := rig_state()
	return s.get("action") == null and typeof(s.get("pose_override")) != TYPE_DICTIONARY and not bool(s.get("guarding", false)) \
		and int(s.get("state", 0)) == CombatController.State.LOCOMOTION and not bool(s.get("dead", false))


# --------------------------------------------------------------------------- flinches (P50)

## A hit taken from `from_local` (the attacker's place in the actor's own frame: -Z his front, +X his right),
## at `strength` (the flash's, 0..1): the flinch of that side, additive on the upper body (plan M11 §2.3).
## Refused during an attack's ACTIVE phase (the tested swing keeps its arm). Presentation only: called by
## HitFeedback, read by nothing.
func flinch(from_local: Vector3, strength: float) -> void:
	if _tree == null or strength <= 0.0:
		return
	var s := rig_state()
	var action: ActionDef = s.get("action")
	if action != null and action.is_attack() and int(s.get("phase", 0)) == ActionDef.Phase.ACTIVE:
		flinches_refused += 1
		totals["flinches_refused"] = int(totals.get("flinches_refused", 0)) + 1
		return
	var side := flinch_side(from_local)
	_flinch[side] = {"t": 0.0, "w": clampf(strength * FLINCH_GAIN, 0.0, FLINCH_GAIN)}
	flinches += 1
	totals["flinches"] = int(totals.get("flinches", 0)) + 1


## The side a hit from `from_local` lands on: "f" (in front, -Z), "b", "l" or "r" (+X).
static func flinch_side(from_local: Vector3) -> String:
	if absf(from_local.x) > absf(from_local.z):
		return "r" if from_local.x > 0.0 else "l"
	return "f" if from_local.z <= 0.0 else "b"


func _drive_flinches(delta: float, action: ActionDef, phase: int) -> void:
	if _flinch.is_empty():
		_send(P_FLINCH, 0.0)
		_open_gate(&"gate_flinch", false)
		return
	_open_gate(&"gate_flinch", true)
	var active := action != null and action.is_attack() and phase == ActionDef.Phase.ACTIVE
	for side: String in FLINCH_SIDES:
		if not _flinch.has(side):
			continue
		var f: Dictionary = _flinch[side]
		f.t = float(f.t) + delta * FLINCH_RATE
		if active:
			f.w = float(f.w) * exp(-FLINCH_CUT_RATE * delta)
		var length := float(_lengths.get("flinch_" + side, 0.3))
		if float(f.t) >= length or float(f.w) < 1e-3:
			_flinch.erase(side)
			continue
		_tree.set(P_FLINCH_T[side], float(f.t))
	# each side's clip at its own weight: the sum on the Add2, the sides' shares under it
	var wf := float(_flinch.f.w) if _flinch.has("f") else 0.0
	var wb := float(_flinch.b.w) if _flinch.has("b") else 0.0
	var wl := float(_flinch.l.w) if _flinch.has("l") else 0.0
	var wr := float(_flinch.r.w) if _flinch.has("r") else 0.0
	var sum := wf + wb + wl + wr
	_send(P_FLINCH, sum)
	if sum > 0.0:
		_send(P_FLINCH_SIDES, (wl + wr) / sum)
		_send(P_FLINCH_FB, wb / (wf + wb) if wf + wb > 0.0 else 0.0)
		_send(P_FLINCH_LR, wr / (wl + wr) if wl + wr > 0.0 else 0.0)


## Opens or closes the flinches' gate when that changes: the Transition switches at once.
func _open_gate(g: StringName, on: bool) -> void:
	if _gates.get(g, false) == on:
		return
	_gates[g] = on
	_tree.set(StringName("parameters/%s/transition_request" % g), "on" if on else "off")


## Sets a tree parameter when its value changed.
func _send(param: StringName, v: float) -> void:
	if _sent.get(param, -1.0) != v:
		_sent[param] = v
		_tree.set(param, v)


## The blend amounts (SLOT_PARAMS) and the gates (GATE_NAMES) from `eff` (source_weights()) and the gait's share,
## each set only when it changed: each source node's amount is its right half's share of the weight under it (0 with
## none), each gate open while anything under it weighs.
func _send_all(eff: Dictionary, gait: float) -> void:
	var st: float = eff.stance
	var br: float = eff.brace
	var tu: float = eff.turn
	var mo: float = eff.move
	var ch: float = eff.charge
	var so: float = eff.stomp
	var ro: float = eff.roar
	var la: float = eff.land
	var ai: float = eff.air
	var de: float = eff.dead
	var pulse := so + ro
	var fall := ai + de
	var tm := tu + mo
	var hi := ch + pulse + la + fall
	var run_w: float = _w.run
	var sprint_w: float = _w.sprint
	var fp_w: float = _w.fp
	var fist_w: float = _w.fist_l
	var want := _want
	want[0] = run_w
	want[1] = sprint_w
	want[2] = _w.charge_sprint
	want[3] = _w.turn_side
	want[4] = fp_w
	want[5] = _w.open_l
	want[6] = _w.grip_l
	want[7] = fist_w
	want[8] = _part(st + br + tm, hi)
	want[9] = _part(st + br, tm)
	want[10] = _part(st, br)
	want[11] = _part(tu, mo)
	want[12] = _part(ch + pulse, la + fall)
	want[13] = _part(ch, pulse)
	want[14] = _part(so, ro)
	want[15] = _part(la, fall)
	want[16] = _part(ai, de)
	for i in want.size():
		if want[i] != _sent_v[i]:
			_sent_v[i] = want[i]
			_tree.set(SLOT_PARAMS[i], want[i])
	var open := _want_gate
	open[0] = 1 if tu > 0.0 else 0
	open[1] = 1 if mo > 0.0 else 0
	open[2] = 1 if tm > 0.0 else 0
	open[3] = 1 if ch > 0.0 else 0
	open[4] = 1 if pulse > 0.0 else 0
	open[5] = 1 if fall > 0.0 else 0
	open[6] = 1 if ch + pulse > 0.0 else 0
	open[7] = 1 if la + fall > 0.0 else 0
	open[8] = 1 if hi > 0.0 else 0
	# inside the gait (the clips' shares as _drive_tree's seeks take them), the left fist and first person's arms
	open[9] = 1 if gait > 0.0 and run_w < 1.0 and sprint_w < 1.0 else 0
	open[10] = 1 if gait > 0.0 and run_w > 0.0 and sprint_w < 1.0 else 0
	open[11] = 1 if gait > 0.0 and sprint_w > 0.0 else 0
	open[12] = 1 if fist_w > 0.0 else 0
	open[13] = 1 if fp_w > 0.0 else 0
	for i in open.size():
		if open[i] != _sent_gate[i]:
			_sent_gate[i] = open[i]
			_tree.set(GATE_PARAMS[i], "on" if open[i] == 1 else "off")


## The right part's share of left + right (0 when the right has none).
static func _part(left: float, right: float) -> float:
	return right / (left + right) if right > 0.0 else 0.0


## The flinches running now: side -> weight (tests).
func flinch_weights() -> Dictionary:
	var out := {}
	for side: String in _flinch:
		out[side] = float(_flinch[side].w)
	return out


## True while `action`'s scripted `motion` moves the giant: its block names the phase that moves
## (Shoulder Charge's ACTIVE, the grab's lunge in its WINDUP).
static func motion_moves(action: ActionDef, phase: int) -> bool:
	if action == null:
		return false
	var m: Variant = action.param("motion")
	if typeof(m) != TYPE_DICTIONARY or phase < 0 or phase >= ActionDef.PHASE_NAMES.size():
		return false
	return ActionDef.PHASE_NAMES[phase] == str((m as Dictionary).get("phase", "active"))


## True for a one-hand cast (a projectile that is not a boulder or a thrown body): the off hand opens.
static func casting(action: ActionDef) -> bool:
	if action == null or action.hit_shape != "projectile":
		return false
	var spec: Variant = action.param("projectile", {})
	var visual := str((spec as Dictionary).get("visual", "bolt")) if typeof(spec) == TYPE_DICTIONARY else "bolt"
	return not visual in ["boulder", "thrown_body"]


func _on_skeleton_updated() -> void:
	posed_frames += 1
	totals.posed_frames = int(totals.posed_frames) + 1
	_apply_held_visual()
	_open_mouth()   # N1: the jaw's shape on the head and the beard (GiantJaw)
	_carry_arm_solid()   # N1: the first-person carrying arm out of the shoulder fade
	_sway()   # P46: the hair's tips lag the head's motion
	_look_eyes()   # Gate A: the eyes toward the lock target or the camera's facing
	posed.emit()


## The hair's and the beard's sway (P46) for this rig, once a drawn frame after the pose is final, with what it would
## look up every frame held here (Gate A, lens 6): the head bone's index and the hair's and beard's card meshes, found
## again when the look or the materials change. The head's place, its motion eased by GiantLook.sway_step over the
## wall clock's frame, written as `head_motion` in each shown card mesh's own space, at most GiantLook.SWAY_MAX_M; out
## of the tree (a level reset re-parents the player for a frame) no world transform is read and the last frame is
## forgotten. Shell styles (no `head_motion` uniform) are left out.
func _sway() -> void:
	if _model == null or _skeleton == null:
		return
	if not _model.is_inside_tree() or not _skeleton.is_inside_tree():
		_sway_has = false
		return
	if _sway_dirty:
		_find_sway_meshes()
	if _sway_bone < 0:
		return
	var now := Time.get_ticks_usec()
	var pos: Vector3 = (_skeleton.global_transform * _skeleton.get_bone_global_pose(_sway_bone)).origin
	var motion := Vector3.ZERO
	if _sway_has:
		var dt := clampf(float(now - _sway_t) / 1.0e6, 1.0 / 240.0, 0.1)
		motion = GiantLook.sway_step(_sway_motion, (pos - _sway_pos) / dt, dt)
	_sway_has = true
	_sway_pos = pos
	_sway_t = now
	_sway_motion = motion
	for mi: MeshInstance3D in _sway_meshes:
		if not is_instance_valid(mi):
			_sway_dirty = true
			continue
		if not mi.visible or not mi.is_inside_tree():
			continue
		var mat := mi.material_override as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"head_motion", (mi.global_transform.basis.inverse() * motion).limit_length(GiantLook.SWAY_MAX_M))


## The eyes' `look` (P51's uniform on the Eyes material: x toward the giant's right, y up, at most EYE_LOOK_MAX):
## toward the lock target's focus point when the camera holds one, else along the camera's facing, level (ahead of
## the giant only: a camera that faces him from the front leaves the eyes ahead), in the head's own frame, eased at
## EYE_RATE a second. The iris slides by look x its radius (the shader's iris_r) of the eyeball's polar angle / pi,
## so an eye turned by an angle a takes a / (pi x iris_r): the quarter of the iris's radius is about 7.6 degrees.
## Written through GiantLook.set_param when it moves; presentation only (the camera and the lock are read).
func _look_eyes() -> void:
	if _eye_mat == null or _head_bone < 0 or not _skeleton.is_inside_tree():
		return
	var want := Vector2.ZERO
	var cam: Variant = actor.get("camera_rig") if actor != null and "camera_rig" in actor else null
	if cam is CameraRig and is_instance_valid(cam) and not bool(rig_state().get("dead", false)):
		var rig_cam := cam as CameraRig
		var head := _skeleton.get_bone_global_pose(_head_bone)
		var focus := rig_cam.lock_focus_point()
		var dir := Vector3.ZERO
		if focus != Vector3.INF:
			dir = focus - _skeleton.global_transform * head.origin
		elif rig_cam.camera != null:
			dir = -rig_cam.camera.global_transform.basis.z
			dir.y = 0.0   # the camera's pitch frames the view; only where it faces turns the eyes
		if dir.length_squared() > 1e-8:
			# into the skeleton's space, back through the head's turn from its rest (where it faces Body's front),
			# then into Body's axes
			var dir_s := _skeleton.global_transform.basis.orthonormalized().inverse() * dir.normalized()
			var turn := head.basis.orthonormalized() * _head_rest.inverse()
			var d := _mod.body_dir(turn.inverse() * dir_s)
			var ahead := -d.z
			if ahead > 0.05:
				var per := 1.0 / (PI * EYE_IRIS_R)
				want = Vector2(clampf(atan2(d.x, ahead) * per, -EYE_LOOK_MAX, EYE_LOOK_MAX),
					clampf(atan2(d.y, Vector2(d.x, ahead).length()) * per, -EYE_LOOK_MAX, EYE_LOOK_MAX))
	_eye_look = _eye_look.lerp(want, 1.0 - exp(-EYE_RATE * get_process_delta_time()))
	if _eye_look.distance_squared_to(_eye_sent) > 1e-8:
		_eye_sent = _eye_look
		GiantLook.set_param(_eye_mat, "look", _eye_look)


## The eyes' look now (tests).
func eye_look() -> Vector2:
	return _eye_look


func _find_sway_meshes() -> void:
	_sway_dirty = false
	_sway_meshes.clear()
	_sway_bone = _skeleton.find_bone(GiantLook.SWAY_BONE)
	_head_bone = _skeleton.find_bone("head")
	_head_rest = _skeleton.get_bone_global_rest(_head_bone).basis.orthonormalized() if _head_bone >= 0 else Basis()
	_eye_mat = null
	for id in GiantLook.meshes_of(_model.index, "eyes"):
		var eyes := GiantLook.mesh_node(_model, _model.index, id)
		if eyes != null and eyes.material_override is ShaderMaterial:
			_eye_mat = eyes.material_override as ShaderMaterial
			_eye_sent = Vector2(INF, INF)
	var meshes: Dictionary = _model.index.get("meshes", {})
	for category: String in ["hair", "beard"]:
		for id in GiantLook.meshes_of(_model.index, category):
			if GiantLook.mesh_kind(meshes[id]) != "hair":
				continue
			var mi := GiantLook.mesh_node(_model, _model.index, id)
			if mi != null:
				_sway_meshes.append(mi)


func _on_footfall() -> void:
	totals.rig_footfalls = int(totals.rig_footfalls) + 1


# --------------------------------------------------------------------------- the held body's visual

## The body the giant holds (its actor), or null.
func _held_actor() -> Node3D:
	var grab: Variant = actor.get("grab") if actor != null and "grab" in actor else null
	if grab == null or not (grab as Object).has_method("is_holding") or not bool((grab as Object).call("is_holding")):
		return null
	var e: Variant = (grab as Object).call("held_entity")
	if e == null or not is_instance_valid(e):
		return null
	var a: Variant = (e as CombatEntity).actor
	return a as Node3D if a is Node3D and is_instance_valid(a) else null


func _apply_held_visual() -> void:
	if _mod == null:
		return
	var held := _held_actor() if _mod.holding else null
	if held != _held:
		_start_let_go(held)
		_restore_held()
		_held = held
		_held_visual = held.get_node_or_null("Visual") as Node3D if held != null else null
		_held_base = _held_visual.position if _held_visual != null else Vector3.ZERO
		_held_base_t = _held_visual.transform if _held_visual != null else Transform3D.IDENTITY
	_ease_let_go()
	if _held == null or _held_visual == null or not is_instance_valid(_held_visual) or not is_instance_valid(_held):
		return
	# N1: the giant's frame and how he carries, for the held body's long gear (PersonRig.CARRY_META)
	_held.set_meta(PersonRig.CARRY_META, Transform3D(MotionSmoothing.drawn_transform(body).basis.orthonormalized(),
		Vector3(_mod.carry_big if _mod.in_fist else 0.0, 1.0 if _mod.fp_carry else 0.0, 0.0)))
	var gap := body.global_transform.basis * _mod.held_gap
	if _mod.in_fist:
		# N1: the body in the fist as both are drawn (smooth motion draws the giant and the held body each between its
		# last two ticks: a socket that moves fast - the eat, a throw - would leave the body a tick behind the hand)
		_fist_held_visual()
	else:
		_held_visual.transform = _held_base_t
		_held_visual.position = _held_base + _held_drawn().basis.orthonormalized().inverse() * gap
	_note_drawn(_held, _held_visual, _held_base_t)
	held_visual_writes += 1
	totals.held_visual_writes = int(totals.held_visual_writes) + 1


## The held body as it is drawn this frame (MotionSmoothing.drawn_transform: its tick's transform without smooth motion).
func _held_drawn() -> Transform3D:
	return MotionSmoothing.drawn_transform(_held)


static func _anchor_of(a: Node3D) -> Vector3:
	return a.call("grab_anchor_local") if a.has_method("grab_anchor_local") else Vector3.ZERO


## Puts the held body's visual back where it was (a release, the body's death, a new hold, this rig going).
func _restore_held() -> void:
	if _held != null and is_instance_valid(_held):
		for meta: StringName in [PersonRig.GULP_META, PersonRig.STOW_META, PersonRig.CARRY_META]:
			if _held.has_meta(meta):
				_held.remove_meta(meta)
	if _held_visual != null and is_instance_valid(_held_visual):
		_held_visual.transform = _held_base_t
		_held_visual.position = _held_base
	if _held != null and is_instance_valid(_held) and _held != _let_go:
		_held.remove_meta(DRAWN_META)
	_held = null
	_held_visual = null
	_held_sk_of = null
	_held_sk = null


## N1: a body let go of (put down, thrown, the hold's end) is drawn from where the hand had it to where the simulation
## put it over LET_GO_S (eased), so it leaves the fist rather than jumping out of it; one eaten (hidden) is not.
const LET_GO_S := 0.18
var _let_go: Node3D = null
var _let_go_visual: Node3D = null
var _let_go_from := Transform3D.IDENTITY
var _let_go_base := Transform3D.IDENTITY
var _let_go_t := 1.0


func _start_let_go(next: Node3D) -> void:
	if _let_go != null and is_instance_valid(_let_go) and _let_go != _held:
		_let_go.remove_meta(DRAWN_META)
	_let_go = null
	if _held == null or not is_instance_valid(_held) or _held == next or _held_visual == null \
			or not is_instance_valid(_held_visual) or not _held.is_inside_tree() or not _held.is_visible_in_tree():
		return
	_let_go = _held
	_let_go_visual = _held_visual
	_let_go_from = MotionSmoothing.drawn_transform(_held_visual)
	_let_go_base = _held_base_t
	_let_go_t = 0.0


func _ease_let_go() -> void:
	if _let_go == null:
		return
	if not is_instance_valid(_let_go) or not is_instance_valid(_let_go_visual) or _let_go == _held \
			or not _let_go.is_inside_tree() or not _let_go.is_visible_in_tree():
		if is_instance_valid(_let_go) and _let_go != _held:
			_let_go.remove_meta(DRAWN_META)
		_let_go = null
		return
	_let_go_t = minf(_let_go_t + get_process_delta_time() / LET_GO_S, 1.0)
	var drawn := MotionSmoothing.drawn_transform(_let_go)
	var to := drawn * _let_go_base
	var t := smoothstep(0.0, 1.0, _let_go_t)
	_let_go_visual.transform = drawn.affine_inverse() * _let_go_from.interpolate_with(to, t)
	_note_drawn(_let_go, _let_go_visual, _let_go_base)
	if _let_go_t >= 1.0:
		_let_go_visual.transform = _let_go_base
		_let_go.remove_meta(DRAWN_META)
		_let_go = null


## N1: a body this rig draws away from where the simulation has it (held, or being let go of) carries its own frame
## as last drawn (world space) under DRAWN_META; drawn_point maps a point on it (in the simulation: an anchor, a hit
## number's place) to where it was drawn, even when the simulation has just moved the body (a crush lets go in the
## tick it hits). Presentation only (HitFeedback's numbers read it).
const DRAWN_META := &"n1_drawn_frame"


func _note_drawn(actor: Node3D, vis: Node3D, base: Transform3D) -> void:
	actor.set_meta(DRAWN_META, MotionSmoothing.drawn_transform(actor) * vis.transform * base.affine_inverse())


static func drawn_point(actor: Node, p: Vector3) -> Vector3:
	var a := actor as Node3D
	if a == null or not is_instance_valid(a) or not a.has_meta(DRAWN_META) or not a.is_inside_tree():
		return p
	var drawn: Transform3D = a.get_meta(DRAWN_META)
	return drawn * (a.global_transform.affine_inverse() * p)


## The body being let go of now (tests), or null.
func letting_go() -> Node3D:
	return _let_go


## N1: a person in the fist. The part held (the waist: WAIST of the grab point's height; for a body big beside the
## giant, PoseBrainModifier.carry_big - a man to a stage-2 or -3 giant - the middle of the trunk: GRIP_BIG) is on the fist's
## grip axis at PoseBrainModifier.held_centre (where the fingers close round it), and the body stands along that axis
## (`grip_up`: upright in the carry, thumb up). A big body is tucked under the arm instead: flat along the giant's side,
## face down, head toward his front, the forearm across its waist, so it reads as carried from the front and from
## behind. The eat (third person): the hand turns the fist so its thumb's side
## points at the mouth (PoseBrainModifier.EAT_HAND), so the person comes head first to the lips in it; in the tuck
## (EAT_TUCK) they slide out of the fist along that line into the open mouth until their head is EAT_DEPTH deep
## (inside the head, short of its back), no wider than the mouth (EAT_MOUTH_W) and no longer than that depth (the
## share they shrink to, eat_fit: none from stage 8, a little at 6 and 7). In first person the hand shows them upright
## facing the camera, then they slide head first toward the mouth under the camera (eat_into). Only the visual moves.
const WAIST := 0.8
## The fist's half height along its grip (Body space): a small body's chest (GRIP_CHEST of the grab point's height)
## stands that far above its grip point, at the lowest the thighs (GRIP_LOWEST).
const FIST_HALF := 0.055
const GRIP_CHEST := 0.93
const GRIP_LOWEST := 0.45
## (its own frame, shares of the grab point's height)
const GRIP_BIG := Vector3(0.0, 0.72, 0.0)
## A person's height (feet to crown) from their grab point's height, and their shoulders' width from it.
const HEIGHT_PER_ANCHOR := 1.5
const SHOULDERS_PER_ANCHOR := 0.42
const EAT_TURN := Vector2(0.2, 0.7)
## The windup's share over which a held person's gear is stowed against him (PersonRig.STOW_META), third person.
const EAT_STOW := Vector2(0.05, 0.45)
const EAT_TUCK := Vector2(0.76, 0.95)
## The open mouth's width and how deep the crown goes in (Body space, stage-1 metres; the back of the head is ~0.4
## behind the lips).
const EAT_MOUTH_W := 0.075
const EAT_DEPTH := 0.24
## The gape's (PoseBrainModifier.eat_gape): the mouth's opening then, across its tallest (the body goes in on its side,
## its shoulders along it), and how deep the crown goes down the swallow's line (eat_throat: back and down from the
## lips into the throat, inside the head and the neck).
const EAT_GAPE_W := 0.1
const EAT_THROAT_DEPTH := 0.36
## How far across (not along) a body going into a gape is drawn: the arms and legs a little in.
const EAT_SQUEEZE := 0.7
## The legs fold at the hip and the knee and flutter as he goes in (PersonRig.GULP_META, eased over this share of the
## windup), so they never stand out of the mouth straight; folded, he is EAT_FOLD_SHORT shorter from crown to feet.
const EAT_FOLD := Vector2(0.5, 0.88)
const EAT_FOLD_SHORT := 0.22
var _held_base_t := Transform3D.IDENTITY
## The scale the person was drawn at for the bite (1 = their size; tests, the probe).
var eat_fit := 1.0


## The point of the held body (its own frame) that is in the fist now: the waist, or the middle of the trunk for a big body.
func held_grip_local(a: Node3D) -> Vector3:
	var anchor := _anchor_of(a)
	# (a small body is held lower, by the hips or the thighs, so its chest and head stand out of the top of the fist)
	var size := maxf(a.global_transform.basis.get_scale().y, 1e-3)
	var low := anchor.y * GRIP_CHEST - FIST_HALF * body_scale / size
	var waist := Vector3(anchor.x, clampf(low, anchor.y * GRIP_LOWEST, anchor.y * WAIST), anchor.z)
	if _mod == null or not _mod.in_fist or _mod.carry_big <= 0.0:
		return waist
	var g := GRIP_BIG
	return waist.lerp(Vector3(anchor.x + anchor.y * g.x, anchor.y * g.y, anchor.z + anchor.y * g.z), _mod.carry_big)


## The scale a person whose grab point stands `anchor_y` (world metres) over their feet takes to fit the mouth of a
## giant of body scale `k`: no wider than the open mouth, no longer than EAT_DEPTH (1 when they fit as they are).
## `gape`: the share of the gape the mouth opens to (PoseBrainModifier.eat_gape).
static func eat_fit_for(anchor_y: float, k: float, gape := 0.0) -> float:
	if anchor_y <= 0.0:
		return 1.0
	var w := lerpf(EAT_MOUTH_W, EAT_GAPE_W, gape)
	var d := lerpf(EAT_DEPTH, EAT_THROAT_DEPTH, gape)
	return minf(1.0, minf(w * k / (anchor_y * SHOULDERS_PER_ANCHOR), d * k / (anchor_y * HEIGHT_PER_ANCHOR)))


func _fist_held_visual() -> void:
	var bt := MotionSmoothing.drawn_transform(body)
	var ht := _held_drawn()
	var held_b := ht.basis.orthonormalized()
	var size := ht.basis.get_scale()
	var grip_local := held_grip_local(_held)
	var centre := bt * _mod.held_centre
	var up := (bt.basis * _mod.grip_up).normalized()
	# (the body along the grip axis: the least turn of its own upright onto it)
	var rot := Quaternion(held_b.y.normalized(), up) * held_b.get_rotation_quaternion()
	var big := _mod.carry_big
	if big > 0.0:
		# (along the giant's side, head toward his front - turned a little out and up, face down and a little out - so
		# his head and shoulders stand out past the giant's front and he reads as a man from the front as well)
		var fwd := bt.basis * Vector3.FORWARD
		var out := bt.basis * Vector3.LEFT
		fwd.y = 0.0
		out.y = 0.0
		if fwd.length_squared() > 1e-8 and out.length_squared() > 1e-8:
			rot = rot.slerp(tuck_basis(fwd.normalized(), out.normalized()).get_rotation_quaternion(), big)
	var sc := 1.0
	var squeeze := 1.0
	var at := centre
	var f := _mod.eat_reach if _mod.holding else 0.0
	eat_fit = 1.0
	var fold := smoothstep(EAT_FOLD.x, EAT_FOLD.y, f) if f > 0.0 and _mod.eat_mouth_live else 0.0
	if fold > 0.0:
		_held.set_meta(PersonRig.GULP_META, fold)
	elif _held.has_meta(PersonRig.GULP_META):
		_held.remove_meta(PersonRig.GULP_META)
	if f > 0.0 and _mod.eat_mouth_live:
		var tuck := smoothstep(EAT_TUCK.x, EAT_TUCK.y, f)
		var turn := smoothstep(EAT_TURN.x, EAT_TURN.y, f)
		var k := bt.basis.get_scale().x
		var anchor_y := _anchor_of(_held).y * size.y
		var mouth := bt * _mod.eat_into
		var dir := mouth - centre
		dir = dir.normalized() if dir.length_squared() > 1e-10 else up
		if _mod.eat_fp:
			# (first person: upright facing the camera, the face toward the eye, then head first to the mouth)
			var to_eye := bt * _mod.eat_eye - centre
			to_eye -= up * to_eye.dot(up)
			if to_eye.length_squared() > 1e-8:
				var facing := Basis.looking_at(to_eye.normalized(), up).get_rotation_quaternion()
				rot = rot.slerp(facing, turn)
		elif _mod.eat_gape > 0.0:
			# (a gape: the body turns on its side in the fist as the hand comes up, its shoulders along the mouth's
			# height, so it goes in through the opening's tallest)
			rot = Quaternion(Basis(rot).y.normalized(), _side_roll(Basis(rot), Basis(rot).y.normalized(),
				(bt.basis * _mod.eat_up).normalized()) * turn * _mod.eat_gape) * rot
		# (a person's gear - a sword, a shield - stands out of the body: in third person it is stowed against him as
		# the hand brings him up, before the turn head first, so it goes in with him; PersonRig.STOW_META)
		if not _mod.eat_fp:
			_held.set_meta(PersonRig.STOW_META, smoothstep(EAT_STOW.x, EAT_STOW.y, f))
		if _mod.eat_fp:
			eat_fit = 1.0
			var head_first := Quaternion(Basis(rot).y.normalized(), dir) * rot
			rot = rot.slerp(head_first, tuck)
			at = centre.lerp(mouth, tuck)
		else:
			# (third person: on the modifier's line through the lips, the crown eat_depth past them, at eat_size - a
			# gape's line turns down the throat - from the fist's hold, which it takes over early in the tuck; a gape turns
			# the body on its side, its shoulders along the mouth's height)
			var gape := _mod.eat_gape
			eat_fit = eat_fit_for(anchor_y, k, gape)
			sc = _mod.eat_size
			# (a gape: his arms and legs, which stand out of his body, drawn in a little as he passes the lips)
			squeeze = lerpf(1.0, EAT_SQUEEZE, smoothstep(0.0, 0.25, tuck) * minf(gape * 2.0, 1.0))
			var line := (bt.basis * _mod.eat_line).normalized()
			var head_first := Quaternion(Basis(rot).y.normalized(), line) * rot
			if gape > 0.0:
				head_first = Quaternion(line, _side_roll(Basis(head_first), line, (bt.basis * _mod.eat_up).normalized())
					* gape) * head_first
			rot = rot.slerp(head_first, tuck)
			var above := (anchor_y * HEIGHT_PER_ANCHOR - grip_local.y * size.y) * sc
			var on_line := mouth + line * (_mod.eat_depth * k - above)
			at = centre.lerp(on_line, smoothstep(0.0, 0.35, tuck))
			if fold > 0.0:
				# (his folded legs stand off his long axis, his feet toward a lip: the body is drawn across by half of
				# that, so the head and the feet both go through the opening's middle)
				var bb := Basis(rot) * Basis.from_scale(size * sc * Vector3(squeeze, 1.0, squeeze))
				at -= bb * _held_legs_across() * (EAT_LEGS_CENTRED * fold * tuck)
			# (the last of the windup: on in, down the swallow for a gape, his feet past the lower teeth into the dark
			# before the bite)
			at += line * EAT_SWALLOW_PUSH * k * smoothstep(EAT_TUCK.y - 0.1, 1.0, f)
	elif _held.has_meta(PersonRig.STOW_META):
		_held.remove_meta(PersonRig.STOW_META)
	var b := Basis(rot) * Basis.from_scale(size * sc * Vector3(squeeze, 1.0, squeeze))
	var as_actor := Transform3D(b, at - b * grip_local)
	_held_visual.transform = ht.affine_inverse() * as_actor * _held_base_t   # (its own node, in the held body's frame)


## The share of his folded legs' stand off his long axis the body is drawn back across by as he goes in.
const EAT_LEGS_CENTRED := 0.5
## How much deeper than eat_depth he goes over the windup's last ticks (Body space, stage-1 metres).
const EAT_SWALLOW_PUSH := 0.1
var _held_sk: Skeleton3D = null
var _held_sk_of: Node3D = null
var _held_sk_bones := PackedInt32Array()


## How far across his long axis (the held body's own frame, its +Y the axis, at its own size) the folded legs (the
## knees' and the feet's middle) stand from the head, as posed last frame; zero without a skinned body.
func _held_legs_across() -> Vector3:
	if _held_sk_of != _held_visual:
		_held_sk_of = _held_visual
		_held_sk = null
		_held_sk_bones.clear()
		var found := _held_visual.find_children("*", "Skeleton3D", true, false) if _held_visual != null else []
		if not found.is_empty():
			_held_sk = found[0] as Skeleton3D
			for b: String in ["head", "calf_l", "calf_r", "ball_l", "ball_r"]:
				_held_sk_bones.append(_held_sk.find_bone(b))
	if _held_sk == null or not is_instance_valid(_held_sk) or _held_sk_bones.has(-1):
		return Vector3.ZERO
	# (the skeleton in the held body's own frame: the visual's own placement taken off)
	var rel := _held_base_t * (_held_visual.global_transform.affine_inverse() * _held_sk.global_transform)
	var head := rel * _held_sk.get_bone_global_pose(_held_sk_bones[0]).origin
	var legs := Vector3.ZERO
	for j in range(1, 5):
		legs += rel * _held_sk.get_bone_global_pose(_held_sk_bones[j]).origin
	var off := legs * 0.25 - head
	return Vector3(off.x, 0.0, off.z)


## Tests and the probe: where the held body's limbs (feet, knees, hands, its head) stand against the mouth in a
## third-person eat, in Body space (stage-1 metres) along the way in (`eat_line`): "out" how far the farthest of them
## stands before the lips (negative: all are past them), "side" how far from the line the widest one past the lips
## is, "head_out" how far the head stands before them. Empty outside an eat. Not run per frame.
const LIMB_BONES := ["ball_l", "ball_r", "foot_l", "foot_r", "calf_l", "calf_r", "hand_l", "hand_r", "head"]


func held_against_mouth() -> Dictionary:
	if _mod == null or _held == null or not is_instance_valid(_held) or not _mod.eat_mouth_live or _mod.eat_fp \
			or _held_visual == null:
		return {}
	var found := _held_visual.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return {}
	var sk := found[0] as Skeleton3D
	var to_body := MotionSmoothing.drawn_transform(body).affine_inverse()
	var out := -INF
	var side := 0.0
	var line := _mod.eat_line.normalized()
	var head_out := INF
	for b: String in LIMB_BONES:
		var i := sk.find_bone(b)
		if i < 0:
			continue
		var p := to_body * (sk.global_transform * sk.get_bone_global_pose(i).origin)   # (Body space)
		var d := p - _mod.eat_into
		var along := d.dot(line)
		out = maxf(out, -along)
		if along > 0.0:
			side = maxf(side, (d - line * along).length())
		if b == "head":
			head_out = -along
	return {"out": out, "side": side, "head_out": head_out}


## Tests and the probe: the held body's gear (its visible "Gear_" pieces and PersonRig.STOW_PROPS, their boxes'
## corners) against the mouth as held_against_mouth measures: "out" how far the farthest corner stands before the
## lips, "side" how far from the line the widest corner at or past the lips (within EAT_LIPS_BAND before them) is.
## Empty outside an eat or without gear.
const EAT_LIPS_BAND := 0.02


func held_gear_against_mouth() -> Dictionary:
	if _mod == null or _held == null or not is_instance_valid(_held) or not _mod.eat_mouth_live or _mod.eat_fp \
			or _held_visual == null:
		return {}
	var to_body := MotionSmoothing.drawn_transform(body).affine_inverse()
	var line := _mod.eat_line.normalized()
	var out := -INF
	var side := 0.0
	var any := false
	for n in _held_visual.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not (mi.name.begins_with("Gear_") or PersonRig.STOW_PROPS.has(str(mi.name)) \
				or PersonRig.STOW_PROPS.has(str(mi.get_parent().name))):
			continue
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		any = true
		var a := mi.mesh.get_aabb()
		for c in 8:
			var d := to_body * (mi.global_transform * a.get_endpoint(c)) - _mod.eat_into
			var along := d.dot(line)
			out = maxf(out, -along)
			if along > -EAT_LIPS_BAND:
				side = maxf(side, (d - line * along).length())
	return {"out": out, "side": side} if any else {}


## N1: the tuck under the arm (PoseBrainModifier.carry_big): the body's own frame (x its right, y its head, z its back)
## for a giant facing `fwd` with his off side `out` (both level): the head forward, turned TUCK_YAW_DEG out and
## TUCK_PITCH_DEG up, the face down and turned TUCK_ROLL_DEG out. Its limbs hang toward the ground (PersonRig's hang).
const TUCK_YAW_DEG := 18.0
const TUCK_PITCH_DEG := 22.0
const TUCK_ROLL_DEG := 30.0


static func tuck_basis(fwd: Vector3, out: Vector3) -> Basis:
	var yaw := deg_to_rad(TUCK_YAW_DEG)
	var pitch := deg_to_rad(TUCK_PITCH_DEG)
	var roll := deg_to_rad(TUCK_ROLL_DEG)
	var head := (fwd * cos(yaw) + out * sin(yaw)) * cos(pitch) + Vector3.UP * sin(pitch)
	var face := Vector3.DOWN * cos(roll) + out * sin(roll)
	var back := -face
	back = (back - head * back.dot(head)).normalized()
	return Basis(head.cross(back), head, back).orthonormalized()


## The turn about `axis` (a body's long axis) that brings the body's shoulders (basis `b`'s x) along `up` (the mouth's
## height), the nearer way round (either side of him).
static func _side_roll(b: Basis, axis: Vector3, up: Vector3) -> float:
	var side := b.x
	side -= axis * side.dot(axis)
	up -= axis * up.dot(axis)
	if up.length_squared() < 1e-8 or side.length_squared() < 1e-8:
		return 0.0
	var roll := side.normalized().signed_angle_to(up.normalized(), axis)
	if roll > PI * 0.5:
		roll -= PI
	elif roll < -PI * 0.5:
		roll += PI
	return roll


## N1: the off arm carrying a person in first person (PoseBrainModifier.fp_carry) holds its fist low in the view,
## inside the first-person shoulder fade's range (giant_first_person.gdshaderinc): while it does, the fade spares the
## off side's forearm and hand in front of the shoulder caps (`fp_carry_arm`, an instance parameter on the giant's
## meshes, eased in and out at FP_CARRY_ARM_RATE a second), so the person does not stand on a stippled arm. Third
## person never sets it (and the fade applies only with the camera in the head).
const FP_CARRY_ARM_PARAM := &"fp_carry_arm"
const FP_CARRY_ARM_RATE := 4.0
var fp_carry_arm := 0.0
var _fp_carry_arm_sent := 0.0


func _carry_arm_solid() -> void:
	var want := 1.0 if _mod != null and _mod.fp_carry else 0.0
	fp_carry_arm = move_toward(fp_carry_arm, want, get_process_delta_time() * FP_CARRY_ARM_RATE)
	if fp_carry_arm == _fp_carry_arm_sent or _skeleton == null:
		return
	_fp_carry_arm_sent = fp_carry_arm
	for c in _skeleton.get_children():
		var mi := c as MeshInstance3D
		if mi != null and mi.name != GiantJaw.INSIDE_NAME:
			mi.set_instance_shader_parameter(FP_CARRY_ARM_PARAM, fp_carry_arm)


## N1: the mouth's opening now (PoseBrainModifier.mouth_open) on every shown mesh that carries GiantJaw's shape (the
## head and a beard: their shells too), and the head's tip back on long hair (GiantNape), written when it changes; a mesh shown while it stands open takes it next frame.
var mouth_sent := 0.0
var gape_sent := 0.0
var tip_sent := 0.0
## The mouth's opening from which its inside (GiantJaw.inside) is drawn.
const INSIDE_SHOWN := 0.02
## How far off (metres x the giant's scale) the mouth's inside is drawn.
const INSIDE_RANGE_M := 30.0


func _open_mouth() -> void:
	if _mod == null or _skeleton == null:
		return
	var want := _mod.mouth_open
	var gape := _mod.mouth_gape
	var tip := _mod.tip_back
	if want == mouth_sent and want == 0.0 and gape == gape_sent and tip == tip_sent:
		return
	mouth_sent = want
	gape_sent = gape
	tip_sent = tip
	var inside := _skeleton.get_node_or_null(GiantJaw.INSIDE_NAME) as MeshInstance3D
	var head := _model.mesh("Body_Head") if _model != null else null
	if inside != null:
		# (the teeth and the tongue only while the mouth stands open, on the head's layer: first person culls them)
		inside.visible = want > INSIDE_SHOWN and head != null and head.is_visible_in_tree()
		if head != null:
			inside.layers = head.layers
		# (far off the mouth is a few pixels: its inside is not drawn there, whatever the head's level of detail)
		inside.visibility_range_end = INSIDE_RANGE_M * maxf(body_scale, 1.0)
	for c in _skeleton.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null or mi.get_blend_shape_count() == 0:
			continue
		var at := mi.find_blend_shape_by_name(GiantJaw.SHAPE)
		if at >= 0:
			mi.set_blend_shape_value(at, want)
		var at_g := mi.find_blend_shape_by_name(GiantJaw.SHAPE_GAPE)
		if at_g >= 0:
			mi.set_blend_shape_value(at_g, gape)
		var at_t := mi.find_blend_shape_by_name(GiantNape.SHAPE)
		if at_t >= 0:
			mi.set_blend_shape_value(at_t, tip)   # (long hair kept hanging as the head tips back: GiantNape)


# --------------------------------------------------------------------------- paint, weapon, scale

func _update_flash(delta: float) -> void:
	var active := _flash > 0.0 or _flash_applied > 0.0 or _tint_dirty
	super._update_flash(delta)
	if active and _model != null:
		RigPaint.paint_shaders(GiantLook.materials(_model), _tint, _flash_applied, _flash_color)


## The weapon visual goes under WeaponSocket (in the fist) instead of the stylized arm; `hand_offset` (the
## arm's 1.5 m) does not apply. null takes the weapon away.
func set_weapon_visual(weapon: Node3D, _hand_offset := Vector3(0.0, 0.0, -1.5)) -> void:
	if weapon_visual != null and is_instance_valid(weapon_visual):
		_forget_materials(weapon_visual)
		if weapon_visual.get_parent() != null:
			weapon_visual.get_parent().remove_child(weapon_visual)
		weapon_visual.queue_free()
	weapon_visual = weapon
	if weapon == null or _socket == null:
		return
	weapon.position = Vector3.ZERO
	_socket.add_child(weapon)
	_make_materials_unique(weapon)
	_tint_dirty = true


# --------------------------------------------------------------------------- the look and the reads

## GiantLook.apply on the model (PlayerAppearance calls it with Appearance.to_look of the giant's record).
func apply_look(look: Dictionary) -> void:
	_look = look.duplicate(true)
	_sway_dirty = true
	if _model != null:
		GiantLook.apply(_model, _model.index, look)
	if _secondary != null:
		_secondary.configure(SecondaryMotion.chains_for(_model.index, shown_meshes()))   # configure() resets
	_tint_dirty = true


## Growth rescales the body: the springs start again at rest at the new size (P50).
func set_body_scale(k: float) -> void:
	super.set_body_scale(k)
	if _secondary != null:
		_secondary.reset()


func model() -> GiantModel:
	return _model


func weapon_socket() -> Node3D:
	return _socket


func skeleton() -> Skeleton3D:
	return _skeleton


func modifier() -> PoseBrainModifier:
	return _mod


## The hair's, beard's and cape's springs (null without the layers).
func secondary() -> SecondaryMotion:
	return _secondary


func animation_tree() -> AnimationTree:
	return _tree


func layers_on() -> bool:
	return _layers


## This frame's source of the legs: "dead", "airborne", "landing", "stomp", "roar", "motion", "walking",
## "turning", "bracing" or "stance" (the class notes), and the tree's blend weights (BLEND_PARAMS' keys).
func legs_source() -> String:
	return _legs


func blend_weights() -> Dictionary:
	return _w.duplicate()


## The visible weapon [grip, tip] in global space (valid inside `posed`): the socket (the fist; a worn weapon's, the
## elbow) and the weapon mesh's far end (headless: the socket's -Z for the weapon's length).
func visible_weapon_segment() -> Array:
	if _socket == null:
		return []
	var grip := _socket.global_position
	var dir := (-_socket.global_transform.basis.z).normalized()
	var length := float(actor.get("weapon_length")) if actor != null and "weapon_length" in actor else 1.85 * body_scale
	# W1: the fist holds the weapon grip_main of its length from the butt (a worn one runs along the forearm from the
	# socket at the elbow): the segment runs from the socket to the weapon's own far end, its length from its butt
	var w: Variant = actor.get("weapon") if actor != null and "weapon" in actor else null
	if _mod != null and weapon_visual != null and is_instance_valid(weapon_visual) and weapon_visual.get_parent() == _socket \
			and typeof(w) == TYPE_DICTIONARY:
		var vt := weapon_visual.global_transform
		if _mod.grip().worn():
			return [grip, vt * Vector3(0.0, 0.0, -float((w as Dictionary).get("length_m", 1.85)))]   # (fitted to the forearm)
		return [grip, vt.origin + (-vt.basis.z).normalized() * length]
	return [grip, grip + dir * length]


## A palm in global space (valid inside `posed`): the modifier's, or the brain's hand marker headless.
func palm_global(left: bool) -> Vector3:
	if _mod != null:
		return body.global_transform * (_mod.palm["l" if left else "r"] as Vector3)
	var arm := off_arm if left else weapon_arm
	var hand := arm.get_node_or_null(HAND_PATH) as Node3D if arm != null else null
	return hand.global_position if hand != null else global_position


## The look's name: the preset of the giant's record when the record is that preset's, else "custom".
func look_name() -> String:
	if own_look != "":
		return own_look
	var app: Variant = actor.get("appearance") if actor != null and "appearance" in actor else null
	if app == null or not (app as Object).has_method("record"):
		return "default"
	var rec: Dictionary = (app as Object).call("record")
	var preset := str(rec.get("preset", ""))
	var base := Appearance.preset_record(preset) if preset != "" else {}
	if not base.is_empty() and (base == rec or Appearance.sanitize(base, "", false).record == rec):
		return preset
	return "custom"


## The index meshes shown now, sorted.
func shown_meshes() -> Array:
	var out: Array = []
	if _model == null:
		return out
	for id: String in _model.index.get("meshes", {}):
		var mi := _model.mesh(id)
		if mi != null and mi.visible:
			out.append(id)
	out.sort()
	return out


## This rig's numbers (plan §2.9): the look, the layers, posed frames, modifier runs, held-visual writes,
## the meshes shown and the brain's footfalls; P50: secondary-motion frames, the chains running, the flinches
## played and refused, the teleports the springs reset on.
func skin_stats() -> Dictionary:
	return {"look": look_name(), "layers": _layers, "posed_frames": posed_frames,
		"modifier_runs": _mod.runs if _mod != null else 0, "held_visual_writes": held_visual_writes,
		"shown_meshes": shown_meshes(), "rig_footfalls": footfalls,
		"secondary_frames": _secondary.frames if _secondary != null else 0,
		"chains": Array(_secondary.chains) if _secondary != null else [], "flinches": flinches,
		"flinches_refused": flinches_refused, "teleports": teleports}
