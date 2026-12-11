class_name HudCompass
extends HudWidget
## The compass (P27; plan M6-M9 §2.14, §3.10 design 3): a heading strip at the top centre,
## (-HALF_WIDTH..HALF_WIDTH, 4..34), turned with the camera: ticks every 15 degrees and N, E, S, W,
## and on it
##   * the tracked quest's objective as gold diamonds - one per marker of a multi-marker stage
##     (Quests.tracked_objective()'s positions) - held at the strip's ends when they are behind;
##   * up to LEAD_LIMIT leads (Quests.leads(): the main thread's markers while another quest is
##     tracked) as hollow diamonds;
##   * the MAX_POIS nearest POIs on the map (Discovery: found or revealed) within RADIUS_M (unscaled,
##     whatever the giant's size) whose record has compass: true, as small squares in their kind's
##     colour;
##   * undiscovered POIs as an empty grey square (FU1; a grey "?" before): within UNKNOWN_M, or within SKYLINE_UNKNOWN_M when their landmark is
##     on the skyline (at most MAX_POIS, nearest first);
##   * the map pin (map.pin) as a red pin, at any distance, on the level it was placed on;
##   * H6 (decision H6-3): the QUEST_LIMIT nearest people within QUEST_M whose conversation would start a quest
##     ("!") or hand a stage in ("?") now (QuestMarks.world_marks, worked out again every QUEST_FRAMES frames), as
##     the HUD's own gold glyph with its dark rim, QUEST_PX tall - not the grey letter "?" of a place not yet found;
##     one that would stand on the tracked objective's diamond is left out (the diamond says it already);
##   * C5 fix-up: the pinned recipe's missing materials at their nearest known place (CraftMarks.material_marks, at any
##     distance) as a small green sack, and the fallen titans' remains ready to harvest within QUEST_M as a low heap
##     with a glint (CraftMarks.remains_marks) - worked out with the quest marks (CraftMarks.refresh: the mini-map and
##     the tracker read them from there).
## Hidden where the level has no world index (the sandbox, the title) and while the HUD is hidden.
## Drawn by HudKit's rules: every mark a rectangle on the HUD's rectangle layer, the letters and "?"
## shadowed text on the small text layer.
## Read API: markers_now(), heading_now(), visible_text(); the geometry is static (markers_for,
## heading_of, bearing_of, offset_deg).
## P39f (FOLLOWUPS: "compass markers draw over its direction letters"): the strip has two rows - the marks
## (diamonds, squares, the pin and the "?") on the upper one round MARK_Y, the letters on the lower one at
## LETTER_BASELINE - so no mark ever covers a letter, whatever the bearing (a red pin sat on the N of "NE",
## "?" on "NW" and "E"). The strip is 30 px tall (4..34; it was 24), still 10 px above the target frame and
## the boss bar; the ticks stand between the letters. mark_rect() and letter_rect() are where each is drawn.

## GUIDE1 (the new-player audit, finding 19: seven or more marks): the clean HUD draws only the current goal (the
## tracked objective's diamonds), up to CLEAN_UNKNOWN places nearby not found yet, the map pin and a pinned recipe's
## materials (clean_markers); markers_now() still has every mark, and the full HUD draws them all.
const CLEAN_KINDS := ["objective", "unknown", "pin", "material", "feat"]   # FEATS1: a feat stone near him
const CLEAN_UNKNOWN := 2
const HALF_WIDTH := 270.0
const TOP := 4.0
const HEIGHT := 30.0
## P39f: the marks' row (its centre, px from the strip's top) and the letters' baseline; a letter's ink is
## LETTER_CAP_PX tall above its baseline (HudKit.SMALL caps in the HUD's font).
const MARK_Y := 9.0
const LETTER_BASELINE := 27.0
const LETTER_CAP_PX := 9.0
## The strip spans the heading +- FIELD_DEG / 2.
const FIELD_DEG := 180.0
const RADIUS_M := 600.0
const MAX_POIS := 6
const UNKNOWN_M := 250.0
const SKYLINE_UNKNOWN_M := 1000.0
const LEAD_LIMIT := 3
const QUEST_M := 600.0
const QUEST_LIMIT := 3
const QUEST_PX := 13.0
const QUEST_FRAMES := 30
## Ends of the strip where held objective diamonds sit (px from the centre).
const EDGE_PX := HALF_WIDTH - 10.0

const BG := Color(0.05, 0.06, 0.08, 0.62)
const TICK := Color(0.85, 0.87, 0.9, 0.55)
const NORTH := Color(1.0, 0.45, 0.35)
const OBJECTIVE := Color(1.0, 0.82, 0.30)
const LEAD := Color(1.0, 0.86, 0.55, 0.9)
const PIN := Color(1.0, 0.36, 0.32)
## GROW1: the mark of the shrine that can grow him (an upward arrow).
const GROW := Color(0.55, 1.0, 0.55)
## FEATS1: the mark of a giant feat's stone near him (a small four-pointed star; only within GiantFeat.NEAR_M).
const FEAT := Color(1.0, 0.72, 0.25)
const UNKNOWN := Color(0.80, 0.82, 0.86)
## POI kind -> its square's colour.
const KIND_COLORS := {
	"settlement": Color(0.95, 0.85, 0.55), "shrine": Color(0.55, 0.85, 1.0), "waystone": Color(0.55, 0.85, 1.0),
	"ruin": Color(0.75, 0.70, 0.62), "landmark": Color(0.85, 0.80, 0.70), "camp": Color(1.0, 0.55, 0.40),
	"lair": Color(1.0, 0.45, 0.35), "boss": Color(1.0, 0.35, 0.30), "forge": Color(1.0, 0.65, 0.30),
	"gate": Color(0.80, 0.75, 0.90), "vista": Color(0.70, 0.95, 0.70), "exit": Color(0.95, 0.95, 0.95),
	"secret": Color(0.70, 0.60, 0.90),
}

var _strip: Control
var _letters: Control
var _markers: Array = []
var _heading := 0.0
var _pois: Dictionary = {}
var _pois_level := "~"
var _quest_marks: Array = []   # QuestMarks.world_marks() of the level being played (H6)
var _quest_frame := 0
var _quest_job := {}   # BUG2: QuestMarks.world_marks_job() under way ({} when none)
## BUG2: the most time a frame gives the quest marks' job (µs; at least one conversation is read a frame; PERF3: 400, was 600).
const QUEST_BUDGET_US := 400
## PERF3: the marks are chosen again at least this often (frames), and as soon as the giant has moved CHOOSE_MOVE_M.
const CHOOSE_FRAMES := 10
const CHOOSE_MOVE_M := 2.0
var _candidates: Array = []
var _chosen_inputs: Array = []
var _chosen_at := Vector3.INF
var _choose_frame := 0
var _choose_due := true
var _drawn_heading := INF
## BUG2: the job's first piece waits this many frames after it began (off the frame the quest-giver marks make their
## own preparation, QuestGiverMarks: one frame after theirs begins).
const QUEST_FIRST_STEP := 3
## PERF4: the quest marks are worked out again at least this often (frames) while nothing they read changes.
const QUEST_REFRESH_FRAMES := 300
var _quest_rev := -1
var _quest_level := "~"
var _quest_began := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_strip = Control.new()
	_strip.name = "Strip"
	_strip.draw.connect(_draw_strip)
	_strip.anchor_left = 0.5
	_strip.anchor_right = 0.5
	_strip.offset_left = -HALF_WIDTH
	_strip.offset_right = HALF_WIDTH
	_strip.offset_top = TOP
	_strip.offset_bottom = TOP + HEIGHT
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.visible = false
	add_child(_strip)
	_letters = Control.new()
	_letters.name = "Letters"
	_letters.draw.connect(_draw_letters)
	_letters.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_letters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	HudKit.set_z(_letters, HudKit.text_z(HudKit.SMALL))
	_strip.add_child(_letters)
	Events.flag_changed.connect(_on_flag_changed)   # PERF3


func _process(_delta: float) -> void:
	var p := player()
	var idx := Quests.level_index()
	if p == null or idx == null or p.camera_rig == null or not p.is_inside_tree():
		_strip.visible = false
		_markers = []
		_choose_due = true
		return
	_strip.visible = true
	var level_id := idx.level_id
	if level_id != _pois_level:
		_pois_level = level_id
		var d := Discovery.of_tree(get_tree())
		_pois = d.pois if d != null and d.level_id == level_id else Discovery.poi_table(level_id)
		_choose_due = true
	var offset := level_offset(self)
	var pos := p.global_position - offset
	_heading = heading_of(p.camera_rig.yaw)
	var objective := Quests.tracked_objective_memo() if Quests.is_active() else {}
	var leads: Array = []
	if Quests.is_active():
		for l: Dictionary in Quests.leads_memo():
			leads.append({"marker_id": l.marker_id, "position": (l.position as Vector3) - offset})
	# PERF4: a new round of the level's quest marks only when something they read changed (Quests.state_revision: a
	# quest, a flag, an item, a death, the growth; or the level) - at most every QUEST_FRAMES frames - or every
	# QUEST_REFRESH_FRAMES frames anyway (they were worked out again twice a second, a few milliseconds a second in
	# the browser for nothing)
	var since := _quest_frame - _quest_began
	if _quest_frame == 0 or (_quest_job.is_empty() and since >= QUEST_FRAMES and (since >= QUEST_REFRESH_FRAMES
			or Quests.state_revision != _quest_rev or level_id != _quest_level)):
		# BUG2: the level's quest marks worked out over the next frames, a little each (all at once took a few
		# milliseconds of one frame twice a second); the first ones (a level loaded, a test) at once. PERF3: a new
		# round starts only once the last one is done (on a slow computer a round can take more than QUEST_FRAMES
		# frames of QUEST_BUDGET_US each, and starting it again each time never finished it)
		_quest_job = QuestMarks.world_marks_job(level_id)
		_quest_rev = Quests.state_revision
		_quest_level = level_id
		_quest_began = _quest_frame
		if _quest_frame == 0:
			CraftMarks.refresh(level_id, pos)
			QuestMarks.world_marks_step(_quest_job, -1)
			_quest_marks = _quest_job.out
			_quest_job = {}
			_choose_due = true
	elif _quest_frame % QUEST_FRAMES == QUEST_FRAMES / 2:
		CraftMarks.refresh(level_id, pos)   # BUG2: on a frame of its own
		_choose_due = true
	elif since >= QUEST_FIRST_STEP and not _quest_job.is_empty() \
			and QuestMarks.world_marks_step(_quest_job, QUEST_BUDGET_US):
		_quest_marks = _quest_job.out
		_quest_job = {}
		_choose_due = true
	_quest_frame += 1
	# PERF3: the marks are chosen again (marker_candidates: every place of the level read) only when something they
	# depend on changed - the level, a flag, the objective, the leads, the pin, the quest marks, the growth shrine, the
	# giant moved CHOOSE_MOVE_M - or every CHOOSE_FRAMES frames; each frame they are only placed for the heading
	var grow := GrowOverlay.compass_target - offset if GrowOverlay.compass_target.is_finite() else Vector3.INF
	var pin := Discovery.pin_on(WorldState.flags, level_id)
	var inputs := [level_id, objective, leads, pin, grow]
	_choose_frame += 1
	if _choose_due or _choose_frame >= CHOOSE_FRAMES or inputs != _chosen_inputs \
			or Vector2(pos.x - _chosen_at.x, pos.z - _chosen_at.z).length() > CHOOSE_MOVE_M:
		var craft := CraftMarks.now()
		_candidates = marker_candidates(pos, _pois, WorldState.flags, objective_positions(objective, offset), leads, pin,
			_quest_marks, craft.materials, craft.remains, grow)   # GROW1
		_candidates.append_array(feat_candidates(GiantFeat.near(get_tree(), pos, offset)))   # FEATS1
		_chosen_inputs = inputs
		_chosen_at = pos
		_choose_frame = 0
		_choose_due = false
		_placed_due = true
	# PERF4: placed again only when the marks were chosen again, the view turned or the giant moved (a giant standing
	# still with the camera at rest kept placing every mark each frame)
	if not _placed_due and absf(_heading - _placed_heading) < PLACE_TURN_DEG \
			and pos.distance_squared_to(_placed_at) < PLACE_MOVE_M * PLACE_MOVE_M:
		return
	_placed_due = false
	_placed_heading = _heading
	_placed_at = pos
	var placed := place_candidates(pos, _heading, _candidates)
	if placed != _markers or absf(_heading - _drawn_heading) > 0.01:
		_markers = placed
		_drawn_heading = _heading
		_strip.queue_redraw()
		_letters.queue_redraw()


## PERF4: the marks are placed again when the heading turned this far (degrees) or the giant moved this far.
const PLACE_TURN_DEG := 0.001
const PLACE_MOVE_M := 0.05
var _placed_due := true
var _placed_heading := INF
var _placed_at := Vector3.INF


## PERF3: chooses the marks again on the next frame (a flag changed: a place found, the pin moved).
func _on_flag_changed(_tick: int, _id: String, _value: Variant) -> void:
	_choose_due = true


func layout_controls() -> Dictionary:
	return {"compass": _strip}


## GUIDE1: the marks drawn now - every mark in the full HUD, clean_markers() in the clean one.
func drawn_markers() -> Array:
	if _strip == null or not _strip.visible:
		return []
	return clean_markers(_markers) if Hud.clean() else _markers


## GUIDE1: the clean HUD's marks of `markers` (markers_for's order kept): the CLEAN_KINDS, the nearest CLEAN_UNKNOWN
## unknown places only.
static func clean_markers(markers: Array) -> Array:
	var unknown: Array = []
	for m: Dictionary in markers:
		if str(m.kind) == "unknown":
			unknown.append([float(m.distance), str(m.id)])
	unknown.sort()
	var keep := {}
	for pair: Array in unknown.slice(0, CLEAN_UNKNOWN):
		keep[pair[1]] = true
	var out: Array = []
	for m: Dictionary in markers:
		var kind := str(m.kind)
		if kind in CLEAN_KINDS and (kind != "unknown" or keep.has(str(m.id))):
			out.append(m)
	return out


## The marks on the strip now ([] while hidden): see markers_for.
func markers_now() -> Array:
	return _markers if _strip != null and _strip.visible else []


## U1: the POI table and the people's quest marks the compass holds now (the mini-map reads them: worked out once).
func pois_now() -> Dictionary:
	return _pois


func quest_marks_now() -> Array:
	return _quest_marks


## The heading shown now (degrees clockwise from north).
func heading_now() -> float:
	return _heading


## "N 12 | objective -30 | ? 45 | ..." (tests, logs; "" while hidden).
func visible_text() -> String:
	if _strip == null or not _strip.visible:
		return ""
	var parts := PackedStringArray(["%s %d" % [cardinal(_heading), roundi(_heading)]])
	for m: Dictionary in _markers:
		parts.append("%s %d" % [m.kind, roundi(float(m.offset))])
	return " | ".join(parts)


# --------------------------------------------------------------------------- geometry (pure)

## The heading of a camera yaw (Godot's: 0 faces -Z, north), in degrees clockwise from north, 0..360.
static func heading_of(yaw: float) -> float:
	return fposmod(-rad_to_deg(yaw), 360.0)


## The bearing from `from` to `to` on the ground plane, degrees clockwise from north (-Z), 0..360.
static func bearing_of(from: Vector3, to: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(to.x - from.x, -(to.z - from.z))), 360.0)


## How far a bearing lies right (+) or left (-) of the heading, -180..180.
static func offset_deg(bearing: float, heading: float) -> float:
	return wrapf(bearing - heading, -180.0, 180.0)


## The strip's x (px from its centre) of an offset; INF outside the field.
static func x_of(offset: float) -> float:
	if absf(offset) > FIELD_DEG * 0.5:
		return INF
	return offset / (FIELD_DEG * 0.5) * HALF_WIDTH


## "N", "NE", ... for a heading.
static func cardinal(heading: float) -> String:
	var names := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	return names[int(roundf(fposmod(heading, 360.0) / 45.0)) % 8]


## The positions a tracked objective points at (level space): every marker of a multi-marker stage,
## else its position ([] without one).
static func objective_positions(objective: Dictionary, root_offset := Vector3.ZERO) -> Array:
	var out: Array = []
	var positions: Variant = objective.get("positions", [])
	if typeof(positions) == TYPE_ARRAY and (positions as Array).size() > 1:
		for v: Variant in positions:
			if typeof(v) == TYPE_VECTOR3 and (v as Vector3).is_finite():
				out.append((v as Vector3) - root_offset)
	if out.is_empty():
		var p: Variant = objective.get("position", Vector3.INF)
		if typeof(p) == TYPE_VECTOR3 and (p as Vector3).is_finite():
			out.append((p as Vector3) - root_offset)
	return out


## The marks of the strip for a giant at `pos` (level space) facing `heading`: [{"kind" (objective |
## lead | poi | unknown | pin), "id", "bearing", "offset" (-180..180), "x" (px from the centre; held
## objectives at +-EDGE_PX), "held" (an objective outside the field), "distance", "color"}], in the
## order they are drawn (POIs and unknowns, then the pin, the leads and the objectives on top).
## `pois`: Discovery.poi_table(); `objectives`: positions (objective_positions); `leads`:
## [{"marker_id", "position"}]; `pin`: Vector2 (x, z) or Vector2.INF; `quests` (H6): QuestMarks.world_marks()
## [{"id", "mark", "position"}] - kind "quest", with its "mark", drawn after the POIs. C5 fix-up: `materials`
## (CraftMarks.material_marks) - kind "material", "id" the item, at any distance, not where the giant stands in its
## region ("here"); `remains` (CraftMarks.remains_marks) - kind "remains", "id" the titan, the ready ones within QUEST_M.
static func markers_for(pos: Vector3, heading: float, pois: Dictionary, flags: Dictionary, objectives: Array,
		leads: Array, pin: Vector2, quests: Array = [], materials: Array = [], remains: Array = [],
		grow := Vector3.INF) -> Array:
	return place_candidates(pos, heading, marker_candidates(pos, pois, flags, objectives, leads, pin, quests, materials,
		remains, grow))


## PERF3: what markers_for chooses, whatever the heading: every mark it could draw from `pos` - the nearest known and
## unknown places, every person's quest mark within QUEST_M (nearest first), the remains, the materials, the pin, the
## leads, the objectives and the growth shrine - as [{"kind", "id", "to" (level space), "hold", "color", and "poi_kind"
## or "mark"}] in markers_for's order. The choice of places changes only as the giant moves, the flags change or the
## quests do, so the compass makes it again a few times a second (_process) and places it every frame.
static func marker_candidates(pos: Vector3, pois: Dictionary, flags: Dictionary, objectives: Array,
		leads: Array, pin: Vector2, quests: Array = [], materials: Array = [], remains: Array = [],
		grow := Vector3.INF) -> Array:
	var out: Array = []
	var known: Array = []
	var unknown: Array = []
	for id: String in pois:
		var info: Dictionary = pois[id]
		if not bool(info.get("compass", true)) or str(info.get("kind", "")) == "secret":
			continue
		var at: Vector3 = info.position
		if not at.is_finite():
			continue
		var d := Discovery.flat_distance(pos, at)
		if Discovery.is_known(flags, id):
			if d <= RADIUS_M:
				known.append([d, id])
		elif d <= UNKNOWN_M or (bool(info.get("skyline", false)) and d <= SKYLINE_UNKNOWN_M):
			unknown.append([d, id])
	known.sort()
	unknown.sort()
	for pair: Array in known.slice(0, MAX_POIS):
		var info: Dictionary = pois[pair[1]]
		out.append({"kind": "poi", "id": str(pair[1]), "to": info.position, "hold": false,
			"color": KIND_COLORS.get(str(info.get("kind", "")), UNKNOWN), "poi_kind": str(info.get("kind", ""))})
	for pair: Array in unknown.slice(0, MAX_POIS):
		out.append({"kind": "unknown", "id": str(pair[1]), "to": (pois[pair[1]] as Dictionary).position, "hold": false,
			"color": UNKNOWN})
	var near_quests: Array = []
	for i in quests.size():
		var q: Dictionary = quests[i]
		var d := Discovery.flat_distance(pos, q.position)
		if d <= QUEST_M:
			near_quests.append([d, i])
	near_quests.sort()
	for pair: Array in near_quests:
		var q: Dictionary = quests[pair[1]]
		out.append({"kind": "quest", "id": str(q.id), "to": q.position, "hold": false, "color": HudQuestGiverMarks.GOLD,
			"mark": str(q.mark)})
	for r: Variant in remains:
		if typeof(r) == TYPE_DICTIONARY and bool(r.get("ready", false)) \
				and Discovery.flat_distance(pos, r.position) <= QUEST_M:
			out.append({"kind": "remains", "id": str(r.get("titan", "")), "to": r.position, "hold": false,
				"color": CraftMarks.REMAINS})
	for m: Variant in materials:
		if typeof(m) == TYPE_DICTIONARY and not bool(m.get("here", false)):
			out.append({"kind": "material", "id": str(m.get("item", "")), "to": m.position, "hold": false,
				"color": CraftMarks.MATERIAL})
	if pin.is_finite():
		out.append({"kind": "pin", "id": Discovery.PIN_FLAG, "to": Vector3(pin.x, INF, pin.y), "hold": false, "color": PIN})
	for l: Variant in leads.slice(0, LEAD_LIMIT):
		if typeof(l) == TYPE_DICTIONARY and typeof((l as Dictionary).get("position")) == TYPE_VECTOR3:
			out.append({"kind": "lead", "id": str(l.get("marker_id", "")), "to": l.position, "hold": false, "color": LEAD})
	for i in objectives.size():
		out.append({"kind": "objective", "id": "objective_%d" % i, "to": objectives[i], "hold": true, "color": OBJECTIVE})
	if grow.is_finite():   # GROW1: the shrine that can grow him (held at the strip's end when behind)
		out.append({"kind": "grow", "id": "grow", "to": grow, "hold": true, "color": GROW})
	return out


## PERF3: the marks of `candidates` (marker_candidates, feat_candidates) for a giant at `pos` facing `heading`, as
## markers_for gives them: the ones in the field (the held ones at the strip's ends), at most QUEST_LIMIT people's
## quest marks, nearest first, leaving out one that would stand on an objective's diamond.
static func place_candidates(pos: Vector3, heading: float, candidates: Array) -> Array:
	var out: Array = []
	var objective_x: Array = []
	for c: Dictionary in candidates:
		if str(c.kind) == "objective":
			objective_x.append(x_of(offset_deg(bearing_of(pos, c.to), heading)))
	var shown_quests := 0
	for c: Dictionary in candidates:
		var kind := str(c.kind)
		var to: Vector3 = c.to
		if kind == "pin":
			to = Vector3(to.x, pos.y, to.z)
		if kind == "quest":
			if shown_quests >= QUEST_LIMIT:
				continue
			var x := x_of(offset_deg(bearing_of(pos, to), heading))
			var on_objective := false
			for ox: float in objective_x:
				if is_finite(ox) and absf(ox - x) < 8.0:
					on_objective = true
			if on_objective:
				continue
		var before := out.size()
		_add(out, kind, str(c.id), pos, to, heading, bool(c.hold), c.color)
		if out.size() > before:
			if c.has("poi_kind"):
				out[-1]["poi_kind"] = c.poi_kind   # C3: a forge's and a waystone's own marks
			if kind == "quest":
				out[-1]["mark"] = c.mark
				shown_quests += 1
	return out


## PERF3: the feat stones `feats` (GiantFeat.near) as candidates (feat_markers' marks: place_candidates).
static func feat_candidates(feats: Array) -> Array:
	var out: Array = []
	for f: Dictionary in feats:
		out.append({"kind": "feat", "id": str(f.id), "to": f.position, "hold": false, "color": FEAT})
	return out


## FEATS1: the marks of the feat stones `feats` (GiantFeat.near: {"id", "position"} in level space) seen from `pos`.
static func feat_markers(pos: Vector3, heading: float, feats: Array) -> Array:
	var out: Array = []
	for f: Dictionary in feats:
		_add(out, "feat", str(f.id), pos, f.position, heading, false, FEAT)
	return out


static func _add(out: Array, kind: String, id: String, from: Vector3, to: Vector3, heading: float, hold: bool,
		color: Color) -> void:
	var bearing := bearing_of(from, to)
	var off := offset_deg(bearing, heading)
	var x := x_of(off)
	var held := false
	if not is_finite(x):
		if not hold:
			return
		x = EDGE_PX * signf(off) if off != 0.0 else EDGE_PX
		held = true
	out.append({"kind": kind, "id": id, "bearing": bearing, "offset": off, "x": x, "held": held,
		"distance": Discovery.flat_distance(from, to), "color": color})


# --------------------------------------------------------------------------- drawing
# The strip and the letters are plain Controls drawn from their draw signals (their own canvas items:
# the strip on the HUD's rectangle layer, the letters on the small text layer).

## The strip: its band, ticks, the centre notch and every mark - rectangles only.
func _draw_strip() -> void:
	var s := _strip
	var w := s.size.x
	var h := s.size.y
	var cx := w * 0.5
	s.draw_rect(Rect2(Vector2.ZERO, s.size), BG)
	s.draw_rect(Rect2(0, h - 1.0, w, 1.0), Color(1, 1, 1, 0.12))
	var deg := int(floor((_heading - FIELD_DEG * 0.5) / 15.0)) * 15
	while deg <= int(ceil(_heading + FIELD_DEG * 0.5)):
		var x := x_of(offset_deg(float(deg), _heading))
		# P39f: the letters stand at every 45 degrees, the ticks between them
		if is_finite(x) and posmod(deg, 45) != 0:
			s.draw_rect(Rect2(cx + x - 0.5, h - 4.0, 1.0, 3.0), TICK)
		deg += 15
	# the centre notch: the way the camera looks
	s.draw_rect(Rect2(cx - 1.0, 0.0, 2.0, 5.0), Color(1, 1, 1, 0.85))
	for m: Dictionary in drawn_markers():
		var x := cx + float(m.x)
		var c: Color = m.color
		var mid := Vector2(x, MARK_Y)
		# P39f: every mark on the upper row, inside mark_rect(kind, x)
		match str(m.kind):
			"objective":
				HudKit.draw_diamond(s, mid, 7.0, Color(0, 0, 0, 0.55))
				HudKit.draw_diamond(s, mid, 5.5, c if not bool(m.held) else Color(c.r, c.g, c.b, 0.6))
			"lead":
				HudKit.draw_diamond_outline(s, mid, 5.0, c, 2.0)
			"poi":
				match str(m.get("poi_kind", "")):
					"forge":   # C3: an anvil
						s.draw_rect(Rect2(x - 5.0, MARK_Y - 4.0, 10.0, 8.0), Color(0, 0, 0, 0.55))
						s.draw_rect(Rect2(x - 4.0, MARK_Y - 3.0, 8.0, 2.0), c)
						s.draw_rect(Rect2(x - 1.0, MARK_Y - 1.0, 2.0, 2.0), c)
						s.draw_rect(Rect2(x - 3.0, MARK_Y + 1.0, 6.0, 2.0), c)
					"waystone":   # C3: a standing stone
						s.draw_rect(Rect2(x - 3.0, MARK_Y - 4.0, 6.0, 8.0), Color(0, 0, 0, 0.55))
						s.draw_rect(Rect2(x - 2.0, MARK_Y - 3.0, 4.0, 6.0), c)
					_:
						s.draw_rect(Rect2(x - 4.0, MARK_Y - 4.0, 8.0, 8.0), Color(0, 0, 0, 0.55))
						s.draw_rect(Rect2(x - 3.0, MARK_Y - 3.0, 6.0, 6.0), c)
			"quest":   # H6: the HUD's "!" / "?" glyph, its foot just under the marks' row
				HudQuestGiverMarks.draw_glyph(s, str(m.get("mark", "!")), Vector2(x, MARK_Y + QUEST_PX * 0.5), QUEST_PX)
			"pin":
				s.draw_rect(Rect2(x - 1.0, MARK_Y - 1.0, 2.0, 7.0), Color(0.15, 0.1, 0.1, 0.9))
				HudKit.draw_diamond(s, Vector2(x, MARK_Y - 2.5), 4.5, c)
			"unknown":   # FU1: an empty square (a found place's is filled), not a grey "?" beside the gold one
				HudKit.draw_unknown_place(s, mid, 4.0, UNKNOWN)
			"material":   # C5 fix-up: a small tied sack
				draw_sack(s, Vector2(x, MARK_Y), c)
			"remains":   # C5 fix-up: a low heap with a glint over it
				draw_heap(s, Vector2(x, MARK_Y), c, true)
			"feat":   # FEATS1: a small four-pointed star
				draw_star(s, Vector2(x, MARK_Y), c)
			"grow":   # GROW1: an upward arrow (rectangles: a stem under a stepped head)
				s.draw_rect(Rect2(x - 6.0, MARK_Y - 6.0, 12.0, 13.0), Color(0, 0, 0, 0.55))
				s.draw_rect(Rect2(x - 1.5, MARK_Y - 1.0, 3.0, 7.0), c)
				for k in 4:
					s.draw_rect(Rect2(x - 0.5 - k * 1.25, MARK_Y - 5.0 + k * 1.25, 1.0 + k * 2.5, 1.5), c)


## FEATS1: a feat stone's mark - a four-pointed star centred at `at` (rectangles only: HudKit's rules), 13 x 13 px.
static func draw_star(ci: CanvasItem, at: Vector2, c: Color) -> void:
	ci.draw_rect(Rect2(at.x - 2.5, at.y - 6.5, 5.0, 13.0), Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(at.x - 6.5, at.y - 2.5, 13.0, 5.0), Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(at.x - 1.0, at.y - 5.5, 2.0, 11.0), c)
	ci.draw_rect(Rect2(at.x - 5.5, at.y - 1.0, 11.0, 2.0), c)
	ci.draw_rect(Rect2(at.x - 2.0, at.y - 2.0, 4.0, 4.0), c)


## C5 fix-up: a material's mark - a small tied sack centred at `at` (rectangles only: HudKit's rules), 10 x 12 px.
static func draw_sack(ci: CanvasItem, at: Vector2, c: Color) -> void:
	var x := at.x
	var y := at.y
	ci.draw_rect(Rect2(x - 5.0, y - 5.0, 10.0, 11.0), Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(x - 4.0, y - 1.0, 8.0, 6.0), c)
	ci.draw_rect(Rect2(x - 3.0, y - 2.0, 6.0, 1.0), c)
	ci.draw_rect(Rect2(x - 1.5, y - 4.0, 3.0, 2.0), c.darkened(0.25))
	ci.draw_rect(Rect2(x - 3.0, y - 5.0, 2.0, 1.5), c)
	ci.draw_rect(Rect2(x + 1.0, y - 5.0, 2.0, 1.5), c)


## C5 fix-up: a titan's remains - a low heap centred at `at`, with a small glint over it when `ready` (else dim).
static func draw_heap(ci: CanvasItem, at: Vector2, c: Color, ready: bool) -> void:
	var a := 1.0 if ready else 0.55
	var x := at.x
	var y := at.y
	ci.draw_rect(Rect2(x - 6.0, y - 0.5, 12.0, 6.0), Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(x - 5.0, y + 2.0, 10.0, 3.0), Color(c.r, c.g, c.b, a))
	ci.draw_rect(Rect2(x - 3.0, y + 0.5, 6.0, 2.0), Color(c.r * 0.85, c.g * 0.85, c.b * 0.85, a))
	if ready:
		HudKit.draw_diamond(ci, Vector2(x + 0.5, y - 3.0), 3.5, Color(0, 0, 0, 0.55))
		HudKit.draw_diamond(ci, Vector2(x + 0.5, y - 3.0), 2.5, Color(1.0, 0.95, 0.75))


## The letters N E S W (the in-between ones in grey) on the lower row (P39f; FU1 moved the undiscovered places'
## mark, an empty square, to the marks' layer).
func _draw_letters() -> void:
	var s := _letters
	var cx := s.size.x * 0.5
	var names := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	for k in 8:
		var x := x_of(offset_deg(k * 45.0, _heading))
		if not is_finite(x):
			continue
		var color := NORTH if k == 0 else (Color(0.95, 0.95, 0.97) if k % 2 == 0 else Color(0.7, 0.72, 0.76))
		HudKit.draw_text(s, Vector2(cx + x, LETTER_BASELINE), names[k], HudKit.SMALL, color, true)


## P39f: where a mark of `kind` centred at `x` (px from the strip's left) is drawn, in the strip's coordinates:
## every kind on the marks' row, above the letters' row.
static func mark_rect(kind: String, x: float) -> Rect2:
	match kind:
		"objective":
			return Rect2(x - 7.0, MARK_Y - 7.0, 14.0, 14.0)
		"lead":
			return Rect2(x - 6.0, MARK_Y - 6.0, 12.0, 12.0)
		"poi":
			return Rect2(x - 4.0, MARK_Y - 4.0, 8.0, 8.0)
		"pin":
			return Rect2(x - 4.5, MARK_Y - 7.0, 9.0, 13.0)
		"material":
			return Rect2(x - 5.0, MARK_Y - 5.0, 10.0, 11.0)
		"remains":
			return Rect2(x - 6.0, MARK_Y - 6.5, 12.0, 12.0)
		"unknown":
			return Rect2(x - 5.0, MARK_Y - 5.0, 10.0, 10.0)
		"quest":
			return Rect2(x - 5.0 - HudQuestGiverMarks.RIM_PX, MARK_Y - QUEST_PX * 0.5 - HudQuestGiverMarks.RIM_PX,
				10.0 + 2.0 * HudQuestGiverMarks.RIM_PX, QUEST_PX + 2.0 * HudQuestGiverMarks.RIM_PX)
	return Rect2(x - 7.0, MARK_Y - 7.0, 14.0, 14.0)


## P39f: where a direction letter (`text`, centred at `x`) is drawn: its ink above LETTER_BASELINE, as wide as
## `font` sets it at HudKit.SMALL (plus its 1 px shadow).
static func letter_rect(text: String, x: float, font: Font) -> Rect2:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, HudKit.SMALL).x if font != null else 14.0
	return Rect2(x - w * 0.5, LETTER_BASELINE - LETTER_CAP_PX, w + 1.0, LETTER_CAP_PX + 2.0)
