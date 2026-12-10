class_name PauseMenu
extends UiScreen
## Pause menu (Esc / Start). A UiScreen (P03): the ScreenStack opens it as SCREENS["pause"],
## pauses the tree and sets the MENU input context while it is open, and Esc / pad B (cancel)
## resumes. The main page depends on the mode (P06): Resume, Load last checkpoint (where
## checkpoints exist), Restart sandbox (outside the Valley), Send a report (REPORT1: the report
## panel, ReportScreen, over this menu; closing it comes back to this button), Quit to title,
## Quit to desktop (not on the web). The Settings and Controls pages come from SettingsPages (shared with the
## title screen); rebinding captures the next key or mouse button (keyboard column) or pad
## button / trigger (controller column), Esc cancels a capture.
##
## Pad and keyboard (P16): the page tabs are one row and every item of the shown page follows
## (focus_rows); up / down, left / right and Tab wrap around; Q / E or pad LB / RB switch pages. The first
## focus is Resume on the main page and the page's tab on the others.
##
## GUIDE1 (the new-player audit, findings 12, 17 and 22): the main page is two columns - the items on the left, with
## "Saved 2 min ago" under them, and on the right the "What to do next" card (NextGoal: the goal now in one line and
## one or two nearby things, and "Show on map"). "Load last checkpoint" asks first (ConfirmBox); "Quit to title" saves
## first when it may (GameSession.save_now: not dead, grabbed, in a fight or with an enemy about who has seen him) and
## otherwise asks, saying the last save is kept. "Send a report" and the version line show only with the developer
## tools on (DevFlags; the report stays on Settings > Advanced > About). The panel shrinks to fit a small window.
##
## open(), close() and is_open() keep their M1 meaning: inside a stack they defer to it; a
## PauseMenu used on its own (no stack) pauses and unpauses the game itself, as in M1.

const PAGES := ["Main", "Settings", "Controls"]

var _root_panel: PanelContainer
var _pages: Dictionary = {}
var _tab_buttons: Dictionary = {}     ## page name -> its tab Button
var _status: Label
var _resume: Button
var _character: Button
## OPEN1: "Change your look" - the creator over this menu (a New Game no longer opens it first).
var _look: Button
## LATE1: "Go home" / "Go back down" (the giant's home, HomeSite), once the gods have given it.
var _home: Button
const CHANGE_LOOK := "Change your look"
var _load_checkpoint: Button
var _restart: Button
var _report: Button
var _quit_title: Button
var _quit: Button
var _settings_pages := SettingsPages.new()
## GUIDE1: the save line, the version line, the "What to do next" card's lines and button, and the confirm box.
var _saved: Label
var _info: Label
var _goal: Label
var _near: Label
var map_button: Button
var confirm: ConfirmBox
const PANEL_W := 880.0
const PANEL_H := 600.0
const LOAD_QUESTION := "Go back to your last save? What you did since then is lost."
const FIGHT_QUESTION := "You are in a fight, so the game cannot save now. Quit anyway? You will start from your last save."
## REPORT1: the main page's button the focus comes back to when the report panel closes (null: Resume).
var _return_focus: Control = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_root_panel = UiKit.panel(Color(0.08, 0.09, 0.11, 0.97))
	_root_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_fit_panel(Vector2(1280, 720))
	add_child(_root_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_root_panel.add_child(v)
	var title := UiKit.label("PAUSED", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(tabs)
	for page_name: String in PAGES:
		var b := UiKit.button(page_name, 16)
		b.pressed.connect(_show_page.bind(page_name))
		tabs.add_child(b)
		_tab_buttons[page_name] = b
	var holder := MarginContainer.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(holder)
	_pages["Main"] = _build_main()
	_settings_pages.report_callback = _on_report   # GUIDE1: "Send a report" on Settings > Advanced > About
	_settings_pages.sub_page_changed.connect(func(_s: String) -> void:
		if is_inside_tree():
			refresh_focus())
	# PERF3: the Settings and Controls pages are built the first time they are shown (or asked for: settings_pages());
	# built here, they were most of the 50-110 ms an Esc took natively, every time the menu opened
	_pages["Settings"] = Control.new()
	_pages["Controls"] = Control.new()
	for page: Control in _pages.values():
		holder.add_child(page)
	_status = UiKit.label("", 13, UiKit.WARN)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)
	_show_page("Main")
	confirm = ConfirmBox.new()
	confirm.set_anchors_preset(Control.PRESET_CENTER)
	confirm.grow_horizontal = Control.GROW_DIRECTION_BOTH
	confirm.grow_vertical = Control.GROW_DIRECTION_BOTH
	confirm.answered.connect(func(_yes: bool) -> void:
		if is_inside_tree():
			refresh_focus()
			var f := first_focus()
			if UiNav.focusable(f):
				f.grab_focus())
	add_child(confirm)
	if stack == null:
		visible = false   # standalone (M1 use): hidden until open()


## GUIDE1: the panel as big as it may be on a `view`-sized screen (PANEL_W x PANEL_H, less a margin on a small
## window), centred.
func _fit_panel(view: Vector2) -> void:
	var w := minf(PANEL_W, view.x - 24.0)
	var h := minf(PANEL_H, view.y - 16.0)
	_root_panel.offset_left = -w * 0.5
	_root_panel.offset_right = w * 0.5
	_root_panel.offset_top = -h * 0.5
	_root_panel.offset_bottom = h * 0.5


# --------------------------------------------------------------------------- UiScreen

## Resume on the main page (REPORT1: "Send a report" when its panel just closed), the page's own tab on Settings and
## Controls.
func first_focus() -> Control:
	if confirm != null and confirm.visible:
		return confirm.no_button
	var page := current_page()
	if page == "" or page == "Main":
		return _return_focus if UiNav.focusable(_return_focus) else _resume
	return _tab_buttons.get(page)


## The page tabs, then the shown page's items (P16).
func focus_rows() -> Array:
	if confirm != null and confirm.visible:   # GUIDE1: only the question's answers while it is asked
		return confirm.rows()
	var rows: Array = [PAGES.map(func(p: String) -> Control: return _tab_buttons.get(p))]
	match current_page():
		"Settings":
			rows.append_array(_settings_pages.settings_rows())
		"Controls":
			rows.append_array(_settings_pages.controls_rows())
		_:
			for b: Button in [_resume, _character, _look, _home, _load_checkpoint, _restart, _report, _quit_title, _quit]:
				if b != null and b.visible:
					rows.append([b])
			if map_button != null and map_button.visible:
				rows.append([map_button])
	return rows


## GUIDE1: Esc / pad B answer an open question No; otherwise they resume, as before.
func cancel() -> void:
	if confirm != null and confirm.visible:
		confirm.answer(false)
		return
	super()


func on_open() -> void:
	_return_focus = null
	_status.text = Settings.load_message
	if confirm != null:
		confirm.visible = false
	if is_inside_tree():
		_fit_panel(get_viewport_rect().size)
	refresh_items()
	refresh_next()
	_show_page("Main")


func on_close() -> void:
	_settings_pages.cancel_capture()
	Settings.flush()  # covers keyboard/wheel/gamepad slider changes (no drag_ended)


## M1 wrapper: inside a stack the menu is open while the stack holds it.
func is_open() -> bool:
	if stack != null:
		return super()
	return visible


## M1 wrapper: inside a stack it is already open; standalone it pauses the game itself.
func open() -> void:
	if stack != null:
		return
	visible = true
	get_tree().paused = true
	InputRouter.set_context(InputRouter.Context.MENU)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	on_open()
	if _resume != null:
		_resume.grab_focus()


## Resume. Inside a stack it pops the menu; standalone it unpauses the game itself (M1).
func close(result: Dictionary = {}) -> void:
	if stack != null:
		super(result)
		return
	on_close()
	visible = false
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit(result)


## The page currently shown ("Main", "Settings" or "Controls").
func current_page() -> String:
	for key: String in _pages:
		if (_pages[key] as Control).visible:
			return key
	return ""


func settings_pages() -> SettingsPages:
	_build_page("Settings")
	_build_page("Controls")
	return _settings_pages


## PERF3: builds the Settings or Controls page in its placeholder's place, once.
func _build_page(page_name: String) -> void:
	if page_name in _built_pages or not _pages.has(page_name) or not page_name in ["Settings", "Controls"]:
		return
	_built_pages.append(page_name)
	var old := _pages[page_name] as Control
	var page := _settings_pages.build_settings() if page_name == "Settings" else _settings_pages.build_controls()
	page.visible = old.visible
	_pages[page_name] = page
	var holder := old.get_parent()
	if holder != null:
		holder.add_child(page)
		holder.move_child(page, old.get_index())
		holder.remove_child(old)
	old.queue_free()


var _built_pages: Array[String] = []


## The tab button of a page ("Main", "Settings", "Controls"), or null (tests).
func tab_button(page_name: String) -> Button:
	return _tab_buttons.get(page_name)


## Shows a page (its tab, LB / RB, tests). A rebinding capture in progress is cancelled.
func show_page(page_name: String) -> void:
	_show_page(page_name)


func _show_page(page_name: String) -> void:
	if not _pages.has(page_name):
		return
	_build_page(page_name)
	_settings_pages.cancel_capture()
	for key: String in _pages:
		(_pages[key] as Control).visible = key == page_name
		# P39f: the open page's tab is marked (UiKit.set_tab_open), as the shrine's
		if _tab_buttons.has(key):
			UiKit.set_tab_open(_tab_buttons[key], key == page_name)
	if page_name == "Controls":
		_settings_pages.refresh_bindings()
	if not is_inside_tree():
		return
	var tab: Button = _tab_buttons.get(page_name)
	var owner := UiNav.focus_owner(self)
	refresh_focus()
	# Moving to another page keeps the focus on its tab (pad: the tab row stays where it was);
	# the main page starts on Resume.
	if owner != null and owner == tab:
		tab.grab_focus()
	else:
		var f := first_focus()
		if UiNav.focusable(f):
			f.grab_focus()


func _build_main() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size = Vector2(300, 0)
	h.add_child(v)
	_resume = UiKit.button("Resume", 20)
	_resume.pressed.connect(_on_resume)
	v.add_child(_resume)
	# A4: the Character menu (its own key too: C / pad Y), over the pause menu (closing it comes back here)
	_character = UiKit.button("Character", 20)
	_character.pressed.connect(_on_character)
	v.add_child(_character)
	_look = UiKit.button(CHANGE_LOOK, 20)
	_look.pressed.connect(_on_change_look)
	v.add_child(_look)
	_home = UiKit.button("Go home", 20)
	_home.pressed.connect(_on_home)
	v.add_child(_home)
	_load_checkpoint = UiKit.button("Load last checkpoint", 20)
	_load_checkpoint.pressed.connect(_on_load_checkpoint)
	v.add_child(_load_checkpoint)
	_restart = UiKit.button("Restart sandbox", 20)
	_restart.pressed.connect(_on_restart)
	v.add_child(_restart)
	# REPORT1: the report panel (how the game ran in the last two minutes), over this menu (GUIDE1: developer tools)
	_report = UiKit.button("Send a report", 20)
	_report.pressed.connect(_on_report)
	v.add_child(_report)
	_quit_title = UiKit.button("Quit to title", 20)
	_quit_title.pressed.connect(_on_quit_title)
	v.add_child(_quit_title)
	_quit = UiKit.button("Quit to desktop", 20)
	_quit.pressed.connect(_on_quit)
	_quit.visible = not OS.has_feature("web")  # a browser tab is closed by the browser
	v.add_child(_quit)
	_saved = UiKit.label("", 14, UiKit.MUTED)
	_saved.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_saved)
	_info = UiKit.label(build_line(), 12, UiKit.MUTED)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_info)
	# GUIDE1: the "What to do next" card
	var card := UiKit.card(UiKit.CARD, 16)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)
	cv.add_child(UiKit.label(NEXT_TITLE, 20, Color(1.0, 0.84, 0.45)))
	_goal = UiKit.body("", 18)
	cv.add_child(_goal)
	cv.add_child(UiKit.label("Nearby", 14, UiKit.MUTED))
	_near = UiKit.body("", 15, UiKit.TEXT)
	cv.add_child(_near)
	map_button = UiKit.button("Show on map", 17)
	map_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	map_button.pressed.connect(show_on_map)
	cv.add_child(map_button)
	refresh_items()
	return h


## GUIDE1: the card's title.
const NEXT_TITLE := "What to do next"


## GUIDE1: the card's words now (NextGoal) and the save line; the card hides where quests are off (the sandbox).
func refresh_next() -> void:
	if _goal == null:
		return
	var goal := NextGoal.goal_line()
	(_goal.get_parent().get_parent() as Control).visible = goal != ""
	_goal.text = goal
	var near := PackedStringArray()
	var p := get_tree().get_first_node_in_group("player") as GiantPlayer if is_inside_tree() else null
	var idx := Quests.level_index() if Quests.is_active() else null
	if p != null and idx != null:
		var here := p.global_position - HudWidget.level_offset(p)
		near = NextGoal.nearby(here, idx.level_id, WorldState.flags)
		# MID1: how far and which way the goal itself lies ("Hunt the Frostbound on the Rimeglass - 380 m east")
		var where := NextGoal.goal_where(here) if goal != NextGoal.NO_GOAL else ""
		if where != "":
			_goal.text = "%s  -  %s" % [goal, where]
	_near.text = "\n".join(Array(near).map(func(t: String) -> String: return "•  " + t)) if not near.is_empty() \
		else "Nothing close by. Follow the gold mark."
	map_button.visible = goal != "" and goal != NextGoal.NO_GOAL
	_saved.text = GameSession.saved_line()
	_info.visible = DevFlags.on()
	if is_inside_tree():
		refresh_focus()


## GUIDE1: the card's text (tests): "goal\nnearby lines".
func next_text() -> String:
	return "%s\n%s" % [_goal.text if _goal != null else "", _near.text if _near != null else ""]


## GUIDE1: "Show on map": the map (the player screen's Map tab) centred on the goal. False when there is nothing to
## show or no stack.
func show_on_map() -> bool:
	if stack == null or not is_instance_valid(stack) or not Quests.is_active() or Quests.tracked_id() == "":
		return false
	var s := stack.open("map")
	var m := _map_in(s)
	if m != null:
		var pts := m.objective_points()
		if not pts.is_empty():
			m.center_on(pts[0], 1)
	return s != null


static func _map_in(n: Node) -> MapScreen:
	if n == null:
		return null
	if n is MapScreen:
		return n as MapScreen
	for c in n.get_children():
		var m := _map_in(c)
		if m != null:
			return m
	return null


## The line under the main page's items: the game, its version and the engine's (REPORT1: the report's "build").
## GUIDE1: shown only with the developer tools on (the version is on Settings > Advanced > About).
static func build_line() -> String:
	return "Giantborn: Age of Titans  -  prototype %s  -  Godot %s" % [
		ProjectSettings.get_setting("application/config/version"), Engine.get_version_info().string]


## Shows the mode's items (GameSession): Load last checkpoint where checkpoints exist (disabled
## until one was taken), Restart sandbox outside the Valley.
func refresh_items() -> void:
	if _load_checkpoint == null:
		return
	_load_checkpoint.visible = GameSession.checkpoints_enabled()
	_load_checkpoint.disabled = not GameSession.has_checkpoint()
	_restart.visible = not GameSession.is_valley()
	_look.visible = _player_with_look() != null
	var home := _home_site()
	_home.visible = home != null
	if home != null:
		_home.text = home.menu_label()
	_report.visible = DevFlags.on()   # GUIDE1: on Settings > Advanced for everyone else
	if is_inside_tree():
		refresh_focus()


## The main page's visible items, top to bottom (tests).
func item_labels() -> PackedStringArray:
	var out := PackedStringArray()
	for b: Button in [_resume, _character, _look, _home, _load_checkpoint, _restart, _report, _quit_title]:
		if b != null and b.visible:
			out.append(b.text)
	return out


## The main page button with this text, or null.
func item(label: String) -> Button:
	for b: Button in [_resume, _character, _look, _home, _load_checkpoint, _restart, _report, _quit_title, _quit]:
		if b != null and b.text == label:
			return b
	return null


func _on_resume() -> void:
	close()


## LATE1: the giant's home in this level, given (null where there is none, or not yet).
func _home_site() -> HomeSite:
	var h := HomeSite.instance
	if h == null or not is_instance_valid(h) or not h.is_inside_tree() or not GiantHome.given(WorldState.flags):
		return null
	return h


## LATE1: "Go home" / "Go back down": shut the menu and go (or say on the menu why not).
func _on_home() -> void:
	var h := _home_site()
	if h == null:
		return
	var why := h.blocked_reason()
	if why != "":
		_saved.text = why
		return
	close()
	h.go_home_or_down()


## A4: opens the Character menu above this one (standalone, without a stack: nothing).
func _on_character() -> void:
	if stack != null and is_instance_valid(stack):
		stack.open("character")


## OPEN1: the giant in play whose look can change (null on the title, in a level without him).
func _player_with_look() -> GiantPlayer:
	var p := get_tree().get_first_node_in_group("player") as GiantPlayer if is_inside_tree() else null
	return p if p != null and is_instance_valid(p) and p.appearance != null else null


## OPEN1: "Change your look" - the character creator over this menu, as a shrine's Appearance tab opens it: Keep this
## look wears the new record, Cancel puts the old one back; closing it comes back to this button. Returns the creator.
func _on_change_look() -> UiScreen:
	var p := _player_with_look()
	if p == null or stack == null or not is_instance_valid(stack):
		return null
	var had: bool = p.appearance.has_record()
	var previous: Dictionary = p.appearance.record() if had else {}
	_return_focus = _look
	var creator := stack.open("creator", {"context": "shrine", "player": p, "appearance": p.appearance.record()})
	if creator != null:
		creator.closed.connect(func(result: Dictionary) -> void:
			if not is_instance_valid(p) or p.appearance == null:
				return
			if typeof(result.get("appearance")) == TYPE_DICTIONARY:
				p.appearance.set_record(result.appearance)
			else:
				p.appearance.restore_record(previous if had else {}))
	return creator


## REPORT1: opens the report panel above this menu; closing it puts the focus back on this button (standalone: nothing).
func _on_report() -> void:
	if stack != null and is_instance_valid(stack):
		_return_focus = _report
		stack.open("report")


## GUIDE1: asks first ("Go back to your last save?").
func _on_load_checkpoint() -> void:
	ask(LOAD_QUESTION + "  (%s.)" % GameSession.saved_line(), _load_checkpoint_now, "Go back", "Keep playing")


func _load_checkpoint_now() -> void:
	close()
	Events.reload_checkpoint_requested.emit("menu")


## GUIDE1: shows the confirm box with `text`; `on_yes` runs on Yes. Returns the box.
func ask(text: String, on_yes: Callable, yes_text := "Yes", no_text := "No") -> ConfirmBox:
	confirm.ask(text, on_yes, yes_text, no_text)
	if is_inside_tree():
		refresh_focus()
		confirm.no_button.grab_focus()
	return confirm


func _on_restart() -> void:
	close()
	Events.sandbox_reset_requested.emit("menu_restart")


## GUIDE1: saves first when it may; in a fight (or dead, grabbed, an enemy about who has seen him) asks, since the
## last save is what a Continue brings back.
func _on_quit_title() -> void:
	if GameSession.is_campaign() and GameSession.checkpoints_enabled() and not GameSession.quit_save_blockers().is_empty():
		ask(FIGHT_QUESTION + "  (%s.)" % GameSession.saved_line(), _quit_title_now, "Quit", "Keep playing")
		return
	GameSession.save_now()
	_quit_title_now()


func _quit_title_now() -> void:
	close()
	Events.mode_change_requested.emit("title", {})


func _on_quit() -> void:
	Settings.flush()
	get_tree().quit()


func _process(_delta: float) -> void:
	if visible:
		_settings_pages.update_capture()


func _input(event: InputEvent) -> void:
	if not visible or not _settings_pages.is_capturing():
		return
	if _settings_pages.handle_input(event):
		get_viewport().set_input_as_handled()


## Q / E or pad LB / RB: the previous / next page (P16; UiNav.tab_step).
func _unhandled_input(event: InputEvent) -> void:
	if not visible or not is_open() or (stack != null and stack.top() != self):
		return
	var step := UiNav.tab_step(event)
	if step == 0:
		return
	var i := PAGES.find(current_page())
	_show_page(PAGES[(i + step + PAGES.size()) % PAGES.size()])
	var tab: Button = _tab_buttons.get(current_page())
	if UiNav.focusable(tab):
		tab.grab_focus()
	get_viewport().set_input_as_handled()
