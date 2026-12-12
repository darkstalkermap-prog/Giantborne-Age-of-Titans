extends TestSuite
## P22 (plan M6-M9 §3.4 design 7, decision 8): the web release without test content. Builds
## nothing: it reads export_presets.cfg and the launcher.
##   * the Web preset (the release) excludes scenes/test/, assets/test_world/ and data/test/;
##   * a "Web (test)" preset keeps them (the streaming checks), with the release's options, into
##     builds/web_test/; the desktop presets keep them (the stress route's owner commands);
##   * today's test-only records live in data/test/ (and nowhere else);
##   * the launcher passes ?args=a,b,c to the engine;
##   * (P23) the launcher joins a multi-part pck and resumes a suspended AudioContext on a press;
##   * (M7 release) the launcher offers an open-world start (--mode=world) that asks twice.

const PRESETS := "res://export_presets.cfg"
const LAUNCHER := "res://web/launcher.html"
const TEST_DIRS := ["scenes/test/*", "assets/test_world/*", "data/test/*"]
const MOVED := ["level_director_test", "level_stress_arena", "encounter_director_test_budget",
	"encounter_director_test_soldiers", "encounter_director_test_wolves"]


## {preset name: {"section": "preset.N", "platform", "exclude": PackedStringArray, ...}}.
static func _presets(cfg: ConfigFile) -> Dictionary:
	var out := {}
	for section in cfg.get_sections():
		if not section.begins_with("preset.") or section.ends_with(".options"):
			continue
		var excl := PackedStringArray()
		for f in str(cfg.get_value(section, "exclude_filter", "")).split(",", false):
			excl.append(f.strip_edges())
		out[str(cfg.get_value(section, "name", ""))] = {"section": section,
			"platform": str(cfg.get_value(section, "platform", "")), "exclude": excl,
			"include": str(cfg.get_value(section, "include_filter", "")),
			"export_path": str(cfg.get_value(section, "export_path", "")),
			"runnable": bool(cfg.get_value(section, "runnable", false))}
	return out


static func _options(cfg: ConfigFile, section: String) -> Dictionary:
	var out := {}
	var opt := section + ".options"
	if cfg.has_section(opt):
		for key in cfg.get_section_keys(opt):
			out[key] = cfg.get_value(opt, key)
	return out


func test_the_web_release_excludes_test_content_and_web_test_keeps_it() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(PRESETS), OK, "export_presets.cfg parses")
	var presets := _presets(cfg)
	assert_true(presets.has("Web") and presets.has("Web (test)"), "Web and Web (test) presets")
	if not (presets.has("Web") and presets.has("Web (test)")):
		return
	var web: Dictionary = presets["Web"]
	var web_test: Dictionary = presets["Web (test)"]
	for d: String in TEST_DIRS:
		assert_true((web.exclude as PackedStringArray).has(d), "the Web release excludes %s" % d)
		assert_false((web_test.exclude as PackedStringArray).has(d), "Web (test) keeps %s" % d)
	assert_eq(web.export_path, "builds/web/index.html", "the release goes to builds/web")
	assert_true(web.runnable, "the release is the runnable web preset")
	assert_eq([web_test.platform, web_test.export_path, web_test.runnable], ["Web", "builds/web_test/index.html", false],
		"Web (test): a web export into builds/web_test, never the one-click run")
	assert_eq(web_test.include, web.include, "the same data include filter")
	assert_eq(_options(cfg, str(web_test.section)), _options(cfg, str(web.section)), "and the release's options")
	for name: String in presets:
		var p: Dictionary = presets[name]
		if str(p.platform) == "Web":
			continue
		for d: String in TEST_DIRS:
			assert_false((p.exclude as PackedStringArray).has(d), "%s keeps %s (desktop)" % [name, d])


func test_test_only_records_live_in_data_test() -> void:
	for f: String in MOVED:
		assert_true(FileAccess.file_exists("res://data/test/%s.json" % f), "data/test/%s.json" % f)
		assert_false(FileAccess.file_exists("res://data/world/%s.json" % f), "no longer in data/world")
	for id: String in ["level.director_test", "level.stress_arena", "encounter.director_test_wolves"]:
		assert_false(GameData.get_record(id).is_empty(), "%s still loads (tests and desktop)" % id)
	# No shipped record (outside data/test) points at a test scene or the test world.
	var offenders := PackedStringArray()
	for path in JsonIO.list_json_files("res://data"):
		if path.begins_with("res://data/test/"):
			continue
		var text := FileAccess.get_file_as_string(path)
		if text.contains("res://scenes/test/") or text.contains("res://assets/test_world/"):
			offenders.append(path)
	assert_eq(offenders, PackedStringArray(), "shipped records never name test content")


func test_the_launcher_passes_args_to_the_engine() -> void:
	var f := FileAccess.open(LAUNCHER, FileAccess.READ)
	assert_true(f != null, "web/launcher.html")
	if f == null:
		return
	var html := f.get_as_text()
	assert_true(html.contains("function launchArgs()"), "a launchArgs() helper")
	assert_true(html.contains("new URLSearchParams(window.location.search).get('args')"), "reading ?args=")
	assert_true(html.contains("raw.split(',')"), "comma-separated")
	assert_true(html.contains("args: launchArgs()"), "handed to the Engine's args")
	assert_true(html.contains("['--'].concat(list)"), "the game's own arguments by default (after --)")
	# P23: the BUILD line also carries the packed pck's part count (the multi-part pck).
	var re := RegEx.create_from_string("const BUILD = \\{ wasm: \\d+, pck: \\d+, wasmPacked: \\d+, pckPacked: \\d+, pckParts: \\d+ \\}; // set by tools/build_web.sh")
	assert_true(re.search(html) != null, "the BUILD line build_web.sh keeps in step")


## P23 (plan M6-M9 §3.5): the launcher downloads a multi-part pck in order under one meter, resumes a
## suspended AudioContext on the first press, and says "Sound on". P49 (plan M11 §3.2 item 3): the
## parts' text is no longer joined - each piece is decoded and inflated as it arrives, through one
## stream (tools/web/test_launcher_parts.mjs runs the launcher's own lines on packs of 1-4 parts).
func test_the_launcher_joins_pck_parts_and_resumes_the_sound() -> void:
	var html := FileAccess.get_file_as_string(LAUNCHER)
	assert_true(html.contains("'index.pck': { urls: pckUrls(BUILD.pckParts)"), "the pck's parts from the BUILD line")
	assert_true(html.contains("urls.push('index.pck.gz.b64.' + i + '.txt')"), "named index.pck.gz.b64.<n>.txt")
	assert_true(html.contains("if (n === 1) return ['index.pck.gz.b64.txt'];"), "one part keeps its plain name")
	assert_true(html.contains("reader = await open(urls[part]);") and html.contains("let reader = await open(urls[0]);"),
		"downloaded in order, one part after the other")
	assert_false(html.contains("new Blob(chunks).text()"), "the parts' text is not joined (P49)")
	assert_true(html.contains("const bytes = pieces.push(step.value);") and html.contains("await writer.write(bytes);")
		and html.contains("new DecompressionStream('gzip')"), "each piece is decoded and inflated as it arrives")
	assert_true(html.contains("// <parts>") and html.contains("// </parts>"), "the block the launcher's own test runs")
	# P52: the page's own text is the note the script writes from the BUILD line (the engine and the pck as
	# shipped, in millions of bytes), so a reader without script reads the same figure (36 MB at 0.10.0-m10).
	var counts := RegEx.create_from_string("wasmPacked: (\\d+), pckPacked: (\\d+)").search(html)
	var note := "About %d MB to download." % roundi((int(counts.get_string(1)) + int(counts.get_string(2))) / 1e6) \
		if counts != null else "(no BUILD line)"
	assert_true(html.contains(note) and html.contains("Math.round(packedTotal / 1e6)"),
		"the download note is written from the build's byte counts (%s)" % note)
	assert_true(html.contains("for (const type of ['pointerdown', 'pointerup', 'mousedown', 'touchend', 'click', 'keydown']) {")
		and html.contains("window.addEventListener(type, resumeAudio, true);"), "the first press (its start or its end) resumes the sound")
	assert_true(html.contains("navigator.audioSession.type = 'playback'"), "a phone's silent switch does not mute the page")
	assert_true(html.contains("id=\"sound-test\"") and html.contains("id=\"sound-test-gate\""), "a test tone before and during the game")
	assert_true(html.contains("if (ctx.state === 'suspended') ctx.resume()"), "only suspended contexts")
	assert_true(html.contains("<b>Sound on.</b>"), "the page's notes say Sound on")
	assert_false(html.contains("there is no sound"), "and no longer that there is none")


## FIX1: tools/build_web.sh writes the page's own download note from the BUILD numbers too (it went stale at 36 MB once):
## its rule, run here as the script runs it (its download_mb line and its note expression, read out of the script) on
## the launcher with stand-in byte counts, rewrites "About N MB to download." on the gate note's line only, rounded as
## the page's script rounds it (Math.round(packedTotal / 1e6)). Nothing is exported; web/launcher.html is not written.
func test_build_web_rewrites_the_download_note() -> void:
	var script := FileAccess.get_file_as_string("res://tools/build_web.sh")
	assert_true(script.contains("download_mb=") and script.contains("id=\\\"gate-note\\\"") \
		and script.contains("could not update the download note"), "the script rewrites the note and checks it did")
	var run := r"""set -e
cd "$1"
wasm_packed=12528700; pck_packed=200071300
eval "$(grep -E '^download_mb=' tools/build_web.sh)"
expr="$(grep -F 'id=\"gate-note\"' tools/build_web.sh | sed -E 's/^[[:space:]]*-e //; s/[[:space:]]*\\$//')"
eval "sed -E -e $expr web/launcher.html"
"""
	# (the rule goes to bash as a file: OS.execute's piped command line does not keep a double quote inside an argument)
	var sh_path := "user://fix1_note_rule.sh"
	var f := FileAccess.open(sh_path, FileAccess.WRITE)
	f.store_string(run)
	f.close()
	var out: Array = []
	var code := OS.execute("bash", [ProjectSettings.globalize_path(sh_path), ProjectSettings.globalize_path("res://")],
		out, true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sh_path))
	var page := str(out[0]) if not out.is_empty() else ""
	if code != 0 and page == "":
		assert_true(false, "bash ran the script's note rule (exit %d)" % code)
		return
	assert_eq(code, 0, "the script's note rule runs (%s)" % page.substr(0, 200))
	assert_true(page.contains("id=\"gate-note\">About 213 MB to download."),
		"12,528,700 + 200,071,300 bytes: About 213 MB (212.6 rounded as the page rounds it)")
	var before := FileAccess.get_file_as_string(LAUNCHER)
	assert_eq(page.count("MB to download."), before.count("MB to download."), "only the note's figure changes")
	assert_eq(page.split("\n").size(), before.split("\n").size(), "and nothing else of the page")


## The launcher's download watchdog and plain failure lines: no bytes for 30 s while a file downloads says so and
## offers Retry; a dropped connection reads "The download was cut off", not the browser's own words ("Failed to
## fetch"); the test tone plays through a context of the page's own, untracked, closed after the tone (it was taken
## for the game's on the next press and never closed).
func test_the_launcher_watches_the_download_and_says_failures_plainly() -> void:
	var html := FileAccess.get_file_as_string(LAUNCHER)
	assert_true(html.contains("const STALL_MS = 30000;"), "a 30 s watchdog")
	assert_true(html.contains("fail(STALLED, 'Retry');"), "a stalled download says so, with a Retry button")
	assert_true(html.contains("const CUT_OFF = 'The download was cut off. Check your internet connection, then press Retry.';"),
		"the plain words for a dropped connection")
	assert_true(html.contains("/failed to fetch|networkerror|network error|load failed/i"),
		"the browsers' own network errors read as those words")
	assert_true(html.contains("if (!ctx) ctx = new NativeAudioContext();"), "the page's own tone context is not tracked")
	assert_true(html.contains("if (own) ctx.close()"), "and is closed after the tone")
	assert_false(html.contains("new window.AudioContext()"), "the tracked class makes only the game's contexts")


## The M7 release (plan M6-M9 §6.6: "the world opens after the Valley"): beside Play, the launcher
## starts a new game in the open world (--mode=world, GameSession's world start) on a second press,
## since it replaces the saved game; Play and the page's ?args= are unchanged. P45 (plan M10 §3.5): the
## start passes --creator, so the world start too begins in the character creator.
func test_the_launcher_offers_the_open_world_start() -> void:
	var html := FileAccess.get_file_as_string(LAUNCHER)
	assert_true(html.contains("id=\"play-world\""), "a second start button")
	assert_true(html.contains("start(['--', '--mode=world', '--creator']);"),
		"it starts the engine with --mode=world --creator")
	assert_true(html.contains("if (startArgs) return startArgs;"), "through launchArgs(), which keeps ?args= otherwise")
	assert_true(html.contains("worldTimer = setTimeout(disarmWorld, 6000);"), "the first press only arms it")
	assert_true(html.contains("It replaces a game saved in this browser."), "the note says it replaces the saved game")
	assert_true(html.contains("play.addEventListener('click', function () { start(); });"), "Play keeps the page's arguments")
	assert_true(GameSession.CLI_MODES.has("world"), "GameSession knows --mode=world")


## P41 (plan M10 §1.6, §2.5), changed by P45 (the owner's answer 1, plan M10 §0.6): the Web presets leave
## out the giant's manifest (as the audio's) and, from W27 on, keep the 1024 px texture tier
## (assets/giant/tex_hi/: the Web draws it as the desktop does, inside the 26 MB budget); the desktop
## presets keep both. tests/integration/test_giant_web_presets.gd has the rest.
func test_the_web_presets_leave_out_the_giant_manifest_and_keep_the_hi_tier() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(PRESETS), OK, "export_presets.cfg parses")
	var presets := _presets(cfg)
	for name: String in presets:
		var p: Dictionary = presets[name]
		var web := str(p.platform) == "Web"
		assert_eq((p.exclude as PackedStringArray).has("assets/giant/manifest.json"), web,
			"%s %s the giant's manifest" % [name, "excludes" if web else "keeps"])
		assert_false((p.exclude as PackedStringArray).has("assets/giant/tex_hi/*"), "%s ships the 1024 px maps" % name)
		assert_false((p.exclude as PackedStringArray).has("assets/giant/*"), "%s ships the giant" % name)


## WEBMT (docs/systems/WEBMT.md): the "Web (threads)" preset is the release with thread support on (the same
## content, so the same pack), into builds/web_mt/, never the one-click run; the launcher asks for the threaded
## engine only as the top window with ?threads=1 (THREADS_HOSTS names no host), and only when the page is
## cross-origin isolated and has SharedArrayBuffer - so the claude.ai Artifact's frame starts the single-threaded
## engine as before - and falls back to it when a threaded start fails.
func test_the_threaded_preset_and_the_launchers_choice() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(PRESETS), OK, "export_presets.cfg parses")
	var presets := _presets(cfg)
	assert_true(presets.has("Web (threads)"), "a Web (threads) preset")
	if not presets.has("Web (threads)"):
		return
	var web: Dictionary = presets["Web"]
	var mt: Dictionary = presets["Web (threads)"]
	assert_eq([mt.platform, mt.export_path, mt.runnable], ["Web", "builds/web_mt/index.html", false],
		"Web (threads): a web export into builds/web_mt, never the one-click run")
	assert_eq([mt.include, mt.exclude], [web.include, web.exclude], "the release's content")
	var web_options := _options(cfg, str(web.section))
	var mt_options := _options(cfg, str(mt.section))
	assert_eq(web_options.get("variant/thread_support"), false, "the release stays single-threaded")
	assert_eq(mt_options.get("variant/thread_support"), true, "the threaded preset has thread support")
	mt_options.erase("variant/thread_support")
	web_options.erase("variant/thread_support")
	assert_eq(mt_options, web_options, "and otherwise the release's options")
	var html := FileAccess.get_file_as_string(LAUNCHER)
	assert_true(html.contains("// <threads>") and html.contains("// </threads>"), "the launcher's threads block")
	assert_true(html.contains("const THREADS_HOSTS = null;"), "no host uses threads by default")
	assert_true(html.contains("if (!topWindow || threadsParam === '0') return false;"), "never in a frame, never with ?threads=0")
	assert_true(html.contains("return threadsAsked() && self.crossOriginIsolated === true && typeof SharedArrayBuffer !== 'undefined'"),
		"only on an isolated page with SharedArrayBuffer")
	assert_true(html.contains("info.pck !== BUILD.pck"), "only with the files built for this page's pack")
	assert_true(html.contains("const threaded = threadsWanted() ? await threadedEngine() : null;"),
		"the single-threaded start does not wait for the threaded engine")
	assert_true(html.contains("startAgainOnOneThread("), "a failed threaded start starts again on one thread")
	assert_true(html.contains("<script src=\"index.js\"></script>"), "the single-threaded engine still loads as before")
	assert_true(FileAccess.file_exists("res://web/coi-sw.js"), "the isolation service worker")
