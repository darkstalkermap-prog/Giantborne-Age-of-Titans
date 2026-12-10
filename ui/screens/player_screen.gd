class_name PlayerScreen
extends UiScreen
## H1: the one player screen (docs/systems/H1.md, decision H1-1) - ScreenStack SCREENS["player"], opened by I (and the
## old screens' keys and names, ScreenStack.ALIASES: C on the Character tab, J the journal, M the map; pad Back, Y,
## D-pad Right and Down) and the pause menu's Character. It pauses the game like every screen. One frame:
##   * the tabs along the top (TABS; GROW1: Bag, Skills, Titans, Map, over the eight H1 pages, PAGES) -
##     a click, Q / E or the pad's LB / RB (the previous / next, wrapping), the number keys 1-4, or a tab's own key
##     (I, C, J, M: on its own tab it closes the screen); "Q" and "E" (or LB and RB) are drawn at the row's ends;
##   * the tab's page in the middle (built the first time it is shown, so the screen opens at once: the Inventory
##     tab's InventoryPage, CharacterPage, InfoPages' Talents, Titans and Settlements, AbilitiesPage; the Journal and
##     the Map are the JournalScreen and MapScreen themselves as pages - UiScreen.host);
##   * the StatsPanel on the right, shown beside every tab but the Map (decision H1-6: the map needs the frame's whole
##     width for its labels): the giant's numbers, with the differences a hovered piece, a weapon or planned attribute
##     points would make.
## Esc / pad B closes it (first putting back a thing held with Enter / A), as does I. It fades in over FADE_S without
## holding input back. What only a shrine may do stays a shrine's (talents, the ancestry, the abilities on keys): the
## tabs show it and say so, and at a shrine they let it be done (AbilitiesPage) or open the shrine's tab (Talents).
## In a fight the screen opens (the map and journal always did) but nothing in the bag changes (InventoryPage).
## args: {"player": GiantPlayer (else the group's), "tab": a PAGES or TABS name (default Inventory), plus a page's own:
## the map's "level"}. Read API (tests, tools): tab_names(), current_tab() (the page's name), current_group(),
## show_tab(i), show_tab_named(name), page(name), stats, tab_buttons(), reward_button, film_points().
##
## GROW1 ("the Giant screen"): four tabs along the top (TABS: Bag, Skills, Titans, Map; keys 1-4, Q / E, LB / RB),
## each holding one or more of the eight pages (GROUPS); a tab with more than one shows its pages as smaller buttons
## in the tab row after E (SUB_TITLES: Skills - Moves, then "Advanced:" Attributes and Talents; Map - Map, Quests, Towns).
## The pages and their names (PAGES) are the H1 ones, so page("Talents"), show_tab_named("Journal"), the old screens'
## keys and ScreenStack.ALIASES keep working. FEATS1: the Titans tab holds a second page, Feats (FeatsPage: the giant
## feats and their best scores). When level-up rewards wait (LevelCards), a gold "Choose your reward"
## button stands in the tab row and opens the cards.

## GROW1: the four tabs, and the pages each holds (the first is the one it opens on).
const TABS := ["Bag", "Skills", "Titans", "Map"]
const GROUPS := {"Bag": ["Inventory"], "Skills": ["Abilities", "Character", "Talents"], "Titans": ["Titans", "Feats"],
	"Map": ["Map", "Journal", "Settlements"]}
## Every page (H1's tabs).
const PAGES := ["Inventory", "Character", "Talents", "Abilities", "Titans", "Journal", "Map", "Settlements", "Feats"]
## The sub-row's words for a page.
const SUB_TITLES := {"Abilities": "Moves", "Character": "Attributes", "Talents": "Talents",
	"Map": "Map", "Journal": "Quests", "Settlements": "Towns", "Titans": "Titans", "Feats": "Feats"}
## The keys of the old screens, now the tabs' own: on another tab they open theirs, on their own they close the screen.
const TAB_ACTIONS := {"inventory": "Inventory", "character": "Character", "journal": "Journal", "map": "Map"}
## U1: the tabs that take the frame's whole width (no stats panel beside them).
const WIDE_TABS := ["Titans", "Journal", "Map", "Settlements", "Feats"]
const MARGIN := Vector2(14, 8)
## The stack's footer hint takes the bottom 30 px.
const BOTTOM := 34.0
const FADE_S := 0.12
const GOLD := Color(1.0, 0.86, 0.45)

var player: GiantPlayer
var stats: StatsPanel
var close_button: Button
var _frame: PanelContainer
var _tab_buttons: Array[Button] = []
var _sub_buttons: Dictionary = {}    ## page -> its Button in the sub-row (GROW1)
var _sub_row: HBoxContainer
## GROW1: shown while level-up rewards wait; opens the cards.
var reward_button: Button
var _last_page: Dictionary = {}      ## group -> the page last shown in it
var _pages: Dictionary = {}          ## tab -> Control
var _holder: Control
var _current := 0
var _prev_cap: Label
var _next_cap: Label
var _opened_usec := 0


## FU1: the player screen's frame hides the world (MARGIN px of rim, under an opaque shade).
func covers_world() -> bool:
	return host == null


func _ready() -> void:
	var t0 := Time.get_ticks_usec()
	player = args.get("player") as GiantPlayer
	if player == null and is_inside_tree():
		player = get_tree().get_first_node_in_group("player") as GiantPlayer
	var shade := ColorRect.new()
	# FU1: opaque - the world is not drawn under this screen (covers_world), so nothing reads through the rim
	shade.color = Color(0.02, 0.025, 0.03, 1.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_frame = UiKit.panel(Color(0.07, 0.08, 0.10, 0.98))
	_frame.name = "Frame"
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.offset_left = MARGIN.x
	_frame.offset_top = MARGIN.y
	_frame.offset_right = -MARGIN.x
	_frame.offset_bottom = -BOTTOM
	add_child(_frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_frame.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	v.add_child(top)
	_prev_cap = _key_cap("Q")
	top.add_child(_prev_cap)
	for i in TABS.size():
		var b := UiKit.button(str(TABS[i]), 16)
		b.name = "Tab_" + str(TABS[i])
		b.custom_minimum_size = Vector2(110, 0)
		b.tooltip_text = "%s  (%d)" % [TABS[i], i + 1]
		b.pressed.connect(show_tab.bind(i))
		top.add_child(b)
		_tab_buttons.append(b)
	_next_cap = _key_cap("E")
	top.add_child(_next_cap)
	var spring := Control.new()
	spring.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spring)
	reward_button = UiKit.action_button("Choose your reward", 18)
	reward_button.name = "Reward"
	reward_button.add_theme_color_override("font_color", GOLD)
	reward_button.pressed.connect(open_rewards)
	top.add_child(reward_button)
	close_button = UiKit.button("Close", 16)
	close_button.name = "Close"
	close_button.pressed.connect(cancel)
	top.add_child(close_button)
	# (in the tab row, after E: the map keeps its height)
	_sub_row = HBoxContainer.new()
	_sub_row.name = "SubTabs"
	_sub_row.add_theme_constant_override("separation", 4)
	top.add_child(_sub_row)
	top.move_child(_sub_row, _next_cap.get_index() + 1)
	var bar := ColorRect.new()
	bar.color = Color(1, 1, 1, 0.18)
	bar.custom_minimum_size = Vector2(1, 28)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sub_row.add_child(bar)
	for page_name: String in SUB_TITLES:
		if page_name == "Character":
			var adv := UiKit.label("Advanced:", 13, UiKit.MUTED)
			adv.name = "AdvancedCap"
			adv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_sub_row.add_child(adv)
		var sb := UiKit.button(str(SUB_TITLES[page_name]), 15)
		sb.custom_minimum_size = Vector2(90, 0)
		sb.name = "Sub_" + page_name
		sb.pressed.connect(show_tab_named.bind(page_name))
		_sub_row.add_child(sb)
		_sub_buttons[page_name] = sb
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.08)
	line.custom_minimum_size = Vector2(0, 1)
	v.add_child(line)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	_holder = Control.new()
	_holder.name = "Page"
	_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_holder.clip_contents = true
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_holder)
	stats = StatsPanel.new()
	stats.setup(player)
	body.add_child(stats)
	var want := str(args.get("tab", "Inventory"))
	show_tab_named(want if PAGES.has(want) or TABS.has(want) else "Inventory")
	_opened_usec = Time.get_ticks_usec() - t0


## The ms the screen took to build (its first tab included; the Web's "opens at once" check).
func build_ms() -> float:
	return _opened_usec / 1000.0


func _key_cap(text: String) -> Label:
	var l := UiKit.label(text, 13, UiKit.MUTED)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal", UiKit.box(Color(0.16, 0.17, 0.20), 4))
	return l


func on_open() -> void:
	var inv := _pages.get("Inventory") as InventoryPage
	if inv != null:
		inv.take_fresh()
		inv.set_preview_profile()
	_page_shown(current_tab())
	# a short fade and lift, input live from the first frame
	_frame.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_frame, "modulate:a", 1.0, FADE_S)


func on_close() -> void:
	if InventoryScreen.blocked_reason(player) == "":
		InventoryScreen.mark_seen()


func cancel() -> void:
	var p: Variant = page(current_tab())
	if p != null and (p as Object).has_method("cancel_pick") and bool((p as Object).call("cancel_pick")):
		refresh_focus()
		return
	close({"cancelled": true})


## The four tabs (GROW1: Bag, Skills, Titans, Map).
func tab_names() -> PackedStringArray:
	return PackedStringArray(TABS)


## The tab buttons, then the sub-row's (GROW1).
func tab_buttons() -> Array[Button]:
	var out := _tab_buttons.duplicate()
	for b: Button in _sub_buttons.values():
		out.append(b)
	return out


## The page shown (a PAGES name: "Inventory", "Character", "Map"...).
func current_tab() -> String:
	return str(PAGES[_current])


## The tab (TABS) holding the page shown.
func current_group() -> String:
	return group_of(current_tab())


static func group_of(page_name: String) -> String:
	for g: String in GROUPS:
		if (GROUPS[g] as Array).has(page_name):
			return g
	return ""


## GROW1: opens the level-up reward cards over this screen.
func open_rewards() -> UiScreen:
	if stack == null or player == null or player.progression == null or LevelCards.pending(player.progression) <= 0:
		return null
	var s := stack.open("level_up", {"player": player})
	if s != null:
		s.closed.connect(func(_r: Dictionary) -> void:
			if is_inside_tree():
				_update_reward()
				if stats != null:
					stats.refresh()
				var pg: Variant = _pages.get(current_tab())
				if pg != null and (pg as Object).has_method("on_shown"):
					(pg as Object).call("on_shown"))
	return s


func _update_reward() -> void:
	if reward_button == null:
		return
	var n := 0 if player == null or player.progression == null or LevelCards.automatic() \
		else LevelCards.pending(player.progression)
	reward_button.visible = n > 0
	reward_button.text = "Choose your reward" if n <= 1 else "Choose your reward (%d)" % n


## The page of tab `tab_name` (built if it was not yet), or null.
func page(tab_name: String) -> Control:
	if not PAGES.has(tab_name):
		return null
	if not _pages.has(tab_name):
		_build_page(tab_name)
	return _pages.get(tab_name)


func shows_page(p: UiScreen) -> bool:
	return _pages.get(current_tab()) == p


## Shows page `tab_name` (a PAGES name; a TABS name shows its tab); `page_args` reach its page (the map's "level").
func show_tab_named(tab_name: String, page_args := {}) -> void:
	if tab_name == "Map" and str(page_args.get("level", "")) != "":
		var m := page("Map") as MapScreen
		if m != null:
			m.show_level(str(page_args.level))
	if PAGES.has(tab_name):
		_show_page(PAGES.find(tab_name))
	elif TABS.has(tab_name):
		show_tab(TABS.find(tab_name))


## Shows tab `i` (TABS order: Bag, Skills, Titans, Map) on the page last shown in it (else its first).
func show_tab(i: int) -> void:
	if i < 0 or i >= TABS.size():
		return
	var g := str(TABS[i])
	_show_page(PAGES.find(str(_last_page.get(g, (GROUPS[g] as Array)[0]))))


## Shows page `i` (PAGES order): its page (built the first time), its tab and sub-tab marked open, the focus on its
## first control.
func _show_page(i: int) -> void:
	if i < 0 or i >= PAGES.size():
		return
	var old: Variant = _pages.get(current_tab())
	if old != null and _current != i and (old as Object).has_method("cancel_pick"):
		(old as Object).call("cancel_pick")
	_current = i
	var group := current_group()
	_last_page[group] = current_tab()
	for k in _tab_buttons.size():
		UiKit.set_tab_open(_tab_buttons[k], str(TABS[k]) == group)
	var subs: Array = GROUPS.get(group, [])
	_sub_row.visible = subs.size() > 1
	for page_name: String in _sub_buttons:
		var sb: Button = _sub_buttons[page_name]
		sb.visible = subs.has(page_name)
		UiKit.set_tab_open(sb, page_name == current_tab())
	(_sub_row.get_node("AdvancedCap") as Control).visible = group == "Skills"
	_update_reward()
	var p := page(current_tab())
	for t: String in _pages:
		(_pages[t] as Control).visible = t == current_tab()
	if stats != null:
		stats.clear_delta()
		# H1-6: the map takes the frame's whole width (its labels need it); U1 (one idea per panel): the reading
		# tabs - the titans, the journal, the settlements - too; the stats stand beside the tabs that change them
		stats.visible = not WIDE_TABS.has(current_tab())
		stats.set_detailed(current_tab() in ["Character", "Talents"])   # GROW1: the advanced pages
	if is_inside_tree() and is_open():
		_page_shown(current_tab())
	if p != null:
		refresh_focus()
		var f := first_focus()
		if f != null and f.is_inside_tree() and f.is_visible_in_tree():
			f.grab_focus()


func _page_shown(tab_name: String) -> void:
	var p: Variant = _pages.get(tab_name)
	if p == null:
		return
	if p is UiScreen:
		(p as UiScreen).on_open()   # (PERF3: the journal's builds it again, once a frame: it was built twice more here)
	elif (p as Object).has_method("on_shown"):
		(p as Object).call("on_shown")
	if stats != null:
		stats.refresh()


func _build_page(tab_name: String) -> void:
	var p: Control = null
	match tab_name:
		"Inventory":
			var inv := InventoryPage.new()
			inv.setup(self, player, stats)
			p = inv
		"Character":
			var c := CharacterPage.new()
			c.setup(self, player, stats)
			p = c
		"Talents":
			var t := InfoPages.TalentsPage.new()
			t.setup(self, player)
			p = t
		"Abilities":
			var a := AbilitiesPage.new()
			a.setup(self, player)
			p = a
		"Titans":
			var ti := InfoPages.TitansPage.new()
			ti.setup(self, player)
			p = ti
		"Settlements":
			var s := InfoPages.SettlementsPage.new()
			s.setup(self, player)
			p = s
		"Feats":   # FEATS1: the giant feats and their best scores
			var fp := FeatsPage.new()
			fp.setup(self, player)
			p = fp
		"Journal", "Map":
			var path := "res://ui/screens/journal_screen.gd" if tab_name == "Journal" else "res://ui/screens/map_screen.gd"
			var sc := (load(path) as Script).new() as UiScreen
			sc.host = self
			sc.stack = stack
			sc.screen_name = tab_name.to_lower()
			sc.args = {"level": args.get("level", "")} if tab_name == "Map" else {}
			p = sc
	if p == null:
		return
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.visible = false
	_holder.add_child(p)
	_pages[tab_name] = p
	if p is UiScreen:
		# a page screen fills the frame's middle and leaves its Close to the frame's
		(p as UiScreen).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func first_focus() -> Control:
	var p: Variant = _pages.get(current_tab())
	if p != null and (p as Object).has_method("first_focus"):
		var f: Variant = (p as Object).call("first_focus")
		if UiNav.focusable(f):
			return f
	return _tab_buttons[maxi(0, TABS.find(current_group()))]


## Rows: the tab row (with Close), the page's own rows. The map's places keep Godot's geometric focus (its rows are
## its buttons only).
func focus_rows() -> Array:
	var top: Array = _tab_buttons.duplicate()
	if reward_button.visible:
		top.append(reward_button)
	top.append(close_button)
	var rows: Array = [top]
	if _sub_row.visible:   # GROW1: the tab's pages
		rows.append(_sub_buttons.values().filter(func(b: Button) -> bool: return b.visible))
	var p: Variant = _pages.get(current_tab())
	if p is MapScreen:
		var m := p as MapScreen
		rows.append([m.travel_button, m.pin_button, m.clear_pin_button])
	elif p is JournalScreen:
		var jr: Array = (p as JournalScreen).focus_rows()
		rows.append_array(jr.slice(0, jr.size() - 1))   # (U1: its rows and buttons; its Close is the frame's)
	elif p != null and (p as Object).has_method("focus_rows"):
		rows.append_array((p as Object).call("focus_rows"))
	return rows


func nav_hint(pad: bool) -> String:
	if _prev_cap != null:
		_prev_cap.text = "LB" if pad else "Q"
		_next_cap.text = "RB" if pad else "E"
	var p: Variant = _pages.get(current_tab())
	if p != null and not (p is UiScreen) and (p as Object).has_method("nav_hint"):
		return str((p as Object).call("nav_hint", pad))
	if p is MapScreen:
		return "" # (its own panel says how)
	if p is JournalScreen:
		return (p as JournalScreen).nav_hint(pad)
	if pad:
		return "D-pad / left stick: move     A: select     LB / RB: tabs     B: close"
	return "Arrows / Tab: move     Enter: select     Q / E or 1-4: tabs     Esc: close"


func _unhandled_input(event: InputEvent) -> void:
	if stack == null or stack.top() != self:
		return
	var p: Variant = _pages.get(current_tab())
	if p is InventoryPage and (p as InventoryPage).handle_key(event):
		get_viewport().set_input_as_handled()
		return
	var step := UiNav.tab_step(event)
	var k := event as InputEventKey
	if step == 0 and k != null and k.pressed and not k.echo and not k.ctrl_pressed and not k.alt_pressed:
		var n := int(k.physical_keycode) - int(KEY_1)
		if n >= 0 and n < TABS.size():
			show_tab(n)
			get_viewport().set_input_as_handled()
			return
	if step != 0:
		show_tab((TABS.find(current_group()) + step + TABS.size()) % TABS.size())
		get_viewport().set_input_as_handled()
		return
	for action: String in TAB_ACTIONS:
		if InputMap.has_action(action) and event.is_action_pressed(action) and not MapScreen.is_ui_direction(event):
			if str(TAB_ACTIONS[action]) == current_tab():
				close({"closed": action})
			else:
				show_tab_named(str(TAB_ACTIONS[action]))
			get_viewport().set_input_as_handled()
			return


## H1: the shrine the giant `p` stands at (within its activation radius), or null: where the shrine's own choices -
## the abilities on keys, the talents - may be made from the player screen.
static func shrine_here(p: GiantPlayer) -> Node:
	if p == null or not is_instance_valid(p) or not p.is_inside_tree():
		return null
	for n in p.get_tree().get_nodes_in_group(Shrine.GROUP):
		var s := n as Shrine
		if s != null and is_instance_valid(s) and Shrine.horizontal_distance(p.global_position, s.global_position) \
				<= s.activation_radius_m():
			return s
	return null


## Opens the player screen on `stack` at the tab an old screen's name stood for (ScreenStack.ALIASES) and returns that
## tab's page (a MapScreen, a JournalScreen, an InventoryPage...): tests and tools.
static func open_page(on: ScreenStack, screen_name: String, p_args := {}) -> Control:
	var ps := on.open(screen_name, p_args) as PlayerScreen
	if ps == null:
		return null
	return ps.page(ps.current_tab())


## The film's points (tools/h1_driver.gd): a piece in the bag, the giant, a material's cell and an empty cell.
func film_points() -> Dictionary:
	var inv := page("Inventory") as InventoryPage
	var out := {}
	if inv == null:
		return out
	for c in inv.cells:
		var rec := GameData.get_record(c.id)
		if not out.has("piece") and str(rec.get("type", "")) == "armour" and str(rec.get("slot", "")) == "legs":
			out["piece"] = c.get_global_rect().get_center()
		if not out.has("cell_a") and str(rec.get("type", "")) == "item":
			out["cell_a"] = c.get_global_rect().get_center()
	for c in inv.cells:
		if c.id == "" and c.index >= BagOrder.COLS * 2:
			out["cell_b"] = c.get_global_rect().get_center()
			break
	out["doll"] = inv.doll.get_global_rect().get_center()
	if not out.has("piece"):
		out["piece"] = out.doll
	if not out.has("cell_a"):
		out["cell_a"] = out.doll
	if not out.has("cell_b"):
		out["cell_b"] = out.doll
	return out
