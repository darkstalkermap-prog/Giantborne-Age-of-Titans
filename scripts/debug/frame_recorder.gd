class_name FrameRecorder
extends Node
## REPORT1 (the owner: the Web build "runs choppily"; "a button or something where I can send a report and give you
## data"): always on, in every build, it keeps the last two minutes of frames for the pause menu's "Send a report"
## (docs/systems/REPORT1.md). Main makes one in every mode, beside the frame-rate readout (scripts/main.gd); it records
## whether "Show frame rate" is on or off.
##
## Each frame (_process: its real length, the clock between this frame and the one before - not Godot's delta, which
## is capped when frames are slow: at most max_physics_steps_per_frame physics ticks, 8 / 60 s = 133 ms here, so a
## 300 ms frame would read as 133 ms) adds one to a count, adds its length to a sum and keeps the larger of two
## numbers (add_frame); a frame over 33 ms also adds to the slow frames' count and sum,
## and one over 50 ms (a hitch) to the hitches' and is kept on its own with what was going on (context(): gathered only
## then, and at most once every CONTEXT_REUSE_S - hitches closer than that share it). Once the frames add up to a second
## the second is kept (FrameLog.add_second) with a few Performance monitors read once. Nothing else runs per frame.
##
## Events (FrameLog.add_event), all from signals and notifications, never polled: a level leaving and entered, a chunk of
## the streamed world loaded and unloaded, the region changed, a checkpoint saved, the camera switched, a setting
## changed, a screen opened and closed (ScreenStack calls note()), Main ready (every mode change reloads it), the window
## losing and regaining focus, and on the Web the tab hidden and shown again (a page listener). The frame that ends a
## hidden tab's pause (no frames are drawn while it is hidden) is not a hitch: it is kept as a "gap" event instead.
##
## The record (FrameLog) is `shared`: it outlives Main, which every mode change reloads, so the seconds before a level
## load are still there after it. One recorder feeds it at a time (the last one in the tree; tests make their own with
## a record of their own).

## A frame longer than this after the page was hidden ends the hidden time: a "gap" event, not a hitch.
const AWAY_GAP_S := 0.25
## Hitches closer together than this share one context (gathered once).
const CONTEXT_REUSE_S := 0.5
## A hitch's "loading" counts the loads of the last second.
const LOAD_WINDOW_S := 1.0
const LOAD_EVENTS := ["chunk_loaded", "chunk_unloaded", "level_leaving", "level_entered", "scene"]
## At most this many titans are named in a context.
const MAX_TITANS := 4
const SLOW_S := FrameLog.SLOW_S
const HITCH_S := FrameLog.HITCH_S

## The record the game's recorder fills, kept across Main's reloads (made by the first recorder).
static var shared: FrameLog = null
static var _feeder := 0

## The record this recorder fills (`shared` unless a test gives it one of its own before it enters the tree).
var record: FrameLog = null
## Tests: () -> Dictionary, the context of a hitch (default: context_of() the tree).
var context_source := Callable()

var _frames := 0
var _seconds := 0.0
var _slowest := 0.0
var _over_slow := 0
var _over_hitch := 0
var _slow_sum := 0.0
var _hitch_sum := 0.0
var _last_us := 0
## The page was hidden (no frames meanwhile): the next long frame is the gap. _hidden while it still is.
var _away := false
var _hidden := false
var _ctx: Dictionary = {}
var _ctx_at := -INF
var _js_visibility: Variant = null


func _init() -> void:
	name = "FrameRecorder"


func _enter_tree() -> void:
	if record == null:
		if shared == null:
			shared = FrameLog.new()
		record = shared
	if record == shared and _feeder != get_instance_id():
		# one feeder at a time: the one before (a Main still in the tree: tests) stops counting
		var before := instance_from_id(_feeder) as FrameRecorder if _feeder != 0 else null
		if before != null and is_instance_valid(before):
			before.flush()
			before.set_process(false)
		_feeder = get_instance_id()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # it counts while the game is paused too (the menus, the loading gate)
	Events.level_leaving.connect(_on_level_leaving)
	Events.level_entered.connect(_on_level_entered)
	Events.world_chunk_loaded.connect(_on_chunk.bind("chunk_loaded"))
	Events.world_chunk_unloaded.connect(_on_chunk.bind("chunk_unloaded"))
	Events.region_changed.connect(_on_region)
	Events.checkpoint_saved.connect(_on_saved)
	Events.camera_mode_changed.connect(_on_camera)
	Settings.changed.connect(_on_setting)
	record.add_event(now_s(), "scene", GameSession.mode_name())
	_listen_to_the_page()


func _exit_tree() -> void:
	flush()
	if _feeder == get_instance_id():
		_feeder = 0
	if _js_visibility != null:
		var document: Variant = JavaScriptBridge.get_interface("document")
		if document != null:
			document.removeEventListener("visibilitychange", _js_visibility)
		_js_visibility = null


## Each drawn frame: its length by the clock (the first one's: its delta).
func _process(delta: float) -> void:
	var now_us := Time.get_ticks_usec()
	var length := (now_us - _last_us) / 1000000.0 if _last_us > 0 else delta
	_last_us = now_us
	add_frame(length)


## A frame `length` seconds long: a count, a sum and a maximum (and, for a frame over 33 ms, a count and a sum more).
func add_frame(length: float) -> void:
	if _away:
		_away = _hidden
		if length > AWAY_GAP_S:
			record.add_event(now_s(), "gap", "%.1f s without frames: the page was hidden" % length)
			return
	_frames += 1
	_seconds += length
	if length > _slowest:
		_slowest = length
	if length > SLOW_S:
		_over_slow += 1
		_slow_sum += length
		if length > HITCH_S:
			_over_hitch += 1
			_hitch_sum += length
			_hitch(length)
	if _seconds >= 1.0:
		_close_second()


## Keeps the frames counted so far as a (short) second of their own (leaving the tree; the report: its last frames).
func flush() -> void:
	if _frames > 0:
		_close_second()


## The recorder feeding `shared` keeps its frames so far (ReportBuilder.make: the report's last second).
static func flush_feeder() -> void:
	var r := instance_from_id(_feeder) as FrameRecorder if _feeder != 0 else null
	if r != null and is_instance_valid(r):
		r.flush()


## Adds an event to the game's record, if there is one (ScreenStack: screens opened and closed).
static func note(what: String, detail := "") -> void:
	if shared != null:
		shared.add_event(now_s(), what, detail)


## The process's clock in seconds (every time in the record).
static func now_s() -> float:
	return Time.get_ticks_msec() / 1000.0


func _hitch(length: float) -> void:
	var now := now_s()
	if now - _ctx_at > CONTEXT_REUSE_S:
		_ctx = context()
		_ctx_at = now
	record.add_hitch(now, length, _ctx)


func _close_second() -> void:
	var monitors: Array = []
	for m: Array in FrameLog.MONITORS:
		monitors.append(Performance.get_monitor(int(m[1])))
	record.add_second(now_s(), _seconds, _frames, _slowest, _over_slow, _over_hitch, _slow_sum, _hitch_sum, monitors)
	_frames = 0
	_seconds = 0.0
	_slowest = 0.0
	_over_slow = 0
	_over_hitch = 0
	_slow_sum = 0.0
	_hitch_sum = 0.0


## What was going on (a hitch's context; the report's "now").
func context() -> Dictionary:
	if context_source.is_valid():
		return context_source.call()
	if not is_inside_tree():
		return {}
	return context_of(get_tree(), get_parent(), record, now_s())


## What is going on in `tree`, from what the game already keeps (nothing is searched but a few groups):
##   screen   the screen on top ("" when none; the player screen with its tab: "player:Map")
##   mode     GameSession's mode; level the level's id; region the streamed world's region (where there is one)
##   pos      the giant's position (m, 0.1); camera "third" or "first"
##   people   the people by how they are drawn (PersonRig: skinned near the giant and in view, crowd, far, ...)
##   creatures the brutes and wolves drawn skinned and waiting for a slot (CreatureSlots)
##   enemies  the enemies in the tree; titans the signature titans present (their ids); bosses the bosses present
##   loading  Main's loading gate on, the chunk the streamer is loading, the chunks queued, and the loads of the last
##            second (chunks loaded and unloaded, levels left and entered, Main ready)
##   paused   the game paused (a menu, the loading gate); focused the window has the focus
static func context_of(tree: SceneTree, main: Node, rec: FrameLog, now: float) -> Dictionary:
	var ctx := {"screen": top_screen(tree), "mode": GameSession.mode_name(), "level": ""}
	var lr := tree.get_first_node_in_group(LevelRoot.GROUP) as LevelRoot
	if lr != null:
		ctx["level"] = lr.level_id
		if lr is WorldRoot:
			ctx["region"] = (lr as WorldRoot).region_id
	var player := tree.get_first_node_in_group("player") as Node3D
	if player != null and player.is_inside_tree():
		var p := player.global_position
		ctx["pos"] = [snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)]
	ctx["camera"] = "first" if int(Settings.session.get("camera_mode", 0)) == 1 else "third"
	var people := {}
	for r: Node in tree.get_nodes_in_group(PersonRig.GROUP):
		var level: Variant = r.get("level")
		var key := str(PersonRig.Level.find_key(level)).to_lower() if level != null else "unknown"
		people[key] = int(people.get(key, 0)) + 1
	ctx["people"] = people
	var skinned := 0
	var waiting := 0
	for r: Variant in CreatureSlots.rigs():
		var o := r as Object
		if o != null and o.has_method("has_slot") and bool(o.call("has_slot")):
			skinned += 1
		else:
			waiting += 1
	ctx["creatures"] = {"skinned": skinned, "waiting": waiting}
	ctx["enemies"] = tree.get_nodes_in_group("enemies").size()
	var titans: Array = []
	var bosses := 0
	for b: Node in tree.get_nodes_in_group(OgreBoss.GROUP):
		bosses += 1
		if b is TitanEnemy and titans.size() < MAX_TITANS:
			titans.append(str((b as TitanEnemy).entity_id))
	ctx["titans"] = titans
	ctx["bosses"] = bosses
	var loading := {"gate": main != null and main.has_method("is_loading") and bool(main.call("is_loading"))}
	var streamer := tree.get_first_node_in_group(ChunkStreamer.GROUP) as ChunkStreamer
	if streamer != null:
		loading["chunk"] = streamer.loading_chunk()
		loading["queued"] = streamer.queued_chunks().size()
	loading["loads_last_s"] = rec.recent(now, LOAD_WINDOW_S, LOAD_EVENTS) if rec != null else 0
	ctx["loading"] = loading
	ctx["paused"] = tree.paused
	ctx["focused"] = DisplayServer.window_is_focused()
	return ctx


## The name of the screen on top of the stack that has one open ("" when none).
static func top_screen(tree: SceneTree) -> String:
	for node in tree.get_nodes_in_group(ScreenStack.GROUP):
		var s := node as ScreenStack
		if s == null or not s.any_open():
			continue
		var t := s.top()
		if t == null:
			continue
		if t.has_method("current_tab"):
			return "%s:%s" % [t.screen_name, t.call("current_tab")]
		return t.screen_name
	return ""


# --------------------------------------------------------------------------- events

func _on_level_leaving(_tick: int, from_level: String, to_level: String, reason: String) -> void:
	record.add_event(now_s(), "level_leaving", "%s > %s (%s)" % [from_level, to_level, reason])


func _on_level_entered(_tick: int, level_id: String, reason: String) -> void:
	record.add_event(now_s(), "level_entered", "%s (%s)" % [level_id, reason])


func _on_chunk(chunk_id: String, what: String) -> void:
	record.add_event(now_s(), what, chunk_id)


func _on_region(_tick: int, region_id: String, _previous: String) -> void:
	record.add_event(now_s(), "region", region_id)


func _on_saved(_tick: int, checkpoint_id: String, ok: bool, _message: String) -> void:
	record.add_event(now_s(), "save", "%s %s" % [checkpoint_id, "ok" if ok else "failed"])


func _on_camera(mode: int) -> void:
	record.add_event(now_s(), "camera", "first" if mode == 1 else "third")


## A setting changed: its key and (a plain value) its value; the bindings only by name.
func _on_setting(key: String) -> void:
	var v: Variant = Settings.get_value(key)
	var plain := typeof(v) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING]
	record.add_event(now_s(), "setting", ("%s=%s" % [key, v]) if plain else key)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_page_event("focus_out")
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_page_event("focus_in")
		NOTIFICATION_APPLICATION_PAUSED:
			_set_hidden(true, "app_paused")
		NOTIFICATION_APPLICATION_RESUMED:
			_set_hidden(false, "app_resumed")


func _page_event(what: String) -> void:
	if record != null:
		record.add_event(now_s(), what)


## Hidden: no frames are drawn until shown again; the long frame that follows is the gap (add_frame).
func _set_hidden(hidden: bool, what: String) -> void:
	_hidden = hidden
	if hidden:
		_away = true
	_page_event(what)


## On the Web: the tab hidden and shown again (the page's visibilitychange; as the audio's focus mute listens).
func _listen_to_the_page() -> void:
	if not OS.has_feature("web") or _js_visibility != null:
		return
	var document: Variant = JavaScriptBridge.get_interface("document")
	if document == null:
		return
	_js_visibility = JavaScriptBridge.create_callback(_on_page_visibility)
	document.addEventListener("visibilitychange", _js_visibility)


func _on_page_visibility(_args: Array) -> void:
	var document: Variant = JavaScriptBridge.get_interface("document")
	var hidden := document != null and bool(document.hidden)
	_set_hidden(hidden, "hidden" if hidden else "visible")
