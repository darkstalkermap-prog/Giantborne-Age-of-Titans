class_name GiantFeat
extends Interactable
## FEATS1 (docs/systems/FEATS1.md; the audit's "short repeatable giant feats"): a short, repeatable challenge that makes
## being huge fun between quests. A carved feat stone stands near a path; E on it starts the feat with one plain line,
## the HUD (ui/hud/feat_hud.gd) shows a small timer and counter while it runs, and a result card ends it: the score,
## the best score and a small reward (XP; materials too for a new best). It can be tried again after COOLDOWN_S.
## Three kinds, each made from what the game already has:
##   * "boulders" - Boulder Toss: old stone towers stand in a fan beyond the stone. A projectile of the giant's (Boulder
##     Hurl, any hurl or thrown body) that strikes one topples it with dust and a crash; it rises again a few seconds
##     later. Score: towers toppled in TIME. While it runs, the hurl's cooldown is short (FAST_HURL_S). Needs the
##     giant to know Boulder Hurl.
##   * "camp" - Camp Stomp: an empty raider camp (tents, a rack, crates, palisades, a banner). Anything of the giant's
##     wrecks a piece: walking into it, a blow that reaches it, a stomp's or a splash's circle, a landing. Score: the
##     seconds to wreck all of it (lower is better). Rebuilt for the next try.
##   * "trees" - Tree Toppler: trees knocked over by walking through them (PlayerTrees, Events.tree_felled) within
##     AREA_M of the stone. Score: trees in TIME. Needs the stage at which he walks trees over (4).
##   * "roar" (POL2) - Roar Rout: raider patrols (three raiders each) stand at their posts in a fan beyond the stone. A
##     roar of the giant's (Thunder Roar, Worldshaking Roar: Events.ability_effect "roar") that reaches a patrol
##     scatters it - its raiders turn and run, then are gone; it forms again at its post after REFORM_S. Score: patrols
##     scattered in TIME. While it runs the roar's cooldown is short (FAST_ROAR_S) and it costs no essence (the stone
##     lends its breath), so the feat is about walking the line of posts and timing the roars. Needs Thunder Roar.
## POL2 (FEATS1's known limits):
##   * Camp Stomp grows with the giant (CAMP_TIERS by his stage): a bigger giant finds a bigger camp - more pieces,
##     spread wider, and stone watch posts that walking into does not wreck (a blow, a stomp or a landing does) - with
##     a par to beat (UNDER PAR: half again the XP). Each tier keeps its own best (best_key: the small camp's flag as
##     before, ".t2" / ".t3" for the bigger ones).
##   * Tree Toppler: the trees felled in its wood grow back when the stone is ready again (PlayerTrees.hasten), so a
##     repeat finds the wood whole.
## LATE2 (docs/systems/LATE2.md; the mid-game audit's decision B): feats north of the rim, for a giant of stage 7 to 10.
##   * A site may carry its own tuning: `spread` (its towers, posts or camp laid that many times wider than the props'
##     size), `stage` (the size it asks), `requires` (a world flag: the Ashfell's and the Kingsward's open once their
##     titan has fallen), `late` (the props are built when the giant first comes within BUILD_M and hidden beyond
##     HIDE_M - nothing of it is drawn or animated while he is far; the raider patrols are drawn as crowd instances,
##     FolkBatch) and `where` (the Feats page's place name).
##   * Camp Stomp beyond the rim has a fourth size, the warlord's hold (LATE_CAMP_TIER), for a giant of stage 8 on.
##   * "wagons" - Wagon Carry, the late feat only a huge giant can do: three merchants' wagons stand stuck below a
##     steep road or a ford; he lifts one in both arms (PlayerHaul: "Lift the wagon"), carries it to the gold ring on
##     the far side and sets it down ("Set the wagon down here"). Score: the seconds to carry all three (a par to beat).
##     Put down anywhere else, a wagon goes back to the others.
## FIX2 (docs/systems/FIX2.md; LATE1/LATE2's rough edges):
##   * Wagon Carry's gold ring lies on the ground as it is: its band (a ribbon with a low lip in and out) follows the
##     ground at each of RING_SEGMENTS steps and its posts stand upright on it, sunk a little (_conform_ring) - it used
##     to be one flat ring tilted to the slope, floating over a ramp's dips and buried in its rises.
##   * A site may carry `wood` (that many pines): a Tree Toppler where the world grows no trees plants its own wood
##     ahead of its stone once its ground is loaded (_plant_wood) - the world's pine, its trunks a body PlayerTrees walks
##     over, regrows and hastens as a chunk's. The pine dell under the rim (world.rim_pines) is one.
## A feat never starts on its own: only interact() (E at the stone) starts it, and never in a bot's or the autopilot's
## run (bot_run). Best scores are world flags (FLAG_PREFIX + site id: no save format change), kept by the next save
## (a new best asks GameSession.save_now when it may). The setting "Show feats" (SETTING, on) hides every stone,
## tower and camp, the compass and map marks and the prompt. The props have collision only while their feat runs, so
## nothing in a walk or a bot's route is changed by them. Placed by place_all() when a level is ready (SITES).

const GROUP := &"giant_feats"
const SETTING := "show_feats"
const FLAG_PREFIX := "feat.best."
## Seconds after a try before the stone offers the feat again.
const COOLDOWN_S := 20.0
## A running feat stops when the giant goes this far from its stone (m, flat), or dies, or leaves the level.
const LEAVE_M := 130.0
## The compass and the map show a stone within this of the giant (m, flat).
const NEAR_M := 160.0
## Tree Toppler counts the trees felled within this of its stone.
const AREA_M := 90.0
## Boulder Toss: the hurl's cooldown while the feat runs (Boulder Hurl's own is 6 s).
const FAST_HURL_S := 1.2
## POL2: Roar Rout - the roar's cooldown while the feat runs (Thunder Roar's own is 14 s); a scattered patrol's run
## (s) and the seconds before it forms again at its post; a roar reaches a patrol within its radius plus this (m).
const FAST_ROAR_S := 2.0
const FLEE_S := 1.6
const REFORM_S := 6.0
const PATROL_PAD_M := 1.5
## POL2: Camp Stomp by the giant's stage: from `stage` on, `extra` pieces more than the small camp's eight (`tough` of
## them stone watch posts), the camp spread `spread` times wider, the par (s) and the time (s).
const CAMP_TIERS := [
	{"stage": 1, "extra": 0, "tough": 0, "spread": 1.0, "par_s": 20.0, "time_s": 60.0, "name": "small camp"},
	{"stage": 3, "extra": 4, "tough": 2, "spread": 1.6, "par_s": 28.0, "time_s": 60.0, "name": "raiders' camp"},
	{"stage": 6, "extra": 8, "tough": 4, "spread": 2.3, "par_s": 36.0, "time_s": 75.0, "name": "great war camp"},
	# LATE2: only at the camps beyond the rim (a site's `late`), for a giant of stage 8 on
	{"stage": 8, "extra": 16, "tough": 8, "spread": 3.4, "par_s": 34.0, "time_s": 70.0, "name": "warlord's hold"},
]
## LATE2: the camp tier only the late sites reach (CAMP_TIERS' last).
const LATE_CAMP_TIER := 3
## LATE2: a late site's props are built when the giant first comes this near (m, flat) and hidden beyond HIDE_M.
const BUILD_M := 420.0
const HIDE_M := 520.0
## PERF5: a late site sleeps (FarSleep) only well beyond HIDE_M (its own build and hide rules run while it is awake).
const LATE_WAKE_M := 580.0
## LATE2: Wagon Carry - the load PlayerHaul carries, the wagons' spots by the stone (local, x the site's spread), the
## gold ring's radius (m) and the par (s) when the site names none.
const WAGON_LOAD := "feat_wagon"
const WAGON_SPOTS := [Vector3(-8.0, 0.0, -5.0), Vector3(0.0, 0.0, -8.0), Vector3(8.0, 0.0, -5.0)]
const DROP_R := 11.0
## FIX2: the ring's band - its width (m), how far over the ground it lies, its lips' depth below that, its segments
## round - and how far its posts stand sunk into the ground (on a slope one side of a post's foot is lower).
const RING_BAND_M := 0.9
const RING_LIFT_M := 0.12
const RING_LIP_M := 0.35
const RING_SEGMENTS := 48
const POST_SINK_M := 0.5
const WAGON_PAR_S := 60.0
## FIX2: a Tree Toppler's own wood (a site's `wood`): the pines' mesh (the world's own, as the chunks draw it), the
## wood's middle WOOD_AHEAD_M beyond the stone and its half-size across and along (m, x the layout's spread), the
## least gap between two trunks and between the stone and a trunk, the pines' sizes (x the mesh: 17 to 24 m, the
## taller ones shouldered over by a stage-7 giant), and their trunks' width and height per size (as the chunks').
const PINE_MESH := "res://assets/world/shared/tree_pine.res"
const WOOD_AHEAD_M := 46.0
const WOOD_HALF_M := Vector2(68.0, 34.0)
const WOOD_GAP_M := 9.5
const WOOD_CLEAR_M := 14.0
const PINE_SCALE := Vector2(0.95, 1.35)
const PINE_TRUNK_D_M := 1.0
const PINE_TRUNK_H_M := 9.0
## POL2: an under-par finish of Camp Stomp gives this much more XP.
const PAR_XP_MULT := 1.5
## Boulder Toss: a toppled tower lies DOWN_S, sinks over SINK_S and rises again over RISE_S.
const FALL_S := 0.9
const DOWN_S := 2.2
const SINK_S := 1.0
const RISE_S := 1.2
## The kinds: their title, the start line, what the score counts, which way is better, the time, the stage and the
## ability they need, the XP of a finish (more with the stage; twice for a new best) and a new best's materials.
const KINDS := {
	"boulders": {"title": "Boulder Toss", "line": "Throw boulders at the old towers!", "unit": "towers",
		"better": "high", "time_s": 45.0, "stage": 2, "ability": "ability.boulder_hurl", "xp": 40,
		"needs": "Learn Boulder Hurl first (it comes at level 3).",
		"best_items": {"item.iron_ingot": 1, "item.wood_scrap": 1}},
	"camp": {"title": "Camp Stomp", "line": "Smash the old raider camp, fast!", "unit": "seconds",
		"better": "low", "time_s": 60.0, "stage": 1, "ability": "", "xp": 40,
		"best_items": {"item.wood_scrap": 2}},
	"trees": {"title": "Tree Toppler", "line": "Walk through the trees and knock them down!", "unit": "trees",
		"better": "high", "time_s": 30.0, "stage": 4, "ability": "", "xp": 40,
		"best_items": {"item.wood_scrap": 2, "item.iron_ingot": 1}},
	"roar": {"title": "Roar Rout", "line": "Roar to scatter the raider patrols!", "unit": "patrols",
		"better": "high", "time_s": 40.0, "stage": 1, "ability": "ability.thunder_roar", "xp": 40,
		"needs": "Learn Thunder Roar first (it comes at level 4).",
		"best_items": {"item.iron_ingot": 1, "item.wood_scrap": 1}},
	"wagons": {"title": "Wagon Carry", "line": "Carry the stuck wagons across!", "unit": "seconds",
		"better": "low", "time_s": 100.0, "stage": 7, "ability": "", "xp": 60,
		"best_items": {"item.iron_ingot": 2, "item.wood_scrap": 2}},
}
## The stones: level -> [{id, kind, name, at (level space; y is found on the ground), yaw (deg: the way the towers or
## the camp lie from the stone), scale (the props' size)}]. Near the paths players walk.
const SITES := {
	"level.valley": [
		{"id": "valley.camp", "kind": "camp", "name": "The old camp by Thornwick's south gate",
			"at": Vector3(32.0, 0.0, 16.0), "yaw": 180.0, "scale": 1.0},
		{"id": "valley.towers", "kind": "boulders", "name": "The old towers in Thornwick's fields",
			"at": Vector3(2.0, 0.0, 90.0), "yaw": -45.0, "scale": 1.0},
		{"id": "valley.patrols", "kind": "roar", "name": "The raiders in the north fields",
			"at": Vector3(45.0, 0.0, 125.0), "yaw": 0.0, "scale": 1.0},
	],
	"level.world": [
		{"id": "world.kingsgate_towers", "kind": "boulders", "name": "The Kingsgate cairns",
			"at": Vector3(-205.0, 0.0, 690.0), "yaw": 90.0, "scale": 1.5},
		{"id": "world.road_camp", "kind": "camp", "name": "The old camp on the King's Road",
			"at": Vector3(-20.0, 0.0, 600.0), "yaw": 0.0, "scale": 1.0},
		{"id": "world.millford_trees", "kind": "trees", "name": "The wood by the Millford road",
			"at": Vector3(-265.0, 0.0, 605.0), "yaw": 0.0, "scale": 1.0},
		{"id": "world.watch_towers", "kind": "boulders", "name": "The towers on the Watch Lane",
			"at": Vector3(280.0, 0.0, 650.0), "yaw": 0.0, "scale": 1.6},
		{"id": "world.mere_camp", "kind": "camp", "name": "The old camp by the Mere",
			"at": Vector3(-95.0, 0.0, 178.0), "yaw": 0.0, "scale": 1.0},
		{"id": "world.kingsgate_patrols", "kind": "roar", "name": "The raiders in the Kingsgate meadows",
			"at": Vector3(-180.0, 0.0, 600.0), "yaw": 90.0, "scale": 1.4},
		{"id": "world.walled_town_patrols", "kind": "roar", "name": "The raiders outside the walled town",
			"at": Vector3(120.0, 0.0, 620.0), "yaw": 0.0, "scale": 1.4},
		# LATE2: beyond the rim - built only near (BUILD_M), tuned for a giant of stage 7 and more
		{"id": "world.breach_wagons", "kind": "wagons", "name": "The stuck wagons below the Breach's stair",
			"at": Vector3(150.0, 0.0, -845.0), "yaw": 0.0, "spread": 1.0, "late": true, "stage": 7,
			"drop": Vector3(150.0, 0.0, -940.0), "where": "the Breach"},
		# FIX2: no forest grows beyond the rim; the nearest pines grow in the sheltered dell under it west of the Breach,
		# where the stone's own wood stands (`wood`: pines planted round the few the world has there)
		{"id": "world.rim_pines", "kind": "trees", "name": "The pine dell under the rim",
			"at": Vector3(-372.0, 0.0, -812.0), "yaw": 0.0, "spread": 1.0, "late": true, "stage": 7, "wood": 44,
			"where": "under the rim"},
		{"id": "world.breach_patrols", "kind": "roar", "name": "The raiders in the Breach",
			"at": Vector3(150.0, 0.0, -1030.0), "yaw": 0.0, "spread": 2.2, "late": true, "stage": 7,
			"where": "the Breach"},
		{"id": "world.breach_towers", "kind": "boulders", "name": "The raiders' towers in the Breach",
			"at": Vector3(150.0, 0.0, -1100.0), "yaw": 0.0, "spread": 1.5, "scale": 2.4, "late": true, "stage": 7,
			"where": "the Breach"},
		{"id": "world.hearth_camp", "kind": "camp", "name": "The raiders' hold west of the Hearth",
			"at": Vector3(-424.0, 0.0, -1260.0), "yaw": 180.0, "late": true, "stage": 7, "where": "the Hoarfell"},
		{"id": "world.grazing_towers", "kind": "boulders", "name": "The raiders' towers on the high grazing",
			"at": Vector3(-70.0, 0.0, -1550.0), "yaw": 180.0, "spread": 1.8, "scale": 2.4, "late": true, "stage": 7,
			"where": "the Hoarfell"},
		{"id": "world.track_patrols", "kind": "roar", "name": "The raiders by the King's Track",
			"at": Vector3(-200.0, 0.0, -1530.0), "yaw": 90.0, "spread": 3.0, "late": true, "stage": 7,
			"where": "the Hoarfell"},
		{"id": "world.watch_camp", "kind": "camp", "name": "The raiders' hold on the Watch Path",
			"at": Vector3(350.0, 0.0, -1538.0), "yaw": 150.0, "late": true, "stage": 7, "where": "the Hoarfell"},
		{"id": "world.ashbeck_wagons", "kind": "wagons", "name": "The stuck wagons in the Ashfell",
			"at": Vector3(630.0, 0.0, -1262.0), "yaw": 90.0, "spread": 1.0, "late": true, "stage": 7,
			"drop": Vector3(738.0, 0.0, -1250.0), "requires": "boss.cinder.defeated", "where": "the Ashfell"},
		{"id": "world.ash_camp", "kind": "camp", "name": "The raiders' hold in the Ashfell",
			"at": Vector3(600.0, 0.0, -1110.0), "yaw": 0.0, "late": true, "stage": 7,
			"requires": "boss.cinder.defeated", "where": "the Ashfell"},
		{"id": "world.ash_towers", "kind": "boulders", "name": "The raiders' towers in the Ashfell",
			"at": Vector3(760.0, 0.0, -1300.0), "yaw": 0.0, "spread": 1.7, "scale": 2.4, "late": true, "stage": 7,
			"requires": "boss.cinder.defeated", "where": "the Ashfell"},
		{"id": "world.kingsward_wagons", "kind": "wagons", "name": "The stuck wagons in the Kingsward",
			"at": Vector3(-520.0, 0.0, -1535.0), "yaw": 60.0, "spread": 1.0, "late": true, "stage": 7,
			"drop": Vector3(-612.0, 0.0, -1495.0), "requires": "boss.hollow.defeated", "where": "the Kingsward"},
		{"id": "world.kingsward_patrols", "kind": "roar", "name": "The raiders in the Kingsward",
			"at": Vector3(-620.0, 0.0, -1440.0), "yaw": 90.0, "spread": 3.0, "late": true, "stage": 7,
			"requires": "boss.hollow.defeated", "where": "the Kingsward"},
		{"id": "world.kingsward_towers", "kind": "boulders", "name": "The raiders' towers in the Kingsward",
			"at": Vector3(-700.0, 0.0, -1370.0), "yaw": 0.0, "spread": 1.8, "scale": 2.4, "late": true, "stage": 7,
			"requires": "boss.hollow.defeated", "where": "the Kingsward"},
	],
}
const STONE := Color(0.55, 0.53, 0.5)
const STONE_DARK := Color(0.4, 0.39, 0.37)
const GOLD := Color(1.0, 0.8, 0.35)

## The feat running now (null when none): the HUD reads it.
static var active: GiantFeat = null
## A counter of the feats started, and the last start's line (the HUD shows each start once).
static var started_serial := 0
static var started_line := ""
## A counter of the results, and the last one (the HUD shows each result card once): see finish().
static var result_serial := 0
static var last_result: Dictionary = {}
## LATE2: the feats' plain materials, one a colour (_mat).
static var _mats: Dictionary = {}

@export var site_id := ""
@export var kind := "camp"
@export var display_name := ""
@export var prop_scale := 1.0
@export var yaw_deg := 0.0
## LATE2 (a site's tuning, see the header): the layout's distances x this (< 0: prop_scale's), the stage the site asks
## (0: the kind's), the world flag that opens it ("" always open), late (built near, hidden far), the Feats page's
## place, Wagon Carry's ring (level space; set before the node enters the tree) and par (s, 0: WAGON_PAR_S).
@export var spread := -1.0
@export var site_stage := 0
@export var requires_flag := ""
@export var late := false
@export var where := ""
@export var drop_world := Vector3.INF
@export var site_par_s := 0.0
## FIX2: a Tree Toppler's own wood - this many pines planted beyond its stone (0: the world's trees, as at Millford).
@export var wood := 0

var running := false
var score := 0.0
## The Sim tick the run began, and the tick the stone is ready again.
var _start_tick := 0
var _ready_tick := 0
var _targets: Array = []     # per tower / camp piece: {node, pivot, at (local), r, h, state, t, dir, body}
var _player_projectiles := {}    # projectile id -> true (Boulder Toss)
var _swings: Array = []      # [due tick, reach m] of the giant's blows (Camp Stomp)
var _stone: Node3D
var _grounded := false
var _t := 0.0
var _total := 0
## POL2: the Camp Stomp tier the camp is built for now (CAMP_TIERS index), and the tier of the run.
var camp_tier := 0
var _built_tier := -1
var _camp_nodes: Array = []
## LATE2: the props' root (the towers, the camp, the patrols, the wagons; the stone is not under it), whether they are
## built (a late site builds them near) and hidden (a late site, the giant far).
var _props: Node3D = null
var _props_built := false
var _far := false
## LATE2: Wagon Carry - the ring's node and its spot (local), the wagon he carries now (-1: none) and the handles.
var _ring: Node3D = null
## FIX2: true once the ring lies on the ground (_conform_ring).
var _ring_laid := false
var _drop_local := Vector3.ZERO
## FIX2: a Tree Toppler's own wood (wood > 0): its node (the pines' Scenery and their Trunks) once planted.
var _wood: Node3D = null
var _carried := -1
var _handles: Array = []
## LATE2: a late Roar Rout's raiders and Wagon Carry's merchants drawn as crowd instances (FolkBatch; null for the
## others), whether they need drawing again, the merchants' spots (local) and ground heights, and their joy's time left.
var _folk: FolkBatch = null
var _folk_dirty := true
var _merchants: Array = []
var _merchant_y: Array = []
var _cheer_t := 0.0


func _init() -> void:
	priority = 60
	radius_m = 7.0


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(FarSleep.GROUP)
	if interact_id == "":
		interact_id = "feat." + site_id
	rotation.y = deg_to_rad(yaw_deg)
	if kind == "wagons" and drop_world.is_finite():
		_drop_local = (global_transform.affine_inverse() * drop_world) if is_inside_tree() else Vector3.ZERO
		_drop_local.y = 0.0
	_build()
	_connect()
	_apply_shown()


func _exit_tree() -> void:
	if active == self:
		active = null
	_disconnect()


## PERF5: far from the giant an idle stone sleeps (FarSleep): no _physics_process. It stays awake while it runs, while
## a toppled tower or a scattered patrol is still coming back, while its merchants cheer - so it never sleeps in the
## middle of something - and wakes with its look as the flags and the setting say now.
func far_sleep_hold() -> bool:
	if running or active == self or _cheer_t > 0.0:
		return true
	for t: Dictionary in _targets:
		if int(t.state) != 0:
			return true
	return false


func far_sleep_base_m() -> float:
	return LATE_WAKE_M if late else FarSleep.WAKE_M


func set_far_asleep(asleep: bool, slept_s: float) -> void:
	if asleep:
		if late:
			_set_far(true)
		set_physics_process(false)
		return
	_t += slept_s
	set_physics_process(true)
	_apply_shown()
	if not _grounded:
		_ground()


## Places the feat stones of `level` (`level_id`, SITES). Idempotent. Returns the stones placed.
static func place_all(level: Node, level_id: String) -> Array:
	var out: Array = []
	if level == null or not level.is_inside_tree():
		return out
	for n: Node in level.get_tree().get_nodes_in_group(GROUP):
		n.queue_free()
	active = null
	for s: Dictionary in SITES.get(level_id, []):
		var f := GiantFeat.new()
		f.site_id = str(s.id)
		f.kind = str(s.kind)
		f.display_name = str(s.name)
		f.prop_scale = float(s.get("scale", 1.0))
		f.yaw_deg = float(s.get("yaw", 0.0))
		# LATE2: a site's own tuning
		f.spread = float(s.get("spread", -1.0))
		f.site_stage = int(s.get("stage", 0))
		f.requires_flag = str(s.get("requires", ""))
		f.late = bool(s.get("late", false))
		f.where = str(s.get("where", ""))
		f.site_par_s = float(s.get("par", 0.0))
		f.wood = int(s.get("wood", 0))   # FIX2: a late Tree Toppler's own wood
		if s.has("drop"):
			f.drop_world = s.drop
		f.name = "Feat_" + f.site_id.validate_node_name().replace(".", "_")
		f.position = s.at   # (LATE2: before it enters the tree, so its ring's spot is read in place)
		level.add_child(f)
		f.position = s.at
		out.append(f)
	return out


## The site records of `level_id` (SITES).
static func sites_of(level_id: String) -> Array:
	return SITES.get(level_id, [])


## Every site of every level, in order (the Giant screen's Feats list).
static func all_sites() -> Array:
	var out: Array = []
	for lv: String in SITES:
		for s: Dictionary in SITES[lv]:
			var d := s.duplicate()
			d["level"] = lv
			out.append(d)
	return out


## The feat stones within NEAR_M of `pos` (level space; `offset` the level root's position) that are shown and not
## running: [{"id", "kind", "title", "position" (level space), "distance"}], nearest first (the compass, the map).
static func near(tree: SceneTree, pos: Vector3, offset := Vector3.ZERO, within := NEAR_M) -> Array:
	var out: Array = []
	if tree == null or not shown() or not pos.is_finite():
		return out
	for n: Node in tree.get_nodes_in_group(GROUP):
		var f := n as GiantFeat
		if f == null or not f.is_inside_tree() or f.running or f.is_queued_for_deletion() or not f.is_open():
			continue
		var at := f.global_position - offset
		var d := _flat(at, pos)
		if d <= within:
			out.append({"id": f.site_id, "kind": f.kind, "title": title_of(f.kind), "position": at, "distance": d})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.distance) < float(b.distance))
	return out


static func shown() -> bool:
	return not Settings.values.has(SETTING) or bool(Settings.get_value(SETTING))


## True in a bot's or the autopilot's run (--autoplay, --scenario): the stones are never offered there.
static func bot_run() -> bool:
	for a: String in OS.get_cmdline_user_args():
		if (a.begins_with("--autoplay=") and float(a.substr(11)) > 0.0) or a.begins_with("--scenario="):
			return true
	return false


static func kind_of(k: String) -> Dictionary:
	return KINDS.get(k, {})


static func title_of(k: String) -> String:
	return str(kind_of(k).get("title", "Feat"))


## POL2: the Camp Stomp tier (CAMP_TIERS index) of a giant of `stage` (LATE2: the warlord's hold only at a `late` camp).
static func camp_tier_for(stage: int, at_late := false) -> int:
	var t := 0
	for i in CAMP_TIERS.size():
		if i == LATE_CAMP_TIER and not at_late:
			continue
		if stage >= int((CAMP_TIERS[i] as Dictionary).stage):
			t = i
	return t


## POL2: the best flag's id of site `id` of kind `k` for a giant of `stage`: Camp Stomp keeps a best per tier (the
## small camp's is the site's own, as FEATS1 kept it); the other kinds one.
static func best_key(id: String, k: String, stage: int, at_late := false) -> String:
	if k == "camp":
		var t := camp_tier_for(stage, at_late)
		if t > 0:
			return "%s.t%d" % [id, t + 1]
	return id


## POL2: the best of site `id` (kind `k`) for a giant of `stage` (-1 when never finished).
static func best_for(id: String, k: String, stage: int, flags: Dictionary, at_late := false) -> float:
	return best_of(best_key(id, k, stage, at_late), flags)


## LATE2: the stage site record `s` asks (its own, else its kind's).
static func site_stage_of(s: Dictionary) -> int:
	return maxi(int(s.get("stage", 0)), int(kind_of(str(s.get("kind", ""))).get("stage", 1)))


## LATE2: true when site record `s` is open now (no `requires` flag, or the flag is truthy).
static func site_open(s: Dictionary) -> bool:
	var f := str(s.get("requires", ""))
	return f == "" or Waystone.flag_truthy(WorldState.get_flag(f))


## LATE2: true when this stone is open now (its requires_flag, if any, is set).
func is_open() -> bool:
	return requires_flag == "" or Waystone.flag_truthy(WorldState.get_flag(requires_flag))


## LATE2: the stage this stone asks.
func stage_needed() -> int:
	return maxi(site_stage, int(kind_of(kind).get("stage", 1)))


## The best score of site `id` in `flags` (-1 when never finished).
static func best_of(id: String, flags: Dictionary) -> float:
	var v: Variant = flags.get(FLAG_PREFIX + id)
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return float(v)
	return -1.0


## True when `s` beats `best` for kind `k` (any finished score beats no best).
static func beats(k: String, s: float, best: float) -> bool:
	if best < 0.0:
		return true
	return s < best - 0.0001 if str(kind_of(k).get("better", "high")) == "low" else s > best + 0.0001


## A score in words: "7 towers", "1 tree", "23.4 s".
static func score_text(k: String, s: float) -> String:
	var unit := str(kind_of(k).get("unit", ""))
	if unit == "seconds":
		return "%.1f s" % s
	var n := int(round(s))
	return "%d %s" % [n, unit.trim_suffix("s") if n == 1 else unit]


## The reward of a finish of kind `k` by a giant of `stage`: {"xp", "items"} (a new best: twice the XP and materials).
static func reward_for(k: String, stage: int, new_best: bool) -> Dictionary:
	var rec := kind_of(k)
	var xp := int(rec.get("xp", 40)) + 15 * maxi(stage, 1)
	if new_best:
		return {"xp": xp * 2, "items": (rec.get("best_items", {}) as Dictionary).duplicate()}
	return {"xp": xp, "items": {}}


# --------------------------------------------------------------------------- the stone (Interactable)

func offered(player: GiantPlayer) -> bool:
	return shown() and is_open() and not running and player != null and not bot_run() and not _bot_assisted(player)


func prompt_text(_player: GiantPlayer) -> String:
	return "Start %s" % title_of(kind)


func can_interact(player: GiantPlayer) -> bool:
	return blocked_reason(player) == ""


## Why the feat cannot start now ("" when it can): another feat runs, a fight, too small, the move not known, the
## stone resting after a try.
func blocked_reason(player: GiantPlayer) -> String:
	if player == null or player.entity == null:
		return "Not now."
	if active != null and active != self and is_instance_valid(active) and active.running:
		return "Finish the feat you started first."
	var rec := kind_of(kind)
	var stage := _stage(player)
	if stage < stage_needed():
		return "Too small for this yet. Grow bigger first!"
	var ab := str(rec.get("ability", ""))
	if ab != "" and (player.progression == null or not player.progression.knows(ab)):
		return str(rec.get("needs", "Learn its ability first."))
	if player.entity.combatant.pools.in_combat():
		return "Finish the fight first."
	if Sim.tick < _ready_tick:
		return "Ready again in %d s." % ceili(float(_ready_tick - Sim.tick) / Sim.TICK_RATE)
	return ""


func interact(player: GiantPlayer) -> void:
	start(player)


## Starts the feat for `player` now (E at the stone; tests). False when it may not start (blocked_reason).
func start(player: GiantPlayer) -> bool:
	if running or not shown() or blocked_reason(player) != "":
		return false
	running = true
	active = self
	score = 0.0
	_start_tick = Sim.tick
	_player_projectiles.clear()
	_swings.clear()
	_build_props()   # (LATE2: a late site's props, if he came by too fast for them)
	_set_far(false)
	if kind == "camp":   # POL2: the camp of the giant's size
		_build_camp_for(camp_tier_for(_stage(player), late))
	_carried = -1
	_reset_props()
	_set_collision(true)
	started_serial += 1
	started_line = str(kind_of(kind).get("line", ""))
	Audio.play("sfx.ui.quest_new", Vector3.INF, {"reason": "feat"})
	return true


## Seconds the run has left (0 when not running).
func time_left() -> float:
	if not running:
		return 0.0
	return maxf(0.0, time_s() - float(Sim.tick - _start_tick) / Sim.TICK_RATE)


## The run's length (s): the kind's, or (POL2) the camp's tier's.
func time_s() -> float:
	if kind == "camp":
		return float((CAMP_TIERS[camp_tier] as Dictionary).time_s)
	return float(kind_of(kind).get("time_s", 30.0))


## POL2: Camp Stomp's par for the camp built now (s; LATE2: Wagon Carry's too; 0 for the other kinds).
func par_s() -> float:
	if kind == "wagons":
		return site_par_s if site_par_s > 0.0 else WAGON_PAR_S
	return float((CAMP_TIERS[camp_tier] as Dictionary).par_s) if kind == "camp" else 0.0


## LATE2: true for the kinds scored by the time to clear them all (Camp Stomp, Wagon Carry).
func timed_clear() -> bool:
	return kind == "camp" or kind == "wagons"


## Seconds since the run began.
func elapsed() -> float:
	return float(Sim.tick - _start_tick) / Sim.TICK_RATE if running else 0.0


## The camp's pieces still standing / all of them (Camp Stomp); the towers standing (Boulder Toss).
func pieces_left() -> int:
	var n := 0
	for t: Dictionary in _targets:
		if int(t.state) == 0 or (kind == "wagons" and int(t.state) != 1):   # (LATE2: a wagon not yet set down)
			n += 1
	return n


func pieces_total() -> int:
	return _targets.size()


## The HUD's counter: "Towers 3", "Camp 5 of 8 smashed", "Trees 4".
func counter_text() -> String:
	match kind:
		"camp":
			return "Smashed %d of %d" % [pieces_total() - pieces_left(), pieces_total()]
		"boulders":
			return "Towers %d" % int(score)
		"roar":
			return "Patrols %d" % int(score)
		"wagons":
			return "Carried %d of %d" % [pieces_total() - pieces_left(), pieces_total()]
	return "Trees %d" % int(score)


## Ends the run (`done`: it was finished - every camp piece down, or the time ran out on a counting feat; otherwise
## it stopped early: the time ran out on the camp, or he left). Gives the reward, keeps a new best, starts the cooldown
## and hands the HUD its result card. Returns the result.
func finish(done: bool, why := "") -> Dictionary:
	if not running:
		return {}
	var took := elapsed()
	running = false
	if active == self:
		active = null
	_set_collision(false)
	_ready_tick = Sim.tick + int(COOLDOWN_S * Sim.TICK_RATE)
	var p := GameSession.player()
	_drop_carried(p)   # (LATE2: a wagon in his arms goes back with the others)
	var timed := timed_clear()
	var counted := done and (not timed or pieces_left() == 0)
	var s := score if not timed else took
	if not timed:
		counted = counted and s > 0.0
	var key := best_key(site_id, kind, _stage(p), late) if kind != "camp" else (site_id if camp_tier == 0 else "%s.t%d" % [
		site_id, camp_tier + 1])
	var best := best_of(key, WorldState.flags)
	var new_best := counted and beats(kind, s, best)
	var reward := {"xp": 0, "items": {}}
	var under_par := counted and timed and s <= par_s()
	if counted:
		reward = reward_for(kind, _stage(p), new_best)
		if under_par:   # POL2: the camp smashed within its par (LATE2: the wagons carried within theirs)
			reward.xp = int(round(int(reward.xp) * PAR_XP_MULT))
		if new_best:
			WorldState.set_flag(FLAG_PREFIX + key, snappedf(s, 0.1) if timed else int(s))
		if int(reward.xp) > 0:
			Events.xp_award_requested.emit(int(reward.xp), "feat")
		for item: String in reward.items:
			WorldState.add_item(item, int(reward.items[item]), "feat")
	elif timed and done and pieces_left() < pieces_total():
		reward = {"xp": int(reward_for(kind, _stage(p), false).xp / 2), "items": {}}
		Events.xp_award_requested.emit(int(reward.xp), "feat")
	var r := {"id": site_id, "kind": kind, "title": title_of(kind), "name": display_name, "counted": counted,
		"score": s, "score_text": score_text(kind, s) if counted else "", "best": best_of(key, WorldState.flags),
		"new_best": new_best, "xp": int(reward.xp), "items": reward.items, "why": why,
		"smashed": pieces_total() - pieces_left(), "total": pieces_total(), "par_s": par_s(), "under_par": under_par}
	if kind == "trees" and p != null and p.trees != null:   # POL2: the wood stands again for the next try
		p.trees.hasten(global_position, area_m(), COOLDOWN_S)
	r["best_text"] = score_text(kind, float(r.best)) if float(r.best) >= 0.0 else ""
	last_result = r
	result_serial += 1
	Audio.play("mus.stinger.level_up" if new_best else "sfx.ui.item", Vector3.INF, {"reason": "feat"})
	if new_best and GameSession.has_method("save_now"):
		GameSession.save_now("feat")
	return r


## The result card's lines for `r` (a finish() result): [title, score line, best line, reward line].
static func result_lines(r: Dictionary) -> PackedStringArray:
	var title := str(r.get("title", "Feat")).to_upper()
	var line2 := ""
	if bool(r.get("counted", false)):
		line2 = "Your score: %s" % str(r.score_text)
	elif str(r.get("why", "")) == "left":
		line2 = "You walked away from the feat."
	elif str(r.get("kind", "")) == "camp":
		line2 = "Out of time! %d of %d smashed." % [int(r.get("smashed", 0)), int(r.get("total", 0))]
	elif str(r.get("kind", "")) == "wagons":   # LATE2
		line2 = "Out of time! %d of %d carried." % [int(r.get("smashed", 0)), int(r.get("total", 0))]
	else:
		line2 = "No score this time. Try again!"
	var line3 := "NEW BEST!" if bool(r.get("new_best", false)) else \
		("Best: %s" % str(r.best_text) if str(r.get("best_text", "")) != "" else "")
	if bool(r.get("under_par", false)):   # POL2
		line3 = ("%s  UNDER PAR!" % line3).strip_edges()
	elif bool(r.get("counted", false)) and float(r.get("par_s", 0.0)) > 0.0:
		line3 = ("%s  Par %d s" % [line3, int(r.par_s)]).strip_edges()
	var bits: PackedStringArray = []
	if int(r.get("xp", 0)) > 0:
		bits.append("+%d XP" % int(r.xp))
	var items: Dictionary = r.get("items", {})
	for item: String in items:
		bits.append("+%d %s" % [int(items[item]), _item_name(item)])
	return PackedStringArray([title, line2, line3, "  ".join(bits)])


static func _item_name(id: String) -> String:
	var n := str(GameData.get_record(id).get("display_name", "")) if GameData.has_record(id) else ""
	return n if n != "" else id.get_slice(".", 1).capitalize()


static func _stage(p: GiantPlayer) -> int:
	if p == null:
		return 1
	return int(p.growth.stage()) if p.growth != null else maxi(p.growth_stage, 1)


static func _bot_assisted(p: GiantPlayer) -> bool:
	return p != null and p.entity != null and p.entity.combatant.statuses.has("status.bot_assist")


# --------------------------------------------------------------------------- the run

func _connect() -> void:
	Events.projectile_spawned.connect(_on_projectile_spawned)
	Events.projectile_impact.connect(_on_projectile_impact)
	Events.area_pulse.connect(_on_area_pulse)
	Events.ability_started.connect(_on_ability_started)
	Events.tree_felled.connect(_on_tree_felled)
	Events.giant_landed.connect(_on_giant_landed)
	Events.ability_effect.connect(_on_ability_effect)
	if kind == "wagons":
		Events.haul_changed.connect(_on_haul_changed)


func _disconnect() -> void:
	for pair: Array in [[Events.projectile_spawned, _on_projectile_spawned],
			[Events.projectile_impact, _on_projectile_impact], [Events.area_pulse, _on_area_pulse],
			[Events.ability_started, _on_ability_started], [Events.tree_felled, _on_tree_felled],
			[Events.giant_landed, _on_giant_landed], [Events.ability_effect, _on_ability_effect],
			[Events.haul_changed, _on_haul_changed]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])


func _player_id() -> String:
	var p := GameSession.player()
	return p.entity.entity_id if p != null and p.entity != null else ""


func _on_projectile_spawned(_tick: int, id: int, owner_id: String, action_id: String, _pos: Vector3, _vel: Vector3,
		_visual: String) -> void:
	if not running or owner_id == "" or owner_id != _player_id():
		return
	_player_projectiles[id] = true
	if kind == "boulders":   # quick hands: the next hurl sooner while the feat runs
		var p := GameSession.player()
		if p != null and p.controller != null:
			var a := GameData.get_action(action_id)
			if a != null and a.cooldown_s > FAST_HURL_S:
				p.controller.cooldowns.start(action_id, FAST_HURL_S, Sim.tick)


func _on_projectile_impact(_tick: int, id: int, pos: Vector3, _hit: String) -> void:
	if not running or not _player_projectiles.has(id):
		return
	_player_projectiles.erase(id)
	_strike(pos, 1.6 * prop_scale, true)


func _on_area_pulse(_tick: int, actor_id: String, _action: String, center: Vector3, radius: float) -> void:
	if not running or kind != "camp" or actor_id != _player_id():
		return
	_strike(center, radius, false)


func _on_giant_landed(_tick: int, entity_id: String, point: Vector3, impact: float) -> void:
	if not running or kind != "camp" or entity_id != _player_id():
		return
	var p := GameSession.player()
	_strike(point, (1.0 + impact) * _body_k(p), false)


func _on_ability_started(_tick: int, actor_id: String, action_id: String, _instance: int) -> void:
	if not running or kind != "camp" or actor_id != _player_id():
		return
	var a := GameData.get_action(action_id)
	if a == null or a.category != "melee":
		return
	var p := GameSession.player()
	_swings.append([Sim.tick + a.windup_ticks, 1.0 + 0.6 * float(p.profile.get("height_m", 3.66)) if p != null else 3.0])


## POL2: Roar Rout - a roar of the giant's scatters every standing patrol it reaches; the next roar is ready soon and
## the roar's essence is given back (the stone lends its breath).
func _on_ability_effect(_tick: int, actor_id: String, action_id: String, effect: String, center: Vector3,
		radius: float, _yaw: float, _arc: float) -> void:
	if not running or kind != "roar" or effect != "roar" or actor_id == "" or actor_id != _player_id():
		return
	var p := GameSession.player()
	if p != null and p.controller != null:
		var a := GameData.get_action(action_id)
		if a != null:
			if a.cooldown_s > FAST_ROAR_S:
				p.controller.cooldowns.start(action_id, FAST_ROAR_S, Sim.tick)
			var pools := p.entity.combatant.pools
			pools.essence = minf(pools.essence_max, pools.essence + a.essence_cost)
	for t: Dictionary in _targets:
		if int(t.state) != 0:
			continue
		var at := (t.node as Node3D).global_position
		if _flat(at, center) <= radius + PATROL_PAD_M * prop_scale:
			_scatter(t, center)


func _scatter(t: Dictionary, from: Vector3) -> void:
	t.state = 1
	t.t = 0.0
	var away := (t.node as Node3D).global_position - from
	away.y = 0.0
	t.dir = away.normalized() if away.length() > 0.05 else Vector3.RIGHT
	score += 1.0
	Audio.play("sfx.break.wood.small", (t.node as Node3D).global_position, {"reason": "feat"})
	DustBurst.puff(self, (t.node as Node3D).global_position, 2.0 * prop_scale, 8, 2.5)


func _on_tree_felled(_tick: int, holder_id: String, _tree: String, at: Vector3, _dir: Vector3, _h: float) -> void:
	if not running or kind != "trees" or holder_id != _player_id():
		return
	if _flat(at, global_position) <= area_m():
		score += 1.0


func _physics_process(delta: float) -> void:
	_t += delta
	if not _grounded and Engine.get_physics_frames() % 15 == 0:
		_ground()
	if Engine.get_physics_frames() % 30 == 0:
		_apply_shown()
		if _ring != null and _grounded and not _ring_laid:
			_conform_ring()   # (FIX2: its ground loaded since)
		if wood > 0 and _props_built and _grounded and _wood == null:
			_plant_wood()
		var near_p := GameSession.player()
		var d := _flat(near_p.global_position, global_position) if near_p != null and is_instance_valid(near_p) \
				and near_p.is_inside_tree() else INF
		if late and not running:   # LATE2: built as he first comes near, hidden while he is far
			if d <= BUILD_M:
				_build_props()
			_set_far(d > HIDE_M)
		if kind == "camp" and not running and _props_built:   # POL2: the camp of the size of the giant who comes near
			if d <= NEAR_M:
				_build_camp_for(camp_tier_for(_stage(near_p), late))
	if _far:
		return   # (LATE2: nothing to animate or run while he is far)
	_animate(delta)
	if _folk != null:
		_draw_folk()
	if not running:
		return
	var p := GameSession.player()
	if p == null or not is_instance_valid(p) or not p.is_inside_tree() or not shown() \
			or (p.entity != null and not p.entity.is_alive()):
		finish(false, "left")
		return
	if _flat(p.global_position, global_position) > leave_m():
		finish(false, "left")
		return
	if kind == "camp":
		_camp_contacts(p)
		if pieces_left() == 0:
			finish(true)
			return
	if time_left() <= 0.0:
		finish(true)


## The giant's body and his blows that are due reach the camp's pieces.
func _camp_contacts(p: GiantPlayer) -> void:
	var cap := float(p.profile.get("capsule_radius_m", 0.85))
	_strike(p.global_position, cap + 0.4, false, true)
	var keep: Array = []
	for sw: Array in _swings:
		if Sim.tick < int(sw[0]):
			keep.append(sw)
			continue
		var fwd := -p.global_transform.basis.z
		var reach := float(sw[1])
		for t: Dictionary in _targets:
			if int(t.state) != 0:
				continue
			var at := (t.node as Node3D).global_position
			var to := at - p.global_position
			to.y = 0.0
			var d := to.length()
			if d <= reach + float(t.r) and (d < 1.0 or fwd.dot(to / d) > 0.2):
				_knock(t, to)
	_swings = keep


## Something of the giant's reached `pos` with a circle of `radius`: every standing target it touches goes down.
func _strike(pos: Vector3, radius: float, from_projectile: bool, by_body := false) -> void:
	if kind == "trees" or kind == "roar" or kind == "wagons":
		return
	for t: Dictionary in _targets:
		if int(t.state) != 0 or (by_body and bool(t.get("tough", false))):
			continue   # (POL2: a stone watch post stands a giant walking into it: a blow, a stomp or a landing)
		var base := (t.node as Node3D).global_position
		var to := base - pos
		var flat := Vector2(to.x, to.z).length()
		var top := base.y + float(t.h)
		if flat <= radius + float(t.r) and pos.y >= base.y - 2.0 and pos.y <= top + (2.0 if from_projectile else 1.0):
			_knock(t, Vector3(to.x, 0.0, to.z))


func _knock(t: Dictionary, push: Vector3) -> void:
	t.state = 1
	t.t = 0.0
	var dir := push.normalized() if push.length() > 0.05 else Vector3(1, 0, 0)
	t.dir = dir
	if t.body != null:
		((t.body as StaticBody3D).get_child(0) as CollisionShape3D).disabled = true
	var base := (t.node as Node3D).global_position
	if kind == "boulders":
		score += 1.0
		Audio.play("sfx.break.stone.large", base, {"reason": "feat"})
		DustBurst.puff(self, base, 5.0 * prop_scale, 16, 5.0)
	else:
		Audio.play("sfx.break.wood.small", base, {"reason": "feat"})
		DustBurst.puff(self, base, 2.5 * prop_scale, 10, 3.0)


## The look of the targets over time: a tower falls, lies, sinks and rises again; a camp piece is flattened.
func _animate(delta: float) -> void:
	if kind == "wagons":
		_animate_ring()
		return
	for t: Dictionary in _targets:
		var st := int(t.state)
		if st == 0:
			continue
		t.t = float(t.t) + delta
		var pivot := t.pivot as Node3D
		var tt := float(t.t)
		var dir: Vector3 = t.dir
		var axis := Vector3.UP.cross(dir).normalized()
		if axis.length() < 0.5:
			axis = Vector3(0, 0, 1)
		# the axis in the feat's own space (the pivot's parent is the target node, under this one)
		var local_axis := (global_transform.basis.inverse() * axis).normalized()
		if kind == "camp":
			var k := clampf(tt / 0.25, 0.0, 1.0)
			pivot.basis = Basis(local_axis, 0.5 * k).scaled(Vector3(1.0 + 0.3 * k, 1.0 - 0.8 * k, 1.0 + 0.3 * k))
			continue
		if kind == "roar":   # POL2: the raiders run from him, then are gone; the patrol forms again at its post
			_animate_patrol(t, tt, delta)
			continue
		# a tower: falls (accelerating), lies, sinks, rises again while the feat runs
		if tt < FALL_S:
			var k := tt / FALL_S
			pivot.basis = Basis(local_axis, deg_to_rad(86.0) * k * k)
			pivot.position.y = 0.0
			if tt + delta >= FALL_S:
				Audio.play("sfx.break.stone.small", pivot.global_position, {"reason": "feat"})
				DustBurst.puff(self, (t.node as Node3D).global_position + dir * float(t.h) * 0.7, 6.0 * prop_scale, 18, 6.0)
		elif tt < FALL_S + DOWN_S:
			pivot.basis = Basis(local_axis, deg_to_rad(86.0))
		elif tt < FALL_S + DOWN_S + SINK_S:
			pivot.basis = Basis(local_axis, deg_to_rad(86.0))
			pivot.position.y = -3.0 * prop_scale * (tt - FALL_S - DOWN_S) / SINK_S
		elif not running:
			_stand(t)
		elif tt < FALL_S + DOWN_S + SINK_S + RISE_S:
			var k := (tt - FALL_S - DOWN_S - SINK_S) / RISE_S
			pivot.basis = Basis.IDENTITY
			pivot.position.y = -float(t.h) * (1.0 - k)
			if k < 0.05:
				DustBurst.puff(self, (t.node as Node3D).global_position, 3.5 * prop_scale, 10, 2.0)
		else:
			_stand(t)


func _stand(t: Dictionary) -> void:
	_folk_dirty = true
	t.state = 0
	t.t = 0.0
	var pivot := t.pivot as Node3D
	pivot.basis = Basis.IDENTITY
	pivot.position = Vector3.ZERO
	if t.has("home"):   # LATE2: a wagon back at its spot
		var wn := t.node as Node3D
		wn.position = t.home
		wn.rotation = Vector3(0.0, float(t.get("yaw", 0.0)), 0.0)
		wn.visible = true
		if _grounded:
			_ground_target(t)
	if t.has("figures"):   # POL2: a patrol at its post again
		var figs: Array = t.figures
		for i in figs.size():
			var f := figs[i] as Node3D
			f.position = (t.homes as Array)[i]
			f.rotation = Vector3(0.0, float((t.yaws as Array)[i]), 0.0)
			f.scale = Vector3.ONE * prop_scale
			f.visible = true
	if t.body != null:
		((t.body as StaticBody3D).get_child(0) as CollisionShape3D).disabled = not running


func _reset_props() -> void:
	for t: Dictionary in _targets:
		_stand(t)


func _set_collision(on: bool) -> void:
	for t: Dictionary in _targets:
		if t.body != null:
			((t.body as StaticBody3D).get_child(0) as CollisionShape3D).disabled = not on or int(t.state) != 0


func _apply_shown() -> void:
	var on := shown() and is_open()
	if visible != on:
		visible = on
	enabled = on


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _body_k(p: GiantPlayer) -> float:
	return float(p.profile.get("height_m", CombatRules.REFERENCE_HEIGHT_M)) / CombatRules.REFERENCE_HEIGHT_M \
		if p != null else 1.0


# --------------------------------------------------------------------------- ground

func _ground() -> void:
	var w := get_parent() as WorldRoot
	if w != null:
		var y := w.height_at(position)
		if is_nan(y):
			return
		position.y = y
	elif not _ray_ground(self):
		return
	_grounded = true
	for t: Dictionary in _targets:
		_ground_target(t)
	if _ring != null:   # LATE2: Wagon Carry's ring; FIX2: its band follows the ground round it, its posts stand upright
		_ground_node(_ring)
		_conform_ring()
	if wood > 0 and _props_built:
		_plant_wood()


func _ground_target(t: Dictionary) -> void:
	_ground_node(t.node as Node3D)


## Puts `n` (a child of this feat or of its props) on the ground under it.
func _ground_node(n: Node3D) -> void:
	var w := get_parent() as WorldRoot
	if w != null:
		var gy := w.height_at(position + basis * Vector3(n.position.x, 0.0, n.position.z))
		if not is_nan(gy):
			n.position.y = (gy - position.y) / maxf(scale.y, 0.001)
	else:
		_ray_ground(n)


## FIX2 (LATE2's known limit: the ring lay tilted on the Breach's 15-degree ramp, its posts leaning): Wagon Carry's gold
## ring laid on the ground as it is - its band a ribbon whose every point (RING_SEGMENTS round, inside and out) lies
## RING_LIFT_M over the ground under it, so it reads as a ring drawn on the hillside from any side, and its four posts
## upright, each on the ground at its own foot. Then the posts and pennants are merged into one mesh (RoadKit.flatten).
## Put off (the ring kept flat and level) while any of its ground is not loaded yet; _physics_process tries again.
func _conform_ring() -> void:
	if _ring == null or _ring_laid or not _ring.is_inside_tree():
		return
	var g := _ring.global_transform
	var inv := g.affine_inverse()
	var rows := PackedFloat32Array()
	for k in RING_SEGMENTS:
		var a := TAU * float(k) / float(RING_SEGMENTS)
		for r: float in [DROP_R - RING_BAND_M, DROP_R]:
			var y := _local_ground_y(g, inv, Vector3(cos(a) * r, 0.0, sin(a) * r))
			if is_nan(y):
				return
			rows.append(y)
	var posts: Array = []
	for c in 4:
		var post := _ring.get_node_or_null("Post%d" % c) as Node3D
		if post == null:
			continue
		var y := _local_ground_y(g, inv, Vector3(post.position.x, 0.0, post.position.z))
		if is_nan(y):
			return
		posts.append([post, y])
	var band := _ring.get_node_or_null("Band") as MeshInstance3D
	if band != null:
		band.mesh = ring_band_mesh(rows, DROP_R - RING_BAND_M, DROP_R, RING_LIFT_M)
		band.position = Vector3.ZERO
	for pp: Array in posts:
		(pp[0] as Node3D).position.y = float(pp[1]) - POST_SINK_M
	_ring_laid = true
	if late and is_inside_tree():
		RoadKit.flatten(_ring)


## The ground's height (ring-local y) under ring-local point `at` (its x, z), or NAN where it is not loaded.
func _local_ground_y(g: Transform3D, inv: Transform3D, at: Vector3) -> float:
	var wp := g * at
	var w := get_parent() as WorldRoot
	var gy := NAN
	if w != null:
		gy = w.height_at(wp)
	elif is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(wp + Vector3.UP * 200.0, wp + Vector3.DOWN * 300.0,
			HitQueryAdapter.LAYER_WORLD)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			gy = (hit.position as Vector3).y
	if is_nan(gy):
		return NAN
	return (inv * Vector3(wp.x, gy, wp.z)).y


## FIX2: where a wood of `n` pines stands (local to the stone, x the layout's spread `k`): [x, z, size, yaw] each, from
## the site's id (the same wood every time), in an oval WOOD_AHEAD_M beyond the stone, WOOD_GAP_M apart.
static func wood_spots(id: String, n: int, k: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var out: Array = []
	var centre := Vector2(0.0, -WOOD_AHEAD_M * k)
	var half := WOOD_HALF_M * k
	var tries := 0
	while out.size() < n and tries < n * 60:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var p := centre + Vector2(cos(a) * half.x, sin(a) * half.y) * r
		if p.length() < WOOD_CLEAR_M:
			continue
		var ok := true
		for q: Array in out:
			if Vector2(float(q[0]), float(q[1])).distance_to(p) < WOOD_GAP_M:
				ok = false
				break
		if ok:
			out.append([p.x, p.y, rng.randf_range(PINE_SCALE.x, PINE_SCALE.y), rng.randf() * TAU])
	return out


## FIX2: plants the site's own wood once its ground is loaded (put off till then): the world's pines (one MultiMesh, in
## the scenery group, at the scenery's distance) on a "Scenery" node and their trunks in a body of
## TerrainChunk.TRUNKS_GROUP beside it - a wood as a chunk's, so PlayerTrees walks it over, fells it, lets it grow back
## and hastens it as it does the world's (Events.tree_felled counts it). A pine the world already has a trunk near is
## left out. Under the props, so it shows and hides with them.
func _plant_wood() -> void:
	if wood <= 0 or _wood != null or _props == null or not _props_built or not _props.is_inside_tree():
		return
	var g := _props.global_transform
	var inv := g.affine_inverse()
	var spots := wood_spots(site_id, wood, lay())
	var ys := PackedFloat32Array()
	for sp: Array in spots:
		var y := _local_ground_y(g, inv, Vector3(float(sp[0]), 0.0, float(sp[1])))
		if is_nan(y):
			return
		ys.append(y)
	var mesh: Mesh = null
	var w := get_parent() as WorldRoot
	var streamer: Node = w.get("streamer") if w != null else null
	if streamer != null and streamer.has_method("shared_mesh"):
		mesh = streamer.call("shared_mesh", PINE_MESH)
	if mesh == null:
		mesh = load(PINE_MESH) as Mesh
	_wood = Node3D.new()
	_wood.name = "Wood"
	_props.add_child(_wood)
	var scenery := Node3D.new()
	scenery.name = "Scenery"
	_wood.add_child(scenery)
	var trunks := StaticBody3D.new()
	trunks.name = "Trunks"
	trunks.collision_layer = 1
	trunks.collision_mask = 0
	trunks.add_to_group(TerrainChunk.TRUNKS_GROUP)
	_wood.add_child(trunks)
	var space := get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = WOOD_GAP_M * 0.5
	probe.shape = ball
	probe.collision_mask = HitQueryAdapter.LAYER_WORLD
	var xfs: Array[Transform3D] = []
	for i in spots.size():
		var sp: Array = spots[i]
		var base := Vector3(float(sp[0]), ys[i], float(sp[1]))
		probe.transform = Transform3D(Basis(), g * (base + Vector3.UP * 3.0))
		var near_tree := false
		for hit: Dictionary in space.intersect_shape(probe, 8):
			var body := hit.get("collider") as Node
			if body != null and body != trunks and body.is_in_group(TerrainChunk.TRUNKS_GROUP):
				near_tree = true
				break
		if near_tree:
			continue
		var size := float(sp[2])
		xfs.append(Transform3D(Basis(Vector3.UP, float(sp[3])).scaled(Vector3.ONE * size), base))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = PINE_TRUNK_D_M * 0.5
		cyl.height = PINE_TRUNK_H_M * size
		cs.shape = cyl
		cs.position = base + Vector3.UP * (cyl.height * 0.5)
		trunks.add_child(cs)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	# through the buffer, as the chunks do (PlayerTrees reads it; the headless renderer ignores set_instance_transform)
	var buf := PackedFloat32Array()
	buf.resize(xfs.size() * 12)
	for i in xfs.size():
		var t: Transform3D = xfs[i]
		var b := i * 12
		for r in 3:
			buf[b + r * 4] = t.basis.x[r]
			buf[b + r * 4 + 1] = t.basis.y[r]
			buf[b + r * 4 + 2] = t.basis.z[r]
			buf[b + r * 4 + 3] = t.origin[r]
	mm.buffer = buf
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Pines"
	mmi.multimesh = mm
	var vis := float(streamer.get("scenery_visibility_end_m")) if streamer != null else 0.0
	mmi.visibility_range_end = maxf(vis, 0.0)
	mmi.add_to_group(TerrainChunk.SCENERY_GROUP)
	scenery.add_child(mmi)


## FIX2: the ring's band - a gold ribbon from radius r0 to r1 with a low lip inside and out, its heights `rows` (two a
## segment, inner then outer, RING_SEGMENTS round; empty: level at 0) plus `lift`. The lips run down below the ribbon, so
## no gap shows between it and the ground on a slope.
static func ring_band_mesh(rows: PackedFloat32Array, r0: float, r1: float, lift: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := RING_SEGMENTS
	var pts: Array = []   # [inner, outer] top points per segment
	for k in n:
		var a := TAU * float(k) / float(n)
		var d := Vector3(cos(a), 0.0, sin(a))
		var yi := (rows[k * 2] if rows.size() == n * 2 else 0.0) + lift
		var yo := (rows[k * 2 + 1] if rows.size() == n * 2 else 0.0) + lift
		pts.append([d * r0 + Vector3.UP * yi, d * r1 + Vector3.UP * yo, d])
	var drop := Vector3.DOWN * (lift + RING_LIP_M)
	for k in n:
		var a0: Array = pts[k]
		var a1: Array = pts[(k + 1) % n]
		var i0: Vector3 = a0[0]
		var o0: Vector3 = a0[1]
		var i1: Vector3 = a1[0]
		var o1: Vector3 = a1[1]
		var up := (o1 - i0).cross(i1 - o0).normalized()
		if up.y < 0.0:
			up = -up
		_quad(st, i0, o0, o1, i1, up)
		_quad(st, o0, o0 + drop, o1 + drop, o1, a0[2] as Vector3)
		_quad(st, i1, i1 + drop, i0 + drop, i0, -(a0[2] as Vector3))
	return st.commit()


## One quad a, b, c, d (both its faces' winding: the band is seen from above and its lips from the sides).
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d, a, c, b, a, d, c]:
		st.set_normal(n)
		st.add_vertex(v)


## Puts `n` on the ground under it (a ray from high above, the world and props only). True when it found ground.
static func _ray_ground(n: Node3D) -> bool:
	if not n.is_inside_tree():
		return false
	var space := n.get_world_3d().direct_space_state
	var from := n.global_position + Vector3.UP * 200.0
	var q := PhysicsRayQueryParameters3D.create(from, n.global_position + Vector3.DOWN * 300.0,
		HitQueryAdapter.LAYER_WORLD)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return false
	n.global_position.y = (hit.position as Vector3).y
	return true


# --------------------------------------------------------------------------- the look (plain shapes)

func _build() -> void:
	_stone = Node3D.new()
	_stone.name = "Stone"
	add_child(_stone)
	_build_stone(_stone)
	_props = Node3D.new()
	_props.name = "Props"
	add_child(_props)
	if not late:
		_build_props()


## The towers, the camp, the patrols or the wagons (once; LATE2: a late site's when the giant first comes near).
func _build_props() -> void:
	if _props_built:
		return
	_props_built = true
	match kind:
		"boulders":
			_build_towers()
		"camp":
			_build_camp_for(0)
		"roar":
			_build_patrols()
		"wagons":
			_build_wagons()
	_flatten_late()
	if _grounded:
		_ground()


## LATE2: a late site's pieces each one mesh (RoadKit.flatten: a tower, a camp piece, a wagon - one draw call each
## where there were a dozen); the old sites keep FEATS1's look as it was.
func _flatten_late() -> void:
	if not late or not is_inside_tree():
		return
	var pivots := {}
	for t: Dictionary in _targets:
		var pv := t.get("pivot") as Node3D
		if pv != null:
			RoadKit.flatten(pv)
			pivots[t.node] = true
	for n: Variant in _camp_nodes:
		if is_instance_valid(n) and n is Node3D and not pivots.has(n):
			RoadKit.flatten(n as Node3D)
	if _ring != null and _ring_laid:   # (FIX2: else once it lies on the ground, _conform_ring)
		RoadKit.flatten(_ring)


## LATE2: a late site's props hidden (and not animated) while the giant is far.
func _set_far(far: bool) -> void:
	if far == _far:
		return
	_far = far
	_folk_dirty = true
	if _props != null:
		_props.visible = not far
	if _folk != null:
		_folk.visible = not far


## LATE2: the layout's distance scale (the site's spread, else the props' size).
func lay() -> float:
	return spread if spread > 0.0 else prop_scale


## Tree Toppler counts the trees felled within this of its stone: AREA_M, or (FIX2) its own wood's reach and some.
func area_m() -> float:
	if wood <= 0:
		return AREA_M
	return maxf(AREA_M, (WOOD_AHEAD_M + WOOD_HALF_M.x) * lay() * 0.8)


## LATE2: how far from the stone a running feat lets him go: LEAVE_M, or the layout's reach and some.
func leave_m() -> float:
	return maxf(LEAVE_M, 40.0 * lay() + 70.0)


## The feat stone: a squat carved stone with a gold ring set in its face and a pennant on a pole beside it.
func _build_stone(root: Node3D) -> void:
	var stone := _mat(STONE)
	var gold := _mat(GOLD, true)
	_mesh(root, _box(Vector3(1.4, 2.2, 0.8)), Vector3(0, 1.1, 0), Vector3.ONE, stone)
	_mesh(root, _box(Vector3(1.6, 0.3, 1.0)), Vector3(0, 0.15, 0), Vector3.ONE, _mat(STONE_DARK))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.32
	ring.outer_radius = 0.42
	var r := _mesh(root, ring, Vector3(0, 1.4, -0.42), Vector3.ONE, gold)
	r.rotation.x = PI * 0.5
	_mesh(root, _cyl(0.06, 4.2, 0.06), Vector3(1.1, 2.1, 0), Vector3.ONE, _mat(Color(0.35, 0.25, 0.15)))
	var flag := _mesh(root, _box(Vector3(0.05, 0.7, 1.1)), Vector3(1.1, 3.8, -0.58), Vector3.ONE,
		_mat(Color(0.85, 0.62, 0.18)))
	flag.name = "Pennant"


func _build_towers() -> void:
	var offsets := [Vector2(-0.55, 22.0), Vector2(-0.22, 30.0), Vector2(0.08, 20.0), Vector2(0.36, 34.0),
		Vector2(0.62, 25.0)]
	var stone := _mat(STONE)
	var dark := _mat(STONE_DARK)
	var moss := _mat(Color(0.36, 0.42, 0.28))
	for i in offsets.size():
		var o: Vector2 = offsets[i]
		var at := Vector3(sin(o.x) * o.y, 0.0, -cos(o.x) * o.y) * lay()
		var n := Node3D.new()
		n.name = "Tower%d" % i
		n.position = at
		_props.add_child(n)
		var pivot := Node3D.new()
		pivot.name = "Pivot"
		n.add_child(pivot)
		var k := prop_scale
		var h := 0.0
		var drums := [[1.6, 2.2], [1.35, 2.0], [1.15, 1.8], [1.0, 1.0]]
		for d: int in drums.size():
			var dr: Array = drums[d]
			var r := float(dr[0]) * k
			var dh := float(dr[1]) * k
			var m := _mesh(pivot, _cyl(r * 0.92, dh, r), Vector3(0, h + dh * 0.5, 0), Vector3.ONE,
				dark if d % 2 == 1 else stone)
			m.rotation.y = 0.4 * d + i
			h += dh
		# a few broken merlons and a patch of moss
		for m2 in 3:
			var a := TAU * m2 / 3.0 + i
			_mesh(pivot, _box(Vector3(0.5, 0.6, 0.5) * k), Vector3(cos(a) * 0.75 * k, h + 0.3 * k, sin(a) * 0.75 * k),
				Vector3.ONE, stone)
		_mesh(pivot, _box(Vector3(1.0, 0.9, 0.3) * k), Vector3(0.0, 1.2 * k, 1.45 * k), Vector3.ONE, moss)
		var body := StaticBody3D.new()
		body.name = "Body"
		body.collision_layer = HitQueryAdapter.LAYER_BREAKABLE
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 1.4 * k
		shape.height = h
		cs.shape = shape
		cs.position.y = h * 0.5
		cs.disabled = true
		body.add_child(cs)
		n.add_child(body)
		_targets.append({"node": n, "pivot": pivot, "at": at, "r": 1.5 * k, "h": h, "state": 0, "t": 0.0,
			"dir": Vector3.RIGHT, "body": body})


## POL2: the camp for CAMP_TIERS[`tier`] (the small camp at 0, as FEATS1 built it): built again only when the tier
## changes (a run's start), on the ground.
func _build_camp_for(tier: int) -> void:
	tier = clampi(tier, 0, CAMP_TIERS.size() - 1)
	camp_tier = tier
	if tier == _built_tier:
		return
	for n: Node in _camp_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_camp_nodes.clear()
	_targets.clear()
	_built_tier = tier
	_build_camp(CAMP_TIERS[tier])
	_flatten_late()
	if _grounded:
		_ground()


func _build_camp(tier: Dictionary) -> void:
	var canvas := _mat(Color(0.62, 0.52, 0.36))
	var canvas2 := _mat(Color(0.48, 0.38, 0.27))
	var wood := _mat(Color(0.4, 0.27, 0.16))
	var hide := _mat(Color(0.55, 0.4, 0.28))
	var red := _mat(Color(0.62, 0.16, 0.12))
	var k := prop_scale
	# [kind, local position, yaw]
	var pieces := [["tent", Vector3(-4.0, 0, -9.0), 0.3], ["tent", Vector3(4.5, 0, -11.0), -0.4],
		["rack", Vector3(7.0, 0, -5.0), 1.2], ["crates", Vector3(-7.0, 0, -4.5), 0.2],
		["crates", Vector3(1.0, 0, -15.0), 0.9], ["palisade", Vector3(-6.0, 0, -15.5), 0.5],
		["palisade", Vector3(8.0, 0, -14.0), -0.6], ["banner", Vector3(0.5, 0, -6.0), 0.0]]
	# POL2: a bigger camp for a bigger giant - more pieces round the outside (`tough` of them stone watch posts), all
	# spread wider about the fire
	var spread := float(tier.get("spread", 1.0))
	var extra := int(tier.get("extra", 0))
	var tough := int(tier.get("tough", 0))
	var kinds := ["tent", "crates", "palisade", "rack", "tent", "crates", "palisade", "tent"]
	for e in extra:
		var a := TAU * (float(e) + 0.5) / float(extra) + 0.3
		var rr := 9.5 + 1.5 * float(e % 2)
		var kd: String = "post" if e * tough / maxi(extra, 1) != (e + 1) * tough / maxi(extra, 1) else kinds[e % kinds.size()]
		pieces.append([kd, Vector3(0.5 + cos(a) * rr, 0, -10.0 + sin(a) * rr), a + PI * 0.5])
	for pc: Array in pieces:
		var at := pc[1] as Vector3
		pc[1] = Vector3(0.5 + (at.x - 0.5) * spread, 0.0, -10.0 + (at.z + 10.0) * spread)
	# the dead fire in the middle (not a piece)
	var fire := Node3D.new()
	fire.position = Vector3(0.5, 0, -10.0) * lay()
	_props.add_child(fire)
	_camp_nodes.append(fire)
	for i in 6:
		var a := TAU * i / 6.0
		_mesh(fire, _box(Vector3(0.45, 0.3, 0.45) * k), Vector3(cos(a), 0.15, sin(a)) * k, Vector3.ONE, _mat(STONE_DARK))
	for i in pieces.size():
		var pc: Array = pieces[i]
		var n := Node3D.new()
		n.name = "Piece%d" % i
		n.position = (pc[1] as Vector3) * lay()
		n.rotation.y = float(pc[2])
		_props.add_child(n)
		_camp_nodes.append(n)
		var pivot := Node3D.new()
		pivot.name = "Pivot"
		n.add_child(pivot)
		var r := 1.6
		var h := 2.2
		match str(pc[0]):
			"tent":
				var pm := PrismMesh.new()
				pm.size = Vector3(3.0, 2.2, 3.6) * k
				var m := _mesh(pivot, pm, Vector3(0, 1.1 * k, 0), Vector3.ONE, canvas if i == 0 else canvas2)
				m.rotation.y = PI * 0.5
				_mesh(pivot, _cyl(0.06, 2.4, 0.06), Vector3(1.85, 1.2, 0) * k, Vector3.ONE * k, wood)
				_mesh(pivot, _cyl(0.06, 2.4, 0.06), Vector3(-1.85, 1.2, 0) * k, Vector3.ONE * k, wood)
				r = 2.0
			"rack":
				for x: float in [-1.2, 1.2]:
					_mesh(pivot, _cyl(0.07, 2.2, 0.07), Vector3(x, 1.1, 0) * k, Vector3.ONE * k, wood)
				_mesh(pivot, _cyl(0.06, 2.6, 0.06), Vector3(0, 2.15, 0) * k, Vector3.ONE * k, wood).rotation.z = PI * 0.5
				_mesh(pivot, _box(Vector3(1.0, 1.2, 0.06)), Vector3(-0.5, 1.45, 0) * k, Vector3.ONE * k, hide)
				_mesh(pivot, _box(Vector3(0.8, 1.0, 0.06)), Vector3(0.6, 1.55, 0) * k, Vector3.ONE * k, hide)
				r = 1.5
			"crates":
				_mesh(pivot, _box(Vector3(1.0, 1.0, 1.0)), Vector3(0, 0.5, 0) * k, Vector3.ONE * k, wood)
				_mesh(pivot, _box(Vector3(0.9, 0.9, 0.9)), Vector3(0.2, 1.45, 0.1) * k, Vector3.ONE * k, canvas2)
				_mesh(pivot, _cyl(0.42, 1.0, 0.45), Vector3(1.1, 0.5, 0.2) * k, Vector3.ONE * k, wood)
				h = 1.9
				r = 1.3
			"palisade":
				for s in 6:
					var x := (s - 2.5) * 0.55
					_mesh(pivot, _cyl(0.0, 0.5, 0.16), Vector3(x, 2.55, 0) * k, Vector3.ONE * k, wood)
					_mesh(pivot, _cyl(0.16, 2.3, 0.17), Vector3(x, 1.15, 0) * k, Vector3.ONE * k, wood)
				r = 1.7
				h = 2.8
			"banner":
				_mesh(pivot, _cyl(0.08, 5.0, 0.09), Vector3(0, 2.5, 0) * k, Vector3.ONE * k, wood)
				_mesh(pivot, _box(Vector3(0.06, 1.6, 1.0)), Vector3(0, 4.0, 0.55) * k, Vector3.ONE * k, red)
				r = 0.8
				h = 5.0
			"post":   # POL2: a stone watch post - a drystone foot, a timber stage and a hide roof (tough)
				var stone := _mat(STONE)
				_mesh(pivot, _cyl(1.5, 2.6, 1.8), Vector3(0, 1.3, 0) * k, Vector3.ONE * k, stone)
				_mesh(pivot, _cyl(1.25, 0.5, 1.45), Vector3(0, 2.85, 0) * k, Vector3.ONE * k, _mat(STONE_DARK))
				for c in 4:
					var ca := TAU * c / 4.0 + 0.4
					_mesh(pivot, _cyl(0.1, 2.4, 0.12), Vector3(cos(ca) * 1.0, 4.3, sin(ca) * 1.0) * k, Vector3.ONE * k,
						wood)
				var roof := PrismMesh.new()
				roof.size = Vector3(2.8, 1.1, 2.8)
				_mesh(pivot, roof, Vector3(0, 6.05, 0) * k, Vector3.ONE * k, hide)
				r = 1.9
				h = 6.6
		_targets.append({"node": n, "pivot": pivot, "at": n.position, "r": r * k, "h": h * k, "state": 0, "t": 0.0,
			"dir": Vector3.RIGHT, "body": null, "tough": str(pc[0]) == "post"})


## POL2: Roar Rout's patrols - five posts in a fan beyond the stone, three raiders at each (a body in a dun cloak, a
## head in a cap, a spear; a red sash on the leader). LATE2: a late site's raiders are people (FolkBatch).
func _build_patrols() -> void:
	if late and _folk == null:
		_folk = FolkBatch.new()
		_folk.name = "Raiders"
		add_child(_folk)
	var posts := [Vector2(-0.6, 16.0), Vector2(-0.25, 27.0), Vector2(0.05, 14.0), Vector2(0.35, 25.0), Vector2(0.65, 17.0)]
	var cloak := _mat(Color(0.42, 0.36, 0.28))
	var cloak2 := _mat(Color(0.33, 0.3, 0.26))
	var skin := _mat(Color(0.72, 0.56, 0.44))
	var cap := _mat(Color(0.3, 0.22, 0.15))
	var wood := _mat(Color(0.4, 0.27, 0.16))
	var iron := _mat(Color(0.5, 0.5, 0.52))
	var red := _mat(Color(0.62, 0.16, 0.12))
	var k := prop_scale
	for i in posts.size():
		var o: Vector2 = posts[i]
		var n := Node3D.new()
		n.name = "Patrol%d" % i
		n.position = Vector3(sin(o.x) * o.y, 0.0, -cos(o.x) * o.y) * lay()
		_props.add_child(n)
		var pivot := Node3D.new()
		pivot.name = "Pivot"
		n.add_child(pivot)
		var figs: Array = []
		var homes: Array = []
		var yaws: Array = []
		for j in 3:
			var f := Node3D.new()
			var fa := TAU * j / 3.0 + i
			f.position = Vector3(cos(fa) * 0.9, 0.0, sin(fa) * 0.9)
			f.rotation.y = PI + 0.3 * (j - 1)   # (facing the stone, the giant's way in)
			pivot.add_child(f)
			if late:   # LATE2: drawn as crowd instances (_draw_folk), the figure only a place
				f.scale = Vector3.ONE * k
				figs.append(f)
				homes.append(f.position)
				yaws.append(f.rotation.y)
				continue
			_mesh(f, _cyl(0.17, 1.15, 0.3), Vector3(0, 0.62, 0), Vector3.ONE, cloak if j != 1 else cloak2)
			_mesh(f, _box(Vector3(0.5, 0.18, 0.28)), Vector3(0, 1.2, 0), Vector3.ONE, cloak)
			_mesh(f, _box(Vector3(0.2, 0.24, 0.2)), Vector3(0, 1.42, 0), Vector3.ONE, skin)
			_mesh(f, _cyl(0.06, 0.14, 0.14), Vector3(0, 1.6, 0), Vector3.ONE, cap)
			_mesh(f, _cyl(0.025, 2.1, 0.025), Vector3(0.3, 1.05, -0.05), Vector3.ONE, wood)
			_mesh(f, _cyl(0.0, 0.22, 0.05), Vector3(0.3, 2.2, -0.05), Vector3.ONE, iron)
			if j == 0:
				_mesh(f, _box(Vector3(0.52, 0.1, 0.3)), Vector3(0, 0.95, 0), Vector3.ONE, red)
			f.scale = Vector3.ONE * k
			figs.append(f)
			homes.append(f.position)
			yaws.append(f.rotation.y)
		_targets.append({"node": n, "pivot": pivot, "at": n.position, "r": 1.5 * k, "h": 1.8 * k, "state": 0,
			"t": 0.0, "dir": Vector3.RIGHT, "body": null, "figures": figs, "homes": homes, "yaws": yaws})


## POL2: a scattered patrol's look at `tt` s: its raiders turn from the roar and run (bobbing), shrink away at the
## end of FLEE_S and are gone; after REFORM_S they stand at their post again (unless the run is over: then at once).
func _animate_patrol(t: Dictionary, tt: float, delta: float) -> void:
	var figs: Array = t.figures
	var dir: Vector3 = t.dir
	var local_dir := (global_transform.basis.inverse() * dir)
	local_dir.y = 0.0
	local_dir = local_dir.normalized() if local_dir.length() > 0.01 else Vector3.RIGHT
	if tt < FLEE_S:
		for i in figs.size():
			var f := figs[i] as Node3D
			var side := Vector3(-local_dir.z, 0.0, local_dir.x) * (float(i) - 1.0) * 0.35
			f.position += (local_dir + side).normalized() * 5.5 * delta
			f.position.y = absf(sin(tt * 14.0 + i)) * 0.18
			f.rotation.y = atan2(-local_dir.x, -local_dir.z)
			var fade := clampf((FLEE_S - tt) / 0.4, 0.0, 1.0)
			f.scale = Vector3.ONE * prop_scale * maxf(fade, 0.02)
	elif tt < FLEE_S + REFORM_S and running:
		for f: Node3D in figs:
			f.visible = false
	else:
		_stand(t)


## LATE2: the people drawn as crowd instances - a late Roar Rout's raiders (hold at their post, flee while they run),
## Wagon Carry's merchants (watching; a hop of joy as each wagon is set down). Only while something moves or after a
## change, and never while he is far.
func _draw_folk() -> void:
	if not _folk.drawing() or not _props_built:
		return
	var moving := running or _cheer_t > 0.0
	for t: Dictionary in _targets:
		moving = moving or int(t.state) != 0
	if not moving and not _folk_dirty:
		return
	_folk_dirty = moving
	_folk.begin()
	if kind == "roar":
		for ti in _targets.size():
			var t: Dictionary = _targets[ti]
			var pose := "flee" if int(t.state) != 0 else "hold"
			var figs: Array = t.figures
			for j in figs.size():
				var f := figs[j] as Node3D
				if not f.visible or f.scale.x < 0.05:
					continue
				var g := f.global_transform
				_folk.add("person_role.soldier", pose, Transform3D(g.basis.orthonormalized(), g.origin), ti * 3 + j,
					1.8 * f.scale.x / maxf(prop_scale, 0.01), "default", ["spear"] if pose == "hold" else [])
	elif kind == "wagons":
		var p := GameSession.player()
		for i in _merchants.size():
			var at := global_transform * (_merchants[i] as Vector3)
			at.y = _merchant_y[i] if i < _merchant_y.size() else at.y
			var face := global_position if p == null or not is_instance_valid(p) else p.global_position
			var to := face - at
			to.y = 0.0
			var yaw := atan2(-to.x, -to.z) if to.length() > 0.1 else 0.0
			var hop := absf(sin(_t * 9.0 + i)) * 0.45 if _cheer_t > 0.0 else 0.0
			_folk.add("person_role.villager", "brace" if hop > 0.2 else "hold",
				Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, hop, 0)), 3 + i * 5, 1.8, "brannock")
	_folk.commit()


## LATE2: Wagon Carry's wagons at their spots by the stone, the gold ring on the far side (shown while it runs) with its
## "Set the wagon down here", each wagon's "Lift the wagon", and four merchants (two by the wagons, two at the ring).
func _build_wagons() -> void:
	PlayerHaul.load_makers[WAGON_LOAD] = GiantFeat.carried_wagon
	var cloths := [RoadKit.CANVAS, Color(0.72, 0.6, 0.42), Color(0.58, 0.64, 0.52)]
	for i in WAGON_SPOTS.size():
		var home: Vector3 = (WAGON_SPOTS[i] as Vector3) * lay()
		var n := Node3D.new()
		n.name = "Wagon%d" % i
		n.position = home
		n.rotation.y = 0.3 * float(i - 1)
		_props.add_child(n)
		var pivot := Node3D.new()
		pivot.name = "Pivot"
		n.add_child(pivot)
		RoadKit.build_nodes(pivot, RoadKit.wagon(cloths[i % cloths.size()]))
		var h := WagonHandle.new()
		h.feat = self
		h.index = i
		h.interact_id = "feat.%s.wagon%d" % [site_id, i]
		h.position = Vector3(0, 1.5, 0)
		n.add_child(h)
		_handles.append(h)
		_targets.append({"node": n, "pivot": pivot, "at": home, "home": home, "yaw": n.rotation.y, "r": 3.0, "h": 3.4,
			"state": 0, "t": 0.0, "dir": Vector3.RIGHT, "body": null})
	_ring = Node3D.new()
	_ring.name = "Ring"
	_ring.position = _drop_local
	_props.add_child(_ring)
	_ring_laid = false
	var band := _mesh(_ring, ring_band_mesh(PackedFloat32Array(), DROP_R - RING_BAND_M, DROP_R, RING_LIFT_M),
		Vector3.ZERO, Vector3.ONE, _mat(GOLD, true))
	band.name = "Band"
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in 4:
		var a := TAU * c / 4.0 + PI * 0.25
		var post := Node3D.new()   # FIX2: each post on the ground at its own foot (_conform_ring)
		post.name = "Post%d" % c
		post.position = Vector3(cos(a), 0.0, sin(a)) * (DROP_R + 0.6)
		_ring.add_child(post)
		_mesh(post, _cyl(0.12, 6.0 + POST_SINK_M, 0.14), Vector3(0, 3.0 + POST_SINK_M * 0.5, 0), Vector3.ONE,
			_mat(Color(0.35, 0.25, 0.15)))
		_mesh(post, _box(Vector3(0.06, 1.0, 1.4)), Vector3(0, 5.4 + POST_SINK_M, 0.72), Vector3.ONE,
			_mat(Color(0.85, 0.62, 0.18)))
	var dh := DropHandle.new()
	dh.feat = self
	dh.interact_id = "feat.%s.drop" % site_id
	_ring.add_child(dh)
	_handles.append(dh)
	_ring.visible = false
	_merchants = [Vector3(-3.5, 0, 1.5) * lay(), Vector3(3.0, 0, 2.5) * lay(), _drop_local + Vector3(-DROP_R - 3.0, 0, 0),
		_drop_local + Vector3(DROP_R + 3.0, 0, 2.0)]
	_merchant_y.clear()
	if _folk == null:
		_folk = FolkBatch.new()
		_folk.name = "Merchants"
		add_child(_folk)
	_folk_dirty = true


## LATE2: the wagon in the giant's arms (PlayerHaul.load_makers): the wagon at its own size, its length across his
## arms, its middle at the hold.
static func carried_wagon() -> Node3D:
	var root := Node3D.new()
	var pivot := Node3D.new()
	pivot.rotation.y = PI * 0.5
	pivot.position = Vector3(0, -1.7, 0)
	root.add_child(pivot)
	RoadKit.build_nodes(pivot, RoadKit.wagon())
	return root


func _source() -> String:
	return "feat." + site_id


## LATE2: true while wagon `i` waits at its spot.
func wagon_waiting(i: int) -> bool:
	return i >= 0 and i < _targets.size() and int((_targets[i] as Dictionary).state) == 0


## LATE2: E at wagon `i` - he lifts it in both arms (PlayerHaul.take_up). True when he did.
func lift(i: int, p: GiantPlayer) -> bool:
	if not running or kind != "wagons" or p == null or p.haul == null or p.haul.is_carrying() or not wagon_waiting(i):
		return false
	if not p.haul.take_up(WAGON_LOAD, _source(), "wagon"):
		return false
	p.haul.drop_text = "You set the wagon down. Carry it to the gold ring!"
	var t: Dictionary = _targets[i]
	t.state = 2
	(t.node as Node3D).visible = false
	_carried = i
	DustBurst.puff(self, (t.node as Node3D).global_position, 3.0, 10, 3.0)
	Audio.play("sfx.break.wood.small", (t.node as Node3D).global_position, {"reason": "feat"})
	return true


## LATE2: true when he carries one of this feat's wagons now.
func carrying(p: GiantPlayer) -> bool:
	return _carried >= 0 and p != null and p.haul != null and p.haul.load_id == WAGON_LOAD and p.haul.source_id == _source()


## LATE2: E in the gold ring - the wagon in his arms is set down there (counted). True when it was.
func set_down(p: GiantPlayer) -> bool:
	if not running or not carrying(p):
		return false
	var i := _carried
	_carried = -1
	p.haul.put_back("delivered")
	var t: Dictionary = _targets[i]
	t.state = 1
	var n := t.node as Node3D
	var slots := [Vector3(-5.0, 0, 2.5), Vector3(0.0, 0, -4.5), Vector3(5.0, 0, 2.5)]
	n.position = _drop_local + (slots[i % slots.size()] as Vector3)
	n.rotation = Vector3(0, 0.4 * float(i - 1), 0)
	n.visible = true
	if _grounded:
		_ground_target(t)
	score += 1.0
	_cheer_t = 2.5
	DustBurst.puff(self, n.global_position, 3.5, 12, 3.0)
	Audio.play("sfx.voice.crowd.cheer", n.global_position, {"reason": "feat"})
	if pieces_left() == 0:
		finish(true)
	return true


## LATE2: a wagon he carried and put down elsewhere (or lost: a stagger, a travel) goes back to the others.
func _on_haul_changed(_tick: int, load_id: String, carrying_now: bool) -> void:
	if carrying_now or load_id != WAGON_LOAD or _carried < 0:
		return
	var t: Dictionary = _targets[_carried]
	_carried = -1
	_stand(t)
	DustBurst.puff(self, (t.node as Node3D).global_position, 3.0, 10, 3.0)


## LATE2: the run ends with a wagon in his arms: it goes back with the others.
func _drop_carried(p: GiantPlayer) -> void:
	if kind == "wagons" and carrying(p):
		p.haul.put_back("interrupted")
	elif kind == "wagons" and _carried >= 0:
		_stand(_targets[_carried])
		_carried = -1


## LATE2: the ring shows while the feat runs, gently pulsing; the merchants' joy fades.
func _animate_ring() -> void:
	if _ring == null:
		return
	if _ring.visible != running:
		_ring.visible = running
		_folk_dirty = true
	if running:
		var band := _ring.get_node_or_null("Band") as Node3D
		if band != null:
			var k := 1.0 + 0.03 * sin(_t * 4.0)
			band.scale = Vector3(k, 1.0, k)   # (FIX2: the band lies on the ground; only its width breathes)
	if _cheer_t > 0.0:
		_cheer_t = maxf(0.0, _cheer_t - get_physics_process_delta_time())
		if _cheer_t == 0.0:
			_folk_dirty = true
	if _merchant_y.size() != _merchants.size() and _grounded:
		_merchant_y.clear()
		var w := get_parent() as WorldRoot
		for m: Vector3 in _merchants:
			var at := global_transform * m
			var y := w.height_at(at) if w != null else NAN
			_merchant_y.append(at.y if is_nan(y) else y)
		_folk_dirty = true


## LATE2: "Lift the wagon" (one a wagon, while Wagon Carry runs and his arms are free).
class WagonHandle extends Interactable:
	var feat: GiantFeat = null
	var index := 0

	func _init() -> void:
		priority = 6
		radius_m = 5.0

	func offered(player: GiantPlayer) -> bool:
		return feat != null and feat.running and feat.wagon_waiting(index) and player != null and player.haul != null \
			and not player.haul.is_carrying()

	func facing_free(_player: GiantPlayer) -> bool:
		return true

	func prompt_text(_player: GiantPlayer) -> String:
		return "Lift the wagon"

	func interact(player: GiantPlayer) -> void:
		feat.lift(index, player)


## LATE2: "Set the wagon down here" (the gold ring, while he carries one of its feat's wagons).
class DropHandle extends Interactable:
	var feat: GiantFeat = null

	func _init() -> void:
		priority = 5
		radius_m = GiantFeat.DROP_R

	func offered(player: GiantPlayer) -> bool:
		return feat != null and feat.running and feat.carrying(player)

	func facing_free(_player: GiantPlayer) -> bool:
		return true

	func prompt_text(_player: GiantPlayer) -> String:
		return "Set the wagon down here"

	func interact(player: GiantPlayer) -> void:
		feat.set_down(player)


## A plain material of colour `c` (LATE2: shared by every feat - one material a colour, not one a shape).
static func _mat(c: Color, glow := false) -> StandardMaterial3D:
	var key := "%s|%s" % [c.to_html(), glow]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	_mats[key] = m
	m.albedo_color = c
	m.roughness = 0.92
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.6
		m.metallic = 0.6
		m.roughness = 0.4
	return m


static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func _cyl(top: float, h: float, bottom: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 10
	m.rings = 1
	return m


static func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, scl: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi
