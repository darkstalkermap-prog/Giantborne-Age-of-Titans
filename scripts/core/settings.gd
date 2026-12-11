extends Node
## Player settings (autoload "Settings"): camera comfort, accessibility, input bindings, the
## graphics preset and (P19) the audio volumes and focus mute.
##
## Stored in user://settings.json through SaveIO (schema-versioned, atomic replace, one
## backup). Pass "--no-user-settings" after "--" on the command line (tests, soak runs) to
## ignore and never touch the user's file.
##
## Graphics preset (P14, plan §3.16): the setting "graphics_quality" is "low" or "medium" (the
## desktop default). LevelRoot applies the level record's `render` preset for the quality in
## effect, `graphics_quality` (Sun shadow distance, scenery visibility range, viewport MSAA). The
## command-line flag --graphics=low|medium (after "--") fixes the preset for one run without saving
## it (the reference-PC measurement uses --graphics=low).
## Play 1 (the owner: "the graphics settings are locked in low"): the web build kept Low whatever the
## player chose - the row was disabled. The web build now has its own setting, "graphics_quality_web"
## ("" until the player chooses: the level's web default, Low), so a first run in the browser still
## starts on Low and a desktop "medium" saved in the same browser storage before this never carried
## over; the player may choose Medium, saved like any other setting.
##
## Button prompts (P16): "prompt_device" is "auto" (prompts name the buttons of the device used
## last), "keyboard" or "pad"; apply_bindings() and set_value() hand it to
## InputBindings.set_prompt_mode.
##
## HUD style (OPEN1): "hud_style" is "clean" (the default: bars without numbers that fade while nothing changes, only
## the filled hotbar slots, one quest line, a brief centred tip, no far place names or world signs) or "full" (all of
## it, as before); Hud.clean() reads it. The mini-map is off by default (OPEN1).
##
## Show frame rate (FPS1): "show_frame_rate" (off by default) shows the frames per second and the slowest recent frame
## in the bottom-right corner of every screen; FrameRateReadout follows it at once through `changed`.

const PATH := "user://settings.json"
const SCHEMA_VERSION := 1
## The graphics presets (the keys of a level record's `render`; plan §2.8.3).
const GRAPHICS_QUALITIES := ["low", "medium"]
const GRAPHICS_DEFAULT := "medium"
## The web build's (single-threaded: the play link) preset until the player chooses one (Play 1).
const GRAPHICS_WEB := "low"
## Play 1: the web build's own setting ("" = not chosen yet: GRAPHICS_WEB / the level's web default).
const GRAPHICS_WEB_KEY := "graphics_quality_web"
const GRAPHICS_ARG := "--graphics="

const DEFAULTS := {
	"mouse_sensitivity": 0.12,        ## degrees of camera rotation per mouse pixel
	"stick_look_speed_deg_s": 180.0,
	"invert_y": false,
	"fov_deg": 75.0,
	"sprint_mode": "hold",            ## hold | toggle
	"lock_mode": "toggle",            ## toggle | hold
	"camera_shake": 1.0,              ## 0..1
	"head_bob": 0.5,                  ## 0..1 (first person)
	"boss_framing": true,             ## G1: the towering framing of a titan far bigger than the giant (CameraRig)
	"hit_flash": 1.0,                 ## 0..1
	"vibration": 1.0,                 ## 0..1 controller rumble
	"fp_aim_assist": true,            ## gentle first-person drift toward a locked target
	"damage_numbers": true,
	"graphics_quality": GRAPHICS_DEFAULT,   ## low | medium (P14); the desktop's
	"graphics_quality_web": "",             ## "" | low | medium (Play 1): the web build's; "" = its default, low
	"prompt_device": "auto",          ## auto | keyboard | pad: the buttons prompts name (P16)
	"bindings": {},                   ## action -> [event dicts]; replaces that action's defaults
	"bindings_layout": 3.0,           ## H2: the default layout the saved overrides were made against (migrate_bindings)
	"double_tap_dodge": true,         ## H2: a quick double tap of a move key dodges that way (InputRouter)
	"smooth_motion": true,            ## H3: bodies drawn between the simulation's ticks (MotionSmoothing)
	"crush_underfoot": true,          ## H4: his feet crush what they cover whole (CrushRules; the key G switches it)
	"pick_up_people": true,           ## N1: a giant picks people up (NaturalAbilities; off: no person is grabbed)
	"eat_people": true,               ## N1: kept for old settings files; HUNT1's giant_diet decides now (people)
	"giant_diet": "food",             ## HUNT1: what the giant eats: food (sheep and food stores) | people | off
	"gentle_townsfolk": true,         ## HUNT1: townsfolk step aside; an accidental crush never turns a town hostile
	"titan_hints": true,              ## HUNT1: a titan's opening glows and the HUD says where to hit ("Hit his knee!")
	"minimap": "off",                 ## U1: the HUD's mini-map: off | small | medium | large (HudMinimap; OPEN1: off by default)
	"minimap_rotate": false,          ## U1: the mini-map turns with the camera (else north is up)
	"minimap_zoom": 1.0,              ## U1: the mini-map's zoom level (HudMinimap.ZOOM_M's index; a float, as JSON reads it back)
	"camera_mode": 0.0,               ## the camera the giant starts in: 0 third person, 1 first person (session.camera_mode)
	"hud_style": "clean",             ## OPEN1: clean (the quiet HUD a new player sees) | full (every number and label: Hud.clean())
	"show_frame_rate": false,         ## FPS1: a small frame-rate readout in the bottom-right corner (FrameRateReadout)
	"adaptive_quality": true,         ## PERF3: lower the 3D resolution, then the shadows, while frames stay slow (AdaptiveQuality)
	"level_up_choices": "cards",      ## GROW1: a level's reward as a choice of two cards | automatic (LevelCards)
	"grow_guide": true,               ## GROW1: "You can GROW!", the compass mark and the shrine's light (GrowGuide)
	"new_moves_take_a_key": true,     ## LATE1: a move earned by growing takes an outgrown move's key on a full hotbar
	"show_feats": true,               ## FEATS1: the giant feats' stones, their marks and prompts (GiantFeat)
	"trees_regrow": true,             ## POL2: felled trees grow back out of sight after a while (PlayerTrees)
	"road_life": true,                ## LATE2: caravans, shepherds, herders and watchmen on the roads north of the rim (RoadLife)
	"boss_respawn_near": true,        ## FIX1: after falling in a boss or titan fight he wakes just outside it (ArenaWake)
	"home_evening_light": true,       ## HOME2: his home in the clouds is lit by a low golden evening sun (HomeLook)
	"chimney_smoke": true,            ## TOWN1: wisps of smoke from the towns' chimneys (ChimneySmoke)
	# BUG2: the HUD's quick toggles (HudQuickToggles) and the throw switch
	"quick_toggles": "bar",           ## bar (a row right of the hotbar) | side (a column up the right edge) | off
	"throws": true,                   ## light / heavy while holding throws it (PlayerGrab; off: it stays in his hand)
	"giant_diet_kept": "food",        ## the diet the eating toggle turns back on (the last giant_diet that was not off)
	# DESK2: the desktop build's display (DisplaySettings; no rows and no effect on the Web)
	"window_mode": "windowed",        ## windowed | fullscreen
	"vsync": true,
	"max_fps": "0",                   ## 0 (none) | 30 | 60 | 120 | 144
	"render_scale": 1.0,              ## 0.5..1: the 3D view's resolution under the window's
	"shadow_detail": "high",          ## normal (2048 px) | high (4096 px) sun shadows
	"ambient_occlusion": true,        ## Forward+ only
	# Audio (P19, plan M6-M9 §2.5): 0..1 on top of the mix's bus levels (0 mutes), applied by the
	# Audio autoload with AudioServer bus volumes; Master ramps to -80 dB while the window is
	# unfocused (or the browser tab hidden) when mute_when_unfocused is on.
	"volume_master": 1.0,
	"volume_music": 0.8,
	"volume_ambience": 0.8,
	"volume_sfx": 1.0,
	"volume_ui": 0.8,
	"mute_when_unfocused": true,
	# GUIDE1: difficulty, tips, autosave and the developer tools (docs/systems/GUIDE1.md)
	"difficulty": "normal",           ## story (enemies hit much softer: Difficulty) | normal | hard (BAL1: harder, faster)
	"show_tips": true,                ## the tips on screen (their whole text stays in the journal's Tips)
	"autosave": true,                 ## a quiet save every few minutes of calm play (GameSession.AUTOSAVE_S)
	"dev_tools": false,               ## the prototype's tools: Sandbox, the version line, "Send a report" on pause (DevFlags)
}
const RANGES := {
	"mouse_sensitivity": [0.02, 0.6], "stick_look_speed_deg_s": [60.0, 400.0],
	"fov_deg": [60.0, 100.0], "camera_shake": [0.0, 1.0], "head_bob": [0.0, 1.0],
	"hit_flash": [0.0, 1.0], "vibration": [0.0, 1.0], "camera_mode": [0.0, 1.0],
	"volume_master": [0.0, 1.0], "volume_music": [0.0, 1.0], "volume_ambience": [0.0, 1.0],
	"volume_sfx": [0.0, 1.0], "volume_ui": [0.0, 1.0], "render_scale": [0.5, 1.0],
}
## The "Button prompts" choices (P16; InputBindings.PROMPT_MODES).
const PROMPT_DEVICES := ["auto", "keyboard", "pad"]
const ENUMS := {"sprint_mode": ["hold", "toggle"], "lock_mode": ["toggle", "hold"],
	"graphics_quality": GRAPHICS_QUALITIES, "graphics_quality_web": ["", "low", "medium"],
	"prompt_device": PROMPT_DEVICES, "minimap": ["off", "small", "medium", "large"],
	"hud_style": ["clean", "full"],
	"level_up_choices": ["cards", "automatic"],   # GROW1
	"window_mode": ["windowed", "fullscreen"], "max_fps": ["0", "30", "60", "120", "144"],
	"shadow_detail": ["normal", "high"], "difficulty": ["story", "normal", "hard"],
	"giant_diet": ["food", "people", "off"],
	"quick_toggles": ["bar", "side", "off"], "giant_diet_kept": ["food", "people"]}   # BUG2

signal changed(key: String)

var values: Dictionary = {}
var load_message := ""
var persist := true
var _unsaved := false   ## changed with save=false (live slider drags) and not yet written
## Session state that survives sandbox resets. camera_mode (CameraRig: first or third person) starts from the saved
## "camera_mode" and is saved with the next write of the settings (flush(): the menus' close, losing focus, quitting).
var session := {"camera_mode": 0}
## How long after a change made without saving (a slider moved with the keys or a pad) the settings are written.
const SAVE_DELAY_S := 0.5
var _save_timer: Timer = null
## The preset of --graphics=low|medium for this run ("" = none; never saved).
var graphics_override := ""
## The graphics preset in effect (read-only): on the web the web setting (Low until chosen), else the
## --graphics flag, else the saved setting (resolve_graphics_quality).
var graphics_quality: String:
	get:
		return resolve_graphics_quality(str(get_value("graphics_quality")), graphics_override,
			OS.has_feature("web"), str(get_value(GRAPHICS_WEB_KEY)))


func _ready() -> void:
	values = DEFAULTS.duplicate(true)
	var args := OS.get_cmdline_user_args()
	persist = not args.has("--no-user-settings")
	var graphics := parse_graphics_arg(args)
	graphics_override = str(graphics.value)
	if str(graphics.error) != "":
		push_warning("[settings] " + str(graphics.error))
	if persist:
		load_settings()
	session["camera_mode"] = saved_camera_mode()
	apply_bindings()
	# H3: smooth motion follows the setting (headless runs keep it off: MotionSmoothing.wanted)
	MotionSmoothing.apply(get_tree())
	DisplaySettings.apply()   # DESK2: the window, vsync and frame limit (desktop only)
	changed.connect(func(key: String) -> void:
		if key == "smooth_motion":
			MotionSmoothing.apply(get_tree())
		elif DisplaySettings.WINDOW_KEYS.has(key):
			DisplaySettings.apply(key))


func load_settings() -> void:
	var result := SaveIO.read_json(PATH, SCHEMA_VERSION)
	load_message = result.message
	if int(result.get("future_version", 0)) > 0 and FileAccess.file_exists(PATH):
		# Keep the newer file instead of overwriting it on the next save.
		var keep := "user://settings.schema%d.rejected.json" % int(result.future_version)
		DirAccess.copy_absolute(PATH, keep)
		load_message += " It was kept as %s." % keep.get_file()
	if result.ok:
		_merge(result.data)
		# HUNT1: a file from before the diet: "Eat people" switched off means the giant eats nothing
		if not result.data.has("giant_diet") and result.data.get("eat_people", true) == false:
			values["giant_diet"] = "off"
		var layout := float(result.data.get("bindings_layout", 1.0))
		if layout < BINDINGS_LAYOUT:
			_migrate_saved_bindings(layout)
	if load_message != "":
		push_warning("[settings] " + load_message)


func _merge(data: Dictionary) -> void:
	for key: String in DEFAULTS:
		if not data.has(key):
			continue
		var v: Variant = data[key]
		var want: Variant = DEFAULTS[key]
		if typeof(want) == TYPE_FLOAT:
			if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
				continue
			v = float(v)
			if RANGES.has(key):
				v = clampf(v, RANGES[key][0], RANGES[key][1])
		elif typeof(v) != typeof(want):
			continue
		if ENUMS.has(key) and not ENUMS[key].has(v):
			continue
		if key == "bindings":
			v = _sanitize_bindings(v)
		values[key] = v


## Keeps an action's override only if every entry in it is valid; otherwise that action falls
## back to its default bindings (an override replaces the defaults, so a half-broken override
## could otherwise leave an action unbound). Problems are reported in load_message.
func _sanitize_bindings(raw: Dictionary) -> Dictionary:
	var clean := {}
	var dropped := PackedStringArray()
	for action_name: Variant in raw:
		if not InputBindings.ACTIONS.has(action_name) or typeof(raw[action_name]) != TYPE_ARRAY:
			dropped.append(str(action_name))
			continue
		var ok := true
		for ev: Variant in raw[action_name]:
			if InputBindings.validate_event_dict(ev) != "":
				ok = false
		if ok:
			clean[action_name] = raw[action_name]
		else:
			dropped.append(str(action_name))
	if not dropped.is_empty():
		load_message += (" " if load_message != "" else "") + \
			"Ignored invalid saved bindings for: %s (defaults used)." % ", ".join(dropped)
	return clean


# --------------------------------------------------------------------------- H2: the bindings' layout

## H2 (decision H2-2): the layout of the default bindings. 1 (to 0.19.0-m19): dodge Space, jump F; 2: jump Space
## (and F), dodge Ctrl; 3 (N1): the eat on Q and pad Y. Only the defaults moved: a player's override of an action
## always stands.
const BINDINGS_LAYOUT := 3.0
## Layout 1's keyboard defaults of the two actions that moved (their pad buttons never did).
const LAYOUT1_KEYS := {"dodge": [{"key": "Space"}], "jump": [{"key": "F"}]}
## The keys layout 2's defaults took (a player's own use of one keeps layout 1's for him).
const LAYOUT2_KEYS := ["Space", "Ctrl"]
## N1: layout 3's bindings of the new action "eat": Q, and pad Y (the Character menu's too: it eats only while he holds
## someone he may eat, InputRouter.eat_claims_input).
const LAYOUT3_EAT := [{"key": "Q"}, {"joy_button": "y"}]
## The actions that may share the eat's key or button: while the eat takes the press they do nothing with it -
## ScreenStack keeps their menus shut (its HOTKEYS) and the map's pin works on the map screen only. On a pad the LT
## combos (InputBindings.COMBO_ACTIONS) share it too: with LT held the combo takes the button first.
const EAT_SHARERS := ["inventory", "map", "journal", "character", "map_pin"]


## The saved overrides of a layout-1 settings file, made against the layout-2 defaults (pure; Settings calls it on
## load and saves the result once): a player who never rebound gets the new defaults; one who rebound the jump or
## the dodge, or put one of the moved keys (Space, Ctrl) on another action, keeps the jump and the dodge exactly as
## he had them (the one he did not rebind is pinned to its layout-1 key, its pad buttons as they are).
static func migrate_bindings(overrides: Dictionary, defaults: Dictionary) -> Dictionary:
	var out := overrides.duplicate(true)
	if out.is_empty():
		return out
	var touched := out.has("dodge") or out.has("jump")
	for action_name: Variant in out:
		if str(action_name) in ["dodge", "jump"] or typeof(out[action_name]) != TYPE_ARRAY:
			continue
		for ev: Variant in out[action_name]:
			if typeof(ev) == TYPE_DICTIONARY and LAYOUT2_KEYS.has(str((ev as Dictionary).get("key", ""))):
				touched = true
	if not touched:
		return out
	var acts: Dictionary = defaults.get("actions", {})
	for action_name: String in LAYOUT1_KEYS:
		if out.has(action_name):
			continue
		var events: Array = (LAYOUT1_KEYS[action_name] as Array).duplicate(true)
		for ev: Variant in acts.get(action_name, []):
			if typeof(ev) == TYPE_DICTIONARY and InputBindings.is_pad_event(ev):
				events.append((ev as Dictionary).duplicate())
		out[action_name] = events
	return out


## N1: the actions of the saved overrides that have the eat's new key or button (LAYOUT3_EAT) on them too, so that one
## press would do both while he holds someone (pure): {"key": [their names], "pad": [their names]}, only the taken
## ones. None when he has rebound the eat himself, or when only EAT_SHARERS (or, on a pad, LT combos) have it.
static func eat_clashes(overrides: Dictionary) -> Dictionary:
	var out := {}
	if overrides.has("eat"):
		return out
	for ev: Dictionary in LAYOUT3_EAT:
		var pad := InputBindings.is_pad_event(ev)
		var names := PackedStringArray()
		for action_name: Variant in overrides:
			var a := str(action_name)
			if EAT_SHARERS.has(a) or (pad and InputBindings.COMBO_ACTIONS.has(a)):
				continue
			if typeof(overrides[action_name]) == TYPE_ARRAY and (overrides[action_name] as Array).has(ev):
				names.append(str(InputBindings.LABELS.get(a, a)))
		if not names.is_empty():
			out["pad" if pad else "key"] = names
	return out


## The saved overrides of a layout-2 settings file, made against the layout-3 defaults (pure; Settings calls it on
## load after migrate_bindings and saves the result once): the eat keeps Q and pad Y unless he has one of them on
## another action of his (eat_clashes); then the eat goes without that one rather than take it from him, its other
## binding as it is. A player who never rebound, kept off Q and pad Y, or rebound the eat himself keeps what he has.
static func migrate_eat_binding(overrides: Dictionary) -> Dictionary:
	var out := overrides.duplicate(true)
	var clashes := eat_clashes(out)
	if clashes.is_empty():
		return out
	var events: Array = []
	for ev: Dictionary in LAYOUT3_EAT:
		if not clashes.has("pad" if InputBindings.is_pad_event(ev) else "key"):
			events.append(ev.duplicate())
	out["eat"] = events
	return out


## What the load says when migrate_eat_binding changes `overrides` ("" when it does not), in plain words with the
## actions' names as the Controls page shows them.
static func eat_migration_message(overrides: Dictionary) -> String:
	var clashes := eat_clashes(overrides)
	var out := PackedStringArray()
	if clashes.has("key"):
		out.append("Eat people now has its own key, Q. You had Q on %s, so Eat has no key yet: pick one on the Controls page."
			% " and ".join(clashes["key"]))
	if clashes.has("pad"):
		out.append(("Eat people now uses the pad's Y button. You had Y on %s, so Eat has no pad button yet: pick one on "
			+ "the Controls page.") % " and ".join(clashes["pad"]))
	return " ".join(out)


## Brings the saved overrides of a file of layout `from_layout` up to BINDINGS_LAYOUT one layout at a time (a layout-1
## file takes layout 2's step, then layout 3's), saves once, and says in load_message what changed for him.
func _migrate_saved_bindings(from_layout := 1.0) -> void:
	var b: Dictionary = values.get("bindings", {})
	var said := PackedStringArray()
	if from_layout < 2.0:
		var moved := migrate_bindings(b, GameData.get_record("input.default"))
		if moved != b:
			said.append("Jump is now Space and dodge Ctrl; you had rebound keys, so your dodge and jump stay as they were.")
		b = moved
	if from_layout < 3.0:
		var eat_line := eat_migration_message(b)
		if eat_line != "":
			said.append(eat_line)
		b = migrate_eat_binding(b)
	values["bindings"] = b
	values["bindings_layout"] = BINDINGS_LAYOUT
	save_settings()
	for line in said:
		load_message += (" " if load_message != "" else "") + line


func save_settings() -> Error:
	_unsaved = false
	if not persist:
		return OK
	var data := values.duplicate(true)
	data["schema_version"] = SCHEMA_VERSION
	var err := SaveIO.write_json(PATH, data)
	if err != OK:
		push_warning("[settings] could not save settings (error %d)" % err)
	return err


func get_value(key: String) -> Variant:
	return values.get(key, DEFAULTS.get(key))


func set_value(key: String, v: Variant, save := true) -> void:
	if RANGES.has(key):
		v = clampf(float(v), RANGES[key][0], RANGES[key][1])
	values[key] = v
	if key == "giant_diet" and str(v) in ENUMS.giant_diet_kept:
		values["giant_diet_kept"] = v   # BUG2: the eating toggle turns this diet back on
	if key == "prompt_device":
		InputBindings.set_prompt_mode(str(v))
	changed.emit(key)
	if save:
		save_settings()
	else:
		_unsaved = true
		_save_later()


## Writes pending changes (live slider edits, the camera the giant is in) - called on the menus' close, quit, window
## close, losing focus (a browser tab hidden or closed sends no close request), and SAVE_DELAY_S after a change made
## without saving.
func flush() -> void:
	var cam := clampi(int(session.get("camera_mode", 0)), 0, 1)
	if cam != saved_camera_mode():
		values["camera_mode"] = float(cam)
		_unsaved = true
	if _unsaved:
		save_settings()


## The saved camera mode (0 third person, 1 first person).
func saved_camera_mode() -> int:
	return 1 if float(get_value("camera_mode")) >= 0.5 else 0


## Starts (or restarts) the one-shot timer that flushes SAVE_DELAY_S after the last unsaved change: a slider moved
## with the keyboard or a pad never sends the mouse's drag_ended.
func _save_later() -> void:
	if not is_inside_tree():
		return
	if _save_timer == null:
		_save_timer = Timer.new()
		_save_timer.one_shot = true
		_save_timer.wait_time = SAVE_DELAY_S
		_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS
		_save_timer.timeout.connect(flush)
		add_child(_save_timer)
	_save_timer.start()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			flush()


## Rebuilds the input map from the default bindings and the saved overrides, and (P16) sets the
## prompt mode of the "Button prompts" setting.
func apply_bindings() -> void:
	InputBindings.apply(GameData.get_record("input.default"), values.get("bindings", {}))
	InputBindings.set_prompt_mode(str(get_value("prompt_device")))


## Replaces the keyboard/mouse half (pad=false) or the controller half (pad=true) of an
## action's bindings. An empty dict unbinds that half.
func set_action_binding(action_name: String, pad: bool, ev: Dictionary) -> void:
	var kept: Array = []
	for d: Dictionary in InputBindings.current_events(action_name):
		if InputBindings.is_pad_event(d) != pad:
			kept.append(d)
	if not ev.is_empty():
		kept.append(ev)
	var b: Dictionary = values.get("bindings", {})
	b[action_name] = kept
	values["bindings"] = b
	apply_bindings()
	changed.emit("bindings")
	save_settings()


func reset_bindings() -> void:
	values["bindings"] = {}
	apply_bindings()
	changed.emit("bindings")
	save_settings()


## Other actions already using exactly this event (shown as a warning when rebinding).
func find_conflicts(action_name: String, ev: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for other: String in InputBindings.ACTIONS:
		if other == action_name:
			continue
		for d: Dictionary in InputBindings.current_events(other):
			if d == ev:
				out.append(InputBindings.LABELS.get(other, other))
	return out


# --------------------------------------------------------------------------- graphics preset (P14)

## The preset in effect for a saved value, a --graphics override ("" = none) and the platform:
## the web build runs its own saved choice `web_saved` (Play 1), GRAPHICS_WEB until there is one; a valid
## override wins over the saved value; an unknown value falls back to GRAPHICS_DEFAULT.
static func resolve_graphics_quality(saved: String, override: String, web: bool, web_saved := "") -> String:
	if web:
		return web_saved if GRAPHICS_QUALITIES.has(web_saved) else GRAPHICS_WEB
	if GRAPHICS_QUALITIES.has(override):
		return override
	if GRAPHICS_QUALITIES.has(saved):
		return saved
	return GRAPHICS_DEFAULT


## The --graphics=low|medium option of the user args: {"value": "" | quality, "error": ""}. An
## unknown value is an error message (the caller warns) and no override.
static func parse_graphics_arg(args: PackedStringArray) -> Dictionary:
	var out := {"value": "", "error": ""}
	for arg in args:
		if not arg.begins_with(GRAPHICS_ARG):
			continue
		var v := arg.substr(GRAPHICS_ARG.length()).strip_edges().to_lower()
		if GRAPHICS_QUALITIES.has(v):
			out.value = v
			out.error = ""
		else:
			out.value = ""
			out.error = "unknown %s%s (allowed: %s); the saved preset is used" % [GRAPHICS_ARG, v,
				", ".join(PackedStringArray(GRAPHICS_QUALITIES))]
	return out


## The setting the graphics row changes on this platform (Play 1: the web build has its own).
static func graphics_setting_key() -> String:
	return GRAPHICS_WEB_KEY if OS.has_feature("web") else "graphics_quality"


## Why the saved graphics setting does not decide the preset now ("" when it does): a --graphics
## flag (Play 1: the web build no longer locks it). The settings page shows the row disabled with this text.
func graphics_lock_reason() -> String:
	if graphics_override != "" and not OS.has_feature("web"):
		return "Set to %s for this run by %s%s." % [graphics_override.capitalize(), GRAPHICS_ARG,
			graphics_override]
	return ""
