class_name SettingsPages
extends RefCounted
## The Settings and Controls pages, shared by the pause menu and the title screen (P06): one
## instance per screen. The screen adds the pages it builds and forwards its _input events to
## handle_input(), which runs the rebinding capture: the next key or mouse button (keyboard
## column) or pad button / trigger (controller column) becomes the binding; Esc cancels.
##
## Settings rows apply live; a slider writes the settings file when a drag ends, and SAVE_AFTER_S
## after its last change by keys, pad or wheel (so a change is kept even when the menu is never
## closed: the title screen, a closed browser tab). P14 added the graphics preset row (graphics_row), FPS1 the
## "Show frame rate" row under it (frame_rate_row).
##
## P19 (audio): the page opens with an Audio section - Master, Music, Ambience, Effects and
## Interface volumes (0-100 %, applied live through Settings.changed) and "Mute when the window
## loses focus" - then the camera, control and display rows.
##
## P16 (pad and keyboard): settings_rows() and controls_rows() give the screens their focus rows
## (one row per setting; a keyboard and a controller binding button per action, then Reset); the
## scroll areas follow the focus. The controller row "Button prompts" (Auto / Keyboard and mouse /
## Controller) pins the glyphs the prompts show (Settings "prompt_device"). Esc still cancels a
## capture, and a capture also ends by itself after CAPTURE_TIMEOUT_S (the screen calls
## update_capture() every frame), so a controller-only player is never stuck in it.

const CAPTURE_TIMEOUT_S := 6.0
## A slider moved with keys, the pad or the wheel writes the settings file this long after its last step.
const SAVE_AFTER_S := 0.5
## H6 (the H4 weak point "the settings page scrolls sideways for its long labels"): the label column's width; a
## longer label wraps onto a second line within it, so the page never scrolls sideways.
const LABEL_W := 330.0
## The Button prompts row: [setting value, label].
const PROMPT_OPTIONS := [["auto", "Auto (last device)"], ["keyboard", "Keyboard and mouse"],
	["pad", "Controller"]]
## FPS1: the frame-rate row's label (frame_rate_row).
const FRAME_RATE_TEXT := "Show frame rate (a small number in the corner: how smoothly the game is running)"
## P19: the Audio section's sliders: [label, setting key] (Settings volume_*, 0..1; 0 mutes).
const AUDIO_SLIDERS := [["Master volume", "volume_master"], ["Music", "volume_music"],
	["Ambience", "volume_ambience"], ["Effects", "volume_sfx"], ["Interface", "volume_ui"]]

var _capture_action := ""
var _capture_pad := false
var _capture_ms := 0
var _capture_label: Label
var _binding_buttons: Dictionary = {}
var _settings_rows: Array = []    ## [[Control]] one per setting row, top to bottom
var _controls_rows: Array = []    ## [[keyboard Button, controller Button]] per action, then [[Reset]]


# --------------------------------------------------------------------------- settings page

func build_settings() -> Control:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 400)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED   # H6: the labels wrap instead
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	_settings_rows.clear()
	# P19: the Audio section first (five volumes and the focus mute; pad-navigable like every row).
	section_header(grid, "Audio")
	for entry: Array in AUDIO_SLIDERS:
		_row(volume_row(grid, str(entry[0]), str(entry[1])))
	_row(check_row(grid, "Mute when the window loses focus", "mute_when_unfocused"))
	section_header(grid, "Camera, controls and display")
	_row(slider_row(grid, "Mouse sensitivity", "mouse_sensitivity", 0.02, 0.6, 0.01))
	_row(slider_row(grid, "Stick look speed", "stick_look_speed_deg_s", 60.0, 400.0, 5.0))
	_row(check_row(grid, "Invert look Y", "invert_y"))
	_row(slider_row(grid, "Field of view", "fov_deg", 60.0, 100.0, 1.0))
	_row(option_row(grid, "Sprint", "sprint_mode", ["hold", "toggle"]))
	_row(option_row(grid, "Lock-on", "lock_mode", ["toggle", "hold"]))
	_row(check_row(grid, "Double-tap a direction to dodge", "double_tap_dodge"))   # H2
	_row(slider_row(grid, "Camera shake", "camera_shake", 0.0, 1.0, 0.05))
	_row(slider_row(grid, "Head bob (first person)", "head_bob", 0.0, 1.0, 0.05))
	_row(check_row(grid, "Boss framing (the largest titans tower)", "boss_framing"))   # G1
	_row(check_row(grid, "Smooth motion (draw movement between the game's ticks)", "smooth_motion"))   # H3
	_row(slider_row(grid, "Hit flash", "hit_flash", 0.0, 1.0, 0.05))
	_row(slider_row(grid, "Controller vibration", "vibration", 0.0, 1.0, 0.05))
	_row(prompts_row(grid))
	_row(check_row(grid, "First-person lock aim assist", "fp_aim_assist"))
	_row(check_row(grid, "Damage numbers", "damage_numbers"))
	# OPEN1: the clean HUD (the default; above the graphics preset, whose frame-rate row and the Gameplay section follow it) or every number and label (Hud.clean())
	_row(option_row(grid, "HUD (Clean: quiet bars, one quest line; Full: every number and name)", Hud.HUD_STYLE,
		["clean", "full"]))
	_row(graphics_row(grid))
	_row(frame_rate_row(grid))   # FPS1: under the graphics preset (the Gameplay rows keep their places)
	if DisplaySettings.available():
		display_rows(grid, _row)   # DESK2: the desktop build's display (not on the Web)
	# H4: the gameplay choices (after the display's rows, so every earlier row keeps its place).
	section_header(grid, "Gameplay")
	# U1: the mini-map (its size or off, north up or turning with the camera; its zoom keys are on the Controls page;
	# above the crush row, which stays the page's last)
	_row(option_row(grid, "Mini-map", HudMinimap.SETTING, HudMinimap.SIZE_NAMES))
	_row(check_row(grid, "Mini-map turns with the camera (else north is up)", HudMinimap.ROTATE_SETTING))
	# N1: the giant's natural abilities as he grows (above the crush row, which stays the page's last)
	_row(check_row(grid, "Pick up people (from stage %d; %s near a person)" % [NaturalAbilities.PICKUP_STAGE,
		InputBindings.describe_action("interact", false)], NaturalAbilities.PICKUP_SETTING))
	# HUNT1: what the giant eats (sheep and food by default; people; nothing), in the eat row's place
	var diet := option_row(grid, "What your giant eats (%s)" % InputBindings.describe_action("eat", false),
		NaturalAbilities.DIET_SETTING, [NaturalAbilities.DIET_FOOD, NaturalAbilities.DIET_PEOPLE, NaturalAbilities.DIET_OFF])
	for i in diet.item_count:
		diet.set_item_text(i, str(NaturalAbilities.DIET_NAMES.get(
			[NaturalAbilities.DIET_FOOD, NaturalAbilities.DIET_PEOPLE, NaturalAbilities.DIET_OFF][i], "")))
	_row(diet)
	# HUNT1: townsfolk step aside and a town forgives an accident; a titan's opening glows and is named
	_row(check_row(grid, "Gentle with townsfolk (they step aside; an accident never angers a town)",
		CrushRules.GENTLE_SETTING))
	_row(check_row(grid, "Titan hints (his weak point glows when it opens)", "titan_hints"))
	_row(check_row(grid, "Crush underfoot (feet crush what they cover; %s)"
		% InputBindings.describe_action("crush_toggle", false), CrushRules.SETTING))
	return scroll


## DESK2: the desktop build's Display section (DisplaySettings): window, vsync, frame limit, 3D resolution, shadows
## and ambient occlusion. Each applies at once; ambient occlusion only does anything on the desktop renderer.
static func display_rows(grid: GridContainer, add: Callable) -> void:
	section_header(grid, "Display")
	add.call(option_row(grid, "Window", "window_mode", DisplaySettings.WINDOW_MODES))
	var v := check_row(grid, "Vertical sync (no tearing; the frame rate follows the screen's)", "vsync")
	add.call(v)
	var f := option_row(grid, "Frame rate limit", "max_fps", DisplaySettings.FPS_LIMITS)
	f.set_item_text(0, "None")
	add.call(f)
	add.call(slider_row(grid, "3D resolution (lower runs faster; the text stays sharp)", "render_scale", 0.5, 1.0, 0.05,
		func(x: float) -> String: return "%d%%" % roundi(x * 100.0)))
	add.call(option_row(grid, "Shadow detail", "shadow_detail", DisplaySettings.SHADOW_DETAILS))
	var ao := check_row(grid, "Ambient occlusion (soft shade in creases and under things)", "ambient_occlusion")
	if not LevelRoot.full_renderer():
		ao.disabled = true
		ao.tooltip_text = "Only the desktop renderer (Forward+) draws it."
	add.call(ao)


## H6: a row's label: LABEL_W wide, wrapping at word boundaries.
static func row_label(text: String) -> Label:
	var l := UiKit.label(text, 15)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(LABEL_W, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _row(c: Control) -> void:
	_settings_rows.append([c])


## The settings page's focus rows (one control per row, top to bottom; P16).
func settings_rows() -> Array:
	return _settings_rows.duplicate()


## A slider row: applied live (Settings.changed); the settings file is written when a drag ends, and SAVE_AFTER_S
## after the last change made with keys, the pad or the wheel (its "Save" timer, restarted by each change). `fmt`
## turns the value into the words beside it ("%.2f" when none).
static func slider_row(grid: GridContainer, text: String, key: String, lo: float, hi: float, step: float,
		fmt := Callable()) -> HSlider:
	grid.add_child(row_label(text))
	var show := fmt if fmt.is_valid() else func(v: float) -> String: return "%.2f" % v
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Settings.get_value(key))
	s.custom_minimum_size = Vector2(260, 24)
	s.focus_mode = Control.FOCUS_ALL
	var value_label := UiKit.label(show.call(s.value), 13, UiKit.MUTED)
	var save := Timer.new()
	save.name = "Save"
	save.one_shot = true
	save.wait_time = SAVE_AFTER_S
	save.process_mode = Node.PROCESS_MODE_ALWAYS   # (the pause menu pauses the game)
	save.timeout.connect(Settings.flush)
	s.add_child(save)
	s.value_changed.connect(func(v: float) -> void:
		Settings.set_value(key, v, false)
		value_label.text = show.call(v)
		if save.is_inside_tree():
			save.start())
	s.drag_ended.connect(func(_changed: bool) -> void:
		save.stop()
		Settings.flush())
	var h := HBoxContainer.new()
	h.add_child(s)
	h.add_child(value_label)
	grid.add_child(h)
	return s


## A volume slider (P19): 0-100 % in steps of 5, applied live (the Audio autoload listens to
## Settings.changed), saved as every slider is.
static func volume_row(grid: GridContainer, text: String, key: String) -> HSlider:
	return slider_row(grid, text, key, 0.0, 1.0, 0.05, volume_text)


static func volume_text(v: float) -> String:
	return "Off" if v <= 0.0001 else "%d %%" % int(round(v * 100.0))


## A section title spanning the grid's two columns (not focusable).
static func section_header(grid: GridContainer, text: String) -> void:
	grid.add_child(UiKit.label(text, 17, UiKit.WARN))
	grid.add_child(Control.new())


static func check_row(grid: GridContainer, text: String, key: String) -> CheckBox:
	grid.add_child(row_label(text))
	var c := CheckBox.new()
	c.button_pressed = bool(Settings.get_value(key))
	c.text = "On" if c.button_pressed else "Off"
	c.toggled.connect(func(on: bool) -> void:
		c.text = "On" if on else "Off"
		Settings.set_value(key, on))
	grid.add_child(c)
	return c


static func option_row(grid: GridContainer, text: String, key: String, options: Array) -> OptionButton:
	grid.add_child(row_label(text))
	var o := OptionButton.new()
	for i in options.size():
		o.add_item(str(options[i]).capitalize(), i)
		if options[i] == Settings.get_value(key):
			o.select(i)
	o.item_selected.connect(func(i: int) -> void: Settings.set_value(key, options[i]))
	grid.add_child(o)
	return o


## The graphics preset row (P14): Low (shorter shadows and scenery range, no MSAA: the
## reference-PC measurement preset) or Medium. Changing it applies at once (LevelRoot listens).
## A --graphics flag fixes the preset for the run: the row then shows the preset in effect, disabled,
## with the reason as its tooltip. Play 1: in the web build the row changes the web's own setting
## (Settings.graphics_setting_key; Low until the player chooses) and is never locked.
static func graphics_row(grid: GridContainer) -> OptionButton:
	var key := Settings.graphics_setting_key()
	var o := option_row(grid, "Graphics preset", key, Settings.GRAPHICS_QUALITIES)
	o.select(maxi(0, Settings.GRAPHICS_QUALITIES.find(Settings.graphics_quality)))
	o.tooltip_text = "Low: shorter shadow and scenery distances, no MSAA (the reference-PC preset). " \
		+ "Medium: the full distances with MSAA. Each level's record sets the numbers."
	if OS.has_feature("web"):
		o.tooltip_text += " In the browser Medium draws more and may run slower on a modest machine."
	var reason := Settings.graphics_lock_reason()
	if reason != "":
		o.disabled = true
		o.tooltip_text = reason
	return o


## FPS1: the "Show frame rate" row: on, a small readout in the bottom-right corner of every screen (FrameRateReadout:
## the frames per second and the slowest recent frame), shown or hidden at once and saved like every check row. The
## label says what it is; the check box's tooltip gives the numbers.
static func frame_rate_row(grid: GridContainer) -> CheckBox:
	var c := check_row(grid, FRAME_RATE_TEXT, FrameRateReadout.SETTING)
	c.tooltip_text = ("The frames per second over the last half second, and the slowest single frame of the last two "
		+ "seconds. White at %d or more, yellow below %d, red below %d.") % [FrameRateReadout.FINE_FPS,
		FrameRateReadout.FINE_FPS, FrameRateReadout.BAD_FPS]
	return c


## The controller row "Button prompts" (P16): which buttons the prompts, the hotbar and the
## tutorial texts name - the last device used (Auto), always the keyboard and mouse, or always the
## controller.
static func prompts_row(grid: GridContainer) -> OptionButton:
	grid.add_child(row_label("Button prompts"))
	var o := OptionButton.new()
	var current := str(Settings.get_value("prompt_device"))
	for i in PROMPT_OPTIONS.size():
		o.add_item(str(PROMPT_OPTIONS[i][1]), i)
		if PROMPT_OPTIONS[i][0] == current:
			o.select(i)
	o.tooltip_text = "Auto shows the buttons of the keyboard and mouse or the controller, whichever you used last."
	o.item_selected.connect(func(i: int) -> void: Settings.set_value("prompt_device", str(PROMPT_OPTIONS[i][0])))
	grid.add_child(o)
	return o


# --------------------------------------------------------------------------- controls page

func build_controls() -> Control:
	var v := VBoxContainer.new()
	var hint := UiKit.label("Select a binding (click, Enter or pad A), then press the new key or button. Esc cancels.",
		13, UiKit.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 360)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	v.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	scroll.add_child(grid)
	grid.add_child(UiKit.label("Action", 14, UiKit.MUTED))
	grid.add_child(UiKit.label("Keyboard / mouse", 14, UiKit.MUTED))
	grid.add_child(UiKit.label("Controller", 14, UiKit.MUTED))
	_controls_rows.clear()
	for action_name: String in InputBindings.ACTIONS:
		grid.add_child(UiKit.label(InputBindings.LABELS.get(action_name, action_name), 14))
		var row: Array = []
		for pad in [false, true]:
			var b := UiKit.button("", 13)
			b.custom_minimum_size = Vector2(190, 0)
			b.pressed.connect(begin_capture.bind(action_name, pad))
			grid.add_child(b)
			_binding_buttons["%s|%s" % [action_name, pad]] = b
			row.append(b)
		_controls_rows.append(row)
	_capture_label = UiKit.label("", 14, UiKit.WARN)
	v.add_child(_capture_label)
	var reset := UiKit.button("Reset all bindings to defaults", 14)
	reset.pressed.connect(_reset_bindings)
	v.add_child(reset)
	_controls_rows.append([reset])
	refresh_bindings()
	return v


## The controls page's focus rows (P16): [keyboard, controller] binding buttons per action, then
## the Reset button.
func controls_rows() -> Array:
	return _controls_rows.duplicate()


func refresh_bindings() -> void:
	for key: String in _binding_buttons:
		var parts := key.split("|")
		var b: Button = _binding_buttons[key]
		if is_instance_valid(b):
			b.text = InputBindings.describe_action(parts[0], parts[1] == "true")


func is_capturing() -> bool:
	return _capture_action != ""


func begin_capture(action_name: String, pad: bool) -> void:
	_capture_action = action_name
	_capture_pad = pad
	_capture_ms = Time.get_ticks_msec()
	if _capture_label != null and is_instance_valid(_capture_label):
		_capture_label.text = "Press a %s for '%s'... (Esc cancels; it gives up after %d s)" % [
			"controller button" if pad else "key or mouse button",
			InputBindings.LABELS.get(action_name, action_name), int(CAPTURE_TIMEOUT_S)]


func cancel_capture() -> void:
	_capture_action = ""
	if _capture_label != null and is_instance_valid(_capture_label):
		_capture_label.text = ""


## Called every frame by the screen (P16): a capture nobody answered ends after CAPTURE_TIMEOUT_S
## (real time; a controller has no Esc). Returns true when it just timed out.
func update_capture(now_ms: int = -1) -> bool:
	if _capture_action == "":
		return false
	var now := now_ms if now_ms >= 0 else Time.get_ticks_msec()
	if now - _capture_ms < int(CAPTURE_TIMEOUT_S * 1000.0):
		return false
	cancel_capture()
	if _capture_label != null and is_instance_valid(_capture_label):
		_capture_label.text = "No input: the binding was not changed."
	return true


func _reset_bindings() -> void:
	Settings.reset_bindings()
	refresh_bindings()


## Feed every input event while the controls page is visible. Returns true when the event was
## used by the rebinding capture (the screen then marks it handled).
func handle_input(event: InputEvent) -> bool:
	if _capture_action == "":
		return false
	if event is InputEventMouseMotion:
		return false
	if event is InputEventKey and (event as InputEventKey).keycode == KEY_ESCAPE and event.is_pressed():
		cancel_capture()
		return true
	if not event.is_pressed() and not (event is InputEventJoypadMotion):
		return false
	var is_pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if is_pad != _capture_pad:
		return false
	# Holding the modifier (LT) while choosing a combo button must not bind the modifier itself.
	if InputBindings.COMBO_ACTIONS.has(_capture_action) and event.is_action("ability_modifier"):
		return false
	var d := InputBindings.event_to_dict(event)
	if d.is_empty():
		return false
	var conflicts := Settings.find_conflicts(_capture_action, d)
	Settings.set_action_binding(_capture_action, _capture_pad, d)
	if _capture_label != null and is_instance_valid(_capture_label):
		_capture_label.text = ("Bound %s. Also used by: %s" % [InputBindings.describe(d), ", ".join(conflicts)]) \
			if not conflicts.is_empty() else "Bound %s." % InputBindings.describe(d)
	_capture_action = ""
	refresh_bindings()
	return true
