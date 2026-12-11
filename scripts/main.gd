extends Node
## Entry scene. Refuses to start on invalid data (shows every validation error); otherwise it
## builds what GameSession.mode asks for (plan §2.9, §3.6):
##   * title: the screen stack with the title screen only (no level, no HUD);
##   * sandbox and Valley: a "Loading..." label while the game is paused (no simulation tick
##     passes): one frame, then the level GameSession.level_scene_path() names, HitFeedback, the
##     HUD, the debug panel and the screen stack, then GameSession.on_level_ready(level, player)
##     (respawn point and character state), then the autopilot when one was asked for; then (P24a)
##     a streamed world's starting ring (hold_until_world_ready: ring slices with progress, at most
##     WORLD_LOAD_LIMIT_S); then the
##     loading gate (P19): the tree stays paused behind "Loading..." until Audio.is_ready() - every
##     SFX sample of the level registered - so no sound plays before its sample exists and the
##     first play() never registers (plan M6-M9 §2.5, decision 2); then (M6 gate) until the level's
##     navigation map has synced (hold_until_navigation_ready); then (M10 gate) with a display the
##     camera is put on the giant and the level drawn three times (hold_until_drawn: the warm-up of
##     the first frame of play), and (P49) when no title warmed the creator's preview in this process
##     - a command-line --continue - its shader variants are drawn too (warm_preview). Paused frames run no tick, and
##     the autopilot (and with it the Valley bot) does nothing while the gate holds (is_loading()),
##     so the seeded timeline is the same with audio on or off.
## FPS1: every mode (the title, a level, the data errors) also gets the frame-rate readout (FrameRateReadout, on its
## own canvas layer above every screen), shown while the setting "Show frame rate" is on. REPORT1: and the frame
## recorder (FrameRecorder, always on: the last two minutes the pause menu's "Send a report" sends).
## The ScreenStack (P03) handles pause / Esc itself (and every modal screen); focus loss and a
## lost pointer lock open the pause screen through it. main owns the global keys: controls
## overlay, debug panel, the debug reset (F5, sandbox only) and checkpoint reload (F9), and the
## death confirm (Enter / pad A): a sandbox restart, or "load last checkpoint" where
## checkpoints exist (GameSession.checkpoints_enabled()). Every restart, reset and mode change
## reloads this scene through GameSession; autoload state survives the reload.
##
## Command-line options (after "--"; GameSession.parse_args reads the session ones):
##   --mode=title|sandbox|valley  start screen (default title; without --mode, --autoplay,
##                        --scenario and --level boot the sandbox, so the M1 tools keep working)
##   --new-game / --continue      how --mode=valley starts
##   --level=res://...tscn        load this scene instead of the mode's level
##   --save-dir=user://...        folder of the save slot (keeps saving on with --no-user-settings)
##   --autoplay=SECONDS   drive the player with the seeded autopilot, then quit
##   --scenario=capture   scripted screenshot tour (needs a display; see tools/)
##   --capture-dir=PATH   where screenshots go
##   --no-user-settings   ignore user://settings.json and never write the save slot

## The M1 sandbox (GameSession.SANDBOX_SCENE is the one loaded).
const SANDBOX_SCENE := "res://scenes/world/sandbox_arena.tscn"
const LOADING_TEXT := "Loading..."
## The death screen ignores its confirm for this long after the death (handle_death_confirm).
const DEATH_CONFIRM_DELAY_S := 1.0
## P24a: the longest the world's starting ring may keep the loading screen up (then a warning, and on).
const WORLD_LOAD_LIMIT_S := 8.0
## M6 gate: the most frames the loading gate waits for the level's navigation map to sync (one
## physics step in deterministic runs, where maps sync synchronously: Sim.make_navigation_synchronous).
const NAVIGATION_WAIT_FRAMES := 120
## M10 gate (LD-2): the frames of the finished level drawn behind the loading screen before it lets go
## (hold_until_drawn), and the longest that may take (a slow renderer's frames: then on, as before).
const WARM_FRAMES := 3
const WARM_LIMIT_S := 6.0
## Tests run the warm-up's wait without a display. Reset it after use.
static var force_warm_up := false

var hud: Hud
var screen_stack: ScreenStack
var debug_panel: DebugPanel
## The loaded level (the sandbox arena, the Valley or a --level scene); its M1 name is kept.
var sandbox: Node3D
var level: Node
var autopilot: Autopilot
var _layer: CanvasLayer
var _in_level := false
var _was_captured := false
var _loading := false
## M10 gate (LD-2): the frames the last load drew behind the loading screen (0 headless).
var warm_frames_drawn := 0
## P49: the frames the last load's preview warm-up drew (0 when the title had warmed it, and headless).
var preview_frames_drawn := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	UiNav.ensure_pad_actions()   # P16: pad A / B accept and cancel in every menu
	_layer = CanvasLayer.new()
	_layer.layer = 10
	add_child(_layer)
	# FPS1: the "Show frame rate" readout, over every screen (hidden and idle while the setting is off)
	add_child(FrameRateReadout.new())
	add_child(FrameRecorder.new())   # REPORT1: the frames of the last two minutes, for "Send a report"
	# P45 (plan M10 §3.5): --ui-probe prints what the menus show and the frames around them for the web
	# checks and the native stall runs (UiProbe; nothing of it exists without the argument).
	var probe := UiProbe.from_args(OS.get_cmdline_user_args())
	if probe != null:
		add_child(probe)
	# P64 (plan M11 §3.17): --people-probe measures the people and the creatures in play (PeopleWebProbe)
	var people_probe := PeopleWebProbe.from_args(OS.get_cmdline_user_args())
	if people_probe != null:
		add_child(people_probe)
	if not GameData.is_valid():
		_show_data_errors(_layer)
		return
	Events.sandbox_reset_requested.connect(_on_reset_requested)
	if GameSession.mode == GameSession.Mode.TITLE:
		_build_title()
		return
	var loading := UiKit.label(LOADING_TEXT, 30)
	loading.process_mode = Node.PROCESS_MODE_ALWAYS
	loading.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	loading.grow_horizontal = Control.GROW_DIRECTION_BOTH
	loading.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(loading)
	# "Loading..." while the tree is paused, so the simulation does not run a tick without the level
	# (the seeded soak keeps its exact timeline): one frame, the level built behind it, then (P24a)
	# a streamed world's starting ring, then the audio loading gate.
	_loading = true
	get_tree().paused = true
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_build_level()
	# OPEN1: a New Game's opening (GameSession.descent_due) - black from here until its cutscene opens, so the first
	# picture is the sky over the Hollow, not a glimpse of the game under it
	var cover := _opening_cover(loading)
	var nav_built := navigation_iteration()
	var d3 := hide_3d_while_loading()   # PERF3
	await hold_until_world_ready(loading)
	if not is_inside_tree():
		return
	await hold_until_audio_ready(loading)
	if not is_inside_tree():
		return
	await hold_until_navigation_ready(nav_built)
	if not is_inside_tree():
		return
	get_viewport().disable_3d = not d3
	await hold_until_drawn(loading)
	if not is_inside_tree():
		return
	loading.queue_free()
	_loading = false
	if not _pausing_screen_open():
		get_tree().paused = false
	if cover != null:
		await _lift_cover(cover)


## PERF3: the 3D view is not drawn while the starting ring streams in and the audio and the navigation get ready
## (the loading label over the clear colour): each of those frames drew the half-loaded world behind "Loading...",
## making its shaders' programs as each piece came in - with software GL a frame took up to 21 s, so the world's ring
## got 8 frames of its slices in 35 s and was not ready after WORLD_LOAD_LIMIT_S. The warm-up's frames
## (hold_until_drawn) draw the finished level as before. Returns whether the 3D view was drawn before (restored then).
func hide_3d_while_loading() -> bool:
	var vp := get_viewport()
	if vp == null:
		return true
	var drew := not vp.disable_3d
	vp.disable_3d = true
	if drew:
		# (a load left early - back to the title - draws the 3D view again)
		tree_exiting.connect(func() -> void: vp.disable_3d = false, CONNECT_ONE_SHOT)
	return drew


## OPEN1: the black cover of a New Game's opening (null when no opening is due): over the level and the HUD, under the
## screens and the loading label.
const COVER_WAIT_FRAMES := 240
var opening_cover: ColorRect = null


func _opening_cover(loading: Label) -> ColorRect:
	if not GameSession.descent_due or screen_stack == null:
		return null
	var cover := ColorRect.new()
	cover.name = "OpeningCover"
	cover.color = Color.BLACK
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(cover)
	_layer.move_child(cover, screen_stack.get_index())
	if is_instance_valid(loading):
		_layer.move_child(loading, -1)
	opening_cover = cover
	return cover


## Frees the cover once a screen (the opening) is open, or after COVER_WAIT_FRAMES frames at most.
func _lift_cover(cover: ColorRect) -> void:
	var frames := 0
	while is_inside_tree() and frames < COVER_WAIT_FRAMES and not (screen_stack != null and screen_stack.any_open()):
		frames += 1
		await get_tree().process_frame
	if is_instance_valid(cover):
		cover.queue_free()
	opening_cover = null


## True from the start of a level load until its loading gate lets the simulation run: the tree is
## paused behind "Loading..." meanwhile, for one frame without audio and for as many frames as the
## samples (and a world's starting ring) take with it. The autopilot does nothing while it is true
## (M6 gate): a Valley bot that bound and planned during the gate's extra frames acted one tick
## earlier with audio than without, and every seeded Valley run diverged (decision 1).
func is_loading() -> bool:
	return _loading


## The loading gate (P19, plan M6-M9 §2.5): waits, frame by frame with the tree paused, until the
## Audio autoload has registered every sample of the level (Audio.is_ready(); true at once without
## audio), showing the registration progress on the loading label.
func hold_until_audio_ready(loading: Label) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio == null or not audio.has_method("is_ready"):
		return
	while is_inside_tree() and not bool(audio.call("is_ready")):
		if is_instance_valid(loading):
			loading.text = "%s %d%%" % [LOADING_TEXT, int(float(audio.call("registration_progress")) * 100.0)]
		await get_tree().process_frame


## The iteration id of the navigation map the level uses (the root viewport's world; 0 before its
## first sync).
func navigation_iteration() -> int:
	var world := get_viewport().world_3d if get_viewport() != null else null
	return NavigationServer3D.map_get_iteration_id(world.navigation_map) if world != null else 0


## The navigation part of the loading gate (M6 gate): when the level has navigation regions, waits with
## the tree paused until the map has synced at least once after the level was built (its iteration id
## past `built_iteration`), for at most NAVIGATION_WAIT_FRAMES. The first tick then always finds the
## level's navigation ready: before, it was ready at the first tick only when the audio gate had held
## long enough for the map to sync (with audio on), while a silent run's first ticks steered without
## it - and a seeded run's paths, and the whole run, diverged.
func hold_until_navigation_ready(built_iteration: int) -> void:
	var world := get_viewport().world_3d if get_viewport() != null else null
	# The level's own regions (the map lists a region only after the sync that adds it).
	if world == null or level == null or not is_instance_valid(level) \
			or level.find_children("*", "NavigationRegion3D", true, false).is_empty():
		return
	var frames := 0
	while is_inside_tree() and frames < NAVIGATION_WAIT_FRAMES \
			and NavigationServer3D.map_get_iteration_id(world.navigation_map) <= built_iteration:
		frames += 1
		await get_tree().process_frame


## The warm-up part of the loading gate (M10 gate, LD-2; plan M10 §3.5 item 5, M8's F26 pattern): with a
## display, the finished level is drawn WARM_FRAMES times behind "Loading..." from where the player's camera
## will stand (frame_camera_on_player) before the screen lets go - the giant in his saved look and at his
## saved size under the level's own lights, the chunks and props around him, the HUD - so the shaders and
## buffers the first frame of play needs are made while the player still reads "Loading...". Before, the
## camera stood at the level's own start through the whole load, and after a Continue the first frame of
## play drew the giant and his surroundings for the first time: on the Web it took 3 to 4.6 median frames.
## The tree stays paused (no tick passes: a seeded run's timeline is the same) and nothing waits without a
## display (headless runs and the test suites draw nothing). At most WARM_LIMIT_S. Returns the frames held
## (`warm_frames_drawn`: each process frame of a paused tree with a window is followed by its draw).
func hold_until_drawn(loading: Label) -> int:
	warm_frames_drawn = 0
	if not warm_up_wanted():
		return 0
	if is_instance_valid(loading):
		loading.text = LOADING_TEXT
	frame_camera_on_player()
	# P64: the people's and the creatures' shader variants too, the first time (PeopleWarmUp)
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	var people := PeopleWarmUp.place(cam, level)
	# and the titans' programs: those near the giant now (TitanWarmUp; in the world it stays to warm the others in play)
	var titans := TitanWarmUp.place(cam, level)
	# GEAR1: and the giant's gear's (a worn part of two sides, of one side, a forged plate), the first time
	var gear := GearWarmUp.place(cam, level)
	# WORLD1: and the nature look's (trees, grass, stone, rock, the textured ground), the first time
	var nature := NatureWarmUp.place(cam, level)
	var lamp := LightWarmUp.place(level)   # PERF3: and a lamp's light's, round the giant
	var t0 := Time.get_ticks_msec()
	while is_inside_tree() and warm_frames_drawn < WARM_FRAMES \
			and Time.get_ticks_msec() - t0 < int(WARM_LIMIT_S * 1000.0):
		await get_tree().process_frame
		warm_frames_drawn += 1
	PeopleWarmUp.remove(people)
	TitanWarmUp.loaded(titans)
	GearWarmUp.remove(gear)
	NatureWarmUp.remove(nature)
	LightWarmUp.remove(lamp)
	await warm_preview()
	return warm_frames_drawn


## P49 (plan M11 §3.2 item 8; the M10 gate's row "a start with --continue skips the title's warm-up"):
## the title compiles the giant's and the creator's preview's shader variants in a hidden viewport
## before it enables New Game and Continue (GiantPreview.WarmUp), so the first "Change your look..." at
## a shrine draws nothing for the first time. A start that passes no title - --continue on the command
## line, a desktop shortcut - had no such frame: natively with an empty shader cache that first creator
## took 12 median frames. So when no warm-up has finished in this process (TitleScreen.preview_warmed)
## the loading screen runs the same one behind "Loading...", the tree still paused, for at most
## WARM_LIMIT_S; with a display only (as hold_until_drawn). Returns the frames it drew.
func warm_preview() -> int:
	preview_frames_drawn = 0
	if TitleScreen.preview_warmed or not warm_up_wanted():
		return 0
	var warm := GiantPreview.WarmUp.new()
	add_child(warm)
	var t0 := Time.get_ticks_msec()
	while is_inside_tree() and not warm.done and Time.get_ticks_msec() - t0 < int(WARM_LIMIT_S * 1000.0):
		await get_tree().process_frame
	preview_frames_drawn = warm.frames
	TitleScreen.preview_warmed = warm.done
	warm.queue_free()
	return preview_frames_drawn


## Puts the player's camera where its first frame of play will have it (true when it did). The rig follows
## the giant in _process, which a paused tree does not run: after a Continue it still stood at the level's
## own start, where the giant was before the save moved him to his shrine and grew him, so every frame behind
## the loading screen looked at another part of the world and the first frame of play drew the giant and his
## surroundings for the first time.
func frame_camera_on_player() -> bool:
	var player := get_tree().get_first_node_in_group("player") as GiantPlayer
	if player == null or player.camera_rig == null or not player.camera_rig.has_method("_update_transform"):
		return false
	player.camera_rig.call("_update_transform", 0.0)   # delta 0: placed, no time passes
	return true


## True when the loading screen draws its warm-up frames: a level is loaded and there is a display to draw on
## (force_warm_up lets a headless test run the wait; the frames are then the server's empty ones).
func warm_up_wanted() -> bool:
	return level != null and is_instance_valid(level) and (force_warm_up or DisplayServer.get_name() != "headless")


## The world's loading screen (P24a, plan M6-M9 §2.8): a streamed level (one that answers
## is_ready() and loading_progress(): WorldRoot) loads its starting ring behind "Loading..." while
## the tree stays paused - one ring slice a frame (its streamer runs PROCESS_MODE_ALWAYS), the
## percentage counting the ring and the sample registration together - for at most
## WORLD_LOAD_LIMIT_S of wall time, then a warning and on (the chunk under the giant loads first).
func hold_until_world_ready(loading: Label) -> void:
	if level == null or not is_instance_valid(level) or not level.has_method("is_ready") \
			or not level.has_method("loading_progress"):
		return
	var t0 := Time.get_ticks_msec()
	while is_inside_tree() and is_instance_valid(level) and not bool(level.call("is_ready")):
		var ring := float(level.call("loading_progress"))
		if is_instance_valid(loading):
			loading.text = "%s %d%%" % [LOADING_TEXT, int(world_loading_progress(ring) * 100.0)]
		if Time.get_ticks_msec() - t0 > int(WORLD_LOAD_LIMIT_S * 1000.0):
			push_warning("Giantborn: the world's starting ring was not ready after %.0f s; continuing" % WORLD_LOAD_LIMIT_S)
			return
		await get_tree().process_frame


## The loading screen's progress while a world loads: its ring and the samples (Audio's
## registration_progress, when the autoload has one) weigh the same.
func world_loading_progress(ring: float) -> float:
	var audio := get_node_or_null("/root/Audio")
	if audio == null or not audio.has_method("registration_progress"):
		return clampf(ring, 0.0, 1.0)
	return clampf((ring + float(audio.call("registration_progress"))) * 0.5, 0.0, 1.0)


## True while a screen that pauses the game is open (the gate then leaves the pause to it).
func _pausing_screen_open() -> bool:
	if screen_stack == null:
		return false
	for child in screen_stack.get_children():
		var s := child as UiScreen
		if s != null and screen_stack.has_screen(s) and s.pauses_game():
			return true
	return false


func _show_data_errors(layer: CanvasLayer) -> void:
	var panel := UiKit.panel(Color(0.12, 0.02, 0.02, 0.95))
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(panel)
	var scroll := ScrollContainer.new()
	panel.add_child(scroll)
	var text := "DATA VALIDATION FAILED - the sandbox will not start.\nFix these files under res://data and restart:\n\n"
	text += "\n".join(GameData.errors)
	var l := UiKit.label(text, 15, UiKit.BAD)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(1200, 0)
	scroll.add_child(l)
	push_error("Giantborn: %d data validation errors; sandbox not started." % GameData.errors.size())


## Title mode: the screen stack and the title screen, nothing else.
func _build_title() -> void:
	# OPEN1: the giant in golden light behind the menu (with a display)
	if TitleBackdrop.wanted():
		add_child(TitleBackdrop.new())
	screen_stack = ScreenStack.new()
	screen_stack.name = "ScreenStack"
	_layer.add_child(screen_stack)
	screen_stack.open("title")
	_start_autopilot_if_requested()   # --mode=title --autoplay=S: idles, then reports and quits


func _build_level() -> void:
	var path := GameSession.level_scene_path()
	var packed: PackedScene = load(path) as PackedScene if path != "" and ResourceLoader.exists(path) else null
	if packed == null:
		push_warning("Giantborn: no level to load for mode %s (%s); back to the title" % [
			GameSession.mode_name(), path if path != "" else GameSession.VALLEY_MISSING])
		GameSession.go_to_title()
		return
	level = packed.instantiate()
	sandbox = level as Node3D
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(level)
	var feedback := HitFeedback.new()
	feedback.name = "HitFeedback"
	feedback.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(feedback)
	add_child(TelegraphVisuals.new())   # P09: telegraph decals, aim lines (threat arrows: a HUD widget)
	hud = Hud.new()
	hud.name = "Hud"
	hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	_layer.add_child(hud)
	hud.death_choice_made.connect(_on_death_choice_clicked)   # GUIDE1: the death screen's buttons
	debug_panel = DebugPanel.new()
	debug_panel.name = "DebugPanel"
	_layer.add_child(debug_panel)
	screen_stack = ScreenStack.new()
	screen_stack.name = "ScreenStack"
	_layer.add_child(screen_stack)
	ScreenStack.warm_scripts()   # PERF4: the shrine's, the level-up card's and the player screen's scripts
	var grow_overlay := GrowOverlay.new()   # GROW1: the gods' gift, level-up banner and cards, growing at shrines
	grow_overlay.name = "GrowOverlay"
	grow_overlay.active = GrowOverlay.should_be_active(_autopilot_requested())
	_layer.add_child(grow_overlay)
	_layer.move_child(grow_overlay, screen_stack.get_index())
	_in_level = true
	GameSession.on_level_ready(level, get_tree().get_first_node_in_group("player") as GiantPlayer)
	_c3b_sandbox_stage.call_deferred()
	_start_autopilot_if_requested()
	# Browsers only grant pointer lock from a click, so on the web wait for the first click.
	if autopilot == null and not OS.has_feature("web"):
		_capture_mouse()


## C3b: "--sandbox-stage=N" (debug: the Web sound check at a stage) readies the sandbox's giant at stage N (1-8) as the
## titan duels do (TitanDuel.prepare: the growth, the level, the weapon) once he stands on the floor; prints
## SANDBOX_STAGE N.
const SANDBOX_STAGE_ARG := "--sandbox-stage="


func _c3b_sandbox_stage() -> void:
	var stage := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(SANDBOX_STAGE_ARG):
			stage = clampi(int(arg.substr(SANDBOX_STAGE_ARG.length())), 1, 8)
	if stage <= 1 or GameSession.mode_name() != "sandbox":
		return
	var p := get_tree().get_first_node_in_group("player") as GiantPlayer
	for i in 300:
		if p == null or not is_instance_valid(p) or p.is_on_floor():
			break
		await get_tree().physics_frame
	if p == null or not is_instance_valid(p):
		return
	TitanDuel.prepare(p, stage)
	print("SANDBOX_STAGE %d" % p.growth_stage)


## GROW1: whether the command line asks for the autopilot (--autoplay / --scenario).
func _autopilot_requested() -> bool:
	for arg in OS.get_cmdline_user_args():
		if (arg.begins_with("--autoplay=") and float(arg.substr(11)) > 0.0) or arg.begins_with("--scenario="):
			return true
	return false


func _start_autopilot_if_requested() -> void:
	var seconds := 0.0
	var scenario := ""
	var capture_dir := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--autoplay="):
			seconds = float(arg.substr(11))
		elif arg.begins_with("--scenario="):
			scenario = arg.substr(11)
		elif arg.begins_with("--capture-dir="):
			capture_dir = arg.substr(14)
	if seconds <= 0.0 and scenario == "":
		return
	autopilot = Autopilot.new()
	autopilot.name = "Autopilot"
	autopilot.configure(seconds, scenario, capture_dir)
	add_child(autopilot)


func _capture_mouse() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _player_dead() -> bool:
	var p := get_tree().get_first_node_in_group("player") as GiantPlayer
	return p != null and p.controller != null and p.controller.state == CombatController.State.DEAD


## True while a modal screen (pause, and later shrine, dialogue, ...) is open.
func _screen_open() -> bool:
	return screen_stack != null and screen_stack.any_open()


## Pause and Esc normally never reach this: the ScreenStack (a child) handles them first and
## stays in charge while a screen is open; a pause event that still arrives here is routed
## through it. The other global keys work only in a level while no screen is open.
func _unhandled_input(event: InputEvent) -> void:
	if screen_stack == null or not _in_level:
		return
	if event.is_action_pressed("pause"):
		screen_stack.handle_pause()   # only if the stack did not see it first
		get_viewport().set_input_as_handled()
		return
	if _screen_open():
		return
	if event.is_action_pressed("help"):
		hud.toggle_help()
	elif event.is_action_pressed("debug_panel"):
		debug_panel.toggle()
	elif event.is_action_pressed("debug_reset") and OS.is_debug_build():
		if GameSession.is_valley():
			Events.hud_message.emit("F5 resets the sandbox only (F9 reloads the last checkpoint)", "info")
		else:
			Events.sandbox_reset_requested.emit("debug_reset")
	elif event.is_action_pressed("debug_checkpoint") and OS.is_debug_build():
		if GameSession.checkpoints_enabled():
			Events.reload_checkpoint_requested.emit("debug")
		else:
			Events.hud_message.emit("No checkpoints in the sandbox", "info")


## The death confirm runs here, before the input router turns pad A into a (dead) jump. A click
## on the game view while the mouse is free takes the mouse back and does nothing else (no
## swing, no block); this runs in _input because the input router consumes mouse buttons as
## attacks in _unhandled_input, so a handler there never saw the click. Browsers grant pointer
## lock only inside a click, so in the web build this click is how the player starts
## controlling the camera. Every event first tells InputBindings which device the player is using
## (P16: the prompts and menus show that device's buttons), in every mode, the title included.
func _input(event: InputEvent) -> void:
	InputBindings.note_device(event)
	if screen_stack == null or not _in_level:
		return
	var p := get_tree().get_first_node_in_group("player") as GiantPlayer
	if handle_death_confirm(event, p, _screen_open()):
		get_viewport().set_input_as_handled()
		return
	# GUIDE1: on the death screen the arrows / D-pad choose its button, and a click goes to the button (the mouse is
	# free there: _process), never to taking the mouse back.
	if is_dead(p) and not _screen_open():
		var step := death_nav_step(event)
		if step != 0 and hud != null:
			hud.death_move(step)
			get_viewport().set_input_as_handled()
		return
	if autopilot != null or DisplayServer.get_name() == "headless":
		return
	if is_capture_click(event, Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, _screen_open()) \
			and not HudQuickToggles.claims(event, get_tree()):   # BUG2: a click on a quick toggle is the toggle's
		_capture_mouse()
		get_viewport().set_input_as_handled()


## True for a button press that should only take the mouse back: the mouse is free and no menu is
## open. Wheel steps do not count; browsers grant pointer lock only to real clicks.
static func is_capture_click(event: InputEvent, mouse_captured: bool, menu_open: bool) -> bool:
	var button := event as InputEventMouseButton
	return button != null and button.pressed and not mouse_captured and not menu_open \
			and button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]


## True for the death screen's confirm: Enter / keypad Enter, or pad A (the HUD shows
## "Enter / A").
static func is_death_confirm(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key != null:
		return key.pressed and not key.echo and key.keycode in [KEY_ENTER, KEY_KP_ENTER]
	var pad := event as InputEventJoypadButton
	return pad != null and pad.pressed and pad.button_index == JOY_BUTTON_A


## The death screen's confirm (Enter / pad A) while `player` is dead and no screen is open: once
## the death screen has shown for DEATH_CONFIRM_DELAY_S it loads the last checkpoint (or restarts
## the sandbox); before that the press is swallowed and does nothing (P17a, M4 review: a player
## mashing pad A - jump - or LT+A - Heavy Footfall - at the moment of death skipped the death
## screen). True when the event was such a confirm (used or ignored), so _input consumes it.
func handle_death_confirm(event: InputEvent, player: GiantPlayer, screen_open: bool) -> bool:
	if screen_open or not is_death_confirm(event) or not is_dead(player):
		return false
	if death_confirm_ready(player, Sim.tick):
		apply_death_choice(hud.death_choice() if hud != null and is_instance_valid(hud) else "again")
		_confirm_death()
	return true


## GUIDE1: the arrows or the D-pad on the death screen: -1 (left / up), 1 (right / down), 0 for anything else.
static func death_nav_step(event: InputEvent) -> int:
	if not event.is_pressed() or event.is_echo():
		return 0
	var key := event as InputEventKey
	if key != null:
		return {KEY_LEFT: -1, KEY_UP: -1, KEY_RIGHT: 1, KEY_DOWN: 1, KEY_TAB: 1}.get(key.keycode, 0)
	var pad := event as InputEventJoypadButton
	if pad != null:
		return {JOY_BUTTON_DPAD_LEFT: -1, JOY_BUTTON_DPAD_UP: -1, JOY_BUTTON_DPAD_RIGHT: 1,
			JOY_BUTTON_DPAD_DOWN: 1}.get(pad.button_index, 0)
	return 0


## GUIDE1: what the death screen's choice changes before the giant tries again: "easier_fight" makes this fight
## Story (Difficulty.make_fight_easier), "easier_always" sets the Story difficulty; "again" changes nothing.
static func apply_death_choice(choice: String) -> void:
	match choice:
		"easier_fight":
			Difficulty.make_fight_easier()
		"easier_always":
			Settings.set_value(Difficulty.SETTING, Difficulty.STORY)


## GUIDE1: a death screen button clicked: as Enter on it (swallowed for the first DEATH_CONFIRM_DELAY_S).
func _on_death_choice_clicked(choice: String) -> void:
	var p := get_tree().get_first_node_in_group("player") as GiantPlayer
	if _screen_open() or not death_confirm_ready(p, Sim.tick):
		return
	apply_death_choice(choice)
	_confirm_death()


static func is_dead(player: GiantPlayer) -> bool:
	return player != null and is_instance_valid(player) and player.controller != null \
		and player.controller.state == CombatController.State.DEAD


## True when the death screen of a dead `player` accepts its confirm at `now_tick`: at least
## DEATH_CONFIRM_DELAY_S (in simulation ticks) after the death (CombatEntity.died_tick; a death
## without a recorded tick is ready at once, so the screen can never lock).
static func death_confirm_ready(player: GiantPlayer, now_tick: int) -> bool:
	if not is_dead(player):
		return false
	var died := player.entity.died_tick if player.entity != null else -1
	return died < 0 or now_tick - died >= ActionDef.seconds_to_ticks(DEATH_CONFIRM_DELAY_S)


## Death confirm: load the last checkpoint where checkpoints exist, else restart the sandbox.
func _confirm_death() -> void:
	if GameSession.checkpoints_enabled():
		Events.reload_checkpoint_requested.emit("death")
	else:
		Events.sandbox_reset_requested.emit("restart_after_death")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and screen_stack != null and _in_level \
			and autopilot == null and not _screen_open() and DisplayServer.get_name() != "headless":
		screen_stack.open("pause")


## In a browser the first Esc press releases pointer lock without reaching the game. Treat that
## release like Esc on desktop and open the pause menu, so the game never keeps running with a
## free cursor and no camera control. (Only in a level: the title screen has no pause menu.)
func _process(_delta: float) -> void:
	if screen_stack == null or autopilot != null or not _in_level:
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if OS.has_feature("web") and _was_captured and not captured and not _screen_open() \
			and not _player_dead():
		screen_stack.open("pause")
	# GUIDE1: the death screen's buttons are clicked: the mouse is free while the giant lies dead
	if captured and _player_dead() and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		captured = false
	_was_captured = captured


## Events.sandbox_reset_requested (death restart, F5, the pause menu, the autopilot). Where
## checkpoints exist a death restart reloads the last checkpoint instead, and the Valley ignores
## the other resets; elsewhere every world change is forgotten and the level reloads.
func _on_reset_requested(reason: String) -> void:
	if GameSession.checkpoints_enabled() and reason.ends_with("after_death"):
		Events.reload_checkpoint_requested.emit("death")
		return
	if GameSession.is_valley():
		print("[session] ignored a sandbox reset (%s) in the Valley at tick %d" % [reason, Sim.tick])
		return
	print("[sandbox] reset (%s) at tick %d" % [reason, Sim.tick])
	if screen_stack != null:
		screen_stack.close_all()
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	get_tree().paused = false
	GameSession.restart_sandbox(reason)
