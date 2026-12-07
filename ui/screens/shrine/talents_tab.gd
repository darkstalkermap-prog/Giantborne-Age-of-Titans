extends ShrineTab
## Shrine screen tab "Talents" (P33, plan M6-M9 §3.17, §5.12, decision 22): the three talent trees
## side by side - Destroyer (melee, grabs and stagger), Guardian (protection and poise), Primordial
## (magic and fury).
##
## H5 (the owner: "talent tree needs to be cleaned up and look like a simple tree"): each tree is one lane (TreeLane:
## a panel under its name) holding its talents as nodes of one size in five tiers - two columns over tiers 1-4, the
## crown alone and centred below them - joined by straight connector lines from each talent down to the one it
## opens: one above the other in a column, and both tier-4 talents into the crown. The tier column on the left
## names the level each tier opens at. A node is drawn in one of three states, told apart by fill, frame and text
## as well as colour: learned (filled green, green frame), ready to learn (gold frame, bright text) or locked (dark,
## a faint hairline frame, grey text); a connector is green once the talent above it is learned. The talent points
## show once, at the top, beside the legend of the three states. The single detail box under the trees explains the talent the
## focus is on (a click focuses): its tree, tier and the level the tier opens at, its cost, everything it does
## (Talents.effect_lines: each passive and each ability it teaches, with what the ability does and costs) and
## whether it can be learned now - or exactly why not ("opens at level 8", "needs Heavy Hands first", "costs 1
## talent point"). Pressing a talent (A / Enter / click) selects it and puts the focus on "Learn <name>"; Learn
## spends the point (PlayerProgression.learn_talent: permanent) and gives the focus back to the talent. The bottom
## line adds up every passive the talents and the ancestry give now.
##
## U1 (docs/systems/U1.md §1.1): every node leads with its talent's picture (SkillPictures), and the detail box shows it
## large.
##
## Shown at every shrine whenever the giant has a progression component (P33: "Talents (always)"), and read-only
## on the player screen's Talents page (info_pages.gd TalentsPage) - the same trees.
## Pad and keyboard: one row per tier (left / right across the columns and trees, up / down between
## tiers; the capstones' row last), then Learn; every direction wraps (UiNav).
##
## M8 gate (F17): the passives line shows at most PASSIVE_LINES lines (the most passives a level-20
## giant can gather fill four), ending in an ellipsis past them with the whole list as its tooltip, so
## the shrine panel stays inside a 1280 x 720 window at any level (shrine_screen.gd).

## The node states' text colours.
const STATE_COLORS := {"learned": Color(0.86, 1.0, 0.86), "available": UiKit.TEXT, "locked": Color(0.52, 0.54, 0.58)}
## H5: the node states' fills and frames (a locked node's frame a faint hairline).
const STATE_FILLS := {"learned": Color(0.17, 0.38, 0.19, 0.95), "available": Color(0.19, 0.20, 0.24, 0.95),
	"locked": Color(0.09, 0.10, 0.12, 0.85)}
const STATE_FRAMES := {"learned": UiKit.GOOD, "available": Color(1.0, 0.80, 0.36), "locked": Color(1, 1, 1, 0.10)}
const STATE_FRAME_PX := {"learned": 2, "available": 2, "locked": 1}
## The legend's words for the states.
const STATE_NAMES := {"learned": "Learned", "available": "Ready to learn", "locked": "Locked"}
## M8 gate (F17): the passives line's most lines.
const PASSIVE_LINES := 4
## The tree headers' colours (Destroyer red, Guardian stone, Primordial violet).
const TREE_COLORS := {"destroyer": Color(1.0, 0.62, 0.5), "guardian": Color(0.78, 0.82, 0.9),
	"primordial": Color(0.78, 0.62, 1.0)}
## H5: the tree's geometry (px): every node NODE_H tall, as wide as the lane allows (all alike); ROW_GAP between
## tiers (the connectors run there), COL_GAP between the two columns, LANE_PAD inside a lane's frame, HEADER_H for
## the tree's name and line; the tier column TIER_W wide.
const NODE_H := 26.0
const ROW_GAP := 12.0
const COL_GAP := 10.0
const LANE_PAD := 6.0
const HEADER_H := 38.0
const TIER_W := 34.0
const NODE_FONT := 11
const LINK_PX := 2.0
const LINK_OFF := Color(0.36, 0.38, 0.42)

## Talent id -> its Button.
var buttons: Dictionary = {}
## The talent shown in the detail box ("" before any).
var selected := ""
var learn_button: Button
## H1: the selected talent's icon in the detail box.
var detail_icon: ItemIcon
## H5: tree -> its TreeLane.
var lanes: Dictionary = {}
var _rows: Array = []
var _points: Label
var _detail_title: Label
var _detail_body: Label
var _detail_state: Label
var _result: Label
var _passives: Label


func tab_title() -> String:
	return "Talents"


func available() -> bool:
	var p := player()
	return p != null and p.progression != null and p.progression.has_method("learn_talent")


func _ready() -> void:
	add_theme_constant_override("separation", 5)
	var top := HBoxContainer.new()   # H5: the points once, and the legend of the three states
	top.add_theme_constant_override("separation", 14)
	add_child(top)
	_points = UiKit.label("", 16, UiKit.TAB_OPEN)
	_points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_points)
	for state: String in ["learned", "available", "locked"]:
		var key := HBoxContainer.new()
		key.add_theme_constant_override("separation", 5)
		top.add_child(key)
		var sw := Panel.new()
		sw.custom_minimum_size = Vector2(18, 12)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.add_theme_stylebox_override("panel", node_box(state))
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key.add_child(sw)
		key.add_child(UiKit.label(str(STATE_NAMES[state]), 12, UiKit.MUTED))
	var intro := UiKit.label("A talent opens the one below it; a crown needs both talents above it. One point each, and they last for good.", 12, UiKit.MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(intro)
	var trees := HBoxContainer.new()
	trees.add_theme_constant_override("separation", 6)
	add_child(trees)
	var tiers := TierColumn.new()
	tiers.custom_minimum_size = Vector2(TIER_W, 0)
	trees.add_child(tiers)
	var tier_rows: Array = []
	for tier in range(1, Talents.TIER_COUNT + 1):
		tier_rows.append([])
	for tree: String in Talents.TREES:
		var lane := TreeLane.new()
		lane.tab = self
		lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trees.add_child(lane)
		lanes[tree] = lane
		var info: Array = Talents.TREE_INFO.get(tree, [tree.capitalize(), ""])
		lane.header = UiKit.label(str(info[0]).to_upper(), 14, TREE_COLORS.get(tree, UiKit.TEXT))
		lane.header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lane.add_child(lane.header)
		lane.sub = UiKit.label(str(info[1]), 11, UiKit.MUTED)
		lane.sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lane.add_child(lane.sub)
		for tier in range(1, Talents.TIER_COUNT + 1):
			var ids := Talents.at_tier(tree, tier)
			var row: Array = []
			for id: Variant in ids:
				var b := _talent_button(str(id))
				lane.add_child(b)
				row.append(b)
				(tier_rows[tier - 1] as Array).append(b)
			lane.tiers.append(row)
	_rows = tier_rows
	var detail := UiKit.panel(UiKit.BG_LIGHT)
	add_child(detail)
	var dh := HBoxContainer.new()   # H1: the talent's own icon beside its words (IconBook)
	dh.add_theme_constant_override("separation", 10)
	detail.add_child(dh)
	detail_icon = ItemIcon.new()
	detail_icon.custom_minimum_size = Vector2(76, 76)   # U1: the talent's picture, large
	detail_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	dh.add_child(detail_icon)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 3)
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh.add_child(dv)
	_detail_title = UiKit.label("", 15)
	dv.add_child(_detail_title)
	_detail_body = UiKit.label("", 12)
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body.custom_minimum_size = Vector2(0, 32)
	dv.add_child(_detail_body)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	dv.add_child(line)
	_detail_state = UiKit.label("", 13, UiKit.MUTED)
	_detail_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(_detail_state)
	learn_button = UiKit.button("Learn", 15)
	learn_button.pressed.connect(learn_selected)
	line.add_child(learn_button)
	_result = UiKit.label("", 13, UiKit.GOOD)
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_result)
	_passives = UiKit.label("", 12, UiKit.MUTED)
	_passives.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_passives.max_lines_visible = PASSIVE_LINES
	_passives.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	_passives.mouse_filter = Control.MOUSE_FILTER_PASS   # its tooltip holds the whole list
	add_child(_passives)
	refresh()


## H5: a node's box in `state` (STATE_FILLS, STATE_FRAMES).
static func node_box(state: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = STATE_FILLS.get(state, STATE_FILLS.locked)
	sb.border_color = STATE_FRAMES.get(state, Color(0, 0, 0, 0))
	sb.set_border_width_all(int(STATE_FRAME_PX.get(state, 0)))
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


## H5: the focus ring over a node (white, outside its frame).
static func focus_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(1, 1, 1, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.set_expand_margin_all(2)
	return sb


func _talent_button(id: String) -> Button:
	var b := UiKit.button(Talents.display_name(id), NODE_FONT)
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.tooltip_text = Talents.display_name(id)
	b.icon = SkillPictures.texture_for(id)   # U1: its picture, small, before its name (large in the detail)
	b.add_theme_constant_override("icon_max_width", int(NODE_H) - 6)
	b.add_theme_stylebox_override("focus", focus_box())
	b.pressed.connect(press_talent.bind(id))
	b.focus_entered.connect(show_detail.bind(id))   # a click focuses too: the detail follows the focus
	buttons[id] = b
	return b


## H5: dresses node `b` for `state` (fill, frame and text; hovered a touch lighter).
func _dress(b: Button, state: String) -> void:
	var box := node_box(state)
	var hover := box.duplicate() as StyleBoxFlat
	hover.bg_color = box.bg_color.lightened(0.12)
	for st: String in ["normal", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, box)
	for st: String in ["hover", "hover_pressed"]:
		b.add_theme_stylebox_override(st, hover)
	var color: Color = STATE_COLORS[state]
	for key: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, color)
	b.set_meta("talent_state", state)


func _progression() -> Variant:
	var p := player()
	return p.progression if p != null and is_instance_valid(p) else null


## "learned", "available" (can be learned now) or "locked" (not yet: level, requirement or points).
func state_of(id: String) -> String:
	var prog: Variant = _progression()
	if prog == null:
		return "locked"
	if prog.knows_talent(id):
		return "learned"
	return "available" if bool(prog.can_learn_talent(id).ok) else "locked"


func first_focus() -> Control:
	for row: Array in _rows:
		for b: Button in row:
			if state_of(_id_of(b)) == "available":
				return b
	return _rows[0][0] if not _rows.is_empty() and not (_rows[0] as Array).is_empty() else null


## One row per tier (the capstones last), then Learn (P16 conventions).
func focus_rows() -> Array:
	var rows: Array = []
	for row: Array in _rows:
		rows.append(row.duplicate())
	if not read_only:
		rows.append([learn_button])
	return rows


func _id_of(b: Button) -> String:
	for id: Variant in buttons:
		if buttons[id] == b:
			return str(id)
	return ""


func refresh() -> void:
	var prog: Variant = _progression()
	if prog == null or _points == null:
		return
	var pts := int(prog.talent_points)
	_points.text = "Talent points: %d" % pts
	_points.add_theme_color_override("font_color", UiKit.TAB_OPEN if pts > 0 else UiKit.MUTED)
	for id: Variant in buttons:
		_dress(buttons[id], state_of(str(id)))
	for tree: Variant in lanes:
		(lanes[tree] as Control).queue_redraw()
	if selected == "" and first_focus() != null:
		selected = _id_of(first_focus() as Button)
	show_detail(selected)
	var lines: PackedStringArray = prog.passive_lines()
	_passives.text = "Your talents and ancestry now: " + ("none yet" if lines.is_empty() else "  ·  ".join(lines))
	_passives.tooltip_text = "\n".join(lines) if not lines.is_empty() else ""


## Shows talent `id` in the detail box (the focus calls it): tree, tier, level, cost, effects
## and whether it can be learned now; Learn names it and works only when it can.
func show_detail(id: String) -> void:
	if _detail_title == null or id == "" or Talents.record(id).is_empty():
		return
	selected = id
	if detail_icon != null:
		detail_icon.set_thing(id)
	var prog: Variant = _progression()
	var tree := Talents.tree_of(id)
	var tier := Talents.tier_of(id)
	var cost := Talents.cost_of(id)
	var info: Array = Talents.TREE_INFO.get(tree, [tree.capitalize(), ""])
	_detail_title.text = "%s — %s, %s (level %d), %d point%s" % [Talents.display_name(id), str(info[0]),
		"crown" if tier == Talents.TIER_COUNT else "tier %d" % tier, Talents.level_needed(id), cost,
		"" if cost == 1 else "s"]
	var body := PackedStringArray()
	var desc := str(Talents.record(id).get("description", ""))
	if desc != "":
		body.append(desc)
	body.append_array(Talents.effect_lines(id))
	_detail_body.text = "\n".join(body)
	var state := state_of(id)
	learn_button.text = "Learn %s" % Talents.display_name(id)
	learn_button.disabled = state != "available" or read_only
	learn_button.visible = not read_only
	match state:
		"learned":
			_set_label(_detail_state, "Learned.", UiKit.GOOD)
		"available":
			_set_label(_detail_state, "Ready to learn at a shrine (its Talents tab). Talents last for good." if read_only
				else "Ready to learn. Talents last for good.", UiKit.TEXT)
		_:
			var why: Dictionary = prog.can_learn_talent(id) if prog != null else {"message": ""}
			_set_label(_detail_state, str(why.get("message", "")), UiKit.WARN)


## A press on talent `id`: it is selected, and when it can be learned the focus moves to Learn.
func press_talent(id: String) -> void:
	show_detail(id)
	if not learn_button.disabled and learn_button.is_inside_tree():
		learn_button.grab_focus()


## Learns the selected talent (PlayerProgression.learn_talent), shows the result, refreshes the
## screen and gives the focus back to the talent. Its result ({ok, reason, message, ...}).
func learn_selected() -> Dictionary:
	var prog: Variant = _progression()
	if read_only:
		return {"ok": false, "reason": "no_shrine", "message": "Learn talents at a shrine."}
	if prog == null or selected == "":
		return {"ok": false, "reason": "unknown", "message": ""}
	var id := selected
	var out: Dictionary = prog.learn_talent(id)
	_set_label(_result, str(out.get("message", "")), UiKit.GOOD if out.ok else UiKit.WARN)
	if out.ok and not (out.get("learned", []) as Array).is_empty():
		_result.text += ". " + str(prog.slot_hint(str(out.learned[0])))   # "It is on slot 8." / the Loadout tab
	if screen != null:
		screen.notify_changed()
	else:
		refresh()
	var b: Button = buttons.get(id)
	if b != null and b.is_inside_tree():
		b.grab_focus()
	return out


## Selects and learns `id` (tests and tools): press_talent then learn_selected.
func learn(id: String) -> Dictionary:
	press_talent(id)
	return learn_selected()


func detail_text() -> String:
	if _detail_title == null:
		return ""
	return "%s\n%s\n%s" % [_detail_title.text, _detail_body.text, _detail_state.text]


func points_text() -> String:
	return _points.text if _points != null else ""


func passives_text() -> String:
	return _passives.text if _passives != null else ""


func result_text() -> String:
	return _result.text if _result != null else ""


func _set_label(l: Label, text: String, color: Color) -> void:
	if l == null:
		return
	l.text = text
	l.add_theme_color_override("font_color", color)


## H5: the nodes' width, one for all three lanes (the narrowest lane's; the lanes may differ by a pixel).
func node_width() -> float:
	var w := INF
	for tree: Variant in lanes:
		w = minf(w, (lanes[tree] as TreeLane).own_width())
	return w if w < INF else 100.0


## H5: the lines from talent `from` to the talents it opens, in a lane's coordinates: [[a, b, learned], ...] where
## each link is straight segments a -> b (a column's: one; into the crown: down, across, down).
func links_of(lane: TreeLane) -> Array:
	var out: Array = []
	var tiers: Array = lane.tiers
	for t in range(tiers.size() - 1):
		var here: Array = tiers[t]
		var below: Array = tiers[t + 1]
		for i in here.size():
			var a: Button = here[i]
			var lit := state_of(_id_of(a)) == "learned"
			var top := Vector2(a.position.x + a.size.x * 0.5, a.position.y + a.size.y)
			if below.size() == here.size():
				var b: Button = below[i]
				out.append([top, Vector2(b.position.x + b.size.x * 0.5, b.position.y), lit])
			elif below.size() == 1:
				var c: Button = below[0]
				var mid := top.y + (c.position.y - top.y) * 0.5
				var cx := c.position.x + c.size.x * 0.5
				out.append([top, Vector2(top.x, mid), lit])
				out.append([Vector2(top.x, mid), Vector2(cx, mid), lit])
				out.append([Vector2(cx, mid), Vector2(cx, c.position.y), lit])
	return out


## H5: one tree's lane: its name and line, its talents placed in their tiers (tiers: [[Button, ...], ...]; two
## columns, a lone talent centred) and the connectors drawn under them.
class TreeLane:
	extends Container

	var tab: Node = null
	var header: Label
	var sub: Label
	var tiers: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _get_minimum_size() -> Vector2:
		var rows := tiers.size()
		return Vector2(0.0, HEADER_H + rows * NODE_H + maxf(0.0, rows - 1) * ROW_GAP
			+ LANE_PAD)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			_place()
			queue_redraw()

	## The width this lane's size gives a node.
	func own_width() -> float:
		return floorf((size.x - 2.0 * LANE_PAD - COL_GAP) * 0.5)

	## The node width, the same in every lane (the narrowest lane's).
	func node_width() -> float:
		return float(tab.call("node_width")) if tab != null else own_width()

	func _place() -> void:
		if header != null:
			fit_child_in_rect(header, Rect2(0, 2, size.x, 18))
		if sub != null:
			fit_child_in_rect(sub, Rect2(0, 21, size.x, 14))
		var w := node_width()
		var h := NODE_H
		var left := floorf((size.x - 2.0 * w - COL_GAP) * 0.5)   # the two columns centred in the lane
		for t in tiers.size():
			var row: Array = tiers[t]
			var y := HEADER_H + t * (h + ROW_GAP)
			for i in row.size():
				var x := left + i * (w + COL_GAP)
				if row.size() == 1:
					x = floorf((size.x - w) * 0.5)
				fit_child_in_rect(row[i] as Control, Rect2(x, y, w, h))

	func _draw() -> void:
		draw_style_box(UiKit.box(Color(0.05, 0.06, 0.08, 0.55), 6), Rect2(Vector2.ZERO, size))
		if tab == null:
			return
		for link: Array in tab.call("links_of", self):
			draw_line(link[0], link[1], STATE_FRAMES.learned if bool(link[2]) else LINK_OFF, LINK_PX)


## H5: the tier column: each tier's level ("Lv 6") beside its row of nodes.
class TierColumn:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _get_minimum_size() -> Vector2:
		return Vector2(TIER_W, 0.0)

	func _draw() -> void:
		var font := get_theme_default_font()
		var levels := Talents.tier_levels()
		for t in levels.size():
			var y := HEADER_H + t * (NODE_H + ROW_GAP) + NODE_H * 0.5
			var text := "Lv %d" % int(levels[t])
			var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			draw_string(font, Vector2(size.x - sz.x - 2.0, y + sz.y * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
				UiKit.MUTED)
