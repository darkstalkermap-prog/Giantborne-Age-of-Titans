class_name RoadLife
extends Node3D
## LATE2 (docs/systems/LATE2.md; the mid-game audit's decision D: "late regions have little small life to show his
## size"): life on the roads north of the rim - merchants' caravans with oxen and guards, shepherds with their flocks,
## the herders' huts, the Hearth's watch posts and raiders' camps - things of a man's size that show how big the god-sent
## giant has grown, and give him something to do.
##
## One node a level (place(), from GameSession.on_level_ready, as the feats' stones). Its SITES are data: a site is
## built only while the giant is within BUILD_M of it (its caravan's lead, for a caravan) and freed beyond FREE_M; the
## folk move and react only within ACTIVE_M; beyond that nothing of it runs. Everything is drawn in a handful of draw
## calls, however many sites are built: the wagons, oxen, huts, tents and posts as MultiMesh instances of RoadKit's
## shapes (STATIC sets rebuilt only when a site is built, freed or changes; MOVING sets - the caravans - refilled while
## one moves), the people as crowd instances (FolkBatch). Nothing is solid, nothing is an actor and nothing is saved;
## the sheep are HUNT1's flock (FoodSource: they scatter, bleat and can be eaten as everywhere).
##
## How the folk meet him (the people are friendly; Settings decide how):
##   * they notice him within NOTICE_M + NOTICE_PER_M x his height: they stop, turn to him and lean back to look up;
##     some point (their arms out);
##   * "Gentle with townsfolk" on (the default): within CHEER_K of that they cheer the giant the gods sent (a hop, arms
##     up), and one who would be under his feet steps aside (CrushRules.aside_point); a caravan halts while he is near;
##   * off (trample): they run from him and come back once he has gone; one under his foot is squashed when his feet
##     crush (CrushRules.footfalls_on), and gone: FIX2 - he stays gone for GONE_S of play here (gone), however often
##     the site is built again, so the road keeps the mark of his feet a long while;
##   * a line on the HUD says it once a visit ("The merchants cheer for you!").
## Raiders' camps are placed encounters (data/world/encounter_hoarfell_*_raiders.json: real raiders who fight) whose
## tents, fire and racks are drawn here; once cleared (EncounterDirector's flag) the camp lies burnt, a small reward is
## given once (CAMP_REWARD, flag road.<site>.rewarded) and the road it watched gets its caravan (a site's `requires`).
## The herders' huts by the crossroads cower while the raiders there stand, and cheer once they are gone.
## Settings: "road_life" (on) shows the friendly life; off, only the raiders' camps are drawn.

const GROUP := &"road_life"
const SETTING := "road_life"
const BUILD_M := 330.0
const FREE_M := 450.0
const ACTIVE_M := 270.0
const CHECK_FRAMES := 15
## The folk notice him within NOTICE_M + NOTICE_PER_M x his height (m); they cheer (or run) within CHEER_K of that.
const NOTICE_M := 30.0
const NOTICE_PER_M := 3.5
const CHEER_K := 0.7
## They walk, run and step aside at these speeds; a caravan rolls at CARAVAN_MPS, its units UNIT_GAP_M apart.
const WALK_MPS := 1.3
const RUN_MPS := 4.2
const CARAVAN_MPS := 1.5
const UNIT_GAP_M := 15.0
const ASIDE_PAD_M := 2.5
## A runner goes at most RUN_MAX_M from home; once he is gone CALM_S they come back.
const RUN_MAX_M := 45.0
const CALM_S := 3.0
const SQUASH_S := 3.0
## FIX2: a squashed person stays gone this long (s of play in a level with road life: RoadLife's own clock, clock_s), then
## his site has him again the next time it is built. Kept for the game's run (not saved: a game started again has them
## all back).
const GONE_S := 1500.0
## The reward for clearing a raiders' camp: XP (base + per stage) and materials, once.
const CAMP_REWARD := {"xp": 80, "xp_per_stage": 20, "items": {"item.iron_ingot": 2, "item.hide": 2, "item.wood_scrap": 1}}
const REWARD_PREFIX := "road."

## The folk going about their day and the caravans move every CALM_EVERY frames (see _update_site).
const CALM_EVERY := 4
const MOVED_FOLK := 1
const MOVED_WAGONS := 2

enum S { CALM, LOOK, CHEER, FLEE, ASIDE, SQUASHED, GONE, AFRAID }

## The sites: level -> [{id, kind (caravan | shepherd | huts | watch | raiders), name, at (x, z) or route [[x, z]...]
## (a caravan), yaw (deg), requires (flags that must be truthy), encounter (a raiders' camp's), threat (the huts'
## raiders' encounter), units (a caravan's wagons)}].
const SITES := {
	"level.world": [
		{"id": "breach_foot_watch", "kind": "watch", "name": "The Hearth's watch at the Breach's foot",
			"at": Vector2(186, -858), "yaw": 200.0},
		{"id": "breach_top_watch", "kind": "watch", "name": "The Hearth's watch at the Breach-top",
			"at": Vector2(193, -1258), "yaw": 150.0},
		{"id": "hearth_raiders", "kind": "raiders", "name": "The raiders by the Hearth path",
			"at": Vector2(-20, -1240), "yaw": 160.0, "encounter": "encounter.hoarfell_hearth_path_raiders"},
		{"id": "hearth_caravan", "kind": "caravan", "name": "Traders on the Hearth path", "units": 2,
			"route": [Vector2(100, -1292), Vector2(-60, -1284), Vector2(-178, -1275)],
			"requires": ["encounter.hoarfell_hearth_path_raiders.cleared"]},
		{"id": "hearth_shepherd", "kind": "shepherd", "name": "A shepherd on the Hearth meadows",
			"at": Vector2(-320, -1245), "yaw": 0.0},
		# FIX2: the huts stood inside the foot of the chain anchor on the grazing (world.hoarfell.chain_anchor_3, 176,
		# -1530: a story landmark, which stays) and the flock grazed against it; both moved clear of it - the huts east,
		# between it and the Watch Path, the flock west on the open level grass
		{"id": "grazing_shepherd", "kind": "shepherd", "name": "Brann's flock on the high grazing",
			"at": Vector2(104, -1524), "yaw": 90.0},
		{"id": "grazing_huts", "kind": "huts", "name": "The herders' huts on the high grazing",
			"at": Vector2(222, -1522), "yaw": 70.0, "threat": "encounter.hoarfell_crossroads_raiders"},
		{"id": "crossroads_raiders", "kind": "raiders", "name": "The raiders at the crossroads",
			"at": Vector2(266, -1545), "yaw": 250.0, "encounter": "encounter.hoarfell_crossroads_raiders"},
		{"id": "track_caravan", "kind": "caravan", "name": "Traders on the King's Track", "units": 2,
			"route": [Vector2(240, -1578), Vector2(200, -1596), Vector2(110, -1604), Vector2(0, -1596),
				Vector2(-150, -1582), Vector2(-300, -1586)],
			"requires": ["encounter.hoarfell_crossroads_raiders.cleared"]},
		{"id": "horn_watch", "kind": "watch", "name": "The Hearth's watch below the Horns",
			"at": Vector2(-382, -1570), "yaw": 180.0},
		{"id": "ash_raiders", "kind": "raiders", "name": "The raiders on the Ash Road",
			"at": Vector2(430, -1235), "yaw": 0.0, "encounter": "encounter.hoarfell_ash_road_raiders"},
		{"id": "ash_caravan", "kind": "caravan", "name": "Traders on the Ash Road", "units": 1,
			"route": [Vector2(240, -1294), Vector2(290, -1276), Vector2(370, -1276), Vector2(450, -1292),
				Vector2(548, -1290)],
			"requires": ["encounter.hoarfell_ash_road_raiders.cleared", "encounter.hoarfell_warband.cleared"]},
		{"id": "kingsward_shepherd", "kind": "shepherd", "name": "A shepherd in the Kingsward",
			"at": Vector2(-540, -1400), "yaw": 0.0, "requires": ["boss.hollow.defeated"]},
		{"id": "ashfell_shepherd", "kind": "shepherd", "name": "A shepherd back in the Ashfell",
			"at": Vector2(540, -1200), "yaw": 0.0, "requires": ["boss.cinder.defeated"]},
	],
}

## What the HUD says once a visit, by site kind: [cheer, run].
const LINES := {
	"caravan": ["The merchants cheer for you, Giant!", "The merchants run from you!"],
	"shepherd": ["The shepherd waves to you!", "The shepherd runs from you!"],
	"huts": ["The herders cheer for you!", "The herders run from you!"],
	"watch": ["The watchmen hail you, Giant!", "The watchmen take fright!"],
}
const HUTS_SAVED_LINE := "The herders cheer: the raiders are gone!"

## The built sites (id -> their state), the sites' records of this level.
var built := {}
## FIX2: the road life's clock (s of physics time in a level with road life, any level) and the squashed: "<level>:<site>"
## -> {the person's index in his site: clock_s when he may be back}.
static var clock_s := 0.0
static var gone := {}
var sites: Array = []
## The draw calls and instances of the last frame (the frame probe, tests).
var stats := {"static": 0, "moving": 0, "folk": 0}   # (parts, caravan units, people)
var _level_id := ""
var _world: WorldRoot = null
var _frame := 0
var _static_sets := {}   # shape -> MultiMeshInstance3D
## The caravans' units' meshes (a wagon of each hood, a pair of oxen), merged once a process.
static var _units := {}
var _static_dirty := false
var _moving_dirty := false
var _folk_dirty := false
var _folk: FolkBatch = null
var _walk_t := 0.0


## Places the road life of `level` (`level_id`): one node, or none where the level has no sites. Idempotent.
static func place(level: Node, level_id: String) -> RoadLife:
	if level == null or not level.is_inside_tree():
		return null
	for n: Node in level.get_tree().get_nodes_in_group(GROUP):
		n.queue_free()
	if not SITES.has(level_id):
		return null
	var r := RoadLife.new()
	r.name = "RoadLife"
	r._level_id = level_id
	level.add_child(r)
	return r


static func shown() -> bool:
	return not Settings.values.has(SETTING) or bool(Settings.get_value(SETTING))


func _ready() -> void:
	add_to_group(GROUP)
	top_level = true
	global_transform = Transform3D.IDENTITY
	_world = get_parent() as WorldRoot
	if sites.is_empty():
		sites = SITES.get(_level_id, [])
	_folk = FolkBatch.new()
	_folk.name = "Folk"
	add_child(_folk)
	Events.encounter_cleared.connect(_on_encounter_cleared)
	for s: Dictionary in sites:   # a camp cleared before this level loaded (or while it was not listening)
		if str(s.kind) == "raiders" and _camp_cleared(s):
			_reward(s, false)


func _exit_tree() -> void:
	if Events.encounter_cleared.is_connected(_on_encounter_cleared):
		Events.encounter_cleared.disconnect(_on_encounter_cleared)
	for id: String in built.keys():
		_free_site(id)


# --------------------------------------------------------------------------- building near, freeing far

func _physics_process(delta: float) -> void:
	_frame += 1
	_walk_t += delta
	clock_s += delta
	var p := GameSession.player()
	if p == null or not is_instance_valid(p) or not p.is_inside_tree():
		return
	var gpos := p.global_position
	if _frame % CHECK_FRAMES == 1:
		_check_sites(gpos)
	if built.is_empty():
		if _static_dirty or _moving_dirty or _folk_dirty:
			_redraw(0)   # (the last one freed)
		return
	var moved := 0
	for id: String in built:
		var b: Dictionary = built[id]
		if _flat(b.anchor, gpos) <= ACTIVE_M:
			moved |= _update_site(b, p, delta)
	if moved != 0 or _static_dirty or _moving_dirty or _folk_dirty:
		_redraw(moved)


## Builds the sites he has come near (one a check, so a frame never builds two) and frees those he has left.
func _check_sites(gpos: Vector3) -> void:
	var made := false
	for s: Dictionary in sites:
		var id := str(s.id)
		var allowed := allowed(s)
		if built.has(id):
			var b: Dictionary = built[id]
			b["afraid"] = _afraid(b)
			if str(b.kind) == "raiders" and bool(b.get("burnt", false)) != _camp_cleared(s):
				b["stale"] = true   # (cleared: built again burnt now)
			if not allowed or _flat(b.anchor, gpos) > FREE_M or bool(b.get("stale", false)):
				_free_site(id)
			continue
		if made or not allowed:
			continue
		var at := _site_anchor(s)
		if _flat(at, gpos) <= BUILD_M:
			made = _build_site(s)


## True when site `s` may be shown now: the setting (a raiders' camp always: its raiders are there either way) and
## every flag it requires.
static func allowed(s: Dictionary) -> bool:
	if str(s.kind) != "raiders" and not shown():
		return false
	for f: Variant in s.get("requires", []):
		if not Waystone.flag_truthy(WorldState.get_flag(str(f))):
			return false
	return true


## Where site `s` is now (a caravan: where its lead last stood; level space, y 0).
func _site_anchor(s: Dictionary) -> Vector3:
	if str(s.kind) == "caravan":
		var route: Array = s.route
		var keep: Variant = _caravan_s.get(str(s.id))
		var pos := _route_point(route, float(keep[0]) if keep != null else 0.0)
		return Vector3(pos.x, 0.0, pos.y)
	var at: Vector2 = s.at
	return Vector3(at.x, 0.0, at.y)


## A caravan's place on its road is kept while it is freed (id -> [s, dir]): it carries on from there.
var _caravan_s := {}
## True when a ground height asked for was not loaded (a site's build is then put off); the last height found.
var _short := false
var _last_y := 0.0


func _build_site(s: Dictionary) -> bool:
	var at := _site_anchor(s)
	if is_nan(_ground_y(at)):
		return false   # (its ground is not loaded yet: the next check)
	var b := {"id": str(s.id), "kind": str(s.kind), "rec": s, "anchor": at, "static": [], "folk": [], "told": false,
		"calm_t": 0.0, "tick": 0, "nodes": []}
	_short = false
	match str(s.kind):
		"watch":
			_build_watch(b)
		"shepherd":
			_build_shepherd(b)
		"huts":
			_build_huts(b)
		"raiders":
			_build_raiders(b)
		"caravan":
			_build_caravan(b)
	if _short:   # (some of its ground is not loaded yet: built at a later check, whole)
		for n: Variant in b.nodes:
			if is_instance_valid(n):
				(n as Node).queue_free()
		return false
	built[b.id] = b
	_static_dirty = true
	_moving_dirty = true
	_folk_dirty = true
	return true


func _free_site(id: String) -> void:
	var b: Dictionary = built.get(id, {})
	built.erase(id)
	for n: Variant in b.get("nodes", []):
		if is_instance_valid(n):
			(n as Node).queue_free()
	if str(b.get("kind", "")) == "caravan":
		_caravan_s[id] = [float(b.s), float(b.dir)]
	_static_dirty = true
	_moving_dirty = true
	_folk_dirty = true


# --------------------------------------------------------------------------- the sites

## A thing of RoadKit's parts at (x, z) turned `yaw`, on the ground there.
func _put(b: Dictionary, parts: Array, xz: Vector2, yaw: float) -> void:
	var y := _ground_y(Vector3(xz.x, 0.0, xz.y))
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(xz.x, 0.0 if is_nan(y) else y, xz.y))
	(b.static as Array).append_array(RoadKit.placed(parts, xf))


## (x, z) of a site's local offset `o` (its yaw, deg).
static func _at(s: Dictionary, o: Vector2) -> Vector2:
	var t := deg_to_rad(float(s.get("yaw", 0.0)))
	var at: Vector2 = s.at
	return at + Vector2(o.x * cos(t) + o.y * sin(t), -o.x * sin(t) + o.y * cos(t))


func _person(b: Dictionary, role: String, at: Vector2, yaw: float, row: int, faction := "village", gear: Array = [],
		height := 1.8, y_up := 0.0) -> Dictionary:
	var pos := Vector3(at.x, 0.0, at.y)
	var gy := _ground_y(pos)
	pos.y = (0.0 if is_nan(gy) else gy) + y_up
	var f := {"role": role, "pos": pos, "home": pos, "yaw": yaw, "home_yaw": yaw, "state": S.CALM, "t": 0.0,
		"row": row, "faction": faction, "gear": gear, "height": height, "lean": 0.0, "hop": 0.0, "pose": "hold",
		"perched": y_up > 0.0, "way": [], "way_i": 0, "wait": float(row % 5), "i": (b.folk as Array).size()}
	if still_gone(_level_id, str(b.id), int(f.i)):
		f.state = S.GONE   # (squashed on an earlier visit: still gone)
	(b.folk as Array).append(f)
	return f


## FIX2: forgets every squashed person (New Game, a save or checkpoint loaded: GameSession).
static func forget_gone() -> void:
	gone.clear()


## FIX2: true while person `i` of site `site` (of level `level`) is gone, squashed less than GONE_S ago.
static func still_gone(level: String, site: String, i: int) -> bool:
	var g: Dictionary = gone.get(level + ":" + site, {})
	if not g.has(i):
		return false
	if float(g[i]) > clock_s:
		return true
	g.erase(i)
	if g.is_empty():
		gone.erase(level + ":" + site)
	return false


## FIX2: person `f` of site `b` is squashed: gone for GONE_S.
func _remember_gone(b: Dictionary, f: Dictionary) -> void:
	var key := _level_id + ":" + str(b.id)
	if not gone.has(key):
		gone[key] = {}
	(gone[key] as Dictionary)[int(f.get("i", -1))] = clock_s + GONE_S


func _build_watch(b: Dictionary) -> void:
	var s: Dictionary = b.rec
	var yaw := deg_to_rad(float(s.get("yaw", 0.0)))
	_put(b, RoadKit.watch_post(), _at(s, Vector2.ZERO), yaw)
	_put(b, RoadKit.fire(true), _at(s, Vector2(5.0, -5.0)), 0.0)
	_person(b, "person_role.soldier", _at(s, Vector2(-0.9, -0.6)), yaw, 2, "village", ["spear"], 1.8, 8.2)
	_person(b, "person_role.soldier", _at(s, Vector2(1.0, 0.8)), yaw + 0.6, 7, "village", ["spear"], 1.8, 8.2)
	var foot := _person(b, "person_role.soldier", _at(s, Vector2(3.5, -4.0)), yaw, 11, "village", ["spear"])
	foot.way = [foot.home, Vector3(foot.home.x + 4.0, foot.home.y, foot.home.z + 3.0)]


func _build_shepherd(b: Dictionary) -> void:
	var s: Dictionary = b.rec
	var c := _at(s, Vector2.ZERO)
	var f := FoodSource.new()
	f.kind = FoodSource.KIND_FLOCK
	f.name = "RoadFlock_%s" % str(s.id)
	f.interact_id = "road.flock.%s" % str(s.id)
	f.position = Vector3(c.x, _ground_y(Vector3(c.x, 0, c.y)), c.y)
	(get_parent() if get_parent() != null else self).add_child(f)
	(b.nodes as Array).append(f)
	b["flock"] = f
	var herd := _person(b, "person_role.villager", _at(s, Vector2(9.0, 4.0)), 0.0, 4, "village", ["staff"])
	var way: Array = []
	for i in 6:   # a slow round about the flock
		var a := TAU * i / 6.0
		var p := _at(s, Vector2(cos(a) * 13.0, sin(a) * 13.0))
		way.append(Vector3(p.x, _ground_y(Vector3(p.x, 0, p.y)), p.y))
	herd.way = way
	_put(b, RoadKit.fence(9.0), _at(s, Vector2(0.0, 17.0)), deg_to_rad(float(s.get("yaw", 0.0))))
	_put(b, RoadKit.fence(9.0), _at(s, Vector2(-8.0, 13.0)), deg_to_rad(float(s.get("yaw", 0.0))) + 1.0)


func _build_huts(b: Dictionary) -> void:
	var s: Dictionary = b.rec
	var yaw := deg_to_rad(float(s.get("yaw", 0.0)))
	var huts := [[Vector2(-10.0, 0.0), 0.2], [Vector2(4.0, -6.0), -0.3], [Vector2(12.0, 6.0), 0.5]]
	var doors: Array = []
	for h: Array in huts:
		var at := _at(s, h[0])
		_put(b, RoadKit.hut(RoadKit.STONE if doors.size() != 1 else RoadKit.STONE_DARK,
			RoadKit.THATCH if doors.size() != 2 else RoadKit.TURF), at, yaw + float(h[1]))
		var door := _at(s, (h[0] as Vector2) + Vector2(0.6, -4.0).rotated(-float(h[1])))
		doors.append(Vector3(door.x, _ground_y(Vector3(door.x, 0, door.y)), door.y))
	_put(b, RoadKit.fence(14.0), _at(s, Vector2(0.0, 14.0)), yaw)
	_put(b, RoadKit.fire(true), _at(s, Vector2(2.0, 4.0)), 0.0)
	_put(b, RoadKit.crates(), _at(s, Vector2(-4.0, -5.0)), yaw)
	var well := _at(s, Vector2(2.0, 8.0))
	var well3 := Vector3(well.x, _ground_y(Vector3(well.x, 0, well.y)), well.y)
	var roles := ["person_role.villager", "person_role.villager", "person_role.elder", "person_role.villager",
		"person_role.villager"]
	for i in 5:
		var d: Vector3 = doors[i % doors.size()]
		var f := _person(b, str(roles[i]), Vector2(d.x + float(i % 2) * 1.5, d.z - 1.0), yaw, 9 + i * 3, "village", [],
			1.25 if i == 4 else 1.8)   # (the fifth a child)
		f.way = [d, well3, doors[(i + 1) % doors.size()]]
	b["threat"] = str(s.get("threat", ""))
	b["was_afraid"] = _afraid(b)
	b["afraid"] = b.was_afraid


func _build_raiders(b: Dictionary) -> void:
	var s: Dictionary = b.rec
	var yaw := deg_to_rad(float(s.get("yaw", 0.0)))
	var burnt := _camp_cleared(s)
	b["burnt"] = burnt
	var tents := [[Vector2(-7.0, -4.0), 0.3], [Vector2(6.0, -6.0), -0.4], [Vector2(-2.0, 9.0), 1.4],
		[Vector2(9.0, 6.0), 2.2]]
	for t: Array in tents:
		_put(b, RoadKit.tent(RoadKit.HIDE if burnt else RoadKit.CANVAS_DARK, burnt), _at(s, t[0]), yaw + float(t[1]))
	_put(b, RoadKit.fire(not burnt), _at(s, Vector2.ZERO), 0.0)
	_put(b, RoadKit.rack(), _at(s, Vector2(-9.0, 5.0)), yaw + 0.8)
	_put(b, RoadKit.crates(), _at(s, Vector2(3.0, -11.0)), yaw)
	_put(b, RoadKit.palisade(), _at(s, Vector2(-12.0, -10.0)), yaw + 0.6)
	_put(b, RoadKit.palisade(), _at(s, Vector2(13.0, -9.0)), yaw - 0.7)
	if not burnt:
		_put(b, RoadKit.banner(), _at(s, Vector2(1.5, 2.5)), yaw)


func _build_caravan(b: Dictionary) -> void:
	var s: Dictionary = b.rec
	var route: Array = s.route
	var keep: Variant = _caravan_s.get(b.id)
	var units := int(s.get("units", 1))
	b["units"] = units
	b["s"] = float(keep[0]) if keep != null else float(units - 1) * UNIT_GAP_M
	b["dir"] = float(keep[1]) if keep != null else 1.0
	b["length"] = _route_length(route)
	b["pause"] = 0.0
	b["halted"] = false
	# each wagon and each pair of oxen one merged mesh (shared by every caravan), moved by its transform
	var unit_nodes: Array = []
	for i in units:
		for key: String in ["wagon%d" % (i % 2), "oxen"]:
			var mi := MeshInstance3D.new()
			mi.mesh = _unit_mesh(key)
			mi.material_override = RoadKit.batch_material()
			add_child(mi)
			unit_nodes.append(mi)
			(b.nodes as Array).append(mi)
	b["unit_nodes"] = unit_nodes
	# the caravan's folk keep a slot beside it: [unit, metres ahead along the road, metres to its right]
	var slots := [[0, 9.5, 0.0], [0, -1.0, 2.6], [units - 1, -1.5, -2.6], [units - 1, -8.0, 0.0]]
	var roles := ["person_role.soldier", "person_role.villager", "person_role.villager", "person_role.soldier"]
	for i in slots.size():
		var f := _person(b, str(roles[i]), route[0], 0.0, 5 + i * 4, "brannock",
			["spear"] if str(roles[i]).ends_with("soldier") else [])
		f["slot"] = slots[i]
	_place_caravan(b, true)


# --------------------------------------------------------------------------- the folk and the caravans

## One frame of a site near him: what of it moved (a redraw is due): MOVED_FOLK | MOVED_WAGONS.
func _update_site(b: Dictionary, p: GiantPlayer, delta: float) -> int:
	b.tick = int(b.tick) + 1
	# their minds at 6 Hz; their feet every frame while they react to him, at 15 Hz while they go about their day (he
	# is far then: 1.3 m/s in steps of 9 cm is smooth enough at that distance); a caravan rolls only while he is far
	var decide := int(b.tick) % 10 == 1
	var calm_frame := int(b.tick) % CALM_EVERY == 0
	var gpos := p.global_position
	var h := float(p.profile.get("height_m", 3.66))
	var notice := NOTICE_M + NOTICE_PER_M * h
	var gentle := CrushRules.gentle_on()
	var moved := false
	var wagons := false
	var any_near := false
	var afraid := bool(b.get("afraid", false))   # (the flags are read at the checks, not each frame)
	if str(b.kind) == "huts" and bool(b.was_afraid) and not afraid:
		b.was_afraid = false
		b.told = false   # (they will cheer him for it)
		b["saved"] = true
	if str(b.kind) == "caravan":
		if calm_frame:
			_slots_now(b)
			wagons = _move_caravan(b, delta * CALM_EVERY)
			moved = wagons
	for f: Dictionary in b.folk:
		var st := int(f.state)
		if st == S.GONE:
			continue
		var d := _flat(f.pos, gpos)
		if d <= notice:
			any_near = true
		if decide:
			_decide(b, f, d, notice, gentle, afraid, p)
			st = int(f.state)
		if st == S.CALM or st == S.AFRAID:
			if calm_frame:
				moved = _step(b, f, p, delta * CALM_EVERY) or moved
		else:
			moved = _step(b, f, p, delta) or moved
	if any_near:
		b.calm_t = 0.0
	else:
		b.calm_t = float(b.calm_t) + delta
	return (MOVED_FOLK if moved else 0) | (MOVED_WAGONS if wagons else 0)


## What a person does now (6 Hz).
func _decide(b: Dictionary, f: Dictionary, d: float, notice: float, gentle: bool, afraid: bool, p: GiantPlayer) -> void:
	var st := int(f.state)
	if st == S.SQUASHED or st == S.ASIDE:
		return
	var cap := float(p.profile.get("capsule_radius_m", 0.85))
	if d <= cap + ASIDE_PAD_M and not bool(f.perched):
		if gentle or not CrushRules.footfalls_on():
			var v := p.velocity
			var to := CrushRules.aside_point(f.pos, p.global_position, cap, Vector2(v.x, v.z))
			f.aside_from = f.pos
			f.aside_to = Vector3(to.x, f.pos.y, to.z)
			_set_state(f, S.ASIDE)
			return
		if d <= cap:
			_set_state(f, S.SQUASHED)
			_remember_gone(b, f)
			Audio.play("sfx.trample", f.pos, {"reason": "road_life"})
			return
	if d <= notice:
		if gentle:
			_set_state(f, S.CHEER if d <= notice * CHEER_K else S.LOOK)
		elif d <= notice * CHEER_K and not bool(f.perched):
			if st != S.FLEE:
				_set_state(f, S.FLEE)
		elif st != S.FLEE:
			_set_state(f, S.LOOK)
		_tell(b, int(f.state))
	elif afraid:
		_set_state(f, S.AFRAID)
	elif st != S.CALM and float(b.calm_t) >= CALM_S:
		_set_state(f, S.CALM)


func _set_state(f: Dictionary, st: int) -> void:
	if int(f.state) != st:
		f.state = st
		f.t = 0.0
		_folk_dirty = true


## The HUD's line once a visit (a cheer or a run).
func _tell(b: Dictionary, st: int) -> void:
	if bool(b.told) or not (st == S.CHEER or st == S.FLEE) or not LINES.has(str(b.kind)):
		return
	b.told = true
	var line := str((LINES[b.kind] as Array)[0 if st == S.CHEER else 1])
	if st == S.CHEER and bool(b.get("saved", false)):
		line = HUTS_SAVED_LINE
	Events.hud_message.emit(line, "info")
	var at: Vector3 = (b.folk as Array)[0].pos if not (b.folk as Array).is_empty() else b.anchor
	Audio.play("sfx.voice.crowd.cheer" if st == S.CHEER else "sfx.voice.crowd.flee", at, {"reason": "road_life"})


## A person's feet and look this frame. True when they moved or changed.
func _step(b: Dictionary, f: Dictionary, p: GiantPlayer, delta: float) -> bool:
	f.t = float(f.t) + delta
	var st := int(f.state)
	var gpos := p.global_position
	var to_g := gpos - (f.pos as Vector3)
	to_g.y = 0.0
	var face_g := atan2(-to_g.x, -to_g.z)
	var h := float(p.profile.get("height_m", 3.66))
	match st:
		S.CALM:
			f.lean = 0.0
			f.hop = 0.0
			if f.has("slot"):
				return _walk_to(f, _slot_of(b, f), delta, WALK_MPS * 1.6, "advance" if not bool(b.halted) else "hold")
			var way: Array = f.way
			if way.is_empty():
				f.pose = "hold"
				return _walk_to(f, f.home, delta, WALK_MPS, "hold") if _flat(f.pos, f.home) > 0.3 else false
			if float(f.wait) > 0.0:
				f.wait = float(f.wait) - delta
				f.pose = "hold"
				return false
			var goal: Vector3 = way[int(f.way_i) % way.size()]
			if _flat(f.pos, goal) < 0.4:
				f.way_i = int(f.way_i) + 1
				f.wait = 2.0 + float((int(f.row) * 7 + int(f.way_i) * 3) % 5)
				return true
			return _walk_to(f, goal, delta, WALK_MPS, "advance")
		S.LOOK, S.CHEER:
			var yaw0 := float(f.yaw)
			var lean0 := float(f.lean)
			f.yaw = lerp_angle(yaw0, face_g, clampf(delta * 4.0, 0.0, 1.0))
			var d := to_g.length()
			f.lean = clampf(atan2(h * 0.8, maxf(d, 1.0)) * 0.45, 0.0, 0.42)
			if st == S.CHEER:
				f.hop = absf(sin(float(f.t) * 8.0 + float(f.row))) * 0.35
				f.pose = "brace" if fmod(float(f.t) + float(f.row) * 0.13, 1.2) < 0.6 else "hold"
				return true
			f.hop = 0.0
			f.pose = "brace" if int(f.row) % 3 == 0 else "hold"   # some point at him
			# (a watcher who has turned to him stands still: no redraw for him)
			return absf(angle_difference(yaw0, float(f.yaw))) > 0.003 or absf(lean0 - float(f.lean)) > 0.003
		S.FLEE:
			f.lean = 0.0
			f.hop = 0.0
			var away := -to_g.normalized() if to_g.length() > 0.1 else Vector3.RIGHT
			var next := (f.pos as Vector3) + away * RUN_MPS * delta
			if _flat(next, f.home) > RUN_MAX_M:
				f.pose = "hold"
				f.yaw = face_g
				return true
			f.pos = next
			var gy := _ground_y(next)
			if not is_nan(gy):
				f.pos.y = gy
			f.yaw = atan2(-away.x, -away.z)
			f.pose = "flee"
			return true
		S.ASIDE:
			var k := clampf(float(f.t) / CrushRules.ASIDE_S, 0.0, 1.0)
			f.pos = (f.aside_from as Vector3).lerp(f.aside_to, k)
			f.pose = "flee"
			if k >= 1.0:
				f.home = f.pos if not f.has("slot") and (f.way as Array).is_empty() else f.home
				_set_state(f, S.LOOK)
			return true
		S.SQUASHED:
			f.pose = "corpse"
			if float(f.t) >= SQUASH_S:
				f.state = S.GONE
			return true
		S.AFRAID:   # (the huts while raiders stand near: they keep by their doors, braced)
			f.lean = 0.0
			f.hop = 0.0
			var door: Vector3 = (f.way as Array)[0] if not (f.way as Array).is_empty() else f.home
			if _flat(f.pos, door) > 0.5:
				return _walk_to(f, door, delta, WALK_MPS * 2.0, "flee")
			f.pose = "brace"
			return false
	return false


func _walk_to(f: Dictionary, goal: Vector3, delta: float, speed: float, pose: String) -> bool:
	var to := goal - (f.pos as Vector3)
	to.y = 0.0
	var d := to.length()
	if d < 0.05:
		f.pose = "hold"
		return false
	var step := minf(d, speed * delta)
	var next := (f.pos as Vector3) + to / d * step
	if not bool(f.perched):
		var gy := _ground_y(next)
		next.y = goal.y if is_nan(gy) else gy
	f.pos = next
	f.yaw = lerp_angle(float(f.yaw), atan2(-to.x, -to.z), clampf(delta * 6.0, 0.0, 1.0))
	f.pose = pose if d > 0.3 else "hold"
	return true


## The caravan rolls along its road (and back) while nobody fears or cheers; it halts while he is near. At either end
## it rests and turns about: its last wagon leads it back (each unit stays where it stood, turned).
func _move_caravan(b: Dictionary, delta: float) -> bool:
	var stopped := false
	for f: Dictionary in b.folk:
		if int(f.state) != S.CALM or _flat(f.pos, _slot_of(b, f)) > 2.0:
			stopped = true
	b.halted = stopped
	if stopped:
		return false
	if float(b.pause) > 0.0:
		b.pause = float(b.pause) - delta
		return false
	var dir := float(b.dir)
	var trail := _trail(b)
	var s := float(b.s) + dir * CARAVAN_MPS * delta
	var lo := trail if dir > 0.0 else 0.0
	var hi := float(b.length) if dir > 0.0 else float(b.length) - trail
	if s >= hi or s <= lo:
		s = clampf(s, lo, hi) - dir * trail   # (its last unit's place: it leads now)
		b.dir = -dir
		b.pause = 8.0
	b.s = s
	_place_caravan(b, false)
	return true


## How far a caravan's last unit is behind its lead (m).
static func _trail(b: Dictionary) -> float:
	return float(int(b.units) - 1) * UNIT_GAP_M


## Where the caravan's units stand now (MOVING parts' transforms) and its anchor.
func _place_caravan(b: Dictionary, first: bool) -> void:
	var route: Array = b.rec.route
	var dir := float(b.dir)
	var nodes: Array = b.unit_nodes
	for i in int(b.units):
		var s_wagon := float(b.s) - dir * float(i) * UNIT_GAP_M
		var s_ox := s_wagon + dir * 5.6
		(nodes[i * 2] as Node3D).transform = _road_xf(route, s_wagon, dir, 3.0)
		(nodes[i * 2 + 1] as Node3D).transform = _road_xf(route, s_ox, dir, 1.6)
	var lead := _route_point(route, float(b.s))
	b.anchor = Vector3(lead.x, 0.0, lead.y)
	if first:
		for f: Dictionary in b.folk:
			var at := _slot_point(b, f)
			f.pos = at
			f.home = at


## The transform of a thing `half_len` long standing on road `route` at distance `s`, facing along `dir`.
func _road_xf(route: Array, s: float, dir: float, half_len: float) -> Transform3D:
	var a := _route_point(route, s - dir * half_len)
	var c := _route_point(route, s + dir * half_len)
	var mid := _route_point(route, s)
	var ya := _ground_y(Vector3(a.x, 0, a.y))
	var yc := _ground_y(Vector3(c.x, 0, c.y))
	ya = _last_y if is_nan(ya) else ya
	yc = ya if is_nan(yc) else yc
	var ym := (ya + yc) * 0.5
	var back := Vector3(a.x, ya, a.y)
	var front := Vector3(c.x, yc, c.y)
	var fwd := front - back
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	return Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), Vector3(mid.x, ym, mid.y))


## The caravan's folk's slots worked out once for this step (_slot_of reads them).
func _slots_now(b: Dictionary) -> void:
	for f: Dictionary in b.folk:
		f["slot_at"] = _slot_point(b, f)


func _slot_of(b: Dictionary, f: Dictionary) -> Vector3:
	return f.slot_at if f.has("slot_at") else _slot_point(b, f)


## A caravan person's slot beside its unit now (level space, on the ground).
func _slot_point(b: Dictionary, f: Dictionary) -> Vector3:
	var slot: Array = f.slot
	var dir := float(b.dir)
	var s := float(b.s) - dir * float(int(slot[0])) * UNIT_GAP_M + dir * float(slot[1])
	var route: Array = b.rec.route
	var p := _route_point(route, s)
	var q := _route_point(route, s + dir)
	var fwd := Vector2(q.x - p.x, q.y - p.y).normalized()
	var right := Vector2(-fwd.y, fwd.x)
	var at := p + right * float(slot[2])
	var gy := _ground_y(Vector3(at.x, 0, at.y))
	return Vector3(at.x, _last_y if is_nan(gy) else gy, at.y)


static func _route_length(route: Array) -> float:
	var n := 0.0
	for i in route.size() - 1:
		n += (route[i] as Vector2).distance_to(route[i + 1])
	return n


static func _route_point(route: Array, s: float) -> Vector2:
	if route.is_empty():
		return Vector2.ZERO
	var left := maxf(s, 0.0)
	for i in route.size() - 1:
		var a: Vector2 = route[i]
		var c: Vector2 = route[i + 1]
		var l := a.distance_to(c)
		if left <= l:
			return a.lerp(c, left / maxf(l, 0.001))
		left -= l
	return route[route.size() - 1]


# --------------------------------------------------------------------------- the raiders' camps

## True when a raiders' camp's (or the huts' threat's) encounter is cleared.
static func _camp_cleared(s: Dictionary) -> bool:
	var enc := str(s.get("encounter", ""))
	return enc != "" and Waystone.flag_truthy(WorldState.get_flag(EncounterDirector.cleared_flag(enc)))


## True while the huts' raiders stand.
func _afraid(b: Dictionary) -> bool:
	var enc := str(b.get("threat", ""))
	return enc != "" and not Waystone.flag_truthy(WorldState.get_flag(EncounterDirector.cleared_flag(enc)))


func _on_encounter_cleared(_tick: int, encounter_id: String) -> void:
	for s: Dictionary in sites:
		if str(s.get("encounter", "")) == encounter_id:
			_reward(s, true)
			if built.has(str(s.id)):
				(built[str(s.id)] as Dictionary)["stale"] = true   # (built again burnt)


## The camp's reward, once (its flag): XP and materials, and a line on the HUD.
static func _reward(s: Dictionary, say: bool) -> Dictionary:
	var flag := REWARD_PREFIX + str(s.id) + ".rewarded"
	if Waystone.flag_truthy(WorldState.get_flag(flag)):
		return {}
	WorldState.set_flag(flag, true)
	var p := GameSession.player()
	var stage := GiantFeat._stage(p)
	var xp := int(CAMP_REWARD.xp) + int(CAMP_REWARD.xp_per_stage) * stage
	Events.xp_award_requested.emit(xp, "camp")
	var bits: PackedStringArray = ["+%d XP" % xp]
	var items: Dictionary = CAMP_REWARD.items
	for item: String in items:
		WorldState.add_item(item, int(items[item]), "camp")
		bits.append("+%d %s" % [int(items[item]), GiantFeat._item_name(item)])
	if say:
		Events.hud_message.emit("Raider camp cleared! %s" % "  ".join(bits), "info")
		Audio.play("mus.stinger.level_up", Vector3.INF, {"reason": "camp"})
	return {"xp": xp, "items": items.duplicate()}


# --------------------------------------------------------------------------- drawing

## The MultiMeshes: the STATIC sets when a site came or went or changed, the MOVING sets (the caravans) and the folk
## when anything moved.
func _redraw(moved: int) -> void:
	if _static_dirty:
		_static_dirty = false
		var parts: Array = []
		for id: String in built:
			parts.append_array((built[id] as Dictionary).static)
		stats.static = _fill(_static_sets, parts, "Static")
	if _moving_dirty:   # (the caravans' units move themselves: only their count here)
		_moving_dirty = false
		var units := 0
		for id: String in built:
			units += ((built[id] as Dictionary).get("unit_nodes", []) as Array).size()
		stats.moving = units
	if moved & MOVED_FOLK or _folk_dirty:
		_folk_dirty = false
		_draw_folk()


func _draw_folk() -> void:
	_folk.begin()
	for id: String in built:
		for f: Dictionary in (built[id] as Dictionary).folk:
			if int(f.state) == S.GONE:
				continue
			var basis := Basis(Vector3.UP, float(f.yaw)) * Basis(Vector3.RIGHT, float(f.lean))
			if int(f.state) == S.SQUASHED:
				basis = basis.scaled(Vector3(1.0, 0.35, 1.0))
			_folk.add(str(f.role), str(f.pose), Transform3D(basis, (f.pos as Vector3) + Vector3(0, float(f.hop), 0)),
				int(f.row), float(f.height), str(f.faction), f.gear)
	_folk.commit()
	stats.folk = _folk.count


## One MultiMesh a shape for `parts` (made or grown as needed, hidden when empty). Returns the instances.
func _fill(sets: Dictionary, parts: Array, prefix: String) -> int:
	var by := {}
	for p: Array in parts:
		var shape := str(p[0])
		if not by.has(shape):
			by[shape] = []
		(by[shape] as Array).append(p)
	for shape: String in RoadKit.SHAPES:
		var list: Array = by.get(shape, [])
		var mmi: MultiMeshInstance3D = sets.get(shape)
		if list.is_empty():
			if mmi != null:
				mmi.visible = false
				mmi.multimesh.visible_instance_count = 0
			continue
		if mmi == null:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = RoadKit.mesh(shape)
			mmi = MultiMeshInstance3D.new()
			mmi.name = "%s_%s" % [prefix, shape]
			mmi.multimesh = mm
			mmi.material_override = RoadKit.batch_material()
			add_child(mmi)
			sets[shape] = mmi
		var m := mmi.multimesh
		if m.instance_count < list.size():
			m.instance_count = list.size() + 16
		var buf := PackedFloat32Array()   # (a fresh one: a headless server keeps none to read back)
		buf.resize(m.instance_count * 16)
		var n := list.size()
		for i in n:
			var xf: Transform3D = list[i][1]
			var c: Color = list[i][2]
			var o := i * 16
			buf[o] = xf.basis.x.x
			buf[o + 1] = xf.basis.y.x
			buf[o + 2] = xf.basis.z.x
			buf[o + 3] = xf.origin.x
			buf[o + 4] = xf.basis.x.y
			buf[o + 5] = xf.basis.y.y
			buf[o + 6] = xf.basis.z.y
			buf[o + 7] = xf.origin.y
			buf[o + 8] = xf.basis.x.z
			buf[o + 9] = xf.basis.y.z
			buf[o + 10] = xf.basis.z.z
			buf[o + 11] = xf.origin.z
			buf[o + 12] = c.r
			buf[o + 13] = c.g
			buf[o + 14] = c.b
			buf[o + 15] = c.a
		m.buffer = buf
		m.visible_instance_count = n
		mmi.visible = true
	return parts.size()


static func _unit_mesh(key: String) -> ArrayMesh:
	if not _units.has(key):
		match key:
			"wagon0":
				_units[key] = RoadKit.merged(RoadKit.wagon(RoadKit.CANVAS))
			"wagon1":
				_units[key] = RoadKit.merged(RoadKit.wagon(Color(0.7, 0.6, 0.44)))
			_:
				_units[key] = RoadKit.merged(RoadKit.ox_pair())
	return _units[key]


## Draw calls the road life costs now.
func draw_calls() -> int:
	var n := _folk.draw_sets() + int(stats.moving)
	for mmi: Variant in _static_sets.values():
		if (mmi as MultiMeshInstance3D).visible:
			n += 1
	return n


# --------------------------------------------------------------------------- helpers

func _ground_y(at: Vector3) -> float:
	if _world == null:
		return 0.0
	var y := _world.height_at(at)
	if is_nan(y):
		_short = true
	else:
		_last_y = y
	return y


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
