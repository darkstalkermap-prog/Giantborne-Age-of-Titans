class_name PersonRig
extends ActorRig
## A realistic person in play (P60; plan M11 §2.9, decisions 3, 4 and 12): soldiers, archers, mages, pikemen,
## shieldmen, bannermen, the iron guard and siege crews. The pose brain stays: this is an ActorRig, and
## ActorRig._process computes every pose on the frame clock as before (the stylized pivots under Visual/Body -
## HipL, HipR, Torso, ShoulderL, ShoulderR - stay, with no meshes); the body follows it at one of three levels,
## chosen every frame for every person at once (_allocate):
##
##   skinned  a pooled PersonModel under Visual/Body ("Model": P59's body variant on the 23-bone skeleton), one
##            AnimationPlayer in manual mode playing P59's clips from the brain's state - the walk and the run on
##            the brain's walk phase, the flee, the brace, the held body's limp and the thrown body's tumble, the
##            death - seeked with seek(t, false) and advanced (probe 7), each change of clip cross-faded over
##            FADE_S; then the arms: while the brain acts (an attack, a cast, a block, a brace, a pose override)
##            each arm is put where the brain's arm pose points by a two-bone solve (the torso's twist on the
##            spine), during a weapon arc by tip matching (TipMatching on the person's own joints: the visible
##            weapon shows the tested swing); otherwise the clips' arms swing as they walk. The gear (P59's
##            gear.glb: the weapon in the right fist, a shield on the left forearm, a quiver on the back) follows
##            the bones. Draw calls: the body, the weapon and a shield; one shadow draw (the body).
##   crowd    the role's crowd-pose mesh (hold, brace, advance, flee) as an instance of a MultiMesh, with the
##            palette row and the flash in its custom data (CrowdRenderer: the formation's renderer for its
##            members, one shared renderer for everyone else);
##   far      the role's far mesh, the same way.
## Skinned first: the held, the thrown, the striking, the staggered and the falling; then the nearest to the giant
## (in the giant's distance scale) within SKIN_RADIUS_M; never more than MAX_SKINNED (the `--people-cap=N`
## command line lowers it) - a held body is skinned even then. A person not skinned is a crowd instance out to
## its far distance from the camera (the record's render_lod_m x the giant's distance scale's square root), a far
## instance beyond. The levels are decided every ALLOC_FRAMES frames; an instanced person poses no pivots and reads
## its brain's state as often as the levels are decided (the CPU of a crowd: docs/systems/P60.md). A corpse: the death plays skinned; CORPSE_AFTER_S after the fall ends the body becomes a
## `corpse` crowd instance and frees its slot. AI LOD tier 2 (dormant): Visual/LodProxy shows the far mesh as
## EnemyActor already does (one instance of its own).
##
## Who the person is (PersonLook): the record's `body` (the role, a named variant, palette overrides, the gear),
## else the scene's exports; the variant and the palette row by the hash of the entity id (decision 12: no random
## stream is read). The skinned layers run where something is drawn, as the giant's (decision 6): with a display,
## with --skin, or after enable_for_tests(); never with --no-skin. Headless nothing is made or instanced: the
## brain poses its empty pivots as before.
##
## Presentation only (plan M10 §2.7, extended to the people): this rig writes under its own Visual node and reads
## the actor; nothing in the simulation reads it. PEOPLE_STATS (--skin-stats): run_stats(), printed by the
## Autopilot at exit, proves what ran.

## After the skinned body was posed this frame (the weapon's segment is valid inside it).
signal posed

const MAX_SKINNED := 16
## P64 (plan M11 §3.17 design 3, the people's tier): at the `low` graphics preset (the Web) this many are skinned; the
## Web bench's people's CPU with sixteen was twice its 2.5 ms (docs/systems/P64.md).
const LOW_SKINNED := 12
## P64b for the people (as CreatureSlots.half_rate for the brutes and wolves): a skinned person wholly outside the
## camera's view - a sphere of this many metres x its height scale round its middle, its gear in it (a pike held up
## reaches about 2 m above the shoulder) - that is not acting and not held poses its body every other frame, the
## skipped frame's time carried over to the next (its clips keep their clock). Its brain still runs every frame.
## The view is the camera's when the levels were last decided (no camera: every frame).
const OUT_OF_VIEW_RADIUS := 2.5
## PERF4 (the frame in a town in the browser): a skinned person in view poses every frame within this many metres of
## the camera, every second frame to POSE_HALF_M, every third to POSE_THIRD_M, every fourth beyond (x the square root
## of the giant's distance scale: a person 50 m off is a figure of a few dozen pixels).
## A person acting (striking, bracing, falling) or held poses every frame wherever it is.
const POSE_FULL_M := 16.0
const POSE_HALF_M := 32.0
const POSE_THIRD_M := 56.0
const GROUP := "person_rigs"
enum Level { NONE, SKINNED, CROWD, FAR, CORPSE, DORMANT }
const LEVEL_NAMES := ["none", "skinned", "crowd", "far", "corpse", "dormant"]
const MODEL_NAME := "Model"
const SOCKET_NAME := "WeaponSocket"
const POSES_PATH := "CrowdPoses"
const LOD_PROXY := "LodProxy"
## The clips' cross-fade (seconds; plan §2.9).
const FADE_S := 0.15
## Skinned out to this distance from the giant (metres x the giant's distance scale), the cap allowing.
const SKIN_RADIUS_M := 40.0
## A skinned person keeps its slot against a newcomer this much nearer (its distance x this).
const KEEP_SHARE := 0.85
## The far mesh beyond this distance from the camera when the record sets no render_lod_m (metres).
const FAR_DEFAULT_M := 45.0
## The levels are decided every this many frames (a person that starts to strike waits at most that long).
const ALLOC_FRAMES := 2
## A corpse leaves the skinned level this long after its fall ended (seconds).
const CORPSE_AFTER_S := 2.0
## The gaits: the run's clip above this speed (m/s, x the height scale). The walk clip covers the manifest's
## walk_cycle_m a cycle (P59b: 1.5 m, a natural 0.75 m step at 1.8 m): its time is the brain's walk phase (two
## stride_length_m a turn) scaled by 2 stride_length_m / walk_cycle_m, so no foot slides; the run and the flee
## cover the manifest's run_cycle_m (RUN_CYCLE_M without it) on a phase of their own (the brain's would turn them
## over twice as fast).
const RUN_FROM_MPS := 2.6
const RUN_CYCLE_M := 2.6
const WALK_CYCLE_M := 1.8
## P62: a fleeing civilian standing this long cowers (seconds), the crouch faded in and out over COWER_FADE_S.
const COWER_AFTER_S := 0.5
## P65b: a person standing and turning faster than TURN_STEP_FROM (rad/s; to TURN_STEP_TO to stop) steps round on the
## walk clip, a cycle every TURN_STEP_RAD of turn, instead of pivoting on planted feet (the feet slid round).
const TURN_STEP_FROM := 1.1
const TURN_STEP_TO := 0.5
const TURN_STEP_RAD := 2.4
const COWER_FADE_S := 0.35
## The thrown body's tumble and the held body's limp play at their own pace.
const HELD_RATE := 1.0
## How fast the arms go over to the brain's pose and back to the clips' (1 / s of weight).
const ARM_RATE := 10.0
## The brain's arm reaches this share of the real arm's reach (the generic mapping, as the giant's).
const GENERIC_REACH_USE := 0.9
## The fist's centre, in the hand bone's own frame (the bone's +Y runs from the wrist to the knuckles, +X across the
## curled fingers toward the thumb, +Z out of the palm's back), and the line a carried blade or haft takes from it:
## P59b's grip landmark of the variant (the manifest's grip_local_<side> and grip_axis_<side>: the handle through
## the curl of the four fingers, toward the index's side); these where a variant has none.
const FIST_LOCAL := Vector3(0.0, 0.075, 0.0)
const FIST_AXIS := Vector3(0.44, 0.88, 0.2)
## The elbow's pole (Body space, per arm: down, back and out).
const POLES := {"r": Vector3(0.55, -0.55, 0.6), "l": Vector3(-0.55, -0.55, 0.6)}
## Gear held upright when the clips carry it (a pike or a staff stands, a bow hangs), leaning this far forward.
const UPRIGHT_GEAR := ["spear", "staff", "bow"]
const UPRIGHT_LEAN_DEG := 8.0
## The gear's fit (a piece of gear.glb: its grip at the origin and its length along +Y): a scale along the length
## and a shift of the grip (metres at 1.8 m), so the pike is the formation's 4.2 m with 3.5 m before the hand, and
## the blade ends where the gameplay sword's length does.
const GEAR_FIT := {"spear": {"scale": 1.6, "shift": 1.22}, "sword": {"scale": 1.08, "shift": 0.0}}

## P64c: the strikes and braces keyed on the action (not on its hit shape: the box rig's sector pulse put onto real
## arms read as a T-pose). Each action's keys, mixed on its own clock (strike_key): "ready" -> "top" over the windup
## (eased out: drawn back), "top" -> "hit" over the first half of the active phase, "hit" -> "ready" over the
## recovery; a brace ("hold": true) is lowered into over the windup and held. A key: "r" [the weapon fist's direction
## from its shoulder (yaw, pitch: AttackGeometry's), its share of the palm's reach], "w" the weapon's direction (yaw,
## pitch), "haft" the off fist on the weapon this far above the weapon fist (metres at 1.8 m) or "l" [the off fist's
## direction, its share, the hand's long axis (actor space)], "twist" the torso's (degrees, + to the left), "lean" the
## spine bent forward (degrees), "kick" the right hip's flexion and the knee's bend (degrees). A weapon arc's ("arc":
## true, the mage's staff) keys are its windup only: its active phase keeps tip matching (the tested swing) with the
## off hand on the haft.
const STRIKE_KEYS := {
	"ability.pike_thrust": {"ready": {"r": [Vector2(28.0, -58.0), 0.72], "w": Vector2(-2.0, 14.0), "haft": 0.5, "twist": 0.0, "lean": 4.0},
		"top": {"r": [Vector2(42.0, -62.0), 0.5], "w": Vector2(-2.0, 12.0), "haft": 0.5, "twist": -22.0, "lean": 0.0},
		"hit": {"r": [Vector2(-6.0, -32.0), 0.74], "w": Vector2(-1.0, 10.0), "haft": 0.45, "twist": -2.0, "lean": 14.0}},
	"ability.shield_bash": {"ready": {"r": [Vector2(22.0, -62.0), 0.82], "w": Vector2(10.0, 35.0),
			"l": [Vector2(10.0, -30.0), 0.6, Vector3(0.9, 0.1, -0.4), Vector3(-1.0, -0.6, 0.3)], "twist": 0.0, "lean": 4.0},
		"top": {"r": [Vector2(35.0, -55.0), 0.7], "w": Vector2(15.0, 40.0),
			"l": [Vector2(38.0, -28.0), 0.5, Vector3(1.0, 0.1, 0.0), Vector3(-1.0, -0.4, 0.4)], "twist": -26.0, "lean": 10.0},
		"hit": {"r": [Vector2(28.0, -62.0), 0.75], "w": Vector2(10.0, 35.0),
			"l": [Vector2(30.0, -14.0), 0.72, Vector3(1.0, 0.1, -0.1), Vector3(-1.0, -0.3, -0.1)], "twist": -14.0, "lean": 18.0}},
	"ability.archer_kick": {"ready": {"r": [Vector2(18.0, -70.0), 0.85], "w": Vector2(10.0, 75.0),
			"l": [Vector2(-25.0, -40.0), 0.75, Vector3(-0.2, -0.5, -0.8)], "twist": 0.0, "lean": 0.0, "kick": Vector2(0.0, 0.0)},
		"top": {"r": [Vector2(35.0, -45.0), 0.75], "w": Vector2(20.0, 60.0), "l": [Vector2(-40.0, -15.0), 0.75, Vector3(-0.5, -0.2, -0.8)],
			"twist": 0.0, "lean": -6.0, "kick": Vector2(80.0, 110.0)},
		"hit": {"r": [Vector2(40.0, -35.0), 0.8], "w": Vector2(25.0, 55.0), "l": [Vector2(-45.0, -10.0), 0.8, Vector3(-0.6, -0.2, -0.7)],
			"twist": 0.0, "lean": -14.0, "kick": Vector2(82.0, 8.0)}},
	"ability.mage_staff": {"arc": true, "ready": {"r": [Vector2(25.0, -40.0), 0.7], "w": Vector2(30.0, 45.0), "haft": 0.25, "twist": 0.0, "lean": 0.0},
		"top": {"r": [Vector2(30.0, 18.0), 0.5], "w": Vector2(120.0, 42.0), "haft": 0.25, "twist": -22.0, "lean": -4.0},
		"hit": {"r": [Vector2(30.0, 18.0), 0.5], "w": Vector2(120.0, 42.0), "haft": 0.25, "twist": -22.0, "lean": -4.0}},
	# W1: the soldier's sword cuts (weapon arcs; their windups were the brain's arm held straight out to the side or
	# straight up). The forehand slash cocks the blade back over the right shoulder, elbow bent and the body turned
	# into it; the chop draws the blade back over the head; over the windup's last RELEASE_SHARE both release onto the
	# tested swing's start ("release": the arc's own start) so the active phase begins where the key ends. The free hand
	# guards before the chest and swings back to balance the cut.
	"ability.soldier_slash": {"arc": true, "ready": {"r": [Vector2(15.0, -62.0), 0.85], "w": Vector2(20.0, -40.0),
			"l": [Vector2(-15.0, -62.0), 0.85, Vector3(0.0, -0.8, -0.4)], "twist": 0.0, "lean": 0.0},
		"top": {"r": [Vector2(35.0, 32.0), 0.38], "w": Vector2(160.0, 40.0),
			"l": [Vector2(-4.0, -18.0), 0.5, Vector3(0.45, -0.2, -0.9)], "twist": -28.0, "lean": 4.0},
		"release": {"r": [Vector2(65.0, -5.0), 0.92], "w": Vector2(65.0, -5.0),
			"l": [Vector2(-12.0, -30.0), 0.55, Vector3(0.2, -0.3, -1.0)], "twist": -14.0, "lean": 6.0},
		"hit": {"r": [Vector2(65.0, -5.0), 0.92], "w": Vector2(65.0, -5.0),
			"l": [Vector2(-30.0, -30.0), 0.7, Vector3(-0.2, -0.3, -1.0)], "twist": -14.0, "lean": 6.0},
		"end": {"r": [Vector2(-80.0, -32.0), 0.6], "w": Vector2(-120.0, -30.0),
			"l": [Vector2(-40.0, -58.0), 0.62, Vector3(-0.2, -0.7, -0.6)], "lean": 12.0}},
	"ability.soldier_chop": {"arc": true, "ready": {"r": [Vector2(15.0, -62.0), 0.85], "w": Vector2(20.0, -40.0),
			"l": [Vector2(-15.0, -62.0), 0.85, Vector3(0.0, -0.8, -0.4)], "twist": 0.0, "lean": 0.0},
		"top": {"r": [Vector2(25.0, 62.0), 0.55], "w": Vector2(175.0, 50.0),
			"l": [Vector2(-6.0, -15.0), 0.5, Vector3(0.45, -0.1, -0.9)], "twist": -8.0, "lean": -6.0},
		"release": {"r": [Vector2(8.0, 70.0), 0.92], "w": Vector2(8.0, 70.0),
			"l": [Vector2(-14.0, -35.0), 0.55, Vector3(0.2, -0.4, -1.0)], "twist": -4.0, "lean": 0.0},
		"hit": {"r": [Vector2(8.0, 70.0), 0.92], "w": Vector2(8.0, 70.0),
			"l": [Vector2(-25.0, -35.0), 0.7, Vector3(0.0, -0.4, -1.0)], "twist": -4.0, "lean": 0.0},
		"end": {"r": [Vector2(-10.0, -62.0), 0.62], "w": Vector2(-20.0, -50.0),
			"l": [Vector2(-35.0, -55.0), 0.62, Vector3(-0.1, -0.7, -0.6)], "lean": 22.0}},
	"ability.formation_brace_pike": {"hold": true, "ready": {"r": [Vector2(25.0, -62.0), 0.8], "w": Vector2(0.0, 75.0), "haft": 0.6, "twist": 0.0, "lean": 0.0},
		"top": {"r": [Vector2(20.0, -84.0), 1.0], "w": Vector2(-2.0, 45.0), "haft": 0.55, "twist": -10.0, "lean": 20.0},
		"hit": {"r": [Vector2(20.0, -84.0), 1.0], "w": Vector2(-2.0, 45.0), "haft": 0.55, "twist": -10.0, "lean": 20.0}},
	"ability.formation_brace_shield": {"hold": true, "ready": {"r": [Vector2(22.0, -62.0), 0.82], "w": Vector2(10.0, 35.0),
			"l": [Vector2(10.0, -30.0), 0.6, Vector3(0.9, 0.1, -0.4), Vector3(-1.0, -0.6, 0.3)], "twist": 0.0, "lean": 0.0},
		"top": {"r": [Vector2(30.0, -50.0), 0.75], "w": Vector2(5.0, 45.0),
			"l": [Vector2(38.0, -20.0), 0.62, Vector3(1.0, 0.05, -0.05), Vector3(-1.0, -0.3, 0.0)], "twist": 0.0, "lean": 12.0},
		"hit": {"r": [Vector2(30.0, -50.0), 0.75], "w": Vector2(5.0, 45.0),
			"l": [Vector2(38.0, -20.0), 0.62, Vector3(1.0, 0.05, -0.05), Vector3(-1.0, -0.3, 0.0)], "twist": 0.0, "lean": 12.0}},
}

## W1: a key with "release" spends this last share of its windup swinging from "top" onto the tested swing's start.
const RELEASE_SHARE := 0.25
## W2: a cut's body after the release (a weapon arc's key with "end"): through the stroke the free hand goes from its
## release key to its "end" key and the spine bends into the cut (the tested swing keeps the weapon arm and the brain's
## twist turns the shoulders with the arc); over the recovery the weapon arm follows through to the "end" key (the
## elbow folding, the blade carried on past the arc's end), taken from where the stroke left it over FOLLOW_IN of the
## recovery, then the whole body settles to "ready" over FOLLOW_SETTLE.
const FOLLOW_IN := 0.3
## W2: a cut's shoulders turn this much more than the brain's twist (its arm's yaw x 0.3): the hips and the chest
## turn with the stroke.
const CUT_TWIST_GAIN := 1.6
const FOLLOW_SETTLE := [0.4, 1.0]

## The run's numbers over every PersonRig of the process (PEOPLE_STATS).
static var totals := {"skinned_frames": 0, "promotions": 0, "crowd_frames": 0, "crowd_instances": 0,
	"crowd_instances_max": 0, "far_instances": 0, "corpses": 0, "skinned_max": 0, "rigs": 0, "posed_frames": 0,
	"half_rate_skips": 0}
static var variants_drawn := {}
static var _forced := false
## {"role|variant": {"grip_r", "axis_r", "grip_l", "axis_l"}} read once from the people's manifest.
static var _grips := {}
static var _cli := 2               # 2 unread, 1 --skin, -1 --no-skin, 0 neither
static var _cap := -1              # -1 unread, else the cap (MAX_SKINNED or --people-cap / set_cap)
static var _rigs: Array = []
static var _alloc_frame := -1
static var _loners: WeakRef = null
static var _far_override := -2     # -2 unread, 0 no, 1 --people-far
static var _lengths := {}
## The camera's frustum planes (outward normals) when the levels were last decided ([] without a camera).
static var _view: Array[Plane] = []

## Exports the scene sets (people_models.gd): the default body when the record has none.
@export var person_role := "person_role.soldier"
@export var gear: PackedStringArray = PackedStringArray(["sword"])
@export var variant := ""

## PersonLook.spec() of this actor ({} until the first frame with the layers on).
var look: Dictionary = {}
var level := Level.NONE
## The frame a CrowdRenderer drew this person in (so two renderers never draw one person).
## The entity id and the model's transform in Visual's space (no lean), held for the renderers.
var entity_id := ""
var crowd_role := ""
var crowd_person_role := ""
var _base_xf := Transform3D.IDENTITY
var _custom := Color()
var _tint_mult := Color.WHITE
var drawn_frame := -1
## The crowd's per-pose gear of this person ([mesh, transform, set key] each; CrowdRenderer fills it once).
var crowd_cache := {}
var drawn_by := 0
var skinned_frames := 0
## P64b: this frame's pose was skipped (out of view), and the time it carries to the next.
## PERF4: the frame time carried over the frames this person did not pose, its place in the rotation of the frames
## posed (by its instance, so the people posing at a lower rate share the frames out), and the giant's distance
## scale when the levels were last decided.
var _skip_dt := 0.0
var _stagger := 0
var _scale_seen := 1.0
var _layers := false
var _model: PersonModel = null
var _socket: Node3D = null
var _gear: Dictionary = {}          # piece -> MeshInstance3D
var _gear_material: ShaderMaterial = null
var _clip := ""
var _clip_t := 0.0
var _run_phase := 0.0
var _dead_t := -1.0
var _w_arm := 0.0
var _w_off := 0.0
var _tm: TipMatching = null
var _tm_key := ""
var _bones := {}
## The shown variant's grip landmarks (grips_of).
var _grip := {"grip_r": FIST_LOCAL, "axis_r": FIST_AXIS.normalized(), "grip_l": FIST_LOCAL,
	"axis_l": (FIST_AXIS * Vector3(-1.0, 1.0, 1.0)).normalized()}
var _priority := 0.0
var _distance := 0.0
var _cam_distance := 0.0
var _flash_shown := 0.0
var _weapon_dir := Vector3.FORWARD
var _thrown_seen := false
## W1: how hard a held body struggles now (0..1, eased in after the grab) and its clock.
var _struggle_w := 0.0
var _struggle_t := 0.0
var _struggle_last := {}   # bone -> [the clip's rotation, the rotation written]
var _still_t := 0.0
var _turn_yaw := INF
var _turn_rate := 0.0
var _turn_phase := 0.0
var _turning := false


# --------------------------------------------------------------------------- the switch (decision 6)

## The skinned people on in a headless test until reset_for_tests() (ResetHooks runs it after every test).
static func enable_for_tests() -> void:
	_forced = true


static func reset_for_tests() -> void:
	_forced = false
	_cap = -1
	_far_override = -2
	_view.clear()


## True where the people are drawn: a display, --skin or enable_for_tests(); never with --no-skin (the same switch
## as SkinnedRig.layers_enabled()).
static func layers_enabled() -> bool:
	if _cli == 2:
		var args := OS.get_cmdline_user_args()
		_cli = -1 if args.has("--no-skin") else (1 if args.has("--skin") else 0)
	if _cli < 0:
		return false
	if _forced or _cli > 0:
		return true
	return DisplayServer.get_name() != "headless"


## The most people skinned at once: MAX_SKINNED (LOW_SKINNED at the `low` preset), or --people-cap=N, or set_cap()
## (tests, benches).
static func cap() -> int:
	if _cap < 0:
		_cap = MAX_SKINNED
		var tree := Engine.get_main_loop() as SceneTree
		var settings: Node = tree.root.get_node_or_null("Settings") if tree != null else null
		if settings != null and str(settings.get("graphics_quality")) == "low":
			_cap = LOW_SKINNED
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--people-cap="):
				_cap = clampi(int(a.get_slice("=", 1)), 0, 64)
	return _cap


static func set_cap(n: int) -> void:
	_cap = clampi(n, 0, 64)


## --people-far: every person not held or striking is drawn at the far level (the sheets' fallback view).
static func far_forced() -> bool:
	if _far_override == -2:
		_far_override = 1 if OS.get_cmdline_user_args().has("--people-far") else 0
	return _far_override == 1


## The run's numbers for PEOPLE_STATS: skinned frames, promotions, the variants drawn skinned, the crowd's
## instances (frames drawn, the sum and the largest frame), corpses, the most skinned at once, the rigs made; P64:
## "others", the brutes' and the wolves' (CreatureSlots.totals and the cap).
static func run_stats() -> Dictionary:
	var out := totals.duplicate()
	out["layers"] = layers_enabled()
	out["cap"] = cap()
	var names: Array = variants_drawn.keys()
	names.sort()
	out["variants"] = names
	# P64: the brutes and the wolves (plan §2.10's "others": CreatureSlots)
	var others := CreatureSlots.totals.duplicate()
	others["cap"] = CreatureSlots.cap()
	out["others"] = others
	return out


## Every live PersonRig (registered in the tree).
static func rigs() -> Array:
	var out: Array = []
	for r: Variant in _rigs:
		if is_instance_valid(r):
			out.append(r)
	return out


## The shared renderer of the people outside a formation (made with the first one it draws; null headless).
static func loner_renderer() -> CrowdRenderer:
	return _loners.get_ref() as CrowdRenderer if _loners != null else null


# --------------------------------------------------------------------------- setup

func _enter_tree() -> void:
	if not _rigs.has(self):
		_rigs.append(self)


func _exit_tree() -> void:
	_rigs.erase(self)
	_release_model()
	level = Level.NONE


func _ready() -> void:
	super._ready()
	add_to_group(GROUP)
	totals.rigs = int(totals.rigs) + 1
	_layers = layers_enabled()
	_stagger = int(get_instance_id() % 6)


## The distance LOD: a person's levels are this rig's own (not RigPaint's proxies); render_lod_m sets where the
## far mesh takes over (see the class notes).
func set_render_lod(lod_m: float) -> void:
	render_lod_m = maxf(0.0, lod_m)


## The look (PersonLook.spec) from the actor's record, id and faction, and the scene's defaults; the crowd poses'
## and the far mesh's nodes take the role's meshes.
func _ensure_look() -> void:
	if not look.is_empty():
		return
	var rec: Variant = actor.get("record") if actor != null and "record" in actor else null
	var record: Dictionary = rec if typeof(rec) == TYPE_DICTIONARY else {}
	var id := str(actor.get("entity_id")) if actor != null and "entity_id" in actor else ""
	if id == "" and actor != null:
		id = str(actor.name)
	var faction := str(actor.get("faction")) if actor != null and "faction" in actor else ""
	look = PersonLook.spec(record.get("body"), id, faction, float(record.get("height_m", PersonModel.HEIGHT_M)),
		{"person_role": person_role, "gear": Array(gear), "variant": variant})
	entity_id = id
	_base_xf = model_transform(false)
	crowd_role = str(look.get("role", ""))
	crowd_person_role = str(look.get("person_role", ""))
	_custom = Color(float(look.get("row", 0)), 0.0, float(look.get("faction_row", 0)), 0.0)
	_fill_scene_meshes()


## body_spec() (plan §2.9): the role, the variant, the palette, the height scale and the gear.
func body_spec() -> Dictionary:
	if look.is_empty() and actor != null:
		_ensure_look()
	return look


## Visual/CrowdPoses/<pose> and Visual/LodProxy take the role's meshes (the scene holds empty nodes: the meshes
## are P59's, never copied into a scene).
func _fill_scene_meshes() -> void:
	var r := PersonModel.role_data(str(look.get("role", "")))
	if r.is_empty():
		return
	var poses := get_node_or_null(POSES_PATH)
	if poses != null:
		for c in poses.get_children():
			if c is MeshInstance3D and (r.poses as Dictionary).has(str(c.name)):
				(c as MeshInstance3D).mesh = r.poses[str(c.name)]
	var proxy := get_node_or_null(LOD_PROXY) as MultiMeshInstance3D
	if proxy != null and r.far != null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = r.far
		mm.instance_count = 1
		mm.set_instance_transform(0, model_transform(false))
		mm.set_instance_color(0, Color.WHITE)
		mm.set_instance_custom_data(0, custom_data())
		proxy.multimesh = mm
		proxy.material_override = PersonModel.crowd_material(str(look.person_role))
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The model's transform in this rig's space (Visual): turned 180 degrees (P59's people face +Z) and scaled by the
## body's height; `with_body`: under Visual/Body as it leans and staggers.
func model_transform(with_body := true) -> Transform3D:
	var h := float(look.get("height_scale", 1.0))
	var xf := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * h), Vector3.ZERO)
	return body.transform * xf if with_body and body != null else xf


## A crowd instance's custom data: the palette row, the flash shown, the faction's row.
func custom_data() -> Color:
	_custom.g = _flash_shown
	return _custom


## The crowd instance's transform (global): the actor's, Visual's, then the model's turn and height.
func crowd_transform() -> Transform3D:
	var at := MotionSmoothing.drawn_transform(actor)   # H3: the crowd's instance where the body is drawn
	if level == Level.CORPSE:
		return at * transform * Transform3D(Basis(Vector3.UP, corpse_yaw(entity_id)), Vector3.ZERO) * _base_xf
	return at * transform * _base_xf


## P64c: a corpse's turn about the vertical (radians) by a hash of its entity id (no random stream is read): seven
## ways, CORPSE_YAW_STEP_DEG apart, so a field of the dead does not lie in one line.
static func corpse_yaw(id: String) -> float:
	return deg_to_rad(float(_mix(id + "#corpse") % 7 - 3) * CORPSE_YAW_STEP_DEG)


## A well-spread non-negative integer from `s` (hash() mixed: its low bits alone fall on few remainders).
static func _mix(s: String) -> int:
	var h := hash(s) & 0xffffffff
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & 0xffffffff
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & 0xffffffff
	return (h ^ (h >> 16)) & 0x7fffffff


## P64c: where the weapon of a corpse of `role` lies, in the corpse pose's frame (the model's own space: the crowd's
## pose meshes'): its grip on the ground beside the dead hand, the weapon flat along the arm's way out from the body,
## turned by up to CORPSE_GEAR_SPREAD_DEG by the id's hash; the basis's +Y along the weapon (unscaled). Transform3D()
## when the pose has no hand.
static func corpse_gear(role: String, id: String) -> Transform3D:
	var hand := PersonModel.pose_joint(role, "corpse", "hand_r")
	var lo := PersonModel.pose_joint(role, "corpse", "lowerarm_r")
	if hand == Vector3.INF or lo == Vector3.INF:
		return Transform3D()
	var out := Vector3(hand.x - lo.x, 0.0, hand.z - lo.z)
	out = out.normalized() if out.length_squared() > 1e-6 else Vector3.RIGHT
	var spread := (float(_mix(id + "#gear") % 9) / 4.0 - 1.0) * deg_to_rad(CORPSE_GEAR_SPREAD_DEG)
	var y := (Basis(Vector3.UP, spread) * out).normalized()
	var z := Vector3.UP
	return Transform3D(Basis(y.cross(z).normalized(), y, z), Vector3(hand.x, CORPSE_GROUND_M, hand.z))


## The status tint's albedo multiplier (a crowd instance's colour).
func tint_color() -> Color:
	return _tint_mult


func set_status_tint(color: Color) -> void:
	super.set_status_tint(color)
	var m := RigPaint.tint_multiplier(_tint)
	_tint_mult = Color(m.r, m.g, m.b, 1.0)


func flash_shown() -> float:
	return _flash_shown


# --------------------------------------------------------------------------- the levels

## The levels of every person for this frame (once a frame, whichever rig processes first; see the class notes).
static func _allocate(any: Node) -> void:
	var frame := Engine.get_process_frames()
	if _alloc_frame == frame or (frame % ALLOC_FRAMES != 0 and _alloc_frame >= 0 and absi(frame - _alloc_frame) < ALLOC_FRAMES):
		return
	_alloc_frame = frame
	var tree := any.get_tree() if any != null and any.is_inside_tree() else null
	if tree == null:
		return
	var giant := tree.get_first_node_in_group("player") as Node3D
	var scale := CrowdRenderer._distance_scale(giant)
	var cam := any.get_viewport().get_camera_3d() if any.get_viewport() != null else null
	_view.clear()
	if cam != null and cam.is_inside_tree():
		_view.assign(cam.get_frustum())
	var cands: Array = []
	var shown := 0
	for r: Variant in _rigs:
		if not is_instance_valid(r):
			continue
		var rig := r as PersonRig
		if not rig._layers or not rig.is_inside_tree() or rig.actor == null:
			continue
		var a := rig.actor
		var ea := a as EnemyActor
		var held := ea.is_held() if ea != null else (a.has_method("is_held") and bool(a.call("is_held")))
		var tier := ea.lod_tier if ea != null else (int(a.get("lod_tier")) if "lod_tier" in a else 0)
		if (tier >= 2 or not a.visible) and not held:   # P62: a sheltered civilian is hidden (indoors)
			rig._set_level(Level.DORMANT)
			continue
		var pos := a.global_position
		rig._distance = pos.distance_to(giant.global_position) / scale if giant != null else 0.0
		rig._cam_distance = pos.distance_to(cam.global_position) if cam != null else rig._distance * scale
		rig._scale_seen = scale
		if rig._is_corpse():
			rig._set_level(Level.CORPSE)
			continue
		var urgent := 0 if held else (1 if rig._acting() else 2)
		var d := rig._distance * (KEEP_SHARE if rig.level == Level.SKINNED else 1.0)
		rig._priority = float(urgent) * 100000.0 + d
		cands.append(rig)
	cands.sort_custom(_before)
	var slots := cap()
	var far_all := far_forced()
	for rig: PersonRig in cands:
		var held := rig._priority < 100000.0
		var urgent := rig._priority < 200000.0
		var eligible := urgent or rig._distance <= SKIN_RADIUS_M
		if far_all and not urgent:
			eligible = false
		if held or (eligible and slots > 0):
			slots -= 1
			shown += 1
			rig._set_level(Level.SKINNED)
		elif not far_all and rig._cam_distance <= rig.far_distance(scale):
			rig._set_level(Level.CROWD)
		else:
			rig._set_level(Level.FAR)
	totals.skinned_max = maxi(int(totals.skinned_max), shown)
	if loner_renderer() == null and not cands.is_empty():
		var lr := CrowdRenderer.new()
		lr.name = "PeopleCrowd"
		lr.loners = true
		_loners = weakref(lr)
		tree.root.add_child.call_deferred(lr)


static func _before(x: PersonRig, y: PersonRig) -> bool:
	return x._priority < y._priority


## Every person's state read and the levels decided now (tests: the frames' own decisions come every ALLOC_FRAMES).
static func decide_now() -> void:
	var any: PersonRig = null
	for r: Variant in _rigs:
		if is_instance_valid(r) and (r as PersonRig).actor != null and (r as PersonRig).actor.has_method("get_rig_state"):
			(r as PersonRig)._last_state = (r as PersonRig).actor.get_rig_state()
			any = r
	_alloc_frame = -1
	if any != null:
		_allocate(any)


## Where the far mesh takes over (metres from the camera): the record's render_lod_m (FAR_DEFAULT_M without one)
## x the square root of the giant's distance scale.
func far_distance(scale: float) -> float:
	return (render_lod_m if render_lod_m > 0.0 else FAR_DEFAULT_M) * sqrt(maxf(scale, 1.0))


func _set_level(l: int) -> void:
	if l == level:
		return
	if l == Level.SKINNED:
		totals.promotions = int(totals.promotions) + 1
	elif level == Level.SKINNED:
		_release_model()
	if l == Level.CORPSE:
		totals.corpses = int(totals.corpses) + 1
	level = l


## Striking (an action), staggered, or falling (dead and not yet a corpse): it must show its own body.
func _acting() -> bool:
	var s := rig_state()
	return s.get("action") != null or bool(s.get("staggered", false)) or bool(s.get("dead", false))


func _is_corpse() -> bool:
	return _dead_t >= 0.0 and _dead_t >= _death_length() + CORPSE_AFTER_S


func _death_length() -> float:
	return clip_length("death")


## A clip's length (seconds; 1 without the clips), read once a process.
static func clip_length(clip: String) -> float:
	if not _lengths.has(clip):
		var lib := PersonModel.clip_library()
		_lengths[clip] = lib.get_animation(clip).length if lib != null and lib.has_animation(clip) else 1.0
	return _lengths[clip]


func level_name() -> String:
	return LEVEL_NAMES[level]


## True while this person holds a skinned slot.
func skinned() -> bool:
	return level == Level.SKINNED and _model != null


# --------------------------------------------------------------------------- the frame

func _process(frame_delta: float) -> void:
	# PERF4: a skinned person that is not acting or held poses every pose_every() frames (the skipped frames' time
	# carried over: its clips keep their clock); its brain's pose is read on the frames it poses
	var delta := frame_delta
	if _layers and level == Level.SKINNED and _model != null and actor != null:
		var every := pose_every()
		if every > 1 and not _acting() and not _held():
			_skip_dt += frame_delta
			if (Engine.get_process_frames() + _stagger) % every != 0:
				totals.half_rate_skips = int(totals.half_rate_skips) + 1
				_allocate(self)
				return
			delta = _skip_dt
		_skip_dt = 0.0
	else:
		_skip_dt = 0.0
	if _layers and actor != null and (level == Level.CROWD or level == Level.FAR or level == Level.CORPSE) \
			and actor.has_method("get_rig_state"):
		# an instance: nothing poses its pivots; the brain's state is read for the levels (as often as they are
		# decided) and the corpse's clock
		if Engine.get_process_frames() % ALLOC_FRAMES == 0:
			_last_state = actor.get_rig_state()
		_update_flash(delta)
	else:
		super._process(delta)
	if not _layers or actor == null:
		return
	_ensure_look()
	var s := rig_state()
	if bool(s.get("dead", false)):
		_dead_t = maxf(_dead_t, 0.0) + delta
	elif _dead_t >= 0.0:
		_dead_t = -1.0   # a respawn
	_allocate(self)
	if level == Level.SKINNED:
		_skinned_frame(delta)
	else:
		_release_model()


## PERF4: how often (every n frames) this skinned person poses its body now: every frame within POSE_FULL_M of the
## camera (x the square root of the giant's distance scale: a bigger giant's camera stands further back), every
## second frame to POSE_HALF_M, every third to POSE_THIRD_M, every fourth beyond; wholly out of the camera's view (P64b)
## at least every second frame.
## Decided with the levels (every ALLOC_FRAMES frames).
func pose_every() -> int:
	var k := sqrt(maxf(_scale_seen, 1.0))
	var every := 1
	if _cam_distance > POSE_THIRD_M * k:
		every = 4
	elif _cam_distance > POSE_HALF_M * k:
		every = 3
	elif _cam_distance > POSE_FULL_M * k:
		every = 2
	if every < 2 and _out_of_view():
		every = 2
	return every


## True when this person (a sphere of OUT_OF_VIEW_RADIUS x its height scale round its middle) is wholly outside the
## view the levels were last decided with.
func _out_of_view() -> bool:
	if _view.is_empty() or actor == null:
		return false
	var hs := float(look.get("height_scale", 1.0))
	var centre := actor.global_position + Vector3.UP * 0.9 * hs
	var radius := OUT_OF_VIEW_RADIUS * hs
	for pl: Plane in _view:
		if pl.distance_to(centre) > radius:
			return true
	return false


func _held() -> bool:
	var ea := actor as EnemyActor
	return ea.is_held() if ea != null else (actor.has_method("is_held") and bool(actor.call("is_held")))


## The brain's body lean, without its fall: the death clip falls the skinned body (the crowd's corpse lies).
func _update_body(s: Dictionary, delta: float) -> void:
	if bool(s.get("dead", false)) and _layers:
		body.rotation = body.rotation.lerp(recoil_rotation(), 1.0 - exp(-12.0 * delta))   # Play 1: a blow's recoil
		body.position = body.position.lerp(recoil_offset(), 1.0 - exp(-12.0 * delta))
		_decay_recoil(delta)
		_fall = move_toward(_fall, 1.0, delta * 1.6)
		return
	super._update_body(s, delta)


func _ensure_model() -> bool:
	if _model != null:
		return true
	if body == null:
		return false
	_model = PersonModel.acquire(str(look.get("role", "")), str(look.get("variant", "")))
	if _model == null:
		return false
	_model.name = MODEL_NAME
	body.add_child(_model)
	_model.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * float(look.get("height_scale", 1.0))), Vector3.ZERO)
	_model.mesh_instance().cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	PersonLook.apply(_model.material, look)
	variants_drawn[str(look.get("variant", ""))] = true
	_index_bones()
	_build_gear()
	_clip = ""
	_w_arm = 0.0
	_w_off = 0.0
	_tint_dirty = true
	return true


func _release_model() -> void:
	if _model != null:
		PersonModel.release(_model)
		_model = null
	if _socket != null:
		_socket.queue_free()
		_socket = null
	for n: Variant in _gear.values():
		if is_instance_valid(n):
			(n as Node).queue_free()
	_gear.clear()


## P64c: how far the dead person's weapon has gone from the fist to the ground (0 alive ... 1 lying): over the fall
## clip from CORPSE_GEAR_FROM of it.
func corpse_gear_weight() -> float:
	if _dead_t < 0.0:
		return 0.0
	return smoothstep(CORPSE_GEAR_FROM, 1.0, _dead_t / maxf(_death_length(), 0.1))


## P64c: the falling body turns to its corpse's yaw (corpse_yaw) over the fall clip; alive the model is unturned.
func _turn_corpse() -> void:
	var h := float(look.get("height_scale", 1.0))
	var yaw := corpse_yaw(entity_id) * smoothstep(0.1, 0.9, _dead_t / maxf(_death_length(), 0.1)) if _dead_t >= 0.0 else 0.0
	var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.UP, PI).scaled(Vector3.ONE * h), Vector3.ZERO)
	if not xf.is_equal_approx(_model.transform):
		_model.transform = xf


## P64c: the knockdown's share of the fall clip at `u` of the stagger: down over its first KNOCKDOWN_FALL (eased
## in: a body thrown to the ground), lying to KNOCKDOWN_UP, then the fall played back up (the get-up).
static func knockdown_time(u: float) -> float:
	if u < KNOCKDOWN_FALL:
		var x := u / KNOCKDOWN_FALL
		return KNOCKDOWN_DOWN * x * x * (3.0 - 2.0 * x)
	if u < KNOCKDOWN_UP:
		return KNOCKDOWN_DOWN
	return KNOCKDOWN_DOWN * (1.0 - smoothstep(KNOCKDOWN_UP, 1.0, u))


## A variant's grip landmarks ({"grip_r", "axis_r", "grip_l", "axis_l"}, the hand bones' frames, metres at 1.8 m):
## the manifest's, else FIST_LOCAL and FIST_AXIS.
static func grips_of(role: String, p_variant: String) -> Dictionary:
	if _grips.is_empty():
		var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(PersonModel.MANIFEST))
		var roles: Dictionary = (doc as Dictionary).get("roles", {}) if doc is Dictionary else {}
		for r: String in roles:
			var vs: Dictionary = (roles[r] as Dictionary).get("variants", {})
			for v: String in vs:
				var e: Dictionary = vs[v]
				var g := {}
				for side: String in ["r", "l"]:
					g["grip_" + side] = _vec(e.get("grip_local_" + side), FIST_LOCAL * Vector3(1.0 if side == "r" else -1.0, 1.0, 1.0))
					g["axis_" + side] = _vec(e.get("grip_axis_" + side), FIST_AXIS * Vector3(1.0 if side == "r" else -1.0, 1.0, 1.0)).normalized()
				_grips["%s|%s" % [r, v]] = g
		if _grips.is_empty():
			_grips["-"] = {}
	var out: Dictionary = _grips.get("%s|%s" % [role, p_variant], {})
	if out.is_empty():
		return {"grip_r": FIST_LOCAL, "axis_r": FIST_AXIS.normalized(), "grip_l": FIST_LOCAL,
			"axis_l": (FIST_AXIS * Vector3(-1.0, 1.0, 1.0)).normalized()}
	return out


static func _vec(v: Variant, fallback: Vector3) -> Vector3:
	if typeof(v) == TYPE_ARRAY and (v as Array).size() == 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return fallback


func _index_bones() -> void:
	var sk := _model.skeleton()
	_bones.clear()
	for i in sk.get_bone_count():
		_bones[sk.get_bone_name(i)] = i
	_grip = grips_of(_model.role, _model.variant)
	var key := "%s|%s|%s" % [look.get("role", ""), look.get("variant", ""), look.get("height_scale", 1.0)]
	if key != _tm_key:
		_tm_key = key
		_tm = TipMatching.from_landmarks(_landmarks(sk))


## The person's joints in Body space at rest (TipMatching's landmarks: +X the right, -Z the front).
func _landmarks(sk: Skeleton3D) -> Dictionary:
	var m := model_transform(false)
	var lm := {}
	for side: String in ["r", "l"]:
		var up := m * sk.get_bone_global_rest(sk.find_bone("upperarm_" + side)).origin
		var lo := m * sk.get_bone_global_rest(sk.find_bone("lowerarm_" + side)).origin
		var ha_t := sk.get_bone_global_rest(sk.find_bone("hand_" + side))
		lm["shoulder_" + side] = up
		lm["elbow_" + side] = lo
		lm["wrist_" + side] = m * ha_t.origin
		lm["palm_" + side] = m * (ha_t * (_grip["grip_" + side] as Vector3))
		lm["hip_" + side] = m * sk.get_bone_global_rest(sk.find_bone("thigh_" + side)).origin
		lm["knee_" + side] = m * sk.get_bone_global_rest(sk.find_bone("calf_" + side)).origin
		lm["ankle_" + side] = m * sk.get_bone_global_rest(sk.find_bone("foot_" + side)).origin
	lm["pelvis"] = m * sk.get_bone_global_rest(sk.find_bone("pelvis")).origin
	lm["eye_mid"] = m * sk.get_bone_global_rest(sk.find_bone("head")).origin
	return lm


## One skinned frame: the clip from the brain's state, the arms, the gear.
func _skinned_frame(delta: float) -> void:
	if not _ensure_model():
		return
	skinned_frames += 1
	totals.skinned_frames = int(totals.skinned_frames) + 1
	var s := rig_state()
	_play(s, delta)
	_turn_corpse()
	var sk := _model.skeleton()
	if sk != null and not _bones.is_empty():
		_ease_carry(delta)
		_pose_arms(sk, s, delta)
		# (gear stowed against the body for a bite goes where the struggle has put the body, so after it)
		var stowing := actor.has_meta(STOW_META)
		if not stowing:
			_place_gear(sk, s)
		_struggle(sk, s, delta)
		if stowing:
			_stow_arm(sk)
			_place_gear(sk, s)
	totals.posed_frames = int(totals.posed_frames) + 1
	posed.emit()


## The clip and its time from the brain's state (see the class notes), cross-faded on a change.
func _play(s: Dictionary, delta: float) -> void:
	var ap := _model.player()
	if ap == null:
		return
	var speed := float(s.get("speed", 0.0))
	var h := maxf(float(look.get("height_scale", 1.0)), 0.1)
	var clip := "idle"
	var t := -1.0
	var held := actor.has_method("is_held") and bool(actor.call("is_held"))
	# P64c: a thrown body that lands alive is knocked down and gets up again within its stagger (knockdown_time)
	if held and _thrown():
		_thrown_seen = true
	elif not held and _thrown_seen:
		_thrown_seen = false
		var c: Variant = actor.get("controller") if "controller" in actor else null
		var left := float(int((c as Object).get("stagger_ticks_left"))) / float(ActionDef.TICK_RATE) if c != null else 0.0
		_kd_t = 0.0 if bool(s.get("staggered", false)) and not bool(s.get("dead", false)) and left >= KNOCKDOWN_MIN_S else -1.0
		_kd_len = left
	if _kd_t >= 0.0 and (held or bool(s.get("dead", false)) or not bool(s.get("staggered", false)) or _kd_t >= _kd_len):
		_kd_t = -1.0
	if bool(s.get("dead", false)) and not held:
		clip = "death"
		t = minf(maxf(_dead_t, 0.0), _death_length())
	elif _kd_t >= 0.0:
		_kd_t += delta
		clip = "death"
		t = knockdown_time(_kd_t / maxf(_kd_len, 0.01)) * _death_length()
	elif held:
		clip = "tumble" if _thrown() else "held"
	elif is_walking():
		_still_t = 0.0
		var fleeing := _fleeing()
		if speed / h >= RUN_FROM_MPS or fleeing:
			clip = "flee" if fleeing else "run"
			_run_phase += delta * speed / (float(PersonModel.index().get("run_cycle_m", RUN_CYCLE_M)) * h) * TAU
			t = fposmod(_run_phase + PI * 0.5, TAU) / TAU
		else:
			clip = "walk"
			t = fposmod(walk_phase() * walk_ratio() + PI * 0.5, TAU) / TAU
		t *= clip_length(clip)
	elif _bracing(s):
		clip = "brace"
		t = 0.0
	elif _cowering(delta):
		clip = "cower"
	if _step_turn(delta) and clip == "idle":
		clip = "walk"
		t = fposmod(_turn_phase, 1.0) * clip_length("walk")
	if clip != _clip:
		var first := _clip == ""
		var fade := COWER_FADE_S if clip == "cower" or _clip == "cower" else FADE_S
		_clip = clip
		ap.play(StringName(String(PersonModel.LIBRARY) + "/" + clip), 0.0 if first else fade)
		_clip_t = 0.0
	if t < 0.0:
		_clip_t += delta * (HELD_RATE if held else 1.0)
		t = _clip_t
	var length := clip_length(clip)
	var loops := clip in PersonModel.LOOPS
	var before := fposmod(t - delta, length) if loops else maxf(t - delta, 0.0)
	ap.seek(before, false)
	ap.advance(delta if loops or t >= delta else t)


## Turning on the spot (P65b): the actor's yaw rate, smoothed; true while it is fast enough to step round (see
## TURN_STEP_FROM), the step's phase advanced by the turn.
func _step_turn(delta: float) -> bool:
	var yaw := actor.global_rotation.y
	if _turn_yaw == INF or delta <= 0.0:
		_turn_yaw = yaw
		return false
	var d := wrapf(yaw - _turn_yaw, -PI, PI)
	_turn_yaw = yaw
	_turn_rate = lerpf(_turn_rate, absf(d) / delta, 1.0 - exp(-10.0 * delta))
	_turning = _turn_rate > (TURN_STEP_TO if _turning else TURN_STEP_FROM)
	if _turning:
		_turn_phase += absf(d) / TURN_STEP_RAD
	return _turning


## Fleeing: an enemy's brain in FLEE or ROUTED, a civilian's in FLEE (P62).
func _fleeing() -> bool:
	var brain: Variant = actor.get("brain") if "brain" in actor else null
	if brain is CivilianBrain:
		return (brain as CivilianBrain).state == CivilianBrain.State.FLEE
	return brain != null and int((brain as Object).get("state")) in [EnemyBrain.AIState.FLEE, EnemyBrain.AIState.ROUTED]


## A civilian cowers (P62; plan §2.8's `cower`): fleeing with nowhere to run (or waiting for its path) for longer
## than COWER_AFTER_S, it crouches with its arms over its head where it stands.
func _cowering(delta: float) -> bool:
	var brain: Variant = actor.get("brain") if "brain" in actor else null
	if not (brain is CivilianBrain) or (brain as CivilianBrain).state != CivilianBrain.State.FLEE:
		_still_t = 0.0
		return false
	_still_t += delta
	return _still_t >= COWER_AFTER_S


## The walk clip's turns per turn of the brain's walk phase: 2 stride_length_m / the clip's cycle (the manifest's
## walk_cycle_m).
func walk_ratio() -> float:
	var cycle := float(PersonModel.index().get("walk_cycle_m", WALK_CYCLE_M))
	return 2.0 * stride_length_m / maxf(cycle, 0.1)


## The brain braces (a block, a guard, a formation's brace) standing still.
func _bracing(s: Dictionary) -> bool:
	if int(s.get("state", 0)) == CombatController.State.BLOCKING or bool(s.get("guarding", false)):
		return true
	var a: ActionDef = s.get("action")
	return a != null and a.hit_shape == "band_pulse"


## A held body that left the hand: the projectile system carries it (it tumbles until it lands).
func _thrown() -> bool:
	var giant := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var grab: Variant = giant.get("grab") if giant != null and "grab" in giant else null
	if grab == null or not (grab as Object).has_method("held_entity"):
		return false
	var e: Variant = (grab as Object).call("held_entity")
	var mine: Variant = actor.get("entity") if "entity" in actor else null
	return e == null or not is_instance_valid(e) or e != mine


# --------------------------------------------------------------------------- the arms

## The arms: the clips' unless the brain acts; then each arm on the brain's pose by a two-bone solve (the weapon
## arm in a weapon arc by tip matching), weighted in and out at ARM_RATE; the torso's twist on the spine.
func _pose_arms(sk: Skeleton3D, s: Dictionary, delta: float) -> void:
	var action: ActionDef = s.get("action")
	var override := typeof(s.get("pose_override")) == TYPE_DICTIONARY
	var state := int(s.get("state", 0))
	var dead := bool(s.get("dead", false))
	var held := actor.has_method("is_held") and bool(actor.call("is_held"))
	var acting := not dead and not held and (action != null or override or state == CombatController.State.BLOCKING
		or bool(s.get("guarding", false)))
	var arc := acting and action != null and action.hit_shape == "weapon_arc" and not override
	var exact := arc and int(s.get("phase", 0)) == ActionDef.Phase.ACTIVE
	_w_arm = 1.0 if exact else move_toward(_w_arm, 1.0 if acting else 0.0, delta * ARM_RATE)
	_w_off = move_toward(_w_off, 1.0 if acting else 0.0, delta * ARM_RATE)
	var m := _model.transform
	var mi := m.affine_inverse()
	var to_body := (transform * body.transform).affine_inverse()
	# P64c: an action with keys (STRIKE_KEYS) takes its keyed pose (a weapon arc's: its windup only)
	var keyed: Dictionary = strike_key(action, int(s.get("phase", 0)), float(s.get("phase_fraction", 0.0))) \
		if acting and not override else {}
	if keyed.has("r") and arc and int(s.get("phase", 0)) != ActionDef.Phase.WINDUP:
		if (STRIKE_KEYS[action.id] as Dictionary).has("end"):
			# W2: the cut's body (the tested swing keeps the weapon arm through the stroke)
			keyed = cut_key(action, int(s.get("phase", 0)), float(s.get("phase_fraction", 0.0)))
		else:
			keyed = {"haft": keyed.haft, "two": keyed.get("two", 1.0)} if keyed.has("haft") else {}   # (the tested swing: tip matching, the off hand on the haft)
	var twist := (deg_to_rad(float(keyed.twist)) if keyed.has("twist") else torso_twist() * float(keyed.get("twist_gain", 1.0))) * _w_arm
	if absf(twist) > 1e-5:
		var q := Basis(Vector3.UP, twist / 3.0)
		for b: String in ["spine_01", "spine_02", "spine_03"]:
			var i: int = _bones[b]
			var gp := sk.get_bone_global_pose(i)
			gp.basis = q * gp.basis
			_set_global_rotation(sk, i, gp.basis)
	if absf(float(keyed.get("lean", 0.0))) > 1e-3:
		bend_spine(sk, _bones, mi, deg_to_rad(float(keyed.lean)) * _w_arm)
	if keyed.has("kick"):
		_kick(sk, mi, keyed.kick as Vector2, _w_arm)
	_butt_w = _w_arm if keyed.has("r") and action.id == "ability.formation_brace_pike" else 0.0
	if keyed.has("r"):
		_keyed_arms(sk, m, mi, to_body, keyed)
		return
	var hand_r := sk.get_bone_global_pose(_bones.hand_r)
	var clip_dir := _carried_dir(m, hand_r)
	_weapon_dir = clip_dir
	# P64c: held in a giant's fist, the weapon hangs blade down and away from him (it passed through his thigh)
	_held_gear_w = move_toward(_held_gear_w, 1.0 if held and not dead else 0.0, delta * 6.0)
	if _held_gear_w > 0.0:
		_weapon_dir = _slerp_dir(clip_dir, _held_gear_dir(), _held_gear_w)
	if _w_arm > 0.0:
		var pose := arm_pose()
		var dir := (to_body.basis * AttackGeometry.local_direction(pose.x, clampf(pose.y, -AttackGeometry.MAX_PITCH_DEG,
			AttackGeometry.MAX_PITCH_DEG))).normalized()
		var sh := m * sk.get_bone_global_pose(_bones.upperarm_r).origin
		var target := sh + dir * GENERIC_REACH_USE * _tm.palm_reach("r")
		var hand_dir := dir
		var wdir := _held_dir(dir)
		if arc and _tm != null:
			var pivot := to_body * (actor.get("weapon_pivot") as Vector3) if "weapon_pivot" in actor else sh
			var mt := _tm.match_swing_at(sh, pivot, dir, float(actor.get("arm_length")), float(actor.get("weapon_length")), "r")
			target = mt.grip
			hand_dir = mt.hand_dir
			wdir = mt.weapon_dir
		_arm_ik(sk, "r", m, mi, target, hand_dir, _w_arm)
		_weapon_dir = _slerp_dir(clip_dir, wdir.normalized(), _w_arm) if _w_arm < 1.0 else wdir
		if exact:
			_stroke_left = {"target": target, "hand": hand_dir.normalized(), "weapon": wdir.normalized()}
		if not _weapon_dir.is_finite():
			_weapon_dir = clip_dir
	if keyed.has("haft"):
		_off_on_haft(sk, m, mi, float(keyed.haft), _w_off * float(keyed.get("two", 1.0)))
	elif keyed.has("l") and _w_off > 0.0:
		_keyed_off(sk, m, mi, to_body, keyed)
	elif _w_off > 0.0:
		var off := off_pose()
		var odir := (to_body.basis * AttackGeometry.local_direction(off.x, clampf(off.y, -80.0, 80.0))).normalized()
		var shl := m * sk.get_bone_global_pose(_bones.upperarm_l).origin
		_arm_ik(sk, "l", m, mi, shl + odir * GENERIC_REACH_USE * _tm.palm_reach("l"), odir, _w_off)


## P64c: the weapon's way while held (Body space): down and away from the giant who holds it (HELD_GEAR_DOWN of
## the drop).
func _held_gear_dir() -> Vector3:
	var giant := get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	var away := Vector3.ZERO
	if giant != null:
		away = actor.global_position - giant.global_position
		away.y = 0.0
	away = away.normalized() if away.length_squared() > 1e-6 else Vector3.ZERO
	var w := (away * sqrt(1.0 - HELD_GEAR_DOWN * HELD_GEAR_DOWN) + Vector3.DOWN * HELD_GEAR_DOWN).normalized()
	return (body.global_transform.basis.orthonormalized().inverse() * w).normalized()


## P64c: the keyed pose of `action` at `phase` / `f` (STRIKE_KEYS mixed on the action's clock; {} without keys). A
## weapon arc's key carries "two", the off hand's weight on the haft (letting go over the recovery).
static func strike_key(action: ActionDef, phase: int, f: float) -> Dictionary:
	if action == null or not STRIKE_KEYS.has(action.id):
		return {}
	var spec: Dictionary = STRIKE_KEYS[action.id]
	var t := clampf(f, 0.0, 1.0)
	var e := 1.0 - (1.0 - t) * (1.0 - t)
	var out: Dictionary
	if bool(spec.get("hold", false)):
		out = _mix_key(spec.ready, spec.top, smoothstep(0.0, 1.0, e)) if phase == ActionDef.Phase.WINDUP else (spec.top as Dictionary).duplicate()
	else:
		match phase:
			ActionDef.Phase.WINDUP:
				if spec.has("release"):
					# W1: drawn back over the windup's first share, released onto the tested swing's start over the rest
					var u := clampf(t / (1.0 - RELEASE_SHARE), 0.0, 1.0)
					out = _mix_key(spec.ready, spec.top, 1.0 - (1.0 - u) * (1.0 - u)) if t < 1.0 - RELEASE_SHARE \
						else _mix_key(spec.top, spec.release, pow((t - (1.0 - RELEASE_SHARE)) / RELEASE_SHARE, 2.0))
				else:
					out = _mix_key(spec.ready, spec.top, e)
			ActionDef.Phase.ACTIVE:
				out = _mix_key(spec.top, spec.hit, smoothstep(0.0, 0.5, t))
			ActionDef.Phase.RECOVERY:
				out = _mix_key(spec.hit, spec.ready, smoothstep(0.0, 1.0, t))
			_:
				out = (spec.ready as Dictionary).duplicate()
	if bool(spec.get("arc", false)):
		out["two"] = 1.0 - smoothstep(0.15, 0.7, t) if phase == ActionDef.Phase.RECOVERY else 1.0
	return out


## W2: a cut's key after its windup (a weapon arc whose STRIKE_KEYS has "end"): through the stroke the free hand and the
## lean from "release" to "end" (no "r": the tested swing places the weapon arm; no "twist": the brain's turns the
## shoulders with the arc); over the recovery the follow-through to "end" ("from": the stroke's last pose's share,
## gone over FOLLOW_IN), then everything back to "ready" over FOLLOW_SETTLE.
static func cut_key(action: ActionDef, phase: int, f: float) -> Dictionary:
	var spec: Dictionary = STRIKE_KEYS[action.id]
	var t := clampf(f, 0.0, 1.0)
	if phase == ActionDef.Phase.ACTIVE:
		var a := _mix_key(spec.release, spec.end, smoothstep(0.0, 1.0, t))
		return {"l": a.l, "lean": a.lean, "twist_gain": CUT_TWIST_GAIN}
	var out := _mix_key(spec.end, spec.ready, smoothstep(float(FOLLOW_SETTLE[0]), float(FOLLOW_SETTLE[1]), t))
	out.erase("twist")
	out["from"] = 1.0 - smoothstep(0.0, FOLLOW_IN, t)
	out["twist_gain"] = CUT_TWIST_GAIN   # (the shoulders unwind with the brain's twist as its arm comes back)
	return out


static func _mix_key(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k: String in a:
		var va: Variant = a[k]
		var vb: Variant = b.get(k, va)
		match typeof(va):
			TYPE_FLOAT:
				out[k] = lerpf(float(va), float(vb), t)
			TYPE_VECTOR2:
				out[k] = (va as Vector2).lerp(vb as Vector2, t)
			TYPE_ARRAY:
				var arr: Array = []
				for i in (va as Array).size():
					var x: Variant = (va as Array)[i]
					var y: Variant = (vb as Array)[i]
					if typeof(x) == TYPE_VECTOR2:
						arr.append((x as Vector2).lerp(y as Vector2, t))
					elif typeof(x) == TYPE_VECTOR3:
						arr.append((x as Vector3).lerp(y as Vector3, t))
					else:
						arr.append(lerpf(float(x), float(y), t))
				out[k] = arr
			_:
				out[k] = va
	return out


## The keyed arms (P64c, STRIKE_KEYS): the weapon fist from its shoulder along the key, the weapon along the key's
## direction; the off fist on the haft or along its own key.
func _keyed_arms(sk: Skeleton3D, m: Transform3D, mi: Transform3D, to_body: Transform3D, k: Dictionary) -> void:
	var hand_r := sk.get_bone_global_pose(_bones.hand_r)
	var clip_dir := _carried_dir(m, hand_r)
	var r: Array = k.r
	var dir := (to_body.basis * AttackGeometry.local_direction((r[0] as Vector2).x, (r[0] as Vector2).y)).normalized()
	var wdir := (to_body.basis * AttackGeometry.local_direction((k.w as Vector2).x, (k.w as Vector2).y)).normalized()
	var sh := m * sk.get_bone_global_pose(_bones.upperarm_r).origin
	var target := sh + dir * float(r[1]) * _tm.palm_reach("r")
	var hand_dir := _slerp_dir(wdir, dir, 0.35)
	# W2: a cut's follow-through starts where the stroke left the arm ("from": that pose's share)
	var from := float(k.get("from", 0.0))
	if from > 0.0 and not _stroke_left.is_empty():
		target = target.lerp(_stroke_left.target as Vector3, from)
		hand_dir = _slerp_dir(hand_dir, _stroke_left.hand as Vector3, from)
		wdir = _slerp_dir(wdir, _stroke_left.weapon as Vector3, from)
	_arm_ik(sk, "r", m, mi, target, hand_dir, _w_arm)
	_weapon_dir = _slerp_dir(clip_dir, wdir, _w_arm) if _w_arm < 1.0 else wdir
	if k.has("haft"):
		_off_on_haft(sk, m, mi, float(k.haft), _w_off)
	elif k.has("l") and _w_off > 0.0:
		_keyed_off(sk, m, mi, to_body, k)


## The off fist along its key's "l" (P64c, STRIKE_KEYS): its direction and share of the reach from its shoulder, the
## hand's long axis (and the elbow's pole).
func _keyed_off(sk: Skeleton3D, m: Transform3D, mi: Transform3D, to_body: Transform3D, k: Dictionary) -> void:
	var l: Array = k.l
	var odir := (to_body.basis * AttackGeometry.local_direction((l[0] as Vector2).x, (l[0] as Vector2).y)).normalized()
	var shl := m * sk.get_bone_global_pose(_bones.upperarm_l).origin
	var pole := (to_body.basis * (l[3] as Vector3)).normalized() if l.size() > 3 else Vector3.ZERO
	_arm_ik(sk, "l", m, mi, shl + odir * float(l[1]) * _tm.palm_reach("l"), (to_body.basis * (l[2] as Vector3)).normalized(), _w_off,
		pole)


## P64c: the knockdown of a thrown body that lands alive (knockdown_time): the share of the fall clip it goes down to,
## its phases as shares of the stagger, and the shortest stagger that takes one (seconds).
const KNOCKDOWN_DOWN := 0.82
const KNOCKDOWN_FALL := 0.35
const KNOCKDOWN_UP := 0.55
const KNOCKDOWN_MIN_S := 0.35
var _kd_t := -1.0
var _kd_len := 0.0


## P64c: a held person's weapon hangs this steeply (the sine of its drop) away from the giant.
const HELD_GEAR_DOWN := 0.85
var _held_gear_w := 0.0
## W2: the weapon arm's pose at the stroke's last frame (Body space: the fist's target, the hand's and the weapon's
## directions), where a cut's follow-through starts.
var _stroke_left := {}
## P64c: the dead person's weapon falls from the fist to lie flat on the ground beside the hand over the fall's second
## half (corpse_gear()); the body turns by its corpse's yaw (corpse_yaw()) as it falls, so the corpse crowd instance it
## becomes lies the same way with the same gear: no pop at the switch.
const CORPSE_YAW_STEP_DEG := 21.0
const CORPSE_GEAR_SPREAD_DEG := 40.0
const CORPSE_GROUND_M := 0.03
const CORPSE_GEAR_FROM := 0.45


## P64c: the pike's butt is this far behind the fist as carried (GEAR_FIT: 4.2 m, 3.5 m before the hand; metres at
## 1.8 m); braced it slides back through the fist, at most BUTT_SLIDE_MAX_M, to BUTT_GROUND_M over the ground.
const BUTT_BEHIND_M := 0.7
const BUTT_SLIDE_MAX_M := 1.0
const BUTT_GROUND_M := 0.04
var _butt_w := 0.0


## P64c: the off fist never comes nearer the weapon fist on a haft than this (metres at 1.8 m: a hand's breadth).
const HAFT_MIN_M := 0.14


## P64c: the off fist on the weapon `gap` metres (at 1.8 m) above the weapon fist, the hand along the haft, by `w`.
func _off_on_haft(sk: Skeleton3D, m: Transform3D, mi: Transform3D, gap: float, w: float) -> void:
	if w <= 0.0:
		return
	var h := float(look.get("height_scale", 1.0))
	var hand := sk.get_bone_global_pose(_bones.hand_r)
	var fist := m * (hand * (_grip.grip_r as Vector3))
	var u := _weapon_dir.normalized()
	var shl := m * sk.get_bone_global_pose(_bones.upperarm_l).origin
	# beyond the arm's reach the hand slides down the haft toward the point nearest the shoulder (not closer to the
	# weapon fist than HAFT_MIN_M)
	var t := gap * h
	var reach := _tm.palm_reach("l") * 0.97
	if shl.distance_to(fist + u * t) > reach:
		var nearest := clampf((shl - fist).dot(u), HAFT_MIN_M * h, t)
		var lo := nearest
		var hi := t
		for i in 8:
			var mid := (lo + hi) * 0.5
			if shl.distance_to(fist + u * mid) > reach:
				hi = mid
			else:
				lo = mid
		t = lo
	var on := fist + u * t
	_arm_ik(sk, "l", m, mi, on, _slerp_dir(u, (on - shl).normalized(), 0.4), w)


## Bends the spine forward (+) by `ang` radians over its three bones, about the body's side axis (`mi` the model's
## inverse transform in Body space).
static func bend_spine(sk: Skeleton3D, bones: Dictionary, mi: Transform3D, ang: float) -> void:
	var axis := (mi.basis * Vector3.RIGHT).normalized()
	for b: String in ["spine_01", "spine_02", "spine_03"]:
		var i: int = bones[b]
		_set_global_rotation(sk, i, Basis(axis, -ang / 3.0) * sk.get_bone_global_pose(i).basis)


## P64c: the right leg's kick: the hip flexed forward by `k.x` degrees, the knee bent back by `k.y`, by `w`.
func _kick(sk: Skeleton3D, mi: Transform3D, k: Vector2, w: float) -> void:
	if w <= 0.0 or k == Vector2.ZERO:
		return
	var axis := (mi.basis * Vector3.RIGHT).normalized()
	var it: int = _bones.thigh_r
	var ic: int = _bones.calf_r
	_set_global_rotation(sk, it, Basis(axis, deg_to_rad(k.x) * w) * sk.get_bone_global_pose(it).basis)
	_set_global_rotation(sk, ic, Basis(axis, -deg_to_rad(k.y) * w) * sk.get_bone_global_pose(ic).basis)


## The weapon's direction (Body space) as the clips' hand carries it: an upright piece stands, leaning a little
## forward; any other lies along the fist's handle line.
func _carried_dir(m: Transform3D, hand: Transform3D) -> Vector3:
	if _main_gear() in UPRIGHT_GEAR:
		return Vector3(0.0, cos(deg_to_rad(UPRIGHT_LEAN_DEG)), -sin(deg_to_rad(UPRIGHT_LEAN_DEG)))
	return (m.basis * (hand.basis * (_grip.axis_r as Vector3))).normalized()


## The weapon's direction in the brain's pose `dir` (Body space): along the arm, tilted up from the forearm's line
## by TipMatching's grip angle; a bow stands across the aim.
func _held_dir(dir: Vector3) -> Vector3:
	if _main_gear() == "bow":
		var up := Vector3.UP - dir * dir.dot(Vector3.UP)
		return up.normalized() if up.length_squared() > 1e-6 else Vector3.UP
	var perp := Vector3.UP - dir * dir.dot(Vector3.UP)
	if perp.length_squared() < 1e-6:
		perp = Vector3.FORWARD - dir * dir.dot(Vector3.FORWARD)
	var a := deg_to_rad(TipMatching.GRIP_AXIS_DEG)
	return (dir * cos(a) + perp.normalized() * sin(a)).normalized()


## Puts the fist of `side` on `target` (Body space) with the hand's long axis along `hand_dir`, blended over the
## clip's arm by `w`: the upper arm and the forearm turned by the shortest arc onto a two-bone solve (the elbow
## toward POLES), the hand turned onto its direction.
func _arm_ik(sk: Skeleton3D, side: String, m: Transform3D, mi: Transform3D, target: Vector3, hand_dir: Vector3, w: float,
		pole := Vector3.ZERO) -> void:
	solve_arm(sk, _bones, side, m, mi, target, hand_dir, w, float(look.get("height_scale", 1.0)), _grip["grip_" + side], pole)


## _arm_ik's solve for any skinned person (P62: the cavalry's rider too): `bones` the skeleton's bone indices by
## name, `m` the model's transform in the space of `target` and `hand_dir` (`mi` its inverse), `h` the model's
## height scale, `fist_local` the fist's centre in the hand bone's frame.
static func solve_arm(sk: Skeleton3D, bones: Dictionary, side: String, m: Transform3D, mi: Transform3D, target: Vector3,
		hand_dir: Vector3, w: float, h: float, fist_local: Vector3, pole := Vector3.ZERO) -> void:
	var iu: int = bones["upperarm_" + side]
	var il: int = bones["lowerarm_" + side]
	var ih: int = bones["hand_" + side]
	var gu := sk.get_bone_global_pose(iu)
	var gl := sk.get_bone_global_pose(il)
	var gh := sk.get_bone_global_pose(ih)
	var sh := m * gu.origin
	var fist_now := m * (gh * fist_local)
	var dir_now := (m.basis * gh.basis.y).normalized()
	if not target.is_finite() or not hand_dir.is_finite() or hand_dir.length_squared() < 1e-8:
		return
	if w < 1.0:
		target = fist_now.lerp(target, w)
		hand_dir = _slerp_dir(dir_now, hand_dir.normalized(), w)
	hand_dir = hand_dir.normalized()
	var l1 := gu.origin.distance_to(gl.origin) * h
	var l2 := gl.origin.distance_to(gh.origin) * h
	var hl := (gh.basis * fist_local).length() * h
	var wrist := target - hand_dir * hl
	var solve := TipMatching.two_bone(sh, wrist, l1, l2, POLES[side] if pole == Vector3.ZERO else pole)
	var el_s: Vector3 = mi * (solve.elbow as Vector3)
	var wr_s: Vector3 = mi * (solve.end as Vector3)
	var from_u := (gl.origin - gu.origin).normalized()
	var to_u := (el_s - gu.origin).normalized()
	if from_u.angle_to(to_u) > 1e-6:
		gu.basis = _arc(from_u, to_u) * gu.basis
		_set_global_rotation(sk, iu, gu.basis)
	gl = sk.get_bone_global_pose(il)
	gh = sk.get_bone_global_pose(ih)
	var from_l := (gh.origin - gl.origin).normalized()
	var to_l := (wr_s - gl.origin).normalized()
	if from_l.angle_to(to_l) > 1e-6:
		gl.basis = _arc(from_l, to_l) * gl.basis
		_set_global_rotation(sk, il, gl.basis)
	gh = sk.get_bone_global_pose(ih)
	var want := (mi.basis * hand_dir).normalized()
	var cur := gh.basis.y.normalized()
	if cur.angle_to(want) > 1e-6:
		gh.basis = _arc(cur, want) * gh.basis
		_set_global_rotation(sk, ih, gh.basis)


## Turns bone `i` so its global basis is `basis` (skeleton space): only the bone's rotation is written (its position
## and scale stay the clip's), and nothing when the result is not a rotation.
static func _set_global_rotation(sk: Skeleton3D, i: int, basis: Basis) -> void:
	var p := sk.get_bone_parent(i)
	var parent := sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis()
	var q := (parent.inverse() * basis.orthonormalized()).get_rotation_quaternion()
	if q.is_finite() and q.is_normalized():
		sk.set_bone_pose_rotation(i, q)


## The shortest turn from `a` to `b` (unit vectors); about a perpendicular axis when they are opposite, none when
## either is not a direction.
static func _arc(a: Vector3, b: Vector3) -> Basis:
	if not a.is_finite() or not b.is_finite() or a.length_squared() < 1e-8 or b.length_squared() < 1e-8:
		return Basis()
	var axis := a.cross(b)
	var ang := a.angle_to(b)
	if axis.length_squared() < 1e-10:
		if ang < 1e-3:
			return Basis()
		axis = a.cross(Vector3.RIGHT if absf(a.x) < 0.9 else Vector3.UP)
	return Basis(axis.normalized(), ang)


## `a` turned toward `b` by `t` (unit vectors), safe when they are opposite.
static func _slerp_dir(a: Vector3, b: Vector3, t: float) -> Vector3:
	if not a.is_finite() or not b.is_finite():
		return b if b.is_finite() else a
	if a.angle_to(b) > PI - 1e-3:
		return (Basis(a.cross(Vector3.RIGHT if absf(a.x) < 0.9 else Vector3.UP).normalized(), PI * t) * a).normalized()
	return a.slerp(b, t).normalized()


# --------------------------------------------------------------------------- the gear

## The weapon (the first piece of the look's gear that is not worn: not the shield or the quiver).
func _main_gear() -> String:
	for p: Variant in look.get("gear", []):
		if not str(p) in ["shield", "quiver"]:
			return str(p)
	return ""


func _build_gear() -> void:
	if _gear_material == null:
		_gear_material = PersonModel.gear_material()
	PersonLook.apply(_gear_material, look)
	_socket = Node3D.new()
	_socket.name = SOCKET_NAME
	body.add_child(_socket)
	for p: Variant in look.get("gear", []):
		var piece := str(p)
		var mesh := PersonModel.gear_mesh(piece)
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Gear_" + piece
		mi.mesh = mesh
		mi.material_override = _gear_material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if piece == _main_gear():
			var fit: Dictionary = GEAR_FIT.get(piece, {})
			var h := float(look.get("height_scale", 1.0))
			mi.transform = Transform3D(Basis.from_scale(Vector3(h, h * float(fit.get("scale", 1.0)), h)),
				Vector3(0.0, float(fit.get("shift", 0.0)) * h, 0.0))
			_socket.add_child(mi)
		else:
			body.add_child(mi)
		_gear[piece] = mi


## The gear on the bones: the weapon's socket on the fist along the weapon's direction (its +Y), a shield on the
## left forearm facing out, a quiver on the back.
func _place_gear(sk: Skeleton3D, _s: Dictionary) -> void:
	var m := _model.transform
	var h := float(look.get("height_scale", 1.0))
	var stow := clampf(float(actor.get_meta(STOW_META, 0.0)), 0.0, 1.0) if actor.has_meta(STOW_META) else 0.0
	if _socket != null:
		var hand := sk.get_bone_global_pose(_bones.hand_r)
		var fist := m * (hand * (_grip.grip_r as Vector3))
		var y := _weapon_dir.normalized()
		var z := (m.basis * hand.basis.y).normalized()
		z = (z - y * y.dot(z))
		if z.length_squared() < 1e-6:
			z = Vector3.BACK - y * y.dot(Vector3.BACK)
		z = z.normalized()
		var held_xf := Transform3D(Basis(y.cross(z), y, z), fist)
		var dw := corpse_gear_weight()
		if dw > 0.0:
			# P64c: the weapon falls out of the dead fist and lies flat beside the hand (as the corpse instance draws it)
			var rest := corpse_gear(str(look.get("role", "")), entity_id)
			if rest != Transform3D():
				var lying := Transform3D(m.basis.orthonormalized() * rest.basis, m * rest.origin)
				var q := held_xf.basis.get_rotation_quaternion().slerp(lying.basis.get_rotation_quaternion(), dw)
				var drop := held_xf.origin.lerp(lying.origin, dw)
				drop.y = lerpf(held_xf.origin.y, lying.origin.y, dw * dw)   # (it falls, then lies)
				held_xf = Transform3D(Basis(q), drop)
		var box := _weapon_box()
		var long := _is_long(box, h)
		var let_go := _lets_go(box, h)
		if long and _carry_w > 0.0 and _keeps_carry(let_go):
			# (N1: a long weapon kept is carried out from the giant, the butt at most CARRY_GRIP_M behind the fist)
			held_xf = _stowed(held_xf, _carry_w, _carry_target(sk, m, h, box, fist, minf(0.0, box.position.y
				+ CARRY_GRIP_M * h)))
		if long:
			var off := _off_w(let_go)
			held_xf = _let_go(held_xf, fist, h, off, let_go)
			_fade(_gear.get(_main_gear()) as MeshInstance3D, off)
		elif stow > 0.0:
			held_xf = _stowed(held_xf, stow, _stow_target(sk, m, h, box))
		_socket.transform = held_xf
	# P64c: a braced pike slides back through the fist until its butt is on the ground (BUTT_* below)
	var main := _gear.get(_main_gear()) as MeshInstance3D
	if main != null and _main_gear() == "spear" and _socket != null:
		var fit: Dictionary = GEAR_FIT.spear
		var slide := 0.0
		if _butt_w > 0.0 and _weapon_dir.y > 0.2:
			var behind := (_socket.position.y - BUTT_GROUND_M * h) / _weapon_dir.normalized().y
			slide = clampf(behind - BUTT_BEHIND_M * h, 0.0, BUTT_SLIDE_MAX_M * h) * _butt_w
		var want := (float(fit.shift) * h) - slide
		if absf(main.position.y - want) > 1e-5:
			main.position.y = want
	var shield := _gear.get("shield") as MeshInstance3D
	if shield != null:
		var lo := sk.get_bone_global_pose(_bones.lowerarm_l)
		var ha := sk.get_bone_global_pose(_bones.hand_l)
		var a := m * lo.origin
		var b := m * ha.origin
		var along := (b - a).normalized()
		var centre := a.lerp(b, 0.55)
		var chest := m * sk.get_bone_global_pose(_bones.spine_03).origin
		var out := centre - chest
		out = (out - along * along.dot(out)).normalized()
		var x := (-along).cross(out).normalized()
		var worn := Transform3D(Basis(x, -along, out).scaled(Vector3.ONE * h), centre + out * 0.07 * h)
		if stow > 0.0:
			var fr := _trunk_frame(sk, m)
			var back: Vector3 = fr.back
			var up: Vector3 = fr.up
			var on_back := Transform3D(Basis(up.cross(back).normalized(), up, back).scaled(Vector3.ONE * h * STOW_SHIELD_SIZE),
				(fr.chest as Vector3) + back * STOW_SHIELD_OFF_M * h)
			worn = _stowed(worn, stow, on_back)
		shield.transform = worn
	var quiver := _gear.get("quiver") as MeshInstance3D
	if quiver != null:
		var sp := sk.get_bone_global_pose(_bones.spine_03)
		var back := m * sp.origin
		var up := (m.basis * sp.basis.y).normalized()
		var behind := (m.basis * -sp.basis.z).normalized()
		var tilt := Basis(behind, deg_to_rad(-20.0))
		var yb := (tilt * up).normalized()
		var zb := behind
		var worn := Transform3D(Basis(yb.cross(zb).normalized(), yb, zb).scaled(Vector3.ONE * h),
			back + behind * 0.16 * h + Vector3(0.08 * h, -0.05 * h, 0.0))
		if stow > 0.0:
			var fr := _trunk_frame(sk, m)
			var bk: Vector3 = fr.back
			var u: Vector3 = fr.up
			worn = _stowed(worn, stow, Transform3D(Basis(u.cross(bk).normalized(), u, bk).scaled(Vector3.ONE * h
				* STOW_QUIVER_SIZE), (fr.chest as Vector3) + bk * STOW_QUIVER_OFF_M * h))
		quiver.transform = worn
	if _carry_w > 0.0 or _drop_w > 0.0 or _let_w > 0.0 or _props_moved or not _props_found:
		_carry_props(sk, m, h)


## N1: a person being eaten (the giant's rig writes STOW_META on the held actor, 0..1 as the hand brings him up to the
## mouth, third person only) has his gear stowed against his body so it goes in with him and never lies across the
## lips: the weapon out of the fist along his right side, its butt at the hip and its length up along the trunk (as
## long as the hip to the crown at most: a pike drawn short), the shield and the quiver flat on his back, smaller.
const STOW_META := &"n1_stow"
## (metres at 1.8 m: the weapon's grip out from the hip, the shield off the chest's back)
const STOW_SIDE_M := 0.2
const STOW_SHIELD_OFF_M := 0.12
## (the shield drawn smaller stowed - a hand's span narrower than his shoulders - so its rim stays inside the mouth)
const STOW_SHIELD_SIZE := 0.55
## (stowed, the weapon's width at most: metres at 1.8 m; a quiver flat on the back, smaller)
const STOW_WIDE_M := 0.22
const STOW_QUIVER_OFF_M := 0.1
const STOW_QUIVER_SIZE := 0.75
## (the crown over the head bone, metres at 1.8 m)
const CROWN_OVER_HEAD_M := 0.13


## N1: a short weapon stowed at his side for the bite takes his right hand with it: the fist on its grip by the hip,
## the arm hanging along the body (not grasping the air beside the weapon). After the struggle layer.
func _stow_arm(sk: Skeleton3D) -> void:
	var stow := clampf(float(actor.get_meta(STOW_META, 0.0)), 0.0, 1.0)
	var box := _weapon_box()
	var h := float(look.get("height_scale", 1.0))
	if stow <= 0.0 or _socket == null or box.size.y <= 0.0 or _is_long(box, h):
		return
	var m := _model.transform
	var fr := _trunk_frame(sk, m)
	_arm_ik(sk, "r", m, m.affine_inverse(), _stow_target(sk, m, h, box).origin, -(fr.up as Vector3), stow)


## The trunk as posed now (Body space): "hip" the pelvis, "chest" spine_03, "crown", "up" hip to head, "back" behind
## the chest, "right" toward the right shoulder.
func _trunk_frame(sk: Skeleton3D, m: Transform3D) -> Dictionary:
	var hip := m * sk.get_bone_global_pose(_bones.pelvis).origin
	var sp := sk.get_bone_global_pose(_bones.spine_03)
	var chest := m * sp.origin
	var head := m * sk.get_bone_global_pose(_bones.head).origin
	var up := (head - hip).normalized()
	var right := m * sk.get_bone_global_pose(_bones.upperarm_r).origin - chest
	right = (right - up * up.dot(right)).normalized()
	var back := (m.basis * -sp.basis.z)
	back = (back - up * up.dot(back) - right * right.dot(back)).normalized()
	var h := float(look.get("height_scale", 1.0))
	return {"hip": hip, "chest": chest, "crown": head + up * CROWN_OVER_HEAD_M * h, "up": up, "back": back,
		"right": right}


## A carried thing stowed (`box`: its box in its own frame, +Y its length): along the right side, flat to it, from the
## hip (its low end there) up along the trunk, drawn no longer than the hip to the crown and no wider than STOW_WIDE_M
## (a banner's cloth, a bow's limbs). Its own frame's place in Body space.
func _stow_target(sk: Skeleton3D, m: Transform3D, h: float, box: AABB) -> Transform3D:
	var fr := _trunk_frame(sk, m)
	var up: Vector3 = fr.up
	var right: Vector3 = fr.right
	var low: Vector3 = (fr.hip as Vector3) + right * STOW_SIDE_M * h
	var room := ((fr.crown as Vector3) - low).dot(up)
	var long := clampf(room / box.size.y, 0.05, 1.0) if box.size.y > 1e-4 else 1.0
	var wide_m := maxf(box.size.x, box.size.z)
	var wide := clampf(STOW_WIDE_M * h / wide_m, 0.05, 1.0) if wide_m > 1e-4 else 1.0
	var at := low - up * (box.position.y * long)   # (its low end at the hip)
	return Transform3D(Basis(up.cross(right).normalized(), up, right) * Basis.from_scale(Vector3(wide, long, wide)), at)


## The weapon's box in its socket's space (its mesh's, moved as it sits in the socket).
func _weapon_box() -> AABB:
	var main := _gear.get(_main_gear()) as MeshInstance3D
	if main == null or main.mesh == null:
		return AABB()
	return main.transform * main.mesh.get_aabb()


## A body's own carried things that are not the look's gear (a bannerman's pole, its tip and its flag: the scene's,
## under Visual/Body) carried and let go of as one long piece, from their place at rest (their own frame: Body space
## from the pole's foot); put back when that ends. PROPS_MOVED_META on each while they are moved (the formation's
## banner sway leaves the flag alone then).
const STOW_PROPS := ["Pole", "PoleTip", "FlagPivot"]
const PROPS_MOVED_META := &"n1_props_moved"
var _props: Array = []   # [[node, its transform at rest]]
var _props_meshes: Array = []
var _props_box := AABB()   # (their box at rest in their own frame)
var _props_at := Vector3.ZERO   # (the pole's foot in Body space)
var _props_found := false
var _props_moved := false


func _carry_props(sk: Skeleton3D, m: Transform3D, h: float) -> void:
	if not _props_found:
		_props_found = true
		var inv := body.global_transform.affine_inverse()
		var box := AABB()
		var first := true
		for n: String in STOW_PROPS:
			var c := body.get_node_or_null(n) as Node3D
			if c == null:
				continue
			_props.append([c, c.transform])
			var meshes: Array = c.find_children("*", "MeshInstance3D", true, false)
			if c is MeshInstance3D:
				meshes.append(c)
			for mi: MeshInstance3D in meshes:
				if mi.mesh == null:
					continue
				_props_meshes.append(mi)
				var b := (inv * mi.global_transform) * mi.mesh.get_aabb()
				box = b if first else box.merge(b)
				first = false
		var pole := body.get_node_or_null("Pole") as Node3D
		var foot := pole.position if pole != null else box.get_center()
		_props_at = Vector3(foot.x, box.position.y, foot.z)
		_props_box = Transform3D(Basis(), -_props_at) * box
	if _props.is_empty():
		return
	var let_go := _lets_go(_props_box, h)
	var off := _off_w(let_go)
	if (_carry_w <= 0.0 or let_go) and off <= 0.0:
		if _props_moved:
			_props_moved = false
			for p: Array in _props:
				if is_instance_valid(p[0]):
					(p[0] as Node3D).transform = p[1]
					(p[0] as Node3D).remove_meta(PROPS_MOVED_META)
			for mi: MeshInstance3D in _props_meshes:
				_fade(mi, 0.0)
		return
	if not _props_moved:
		_props_moved = true
		for p: Array in _props:
			if is_instance_valid(p[0]):
				(p[0] as Node3D).set_meta(PROPS_MOVED_META, true)
	var hand := sk.get_bone_global_pose(_bones.hand_r)
	var fist := m * (hand * (_grip.grip_r as Vector3))
	var rest := Transform3D(Basis(), _props_at)
	var own := _stowed(rest, _carry_w, _carry_target(sk, m, h, _props_box, fist, _props_box.position.y
		+ CARRY_GRIP_M * h)) if _carry_w > 0.0 and _keeps_carry(let_go) else rest
	own = _let_go(own, fist, h, off, let_go)
	var xf := own * Transform3D(Basis(), -_props_at)
	for p: Array in _props:
		if is_instance_valid(p[0]):
			(p[0] as Node3D).transform = xf * (p[1] as Transform3D)
	for mi: MeshInstance3D in _props_meshes:
		_fade(mi, off)


## N1: long gear while carried. The giant's rig writes CARRY_META on the body it holds, each frame it holds it: its
## basis the giant's (global, orthonormal), its origin (the tuck's share - PoseBrainModifier.carry_big -, 1 in first
## person, 0). A long piece he keeps (longer than LONG_GEAR_M and not past LET_GO_M: a staff, a bow) is then
## carried clear of the giant - held up, it leans out from his off side and a little forward and up, the hand
## CARRY_GRIP_M from its low end, its flag hanging; in first person out and down, below the view; tucked under the
## arm it lies along the body front to back like a carried ladder, level, out past him and low, its flag out - eased in
## over 1 / CARRY_EASE s and back into the hand the same way when the hold ends (a put-down, a throw).
const CARRY_META := &"n1_carry"
## (metres at 1.8 m)
const LONG_GEAR_M := 1.2
## (the giant's own space: x his right, y up, -z his front; the carrying hand is his left)
const CARRY_HELD_DIR := Vector3(-0.75, 0.55, -0.35)
const CARRY_FP_DIR := Vector3(-0.8, -0.5, -0.3)
const CARRY_TUCK_DIR := Vector3(0.0, 0.05, -1.0)
## (metres at 1.8 m: the low end below the fist; tucked, its axis out from the trunk's middle and below it, where
## his hanging hands are)
const CARRY_GRIP_M := 0.25
const CARRY_TUCK_OUT_M := 0.3
const CARRY_TUCK_DOWN_M := 0.4
const CARRY_EASE := 4.0
## N1: at the eat (third person, STOW_META) a long piece is let go of instead of stowed: it falls away from his hand,
## turning out and down about the fist, and fades out (_fade) - drawn only. If the eat ends with him alive it comes
## back into his hand over 1 / DROP_EASE_BACK s.
## (the way it falls: down and this much out from the giant and forward, his own space)
const DROP_AWAY := Vector3(-0.6, 0.0, -0.5)
const DROP_TURN := 0.8
const DROP_FALL_M := 1.2
const DROP_EASE_BACK := 3.0
## N1: gear too long to keep hold of when a giant takes him up (longer than LET_GO_M, metres at 1.8 m: a pike, a
## bannerman's pole and flag; not a staff or a bow, which are carried clear) is let go of at the pickup the same way:
## from his hand as it is, it drops LET_GO_FALL_M and turns LET_GO_TURN of the way out and down, fading over
## 1 / LET_GO_RATE s; it comes back into his hand over 1 / DROP_EASE_BACK s once he is out of the hand and the throw
## (put down, or landed).
const LET_GO_M := 2.2
const LET_GO_TURN := 0.3
const LET_GO_FALL_M := 1.6
const LET_GO_RATE := 2.5
var _carry_w := 0.0
var _carry := Transform3D()
var _drop_w := 0.0
var _let_w := 0.0


func _ease_carry(delta: float) -> void:
	var on := actor.has_meta(CARRY_META)
	if on:
		_carry = actor.get_meta(CARRY_META) as Transform3D
	_carry_w = move_toward(_carry_w, 1.0 if on else 0.0, delta * CARRY_EASE)
	var stow := clampf(float(actor.get_meta(STOW_META, 0.0)), 0.0, 1.0) if actor.has_meta(STOW_META) else 0.0
	_drop_w = stow if stow >= _drop_w else move_toward(_drop_w, stow, delta * DROP_EASE_BACK)
	var held := actor.has_method("is_held") and bool(actor.call("is_held"))
	_let_w = move_toward(_let_w, 1.0 if held else 0.0, delta * (LET_GO_RATE if held else DROP_EASE_BACK))


## A long piece's way out of his hand now (0 in it, 1 let go and faded): the eat's, and the pickup's for one too long
## to keep.
func _off_w(let_go: bool) -> float:
	return maxf(_drop_w, _let_w) if let_go else _drop_w


func _lets_go(box: AABB, h: float) -> bool:
	return box.size.y > LET_GO_M * h


## A long piece takes the carry's pose: one he keeps, and in first person one let go of too (it falls from out and
## down below the view rather than standing up across it as it fades).
func _keeps_carry(let_go: bool) -> bool:
	return not let_go or _carry.origin.y > 0.5


func _is_long(box: AABB, h: float) -> bool:
	return box.size.y > LONG_GEAR_M * h


## A direction in the giant's space (CARRY_META's basis) in Body space.
func _from_giant(v: Vector3) -> Vector3:
	return (body.global_transform.basis.orthonormalized().inverse() * (_carry.basis * v)).normalized()


## A long piece carried (`box`: its box in its own frame, +Y its length; `held_y`: the point of its axis in the fist):
## its own frame's place in Body space.
func _carry_target(sk: Skeleton3D, m: Transform3D, h: float, box: AABB, fist: Vector3, held_y: float) -> Transform3D:
	var down := body.global_transform.basis.orthonormalized().inverse() * Vector3.DOWN
	var out := _from_giant(Vector3.LEFT)
	var d := _from_giant(CARRY_FP_DIR if _carry.origin.y > 0.5 else CARRY_HELD_DIR)
	var held := Transform3D(_axis_basis(d, down), fist - d * held_y)
	var big := _carry.origin.x
	if big <= 0.0:
		return held
	var fr := _trunk_frame(sk, m)
	var t := _from_giant(CARRY_TUCK_DIR)
	var mid := ((fr.hip as Vector3) + (fr.chest as Vector3)) * 0.5 + (out * CARRY_TUCK_OUT_M + down
		* CARRY_TUCK_DOWN_M) * h
	var tuck := Transform3D(_axis_basis(t, out), mid - t * (box.position.y + box.size.y * 0.5))
	return _stowed(held, big, tuck)


## A basis whose +Y is `y` and +X `x` as near as it can be.
static func _axis_basis(y: Vector3, x: Vector3) -> Basis:
	var xx := x - y * y.dot(x)
	if xx.length_squared() < 1e-6:
		xx = Vector3.RIGHT - y * y.x
	xx = xx.normalized()
	return Basis(xx, y, xx.cross(y))


## A long piece let go of (`d`, _off_w): turned out and down about the fist, fallen (`pickup`: by the pickup's
## measures, the eat's otherwise).
func _let_go(xf: Transform3D, fist: Vector3, h: float, d: float, pickup: bool) -> Transform3D:
	if d <= 0.0:
		return xf
	var turn := LET_GO_TURN if pickup and _let_w >= _drop_w else DROP_TURN
	var fall := LET_GO_FALL_M if pickup and _let_w >= _drop_w else DROP_FALL_M
	var down := body.global_transform.basis.orthonormalized().inverse() * Vector3.DOWN
	var away := (down + _from_giant(DROP_AWAY)).normalized() if _carry_w > 0.0 else down
	var y := xf.basis.y.normalized()
	var axis := y.cross(away)
	var turned := xf
	if axis.length_squared() > 1e-6:
		var r := Basis(axis.normalized(), y.angle_to(away) * turn * d)
		turned = Transform3D(r, fist - r * fist) * xf
	turned.origin += down * fall * h * d * d
	return turned


## A long piece's fade as it is let go of (drawn only): its material swapped for a see-through one while it fades
## (the gear's look drawn by FADE_SHADER, a prop's own material made see-through), put back when it is in his hand
## again; out of sight once faded.
func _fade(mi: MeshInstance3D, d: float) -> void:
	if mi == null:
		return
	if d <= 0.0:
		if _faded.has(mi):
			mi.material_override = (_faded[mi] as Array)[0]
			_faded.erase(mi)
			mi.visible = true
		return
	if not _faded.has(mi):
		_faded[mi] = [mi.material_override, _fade_material(mi.material_override)]
		mi.material_override = (_faded[mi] as Array)[1]
	var fm: Material = (_faded[mi] as Array)[1]
	if fm is StandardMaterial3D:
		var c := (fm as StandardMaterial3D).albedo_color
		c.a = 1.0 - d
		(fm as StandardMaterial3D).albedo_color = c
	else:
		(fm as ShaderMaterial).set_shader_parameter(&"fade", d)
	var show := d < 0.99
	if mi.visible != show:
		mi.visible = show


## (the gear's look - person.gdshader's gear branch - see-through by `fade`)
const FADE_SHADER := """shader_type spatial;
render_mode cull_disabled, depth_draw_always;
uniform vec3 faction_color : source_color = vec3(0.48, 0.16, 0.13);
uniform float fade = 0.0;
void fragment() {
	vec3 a = mix(COLOR.rgb, faction_color, step(0.5, COLOR.a));
	float grey = 1.0 - smoothstep(0.02, 0.12, max(max(a.r, a.g), a.b) - min(min(a.r, a.g), a.b));
	float metal = grey * step(0.18, a.g) * 0.75;
	ALBEDO = a;
	METALLIC = metal;
	ROUGHNESS = mix(0.62, 0.38, metal);
	SPECULAR = 0.35;
	ALPHA = 1.0 - fade;
}
"""
static var _fade_shader: Shader = null
var _faded := {}   # {mesh: [its own material, the fading one]}


static func _fade_material(own: Material) -> Material:
	if own is StandardMaterial3D:
		var m := (own as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		return m
	if _fade_shader == null:
		_fade_shader = Shader.new()
		_fade_shader.code = FADE_SHADER
	var f := ShaderMaterial.new()
	f.shader = _fade_shader
	if own is ShaderMaterial and (own as ShaderMaterial).get_shader_parameter(&"faction_color") != null:
		f.set_shader_parameter(&"faction_color", (own as ShaderMaterial).get_shader_parameter(&"faction_color"))
	return f


## `from` turned and moved toward `to` by `w` (its scale too).
static func _stowed(from: Transform3D, w: float, to: Transform3D) -> Transform3D:
	var sa := from.basis.get_scale()
	var sb := to.basis.get_scale()
	var q := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), w)
	return Transform3D(Basis(q) * Basis.from_scale(sa.lerp(sb, w)), from.origin.lerp(to.origin, w))


## The visible weapon [grip, tip] in global space (valid inside `posed`; [] without a skinned body).
func visible_weapon_segment() -> Array:
	if _socket == null or not _socket.is_inside_tree():
		return []
	var grip := _socket.global_position
	var dir := _socket.global_transform.basis.y.normalized()
	var length := float(actor.get("weapon_length")) if actor != null and "weapon_length" in actor else 0.95
	return [grip, grip + dir * length]


func model() -> PersonModel:
	return _model


func weapon_socket() -> Node3D:
	return _socket


## The arms' weights over the clips' (tests): {"arm", "off"}.
func arm_weights() -> Dictionary:
	return {"arm": _w_arm, "off": _w_off}


func current_clip() -> String:
	return _clip


# --------------------------------------------------------------------------- paint

## The flash and the status tint on the skinned body and its gear (the `tint` and `flash` uniforms); a crowd
## instance reads flash_shown() and tint_color().
func _update_flash(delta: float) -> void:
	if _flash <= 0.0 and _flash_applied <= 0.0 and not _tint_dirty:
		return
	_tint_dirty = false
	_flash = maxf(0.0, _flash - delta * 6.0)
	_flash_applied = _flash
	_flash_shown = _flash
	var mats: Array = []
	if _model != null and _model.material != null:
		mats.append(_model.material)
	if _gear_material != null:
		mats.append(_gear_material)
	RigPaint.paint_shaders(mats, _tint, _flash, _flash_color)
	RigPaint.paint(_materials, _base_colors, _tint, _flash, _flash_color)


# --------------------------------------------------------------------------- W1: held, struggling

## The held clip's legs dangle; a person in a giant's fist does not hang still: on top of it the legs kick in turn,
## the arms flail and push at the fist and the head twists, at an uneven rhythm (two beats summed, its own phase per
## body so a crowd's held do not kick in step), eased in over a third of a second after the grab and out when thrown
## or dead. Each bone's clip rotation is turned a little more about its own axes (the clips' convention: +x bends the
## knee). Presentation only.
const STRUGGLE_RATE := 3.0
const STRUGGLE_BONES := {"thigh_l": [Vector3.RIGHT, 30.0, 0.0], "thigh_r": [Vector3.RIGHT, 30.0, PI],
	"calf_l": [Vector3.RIGHT, 34.0, 0.6], "calf_r": [Vector3.RIGHT, 34.0, PI + 0.6],
	"upperarm_l": [Vector3.RIGHT, 40.0, 1.9], "upperarm_r": [Vector3.RIGHT, 40.0, 1.9 + PI],
	"lowerarm_l": [Vector3.RIGHT, 22.0, 2.4], "lowerarm_r": [Vector3.RIGHT, 22.0, 2.4 + PI],
	"spine_02": [Vector3.FORWARD, 7.0, 0.3], "head": [Vector3.UP, 16.0, 1.1]}


func _struggle(sk: Skeleton3D, s: Dictionary, delta: float) -> void:
	var held := actor.has_method("is_held") and bool(actor.call("is_held"))
	var on := held and not _thrown() and not bool(s.get("dead", false))
	_struggle_w = move_toward(_struggle_w, 1.0 if on else 0.0, delta * STRUGGLE_RATE)
	if _struggle_w <= 0.0:
		if _struggle_t > 0.0:
			for i: int in _struggle_last:   # back to the clip's own
				var last: Array = _struggle_last[i]
				if sk.get_bone_pose_rotation(i).is_equal_approx(last[1] as Quaternion):
					sk.set_bone_pose_rotation(i, last[0] as Quaternion)
			_struggle_last.clear()
		_struggle_t = 0.0
		gulp_shown = 0.0
		hang_shown = 0.0
		return
	_struggle_t += delta
	var seed := float(get_instance_id() % 997) * 0.37
	var t := _struggle_t
	var w := smoothstep(0.0, 1.0, _struggle_w)
	# N1: being eaten (the giant's rig's GULP_META, 0..1) the legs fold at the hip and the knee and flutter; lying
	# face down in a hold (the tuck under a giant's arm) the legs and the arms hang toward the ground (hang)
	var g := clampf(float(actor.get_meta(GULP_META, 0.0)), 0.0, 1.0) if actor.has_meta(GULP_META) else 0.0
	var hang := _hang_share(sk) * (1.0 - g)
	var turn := _fold_turn(sk) if g > 0.0 else 0.0
	# (the thighs' parent, the pelvis, as posed this frame: this layer leaves it alone, so it is read once)
	var pelvis := -1
	var pelvis_b := Basis.IDENTITY
	if (g > 0.0 or hang > 0.0) and _bones.has("thigh_l"):
		pelvis = sk.get_bone_parent(int(_bones["thigh_l"]))
		pelvis_b = _posed_basis(sk, pelvis)
	gulp_shown = g * w
	hang_shown = hang * w
	for b: String in STRUGGLE_BONES:
		var i := int(_bones.get(b, -1))
		if i < 0:
			continue
		var spec: Array = STRUGGLE_BONES[b]
		var ph := float(spec[2]) + seed
		# two uneven beats: a kick about 2.3 times a second and a slower heave
		var k := 0.7 * sin(t * 14.5 + ph) + 0.3 * sin(t * 6.1 + ph * 1.7)
		if b.begins_with("calf") or b.begins_with("lowerarm"):
			k = 0.5 + 0.5 * k   # bend, never past straight
		var deg := float(spec[1]) * k
		var flex := 0.0   # (degrees about the body's own side axis: + folds the joint forward, a knee back)
		var right := b.ends_with("_r")
		var flutter := sin(t * GULP_KICK_RATE + (PI if right else 0.0) + seed)
		if b.begins_with("thigh"):
			deg *= 1.0 - GULP_STILL * g
			flex = GULP_HIP_DEG * g + GULP_HIP_KICK_DEG * flutter * g + HANG_HIP_DEG * hang
		elif b.begins_with("calf"):
			deg *= 1.0 - GULP_STILL * g
			flex = GULP_KNEE_DEG * g + GULP_KNEE_KICK_DEG * (0.5 + 0.5 * flutter) * g + HANG_KNEE_DEG * hang
		elif b.begins_with("upperarm"):
			deg *= 1.0 - GULP_STILL * g
			flex = HANG_ARM_DEG * hang
		elif b.begins_with("lowerarm"):
			deg *= 1.0 - GULP_STILL * g
		elif b == "head":
			deg *= 1.0 - g
			flex = -HANG_HEAD_DEG * hang   # (lying face down he lifts his head to look)
		var q := Quaternion(spec[0] as Vector3, deg_to_rad(deg * w))
		# the clip's rotation: what the player wrote this frame, else (a bone the clip does not key) the one under
		# the turn added last frame, so nothing accumulates
		var cur := sk.get_bone_pose_rotation(i)
		var last: Variant = _struggle_last.get(i)
		var base := cur
		if last != null and cur.is_equal_approx((last as Array)[1] as Quaternion):
			base = (last as Array)[0]
		var out := base * q
		if flex != 0.0:
			var thigh := b.begins_with("thigh")
			var axis := _turn_axis(pelvis_b, base * q, Vector3.RIGHT) if thigh else Vector3.RIGHT
			out = out * Quaternion(axis, deg_to_rad(flex * w) * (-1.0 if thigh else 1.0))
		if g > 0.0 and b.begins_with("thigh"):
			# (the folded legs turned at the hips toward the ground: a body rolled on its side for the gape would
			# otherwise fold them flat, seen edge on from the side)
			out = out * Quaternion(_turn_axis(pelvis_b, out, Vector3.UP), turn * g * w)
		sk.set_bone_pose_rotation(i, out)
		if last == null:
			_struggle_last[i] = [base, out]   # (once per bone per hold; reused after)
		else:
			(last as Array)[0] = base
			(last as Array)[1] = out


## N1: the held body's legs folded while it is eaten and its limbs hung while it lies face down (see _struggle). The
## giant's rig writes GULP_META on the held actor (0..1: how far into the bite); the hang is this body's own lie.
const GULP_META := &"n1_gulp"
## How far the hips and the knees fold at the full gulp (degrees), the flutter on top (alternating legs, about three
## kicks a second), and how much of the struggle's scissor and flail is left then (the legs kept together).
const GULP_HIP_DEG := 48.0
const GULP_KNEE_DEG := 70.0
const GULP_HIP_KICK_DEG := 10.0
const GULP_KNEE_KICK_DEG := 22.0
const GULP_KICK_RATE := 19.0
const GULP_STILL := 0.8
const GULP_TURN_DEG := 60.0
## Face down (the tuck under a giant's arm): the hips and the shoulders turn the limbs toward the ground, the knees a
## little bent.
const HANG_HIP_DEG := 38.0
const HANG_KNEE_DEG := 22.0
const HANG_ARM_DEG := 55.0
const HANG_HEAD_DEG := 30.0
## The fold and the hang drawn now (tests: 0..1 with the struggle's weight).
var gulp_shown := 0.0
var hang_shown := 0.0


## How far this body lies face down now (0..1): its up level and its front toward the ground.
func _hang_share(sk: Skeleton3D) -> float:
	var b := sk.global_transform.basis
	var up := b.y.normalized()
	var front := b.z.normalized()   # (the model faces +Z in its own space)
	return smoothstep(0.3, 0.8, 1.0 - absf(up.y)) * smoothstep(0.2, 0.7, -front.y)


## The turn (radians about the trunk's long axis, at most GULP_TURN_DEG) that brings the folded legs' plane upright:
## the knees (the body's front) toward the ground or the sky, the nearer. A body rolled on its side for a gape would
## fold them flat, seen edge on from the side; one lying on its back or front needs none.
func _fold_turn(sk: Skeleton3D) -> float:
	var b := sk.global_transform.basis
	var ax := b.y.normalized()
	var front := b.z - ax * b.z.dot(ax)
	var down := Vector3.DOWN - ax * Vector3.DOWN.dot(ax)
	if front.length_squared() < 1e-8 or down.length_squared() < 1e-8:
		return 0.0
	var a := front.normalized().signed_angle_to(down.normalized(), ax)
	if a > PI * 0.5:
		a -= PI
	elif a < -PI * 0.5:
		a += PI
	var most := deg_to_rad(GULP_TURN_DEG)
	return clampf(a, -most, most)


## Bone `i`'s turn in the skeleton's space as posed now, from the local poses up its chain (no global pose read: the
## skeleton, written this frame, would be brought up to date for it).
static func _posed_basis(sk: Skeleton3D, i: int) -> Basis:
	var q := Quaternion.IDENTITY
	while i >= 0:
		q = sk.get_bone_pose_rotation(i) * q
		i = sk.get_bone_parent(i)
	return Basis(q)


## `axis` (skeleton space) in the frame of a bone turned `q` under a parent posed `parent_b` (skeleton space): a thigh
## folds and turns about the pelvis' axes (the clip turns the thigh's own askew).
static func _turn_axis(parent_b: Basis, q: Quaternion, axis: Vector3) -> Vector3:
	var g := (parent_b * Basis(q)).orthonormalized()
	return (g.inverse() * axis).normalized()
