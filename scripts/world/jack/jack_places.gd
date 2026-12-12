class_name JackPlaces
extends RefCounted
## J1 (docs/systems/J1.md): where the beanstalk's story stands in the world (level space, the world level's y from its
## chunk heights). One table for the site that builds it (BeanstalkSite, CloudCastle) and for the world index's
## supplement (index_entries: WorldIndex.SUPPLEMENTS merges it into the builder-written index when the level's index
## loads), so the quests' markers resolve, are drawn on the map and the compass and are checked by the index's tests
## without a rebuild of the world's chunks.
##
## The stalk stands in the open ground west of Millford's houses, between the barrow lane and the third field: off the
## hamlet's roads, the Woodway and the King's Road (the main thread never passes it), 102 m from Millford's centre
## (inside its settle_m, so Jack is one of its quest givers) and in sight of the Kingsgate shelf and the arrival.

## The stalk's root (the bean patch).
const ROOT := Vector3(-482.0, 8.08, 628.0)
## Where Jack stands (encounter.crownmarch_jack).
const JACK := Vector3(-466.0, 8.35, 641.0)
## The millpond the water is scooped from (chapter 2): its centre and radius.
const POND := Vector3(-540.0, 7.95, 655.0)
const POND_RADIUS_M := 11.0
## The fence round the sprout (chapter 2): three 10 m stake panels boxing it in on the north, east and south (open to
## the pond on the west), and each panel's yaw (degrees; 0 runs along x).
const FENCE := [Vector3(-482.0, 8.1, 622.5), Vector3(-476.5, 8.15, 628.0), Vector3(-482.0, 8.1, 633.5)]
const FENCE_YAW_DEG := [0.0, 90.0, 0.0]
## Where the woodcutters' boss stands (chapter 3).
const WOODCUTTERS := Vector3(-498.0, 8.1, 638.0)
## The giant goose in the field north of the barrow lane (chapter 4).
const GOOSE := Vector3(-450.0, 8.06, 745.0)
## Her nest by the stalk once she is home.
const NEST := Vector3(-497.0, 8.1, 612.0)
## Last Hearth's fire-pit the coals are taken from (chapter 5): beside its west pit's fire.
const HEARTH := Vector3(-218.0, 180.02, -1285.0)
## The three fires at the root (chapter 8): offsets from ROOT on the ground.
const FIRE_OFFSETS := [Vector3(7.5, 0.0, -4.0), Vector3(-6.5, 0.0, -5.5), Vector3(-1.0, 0.0, 8.0)]
## The cloud castle: its hall's centre on the floor (ROOT + CASTLE_OFFSET; the floor at JackStory.CASTLE_RISE_M over the
## root), where the giant arrives at the top of the climb (outside its broken west gate, the stalk at his back), the
## carving on the east wall (chapter 7) and the stone table with the gift on its dais before it (chapter 9).
## HOME3: these points are on the castle's plan - J1's hall of 150 x 72 m, its columns 50 m tall - and the castle is
## built CASTLE_SCALE times that (270 x 130 m, its columns 85 m tall: a great hall for a full-grown giant), scaled
## about the middle of its west rim (CASTLE_ANCHOR), where the beanstalk comes up. castle_point() gives a plan point's
## place in the world; everything in and about the castle goes through it, so nothing has to know the scale.
const CASTLE_OFFSET := Vector3(77.0, 0.0, -4.0)
## HOME3: how many times its plan the castle is built, and the plan point it is scaled about (x, z: the west rim's
## middle, by the stalk's top).
const CASTLE_SCALE := 1.8
const CASTLE_ANCHOR := Vector2(2.0, -4.0)
## FIX2: the arrival 10 m inside the gate (it was 4 m): from there a big giant's camera arm clears the castle's
## invisible west edge far enough that his head stays in view.
const CASTLE_ARRIVE := Vector3(32.0, 0.0, -4.0)
const CASTLE_CARVING := Vector3(147.0, 0.0, -4.0)
const CASTLE_TABLE := Vector3(112.0, 0.0, -4.0)
## The castle's floor: its x and z extent (offsets from the root, like the points above).
const CASTLE_MIN := Vector2(2.0, -40.0)
const CASTLE_MAX := Vector2(152.0, 32.0)
## The harp (in a shaft of light by the south wall) and the goose's old nest (on a fallen drum in the north aisle).
const CASTLE_HARP := Vector3(128.0, 0.0, -30.0)
const CASTLE_NEST := Vector3(52.0, 0.0, 22.0)

const LEVEL := "level.world"
## The story's encounters and their centres (data/world/encounter_crownmarch_jack*.json).
const ENCOUNTERS := {"encounter.crownmarch_jack": JACK, "encounter.crownmarch_jack_woodcutters": WOODCUTTERS}


static func castle_floor_y() -> float:
	return ROOT.y + JackStory.CASTLE_RISE_M


## A point of the castle (a point of its plan: an offset from the root in x and z) on its floor, in the world (HOME3:
## the plan scaled CASTLE_SCALE times about CASTLE_ANCHOR).
static func castle_point(offset: Vector3) -> Vector3:
	return Vector3(ROOT.x + CASTLE_ANCHOR.x + (offset.x - CASTLE_ANCHOR.x) * CASTLE_SCALE, castle_floor_y(),
		ROOT.z + CASTLE_ANCHOR.y + (offset.z - CASTLE_ANCHOR.y) * CASTLE_SCALE)


## HOME3: a point of the plan `offset` with its height `offset.y` over the floor, both scaled, in the world.
static func castle_at(offset: Vector3) -> Vector3:
	return castle_point(offset) + Vector3(0.0, offset.y * CASTLE_SCALE, 0.0)


## HOME3: a world point back on the castle's plan (x and z offsets from the root, y over the floor in plan metres).
static func castle_plan(world: Vector3) -> Vector3:
	return Vector3(CASTLE_ANCHOR.x + (world.x - ROOT.x - CASTLE_ANCHOR.x) / CASTLE_SCALE,
		(world.y - castle_floor_y()) / CASTLE_SCALE, CASTLE_ANCHOR.y + (world.z - ROOT.z - CASTLE_ANCHOR.y) / CASTLE_SCALE)


static func fire_point(i: int) -> Vector3:
	return ROOT + (FIRE_OFFSETS[i] as Vector3)


## The markers and props this story adds to level `level_id`'s index ({} for any other level):
## {"markers": {id: {"position", "kind", "chunk"}}, "props": {world id: {"position", "chunk"}},
##  "encounters": {id: {"center", "chunk", "faction"}}} (Jack's and the woodcutters' encounters, placed at run time by
## the encounter director like every other).
static func index_entries(level_id: String) -> Dictionary:
	if level_id != LEVEL:
		return {}
	var markers := {
		"world.marker.jack": JACK,
		"world.marker.jack_beans": ROOT,
		"world.marker.jack_pond": POND,
		"world.marker.jack_fence": FENCE[1],
		"world.marker.jack_woodcutters": WOODCUTTERS,
		"world.marker.jack_goose": GOOSE,
		"world.marker.jack_hearth": HEARTH,
		"world.marker.jack_carving": castle_point(CASTLE_CARVING),
		"world.marker.jack_gift": castle_point(CASTLE_TABLE),
	}
	var out := {"markers": {}, "props": {}, "encounters": {}}
	for id: String in ENCOUNTERS:
		var c: Vector3 = ENCOUNTERS[id]
		out.encounters[id] = {"center": c, "chunk": chunk_of(c), "faction": "millford"}
	for id: String in markers:
		var p: Vector3 = markers[id]
		out.markers[id] = {"position": p, "kind": "objective", "chunk": chunk_of(p)}
	for i in JackStory.FENCES.size():
		var p: Vector3 = FENCE[i]
		out.props[JackStory.FENCES[i]] = {"position": p, "chunk": chunk_of(p)}
	return out


## The ground's height at (x, z) from the world's chunk heights (the level record's chunk_dir; `fallback` where no chunk
## is built - tests, a level without them).
static func ground_y(x: float, z: float, fallback: float) -> float:
	var dir := str((GameData.get_record(LEVEL).get("world", {}) as Dictionary).get("chunk_dir", ""))
	if dir == "":
		return fallback
	var d := _chunk(dir.path_join(chunk_of(Vector3(x, 0.0, z)) + ".res"))
	if d == null:
		return fallback
	var h := d.ground_at_local(x - d.origin.x, z - d.origin.z)
	return h if is_finite(h) else fallback


## The story's few chunks (path -> ChunkData, or null where there is none), kept for the run: the site asks for its
## heights several times a second, and once the streamer has let a far chunk go, load() would read it from disk again
## each time.
const KEEP_CHUNKS := 8
static var _chunks := {}


static func _chunk(path: String) -> ChunkData:
	if _chunks.has(path):
		return _chunks[path]
	if _chunks.size() >= KEEP_CHUNKS:
		_chunks.clear()
	var d: ChunkData = load(path) as ChunkData if ResourceLoader.exists(path) else null
	_chunks[path] = d
	return d


## `p` set on the ground.
static func on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, ground_y(p.x, p.z, p.y), p.z)


## The world chunk id over a point (the world's 256 m grid from -1024).
static func chunk_of(p: Vector3) -> String:
	return ChunkData.id_for(Vector2i(int(floor((p.x + 1024.0) / 256.0)), int(floor((p.z + 1024.0) / 256.0))))
