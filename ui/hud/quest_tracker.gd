extends HudWidget
## The quest tracker (plan §2.10.1, §3.15 design 6; P13): top-right, (-356..-16, 14..132; P39f: see below). The
## main quest's title and current objective, then one side quest - the first of Quests'
## side-quest order: the active village branch, otherwise quest.village, otherwise another (the
## Hollow tutorial). For a few seconds after quest or dialogue XP it adds "+110 XP - Prototype
## pacing: accelerated quest XP" (decision 7). Hidden while quests are inactive (the sandbox) or
## nothing is tracked. Read API: lines_now(), visible_text(). M7 polish: an objective on another
## campaign level adds the door it leads through to its title line (title_of).
## P27 (plan M6-M9 §2.12, §3.10 design 4): the first line follows the tracked quest
## (Quests.tracked_id(): the main quest unless the player tracks another with T / D-pad Left or the
## journal); the second is then the main quest, else the first other quest. Drawn by HudKit's rules
## (no clipping: the lines trim with an ellipsis and the panel fits its region).
## P39f (FOLLOWUPS, "long HUD lines are cut with '...'"): each objective wraps onto up to TEXT_LINES lines (the
## first had two, the second one, so a long step - the crown's oath, Sedge's errand - was cut with "...") and
## the panel is as tall as what it shows (it was a fixed 118 px box), from TOP down: its layout region is its
## tallest (max_height()), and every shipped objective fits it whole (test_hud_layout).
## Play 1 (the owner: "make the questing easy... what is needed"): under each objective a live line of what it
## still needs (Quests.objective_progress: "2 of 5 done", "4 of 6 left to defeat", "Needs level 14 (you are
## level 12)"), one line under each objective. The panel's tallest stays as it was (the region banner sits just below
## it at 720p): an objective with a need line may use one line less (TEXT_LINES - 1; the shipped objectives with a
## count or a growth step take one or two).
## C5: a recipe pinned at a forge shows in the second place (with_pin; CraftGuide.pin_lines: with the fix-up, each
## missing material's nearest place on this level and how far it is - CraftMarks.now(), the compass's).
## The lines are worked out again every QUEST_FRAMES frames, and at once after a quest, flag, item or tracking change
## (the objectives are not cheap to work out, and their words change rarely).
## OPEN1: with the clean HUD (Hud.clean(), the default) the tracker is one short line - what to do now, the tracked
## objective's words on one line (CLEAN_LINES) - without the titles, the need lines, the second quest or the pacing
## note; lines_now() still has every line. "HUD style: Full" shows all of it.
## GUIDE1 (the new-player audit, findings 1 and 17): the clean line wraps onto CLEAN_LINES (2) lines and every shipped
## objective fits them whole (test_guide1: no "..."); a recipe pinned at a forge shows under it, small (its name and
## what is still missing, CLEAN_PIN_LINES lines at most), and quest or dialogue XP shows as a small "+60 XP" for a few
## seconds. The "Prototype pacing" words after the XP show only with the developer tools on (DevFlags.on()).

const PACING_SHOW_S := 4.0
## The lines are worked out again this often (frames; the compass's quest marks' pace), or at once after a change.
const QUEST_FRAMES := 10
## PERF4: the panel's place and size are worked out again at least this often (frames).
const FIT_FRAMES := 5
const MAX_FRAME_S := 0.1
const GOLD := Color(1.0, 0.86, 0.45)
const COMPLETE_TEXT := "Complete. The valley is yours to explore."
## P39f: the panel's top, its text width, and the lines an objective may take (each of the two). U1: under the
## mini-map while it is on (top()), at TOP when it is off.
const TOP := 14.0
const TEXT_WIDTH := 324.0
const TEXT_LINES := 3
const NEED := Color(0.62, 0.86, 0.68)
const CLEAN_LINES := 2
## GUIDE1: the most lines of the pinned recipe's needs in the clean HUD (small text).
const CLEAN_PIN_LINES := 3

var _panel: PanelContainer
var _main_title: Label
var _main_text: Label
var _side_title: Label
var _side_text: Label
var _main_need: Label
var _side_need: Label
var _pacing: Label
var _pacing_left := 0.0
var _lines: Dictionary = {}
var _frame := 0
var _dirty := true
## PERF6: what the lines were last worked out from (lines_inputs).
var _seen: Array = []
var _pinned := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = HudKit.panel(Color(0.05, 0.06, 0.08, 0.72))
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -356
	_panel.offset_right = -16
	_panel.offset_top = top()
	_panel.offset_bottom = top() + 1.0
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_panel.add_child(v)
	_main_title = _line(v, HudKit.SMALL, GOLD)
	_main_text = _line(v, HudKit.TEXT, UiKit.TEXT, TEXT_LINES)
	_main_need = _line(v, HudKit.SMALL, NEED)
	_side_title = _line(v, HudKit.SMALL, UiKit.MUTED)
	_side_text = _line(v, HudKit.TEXT, UiKit.TEXT, TEXT_LINES)
	_side_need = _line(v, HudKit.SMALL, NEED)
	_pacing = _line(v, HudKit.SMALL, GOLD)
	for l: Label in [_main_title, _main_text, _main_need, _side_title, _side_text, _side_need, _pacing]:
		l.visible = false
	_fit_panel()
	_panel.visible = false
	Events.xp_gained.connect(_on_xp_gained)
	Events.quest_started.connect(_mark_dirty.unbind(2))
	Events.quest_stage_changed.connect(_mark_dirty.unbind(3))
	Events.quest_completed.connect(_mark_dirty.unbind(2))
	Events.quest_abandoned.connect(_mark_dirty.unbind(2))
	Events.quest_tracked.connect(_mark_dirty.unbind(1))
	Events.flag_changed.connect(_mark_dirty.unbind(3))
	Events.item_added.connect(_mark_dirty.unbind(4))
	Events.item_removed.connect(_mark_dirty.unbind(4))


## The lines are worked out again on the next frame (a quest, flag, item or tracking change).
func _mark_dirty() -> void:
	_dirty = true


func _line(parent: Control, size: int, color: Color, max_lines := 1) -> Label:
	var l := HudKit.label("", size, color)
	l.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if max_lines > 1 else TextServer.AUTOWRAP_OFF
	l.max_lines_visible = max_lines
	l.add_theme_constant_override("line_spacing", 0)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
	return l


## What the tracker shows for a list of objectives (Quests.objectives(): main first), whether the
## main quest is complete and (P27) the tracked quest: {"main_title", "main_text", "side_title",
## "side_text"} ("" = none). The first line is the tracked quest's objective (else the main
## quest's; else, the main quest done, COMPLETE_TEXT); the second the main quest's when another is
## tracked, else the first other quest's.
static func lines_for(objectives: Array, main_done := false, main_title := "", tracked_id := "") -> Dictionary:
	var out := {"main_title": "", "main_text": "", "side_title": "", "side_text": "", "main_need": "", "side_need": ""}
	var main: Dictionary = {}
	var tracked: Dictionary = {}
	for o: Dictionary in objectives:
		if main.is_empty() and bool(o.get("main", false)):
			main = o
		if tracked.is_empty() and tracked_id != "" and str(o.get("quest_id", "")) == tracked_id:
			tracked = o
	var first: Dictionary = tracked if not tracked.is_empty() else main
	if not first.is_empty():
		out.main_title = title_of(first)
		out.main_text = str(first.get("text", ""))
		out.main_need = str(first.get("progress", ""))
	elif main_done:
		out.main_title = main_title
		out.main_text = COMPLETE_TEXT
	var side: Dictionary = {}
	if not first.is_empty() and not is_same(first, main) and not main.is_empty():
		side = main
	else:
		for o: Dictionary in objectives:
			if not bool(o.get("main", false)) and not is_same(o, first):
				side = o
				break
	if not side.is_empty():
		out.side_title = title_of(side)
		out.side_text = str(side.get("text", ""))
		out.side_need = str(side.get("progress", ""))
	return out


## C5 (docs/systems/C5.md): a recipe pinned at a forge takes the second place (the side quest's): "Make: Frost
## Charm", what is still missing and where it is found, how many of its things are ready.
static func with_pin(lines: Dictionary, pin: Dictionary) -> Dictionary:
	if pin.is_empty():
		return lines
	lines.side_title = str(pin.get("title", ""))
	lines.side_text = str(pin.get("text", ""))
	lines.side_need = str(pin.get("need", ""))
	return lines


## An objective's title line (M7 polish): its quest's title, and when the objective lies on another
## level, the door it leads through ("The Sealed Citadel  -  by the Kings' Door": Quests.objective_for's
## via_text).
static func title_of(o: Dictionary) -> String:
	var title := str(o.get("title", ""))
	var via := str(o.get("via_text", ""))
	return title if via == "" else "%s  -  %s" % [title, via]


func _on_xp_gained(_tick: int, amount: int, source: String, _total: int) -> void:
	if not Quests.is_active() or not Quests.paced_source(source):
		return
	_pacing.text = xp_text(amount, DevFlags.on())
	_pacing_left = PACING_SHOW_S


## GUIDE1: the XP line: "+60 XP" (with the developer tools on, the pacing note after it, as before).
static func xp_text(amount: int, dev: bool) -> String:
	return "+%d XP  -  %s" % [amount, Quests.pacing_label()] if dev else "+%d XP" % amount


func _process(delta: float) -> void:
	if not Quests.is_active():
		_panel.visible = false
		_lines = {}
		_dirty = true
		return
	_frame += 1
	var refreshed := false
	if _dirty or (_frame % QUEST_FRAMES == 0 and lines_stale()):
		_dirty = false
		_seen = lines_inputs()
		_refresh_lines()
		refreshed = true
	if _pacing_left > 0.0:
		_pacing_left -= minf(delta, MAX_FRAME_S)
	var pacing := _pacing_left > 0.0
	if pacing != _pacing.visible:
		refreshed = true
	_pacing.visible = pacing   # GUIDE1: in the clean HUD too (small)
	_panel.visible = _main_text.visible or _side_text.visible or _pacing.visible
	# PERF4: the panel is measured again (its labels' minimum size) when its lines or the pacing line changed, and
	# every few frames for the HUD above it
	if refreshed or _frame % FIT_FRAMES == 0:
		_fit_panel()


## PERF6: what the lines are worked out from, short of the events that mark them dirty: the objectives' memo (its key
## and its drops: the objectives and their need lines are the memo's), the quests' state, the craft marks the
## compass worked out (CraftMarks.now(), a new dictionary each time) and the HUD style.
func lines_inputs() -> Array:
	return [Quests.objective_memo_stamp(), Quests.state_revision, CraftMarks.now(), Hud.clean()]


## PERF6: whether the clock's pass has anything new to show (the lines were worked out every QUEST_FRAMES frames
## from the same memo, a few tenths of a millisecond each time in a town).
func lines_stale() -> bool:
	var now := lines_inputs()
	return _seen.size() != now.size() or now[0] != _seen[0] or now[1] != _seen[1] \
		or not is_same(now[2], _seen[2]) or now[3] != _seen[3]


func _refresh_lines() -> void:
	var main_rec := Quests.quest_record(Quests.main_quest_id)
	var pin := CraftGuide.pin_lines(CraftMarks.now().materials)
	_pinned = not pin.is_empty()
	_lines = with_pin(lines_for(Quests.objectives_memo(), Quests.is_complete(Quests.main_quest_id),
		str(main_rec.get("display_name", "")), Quests.tracked_id()), pin)
	_main_title.text = str(_lines.main_title)
	_main_text.text = str(_lines.main_text)
	_side_title.text = str(_lines.side_title)
	_side_text.text = str(_lines.side_text)
	_main_need.text = str(_lines.main_need)
	_side_need.text = str(_lines.side_need)
	_main_need.visible = _main_need.text != "" and _main_text.text != ""
	_side_need.visible = _side_need.text != "" and _side_text.text != ""
	_main_text.max_lines_visible = TEXT_LINES - (1 if _main_need.visible else 0)
	_side_text.max_lines_visible = TEXT_LINES - (1 if _side_need.visible else 0)
	_main_title.visible = _main_title.text != ""
	_main_text.visible = _main_text.text != ""
	_side_title.visible = _side_title.text != ""
	_side_text.visible = _side_text.text != ""
	_set_small(_side_text, false)
	if Hud.clean():   # OPEN1: one short line (GUIDE1: two lines, and a pinned recipe's needs, small)
		var pinned := _pinned
		for l: Label in [_main_title, _main_need, _side_need]:
			l.visible = false
		_side_title.visible = pinned and _side_title.text != ""
		_side_text.visible = pinned and _side_text.text != ""
		_set_small(_side_text, pinned)
		_main_text.max_lines_visible = CLEAN_LINES


## GUIDE1: the second objective's text small (the clean HUD's pinned recipe) or as the full HUD draws it.
func _set_small(l: Label, small: bool) -> void:
	var want := HudKit.SMALL if small else HudKit.TEXT
	if l.get_theme_font_size("font_size") != want:
		HudKit.set_font_size(l, want)
	var lines := CLEAN_PIN_LINES if small else l.max_lines_visible
	if small and l.max_lines_visible != lines:
		l.max_lines_visible = lines


## P39f: the panel's bottom where its lines end (it grows and shrinks with them; its drawn rect is its
## anchored one).
func _fit_panel() -> void:
	var t := top()
	if not is_equal_approx(_panel.offset_top, t):
		_panel.offset_top = t
	var bottom := t + maxf(_panel.get_combined_minimum_size().y, 1.0)
	if not is_equal_approx(_panel.offset_bottom, bottom):
		_panel.offset_bottom = bottom


## P39f: the panel's tallest height - both titles, TEXT_LINES lines of each objective (Play 1: or one less and a need
## line, which is shorter) and the pacing line,
## with the panel's margins - in this widget's font.
func max_height() -> float:
	var font := get_theme_font("font", "Label")
	var small := font.get_height(HudKit.SMALL) if font != null else 16.0
	var text := font.get_height(HudKit.TEXT) if font != null else 20.0
	var sb := _panel.get_theme_stylebox("panel")
	return 3.0 * small + 2.0 * TEXT_LINES * text + (sb.get_minimum_size().y if sb != null else 0.0)


## P39f: the tracker's region is its tallest rect (layout_controls() gives the panel as drawn now).
func layout_regions(view: Vector2) -> Dictionary:
	var r := HudWidget.anchored_rect(_panel, view)
	return {"quest_tracker": Rect2(r.position.x, top(), r.size.x, max_height())}


## U1: the panel's top - under the mini-map (HudMinimap.bottom_px) while it is on, else TOP.
static func top() -> float:
	return maxf(TOP, HudMinimap.bottom_px())


## The labels of the objectives' texts (tests: whether a text shows whole).
func text_labels() -> Array[Label]:
	return [_main_text, _side_text] as Array[Label]


## The tracker's lines now ({} while hidden).
func lines_now() -> Dictionary:
	return _lines if _panel != null and _panel.visible else {}


## Everything the tracker shows now, one line each ("" while hidden).
func visible_text() -> String:
	if _panel == null or not _panel.visible:
		return ""
	var parts := PackedStringArray()
	for l: Label in [_main_title, _main_text, _main_need, _side_title, _side_text, _side_need, _pacing]:
		if l.visible and l.text != "":
			parts.append(l.text)
	return "\n".join(parts)


func layout_controls() -> Dictionary:
	return {"quest_tracker": _panel}
