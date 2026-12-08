extends TestSuite
## REPORT1: the frame recorder and the report, without a level (FrameRecorder fed by hand, FrameLog and ReportBuilder
## pure). A frame is the clock between two frames, not Godot's delta (capped at 133 ms when frames are slower). A second
## of frames is kept once the frames add up to a second: its frames, average, slowest, the frames over 33 and over 50 ms
## and the Performance monitors; a frame over 50 ms is a hitch, kept with its context (hitches close together share one,
## gathered once); the frame that ends a hidden page's pause is a "gap" event, not a hitch; the record keeps 120
## seconds, the 40 longest hitches and 150 events of two minutes. The summary's percentiles come from the per-second
## counts (the slowest frame exact). The builder's fields, the note cut to 500 characters, and a full window - 120
## seconds, 40 hitches with a large context, 150 events, a full note, the page's side - under 64 KiB of JSON without
## trimming; an oversized report is trimmed under its bound.

const F60 := 1.0 / 60.0

var _contexts := 0


func _recorder() -> FrameRecorder:
	var r := FrameRecorder.new()
	r.record = FrameLog.new()
	r.context_source = func() -> Dictionary:
		_contexts += 1
		return {"screen": "", "n": _contexts}
	return r


static func _feed(r: FrameRecorder, count: int, length: float) -> void:
	for i in count:
		r.add_frame(length)


func test_a_second_of_frames_is_kept_once_they_add_up_to_a_second() -> void:
	var r := _recorder()
	_feed(r, 59, F60)
	assert_eq(r.record.seconds.size(), 0, "59 frames: not a second yet")
	_feed(r, 1, F60)
	assert_eq(r.record.seconds.size(), 1, "the 60th closes it")
	var s: Array = r.record.seconds[0]
	assert_eq(int(s[2]), 60, "60 frames")
	assert_near(float(s[1]), 1.0, 0.0001, "a second long")
	assert_near(float(s[3]), F60, 0.000001, "the slowest a 60th")
	assert_eq([int(s[4]), int(s[5])], [0, 0], "none over 33 or 50 ms")
	assert_eq((s[8] as Array).size(), FrameLog.MONITORS.size(), "the monitors read once")
	var row: Array = r.record.seconds_table(FrameRecorder.now_s()).rows[0]
	assert_eq(row.slice(1, 6), [60, 16.7, 16.7, 0, 0], "frames, average and slowest (0.1 ms), the counts")
	assert_eq(row.size(), FrameLog.SECOND_COLUMNS.size(), "one value per column")
	r.free()


func test_slow_frames_and_hitches_are_counted_and_a_hitch_is_kept_with_its_context() -> void:
	_contexts = 0
	var r := _recorder()
	_feed(r, 10, F60)
	r.add_frame(0.040)
	r.add_frame(0.080)
	assert_eq(r.record.hitches.size(), 1, "one frame over 50 ms")
	var h: Dictionary = r.record.hitches[0]
	assert_near(float(h.ms), 80.0, 0.001, "its length")
	assert_eq(int(h.ctx.get("n", 0)), 1, "its context, gathered for it")
	r.add_frame(0.120)
	assert_eq(r.record.hitches.size(), 2, "a second hitch")
	assert_eq(_contexts, 1, "close behind the first: the same context, not gathered again")
	assert_true(is_same(r.record.hitches[1].ctx, r.record.hitches[0].ctx), "shared")
	r.add_frame(0.050)
	assert_eq(r.record.hitches.size(), 2, "exactly 50 ms is not over 50")
	r.flush()
	var s: Array = r.record.seconds[0]
	assert_eq(int(s[2]), 14, "every frame counted")
	assert_eq([int(s[4]), int(s[5])], [4, 2], "4 over 33 ms, 2 over 50")
	assert_near(float(s[3]), 0.120, 0.000001, "the slowest")
	assert_near(float(s[6]), 0.29, 0.000001, "the slow frames' time")
	assert_near(float(s[7]), 0.2, 0.000001, "the hitches' time")
	r.free()


func test_a_frame_is_the_clock_between_two_frames_not_the_capped_delta() -> void:
	var r := _recorder()
	r._process(F60)
	OS.delay_msec(160)
	r._process(8.0 / 60.0)   # Godot's delta for that frame: capped at 8 physics ticks
	r.flush()
	assert_eq(r.record.seconds.size(), 1, "two frames kept")
	if r.record.seconds.is_empty():
		return
	var s: Array = r.record.seconds[0]
	assert_eq(int(s[2]), 2, "two frames")
	assert_true(float(s[3]) >= 0.159, "the slowest is the 160 ms the clock saw, not the capped 133 (%.4f)" % float(s[3]))
	assert_eq(r.record.hitches.size(), 1, "a hitch")
	r.free()


func test_the_frame_after_a_hidden_page_is_a_gap_not_a_hitch() -> void:
	var r := _recorder()
	_feed(r, 5, F60)
	r._set_hidden(true, "hidden")
	r._set_hidden(false, "visible")
	r.add_frame(12.0)
	assert_eq(r.record.hitches.size(), 0, "no hitch")
	var whats: Array = r.record.events.map(func(e: Array) -> String: return str(e[1]))
	assert_eq(whats, ["hidden", "visible", "gap"], "the hidden time is an event")
	r.add_frame(0.3)
	assert_eq(r.record.hitches.size(), 1, "the next long frame is a hitch again")
	r.flush()
	assert_eq(int(r.record.seconds[0][2]), 6, "the gap is not a frame")
	r.free()


func test_the_record_keeps_two_minutes() -> void:
	var rec := FrameLog.new()
	for i in 130:
		rec.add_second(float(i), 1.0, 60, F60, 0, 0, 0.0, 0.0)
	assert_eq(rec.seconds.size(), FrameLog.MAX_SECONDS, "120 seconds")
	assert_eq(float(rec.seconds[0][0]), 10.0, "the oldest went first")
	for i in 50:
		rec.add_hitch(float(i), 0.06, {})
	assert_eq(rec.hitches.size(), FrameLog.MAX_HITCHES, "40 hitches")
	assert_eq(float(rec.hitches[0].t), 10.0, "of equal ones the latest 40")
	rec.add_hitch(50.0, 0.5, {"long": true})
	for i in 60:
		rec.add_hitch(51.0 + i, 0.07, {})
	assert_eq(rec.hitches.size(), FrameLog.MAX_HITCHES, "still 40")
	assert_true(rec.hitches.any(func(h: Dictionary) -> bool: return h.ctx.has("long")), "the longest stays")
	assert_false(rec.hitches.any(func(h: Dictionary) -> bool: return is_equal_approx(float(h.ms), 60.0)),
		"the shorter ones went first")
	rec.add_hitch(200.0, 0.06, {})
	assert_false(rec.hitches.any(func(h: Dictionary) -> bool: return h.ctx.has("long")), "two minutes on it is gone")
	for i in 200:
		rec.add_event(float(i) * 0.1, "menu_open", "pause")
	assert_eq(rec.events.size(), FrameLog.MAX_EVENTS, "150 events")
	rec.add_event(300.0, "scene", "valley")
	assert_eq(rec.events.size(), 1, "events older than two minutes go")
	assert_eq(rec.window_seconds(129.0).size(), 120, "the window holds what is at most 120 s old")
	assert_eq(rec.window_seconds(200.0).size(), 50, "older seconds fall out of it")
	assert_eq(rec.recent(300.5, 1.0, ["scene"]), 1, "an event of the last second")
	assert_eq(rec.recent(302.0, 1.0, ["scene"]), 0, "and not two seconds on")


func test_a_setting_dragged_is_one_event() -> void:
	var rec := FrameLog.new()
	rec.add_event(1.0, "setting", "volume_music=0.5")
	rec.add_event(1.5, "setting", "volume_music=0.6")
	rec.add_event(1.9, "setting", "graphics_quality_web=medium")
	rec.add_event(2.0, "setting", "graphics_quality_web=low")
	rec.add_event(9.0, "setting", "graphics_quality_web=medium")
	assert_eq(rec.events.map(func(e: Array) -> String: return str(e[2])),
		["volume_music=0.6", "graphics_quality_web=low", "graphics_quality_web=medium"], "the last value of a drag")
	rec.add_event(10.0, "menu_open", "x".repeat(200))
	assert_eq(str(rec.events.back()[2]).length(), FrameLog.DETAIL_CHARS, "a detail is cut")


func test_the_percentiles_from_the_per_second_counts() -> void:
	# 58 frames of 15 ms, one of 40 ms and one of 80 ms
	var s := [10.0, 58 * 0.015 + 0.04 + 0.08, 60, 0.08, 2, 1, 0.12, 0.08, []]
	var bands := FrameLog.frame_bands(s)
	assert_eq(bands.size(), 3, "three bands: the hitch, the slow frame, the rest")
	var n := 0
	for b: Array in bands:
		n += int(b[1])
	assert_eq(n, 60, "every frame in a band")
	bands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	assert_near(FrameLog.weighted_percentile(bands, 0.5), 0.015, 0.00001, "p50: the usual frame")
	assert_near(FrameLog.weighted_percentile(bands, 0.95), 0.015, 0.00001, "p95: still the usual frame (58 of 60)")
	assert_near(FrameLog.weighted_percentile(bands, 0.98), 0.04, 0.00001, "the slow frame")
	assert_near(FrameLog.weighted_percentile(bands, 0.99), 0.08, 0.00001, "p99: the hitch")
	# a steady second whose slowest frame is 30 ms: the slowest stands on its own
	bands = FrameLog.frame_bands([5.0, 59 * 0.016 + 0.03, 60, 0.03, 0, 0, 0.0, 0.0, []])
	assert_eq(bands.size(), 2, "the slowest and the rest")
	assert_near(float(bands[0][0]), 0.03, 0.00001, "the slowest, exact")
	assert_near(float(bands[1][0]), 0.016, 0.00001, "the rest at their average")
	assert_eq(FrameLog.weighted_percentile([], 0.5), 0.0, "nothing counted")
	assert_eq(FrameLog.median([3.0, 1.0, 2.0]), 2.0, "a median")
	assert_eq(FrameLog.median([4.0, 1.0, 2.0, 3.0]), 2.5, "of an even count")
	var rec := FrameLog.new()
	for i in 10:
		rec.add_second(float(i + 1), 1.0, 60, F60, 0, 0, 0.0, 0.0)
	rec.add_second(11.0, 58 * 0.015 + 0.12, 60, 0.08, 2, 1, 0.12, 0.08)
	var sum := rec.summary(11.0)
	assert_eq(sum.seconds, 11, "11 seconds")
	assert_eq(sum.frames, 660, "their frames")
	assert_eq(sum.over_33ms, 2, "frames over 33 ms")
	assert_eq(sum.over_50ms, 1, "over 50")
	assert_eq(sum.frame_ms.max, 80.0, "the slowest frame, exact")
	assert_eq(sum.frame_ms.p50, 16.7, "p50")
	assert_eq(sum.fps_median, 60.0, "the median second's frames per second")


func test_the_report_has_its_fields_and_cuts_the_note() -> void:
	var rec := FrameLog.new()
	for i in 3:
		rec.add_second(100.0 + i, 1.0, 60, F60, 0, 0, 0.0, 0.0, [0.004, 0.001, 190.0, 400.0, 9000.0, 52428800.0, 0.0])
	rec.add_hitch(101.5, 0.0734, {"screen": "", "mode": "valley"})
	rec.add_event(101.2, "chunk_loaded", "c3_4")
	var report := ReportBuilder.build({"record": rec, "now_s": 102.04, "version": "0.19.0-m19", "build": "a build line",
		"time_utc": "2026-12-08T12:00:00Z", "note": "  It stutters by the river.  ",
		"settings": {"graphics_quality": "low", "window_size": Vector2i(1280, 720), "content_scale_factor": 1.25},
		"device": {"adapter": "Some GPU", "web": true}, "page": {"user_agent": "Mozilla/5.0", "screen": [1920, 1080]},
		"now_ctx": {"screen": "report", "pos": Vector3(1.25, 2.0, -3.0)}})
	for key: String in ["report", "game", "version", "build", "time_utc", "session_s", "note", "settings", "device",
			"page", "now", "summary", "seconds", "hitches", "events"]:
		assert_true(report.has(key), "the report has %s" % key)
	assert_eq(report.version, "0.19.0-m19", "the version")
	assert_eq(report.session_s, 102.0, "the session's seconds, to 0.1")
	assert_eq(report.note, "It stutters by the river.", "the note without its spaces")
	assert_eq(report.settings.window_size, [1280, 720], "a size as a list")
	assert_eq(report.now.pos, [1.25, 2.0, -3.0], "a position as a list")
	assert_eq(report.hitches, [{"t": 101.5, "ms": 73.4, "ctx": {"screen": "", "mode": "valley"}}], "the hitch, 0.1 ms")
	assert_eq(report.events.rows, [[101.2, "chunk_loaded", "c3_4"]], "the event")
	assert_eq(report.seconds.rows[0], [100.0, 60, 16.7, 16.7, 0, 0, 4.0, 1.0, 190, 400, 9000, 50.0, 0.0],
		"a second's row: ms, counts and MB")
	assert_eq(report.summary.hitches, 1, "the summary counts the hitch")
	var parsed: Variant = JSON.parse_string(ReportBuilder.json(report))
	assert_true(parsed is Dictionary and (parsed as Dictionary).has("summary"), "the JSON reads back")
	var long := "é".repeat(700)
	assert_eq(ReportBuilder.cut_note(long).length(), ReportBuilder.NOTE_CHARS, "a long note is cut to 500 characters")
	assert_eq(ReportBuilder.build({"note": long}).note.length(), 500, "in the report too")
	assert_false(ReportBuilder.build({}).has("page"), "no page outside the Web")


func test_a_full_window_stays_under_64_kib() -> void:
	var rec := FrameLog.new()
	var mons := [0.0123456, 0.00456, 1234.0, 5678.0, 23456.0, 523456789.0, 345678912.0]
	var t := 1000.0
	for i in FrameLog.MAX_SECONDS:
		t += 1.0
		rec.add_second(t, 1.0234567, 37, 0.1234567, 23, 12, 0.98765, 0.7654321, mons)
	var ctx := FrameRecorder.context_of(get_tree(), null, rec, t)
	ctx.merge({"screen": "player:Settlements", "mode": "valley", "level": "level.world", "region": "region.hoarfell_rim",
		"pos": [-12345.6, 1234.5, -23456.7], "titans": ["enemy.worldbreaker", "enemy.cinder", "enemy.hollow", "enemy.heir"],
		"people": {"skinned": 16, "crowd": 120, "far": 340, "corpse": 25, "dormant": 60, "none": 3},
		"loading": {"gate": false, "chunk": "c12_13", "queued": 8, "loads_last_s": 4}}, true)
	for i in FrameLog.MAX_HITCHES:
		rec.add_hitch(t - 30.0 + i * 0.7, 0.123456, ctx.duplicate(true))
	for i in FrameLog.MAX_EVENTS:
		rec.add_event(t - 100.0 + i * 0.5, "chunk_unloaded", "level.world > level.valley (fast_travel) " + "x".repeat(40))
	var page := {"user_agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) " +
		"Chrome/131.0.0.0 Safari/537.36 Edg/131.0.0.0", "hardware_concurrency": 16, "device_memory_gb": 8,
		"device_pixel_ratio": 1.25, "screen": [2560, 1440], "page_size": [1900, 1000],
		"webgl_renderer": "ANGLE (NVIDIA, NVIDIA GeForce RTX 3060 Laptop GPU (0x00002520) Direct3D11 vs_5_0 ps_5_0, D3D11)",
		"webgl_vendor": "Google Inc. (NVIDIA)", "webgl_version": "WebGL 2.0 (OpenGL ES 3.0 Chromium)"}
	var report := ReportBuilder.build({"record": rec, "now_s": t, "version": "0.19.0-m19",
		"build": ReportBuilder.build_text(), "time_utc": "2026-12-08T12:00:00Z", "note": "W".repeat(600),
		"settings": ReportBuilder.settings_info(get_tree()), "device": ReportBuilder.device_info(), "page": page,
		"now_ctx": ctx})
	var bytes := ReportBuilder.json(report).to_utf8_buffer().size()
	assert_true(bytes < 65536, "a full window is under 64 KiB of JSON (%d bytes)" % bytes)
	assert_false(report.has("trimmed"), "nothing trimmed")
	assert_eq(report.seconds.rows.size(), 120, "120 seconds")
	assert_eq(report.hitches.size(), 40, "40 hitches")
	assert_eq(report.events.rows.size(), 150, "150 events")
	# the guard: a report over its bound loses its oldest rows first
	var small := ReportBuilder.fit(report.duplicate(true), 20000)
	assert_true(ReportBuilder.json(small).to_utf8_buffer().size() <= 20000, "trimmed under a smaller bound")
	assert_true(int(small.get("trimmed", 0)) > 0, "and says so")
	assert_true(small.events.rows.is_empty(), "the events went first")


func test_plain_values() -> void:
	assert_eq(ReportBuilder.plain(Vector2(1.234, 5.0)), [1.23, 5.0], "a vector")
	assert_eq(ReportBuilder.plain(Color(1, 0, 0)), "ff0000ff", "a colour")
	assert_eq(ReportBuilder.plain(NAN), 0.0, "not a number")
	assert_eq(ReportBuilder.plain(&"name"), "name", "a name")
	assert_eq(ReportBuilder.plain(PackedInt32Array([1, 2])), [1, 2], "a packed list")
	assert_eq(ReportBuilder.plain({1: {"a": [true, null]}}), {"1": {"a": [true, null]}}, "nested")
	assert_eq((ReportBuilder.plain(range(100)) as Array).size(), ReportBuilder.LIST_ITEMS, "a long list is cut")
