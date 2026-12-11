extends HudWidget
class_name HudQuestGiverMarks
## H5 (the owner: "show an ! For quest givers and ? When quests are complete"): a bold "!" over someone whose
## conversation would start a quest now and a "?" over someone the giant can hand a finished stage to now
## (QuestMarks: read from the quests and their dialogues as they stand, never a list of givers). Nothing over anyone
## else.
## The mark is drawn on the HUD, projected over the speaker's head (the actor the talker speaks for: its feet plus its
## height and HEAD_GAP_M; a talker without one, TALKER_HEAD_M over its own place), always GLYPH_PX tall on a 720 px
## screen (taller screens in proportion), so it reads the same over a villager at a stage-10 giant's feet as across
## a field; seen within SHOW_M plus SHOW_HEIGHTS x the giant's height, in front of the camera and on the screen.
## Hidden with the HUD (any screen open: the dialogue, a cutscene, the menus) and while a conversation runs.
## The glyphs are rectangles in the HUD's batch (HudKit's rules: no font, no outline), gold on a dark rim.
## Read API: shown() -> [{"npc", "mark", "screen", "height_px"}]; marks_now() -> {npc id: mark}.
## H6 (decision H6-3): also a "?" over a thing the giant uses with E when using it now hands a quest's stage in
## (QuestMarks.mark_for_interactable: a beacon to relight, the Stone Throne, a pickup, a rockfall to heave, a
## longhouse to rebuild), over the thing's top (its meshes' bounds, else THING_HEAD_M over it); its "npc" is the
## thing's interact id (else its node name).

const SHOW_M := 120.0
const SHOW_HEIGHTS := 10.0
const GLYPH_PX := 30.0
const HEAD_GAP_M := 0.8
const TALKER_HEAD_M := 3.0
const THING_HEAD_M := 3.0
## A thing's top is looked for in at most this many nodes under it (or its parent), never higher than this.
const THING_NODES := 40
const THING_TOP_MAX_M := 60.0
## How often the marks are worked out again (frames); the positions follow every frame.
const RECHECK_FRAMES := 15
const GOLD := Color(1.0, 0.83, 0.22)
## J1: the quiet "..." of someone waiting on the giant (QuestMarks.WAIT): a soft parchment white, not the gold.
const WAIT_COL := Color(0.9, 0.87, 0.78, 0.8)
const RIM := Color(0.06, 0.05, 0.03, 0.92)
const RIM_PX := 2.0
## The glyphs on a 10-unit-tall grid, x centred: [x, y, w, h] rectangles.
const GLYPHS := {
	"!": [[-1.25, 0.0, 2.5, 4.2], [-1.0, 4.0, 2.0, 2.8], [-1.15, 8.0, 2.3, 2.0]],
	"?": [[-2.5, 0.0, 5.0, 1.9], [-3.6, 0.9, 2.0, 2.3], [1.5, 0.9, 2.1, 3.5], [-0.9, 3.7, 3.4, 1.9],
		[-0.9, 4.6, 1.9, 2.3], [-1.05, 8.0, 2.2, 2.0]],
	"...": [[-4.4, 7.6, 2.2, 2.2], [-1.1, 7.6, 2.2, 2.2], [2.2, 7.6, 2.2, 2.2]],
}

var _marks := {}        # talker (or thing) instance id -> mark
var _heads := {}        # thing instance id -> where its mark stands (worked out with the marks)
var _shown: Array = []
var _drawn: Array = [null]   # PERF4: what was drawn last
var _frame := 0
## BUG2: the recheck under way - the things still to look at (instance ids), how many it began with, and the context,
## quests and shared preparation it reads them in.
var _todo: Array = []
var _todo_size := 0
var _ctx := {}
var _quests: Array = []
var _prep := {}
## PERF4: the frame the last recheck began, the Quests.state_revision and the giant's place it read.
var _began := 0
var _rev := -1
var _at := Vector3.INF
## PERF4: with nothing changed the marks are worked out again this often (frames), or when the giant moved this far.
const RECHECK_IDLE_FRAMES := 90
const RECHECK_MOVE_M := 6.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	HudKit.set_z(self, HudKit.Z_OVERLAY)


## The marks drawn now: [{"npc", "mark", "screen" (the glyph's foot, px), "height_px"}].
func shown() -> Array:
	var out: Array = []
	for s: Dictionary in _shown:
		out.append({"npc": s.npc, "mark": s.mark, "screen": s.screen, "height_px": s.height_px})
	return out


## The marks worked out last, of every talker in reach: {npc id: "!" | "?"} (unmarked ones left out).
func marks_now() -> Dictionary:
	var out := {}
	for t: Node in get_tree().get_nodes_in_group("interactables"):
		var m := str(_marks.get(t.get_instance_id(), ""))
		if m != "":
			out[id_of(t as Interactable)] = m
	return out


## The id a mark goes by: a talker's speaker, a thing's interact id (else its node name).
static func id_of(it: Interactable) -> String:
	if it is NpcTalker:
		return (it as NpcTalker).resolved_npc_id()
	return it.interact_id if it.interact_id != "" else str(it.name)


## Works the marks out again on the next frame (tests).
func recheck() -> void:
	_frame = 0


func _process(_delta: float) -> void:
	var p := player()
	if p == null or p.camera_rig == null or p.camera_rig.camera == null or not p.camera_rig.camera.is_inside_tree() \
			or not Quests.is_active() or (Quests.dialogue != null and Quests.dialogue.is_active()):
		_shown = []
		_marks.clear()
		_heads.clear()
		queue_redraw()
		return
	var reach := SHOW_M + SHOW_HEIGHTS * float(p.profile.get("height_m", 3.66))
	var since := _frame - _began
	if _frame == 0:
		_begin_recheck()
		_began = _frame
		_recheck_some(p, reach, _todo.size())   # recheck(), the first frame: every mark at once
	elif since >= RECHECK_FRAMES and _todo.is_empty() and _recheck_due(p):
		_begin_recheck()
		_began = _frame
	elif since == 1:
		QuestMarks.prepare(_prep, _ctx, _quests)   # BUG2: the preparation on a frame of its own
	elif not _todo.is_empty():
		# BUG2: the marks are worked out a few things a frame over the RECHECK_FRAMES frames (all at once it took a few
		# milliseconds every quarter of a second in a town full of people to talk to)
		_recheck_some(p, reach, ceili(float(_todo_size) / float(RECHECK_FRAMES - 2)))
	_frame += 1
	var cam := p.camera_rig.camera
	var view := get_viewport_rect().size
	var px := GLYPH_PX * maxf(1.0, view.y / 720.0)
	var out: Array = []
	for id: int in _marks:
		var t := instance_from_id(id) as Interactable
		if t == null or not is_instance_valid(t) or not t.is_inside_tree():
			continue
		var head: Vector3 = head_of(t as NpcTalker) if t is NpcTalker else _heads.get(id, t.global_position)
		if _flat(head, p.global_position) > reach or cam.is_position_behind(head):
			continue
		var sp := cam.unproject_position(head)
		if not Rect2(Vector2.ZERO, view).grow(-px * 0.5).has_point(sp):
			continue
		out.append({"npc": id_of(t), "mark": _marks[id], "screen": sp, "height_px": px,
			"distance": cam.global_position.distance_to(head)})
	# far ones first, so a near mark draws over a far one
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.distance) > float(b.distance))
	_shown = declutter(out, px)
	# PERF4: drawn again only when a shown mark changed or moved
	var drawn: Array = []
	for m: Dictionary in _shown:
		drawn.append([str(m.mark), (m.screen as Vector2).round(), float(m.height_px)])
	if drawn != _drawn:
		_drawn = drawn
		queue_redraw()


## PERF4: whether the marks are worked out again now (at most every RECHECK_FRAMES frames): something a mark reads
## changed (Quests.state_revision), the things to look at changed, the giant moved RECHECK_MOVE_M since the last
## recheck, or RECHECK_IDLE_FRAMES frames passed (they were worked out again four times a second, standing still too).
func _recheck_due(p: GiantPlayer) -> bool:
	if _frame - _began >= RECHECK_IDLE_FRAMES or Quests.state_revision != _rev:
		return true
	if get_tree().get_node_count_in_group("interactables") != _todo_size:
		return true
	var at := p.global_position
	return Vector2(at.x - _at.x, at.z - _at.z).length() > RECHECK_MOVE_M


## BUG2: starts a recheck: every interactable now, read in the context and quests of now.
func _begin_recheck() -> void:
	_todo = []
	_rev = Quests.state_revision
	var p := player()
	_at = p.global_position if p != null else Vector3.INF
	for n: Node in get_tree().get_nodes_in_group("interactables"):
		_todo.append(n.get_instance_id())
	_todo_size = _todo.size()
	_ctx = Quests.condition_context()
	_quests = QuestMarks.quest_view()
	_prep = QuestMarks.prepared()
	# things gone from the game lose their marks now
	for id: int in _marks.keys():
		if not is_instance_valid(instance_from_id(id)):
			_marks.erase(id)
			_heads.erase(id)


## BUG2: looks at up to `count` more things of the recheck under way: each one's mark (or none) set.
func _recheck_some(p: GiantPlayer, reach: float, count: int) -> void:
	var n := 0
	while not _todo.is_empty() and n < count:
		var id: int = _todo.pop_back()
		n += 1
		var t := instance_from_id(id) as Interactable
		var m := ""
		if t != null and is_instance_valid(t) and t.is_inside_tree() and _flat(t.global_position, p.global_position) <= reach:
			m = QuestMarks.mark_for_interactable(t, p, _ctx, _quests, _prep)
		if m != "":
			_marks[id] = m
			if not t is NpcTalker:
				_heads[id] = thing_head(t)
		else:
			_marks.erase(id)
			_heads.erase(id)


## Marks `shown` (far first) moved apart where two would cover each other (two speakers in a line from a far
## camera): the nearer keeps its place, a farther one steps sideways - most of a glyph's height at a time,
## alternating right and left - until it is clear (at most four steps).
static func declutter(shown: Array, px: float) -> Array:
	var placed: Array = []   # near first
	for k in range(shown.size() - 1, -1, -1):
		var s: Dictionary = (shown[k] as Dictionary).duplicate()
		var base: Vector2 = s.screen
		for step in 5:
			var clash := false
			for q: Dictionary in placed:
				var d: Vector2 = (q.screen as Vector2) - (s.screen as Vector2)
				if absf(d.x) < px * 0.7 and absf(d.y) < px:
					clash = true
					break
			if not clash:
				break
			var side := 1.0 if step % 2 == 0 else -1.0
			s.screen = base + Vector2(side * px * 0.75 * (floorf(step * 0.5) + 1.0), 0.0)
		placed.append(s)
	placed.reverse()
	return placed


## Where the mark stands: over the head of the actor the talker speaks for (its entity's actor, when it stands
## near the talker), else TALKER_HEAD_M over the talker.
static func head_of(t: NpcTalker) -> Vector3:
	var e := Sim.get_entity(t.resolved_npc_id())
	if e != null and e.actor != null and is_instance_valid(e.actor) and e.actor.is_inside_tree() \
			and _flat(e.actor.global_position, t.global_position) < 40.0:
		var h := e.combatant.height_m if e.combatant != null else 1.8
		return e.actor.global_position + Vector3.UP * (h + HEAD_GAP_M)
	return t.global_position + Vector3.UP * TALKER_HEAD_M


## H6: where a thing's mark stands: over the top of the meshes under it (or under its parent, when it has none of
## its own: a beacon's tower, a rockfall), at most THING_TOP_MAX_M over it; else THING_HEAD_M over it.
static func thing_head(it: Node3D) -> Vector3:
	var top := -INF
	for root: Node in [it, it.get_parent()]:
		if not root is Node3D:
			continue
		var seen := 0
		var stack: Array = [root]
		while not stack.is_empty() and seen < THING_NODES:
			var n: Node = stack.pop_back()
			seen += 1
			if n is VisualInstance3D and (n as VisualInstance3D).visible:
				var vi := n as VisualInstance3D
				var box := vi.global_transform * vi.get_aabb()
				top = maxf(top, box.end.y)
			stack.append_array(n.get_children())
		if top > -INF:
			break
	if top == -INF:
		return it.global_position + Vector3.UP * THING_HEAD_M
	return Vector3(it.global_position.x, minf(top, it.global_position.y + THING_TOP_MAX_M) + HEAD_GAP_M, it.global_position.z)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _draw() -> void:
	for s: Dictionary in _shown:
		draw_glyph(self, str(s.mark), s.screen, float(s.height_px))


## Draws glyph `mark` ("!" or "?") `height` px tall with its foot centred on `foot`: the dark rim, then the gold.
## U1: a glyph in `color` on the dark rim (the mini-map's grey "?" of a place not yet found).
static func draw_glyph_colored(ci: CanvasItem, mark: String, foot: Vector2, height: float, color: Color) -> void:
	var rects: Array = GLYPHS.get(mark, [])
	var u := height / 10.0
	var top := foot - Vector2(0.0, height)
	for pass_i in 2:
		var grow := RIM_PX * 0.75 if pass_i == 0 else 0.0
		for r: Array in rects:
			var rr := Rect2(top + Vector2(float(r[0]), float(r[1])) * u, Vector2(float(r[2]), float(r[3])) * u)
			ci.draw_rect(rr.grow(grow), RIM if pass_i == 0 else color)


static func draw_glyph(ci: CanvasItem, mark: String, foot: Vector2, height: float) -> void:
	var rects: Array = GLYPHS.get(mark, [])
	var u := height / 10.0
	var top := foot - Vector2(0.0, height)
	for pass_i in 2:
		var grow := RIM_PX if pass_i == 0 else 0.0
		var col := RIM if pass_i == 0 else (WAIT_COL if mark == QuestMarks.WAIT else GOLD)
		for r: Array in rects:
			var rr := Rect2(top + Vector2(float(r[0]), float(r[1])) * u, Vector2(float(r[2]), float(r[3])) * u)
			ci.draw_rect(rr.grow(grow), col)
