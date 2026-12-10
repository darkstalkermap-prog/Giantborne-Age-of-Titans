class_name InfoPages
extends RefCounted
## H1: the player screen's reading tabs - Titans (U1: a portrait card a titan - TitanPortrait - then the titans'
## materials held with their icons and words) and Settlements (U1: a card a settlement found - SettlementCards - with a
## button opening its panel) - and the Talents tab's frame around the shrine's own Talents tab
## (read-only away from a shrine; at one, a button opens the shrine's Talents tab to learn). Each page is a
## ScrollContainer that follows the focus.

const GOLD := Color(1.0, 0.86, 0.45)


## A page: a scrolling column; `lines` collects its text (tests).
class Page:
	extends ScrollContainer

	var screen: UiScreen
	var player: GiantPlayer
	var body: VBoxContainer
	var buttons: Array[Button] = []
	var _lines: PackedStringArray = []

	func setup(p_screen: UiScreen, p: GiantPlayer) -> void:
		screen = p_screen
		player = p

	func _ready() -> void:
		horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		follow_focus = true
		body = VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 4)
		add_child(body)

	func on_shown() -> void:
		refresh()

	func refresh() -> void:
		for c in body.get_children():
			body.remove_child(c)
			c.queue_free()
		buttons.clear()
		_lines = PackedStringArray()
		build()
		if screen != null and screen.is_inside_tree():
			screen.refresh_focus()

	func build() -> void:
		pass

	func heading(text: String) -> void:
		body.add_child(UiKit.label(text, 18, InfoPages.GOLD))
		_lines.append("# " + text)

	func line(text: String, color := UiKit.TEXT, size := 14) -> Label:
		var l := UiKit.label(text, size, color)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(l)
		_lines.append(text)
		return l

	func first_focus() -> Control:
		return buttons[0] if not buttons.is_empty() else null

	func focus_rows() -> Array:
		var rows: Array = []
		for b in buttons:
			rows.append([b])
		return rows

	func lines() -> PackedStringArray:
		return _lines


class TitansPage:
	extends Page

	const COLUMNS := 5
	const PORTRAIT_SIZE := Vector2(150, 172)
	## C5: room for a name on two lines ("The Frostbound Titan" was cut off on one).
	const NAME_H := 38.0

	## The portrait cards, a titan each in the roster's order (tests).
	var portraits: Array[Button] = []
	var _detail: Label
	## MID1: the hunt's context and its titan while the page is built (the cards' hunt words).
	var _hunt_ctx: Dictionary = {}
	var _hunt_target := ""

	func _ready() -> void:
		super()
		name = "Titans"

	## U1 (docs/systems/U1.md §1.2): a portrait card a titan - his picture rendered from his own model
	## (InfoPages.titan_portrait), a dark silhouette while he has not been seen; his name; "Slain", "Sighted" or
	## "Not yet seen" - and under the cards the chosen titan's words; then the titans' materials held.
	## HUNT1: the trophy wall - a card fills in with his picture only once he is slain (a sighted titan is a named
	## silhouette), the count above ("3 of 10 titans slain") and his trophy's gift in the words under the cards.
	func build() -> void:
		portraits.clear()
		# C5: the cards on the left, the materials beside them (they started below the fold at 1280 x 720)
		var page := body
		var split := HBoxContainer.new()
		split.add_theme_constant_override("separation", 18)
		page.add_child(split)
		var left := VBoxContainer.new()
		left.add_theme_constant_override("separation", 4)
		split.add_child(left)
		var right := VBoxContainer.new()
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.add_theme_constant_override("separation", 4)
		split.add_child(right)
		body = left
		heading("The titans")
		# HUNT1: the trophy wall's count ("3 of 10 titans slain")
		line(TitanHunt.count_text(WorldState.flags), InfoPages.GOLD, 15)
		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		body.add_child(grid)
		var rows := CharacterScreen.titan_rows(GameSession.expansion)
		_hunt_ctx = TitanHunt.context_now()
		_hunt_target = str(TitanHunt.target(_hunt_ctx).get("id", ""))
		for r: Dictionary in rows:
			var b := _portrait_card(r)
			grid.add_child(b)
			portraits.append(b)
			buttons.append(b)
			_lines.append(str(r.text))
		_detail = UiKit.body("", UiKit.BODY_PX - 1, UiKit.TEXT)
		_detail.custom_minimum_size = Vector2(0, 44)
		body.add_child(_detail)
		if not rows.is_empty():
			_show(rows[_first_index(rows)])
		body = right
		var m := CharacterScreen.material_rows()
		heading("Titan materials")
		if (m.titan as Array).is_empty():
			line("None yet: the titans leave stone and iron that the forges work.", UiKit.MUTED)
		for r: Dictionary in m.titan:
			var cell := HBoxContainer.new()
			cell.add_theme_constant_override("separation", 8)
			var ic := ItemIcon.of(str(r.id), int(r.count))
			ic.custom_minimum_size = Vector2(44, 44)
			cell.add_child(ic)
			var l := UiKit.label("%s  x%d\n%s" % [str(r.name), int(r.count), str(r.text)], 13)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.custom_minimum_size = Vector2(240, 0)
			cell.add_child(l)
			body.add_child(cell)
			_lines.append("%s  x%d   %s" % [str(r.name), int(r.count), str(r.text)])
		var others := PackedStringArray()
		for r: Dictionary in m.other:
			others.append("%s x%d" % [str(r.name), int(r.count)])
		heading("Other materials")
		line("    ".join(others) if not others.is_empty() else "None.", UiKit.TEXT if not others.is_empty() else UiKit.MUTED, 14)
		body = page

	func first_focus() -> Control:
		if portraits.is_empty():
			return super()
		for b in portraits:   # MID1: the page opens on the titan the hunt leads to
			if str(b.get_meta("titan", "")) == _hunt_target:
				return b
		return portraits[0]

	## MID1: the row of the titan the hunt leads to (0 when none).
	func _first_index(rows: Array) -> int:
		for i in rows.size():
			if str((rows[i] as Dictionary).get("id", "")) == _hunt_target:
				return i
		return 0

	func focus_rows() -> Array:
		var rows: Array = []
		for i in range(0, portraits.size(), COLUMNS):
			rows.append(portraits.slice(i, mini(i + COLUMNS, portraits.size())))
		return rows

	func _portrait_card(r: Dictionary) -> Button:
		var b := Button.new()
		b.custom_minimum_size = PORTRAIT_SIZE + Vector2(0, 28 + NAME_H)
		b.focus_mode = Control.FOCUS_ALL
		var normal := UiKit.box(Color(0.12, 0.12, 0.13, 1.0), 6, false)
		normal.border_color = UiKit.CARD_RIM
		normal.set_border_width_all(1)
		var focus := UiKit.selected_box()
		focus.set_corner_radius_all(6)
		for k: String in ["normal", "disabled"]:
			b.add_theme_stylebox_override(k, normal)
		for k: String in ["hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(k, focus)
		var st := str(r.state)
		var seen := bool(r.known) and st != ExpansionState.STATE_UNSEEN
		var won := st == ExpansionState.STATE_SLAIN   # HUNT1: the trophy wall - only a slain titan fills in
		var col := VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		col.add_theme_constant_override("separation", 2)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(col)
		var pic := TitanPortrait.new()
		pic.texture = InfoPages.titan_portrait(str(r.id))
		pic.silhouette = not won
		pic.slain = won
		pic.custom_minimum_size = PORTRAIT_SIZE - Vector2(12, 12)
		pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(pic)
		var name := UiKit.label(str(r.get("name", "???")) if bool(r.known) else "???", UiKit.BODY_PX - 1,
			UiKit.TEXT if seen else UiKit.MUTED)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.max_lines_visible = 2
		name.custom_minimum_size = Vector2(PORTRAIT_SIZE.x - 12, NAME_H)
		name.add_theme_constant_override("line_spacing", -2)
		name.add_theme_constant_override("outline_size", 0)
		col.add_child(name)
		# MID1: an unslain titan's card says what the hunt says of him ("Hunt him now!", "Grow bigger first")
		var hunt := InfoPages.hunt_word(str(r.id), _hunt_ctx, _hunt_target)
		var state := UiKit.label(hunt if hunt != "" else InfoPages.titan_state_word(st), UiKit.SMALL_PX,
			InfoPages.hunt_color(hunt) if hunt != "" else (Color(0.95, 0.5, 0.4) if st == ExpansionState.STATE_SLAIN
			else (UiKit.GOOD if seen else UiKit.MUTED)))
		state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		state.add_theme_constant_override("outline_size", 0)
		col.add_child(state)
		b.set_meta("titan", str(r.id))
		b.set_meta("hunt_word", hunt)
		b.pressed.connect(show_lair.bind(str(r.id)))
		b.focus_entered.connect(_show.bind(r))
		b.mouse_entered.connect(_show.bind(r))
		return b

	func _show(r: Dictionary) -> void:
		if _detail != null:
			_detail.text = str(r.text) + InfoPages.trophy_text(str(r.id), str(r.state)) \
				+ InfoPages.hunt_detail(str(r.id), _hunt_ctx, _hunt_target)

	## MID1: Enter / a click on a titan the giant can hunt now shows the Map tab centred on his lair (the hunt's own
	## titan is tracked too, so the compass points there). False (nothing happens) for any other titan.
	func show_lair(titan_id: String) -> bool:
		var t := CraftGuide.titan(titan_id)
		if t.is_empty() or not TitanHunt.huntable(t, _hunt_ctx):
			return false
		if titan_id == _hunt_target:
			Quests.track(TitanHunt.ID)
		var ps := screen as PlayerScreen
		if ps == null:
			return true
		ps.show_tab_named("Map")
		var m := ps.page("Map") as MapScreen
		if m != null:
			var pts := HudCompass.objective_positions({"position": TitanHunt.lair(t).at}, m._root_offset())
			if not pts.is_empty():
				m.center_on(Vector2((pts[0] as Vector3).x, (pts[0] as Vector3).z), 1)
		return true


## HUNT1: the line a slain titan's card adds under the wall: "    Trophy: Stoneback's Knuckle-Stone (80 more health)".
static func trophy_text(titan_id: String, state: String) -> String:
	var t := TitanTrophy.of(titan_id)
	if t.is_empty() or state != ExpansionState.STATE_SLAIN:
		return ""
	return "    Trophy: %s (%s)" % [str(t.name), str(t.plain)]


## MID1: what the hunt says of titan `titan_id` on his card, for the hunt's context `ctx` and its titan `target_id`:
## "Hunt him now!" (the one the tracker leads to), "You can hunt him" (another he can hunt now), "Grow bigger first"
## (he waits for a bigger giant), "Later in the story" (his act or his lair's story is still to come); "" for a titan
## already beaten (his card keeps "Slain"), one off the hunt (no fight in the game), or off the hunt's level (the
## Valley: the cards keep "Sighted" / "Not yet seen").
static func hunt_word(titan_id: String, ctx: Dictionary, target_id: String) -> String:
	var t := CraftGuide.titan(titan_id)
	if t.is_empty() or str(t.get("enemy", "")) == "" or TitanHunt.is_done(t, ctx.get("flags", {})) \
			or str(ctx.get("level", "")) != TitanHunt.LEVEL:
		return ""
	if titan_id == target_id:
		return HUNT_NOW
	if TitanHunt.huntable(t, ctx):
		return HUNT_CAN
	var need := maxi(int(t.get("hunt_stage", 99)),
		int(GameData.get_record(str(TitanHunt.lair(t).get("poi", ""))).get("min_stage", 0)))
	if need > int(ctx.get("stage", 0)):
		return HUNT_GROW
	return HUNT_LATER


const HUNT_NOW := "Hunt him now!"
const HUNT_CAN := "You can hunt him"
const HUNT_GROW := "Grow bigger first"
const HUNT_LATER := "Later in the story"


static func hunt_color(word: String) -> Color:
	match word:
		HUNT_NOW:
			return GOLD
		HUNT_CAN:
			return UiKit.GOOD
	return UiKit.MUTED


## MID1: the words the chosen titan adds under the wall: a new line "Hunt him now - pick him to see where." for a titan he
## can hunt, "Grow bigger first." / "Later in the story." otherwise ("" for a beaten titan).
static func hunt_detail(titan_id: String, ctx: Dictionary, target_id: String) -> String:
	var w := hunt_word(titan_id, ctx, target_id)
	if w == "":
		return ""
	if w == HUNT_NOW or w == HUNT_CAN:
		return "\n%s - pick him to see where." % w.trim_suffix("!").trim_suffix(".")
	return "\n%s." % w


## A titan's portrait (res://assets/ui/titans/<name>.png, rendered by tools/u1_picture_driver.gd from his own model;
## null when there is none).
static func titan_portrait(id: String) -> Texture2D:
	var path := titan_portrait_path(id)
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func titan_portrait_path(id: String) -> String:
	return "res://assets/ui/titans/%s.png" % id.trim_prefix("titan.")


## "Slain", "Sighted" or "Not yet seen" (rule 3: a word, not a code): the words of the line under the cards
## (CharacterScreen.STATE_TEXT), so a state reads the same on the card and under it.
static func titan_state_word(state: String) -> String:
	return str(CharacterScreen.STATE_TEXT.get(state, CharacterScreen.STATE_TEXT[ExpansionState.STATE_UNSEEN]))


## A titan's portrait on a card: the picture over a dark ground lit a little from below, kept to its aspect; as a
## dark silhouette (the same shape, no colour) while he has not been seen; with a red-bronze "slain" bar when slain.
class TitanPortrait:
	extends Control

	var texture: Texture2D
	var silhouette := false
	var slain := false
	## HUNT1: how far a silhouette has filled in with his picture (0 dark - 1 whole; the trophy screen animates it)
	## and a gold rim's strength (the trophy just won).
	var reveal := 1.0:
		set(v):
			reveal = v
			queue_redraw()
	var glow := 0.0:
		set(v):
			glow = v
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.09, 0.09, 0.1))
		var ground := PackedColorArray([Color(0.2, 0.18, 0.15, 0.0), Color(0.2, 0.18, 0.15, 0.0),
			Color(0.3, 0.26, 0.2, 0.9), Color(0.3, 0.26, 0.2, 0.9)])
		draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.45), Vector2(size.x, size.y * 0.45),
			Vector2(size.x, size.y), Vector2(0, size.y)]), ground)
		if texture != null:
			var ts := texture.get_size()
			var k := minf(size.x / ts.x, size.y / ts.y)
			var d := ts * k
			var dark := Color(0.02, 0.02, 0.025, 0.96)
			draw_texture_rect(texture, Rect2((size - d) * 0.5, d), false,
				dark if silhouette else dark.lerp(Color.WHITE, clampf(reveal, 0.0, 1.0)))
		if slain:
			draw_rect(Rect2(0, size.y - 6, size.x, 6), Color(0.72, 0.3, 0.22))
		if glow > 0.0:
			draw_rect(r.grow(-1.5), Color(1.0, 0.82, 0.38, clampf(glow, 0.0, 1.0)), false, 3.0)


class SettlementsPage:
	extends Page

	## The cards built (SettlementCards.card of each), in order (tests).
	var cards: Array = []

	func _ready() -> void:
		super()
		name = "Settlements"
		body.add_theme_constant_override("separation", 10)

	## U1 (docs/systems/U1.md §1.4): one card a settlement found - its emblem, its name and tier, how many live there,
	## its folk's standing in a word, what comes next, and its quest givers with a face and the mark over them now -
	## and a Details button opening its panel (the projects, the trades).
	func build() -> void:
		cards.clear()
		for r: Dictionary in CharacterScreen.known_settlements():
			var c := SettlementCards.card(r)
			cards.append(c)
			_card(c)
		if cards.is_empty():
			heading("Settlements")
			line("You have not found a town yet. The towns you find show here: how many live there, how they feel "
				+ "about you, and who has work for you.", UiKit.MUTED, UiKit.BODY_PX)

	func _card(c: Dictionary) -> void:
		var card := UiKit.card()
		body.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		card.add_child(row)
		var em := SettlementCards.Emblem.new(str(c.emblem))
		em.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(em)
		var mid := VBoxContainer.new()
		mid.add_theme_constant_override("separation", 6)
		mid.custom_minimum_size = Vector2(380, 0)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(mid)
		var title := UiKit.label(str(c.name), UiKit.TITLE_PX, InfoPages.GOLD)
		title.add_theme_constant_override("outline_size", 0)
		mid.add_child(title)
		mid.add_child(UiKit.body(str(c.tier_name), UiKit.SMALL_PX + 2, UiKit.MUTED))
		var facts := HBoxContainer.new()
		facts.add_theme_constant_override("separation", 22)
		mid.add_child(facts)
		facts.add_child(_fact("People", "%d" % int(c.population), UiKit.TEXT))
		facts.add_child(_fact("They feel", str(c.standing_text), c.standing_color))
		mid.add_child(UiKit.body(str(c.next), UiKit.SMALL_PX + 2, UiKit.TEXT))
		_lines.append("# " + str(c.name))
		_lines.append("%s - People: %d - They feel: %s" % [str(c.tier_name), int(c.population), str(c.standing_text)])
		_lines.append(str(c.next))
		var right := VBoxContainer.new()
		right.add_theme_constant_override("separation", 6)
		right.custom_minimum_size = Vector2(330, 0)
		row.add_child(right)
		right.add_child(UiKit.group_label("Quest givers"))
		var givers: Array = c.givers
		if givers.is_empty():
			right.add_child(UiKit.body("No one here has work for you.", UiKit.SMALL_PX + 2, UiKit.MUTED))
			_lines.append("Quest givers: none")
		for g: Dictionary in givers:
			var gr := HBoxContainer.new()
			gr.add_theme_constant_override("separation", 10)
			gr.add_child(SettlementCards.Face.new(g.palette, str(g.mark)))
			var words := VBoxContainer.new()
			words.add_theme_constant_override("separation", 0)
			words.alignment = BoxContainer.ALIGNMENT_CENTER
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL   # (else its wrapping lines get no width at all)
			gr.add_child(words)
			words.add_child(UiKit.body(str(g.name), UiKit.BODY_PX, UiKit.TEXT))
			var now := InfoPages.giver_text(str(g.mark))
			words.add_child(UiKit.body(now, UiKit.SMALL_PX, UiKit.SELECTED if str(g.mark) != "" else UiKit.MUTED))
			right.add_child(gr)
			_lines.append("Quest giver: %s - %s" % [str(g.name), now])
		var b := UiKit.action_button("Details", 15)
		b.custom_minimum_size = Vector2(120, 38)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(_open.bind(str(c.id)))
		row.add_child(b)
		buttons.append(b)

	func _fact(head: String, value: String, color: Color) -> VBoxContainer:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.add_child(UiKit.group_label(head))
		var l := UiKit.label(value, 20, color)
		l.add_theme_constant_override("outline_size", 0)
		v.add_child(l)
		return v

	func _open(id: String) -> void:
		if screen != null and screen.stack != null and is_instance_valid(screen.stack):
			var s := screen.stack.open("settlement", {"settlement": id, "player": player})
			if s != null:
				s.closed.connect(func(_r: Dictionary) -> void:
					if is_inside_tree():
						refresh())


## The words under a quest giver's name for the mark over them now.
static func giver_text(mark: String) -> String:
	match mark:
		QuestMarks.GIVE:
			return "Has a quest for you"
		QuestMarks.TURN_IN:
			return "Waiting for you to report"
	return "Nothing right now"


## The Talents tab: the shrine's Talents tab (the trees, each talent's detail and why it cannot be learned yet).
## GROW1: talents are learned here, anywhere (it was read-only away from a shrine); shrine_button stays for callers
## and is hidden.
class TalentsPage:
	extends VBoxContainer

	var screen: UiScreen
	var player: GiantPlayer
	var tab: ShrineTab = null
	var shrine_button: Button
	var _note: Label

	func setup(p_screen: UiScreen, p: GiantPlayer) -> void:
		screen = p_screen
		player = p

	func _ready() -> void:
		name = "Talents"
		add_theme_constant_override("separation", 6)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		add_child(top)
		_note = UiKit.label("", 13, UiKit.WARN)
		_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(_note)
		shrine_button = UiKit.button("Learn at the shrine here", 14)
		shrine_button.pressed.connect(open_shrine)
		top.add_child(shrine_button)
		var script := load("res://ui/screens/shrine/talents_tab.gd") as Script
		if player != null and player.progression != null and script != null:
			tab = script.new() as ShrineTab
			tab.host_player = player
			tab.read_only = false   # GROW1: learn anywhere
			add_child(tab)

	func on_shown() -> void:
		refresh()

	func refresh() -> void:
		shrine_button.visible = false
		_note.text = "Pick a talent, then Learn. Talents last for good."
		_note.add_theme_color_override("font_color", UiKit.MUTED)
		if tab != null:
			tab.refresh()

	func open_shrine() -> UiScreen:
		var here := PlayerScreen.shrine_here(player)
		if here == null or screen == null or screen.stack == null:
			return null
		var s := screen.stack.open("shrine", {"shrine": here, "player": player, "tab": "Talents"})
		if s != null:
			s.closed.connect(func(_r: Dictionary) -> void:
				if is_inside_tree():
					refresh())
		return s

	func first_focus() -> Control:
		if tab != null and UiNav.focusable(tab.first_focus()):
			return tab.first_focus()
		return shrine_button if UiNav.focusable(shrine_button) else null

	func focus_rows() -> Array:
		var rows: Array = [[shrine_button]]
		if tab != null:
			rows.append_array(tab.focus_rows())
		return rows

	func note_text() -> String:
		return _note.text
