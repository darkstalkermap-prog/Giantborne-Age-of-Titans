class_name HoldForge
extends ConditionForge
## LATE1 (docs/systems/LATE1.md, owner decision C): Last Hearth's forge is always open once the giant has reached the
## hold. Before he raises the Hearth's own forge (the hold's tier-2 project), Maera's smith works "on a flat stone by
## the fire" (the project's own words): this forge, placed beside the hold's board when the world level is ready
## (place_all, GameSession.on_level_ready). It opens once Last Hearth is found (OPEN_FLAG) - shut only while the
## hold is hostile, as every Hearth forge is - and is a titan forge that works every titan's parts the Hearth's
## forge works, so the gods' weapon (+1..+5) and the titan steps can be done where the act-two hunt is. Once the
## Hearth's forge is raised (RAISED_FLAG) the smith moves there: this one is taken away (hidden, no prompt).
## The world's chunks are not rebuilt; saves keep nothing of it.

const LEVEL := "level.world"
const ID := "world.hoarfell.hearth_smith"
const OPEN_FLAG := "discovered.last_hearth"
const RAISED_FLAG := "settlement.last_hearth.forge.raised"
const BOARD := "world.hoarfell.hearth_board"
## Where it stands from the hold's board (m, world axes): between the board, the camp's fire and the ring's site.
const OFFSET := Vector3(14.0, 0.0, -8.0)
const WORKS := ["titan_stone", "ogre_trophy", "warden_wood", "warden_stone", "frost_ice", "storm_bronze", "skarn_iron",
	"cinder_slag", "hollow_gilt"]
const GROUP := "hold_forges"


func _init() -> void:
	world_id = ID
	interact_id = ID
	display_name = "The Hearth's smith"
	tier = "titan"
	works = PackedStringArray(WORKS)
	faction = "hearthfolk"
	hostile_message = "Last Hearth has turned from you: make amends with Maera first."
	open_when = {"type": "flag", "flag": OPEN_FLAG}
	closed_message = "Find Last Hearth first."
	prompt = "Reforge"
	radius_m = 10.0
	priority = 46


func _ready() -> void:
	add_to_group(GROUP)
	super()
	_follow_raised()
	var t := Timer.new()
	t.name = "RaisedPoll"
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(_follow_raised)
	add_child(t)


## True once the Hearth's own forge stands (the smith works there then).
static func superseded() -> bool:
	return QuestConditions.truthy(WorldState.get_flag(RAISED_FLAG))


func _follow_raised() -> void:
	var gone := superseded()
	visible = not gone
	enabled = not gone
	for c: Node in find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).disabled = gone


func is_open() -> bool:
	return not superseded() and super.is_open()


## Places the smith's forge on `level` when it is the world (idempotent): beside the hold's board, on the ground.
static func place_all(level: Node, level_id: String) -> HoldForge:
	if level == null or not level.is_inside_tree() or level_id != LEVEL:
		return null
	for n: Node in level.get_tree().get_nodes_in_group(GROUP):
		n.queue_free()
	var idx := WorldIndex.for_level(level_id)
	var board := idx.position_of(BOARD) if idx != null else Vector3.INF
	if not board.is_finite():
		return null
	var at := board + OFFSET
	at.y = JackPlaces.ground_y(at.x, at.z, board.y)
	var f := HoldForge.new()
	f.name = "HoldForge"
	level.add_child(f)
	f.global_position = at
	f.rotation.y = atan2(-(board.x - at.x), -(board.z - at.z)) + PI   # its hearth (local -z) away from the board
	return f
