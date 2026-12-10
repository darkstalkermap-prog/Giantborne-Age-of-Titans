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
]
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

@export var site_id := ""
@export var kind := "camp"
@export var display_name := ""
@export var prop_scale := 1.0
@export var yaw_deg := 0.0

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


func _init() -> void:
	priority = 60
	radius_m = 7.0


func _ready() -> void:
	add_to_group(GROUP)
	if interact_id == "":
		interact_id = "feat." + site_id
	rotation.y = deg_to_rad(yaw_deg)
	_build()
	_connect()
	_apply_shown()


func _exit_tree() -> void:
	if active == self:
		active = null
	_disconnect()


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
		f.name = "Feat_" + f.site_id.validate_node_name().replace(".", "_")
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
		if f == null or not f.is_inside_tree() or f.running or f.is_queued_for_deletion():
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


## POL2: the Camp Stomp tier (CAMP_TIERS index) of a giant of `stage`.
static func camp_tier_for(stage: int) -> int:
	var t := 0
	for i in CAMP_TIERS.size():
		if stage >= int((CAMP_TIERS[i] as Dictionary).stage):
			t = i
	return t


## POL2: the best flag's id of site `id` of kind `k` for a giant of `stage`: Camp Stomp keeps a best per tier (the
## small camp's is the site's own, as FEATS1 kept it); the other kinds one.
static func best_key(id: String, k: String, stage: int) -> String:
	if k == "camp":
		var t := camp_tier_for(stage)
		if t > 0:
			return "%s.t%d" % [id, t + 1]
	return id


## POL2: the best of site `id` (kind `k`) for a giant of `stage` (-1 when never finished).
static func best_for(id: String, k: String, stage: int, flags: Dictionary) -> float:
	return best_of(best_key(id, k, stage), flags)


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
	return shown() and not running and player != null and not bot_run() and not _bot_assisted(player)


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
	if stage < int(rec.get("stage", 1)):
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
	if kind == "camp":   # POL2: the camp of the giant's size
		_build_camp_for(camp_tier_for(_stage(player)))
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


## POL2: Camp Stomp's par for the camp built now (s; 0 for the other kinds).
func par_s() -> float:
	return float((CAMP_TIERS[camp_tier] as Dictionary).par_s) if kind == "camp" else 0.0


## Seconds since the run began.
func elapsed() -> float:
	return float(Sim.tick - _start_tick) / Sim.TICK_RATE if running else 0.0


## The camp's pieces still standing / all of them (Camp Stomp); the towers standing (Boulder Toss).
func pieces_left() -> int:
	var n := 0
	for t: Dictionary in _targets:
		if int(t.state) == 0:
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
	var counted := done and (kind != "camp" or pieces_left() == 0)
	var s := score if kind != "camp" else took
	if kind != "camp":
		counted = counted and s > 0.0
	var key := best_key(site_id, kind, _stage(p)) if kind != "camp" else (site_id if camp_tier == 0 else "%s.t%d" % [
		site_id, camp_tier + 1])
	var best := best_of(key, WorldState.flags)
	var new_best := counted and beats(kind, s, best)
	var reward := {"xp": 0, "items": {}}
	var under_par := counted and kind == "camp" and s <= par_s()
	if counted:
		reward = reward_for(kind, _stage(p), new_best)
		if under_par:   # POL2: the camp smashed within its par
			reward.xp = int(round(int(reward.xp) * PAR_XP_MULT))
		if new_best:
			WorldState.set_flag(FLAG_PREFIX + key, snappedf(s, 0.1) if kind == "camp" else int(s))
		if int(reward.xp) > 0:
			Events.xp_award_requested.emit(int(reward.xp), "feat")
		for item: String in reward.items:
			WorldState.add_item(item, int(reward.items[item]), "feat")
	elif kind == "camp" and done and pieces_left() < pieces_total():
		reward = {"xp": int(reward_for(kind, _stage(p), false).xp / 2), "items": {}}
		Events.xp_award_requested.emit(int(reward.xp), "feat")
	var r := {"id": site_id, "kind": kind, "title": title_of(kind), "name": display_name, "counted": counted,
		"score": s, "score_text": score_text(kind, s) if counted else "", "best": best_of(key, WorldState.flags),
		"new_best": new_best, "xp": int(reward.xp), "items": reward.items, "why": why,
		"smashed": pieces_total() - pieces_left(), "total": pieces_total(), "par_s": par_s(), "under_par": under_par}
	if kind == "trees" and p != null and p.trees != null:   # POL2: the wood stands again for the next try
		p.trees.hasten(global_position, AREA_M, COOLDOWN_S)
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


func _disconnect() -> void:
	for pair: Array in [[Events.projectile_spawned, _on_projectile_spawned],
			[Events.projectile_impact, _on_projectile_impact], [Events.area_pulse, _on_area_pulse],
			[Events.ability_started, _on_ability_started], [Events.tree_felled, _on_tree_felled],
			[Events.giant_landed, _on_giant_landed], [Events.ability_effect, _on_ability_effect]]:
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
	if _flat(at, global_position) <= AREA_M:
		score += 1.0


func _physics_process(delta: float) -> void:
	_t += delta
	if not _grounded and Engine.get_physics_frames() % 15 == 0:
		_ground()
	if Engine.get_physics_frames() % 30 == 0:
		_apply_shown()
		if kind == "camp" and not running:   # POL2: the camp of the size of the giant who comes near
			var near_p := GameSession.player()
			if near_p != null and is_instance_valid(near_p) and _flat(near_p.global_position, global_position) <= NEAR_M:
				_build_camp_for(camp_tier_for(_stage(near_p)))
	_animate(delta)
	if not running:
		return
	var p := GameSession.player()
	if p == null or not is_instance_valid(p) or not p.is_inside_tree() or not shown() \
			or (p.entity != null and not p.entity.is_alive()):
		finish(false, "left")
		return
	if _flat(p.global_position, global_position) > LEAVE_M:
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
	if kind == "trees" or kind == "roar":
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
	t.state = 0
	t.t = 0.0
	var pivot := t.pivot as Node3D
	pivot.basis = Basis.IDENTITY
	pivot.position = Vector3.ZERO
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
	var on := shown()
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
		var n := t.node as Node3D
		if w != null:
			var gy := w.height_at(position + basis * (t.at as Vector3))
			if not is_nan(gy):
				n.position.y = (gy - position.y) / maxf(scale.y, 0.001)
		else:
			_ray_ground(n)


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
	match kind:
		"boulders":
			_build_towers()
		"camp":
			_build_camp_for(0)
		"roar":
			_build_patrols()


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
		var at := Vector3(sin(o.x) * o.y, 0.0, -cos(o.x) * o.y) * prop_scale
		var n := Node3D.new()
		n.name = "Tower%d" % i
		n.position = at
		add_child(n)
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
	fire.position = Vector3(0.5, 0, -10.0) * k
	add_child(fire)
	_camp_nodes.append(fire)
	for i in 6:
		var a := TAU * i / 6.0
		_mesh(fire, _box(Vector3(0.45, 0.3, 0.45) * k), Vector3(cos(a), 0.15, sin(a)) * k, Vector3.ONE, _mat(STONE_DARK))
	for i in pieces.size():
		var pc: Array = pieces[i]
		var n := Node3D.new()
		n.name = "Piece%d" % i
		n.position = (pc[1] as Vector3) * k
		n.rotation.y = float(pc[2])
		add_child(n)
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
## head in a cap, a spear; a red sash on the leader).
func _build_patrols() -> void:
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
		n.position = Vector3(sin(o.x) * o.y, 0.0, -cos(o.x) * o.y) * k
		add_child(n)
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


static func _mat(c: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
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
