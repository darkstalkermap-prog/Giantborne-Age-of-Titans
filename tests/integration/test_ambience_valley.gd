extends IntegrationSuite
## P23 (plan M6-M9 §3.5 tests, §4.3): the Valley's ambience on its shipped records and Oggs, audio
## on.
##   - the bed follows the zone with its 15 m hysteresis: 5 m into the Old Wood the Hollow's meadow
##     plays on, 20 m in the forest bed fades in and the meadow's fades out over 3 s, and 5 m back
##     into the Hollow the forest stays;
##   - the meadow's spots play from its own list within its distance band (10-28 m, times the
##     giant's distance scale) around the listener;
##   - a giant's stomp near the listener flushes the birds: the flush cue once, no lark while the
##     stomps go on, larks again after them; a stomp far away flushes nothing;
##   - of the emitters within reach only the nearest two play, and they follow the giant;
##   - SOUND1: a source plays where it is made - at a forge's anvil, at a place of the level - every
##     interval_s while the listener is within its reach, never elsewhere, and not at all beyond it;
##     the village's smith works at the village forge.
## Time comes from Audio.advance_for_tests(); the spot voices are freed between steps, because the
## Dummy driver plays in real time while the test runs faster.

const VALLEY := "level.valley"
## Giant's Hollow's centre, and points across its southern edge (z = 100 in level space).
const HOLLOW := Vector3(-145, 0, 150)
const WOOD_5 := Vector3(-145, 0, 95)
const WOOD_20 := Vector3(-145, 0, 80)
const HOLLOW_5 := Vector3(-145, 0, 105)
const MEADOW_SPOTS := ["amb.lark", "amb.cricket", "amb.gust", "amb.blackbird"]
const Fx := preload("res://tests/support/test_fixtures.gd")


func before_each() -> void:
	await super()
	Audio.enable_for_tests()


func after_each() -> void:
	Audio.enable_for_tests(false)
	await super()


## The Valley's samples, loaded once for the run: each test's registration (the loading gate the
## zone music waits for) then finds them in the resource cache instead of reading ~200 files again.
static var _held: Array = []


## The Valley's level root (its record's districts) and the giant at `at`, the zone's sets started.
func _valley(at: Vector3) -> GiantPlayer:
	if _held.is_empty():
		for path in Audio.sample_paths_for(VALLEY):
			_held.append(load(path))
	var lv := LevelRoot.new()
	lv.name = "Valley"
	lv.level_id = VALLEY
	world.add_child(lv)
	var p := spawn_player(at)
	Audio.advance_for_tests(1.0, 0.05)
	return p


## The ambience cues played meanwhile (the cue log), with `reason`.
func _played(reason: String) -> Array:
	var out: Array = []
	for e: Dictionary in Audio.cue_log():
		if str(e.get("reason", "")) == reason:
			out.append(e)
	return out


## `seconds` of ambience in 3 s steps of 1 s frames, the spot voices freed after each (real-time
## playback; a spot is at most 1 s late, its place is unchanged).
func _run(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		Audio.advance_for_tests(minf(3.0, left), 1.0)
		Audio.pool.stop_all()
		left -= 3.0


func _bed_count(cue: String) -> int:
	var n := 0
	for b: Dictionary in Audio.ambience.beds:
		if str(b.cue) == cue:
			n += 1
	return n


func test_the_bed_follows_the_zone_with_15_m_of_hysteresis() -> void:
	var p := _valley(HOLLOW)
	assert_eq(Audio.ambience.set_id, "ambience.meadow", "the Hollow's meadow")
	assert_eq(Audio.ambience.bed_cues(), PackedStringArray(["amb.bed_meadow"]), "its bed")
	var bed: AudioStreamPlayer = Audio.ambience.beds[0].player
	assert_eq(bed.playback_type, AudioServer.PLAYBACK_TYPE_STREAM, "a stream")
	assert_true((bed.stream as AudioStreamOggVorbis).loop, "looping")
	Audio.advance_for_tests(AmbienceDirector.BED_FADE_S, 0.1)
	assert_near(float(Audio.ambience.beds[0].gain), 1.0, 1e-6, "faded in over 3 s")
	p.global_position = WOOD_5
	Audio.advance_for_tests(1.0, 0.05)
	assert_eq(str(Audio.region_at(WOOD_5).get("id", "")), "audio_region.valley_wood", "5 m past the edge is the Old Wood")
	assert_eq(Audio.ambience.set_id, "ambience.meadow", "but the meadow plays on within 15 m of the edge")
	p.global_position = WOOD_20
	Audio.advance_for_tests(0.3, 0.05)
	assert_eq(Audio.ambience.set_id, "ambience.forest", "20 m in: the forest")
	assert_eq(Audio.ambience.bed_cues(), PackedStringArray(["amb.bed_forest"]), "its bed comes in")
	assert_eq(_bed_count("amb.bed_meadow"), 1, "the meadow's bed fades out")
	Audio.advance_for_tests(AmbienceDirector.BED_FADE_S - 0.5, 0.05)
	assert_eq(_bed_count("amb.bed_meadow"), 1, "still fading before 3 s")
	Audio.advance_for_tests(0.8, 0.05)
	assert_eq(_bed_count("amb.bed_meadow"), 0, "gone after the 3 s fade")
	p.global_position = HOLLOW_5
	Audio.advance_for_tests(1.0, 0.05)
	assert_eq(Audio.ambience.set_id, "ambience.forest", "5 m back into the Hollow the forest stays")


func test_spots_stay_in_their_band_and_a_stomp_flushes_the_birds() -> void:
	var p := _valley(HOLLOW)
	assert_eq(Audio.ambience.set_id, "ambience.meadow", "the meadow")
	Audio.clear_log()
	_run(60.0)
	var spots := _played("spot")
	# Play 1: the spots sparser (every 8-20 s; they were 5-12 s)
	assert_true(spots.size() >= 3 and spots.size() <= 8, "spots play every 8-20 s (%d in 60 s)" % spots.size())
	var band := Vector2(10.0, 28.0) * Audio.distance_scale()
	var centre := Audio.listener_position()
	var outside := PackedStringArray()
	for e: Dictionary in spots:
		assert_true(MEADOW_SPOTS.has(str(e.requested)), "%s is one of the meadow's spots" % e.requested)
		var d := Vector2((e.pos as Vector3).x - centre.x, (e.pos as Vector3).z - centre.z).length()
		if d < band.x - 0.01 or d > band.y + 0.01:
			outside.append("%s at %.1f m" % [e.requested, d])
	assert_true(outside.is_empty(), "every spot within %.0f-%.0f m of the listener: %s" % [band.x, band.y, outside])
	# a stomp far away flushes nothing
	var far := p.global_position + Vector3(200, 0, 0)
	Events.area_pulse.emit(Sim.tick, p.entity.entity_id, "ability.heavy_footfall", far, 6.0)
	await get_tree().process_frame
	assert_eq(Audio.ambience.flushes, 0, "a stomp 200 m away flushes no bird")
	# stomps beside the giant: the birds take flight once, and no lark sings while they go on
	Audio.clear_log()
	for i in 9:
		Events.area_pulse.emit(Sim.tick, p.entity.entity_id, "ability.heavy_footfall", p.global_position, 6.0)
		_run(5.0)
	assert_eq(Audio.ambience.flushes, 1, "one flush while the stomps go on")
	var flushed := _played("flush")
	assert_eq(flushed.size(), 1, "the flush cue once")
	if not flushed.is_empty():
		assert_eq(str(flushed[0].requested), "amb.birds_flush", "the birds take flight")
	var during := _played("spot")
	var larks := during.filter(func(e: Dictionary) -> bool: return str(e.requested) == "amb.lark")
	assert_true(during.size() >= 2, "other spots go on (%d)" % during.size())
	assert_eq(larks.size(), 0, "no lark while the giant stomps")
	Audio.clear_log()
	_run(60.0)
	var after := _played("spot").filter(func(e: Dictionary) -> bool: return str(e.requested) == "amb.lark")
	assert_true(after.size() >= 1, "the larks come back (%d)" % after.size())


func test_only_the_nearest_two_emitters_play() -> void:
	# three emitters around the Hollow's centre, 10, 20 and 30 m east of it, all within reach
	var em := []
	for i in 3:
		em.append({"cue": "amb.forge_fire" if i != 1 else "amb.river_loop", "level": VALLEY,
			"position_m": [HOLLOW.x + 10.0 * (i + 1), 0, HOLLOW.z], "radius_m": 50})
	Fx.record_override("ambience.meadow", {"emitters": em})
	var p := _valley(HOLLOW)
	assert_eq(Audio.ambience.emitters.size(), 2, "two of the three play")
	var xs := []
	for key: String in Audio.ambience.emitters:
		var e: Dictionary = Audio.ambience.emitters[key]
		xs.append(roundi((e.position as Vector3).x - HOLLOW.x))
		var player: AudioStreamPlayer3D = e.player
		assert_eq(player.playback_type, AudioServer.PLAYBACK_TYPE_STREAM, "an emitter is a stream")
		assert_eq(str(player.bus), "Ambience", "on the Ambience bus")
	xs.sort()
	assert_eq(xs, [10, 20], "the nearest two")
	# 45 m east: the far one is the nearest now and the first the third, so it fades out
	p.global_position = HOLLOW + Vector3(45, 0, 0)
	Audio.advance_for_tests(0.3, 0.05)
	var targets := {}
	for key: String in Audio.ambience.emitters:
		var e: Dictionary = Audio.ambience.emitters[key]
		targets[roundi((e.position as Vector3).x - HOLLOW.x)] = float(e.target)
	assert_eq(float(targets.get(30, -1.0)), 1.0, "the far one joins")
	assert_eq(float(targets.get(20, -1.0)), 1.0, "the middle one stays")
	assert_eq(float(targets.get(10, 0.0)), 0.0, "the first fades out")
	Audio.advance_for_tests(AmbienceDirector.EMITTER_FADE_S + 0.2, 0.05)
	assert_eq(Audio.ambience.emitters.size(), 2, "two again after the fade")


## SOUND1: a source's cues play at its place (a forge's anvil; a level position, moved at most jitter_m), at its
## pace, only while the listener is within its radius.
func test_a_source_plays_at_its_place_and_only_within_reach() -> void:
	var forge := (load("res://scenes/world/forge.tscn") as PackedScene).instantiate() as Forge
	forge.world_id = "test.sound1.forge"
	world.add_child(forge)
	forge.global_position = HOLLOW + Vector3(20, 0, 0)
	var farm := HOLLOW + Vector3(0, 0, 25)
	Fx.record_override("ambience.meadow", {"spots": [], "sources": [
		{"name": "smithy", "cues": [{"cue": "amb.smithy_work", "weight": 3}, {"cue": "amb.smithy_quench"}],
			"forges": ["test.sound1.forge"], "radius_m": 40, "interval_s": [1.5, 3]},
		{"name": "hens", "cues": [{"cue": "amb.hens"}], "at": [{"level": VALLEY, "position_m": [farm.x, 0, farm.z]}],
			"jitter_m": 4, "radius_m": 40, "interval_s": [2, 4]}]})
	var p := _valley(HOLLOW)
	_run(30.0)
	var anvil := forge.get_node_or_null("Anvil") as Node3D
	var at_anvil := anvil.global_position if anvil != null else forge.global_position + Vector3(0, 1, 0)
	var smith := 0
	var hens := 0
	for e: Dictionary in Audio.ambience.sources_played:
		if str(e.source) == "smithy":
			smith += 1
			assert_true((e.at as Vector3).distance_to(at_anvil) < 0.01, "the smith works at the anvil: %s" % e.at)
			assert_true(["amb.smithy_work", "amb.smithy_quench"].has(str(e.cue)), "one of its cues: %s" % e.cue)
		elif str(e.source) == "hens":
			hens += 1
			var flat := Vector2((e.at as Vector3).x - farm.x, (e.at as Vector3).z - farm.z)
			assert_true(flat.length() <= 4.01, "the hens within 4 m of their place: %s" % e.at)
	# every 1.5-3 s and 2-4 s, one at a time (max_voices 1: a play while the last still sounds is dropped)
	assert_true(smith >= 5 and smith <= 21, "the smith at his pace (%d in 30 s)" % smith)
	assert_true(hens >= 5 and hens <= 16, "the hens at theirs (%d in 30 s)" % hens)
	var logged := _played("source")
	assert_true(logged.size() >= 1, "the sources are in the cue log (%d)" % logged.size())
	# 120 m west: both out of reach
	p.global_position = HOLLOW + Vector3(-120, 0, 0)
	Audio.advance_for_tests(0.5, 0.05)
	var before := Audio.ambience.sources_played.size()
	_run(20.0)
	assert_eq(Audio.ambience.sources_played.size(), before, "nothing plays out of reach")
	forge.queue_free()


## SOUND1: Thornwick's smith is heard at the village forge, not as a spot around the giant.
func test_the_village_smith_works_at_the_forge() -> void:
	var rec := GameData.get_record("ambience.village")
	for s: Dictionary in rec.get("spots", []):
		assert_true(str(s.cue) != "amb.hammer", "no hammer spot at a random bearing")
	var sources: Array = rec.get("sources", [])
	assert_eq(sources.size(), 1, "one source: the smithy")
	assert_eq((sources[0] as Dictionary).get("forges"), ["valley.village.forge"], "at the village forge")
	for c: Dictionary in (sources[0] as Dictionary).cues:
		assert_true(Audio.has_cue(str(c.cue)), "%s resolves" % c.cue)
