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
const CHANGE_LOOK := "Change your look"
var _load_checkpoint: Button
var _restart: Button
var _report: Button
var _quit_title: Button
var _quit: Button
var _settings_pages := SettingsPages.new()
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
	_root_panel.offset_left = -360
	_root_panel.offset_right = 360
	_root_panel.offset_top = -300
	_root_panel.offset_bottom = 300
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
	_pages["Settings"] = _settings_pages.build_settings()
	_pages["Controls"] = _settings_pages.build_controls()
	for page: Control in _pages.values():
		holder.add_child(page)
	_status = UiKit.label("", 13, UiKit.WARN)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)
	_show_page("Main")
	if stack == null:
		visible = false   # standalone (M1 use): hidden until open()


# --------------------------------------------------------------------------- UiScreen

## Resume on the main page (REPORT1: "Send a report" when its panel just closed), the page's own tab on Settings and
## Controls.
func first_focus() -> Control:
	var page := current_page()
	if page == "" or page == "Main":
		return _return_focus if UiNav.focusable(_return_focus) else _resume
	return _tab_buttons.get(page)


## The page tabs, then the shown page's items (P16).
func focus_rows() -> Array:
	var rows: Array = [PAGES.map(func(p: String) -> Control: return _tab_buttons.get(p))]
	match current_page():
		"Settings":
			rows.append_array(_settings_pages.settings_rows())
		"Controls":
			rows.append_array(_settings_pages.controls_rows())
		_:
			for b: Button in [_resume, _character, _look, _load_checkpoint, _restart, _report, _quit_title, _quit]:
				if b != null and b.visible:
					rows.append([b])
	return rows


func on_open() -> void:
	_return_focus = null
	_status.text = Settings.load_message
	refresh_items()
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
	return _settings_pages


## The tab button of a page ("Main", "Settings", "Controls"), or null (tests).
func tab_button(page_name: String) -> Button:
	return _tab_buttons.get(page_name)


## Shows a page (its tab, LB / RB, tests). A rebinding capture in progress is cancelled.
func show_page(page_name: String) -> void:
	_show_page(page_name)


func _show_page(page_name: String) -> void:
	if not _pages.has(page_name):
		return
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
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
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
	_load_checkpoint = UiKit.button("Load last checkpoint", 20)
	_load_checkpoint.pressed.connect(_on_load_checkpoint)
	v.add_child(_load_checkpoint)
	_restart = UiKit.button("Restart sandbox", 20)
	_restart.pressed.connect(_on_restart)
	v.add_child(_restart)
	# REPORT1: the report panel (how the game ran in the last two minutes), over this menu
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
	var info := UiKit.label(build_line(), 12, UiKit.MUTED)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	refresh_items()
	return v


## The line under the main page's items: the game, its version and the engine's (REPORT1: the report's "build").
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
	if is_inside_tree():
		refresh_focus()


## The main page's visible items, top to bottom (tests).
func item_labels() -> PackedStringArray:
	var out := PackedStringArray()
	for b: Button in [_resume, _character, _look, _load_checkpoint, _restart, _report, _quit_title]:
		if b != null and b.visible:
			out.append(b.text)
	return out


## The main page button with this text, or null.
func item(label: String) -> Button:
	for b: Button in [_resume, _character, _look, _load_checkpoint, _restart, _report, _quit_title, _quit]:
		if b != null and b.text == label:
			return b
	return null


func _on_resume() -> void:
	close()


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


func _on_load_checkpoint() -> void:
	close()
	Events.reload_checkpoint_requested.emit("menu")


func _on_restart() -> void:
	close()
	Events.sandbox_reset_requested.emit("menu_restart")


func _on_quit_title() -> void:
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
