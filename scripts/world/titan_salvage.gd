class_name TitanSalvage
extends Node
## C5 (docs/systems/C5.md): a fallen titan's remains are a repeatable source of his materials. The runtime node
## "TitanSalvage" (LevelRoot.RUNTIME_NODES, both campaign levels) checks every CHECK_EVERY_TICKS ticks whether the
## giant stands within RADIUS_M of the place a defeated titan was fought (his boss encounter's centre, on this level);
## once EVERY_S of play time (WanderDirector.clock_s) has passed since the last time, it gives his roster `salvage`
## (his slabs, bark, ice... never his heart: that one is his alone) and says so on the HUD.
## The clock starts the first time the giant comes by after the titan fell (that visit gives nothing: his own loot was
## just taken), so a titan's remains pay once every EVERY_S at most. Flags (saved with the world's):
## salvage.<titan short>.last_s - the play time of the last picking-over.
## site(t) and take(t, at_s) are pure enough for tests (no player needed).

const CHECK_EVERY_TICKS := 30
const HOOK_ORDER := 165
const RADIUS_M := 90.0
const EVERY_S := 300.0

var level_id := ""
## Every picking-over this node made: [{"tick", "titan", "items"}] (tests, tools).
var log: Array = []


func _ready() -> void:
	if level_id == "":
		var root := get_parent() as LevelRoot
		level_id = root.level_id if root != null else GameSession.current_level_id()
	Sim.add_hook(Sim.Hook.POST_RESOLVE, self, _on_tick, HOOK_ORDER)


func _exit_tree() -> void:
	Sim.remove_hooks(self)


static func last_flag(titan_id: String) -> String:
	return "salvage.%s.last_s" % titan_id.get_slice(".", 1)


## Where titan `t`'s remains lie: {"level", "at": Vector3 (level space)} - his boss encounter's centre ({} when none).
static func site(t: Dictionary) -> Dictionary:
	var ids: Array = t.get("boss_ids", [])
	for rec: Dictionary in GameData.records_of_type("encounter"):
		for sp: Variant in rec.get("spawns", []):
			if typeof(sp) == TYPE_DICTIONARY and ids.has(str(sp.get("entity_id", ""))):
				var c: Variant = rec.get("center_m")
				if typeof(c) == TYPE_ARRAY and (c as Array).size() == 3:
					return {"level": str(rec.get("level", "")), "at": Vector3(float(c[0]), float(c[1]), float(c[2]))}
	return {}


## One picking-over of titan `t`'s remains at play time `at_s`: [] when he has not fallen, has no salvage, the clock
## was not started (it starts now) or EVERY_S has not passed; else his salvage, given to the inventory and announced.
static func take(t: Dictionary, at_s: float) -> Array:
	if not CraftGuide.is_defeated(t) or (t.get("salvage", []) as Array).is_empty():
		return []
	var key := last_flag(str(t.get("id", "")))
	var last: Variant = WorldState.get_flag(key, null)
	if not SchemaUtil.is_number(last):
		WorldState.set_flag(key, at_s)
		return []
	if at_s - float(last) < EVERY_S:
		return []
	WorldState.set_flag(key, at_s)
	var drops: Array = []
	for g: Variant in t.get("salvage", []):
		if typeof(g) == TYPE_DICTIONARY:
			drops.append({"item": str(g.get("item", "")), "count": int(g.get("count", 1))})
	Loot.give("salvage:" + str(t.get("id", "")), drops, "player")
	Events.hud_message.emit("You pick over %s's remains." % TextUtil.mid_sentence(str(t.get("display_name", ""))),
		"good")
	return drops


func _on_tick(tick: int) -> void:
	if tick % CHECK_EVERY_TICKS != 0 or not is_inside_tree():
		return
	var p := GameSession.player()
	if p == null or not is_instance_valid(p) or not p.is_inside_tree() or p.entity == null or not p.entity.is_alive():
		return
	var root := get_parent() as Node3D
	var pos := p.global_position - (root.global_position if root != null else Vector3.ZERO)
	check(pos, WanderDirector.clock_s(), tick)


## One check at `pos` (level space) at play time `at_s`.
func check(pos: Vector3, at_s: float, tick: int = Sim.tick) -> void:
	for t: Dictionary in CraftGuide.roster():
		if not CraftGuide.is_defeated(t):
			continue
		var s := site(t)
		if s.is_empty() or str(s.level) != level_id:
			continue
		var d := Vector2(pos.x - (s.at as Vector3).x, pos.z - (s.at as Vector3).z).length()
		if d > RADIUS_M:
			continue
		var drops := take(t, at_s)
		if not drops.is_empty():
			log.append({"tick": tick, "titan": str(t.id), "items": drops})
