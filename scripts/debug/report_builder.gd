class_name ReportBuilder
extends RefCounted
## REPORT1: the report "Send a report" sends (docs/systems/REPORT1.md). build() is pure - it arranges what gather()
## collected (or a test hands it) into one Dictionary that JSON can hold, at most MAX_BYTES as compact JSON:
##   report, game, version, build, time_utc (the date and time, UTC), session_s (seconds since the game started),
##   note (the player's words, at most NOTE_CHARS),
##   settings  the graphics preset in effect and what the level applied of it, the saved graphics settings, smooth
##             motion, show frame rate, the window's and the viewport's sizes, the content scale, the screen's scale,
##             v-sync and the frame cap,
##   device    the video adapter and its vendor and API (RenderingServer), the renderer and driver, the OS, the Godot
##             version, the Web, threads and debug flags and the processor count,
##   page      (the Web only, through JavaScriptBridge) the browser's userAgent, hardwareConcurrency, deviceMemory,
##             devicePixelRatio, the screen's and the page's sizes and WebGL's (unmasked) renderer and vendor,
##   now       what is going on as it is sent (FrameRecorder.context_of),
##   summary   the median and lowest frames per second, the frame times' p50 / p95 / p99 / max (ms), the frames over
##             33 and over 50 ms and the hitches (FrameLog.summary),
##   seconds   one row a second (FrameLog.seconds_table), hitches (each with its context), events (FrameLog).
## Times are rounded to 0.1 ms. Nothing else is in it: no names, nothing of the saved game.

## The report's own format (a reader branches on it).
const FORMAT := 1
const GAME := "Giantborn: Age of Titans"
const NOTE_CHARS := 500
## The report's largest size as compact JSON (the store takes 256 KiB; a full window is about half of this).
const MAX_BYTES := 65536
## A text value is cut to this many characters (a userAgent is about 150).
const TEXT_CHARS := 400
## An array keeps at most this many items, a nested value this many levels (plain()).
const LIST_ITEMS := 64
const DEPTH := 6
## The saved settings that belong to the picture: their keys contain one of these.
const GRAPHICS_KEYS := ["graphics", "render", "light", "shadow", "quality", "msaa", "fps", "vsync", "motion", "scale"]

## The page's side, read once as the report is made (the Web only): one JSON text.
const PAGE_JS := """(function () {
	var out = {};
	try {
		var nav = window.navigator || {};
		out.user_agent = String(nav.userAgent || '');
		out.hardware_concurrency = nav.hardwareConcurrency || 0;
		out.device_memory_gb = nav.deviceMemory || 0;
		out.device_pixel_ratio = window.devicePixelRatio || 1;
		var s = window.screen || {};
		out.screen = [s.width || 0, s.height || 0];
		out.page_size = [window.innerWidth || 0, window.innerHeight || 0];
	} catch (e) { out.error = String((e && e.message) || e); }
	try {
		var canvas = document.getElementById('game-canvas') || document.querySelector('canvas');
		var gl = canvas && (canvas.getContext('webgl2') || canvas.getContext('webgl'));
		var own = false;
		if (!gl) { gl = document.createElement('canvas').getContext('webgl'); own = !!gl; }
		if (gl) {
			var info = gl.getExtension('WEBGL_debug_renderer_info');
			out.webgl_renderer = String(gl.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : gl.RENDERER) || '');
			out.webgl_vendor = String(gl.getParameter(info ? info.UNMASKED_VENDOR_WEBGL : gl.VENDOR) || '');
			out.webgl_version = String(gl.getParameter(gl.VERSION) || '');
			if (own) { var lose = gl.getExtension('WEBGL_lose_context'); if (lose) lose.loseContext(); }
		}
	} catch (e) { out.webgl_error = String((e && e.message) || e); }
	return JSON.stringify(out);
})()"""


## The report from `inputs` (pure): {"record": FrameLog, "now_s", "version", "build", "time_utc", "note", "settings",
## "device", "page", "now_ctx"} - any may be missing.
static func build(inputs: Dictionary) -> Dictionary:
	var rec := inputs.get("record") as FrameLog
	var now := float(inputs.get("now_s", 0.0))
	var report := {
		"report": FORMAT,
		"game": GAME,
		"version": str(inputs.get("version", "")),
		"build": str(inputs.get("build", "")),
		"time_utc": str(inputs.get("time_utc", "")),
		"session_s": snappedf(now, 0.1),
		"note": cut_note(str(inputs.get("note", ""))),
		"settings": plain(inputs.get("settings", {})),
		"device": plain(inputs.get("device", {})),
	}
	var page: Variant = inputs.get("page", {})
	if page is Dictionary and not (page as Dictionary).is_empty():
		report["page"] = plain(page)
	report["now"] = plain(inputs.get("now_ctx", {}))
	if rec != null:
		report["summary"] = rec.summary(now)
		report["seconds"] = rec.seconds_table(now)
		report["hitches"] = plain(rec.window_hitches(now))
		report["events"] = rec.events_table(now)
	return fit(report)


## The note as sent: its spaces at both ends taken off, at most NOTE_CHARS characters.
static func cut_note(note: String) -> String:
	return note.strip_edges().left(NOTE_CHARS)


## The report as one line of JSON (what is sent, copied and saved).
static func json(report: Dictionary) -> String:
	return JSON.stringify(report, "", false)


## Keeps the report within `max_bytes` of JSON: the oldest events go first, then the oldest hitches, then the oldest
## seconds (a full window is well under it; this is a guard). "trimmed" says how many rows went.
static func fit(report: Dictionary, max_bytes := MAX_BYTES) -> Dictionary:
	var trimmed := 0
	while json(report).to_utf8_buffer().size() > max_bytes:
		var dropped := 0
		for key: String in ["events", "hitches", "seconds"]:
			var rows: Variant = report.get(key)
			if rows is Dictionary:
				rows = (rows as Dictionary).get("rows")
			if rows is Array and not (rows as Array).is_empty():
				var list := rows as Array
				dropped = mini(10, list.size())
				for i in dropped:
					list.remove_at(0)
				break
		if dropped == 0:
			report["note"] = ""
			break
		trimmed += dropped
	if trimmed > 0:
		report["trimmed"] = trimmed
	return report


## `v` as values JSON holds: numbers (floats to 0.01), texts (cut to TEXT_CHARS), true / false, lists and maps; a
## vector as a list, a colour as its HTML code; anything else as its text. Lists keep LIST_ITEMS items and nesting
## stops at DEPTH levels.
static func plain(v: Variant, depth := 0) -> Variant:
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT:
			return v
		TYPE_FLOAT:
			var f := float(v)
			return 0.0 if is_nan(f) or is_inf(f) else snappedf(f, 0.01)
		TYPE_STRING, TYPE_STRING_NAME, TYPE_NODE_PATH:
			return str(v).left(TEXT_CHARS)
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return [plain(v.x), plain(v.y)]
		TYPE_VECTOR3, TYPE_VECTOR3I:
			return [plain(v.x), plain(v.y), plain(v.z)]
		TYPE_COLOR:
			return (v as Color).to_html()
		TYPE_DICTIONARY:
			if depth >= DEPTH:
				return {}
			var out := {}
			for k: Variant in (v as Dictionary):
				out[str(k)] = plain((v as Dictionary)[k], depth + 1)
			return out
		TYPE_OBJECT:
			return null if v == null else str(v).left(TEXT_CHARS)
	if typeof(v) == TYPE_ARRAY or typeof(v) >= TYPE_PACKED_BYTE_ARRAY:
		if depth >= DEPTH:
			return []
		var list: Array = []
		for item: Variant in v:
			if list.size() >= LIST_ITEMS:
				break
			list.append(plain(item, depth + 1))
		return list
	return str(v).left(TEXT_CHARS)


# --------------------------------------------------------------------------- gathering (the engine and the page)

## The report as the game makes it now, with the player's `note`: the recorder's last frames are counted in first
## (no recorder yet: an empty record, so the report keeps its fields).
static func make(tree: SceneTree, note: String) -> Dictionary:
	FrameRecorder.flush_feeder()
	return build(gather(tree, FrameRecorder.shared if FrameRecorder.shared != null else FrameLog.new(), note))


## build()'s inputs, read from the engine (and on the Web from the page) now.
static func gather(tree: SceneTree, rec: FrameLog, note: String) -> Dictionary:
	var now := FrameRecorder.now_s()
	var main := tree.current_scene if tree != null else null
	return {
		"record": rec,
		"now_s": now,
		"version": str(ProjectSettings.get_setting("application/config/version", "")),
		"build": build_text(),
		"time_utc": Time.get_datetime_string_from_system(true) + "Z",
		"note": note,
		"settings": settings_info(tree),
		"device": device_info(),
		"page": page_info(),
		"now_ctx": FrameRecorder.context_of(tree, main, rec, now) if tree != null else {},
	}


## The pause menu's line (the game, its version and the engine's), the engine's commit, and the kind of build.
static func build_text() -> String:
	return "%s  -  %s  -  %s build%s" % [PauseMenu.build_line(), Engine.get_version_info().get("hash", "").left(9),
		"debug" if OS.is_debug_build() else "release", ", exported" if OS.has_feature("template") else ", from the project"]


static func settings_info(tree: SceneTree) -> Dictionary:
	var out := {
		"graphics_quality": Settings.get("graphics_quality"),
		"smooth_motion": Settings.get_value("smooth_motion"),
		"show_frame_rate": Settings.get_value("show_frame_rate"),
	}
	var saved := {}
	for key: String in Settings.values:
		for word: String in GRAPHICS_KEYS:
			if key.contains(word):
				saved[key] = Settings.values[key]
				break
	out["saved"] = saved
	var lr := tree.get_first_node_in_group(LevelRoot.GROUP) as LevelRoot if tree != null else null
	out["graphics_applied"] = lr.applied_graphics if lr != null else {}
	out["window_size"] = DisplayServer.window_get_size()
	out["fullscreen"] = DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN
	out["screen_scale"] = DisplayServer.screen_get_scale()
	out["vsync"] = ["disabled", "enabled", "adaptive", "mailbox"][clampi(DisplayServer.window_get_vsync_mode(), 0, 3)]
	out["max_fps"] = Engine.max_fps
	if tree != null and tree.root != null:
		var w := tree.root
		out["viewport_size"] = w.get_visible_rect().size
		out["content_scale_size"] = w.content_scale_size
		out["content_scale_factor"] = w.content_scale_factor
		out["content_scale_mode"] = ["disabled", "canvas_items", "viewport"][clampi(w.content_scale_mode, 0, 2)]
		out["content_scale_aspect"] = ["ignore", "keep", "keep_width", "keep_height", "expand"][
			clampi(w.content_scale_aspect, 0, 4)]
	return out


static func device_info() -> Dictionary:
	return {
		"adapter": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(),
		"api": RenderingServer.get_video_adapter_api_version(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"os": OS.get_name(),
		"godot": Engine.get_version_info().get("string", ""),
		"web": OS.has_feature("web"),
		"threads": OS.has_feature("threads"),
		"debug": OS.is_debug_build(),
		"processors": OS.get_processor_count(),
	}


## The page's side on the Web (PAGE_JS through JavaScriptBridge); {} elsewhere or when the page says nothing.
static func page_info() -> Dictionary:
	if not OS.has_feature("web"):
		return {}
	var text: Variant = JavaScriptBridge.eval(PAGE_JS, true)
	var parsed: Variant = JSON.parse_string(str(text)) if text is String else null
	return parsed if parsed is Dictionary else {}
