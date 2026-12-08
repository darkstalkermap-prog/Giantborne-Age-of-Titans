class_name FrameLog
extends RefCounted
## REPORT1: what the pause menu's "Send a report" sends about the last two minutes of frames (docs/systems/REPORT1.md).
## FrameRecorder fills it; ReportBuilder reads it. Pure data and arithmetic: nothing here asks the engine, so the unit
## tests feed it by hand.
##
## - seconds: one row per second of frames (FrameRecorder closes a second once its frames add up to 1 s), the last
##   MAX_SECONDS: when it ended, how long it lasted, its frames, its slowest frame, its frames over SLOW_S and over
##   HITCH_S and the time those took, and the Performance monitors read once at its end.
## - hitches: the longest MAX_HITCHES single frames over HITCH_S of the window, each with what was going on
##   (FrameRecorder.context()); a steady low frame rate makes every frame a hitch, and the worst stalls stay.
## - events: the last MAX_EVENTS things that happened (loads, saves, menus, focus, settings), at most WINDOW_S old.
##
## Times are seconds of the process's clock (Time.get_ticks_msec() / 1000), as the recorder gives them.

## The report's window: the last two minutes.
const WINDOW_S := 120.0
const MAX_SECONDS := 120
const MAX_HITCHES := 40
const MAX_EVENTS := 150
## A slow frame: over 33 ms (a missed frame at 60 Hz). A hitch: a single frame over 50 ms.
const SLOW_S := 0.033
const HITCH_S := 0.05
## An event's detail is cut to this many characters.
const DETAIL_CHARS := 64
## The same setting changed again within this many seconds replaces its last event (a slider dragged).
const SETTING_MERGE_S := 2.0
## The Performance monitors a second keeps: [report column, Performance monitor id, scale, digits].
## scale turns the monitor's unit into the column's (seconds to ms, bytes to MB); digits 0 keeps a whole number.
const MONITORS := [
	["process_ms", Performance.TIME_PROCESS, 1000.0, 1],
	["physics_ms", Performance.TIME_PHYSICS_PROCESS, 1000.0, 1],
	["draw_calls", Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME, 1.0, 0],
	["objects", Performance.RENDER_TOTAL_OBJECTS_IN_FRAME, 1.0, 0],
	["nodes", Performance.OBJECT_NODE_COUNT, 1.0, 0],
	["static_mb", Performance.MEMORY_STATIC, 1.0 / 1048576.0, 1],
	["video_mb", Performance.RENDER_VIDEO_MEM_USED, 1.0 / 1048576.0, 1],
]
## A second's row in the report (seconds_table): its end, its frames, their average and slowest (ms), the frames over
## 33 and over 50 ms, then MONITORS' columns.
const SECOND_COLUMNS := ["t", "frames", "avg_ms", "slowest_ms", "over_33ms", "over_50ms", "process_ms",
	"physics_ms", "draw_calls", "objects", "nodes", "static_mb", "video_mb"]
const EVENT_COLUMNS := ["t", "what", "detail"]

## [end_s, seconds, frames, slowest_s, over_slow, over_hitch, slow_sum_s, hitch_sum_s, monitors (Array, MONITORS'
## order, their raw values)], oldest first.
var seconds: Array = []
## {"t": end of the frame (s), "ms": its length, "ctx": Dictionary}, oldest first.
var hitches: Array = []
## [t, what, detail], oldest first.
var events: Array = []


## Keeps one second of frames (FrameRecorder, once its frames add up to a second; a shorter one when it stops).
func add_second(end_s: float, length_s: float, frames: int, slowest_s: float, over_slow: int, over_hitch: int,
		slow_sum_s: float, hitch_sum_s: float, monitors: Array = []) -> void:
	if frames <= 0:
		return
	seconds.append([end_s, length_s, frames, slowest_s, over_slow, over_hitch, slow_sum_s, hitch_sum_s, monitors])
	if seconds.size() > MAX_SECONDS:
		seconds.remove_at(0)


## Keeps a single frame over HITCH_S that ended at `t` and lasted `length_s`, with what was going on. Hitches older
## than the window go; past MAX_HITCHES the shortest goes (of equal ones the oldest).
func add_hitch(t: float, length_s: float, ctx: Dictionary) -> void:
	while not hitches.is_empty() and t - float(hitches[0].t) > WINDOW_S:
		hitches.remove_at(0)
	hitches.append({"t": t, "ms": length_s * 1000.0, "ctx": ctx})
	if hitches.size() > MAX_HITCHES:
		var shortest := 0
		for i in range(1, hitches.size()):
			if float(hitches[i].ms) < float(hitches[shortest].ms):
				shortest = i
		hitches.remove_at(shortest)


## Keeps an event. A setting changed again within SETTING_MERGE_S of its last event replaces that event.
func add_event(t: float, what: String, detail := "") -> void:
	detail = detail.left(DETAIL_CHARS)
	if what == "setting" and not events.is_empty():
		var last: Array = events.back()
		if str(last[1]) == "setting" and t - float(last[0]) < SETTING_MERGE_S \
				and str(last[2]).get_slice("=", 0) == detail.get_slice("=", 0):
			events[events.size() - 1] = [t, what, detail]
			return
	events.append([t, what, detail])
	while events.size() > MAX_EVENTS or (not events.is_empty() and t - float(events[0][0]) > WINDOW_S):
		events.remove_at(0)


## How many events of the kinds `whats` happened in the `within_s` seconds before `now` (the hitches' "loading").
func recent(now: float, within_s: float, whats: Array) -> int:
	var n := 0
	for i in range(events.size() - 1, -1, -1):
		var e: Array = events[i]
		if now - float(e[0]) > within_s:
			break
		if whats.has(e[1]):
			n += 1
	return n


## The seconds inside the window that ends at `now`, oldest first.
func window_seconds(now: float) -> Array:
	return seconds.filter(func(s: Array) -> bool: return now - float(s[0]) <= WINDOW_S)


## The summary of the window that ends at `now`: its seconds and frames, the median and lowest frames per second,
## the frame times' p50 / p95 / p99 (estimated: frame_bands()) and max in ms, the frames over 33 and over 50 ms, and
## the hitches kept.
func summary(now: float) -> Dictionary:
	var win := window_seconds(now)
	var frames := 0
	var over_slow := 0
	var over_hitch := 0
	var longest := 0.0
	var rates: Array = []
	var bands: Array = []
	for s: Array in win:
		frames += int(s[2])
		over_slow += int(s[4])
		over_hitch += int(s[5])
		longest = maxf(longest, float(s[3]))
		rates.append(float(s[2]) / maxf(float(s[1]), 0.001))
		bands.append_array(frame_bands(s))
	bands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return {
		"seconds": win.size(),
		"frames": frames,
		"fps_median": snappedf(median(rates), 0.1),
		"fps_lowest": snappedf(rates.min() if not rates.is_empty() else 0.0, 0.1),
		"frame_ms": {
			"p50": ms(weighted_percentile(bands, 0.50)),
			"p95": ms(weighted_percentile(bands, 0.95)),
			"p99": ms(weighted_percentile(bands, 0.99)),
			"max": ms(longest),
			"how": "p50-p99 estimated from the per-second counts; max exact",
		},
		"over_33ms": over_slow,
		"over_50ms": over_hitch,
		"hitches": window_hitches(now).size(),
	}


## The rows of the window's seconds (SECOND_COLUMNS), times rounded to 0.1 ms.
func seconds_table(now: float) -> Dictionary:
	var rows: Array = []
	for s: Array in window_seconds(now):
		var row: Array = [snappedf(float(s[0]), 0.1), int(s[2]), ms(float(s[1]) / maxf(float(s[2]), 1.0)),
			ms(float(s[3])), int(s[4]), int(s[5])]
		var mons: Array = s[8]
		for i in MONITORS.size():
			var m: Array = MONITORS[i]
			var v := float(mons[i]) * float(m[2]) if i < mons.size() else 0.0
			row.append(int(roundf(v)) if int(m[3]) == 0 else snappedf(v, 0.1))
		rows.append(row)
	return {"columns": SECOND_COLUMNS.duplicate(), "rows": rows}


## The hitches inside the window, oldest first: {"t", "ms", "ctx"} rounded.
func window_hitches(now: float) -> Array:
	var out: Array = []
	for h: Dictionary in hitches:
		if now - float(h.t) <= WINDOW_S:
			out.append({"t": snappedf(float(h.t), 0.1), "ms": snappedf(float(h.ms), 0.1), "ctx": h.ctx})
	return out


## The events inside the window (EVENT_COLUMNS).
func events_table(now: float) -> Dictionary:
	var rows: Array = []
	for e: Array in events:
		if now - float(e[0]) <= WINDOW_S:
			rows.append([snappedf(float(e[0]), 0.1), str(e[1]), str(e[2])])
	return {"columns": EVENT_COLUMNS.duplicate(), "rows": rows}


## A second's frames as [seconds, count] bands, from its counts alone (no frame is kept one by one): the frames over
## HITCH_S, those between SLOW_S and HITCH_S and the rest, each band at its own average; the slowest frame is exact and
## stands on its own in its band.
static func frame_bands(s: Array) -> Array:
	var n := int(s[2])
	var total := float(s[1])
	var slowest := float(s[3])
	var k_slow := int(s[4])
	var k_hitch := int(s[5])
	var sum_slow := float(s[6])
	var sum_hitch := float(s[7])
	var out: Array = []
	_band(out, k_hitch, sum_hitch, slowest, k_hitch > 0, HITCH_S, INF)
	_band(out, k_slow - k_hitch, sum_slow - sum_hitch, slowest, k_hitch == 0 and k_slow > 0, SLOW_S, HITCH_S)
	_band(out, n - k_slow, total - sum_slow, slowest, k_slow == 0, 0.0, SLOW_S)
	return out


## Adds a band of `count` frames that took `sum_s` in all (each between `low` and `high`); with `has_slowest` one of
## them is the second's slowest frame, kept on its own.
static func _band(out: Array, count: int, sum_s: float, slowest: float, has_slowest: bool, low: float, high: float) -> void:
	if count <= 0:
		return
	if has_slowest:
		out.append([slowest, 1])
		count -= 1
		sum_s -= slowest
		if count <= 0:
			return
	out.append([clampf(sum_s / count, low, high if high < INF else maxf(slowest, low)), count])


## The value below which `p` of the counted values fall: `bands` is [[value, count], ...] sorted by value.
static func weighted_percentile(bands: Array, p: float) -> float:
	var total := 0
	for b: Array in bands:
		total += int(b[1])
	if total <= 0:
		return 0.0
	var need := p * total
	var seen := 0
	for b: Array in bands:
		seen += int(b[1])
		if seen >= need:
			return float(b[0])
	return float(bands.back()[0])


static func median(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	var mid := sorted.size() >> 1
	if sorted.size() % 2 == 1:
		return float(sorted[mid])
	return (float(sorted[mid - 1]) + float(sorted[mid])) / 2.0


## Seconds as milliseconds rounded to 0.1.
static func ms(seconds_value: float) -> float:
	return snappedf(seconds_value * 1000.0, 0.1)
