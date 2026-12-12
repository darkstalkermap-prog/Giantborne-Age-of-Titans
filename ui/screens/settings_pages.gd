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
## GUIDE1: the graphics row's label.
const GRAPHICS_TEXT := "Graphics quality"
const FRAME_RATE_TEXT := "Show frame rate (a small number in the corner: how smoothly the game is running)"
## P19: the Audio section's sliders: [label, setting key] (Settings volume_*, 0..1; 0 mutes).
const AUDIO_SLIDERS := [["Master volume", "volume_master"], ["Music", "volume_music"],
	["Ambience", "volume_ambience"], ["Effects", "volume_sfx"], ["Interface", "volume_ui"]]

var _capture_action := ""
var _capture_pad := false
var _capture_ms := 0
var _capture_label: Label
var _binding_buttons: Dictionary = {}
var _settings_rows: Array = []    ## [[Control]] one per setting row, top to bottom (both sub-pages)
## GUIDE1: the Basic and Advanced sub-pages: their scrolls, tab buttons, rows, the one shown and the one being built.
const SUB_PAGES := ["Basic", "Advanced"]
signal sub_page_changed(sub: String)
var _sub_pages: Dictionary = {}
var _sub_tabs: Dictionary = {}
var _sub_rows: Dictionary = {"Basic": [], "Advanced": []}
var _sub := "Basic"
var _adding_to := "Basic"
## GUIDE1: set by a screen that can open the report panel (the pause menu) before build_settings: the Advanced page's
## About then has "Send a report".
var report_callback := Callable()
var report_button: Button
var _controls_rows: Array = []    ## [[keyboard Button, controller Button]] per action, then [[Reset]]


# --------------------------------------------------------------------------- settings page

func build_settings() -> Control:
	# GUIDE1 (the new-player audit, finding 21: about 30 technical rows on one page): two pages behind a tab row -
	# Basic (what a new player may want: difficulty, the HUD, tips, volume, camera speed, graphics and the gameplay
	# switches) and Advanced (the rest, the display and About). Plain-word labels.
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	root.add_child(tabs)
	_sub_tabs.clear()
	_sub_pages.clear()
	for sub: String in SUB_PAGES:
		var b := UiKit.button(sub, 15)
		b.custom_minimum_size = Vector2(150, 0)
		b.pressed.connect(show_sub_page.bind(sub))
		tabs.add_child(b)
		_sub_tabs[sub] = b
	_settings_rows.clear()
	_sub_rows = {"Basic": [], "Advanced": []}
	var basic := _sub_scroll(root, "Basic")
	_build_basic(basic)
	var advanced := _sub_scroll(root, "Advanced")
	_build_advanced(advanced)
	show_sub_page("Basic")
	return root


## GUIDE1: a sub-page's scroll and grid (the grid is returned; the scroll is the sub-page).
func _sub_scroll(root: Control, sub: String) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.name = sub
	scroll.custom_minimum_size = Vector2(0, 360)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED   # H6: the labels wrap instead
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	root.add_child(scroll)
	_sub_pages[sub] = scroll
	_adding_to = sub
	return grid


## GUIDE1: the Basic page. The Gameplay section is its last, and the crush row its last row (other features add
## their switches there).
func _build_basic(grid: GridContainer) -> void:
	section_header(grid, "Play")
	_row(difficulty_row(grid))
	_row(option_row(grid, "Screen style (Clean: only what you need; Full: every number and name)", Hud.HUD_STYLE,
		["clean", "full"]))
	_row(check_row(grid, "Show tips", "show_tips"))
	section_header(grid, "Sound and picture")
	_row(volume_row(grid, "Volume", "volume_master"))
	_row(slider_row(grid, "Camera speed (mouse)", "mouse_sensitivity", 0.02, 0.6, 0.01))
	_row(slider_row(grid, "Camera speed (controller)", "stick_look_speed_deg_s", 60.0, 400.0, 5.0))
	_row(graphics_row(grid))
	# H4: the gameplay choices (U1: the mini-map; N1: the natural abilities; the crush row stays the page's last)
	section_header(grid, "Gameplay")
	_row(option_row(grid, "Mini-map", HudMinimap.SETTING, HudMinimap.SIZE_NAMES))
	_row(check_row(grid, "Mini-map turns with the camera (else north is up)", HudMinimap.ROTATE_SETTING))
	# GROW1: how a level's reward is taken, and the way to a shrine that can grow him (above the crush row)
	_row(option_row(grid, "Level-up choices (Cards: pick 1 of 2; Automatic: chosen for you)", LevelCards.SETTING,
		LevelCards.MODES))
	_row(check_row(grid, "Show the way to a shrine when you can grow", GrowGuide.SETTING))
	# N1: the giant's natural abilities as he grows (above the crush row, which stays the page's last)
	_row(check_row(grid, "Pick up people (once you are big enough; %s near a person - hold it beside a quest giver)"
		% InputBindings.describe_action("interact", false), NaturalAbilities.PICKUP_SETTING))   # FIX1, TALK1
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


## GUIDE1: the Advanced page - the other sounds, the camera and controls, the frame rate, the desktop's display,
## saving, the developer tools and About (the version, small; "Send a report" where the screen can open it).
func _build_advanced(grid: GridContainer) -> void:
	# P19: the Audio section (the other volumes and the focus mute; the master volume is on Basic)
	section_header(grid, "Sound")
	for entry: Array in AUDIO_SLIDERS:
		if str(entry[1]) != "volume_master":
			_row(volume_row(grid, str(entry[0]), str(entry[1])))
	_row(check_row(grid, "Mute when the window loses focus", "mute_when_unfocused"))
	section_header(grid, "Camera and controls")
	_row(check_row(grid, "Flip the camera up and down", "invert_y"))
	_row(slider_row(grid, "How wide you see (field of view)", "fov_deg", 60.0, 100.0, 1.0))
	_row(option_row(grid, "Run button", "sprint_mode", ["hold", "toggle"]))
	_row(option_row(grid, "Lock-on button", "lock_mode", ["toggle", "hold"]))
	_row(check_row(grid, "Double-tap a direction to dodge", "double_tap_dodge"))   # H2
	_row(slider_row(grid, "Camera shake", "camera_shake", 0.0, 1.0, 0.05))
	_row(slider_row(grid, "Head bob (looking through his eyes)", "head_bob", 0.0, 1.0, 0.05))
	_row(check_row(grid, "Big titans tower over the camera", "boss_framing"))   # G1
	_row(check_row(grid, "Smooth motion (draw movement between the game's ticks)", "smooth_motion"))   # H3
	_row(slider_row(grid, "Flash when hit", "hit_flash", 0.0, 1.0, 0.05))
	_row(slider_row(grid, "Controller vibration", "vibration", 0.0, 1.0, 0.05))
	_row(prompts_row(grid))
	_row(check_row(grid, "Aim help when looking through his eyes", "fp_aim_assist"))
	# LATE1: a move learned by growing takes an outgrown move's key on a full hotbar
	_row(check_row(grid, "New moves from growing go on a key (an old move gives way)", Progression.NEW_MOVES_SETTING))
	_row(check_row(grid, "Damage numbers", "damage_numbers"))
	_row(frame_rate_row(grid))   # FPS1
	_row(check_row(grid, AdaptiveQuality.TEXT, AdaptiveQuality.SETTING))   # PERF3
	if DisplaySettings.available():
		display_rows(grid, _row)   # DESK2: the desktop build's display (not on the Web)
	section_header(grid, "Saving")
	_row(check_row(grid, "Save by itself every few minutes (never in a fight)", "autosave"))
	# FIX1: a boss or titan who beats him: he wakes just outside the fight, not at the last checkpoint
	_row(check_row(grid, "After a boss beats you, wake by the fight (not at the last checkpoint)", ArenaWake.SETTING))
	section_header(grid, "Giant feats")   # FEATS1: the short challenges near the paths (GiantFeat)
	_row(check_row(grid, "Show feats (short giant challenges near the paths)", GiantFeat.SETTING))
	# POL2: trees he pushed over grow back after a while, out of sight (PlayerTrees.regrow_step)
	_row(check_row(grid, "Felled trees grow back (out of sight, after a while)", PlayerTrees.REGROW_SETTING))
	# LATE2: the small folk on the roads north of the rim (RoadLife; raiders' camps are shown either way)
	_row(check_row(grid, "Life on the northern roads (traders, shepherds, herders, watchmen)", RoadLife.SETTING))
	# HOME2: the golden evening light in his home above the clouds (HomeLook)
	_row(check_row(grid, HomeLook.TEXT, HomeLook.SETTING))   # HOME2
	_row(check_row(grid, ChimneySmoke.TEXT, ChimneySmoke.SETTING))   # TOWN1
	# BUG2: where the HUD's quick toggles (throw, trample, eat) sit, and the throw switch (the Basic page is kept short:
	# the other two toggles' rows - Gentle with townsfolk, What your giant eats - are on it)
	section_header(grid, "Quick toggles")
	var quick := option_row(grid, "Quick toggles (on-screen switches for throw, trample and eat)", HudQuickToggles.SETTING,
		HudQuickToggles.LAYOUTS)
	for i in quick.item_count:
		quick.set_item_text(i, str(HudQuickToggles.LAYOUT_NAMES[HudQuickToggles.LAYOUTS[i]]))
	_row(quick)
	_row(check_row(grid, "Throw what you hold (attack while holding; %s)"
		% InputBindings.describe_action("toggle_throws", false), PlayerGrab.THROWS_SETTING))
	section_header(grid, "About")
	_row(check_row(grid, "Developer tools (Sandbox, version and report on the menus)", DevFlags.SETTING))
	var version := UiKit.label(DevFlags.version_line(), 12, UiKit.MUTED)
	version.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	version.custom_minimum_size = Vector2(LABEL_W, 0)
	grid.add_child(version)
	report_button = UiKit.button("Send a report", 14)
	report_button.tooltip_text = "Tell us how the game ran in the last two minutes."
	report_button.visible = report_callback.is_valid()
	report_button.pressed.connect(func() -> void:
		if report_callback.is_valid():
			report_callback.call())
	grid.add_child(report_button)
	if report_button.visible:
		_row(report_button)


## GUIDE1: the Difficulty row - Story (enemies hit much softer), Normal (the default) or (BAL1) Hard.
static func difficulty_row(grid: GridContainer) -> OptionButton:
	grid.add_child(row_label("Difficulty"))
	var o := OptionButton.new()
	var current := str(Settings.get_value(Difficulty.SETTING))
	for i in Difficulty.OPTIONS.size():
		o.add_item(str(Difficulty.OPTIONS[i][1]), i)
		if Difficulty.OPTIONS[i][0] == current:
			o.select(i)
	o.tooltip_text = "Story: enemies hit you much softer and wind up their blows longer. Normal: the fight as it is meant.\n" \
		+ "Hard: enemies and titans hit harder, swing sooner and notice you sooner, and titans take more to bring down."
	o.item_selected.connect(func(i: int) -> void: Settings.set_value(Difficulty.SETTING, str(Difficulty.OPTIONS[i][0])))
	grid.add_child(o)
	return o


## GUIDE1: shows the Basic or the Advanced page (its tab marked); the screen's focus rows follow (sub_page_changed).
func show_sub_page(sub: String) -> void:
	if not _sub_pages.has(sub):
		return
	_sub = sub
	for key: String in _sub_pages:
		(_sub_pages[key] as Control).visible = key == sub
		if _sub_tabs.has(key):
			UiKit.set_tab_open(_sub_tabs[key], key == sub)
	sub_page_changed.emit(sub)


## GUIDE1: the sub-page shown ("Basic" or "Advanced").
func sub_page() -> String:
	return _sub


## GUIDE1: the tab button of a sub-page (tests).
func sub_tab(sub: String) -> Button:
	return _sub_tabs.get(sub)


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
	(_sub_rows[_adding_to] as Array).append([c])


## The settings page's focus rows (P16): GUIDE1 - the Basic / Advanced tab row, then one control per row of the
## sub-page shown, top to bottom.
func settings_rows() -> Array:
	var out: Array = []
	if not _sub_tabs.is_empty():
		out.append(SUB_PAGES.map(func(k: String) -> Control: return _sub_tabs[k]))
	out.append_array((_sub_rows.get(_sub, []) as Array).duplicate())
	return out


## GUIDE1: every setting row of both sub-pages, Basic first (tests).
func all_setting_rows() -> Array:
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
	_follow(c, key)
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
	_follow(o, key, options)
	return o


## BUG2: a check or option row shows its setting as it changes elsewhere (the HUD's quick toggles, the G key) while
## the page is shown: the row follows Settings.changed while it is in the tree.
static func _follow(c: Control, key: String, options: Array = []) -> void:
	var sync := func(changed_key: String) -> void:
		if changed_key != key or not is_instance_valid(c):
			return
		var v: Variant = Settings.get_value(key)
		if c is CheckBox:
			(c as CheckBox).set_pressed_no_signal(bool(v))
			(c as CheckBox).text = "On" if bool(v) else "Off"
		elif c is OptionButton and options.has(v) and (c as OptionButton).selected != options.find(v):
			(c as OptionButton).select(options.find(v))
	var follow := func() -> void:
		if not Settings.changed.is_connected(sync):
			Settings.changed.connect(sync)
		sync.call(key)
	c.tree_entered.connect(follow)
	c.tree_exiting.connect(func() -> void:
		if Settings.changed.is_connected(sync):
			Settings.changed.disconnect(sync))
	if c.is_inside_tree():
		follow.call()


## The graphics preset row (P14; GUIDE1: "Graphics quality"): Low (shorter shadows and scenery range, no MSAA: the
## reference-PC measurement preset) or Medium. Changing it applies at once (LevelRoot listens).
## A --graphics flag fixes the preset for the run: the row then shows the preset in effect, disabled,
## with the reason as its tooltip. Play 1: in the web build the row changes the web's own setting
## (Settings.graphics_setting_key; Low until the player chooses) and is never locked.
static func graphics_row(grid: GridContainer) -> OptionButton:
	var key := Settings.graphics_setting_key()
	var o := option_row(grid, GRAPHICS_TEXT, key, Settings.GRAPHICS_QUALITIES)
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
