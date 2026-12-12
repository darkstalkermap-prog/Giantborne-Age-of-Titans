class_name TitanSalvage
extends Node
## C5 (docs/systems/C5.md): a fallen titan's remains are a repeatable source of his materials. The runtime node
## "TitanSalvage" (LevelRoot.RUNTIME_NODES, both campaign levels) sets a TitanRemains down where each defeated titan
## of this level was fought (his boss encounter's centre, on the ground) - a heap that glints while there is
## something to take - and the giant harvests it with E ("[E] Harvest Stoneback's remains"): his roster `salvage`
## (his slabs, bark, ice... never his heart: that one is his alone), once every EVERY_S of play time
## (WanderDirector.clock_s) at most.
## The clock starts when this node first sees him fallen (his own loot was just taken), so the first harvest comes
## EVERY_S later; until then, and after each harvest, the heap's prompt, the map and the mini-map say when it will be
## ready again ("Ready again in about 4 minutes"). The first time some remains are ready while the giant is within
## NOTICE_M of them, the flag NOTICED_FLAG is set: the one-time tip tutorial.titan_remains. Flags (saved with the
## world's): salvage.<titan short>.last_s - the play time of the last harvest (or of the clock's start).
## site(t), left_s(t, at_s), take(t, at_s) and harvest(t, at_s) are pure enough for tests (no player needed).

const CHECK_EVERY_TICKS := 30
const HOOK_ORDER := 165
const EVERY_S := 300.0
const NOTICE_M := 250.0
const NOTICED_FLAG := "salvage.noticed"
const GROUP := "titan_salvage"

var level_id := ""
## Every harvest made while this node was there: [{"tick", "titan", "items"}] (tests, tools).
var log: Array = []
## titan id -> its TitanRemains on this level.
var remains: Dictionary = {}
## titan id -> site(t), for check() (every encounter record walked once per titan, not twice a second; forgotten
## when the data reloads).
var _sites: Dictionary = {}


func _ready() -> void:
	add_to_group(GROUP)
	if level_id == "":
		var root := get_parent() as LevelRoot
		level_id = root.level_id if root != null else GameSession.current_level_id()
	Sim.add_hook(Sim.Hook.POST_RESOLVE, self, _on_tick, HOOK_ORDER)
	GameData.reloaded.connect(_forget_sites)


func _exit_tree() -> void:
	Sim.remove_hooks(self)


func _forget_sites() -> void:
	_sites.clear()


static func last_flag(titan_id: String) -> String:
	return "salvage.%s.last_s" % titan_id.get_slice(".", 1)


## Where titan `t`'s remains lie: {"level", "at": Vector3 (level space)} - his boss encounter's centre ({} when none).
## PERF6: kept per boss list for this data revision (it walks every encounter's spawns; the HUD asks every half
## second for every fallen titan). Read it, do not change it.
static func site(t: Dictionary) -> Dictionary:
	if _site_memo_rev != GameData.revision:
		_site_memo.clear()
		_site_memo_rev = GameData.revision
	var ids: Array = t.get("boss_ids", [])
	var key := str(ids)
	if _site_memo.has(key):
		return _site_memo[key]
	var out := {}
	for rec: Dictionary in GameData.records_of_type("encounter"):
		for sp: Variant in rec.get("spawns", []):
			if typeof(sp) == TYPE_DICTIONARY and ids.has(str(sp.get("entity_id", ""))):
				var c: Variant = rec.get("center_m")
				if typeof(c) == TYPE_ARRAY and (c as Array).size() == 3:
					out = {"level": str(rec.get("level", "")), "at": Vector3(float(c[0]), float(c[1]), float(c[2]))}
					break
		if not out.is_empty():
			break
	_site_memo[key] = out
	return out


## boss ids (as text) -> site() for GameData revision _site_memo_rev.
static var _site_memo := {}
static var _site_memo_rev := -1


## How long until titan `t`'s remains can be harvested at play time `at_s`: 0 when they can; EVERY_S while the clock
## has not started (it starts when they are first seen, after his fall); INF when he has not fallen or leaves nothing.
static func left_s(t: Dictionary, at_s: float) -> float:
	if not CraftGuide.is_defeated(t) or (t.get("salvage", []) as Array).is_empty():
		return INF
	var last: Variant = WorldState.get_flag(last_flag(str(t.get("id", ""))), null)
	if not SchemaUtil.is_number(last):
		return EVERY_S
	return maxf(0.0, float(last) + EVERY_S - at_s)


## Starts titan `t`'s clock at `at_s` when it has not started (he has fallen). True when it started now.
static func start_clock(t: Dictionary, at_s: float) -> bool:
	if not CraftGuide.is_defeated(t):
		return false
	var key := last_flag(str(t.get("id", "")))
	if SchemaUtil.is_number(WorldState.get_flag(key, null)):
		return false
	WorldState.set_flag(key, at_s)
	return true


## One taking of titan `t`'s remains at play time `at_s`: [] when he has not fallen, has no salvage, the clock was not
## started (it starts now) or EVERY_S has not passed; else his salvage, given to the inventory.
static func take(t: Dictionary, at_s: float) -> Array:
	if not CraftGuide.is_defeated(t) or (t.get("salvage", []) as Array).is_empty():
		return []
	if start_clock(t, at_s) or left_s(t, at_s) > 0.0:
		return []
	WorldState.set_flag(last_flag(str(t.get("id", ""))), at_s)
	var drops: Array = []
	for g: Variant in t.get("salvage", []):
		if typeof(g) == TYPE_DICTIONARY:
			drops.append({"item": str(g.get("item", "")), "count": int(g.get("count", 1))})
	Loot.give("salvage:" + str(t.get("id", "")), drops, "player")
	return drops


## The giant harvests titan `t`'s remains (TitanRemains' E): take(), and the HUD says so ("You harvest Stoneback's
## remains.") or says when they will be ready.
static func harvest(t: Dictionary, at_s: float) -> Array:
	var drops := take(t, at_s)
	if drops.is_empty():
		var left := left_s(t, at_s)
		if is_finite(left):
			Events.hud_message.emit(CraftMarks.ready_text(left) + ".", "warn")
		return drops
	Events.hud_message.emit("You harvest %s's remains." % TextUtil.mid_sentence(str(t.get("display_name", ""))),
		"good")
	var node := _instance()
	if node != null:
		node.log.append({"tick": Sim.tick, "titan": str(t.get("id", "")), "items": drops})
	return drops


static func _instance() -> TitanSalvage:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.get_first_node_in_group(GROUP) as TitanSalvage


func _on_tick(tick: int) -> void:
	if tick % CHECK_EVERY_TICKS != 0 or not is_inside_tree():
		return
	var root := get_parent() as Node3D
	var p := GameSession.player()
	var pos := Vector3.INF
	if p != null and is_instance_valid(p) and p.is_inside_tree():
		pos = p.global_position - (root.global_position if root != null else Vector3.ZERO)
	check(pos, WanderDirector.clock_s())


## One check at play time `at_s` with the giant at `pos` (level space; Vector3.INF = none): every fallen titan of this
## level has his clock started and his remains set down; ready remains near the giant set NOTICED_FLAG once.
func check(pos: Vector3, at_s: float) -> void:
	for t: Dictionary in CraftGuide.roster():
		if not CraftGuide.is_defeated(t) or (t.get("salvage", []) as Array).is_empty():
			continue
		var id := str(t.get("id", ""))
		if not _sites.has(id):
			_sites[id] = site(t)
		var s: Dictionary = _sites[id]
		if s.is_empty() or str(s.level) != level_id:
			continue
		start_clock(t, at_s)
		var r := _remains_of(t, s.at)
		if r != null:
			r.refresh()
		if left_s(t, at_s) <= 0.0 and pos.is_finite():
			var at: Vector3 = s.at
			if Vector2(pos.x - at.x, pos.z - at.z).length() <= NOTICE_M:
				WorldState.try_set_flag(NOTICED_FLAG, true)


## Titan `t`'s TitanRemains (made and set on the ground at `at`, level space, the first time).
func _remains_of(t: Dictionary, at: Vector3) -> TitanRemains:
	var id := str(t.id)
	var v: Variant = remains.get(id)
	var r: TitanRemains = v if is_instance_valid(v) else null
	var root := get_parent() as Node3D
	if r == null:
		if root == null:
			return null
		r = TitanRemains.new()
		r.name = "Remains_" + id.get_slice(".", 1)
		r.titan_id = id
		r.position = at
		r.set_meta("grounded", false)
		root.add_child(r)
		remains[id] = r
	if not bool(r.get_meta("grounded", false)) and root != null and root.has_method("height_at"):
		var h: float = root.call("height_at", root.global_position + at)
		if is_finite(h):
			r.position.y = h - root.global_position.y
			r.set_meta("grounded", true)
	return r
