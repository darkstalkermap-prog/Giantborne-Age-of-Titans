class_name JournalScreen
extends UiScreen
## The journal (P27; U1 redesign, docs/systems/U1.md §1.6): ScreenStack SCREENS["journal"], opened with J / D-pad Right
## (ScreenStack.HOTKEYS), pausing the game; in play it is the player screen's Journal tab (UiScreen.host: no shade,
## title or Close of its own; J and the tabs are the player screen's). Two columns, as the well-known action RPGs lay it
## out:
##   * on the left the quest list in groups - MAIN (the story: MAIN_IDS and the level's main quest), SIDE (every
##     other active quest; MID1: one with a hint reads like the others) and DONE (the completed ones) - each quest a row with its
##     name, the tracked one marked with a gold diamond; at the foot a NOTES row "World notes" (the oaths settled, the
##     sealed places seen and still shut with the stage they need, and each region's journal_note);
##   * on the right the chosen quest (quest_card()): its name, ONE sentence of what to do now (the current stage's
##     objective; MID1: a stage's waiting_text shows under it as a Hint), a checklist of its steps (ticked when done, the current one
##     lit, how many more are still to come), the reward still to earn, where to go (the region or the door), and two
##     buttons: "Track" (Quests.track: the compass, the mini-map, the objective marker and the tracker follow it) and
##     "Show on map" (tracks it and shows the Map tab centred on its objective).
## Mouse: click a row to choose it (clicking the chosen one tracks it). Keyboard: arrows choose, Enter tracks the
## chosen quest, M shows it on the map. Pad: D-pad chooses, A tracks, X shows it on the map; B / Esc closes. The rows
## and then the two buttons are the focus rows (P16, wrapping).
## Read API for tests: sections() (pure but for the autoloads it reads), quest_card(id), track_button(id) (the quest's
## row), is_marked_tracked(id), select(id), selected_id(), detail_text(), lines(), press_track(id), show_on_map().

const OATHS := [["march", "Brannock's oath"], ["wood", "The Greywood's oath"], ["crown", "The crown's oath"]]
const GOLD := Color(1.0, 0.86, 0.45)
const LIST_W := 340.0
const NOTES_ID := "notes"
## GUIDE1: the Tips row - the whole text of every tip the giant has seen (the clean HUD shows its short form).
const TIPS_ID := "tips"
const TRACK_MARK := "◆ "
## The story's quests (the Valley's, the world's and act two's main thread): the MAIN group.
const MAIN_IDS := ["quest.main", "quest.world_main", "quest.act_two_main"]

var close_button: Button
## The list's rows by quest id (track_button(id)); the notes row is NOTES_ID.
var track_buttons: Dictionary = {}
var track_detail_button: Button
var map_button: Button

var _list: VBoxContainer
var _scroll: ScrollContainer
var _order: Array[Button] = []
var _lines: PackedStringArray = []
var _selected := ""
var _title: Label
var _goal: Label
var _steps: VBoxContainer
var _facts: VBoxContainer
var _detail_lines: PackedStringArray = []
var _buttons_row: HBoxContainer


func _ready() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	if host != null:
		root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(root)
	else:
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.55)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(shade)
		var frame := UiKit.panel(Color(0.07, 0.08, 0.10, 0.97))
		frame.mouse_filter = Control.MOUSE_FILTER_STOP
		frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		frame.offset_left = -560
		frame.offset_right = 560
		frame.offset_top = -320
		frame.offset_bottom = 320
		add_child(frame)
		frame.add_child(root)
		var title := UiKit.label("Journal", 28)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(title)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	# ---- the list
	var left := UiKit.card(UiKit.CARD, 8)
	left.custom_minimum_size = Vector2(LIST_W, 0)
	cols.add_child(left)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	left.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	_scroll.add_child(_list)
	# ---- the chosen quest
	var right := UiKit.card(UiKit.CARD, 18)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(rs)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 10)
	rs.add_child(rv)
	_title = UiKit.label("", UiKit.TITLE_PX, GOLD)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_title)
	_goal = UiKit.body("", 19)
	rv.add_child(_goal)
	var rule := ColorRect.new()
	rule.color = Color(1, 1, 1, 0.08)
	rule.custom_minimum_size = Vector2(0, 1)
	rv.add_child(rule)
	_steps = VBoxContainer.new()
	_steps.add_theme_constant_override("separation", 6)
	rv.add_child(_steps)
	_facts = VBoxContainer.new()
	_facts.add_theme_constant_override("separation", 6)
	rv.add_child(_facts)
	_buttons_row = HBoxContainer.new()
	_buttons_row.add_theme_constant_override("separation", 12)
	rv.add_child(_buttons_row)
	track_detail_button = UiKit.action_button("Track")
	track_detail_button.pressed.connect(func() -> void: press_track(_selected))
	_buttons_row.add_child(track_detail_button)
	map_button = UiKit.action_button("Show on map")
	map_button.pressed.connect(show_on_map)
	_buttons_row.add_child(map_button)
	close_button = UiKit.button("Close", 18)
	close_button.pressed.connect(cancel)
	close_button.visible = host == null
	root.add_child(close_button)
	rebuild()


func on_open() -> void:
	# PERF3: not again in the frame it was built in (_ready builds it; the Giant screen's _ready shows the page and
	# opens it in the same frame: three builds of 40-80 ms each, natively, where one does)
	if _built_frame != Engine.get_process_frames():
		rebuild()


func first_focus() -> Control:
	if track_buttons.has(_selected) and UiNav.focusable(track_buttons[_selected]) and _selected != NOTES_ID:
		return track_buttons[_selected]
	return _order[0] if not _order.is_empty() else close_button


## The list's rows top to bottom, then the chosen quest's two buttons, then Close (P16 rows, wrapping).
func focus_rows() -> Array:
	var rows: Array = []
	for b: Button in _order:
		rows.append([b])
	rows.append([track_detail_button, map_button])
	rows.append([close_button])
	return rows


## The footer: the keys for what can be done now (U1 rule 4).
func nav_hint(pad: bool) -> String:
	if pad:
		return "D-pad: choose     A: track     X: show on map     LB / RB: tabs     B: close"
	return "Arrows: choose     Enter: track     M: show on map     Q / E: tabs     Esc: close"


func _unhandled_input(event: InputEvent) -> void:
	if not is_active():
		return
	var jb := event as InputEventJoypadButton
	var pad_x := jb != null and jb.pressed and jb.button_index == JOY_BUTTON_X
	if pad_x or (event is InputEventKey and event.is_action_pressed("map")):
		if show_on_map():
			get_viewport().set_input_as_handled()
			return
	if host != null:   # (H1: as a page, J is the player screen's)
		return
	if event.is_action_pressed("journal") and not MapScreen.is_ui_direction(event):
		close({"closed": "journal"})
		get_viewport().set_input_as_handled()


# --------------------------------------------------------------------------- content

## What the journal lists now: {"active": [{"id", "title", "text", "step", "steps", "region", "tracked", "group"}],
## "waiting": [the same and "waiting"], "completed": [{"id", "title"}], "oaths": [{"oath", "name", "outcome"}],
## "sealed": [{"id", "name", "stage", "region"}], "regions": [{"id", "name", "note"}]}.
static func sections() -> Dictionary:
	var out := {"active": [], "waiting": [], "completed": [], "oaths": [], "sealed": [], "regions": []}
	var tracked := Quests.tracked_id()
	var idx := Quests.level_index()
	for id in Quests.active_quest_ids():
		var o := Quests.objective_for(id)
		if o.is_empty():
			continue
		# M7 polish: an objective on another level names the door it leads through, not the door's region.
		var via := str(o.get("via_text", ""))
		var row := {"id": id, "title": str(o.get("title", id)), "text": str(o.get("text", "")),
			"step": int(o.get("stage_index", 0)) + 1, "steps": int(o.get("stage_count", 1)),
			"region": via if via != "" else place_name(o.get("position", Vector3.INF), idx), "tracked": id == tracked,
			"group": group_of(id)}
		var waiting := str(o.get("waiting_text", ""))
		if waiting != "":
			row["waiting"] = waiting
			(out.waiting as Array).append(row)
		else:
			(out.active as Array).append(row)
	for rec: Dictionary in Quests.quest_records():
		var id := str(rec.get("id", ""))
		if Quests.quest_state(id) == Quests.COMPLETED:
			(out.completed as Array).append({"id": id, "title": str(rec.get("display_name", id))})
	for oath: Array in OATHS:
		var outcome: Variant = WorldState.get_flag("oath.%s.outcome" % oath[0], "")
		if QuestConditions.truthy(outcome):
			(out.oaths as Array).append({"oath": str(oath[0]), "name": str(oath[1]), "outcome": str(outcome)})
	for rec: Dictionary in GameData.records_of_type("poi"):
		if str(rec.get("kind", "")) != "secret":
			continue
		var id := str(rec.get("id", ""))
		if not QuestConditions.truthy(WorldState.get_flag(Discovery.sealed_seen_flag(id))) \
				or Discovery.seal_open(str(rec.get("seal", ""))):
			continue
		(out.sealed as Array).append({"id": id, "name": str(rec.get("display_name", id)),
			"stage": int(rec.get("min_stage", 0)),
			"region": str(GameData.get_record(str(rec.get("region", ""))).get("display_name", ""))})
	for rec: Dictionary in GameData.records_of_type("region"):
		var note := str(rec.get("journal_note", ""))
		if note != "":
			(out.regions as Array).append({"id": str(rec.id), "name": str(rec.get("display_name", rec.id)), "note": note})
	return out


## "main" for the story's quests (MAIN_IDS and the main quest of the level being played) and (MID1) the titan hunt -
## the game's spine, which the tracker leads with - else "side".
static func group_of(quest_id: String) -> String:
	return "main" if MAIN_IDS.has(quest_id) or quest_id == Quests.main_quest_id or quest_id == TitanHunt.ID else "side"


## The name of the region (the world) or district (the Valley) holding a position ("" when none).
static func place_name(pos: Variant, idx: WorldIndex) -> String:
	if idx == null or typeof(pos) != TYPE_VECTOR3 or not (pos as Vector3).is_finite():
		return ""
	var region := idx.region_at(pos)
	if region != "":
		return str(GameData.get_record(region).get("display_name", region))
	var district := idx.district_at(pos)
	return idx.display_name(district) if district != "" else ""


## The right column's card of quest `quest_id`: {"id", "title", "group", "state" (active | waiting | done), "goal" (one
## sentence), "steps": [{"text", "state" (done | now)}], "more" (steps still to come, unnamed), "reward" (what is
## still to earn, "" none), "where" ("" unknown), "tracked"}. {} for an unknown quest.
static func quest_card(quest_id: String) -> Dictionary:
	var rec := Quests.quest_record(quest_id)
	var o := Quests.objective_for(quest_id)
	var done := Quests.quest_state(quest_id) == Quests.COMPLETED
	if rec.is_empty() and o.is_empty():
		return {}
	var card := {"id": quest_id, "title": str(rec.get("display_name", o.get("title", quest_id))),
		"group": "done" if done else group_of(quest_id), "state": "done" if done else "active", "goal": "",
		"steps": [], "more": 0, "reward": "", "where": "", "tracked": not done and Quests.tracked_id() == quest_id}
	var stages: Array = rec.get("stages", []) if typeof(rec.get("stages")) == TYPE_ARRAY else []
	var now := stages.size() if done else int(o.get("stage_index", 0))
	var steps: Array = []
	for i in mini(now + 1, stages.size()):
		var s: Variant = stages[i]
		var text := str((s as Dictionary).get("objective", "")) if s is Dictionary else ""
		if text == "":
			continue
		steps.append({"text": text, "state": "done" if i < now else "now"})
	if steps.is_empty() and not o.is_empty() and str(o.get("text", "")) != "":
		steps.append({"text": str(o.text), "state": "now"})
	card.steps = steps
	card.more = maxi(0, stages.size() - now - 1) if not done else 0
	if done:
		card.goal = done_note(rec)
	else:
		var text := str(o.get("text", ""))
		card.goal = (text if text.ends_with(".") or text.ends_with("!") or text.ends_with("?") else text + ".") \
			if text != "" else "Keep going."
		# MID1: a stage's waiting_text is a hint, not a wait - the goal stays what to do, the hint goes under it
		var waiting := str(o.get("waiting_text", ""))
		if waiting != "":
			card.state = "waiting"
			card["hint"] = waiting
		var via := str(o.get("via_text", ""))
		card.where = via if via != "" else place_name(o.get("position", Vector3.INF), Quests.level_index())
	card.reward = reward_text(stages, now)
	if done:
		card.reward = reward_text(stages, 0)
	if quest_id == TitanHunt.ID:
		_hunt_card(card, o)
	return card


## MID1: the titan hunt's card - each titan slain a ticked step (by name), the hunted one the step now, how many are
## left, and what each one gives.
static func _hunt_card(card: Dictionary, o: Dictionary) -> void:
	var steps: Array = []
	var left := 0
	for t: Dictionary in ExpansionState.roster():
		if ExpansionState.slain_by_flags(t, WorldState.flags):
			steps.append({"text": "%s slain" % str(t.get("display_name", t.id)), "state": "done"})
		elif not TitanHunt.is_done(t, WorldState.flags):
			left += 1
	if str(o.get("text", "")) != "":
		steps.append({"text": str(o.text), "state": "now"})
		left -= 1
	card.steps = steps
	card.more = maxi(0, left)
	card.reward = HUNT_REWARD


const HUNT_REWARD := "A trophy to wear from every titan"


## J1: the line a completed quest `rec` shows - the first of its done_notes whose condition holds now (an ending
## chosen), else "Done. Well fought.".
static func done_note(rec: Dictionary) -> String:
	var notes: Variant = rec.get("done_notes")
	if typeof(notes) == TYPE_ARRAY:
		var ctx := Quests.condition_context() if Quests.is_active() else {"flags": WorldState.flags}
		for n: Variant in notes:
			if typeof(n) == TYPE_DICTIONARY and QuestConditions.holds((n as Dictionary).get("when"), ctx):
				return str((n as Dictionary).get("text", ""))
	return "Done. Well fought."


## What the stages from `from` on award: "100 XP and Iron Ingot x2" ("" nothing).
static func reward_text(stages: Array, from: int) -> String:
	var xp := 0
	var items := {}
	var order: Array = []
	for i in range(maxi(0, from), stages.size()):
		var s: Variant = stages[i]
		if not (s is Dictionary):
			continue
		xp += maxi(0, int((s as Dictionary).get("xp", 0)))
		var its: Variant = (s as Dictionary).get("items", [])
		if typeof(its) != TYPE_ARRAY:
			continue
		for it: Variant in its:
			if typeof(it) != TYPE_DICTIONARY:
				continue
			var id := str(it.get("item", ""))
			if not items.has(id):
				order.append(id)
			items[id] = int(items.get(id, 0)) + int(it.get("count", 1))
	var parts := PackedStringArray()
	if xp > 0:
		parts.append("%d XP" % xp)
	for id: String in order:
		var n := str(GameData.get_record(id).get("display_name", id))
		parts.append(n if int(items[id]) <= 1 else "%s x%d" % [n, int(items[id])])
	if parts.is_empty():
		return ""
	if parts.size() == 1:
		return parts[0]
	return ", ".join(parts.slice(0, parts.size() - 1)) + " and " + parts[parts.size() - 1]


## Rebuilds the list from sections() (after a Track, and when it opens); the chosen quest stays chosen (else the
## tracked one is chosen).
## PERF3: the process frame of the last rebuild() (on_open does not build again in it).
var _built_frame := -1
## PERF3: how many times the page was built (tests: one build an opening).
var builds := 0


func rebuild() -> void:
	builds += 1
	var focused_id := ""
	for id: String in track_buttons:
		if is_instance_valid(track_buttons[id]) and (track_buttons[id] as Button).has_focus():
			focused_id = id
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	track_buttons = {}
	_order = []
	_lines = []
	var s := sections()
	var stage := GameSession.current_stage()
	var main: Array = []
	var side: Array = []
	for q: Dictionary in s.active:
		(main if str(q.group) == "main" else side).append([q, _step_text(q)])
	for q: Dictionary in s.waiting:
		(main if str(q.group) == "main" else side).append([q, "%s  -  %s" % [_step_text(q), str(q.waiting)]])
	_group("Main")
	if main.is_empty():
		_line("No story quest in hand.", UiKit.MUTED)
	for pair: Array in main:
		_quest_row(pair[0], pair[1])
	_group("Side")
	if side.is_empty():
		_line("No side quest yet. Look for a gold \"!\" over someone's head.", UiKit.MUTED)
	for pair: Array in side:
		_quest_row(pair[0], pair[1])
	if not (s.completed as Array).is_empty():
		_group("Done")
		for q: Dictionary in s.completed:
			_done_row(q)
	# the world's notes: one row; its words are the right column's when it is chosen
	_group("Notes")
	var nb := UiKit.list_button("World notes", 15)
	nb.set_meta("quest_id", NOTES_ID)
	nb.pressed.connect(_on_row_pressed.bind(NOTES_ID))
	nb.focus_entered.connect(_on_row_focus.bind(NOTES_ID))
	_list.add_child(nb)
	track_buttons[NOTES_ID] = nb
	_order.append(nb)
	_notes_lines(s, stage)
	# GUIDE1: the tips seen, in full (the clean HUD's tips are their short forms)
	var tb := UiKit.list_button("Tips", 15)
	tb.set_meta("quest_id", TIPS_ID)
	tb.pressed.connect(_on_row_pressed.bind(TIPS_ID))
	tb.focus_entered.connect(_on_row_focus.bind(TIPS_ID))
	_list.add_child(tb)
	track_buttons[TIPS_ID] = tb
	_order.append(tb)
	if _selected == "" or not track_buttons.has(_selected):
		var tracked := Quests.tracked_id()
		_selected = tracked if track_buttons.has(tracked) else str(_order[0].get_meta("quest_id", NOTES_ID))
	_show_selected()
	refresh_focus()
	_built_frame = Engine.get_process_frames()
	if focused_id != "" and track_buttons.has(focused_id):
		(track_buttons[focused_id] as Button).grab_focus()


## The notes' words as lines (the old journal's sections, kept for the page's text): oaths, sealed places, regions.
func _notes_lines(s: Dictionary, stage: int) -> void:
	if not (s.oaths as Array).is_empty():
		_lines.append("# Oaths")
		for o: Dictionary in s.oaths:
			_lines.append("%s: %s" % [str(o.name), str(o.outcome).capitalize()])
	if not (s.sealed as Array).is_empty():
		_lines.append("# Sealed places")
		for p: Dictionary in s.sealed:
			_lines.append("%s%s  -  %s" % [str(p.name), " (%s)" % str(p.region) if str(p.region) != "" else "",
				_seal_needs(int(p.stage), stage)])
	if not (s.regions as Array).is_empty():
		_lines.append("# Regions")
		for r: Dictionary in s.regions:
			_lines.append("%s: %s" % [str(r.name), str(r.note)])


static func _seal_needs(need: int, stage: int) -> String:
	return "You are big enough now" if stage >= need else "Grow bigger to open it"   # FIX1: no stage numbers


## "Step 2 of 5: <objective>" ("Step 2 of 5" alone for a stage without objective text).
static func _step_text(q: Dictionary) -> String:
	var step := "Step %d of %d" % [int(q.step), maxi(int(q.steps), int(q.step))]
	return "%s: %s" % [step, str(q.text)] if str(q.text) != "" else step


func _group(text: String) -> void:
	if _list.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 6)
		_list.add_child(gap)
	_list.add_child(UiKit.group_label(text))
	_lines.append("# " + text)


func _line(text: String, color: Color) -> void:
	_list.add_child(UiKit.body(text, 14, color))
	_lines.append(text)


func _quest_row(q: Dictionary, text: String) -> void:
	var id := str(q.id)
	var title := str(q.title)
	# MID1: every quest in hand reads alike (a "(waiting)" row looked locked; its words are only a hint)
	var b := UiKit.list_button((TRACK_MARK if bool(q.tracked) else "") + title)
	b.set_meta("quest_id", id)
	b.set_meta("tracked", bool(q.tracked))
	b.set_meta("dim", false)
	b.tooltip_text = text
	b.pressed.connect(_on_row_pressed.bind(id))
	b.focus_entered.connect(_on_row_focus.bind(id))
	_list.add_child(b)
	track_buttons[id] = b
	_order.append(b)
	_lines.append("%s%s: %s" % ["* " if bool(q.tracked) else "", title, text])


func _done_row(q: Dictionary) -> void:
	var id := str(q.id)
	var b := UiKit.list_button("✓ " + str(q.title), 15)
	b.set_meta("quest_id", id)
	b.set_meta("dim", true)
	b.pressed.connect(_on_row_pressed.bind(id))
	b.focus_entered.connect(_on_row_focus.bind(id))
	_list.add_child(b)
	track_buttons[id] = b
	_order.append(b)
	_lines.append(str(q.title))


func _on_row_focus(id: String) -> void:
	select(id)


## A row pressed (Enter, pad A, a click): a click on a row not chosen yet chooses it; pressing the chosen row tracks
## its quest.
func _on_row_pressed(id: String) -> void:
	if id == NOTES_ID or id == TIPS_ID:
		select(id)
		return
	if _selected != id:
		select(id)
		return
	press_track(id)


## Chooses quest `id` (or NOTES_ID): the right column shows it. False for an id not in the list.
func select(id: String) -> bool:
	if not track_buttons.has(id):
		return false
	_selected = id
	_show_selected()
	return true


func selected_id() -> String:
	return _selected


func _show_selected() -> void:
	var had := [_buttons_row.visible, track_detail_button.disabled]
	_show_card()
	if is_inside_tree() and had != [_buttons_row.visible, track_detail_button.disabled]:
		refresh_focus()   # (the buttons came or went: the rows are linked again)


func _show_card() -> void:
	for id: String in track_buttons:
		var b := track_buttons[id] as Button
		UiKit.set_chosen(b, id == _selected)
		if id != _selected and bool(b.get_meta("dim", false)):
			b.add_theme_color_override("font_color", UiKit.MUTED)
		elif id != _selected and bool(b.get_meta("tracked", false)):
			b.add_theme_color_override("font_color", GOLD)
	for c in _steps.get_children():
		_steps.remove_child(c)
		c.queue_free()
	for c in _facts.get_children():
		_facts.remove_child(c)
		c.queue_free()
	_detail_lines = PackedStringArray()
	if _selected == NOTES_ID:
		_show_notes()
		return
	if _selected == TIPS_ID:
		_show_tips()
		return
	var card := quest_card(_selected)
	if card.is_empty():
		_title.text = "Nothing to do yet"
		_goal.text = "Quests you are given show here."
		_buttons_row.visible = false
		return
	_title.text = str(card.title)
	_goal.text = str(card.goal)
	_goal.add_theme_color_override("font_color", UiKit.TEXT)
	_detail_lines.append("# " + str(card.title))
	_detail_lines.append(str(card.goal))
	_steps.add_child(UiKit.group_label("Steps"))
	for st: Dictionary in card.steps:
		_steps.add_child(_check_row(str(st.text), str(st.state)))
		_detail_lines.append(("[x] " if str(st.state) == "done" else "[ ] ") + str(st.text))
	if int(card.more) > 0:
		var noun := "titan" if str(card.id) == TitanHunt.ID else "step"   # MID1: the hunt counts titans
		var more := "1 more %s to come." % noun if int(card.more) == 1 else "%d more %ss to come." % [int(card.more), noun]
		_steps.add_child(UiKit.body(more, 14, UiKit.MUTED))
		_detail_lines.append(more)
	if str(card.reward) != "":
		_fact("Reward" if str(card.state) != "done" else "Earned", str(card.reward), GOLD)
	if str(card.where) != "":
		_fact("Where", str(card.where), UiKit.TEXT)
	if str(card.get("hint", "")) != "":
		_fact("Hint", str(card.hint), UiKit.MUTED)
	var active := str(card.state) != "done"
	_buttons_row.visible = active
	track_detail_button.text = "Tracked" if bool(card.tracked) else UiKit.prompt("Track", "Enter", "A")
	track_detail_button.disabled = bool(card.tracked)
	map_button.text = UiKit.prompt("Show on map", "M", "X")


## A step of the checklist: a ticked box (done), a lit one (now).
func _check_row(text: String, state: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var box := CheckMark.new()
	box.done = state == "done"
	box.now = state == "now"
	box.custom_minimum_size = Vector2(22, 22)
	box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(box)
	var l := UiKit.body(text, 17 if state == "now" else 15, UiKit.TEXT if state == "now" else UiKit.MUTED)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row


func _fact(head: String, text: String, color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var h := UiKit.group_label(head)
	h.custom_minimum_size = Vector2(80, 0)
	row.add_child(h)
	var l := UiKit.body(text, 16, color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	_facts.add_child(row)
	_detail_lines.append("%s: %s" % [head, text])


func _show_notes() -> void:
	_title.text = "World notes"
	_goal.text = "What you have learned about the land."
	_goal.add_theme_color_override("font_color", UiKit.TEXT)
	_buttons_row.visible = false
	var s := sections()
	var stage := GameSession.current_stage()
	if not (s.oaths as Array).is_empty():
		_steps.add_child(UiKit.group_label("Oaths"))
		for o: Dictionary in s.oaths:
			_note("%s: %s" % [str(o.name), str(o.outcome).capitalize()], UiKit.TEXT)
	if not (s.sealed as Array).is_empty():
		_steps.add_child(UiKit.group_label("Sealed places"))
		for p: Dictionary in s.sealed:
			_note("%s%s  -  %s" % [str(p.name), " (%s)" % str(p.region) if str(p.region) != "" else "",
				_seal_needs(int(p.stage), stage)], UiKit.WARN if stage < int(p.stage) else UiKit.GOOD)
	if not (s.regions as Array).is_empty():
		_steps.add_child(UiKit.group_label("Regions"))
		for r: Dictionary in s.regions:
			_note("%s: %s" % [str(r.name), str(r.note)], UiKit.MUTED)


## GUIDE1: every tip seen (its seen flag set), by id, in full with the keys of the device in use.
static func seen_tips(flags: Dictionary, pad: bool) -> PackedStringArray:
	var out := PackedStringArray()
	var recs: Array = GameData.records_of_type("tutorial_prompt")
	recs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.id) < str(b.id))
	for rec: Dictionary in recs:
		if QuestConditions.truthy(flags.get(TutorialDirector.seen_flag(str(rec.id)))):
			out.append(TutorialText.resolve(str(rec.get("text", "")), pad))
	return out


func _show_tips() -> void:
	_title.text = "Tips"
	_goal.text = "Every tip you have seen, in full."
	_goal.add_theme_color_override("font_color", UiKit.TEXT)
	_buttons_row.visible = false
	var tips := seen_tips(WorldState.flags, InputBindings.last_device_is_pad())
	if tips.is_empty():
		_note("No tips yet.", UiKit.MUTED)
	for t: String in tips:
		_note("•  " + t, UiKit.TEXT)


func _note(text: String, color: Color) -> void:
	_steps.add_child(UiKit.body(text, 15, color))
	_detail_lines.append(text)


## Tracks a quest (Quests.track), chooses it and rebuilds the page. False when it is not active.
func press_track(quest_id: String) -> bool:
	var ok := Quests.track(quest_id)
	if track_buttons.has(quest_id):
		_selected = quest_id
	var detail_had := track_detail_button.has_focus() or map_button.has_focus()
	rebuild()
	if track_buttons.has(quest_id) and not detail_had:
		(track_buttons[quest_id] as Button).grab_focus()
	elif detail_had and UiNav.focusable(map_button):
		map_button.grab_focus()
	return ok


## Tracks the chosen quest and shows the Map tab centred on its objective (on the level being played). False when the
## chosen row is not an active quest.
func show_on_map() -> bool:
	if _selected == "" or _selected == NOTES_ID or Quests.quest_state(_selected) != Quests.ACTIVE:
		return false
	Quests.track(_selected)
	var ps := host as PlayerScreen
	if ps == null:
		rebuild()
		return true
	ps.show_tab_named("Map")
	var m := ps.page("Map") as MapScreen
	if m != null:
		var pts := m.objective_points()
		if not pts.is_empty():
			m.center_on(pts[0], 1)
	return true


## The quest's row in the list (the name kept from P27: pressing the chosen row tracks it).
func track_button(quest_id: String) -> Button:
	return track_buttons.get(quest_id)


## True when the quest's row carries the tracked mark.
func is_marked_tracked(quest_id: String) -> bool:
	var b := track_button(quest_id)
	return b != null and bool(b.get_meta("tracked", false)) and b.text.begins_with(TRACK_MARK)


## The right column as text lines ("# title", the goal, "[x] / [ ] step", "Reward: ...", "Where: ...").
func detail_text() -> String:
	return "\n".join(_detail_lines)


## The page as text lines ("# Group", "* " before the tracked quest; then the notes' sections; tests).
func lines() -> PackedStringArray:
	return _lines


## A step's box: a green tick when done, a gold frame for the step to do now.
class CheckMark:
	extends Control

	var done := false
	var now := false

	func _draw() -> void:
		var r := Rect2(Vector2(2, 2), size - Vector2(4, 4))
		draw_rect(r, Color(0.05, 0.05, 0.06, 0.9))
		draw_rect(r, UiKit.SELECTED if now else Color(0.75, 0.70, 0.60, 0.6), false, 2.0)
		if done:
			var a := r.position + Vector2(r.size.x * 0.18, r.size.y * 0.52)
			var b := r.position + Vector2(r.size.x * 0.42, r.size.y * 0.78)
			var c := r.position + Vector2(r.size.x * 0.86, r.size.y * 0.22)
			draw_polyline(PackedVector2Array([a, b, c]), UiKit.GOOD, 3.0, true)
