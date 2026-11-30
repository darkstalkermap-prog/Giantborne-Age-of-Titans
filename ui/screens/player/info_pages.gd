class_name InfoPages
extends RefCounted
## H1: the player screen's reading tabs - Titans (the signature titans as a trophy list, then the titans' materials
## held with their icons and words: A4's Titans and Materials tabs) and Settlements (C4's: each settlement found, its
## tier and projects, a button opening its panel) - and the Talents tab's frame around the shrine's own Talents tab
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

	func _ready() -> void:
		super()
		name = "Titans"

	func build() -> void:
		heading("The signature titans")
		for r: Dictionary in CharacterScreen.titan_rows(GameSession.expansion):
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			var mark := TitanMark.new()
			mark.state = str(r.state) if bool(r.known) else "unknown"
			mark.custom_minimum_size = Vector2(26, 26)
			mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			row.add_child(mark)
			var l := UiKit.label(str(r.text), 14, UiKit.TEXT if bool(r.known) else UiKit.MUTED)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			body.add_child(row)
			_lines.append(str(r.text))
		var m := CharacterScreen.material_rows()
		heading("Titan materials")
		if (m.titan as Array).is_empty():
			line("None yet: the titans leave stone and iron that the forges work.", UiKit.MUTED)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 6)
		body.add_child(grid)
		for r: Dictionary in m.titan:
			var cell := HBoxContainer.new()
			cell.add_theme_constant_override("separation", 8)
			var ic := ItemIcon.of(str(r.id), int(r.count))
			ic.custom_minimum_size = Vector2(44, 44)
			cell.add_child(ic)
			var l := UiKit.label("%s  x%d\n%s" % [str(r.name), int(r.count), str(r.text)], 12)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(300, 0)
			cell.add_child(l)
			grid.add_child(cell)
			_lines.append("%s  x%d   %s" % [str(r.name), int(r.count), str(r.text)])
		var others := PackedStringArray()
		for r: Dictionary in m.other:
			others.append("%s x%d" % [str(r.name), int(r.count)])
		heading("Other materials")
		line("    ".join(others) if not others.is_empty() else "None.", UiKit.TEXT if not others.is_empty() else UiKit.MUTED, 13)


## A titan's mark in the trophy list: dark and unknown, a grey silhouette sighted, a bronze one slain.
class TitanMark:
	extends Control

	var state := "unknown"

	func _draw() -> void:
		var c := Color(0.12, 0.12, 0.14) if state == "unknown" else (Color(0.82, 0.56, 0.30) if state == "slain"
			else Color(0.60, 0.58, 0.56))
		var w := size.x
		var h := size.y
		draw_circle(Vector2(w * 0.5, h * 0.2), w * 0.16, c)
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.2, h * 0.36), Vector2(w * 0.8, h * 0.36),
			Vector2(w * 0.92, h * 0.7), Vector2(w * 0.68, h * 0.66), Vector2(w * 0.66, h), Vector2(w * 0.34, h),
			Vector2(w * 0.32, h * 0.66), Vector2(w * 0.08, h * 0.7)]), c)
		if state == "slain":
			draw_line(Vector2(w * 0.1, h * 0.1), Vector2(w * 0.9, h * 0.9), Color(0.9, 0.3, 0.25), 2.0, true)


class SettlementsPage:
	extends Page

	func _ready() -> void:
		super()
		name = "Settlements"

	func build() -> void:
		var any := false
		for r: Dictionary in CharacterScreen.known_settlements():
			any = true
			for l: String in SettlementScreen.summary_lines(r):
				if l.begins_with("# "):
					heading(l.substr(2))
				else:
					line(l, UiKit.TEXT, 13)
			var b := UiKit.button("Open %s's panel" % str(r.display_name), 14)
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b.pressed.connect(_open.bind(str(r.id)))
			body.add_child(b)
			buttons.append(b)
		if not any:
			heading("Settlements")
			line("No settlement asks anything of you yet. The settlements you find, their tiers and what they need show "
				+ "here.", UiKit.MUTED)

	func _open(id: String) -> void:
		if screen != null and screen.stack != null and is_instance_valid(screen.stack):
			var s := screen.stack.open("settlement", {"settlement": id, "player": player})
			if s != null:
				s.closed.connect(func(_r: Dictionary) -> void:
					if is_inside_tree():
						refresh())


## The Talents tab: the shrine's Talents tab shown read-only (the trees, each talent's detail and why it cannot be
## learned yet); at a shrine, a button opens that shrine's Talents tab on top to learn there.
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
			tab.read_only = true
			add_child(tab)

	func on_shown() -> void:
		refresh()

	func refresh() -> void:
		var here := PlayerScreen.shrine_here(player)
		shrine_button.visible = here != null
		_note.text = ("You stand at %s: learn talents in its Talents tab." % str(here.call("display_name"))) if here != null \
			else "Talents are learned at a shrine (its Talents tab): here you can read every tree and what each talent needs."
		_note.add_theme_color_override("font_color", UiKit.GOOD if here != null else UiKit.WARN)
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
