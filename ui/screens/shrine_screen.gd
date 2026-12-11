class_name ShrineScreen
extends UiScreen
## The shrine screen (P05, plan §2.10.2): opened by ScreenStack as SCREENS["shrine"] when a
## Shrine is used (Events.ui_screen_requested("shrine", {"shrine": shrine})). It pauses the
## game. A header names the shrine and shows the giant's stage and pools; a row of tab buttons
## switches between the tabs of TABS whose file exists and whose available() is true; Leave
## (or Esc / pad B) closes it.
##
## TABS is pre-declared: P12 adds the Loadout and Attributes tabs by creating their files
## (ShrineTab subclasses), without editing this list.
##
## Pad and keyboard (P16): the tab buttons are one row, the shown tab's focus_rows() follow, then
## Leave; every direction wraps. Opening a tab focuses its first control; Q / E or pad LB / RB switch tabs.
##
## M8 gate (F17): the panel is PANEL_SIZE around a point LIFT_PX above the screen's centre and grows
## both ways when a tab needs more (it grew downward only: at level 20 the Talents tab's passives line
## pushed Leave below a 720 px window, under the stack's footer hint). With the passives line capped
## (talents_tab.gd) the tallest tab stays inside 1280 x 720 and above the footer hint at any level
## (test_shrine_panel_fit).
##
## P39f (FOLLOWUPS: "the shrine's tab row does not show the open tab"): the open tab's button is marked
## (UiKit.set_tab_open: a lit box, a gold underline and title; the others muted), whichever way the tab
## opened - a click, Enter on the focused tab, Q / E or LB / RB, a tab's own call.

## The panel's size before a tab needs more, and how far its centre sits above the screen's: the
## stack's footer hint takes the bottom 30 px (ScreenStack).
const PANEL_SIZE := Vector2(760, 580)
const LIFT_PX := 16.0

## [title, path]; a missing file is skipped (its package has not landed yet).
const TABS := [
	["Rest", "res://ui/screens/shrine/rest_tab.gd"],               # P05
	["Grow", "res://ui/screens/shrine/grow_tab.gd"],               # P05
	["Loadout", "res://ui/screens/shrine/loadout_tab.gd"],         # P12
	["Attributes", "res://ui/screens/shrine/attributes_tab.gd"],   # P12
	["Talents", "res://ui/screens/shrine/talents_tab.gd"],         # P33 (pre-declared by P20)
	["Ancestry", "res://ui/screens/shrine/ancestry_tab.gd"],       # P33 (pre-declared by P20)
	["Appearance", "res://ui/screens/shrine/appearance_tab.gd"],   # P44 (pre-declared by P42, plan M10 §2.10)
]

## GROW1: the tabs with a button: Rest, Grow, Ancestry (only while it is still to be chosen) and Look
## (Appearance). The giant's moves, attributes and talents are chosen anywhere now, in the Giant screen's Skills
## page; their tabs here are still built (a screen that sends him here with args "tab" shows that one) but have no
## button of their own.
const SHOWN := ["Rest", "Grow", "Ancestry", "Appearance"]
## Button titles that differ from the tab's own (GROW1).
const BUTTON_TITLES := {"Appearance": "Look"}

var shrine: Shrine
var player: GiantPlayer
## The tabs in TABS order (only those available).
var tabs: Array[ShrineTab] = []
var _buttons: Array[Button] = []
var _holder: MarginContainer
var _header: Label
var _current := -1
var _leave: Button


func _ready() -> void:
	shrine = args.get("shrine") as Shrine
	player = args.get("player") as GiantPlayer
	if player == null and is_inside_tree():
		player = get_tree().get_first_node_in_group("player") as GiantPlayer
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := UiKit.panel(Color(0.07, 0.09, 0.10, 0.97))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -PANEL_SIZE.x * 0.5
	panel.offset_right = PANEL_SIZE.x * 0.5
	panel.offset_top = -PANEL_SIZE.y * 0.5 - LIFT_PX
	panel.offset_bottom = PANEL_SIZE.y * 0.5 - LIFT_PX
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var title := UiKit.label(shrine.display_name() if shrine != null else "Shrine", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	_header = UiKit.label("", 14, UiKit.MUTED)
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_header)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(bar)
	_holder = MarginContainer.new()
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_holder)
	for entry: Array in TABS:
		var tab := _make_tab(str(entry[1]))
		if tab == null:
			continue
		tab.name = str(entry[0])
		tab.setup(self)
		if not tab.available():
			tab.free()
			continue
		tab.visible = false
		if SHOWN.has(str(entry[0])) or str(args.get("tab", "")) in [str(entry[0]), tab.tab_title()]:
			_holder.add_child(tab)
		tabs.append(tab)
		var b := UiKit.button(str(BUTTON_TITLES.get(str(entry[0]), tab.tab_title())), 18)
		b.custom_minimum_size = Vector2(140, 0)
		b.pressed.connect(show_tab.bind(tabs.size() - 1))
		b.visible = SHOWN.has(str(entry[0]))
		bar.add_child(b)
		_buttons.append(b)
	_leave = UiKit.button("Leave", 18)
	_leave.pressed.connect(cancel)
	v.add_child(_leave)
	if not tabs.is_empty():
		show_tab(0)
	# H1: opened from the player screen's Talents or Abilities tab at this shrine: on that tab
	var want := str(args.get("tab", ""))
	for i in tabs.size():
		if want != "" and (tabs[i].tab_title() == want or str(tabs[i].name) == want):
			_buttons[i].visible = true
			show_tab(i)


static func _make_tab(path: String) -> ShrineTab:
	if not ResourceLoader.exists(path):
		return null
	var script := load(path) as Script
	if script == null:
		return null
	var t: Variant = script.new()
	if not t is ShrineTab:
		push_warning("ShrineScreen: %s is not a ShrineTab" % path)
		if t is Node:
			(t as Node).free()
		return null
	return t


## The footer: the stack's usual line with the tab keys.
func nav_hint(pad: bool) -> String:
	if pad:
		return "D-pad / left stick: move     A: select     LB / RB: tabs     B: back"
	return "Arrows / Tab: move     Q / E: tabs     Enter: select     Esc: back     (or use the mouse)"


func first_focus() -> Control:
	if _current >= 0 and _current < tabs.size():
		var f := tabs[_current].first_focus()
		if UiNav.focusable(f):
			return f
		if _current < _buttons.size():
			return _buttons[_current]
	return _buttons[0] if not _buttons.is_empty() else _leave


## The tab buttons, the shown tab's rows, then Leave (P16).
func focus_rows() -> Array:
	var rows: Array = [_buttons.filter(func(b: Button) -> bool: return b.visible)]
	var t := current_tab()
	if t != null:
		rows.append_array(t.focus_rows())
	rows.append([_leave])
	return rows


## The tab buttons in TABS order (tests).
func tab_buttons() -> Array[Button]:
	return _buttons.duplicate()


func leave_button() -> Button:
	return _leave


func on_open() -> void:
	notify_changed()


## PERF4: a tab without a button of its own (the giant's moves, attributes and talents: SHOWN) is built - its
## controls made, added under the panel - only once it is shown or asked for (tab()); opening the shrine built and
## refreshed all seven, tens of milliseconds of the frame it opened in (a hitch in the browser).
func _build(t: ShrineTab) -> void:
	if t != null and is_instance_valid(t) and t.get_parent() == null and _holder != null:
		_holder.add_child(t)
		t.refresh()


## True once the tab's controls are made (tests).
func is_built(t: ShrineTab) -> bool:
	return t != null and is_instance_valid(t) and t.get_parent() != null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for t in tabs:
			if is_instance_valid(t) and t.get_parent() == null:
				t.free()   # a tab never shown was never added under the panel


## Shows tab `index` (TABS order among the available ones) and refreshes it.
func show_tab(index: int) -> void:
	if index < 0 or index >= tabs.size():
		return
	_build(tabs[index])
	_current = index
	for i in tabs.size():
		tabs[i].visible = i == index
		if i < _buttons.size():
			UiKit.set_tab_open(_buttons[i], i == index)
	tabs[index].refresh()
	if is_inside_tree():
		refresh_focus()
	var f := first_focus()
	if f != null and f.is_inside_tree() and f.is_visible_in_tree():
		f.grab_focus()


## The tab titled `title` ("Rest", "Grow", ...), or null.
func tab(title: String) -> ShrineTab:
	for t in tabs:
		if t.tab_title() == title or str(t.name) == title:
			_build(t)   # PERF4: built when asked for
			return t
	return null


func current_tab() -> ShrineTab:
	return tabs[_current] if _current >= 0 and _current < tabs.size() else null


## A tab changed the game (rested, grew, ...): refresh the header and every tab, then the focus
## rows (a button may have been disabled).
func notify_changed() -> void:
	if _header != null and player != null and is_instance_valid(player):
		var pools := player.entity.combatant.pools
		_header.text = "%s    Health %d / %d" % [str(player.profile.get("display_name", "")),   # FIX1: no stage number
			roundi(pools.health), roundi(pools.health_max)]
	for t in tabs:
		if is_built(t):
			t.refresh()   # PERF4: a tab not built yet reads everything when it is (its _ready)
	if is_inside_tree():
		refresh_focus()


## Q / E or pad LB / RB: the previous / next tab (P16; UiNav.tab_step).
func _unhandled_input(event: InputEvent) -> void:
	if tabs.is_empty() or not is_open() or stack.top() != self:
		return
	var step := UiNav.tab_step(event)
	if step == 0:
		return
	var next := _current
	for _i in tabs.size():   # GROW1: only the tabs with a shown button
		next = (next + step + tabs.size()) % tabs.size()
		if next >= _buttons.size() or _buttons[next].visible:
			break
	show_tab(next)
	get_viewport().set_input_as_handled()
