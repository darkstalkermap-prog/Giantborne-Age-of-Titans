extends IntegrationSuite
## Graphics presets (P14, plan §3.16, §5.4): LevelRoot applies its level record's `render` preset
## for the quality in effect - the Sun's shadow distance, visibility_range_end on the scenery
## below it (groups "scenery" and "valley_scenery") and the viewport's MSAA - at _ready and again
## when the setting changes; the --graphics flag fixes the quality for a run; the web build (here
## LevelRoot.force_web_for_tests) runs the record's web_overrides: low and AI tier 1 from 30 m - until (Play 1)
## the player chooses Medium in the web's own setting (graphics_quality_web), which the level then applies.

## A test level whose record carries both presets and web overrides (P10a's director test level:
## low 60 / 160 / no MSAA, medium 120 / 220 / 2x, web low with tier 1 from 30 m).
const LEVEL_ID := "level.director_test"

var _saved_quality: Variant
var _saved_web: Variant
var _saved_override := ""
var _msaa_before := 0


func before_each() -> void:
	await super()
	_saved_quality = Settings.values.get("graphics_quality", Settings.GRAPHICS_DEFAULT)
	_saved_web = Settings.values.get(Settings.GRAPHICS_WEB_KEY, "")
	_saved_override = Settings.graphics_override
	Settings.graphics_override = ""
	_msaa_before = get_viewport().msaa_3d
	LevelRoot.force_web_for_tests = false


func after_each() -> void:
	LevelRoot.force_web_for_tests = false
	Settings.values["graphics_quality"] = _saved_quality
	Settings.values[Settings.GRAPHICS_WEB_KEY] = _saved_web
	Settings.graphics_override = _saved_override
	get_viewport().msaa_3d = _msaa_before as Viewport.MSAA
	await super()


## A small LevelRoot for `level_id`: a Sun (shadows to 90 m), one tree MeshInstance3D in group
## "scenery", one MultiMeshInstance3D in "valley_scenery", optionally an EncounterDirector.
func _level(level_id := LEVEL_ID, with_director := true, sun_shadows := true) -> LevelRoot:
	var lv := LevelRoot.new()
	lv.name = "GraphicsTestLevel"
	lv.level_id = level_id
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = sun_shadows
	sun.directional_shadow_max_distance = 90.0
	lv.add_child(sun)
	var tree := MeshInstance3D.new()
	tree.name = "Tree"
	tree.mesh = BoxMesh.new()
	tree.visibility_range_end = 999.0
	tree.add_to_group("scenery", true)
	lv.add_child(tree)
	var forest := MultiMeshInstance3D.new()
	forest.name = "Forest"
	forest.visibility_range_end = 999.0
	forest.add_to_group("valley_scenery", true)
	lv.add_child(forest)
	if with_director:
		var d := EncounterDirector.new()
		d.name = "EncounterDirector"
		lv.add_child(d)
	world.add_child(lv)
	return lv


## A preset with every number as a float, keys sorted (JSON numbers load as floats); its `light` block (look step 1:
## LevelLight, a dictionary) is left out here and checked on its own.
static func _numbers(d: Variant) -> Dictionary:
	var out := {}
	if typeof(d) != TYPE_DICTIONARY:
		return out
	var keys: Array = (d as Dictionary).keys()
	keys.sort()
	for k: Variant in keys:
		if typeof(d[k]) == TYPE_DICTIONARY:
			continue
		out[k] = float(d[k])
	return out


func _sun(lv: LevelRoot) -> DirectionalLight3D:
	return lv.get_node("Sun") as DirectionalLight3D


func _tree(lv: LevelRoot) -> GeometryInstance3D:
	return lv.get_node("Tree") as GeometryInstance3D


func _forest(lv: LevelRoot) -> GeometryInstance3D:
	return lv.get_node("Forest") as GeometryInstance3D


func test_presets_follow_the_setting() -> void:
	Settings.values["graphics_quality"] = "medium"
	var outside := MeshInstance3D.new()
	outside.visibility_range_end = 999.0
	outside.add_to_group("scenery", true)
	world.add_child(outside)   # scenery of another level: never touched
	var lv := _level()
	await step_ticks(1)
	assert_eq(lv.graphics_quality(), "medium", "the saved setting decides on desktop")
	assert_near(_sun(lv).directional_shadow_max_distance, 120.0, 0.001, "medium: shadows to 120 m")
	assert_near(_tree(lv).visibility_range_end, 220.0, 0.001, "medium: scenery to 220 m")
	assert_near(_forest(lv).visibility_range_end, 220.0, 0.001, "also the Valley builder's scenery group")
	assert_near(outside.visibility_range_end, 999.0, 0.001, "scenery outside the level is left alone")
	assert_eq(int(get_viewport().msaa_3d), int(Viewport.MSAA_2X), "medium: 2x MSAA")
	assert_eq(int(lv.applied_graphics.get("scenery_nodes", 0)), 2, "two scenery nodes")
	# A live change (the settings page) re-applies at once.
	Settings.set_value("graphics_quality", "low", false)
	assert_eq(str(lv.applied_graphics.get("quality", "")), "low", "re-applied on the change")
	assert_near(_sun(lv).directional_shadow_max_distance, 60.0, 0.001, "low: shadows to 60 m")
	assert_near(_tree(lv).visibility_range_end, 160.0, 0.001, "low: scenery to 160 m")
	assert_near(_forest(lv).visibility_range_end, 160.0, 0.001, "low: the Valley scenery group too")
	assert_eq(int(get_viewport().msaa_3d), int(Viewport.MSAA_DISABLED), "low: no MSAA")
	assert_eq(int(lv.applied_graphics.get("msaa", -1)), 0, "applied msaa reported")
	assert_false(lv.applied_graphics.has("ai_tier1_m"), "desktop: the AI LOD distances stay the record's")
	assert_near(lv.director().near_m, 40.0, 0.001, "desktop: AI tier 1 from 40 m")
	Settings.set_value("graphics_quality", "medium", false)
	assert_near(_sun(lv).directional_shadow_max_distance, 120.0, 0.001, "and back to medium")
	# Another setting does not re-apply (the scenery keeps a value set meanwhile).
	_tree(lv).visibility_range_end = 50.0
	Settings.set_value("camera_shake", float(Settings.get_value("camera_shake")), false)
	assert_near(_tree(lv).visibility_range_end, 50.0, 0.001, "only graphics_quality re-applies")
	# Leaving the tree puts the viewport's MSAA back.
	Settings.set_value("graphics_quality", "low", false)
	world.remove_child(lv)
	lv.free()
	assert_eq(int(get_viewport().msaa_3d), _msaa_before, "the viewport MSAA is restored when the level leaves")


func test_the_command_line_flag_fixes_the_preset() -> void:
	assert_eq(Settings.parse_graphics_arg(PackedStringArray(["--graphics=low"])),
		{"value": "low", "error": ""}, "--graphics=low")
	assert_eq(str(Settings.parse_graphics_arg(PackedStringArray(["--mode=valley", "--graphics=MEDIUM"])).value),
		"medium", "case does not matter")
	assert_eq(str(Settings.parse_graphics_arg(PackedStringArray([])).value), "", "no flag: no override")
	var bad := Settings.parse_graphics_arg(PackedStringArray(["--graphics=ultra"]))
	assert_eq(str(bad.value), "", "an unknown preset is no override")
	assert_true(str(bad.error).contains("--graphics=ultra"), "and an error to warn about (%s)" % bad.error)
	assert_eq(Settings.resolve_graphics_quality("medium", "", false), "medium", "saved medium")
	assert_eq(Settings.resolve_graphics_quality("low", "", false), "low", "saved low")
	assert_eq(Settings.resolve_graphics_quality("medium", "low", false), "low", "the flag wins over the setting")
	assert_eq(Settings.resolve_graphics_quality("low", "medium", false), "medium", "both ways")
	assert_eq(Settings.resolve_graphics_quality("medium", "", true), "low", "the web starts on low (a desktop medium does not carry over)")
	assert_eq(Settings.resolve_graphics_quality("medium", "medium", true), "low", "nor the flag")
	assert_eq(Settings.resolve_graphics_quality("low", "", true, "medium"), "medium", "Play 1: the web runs the web's own choice")
	assert_eq(Settings.resolve_graphics_quality("medium", "", true, "low"), "low", "both ways")
	assert_eq(Settings.resolve_graphics_quality("medium", "", true, "ultra"), "low", "an unknown web choice: low")
	assert_eq(str(Settings.DEFAULTS.get(Settings.GRAPHICS_WEB_KEY)), "", "the web's choice starts unset")
	assert_eq(Settings.resolve_graphics_quality("ultra", "", false), Settings.GRAPHICS_DEFAULT, "unknown saved value")
	assert_eq(Settings.GRAPHICS_DEFAULT, "medium", "desktop default medium")
	assert_eq(str(Settings.DEFAULTS.graphics_quality), "medium", "the default setting")
	# The flag decides the level's preset and locks the settings row.
	Settings.values["graphics_quality"] = "medium"
	Settings.graphics_override = "low"
	assert_eq(Settings.graphics_quality, "low", "the preset in effect")
	assert_true(Settings.graphics_lock_reason().contains("--graphics=low"), "the row explains why it is locked")
	var lv := _level(LEVEL_ID, false)
	await step_ticks(1)
	assert_near(_sun(lv).directional_shadow_max_distance, 60.0, 0.001, "--graphics=low applies low")
	var grid := GridContainer.new()
	world.add_child(grid)
	var row := SettingsPages.graphics_row(grid)
	assert_true(row.disabled, "the settings row is disabled while the flag rules")
	assert_eq(row.get_item_text(row.selected), "Low", "and shows the preset in effect")
	Settings.graphics_override = ""
	assert_eq(Settings.graphics_lock_reason(), "", "no flag: the setting decides")
	var free_row := SettingsPages.graphics_row(grid)
	assert_false(free_row.disabled, "the row is enabled without the flag")
	assert_eq(free_row.item_count, 2, "Low and Medium")
	assert_eq(free_row.get_item_text(free_row.selected), "Medium", "showing the saved setting")
	free_row.item_selected.emit(0)
	assert_eq(str(Settings.get_value("graphics_quality")), "low", "choosing Low changes the setting")
	assert_near(_sun(lv).directional_shadow_max_distance, 60.0, 0.001, "and the level follows")
	grid.queue_free()


func test_the_web_build_runs_low_with_nearer_ai_tier_1() -> void:
	Settings.values["graphics_quality"] = "medium"
	LevelRoot.force_web_for_tests = true
	var lv := _level()
	await step_ticks(1)
	assert_true(LevelRoot.is_web(), "forced web")
	assert_eq(lv.graphics_quality(), "low", "the web overrides force low over a medium setting")
	assert_near(_sun(lv).directional_shadow_max_distance, 60.0, 0.001, "web: shadows to 60 m")
	assert_near(_tree(lv).visibility_range_end, 160.0, 0.001, "web: scenery to 160 m")
	assert_eq(int(get_viewport().msaa_3d), int(Viewport.MSAA_DISABLED), "web: no MSAA")
	assert_near(lv.director().near_m, 30.0, 0.001, "web: AI tier 1 from 30 m")
	assert_near(lv.director().mid_m, 90.0, 0.001, "tier 2 still from 90 m")
	assert_near(float(lv.applied_graphics.get("ai_tier1_m", 0.0)), 30.0, 0.001, "reported")
	assert_true(bool(lv.applied_graphics.get("web", false)), "and marked as the web preset")
	assert_eq(lv.director().lod_tier_for(Vector3(35, 0, 0), Vector3.ZERO, false), 1, "35 m away: tier 1 on the web")
	# The desktop setting does not move the web's preset.
	Settings.set_value("graphics_quality", "medium", false)
	assert_near(_sun(lv).directional_shadow_max_distance, 60.0, 0.001, "still low after a desktop setting change")
	# Play 1: the web's own setting does - the player may choose Medium in the browser, and Low again.
	Settings.set_value(Settings.GRAPHICS_WEB_KEY, "medium", false)
	assert_eq(lv.graphics_quality(), "medium", "the web's choice decides")
	assert_near(_sun(lv).directional_shadow_max_distance, 120.0, 0.001, "web medium: shadows to 120 m")
	assert_eq(int(get_viewport().msaa_3d), int(Viewport.MSAA_2X), "web medium: 2x MSAA")
	assert_near(lv.director().near_m, 30.0, 0.001, "the web's AI tier 1 stays")
	Settings.set_value(Settings.GRAPHICS_WEB_KEY, "low", false)
	assert_near(_sun(lv).directional_shadow_max_distance, 60.0, 0.001, "and back to low")
	Settings.set_value(Settings.GRAPHICS_WEB_KEY, "", false)
	# Without the forced flag the same record gives the desktop distances.
	LevelRoot.force_web_for_tests = false
	var desk := _level()
	await step_ticks(1)
	assert_near(desk.director().near_m, 40.0, 0.001, "desktop: tier 1 from 40 m")
	assert_eq(desk.director().lod_tier_for(Vector3(35, 0, 0), Vector3.ZERO, false), 0, "35 m away: tier 0 on desktop")


func test_level_records_carry_the_presets() -> void:
	# P17b (FOLLOWUPS, draw calls): the stress arena's low preset has no sun shadows (shadow distance 0; two splits
	# to 120 m doubled every view's draw calls); the director test level keeps the plan's 60 m, so the positive path
	# stays covered. Look 6: the Valley's low has them back, one split to 50 m (at least three of the giant's camera
	# distances): about a third more draw calls a view, measured; its medium names its two splits and the same arms.
	# Its 3D view renders at most 1.5 megapixels on the web at low, 2.3 at medium (max_3d_mp).
	var low_shadows := {"level.valley": {"shadow_distance_m": 50.0, "shadow_splits": 1.0, "shadow_arms": 3.0, "max_3d_mp": 1.5},
		"level.director_test": {"shadow_distance_m": 60.0}, "level.stress_arena": {"shadow_distance_m": 0.0}}
	var medium_shadows := {"level.valley": {"shadow_distance_m": 120.0, "shadow_splits": 2.0, "shadow_arms": 3.0,
		"max_3d_mp": 2.3},
		"level.director_test": {"shadow_distance_m": 120.0}, "level.stress_arena": {"shadow_distance_m": 120.0}}
	for id: String in ["level.valley", "level.director_test", "level.stress_arena"]:
		var rec := GameData.get_record(id)
		if id == "level.stress_arena" and rec.is_empty():
			continue   # the stress arena's record arrives with its scene
		assert_eq(str(rec.get("type", "")), "level", "%s exists" % id)
		var render: Dictionary = rec.get("render", {})
		var low := {"msaa": 0.0, "scenery_visibility_end_m": 160.0}
		low.merge(low_shadows[id])
		var medium := {"msaa": 2.0, "scenery_visibility_end_m": 220.0}
		medium.merge(medium_shadows[id])
		assert_eq(_numbers(render.get("low", {})), _numbers(low), "%s: the low preset (plan §5.4; P17b; look 6)" % id)
		assert_eq(_numbers(render.get("medium", {})), _numbers(medium), "%s: the medium preset" % id)
		var web: Dictionary = rec.get("web_overrides", {})
		assert_eq(str(web.get("quality", "")), "low", "%s: the web build runs low" % id)
		assert_near(float(web.get("ai_tier1_m", 0.0)), 30.0, 0.001, "%s: web AI tier 1 from 30 m" % id)
	# shadow_distance_m 0 switches the sun's shadows off; a positive distance switches them back on.
	var lv := _level(LEVEL_ID, false)
	await step_ticks(1)
	var patch := {"render": {"low": {"shadow_distance_m": 0}}}
	TestFixtures.record_override(LEVEL_ID, patch)
	Settings.set_value("graphics_quality", "low", false)
	assert_false(_sun(lv).shadow_enabled, "low with shadow distance 0: no sun shadows")
	assert_near(float(lv.applied_graphics.get("shadow_distance_m", -1.0)), 0.0, 0.001, "reported as 0")
	Settings.set_value("graphics_quality", "medium", false)
	assert_true(_sun(lv).shadow_enabled, "medium: the shadows are back")
	assert_near(_sun(lv).directional_shadow_max_distance, 120.0, 0.001, "to 120 m")
	var unlit := _level(LEVEL_ID, false, false)
	await step_ticks(1)
	assert_false(_sun(unlit).shadow_enabled, "a sun built without shadows never gets them")
	assert_near(_sun(unlit).directional_shadow_max_distance, 120.0, 0.001, "though its distance follows the preset")
	# A level without a record (or without presets) applies nothing and does not fail.
	var bare := _level("level.no_such_level", false)
	await step_ticks(1)
	assert_near(_sun(bare).directional_shadow_max_distance, 90.0, 0.001, "no record: the scene's own shadow distance")
	assert_false(bare.applied_graphics.has("msaa"), "no MSAA change without a preset")


## Look 6: shadow_splits picks the sun's splits (the scene's own without it); shadow_arms makes the shadows reach at
## least that many of the giant's camera distances, and the reach follows his growth stage (set_profile, as a growth
## or a restored save does) without a new preset.
func test_shadow_splits_and_the_reach_that_follows_the_giant() -> void:
	var lv := _level(LEVEL_ID, false)
	_sun(lv).directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	await step_ticks(1)
	TestFixtures.record_override(LEVEL_ID, {"render": {
		"low": {"shadow_distance_m": 50, "shadow_splits": 1, "shadow_arms": 3},
		"medium": {"shadow_distance_m": 120, "shadow_splits": 2}}})
	Settings.set_value("graphics_quality", "low", false)
	assert_eq(_sun(lv).directional_shadow_mode, DirectionalLight3D.SHADOW_ORTHOGONAL, "low: one split")
	assert_near(_sun(lv).directional_shadow_max_distance, 50.0, 0.001, "no giant: the preset's 50 m")
	assert_eq(int(lv.applied_graphics.get("shadow_splits", 0)), 1, "reported")
	var giant := spawn_player(Vector3(0, 0, 0))
	var grown: Dictionary = GameData.get_record("growth.06")
	var arm := float(grown.get("camera_distance_m", 0.0))
	assert_true(arm * 3.0 > 50.0, "stage 6's camera (%.1f m) reaches past 50 m at three arms" % arm)
	await step_ticks(2)
	var small := float(giant.profile.get("camera_distance_m", 0.0))
	assert_near(_sun(lv).directional_shadow_max_distance, maxf(50.0, small * 3.0), 0.001, "the first stage: 50 m")
	giant.set_profile(grown)
	await step_ticks(2)
	assert_near(_sun(lv).directional_shadow_max_distance, arm * 3.0, 0.001, "grown: three camera distances")
	assert_near(float(lv.applied_graphics.get("shadow_reach_m", 0.0)), arm * 3.0, 0.001, "reported")
	Settings.set_value("graphics_quality", "medium", false)
	assert_eq(_sun(lv).directional_shadow_mode, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "medium: two splits")
	assert_near(_sun(lv).directional_shadow_max_distance, 120.0, 0.001, "no arms on medium here: its 120 m")
	TestFixtures.record_override(LEVEL_ID, {"render": {"low": {"shadow_splits": null, "shadow_arms": null}}})
	Settings.set_value("graphics_quality", "low", false)
	assert_eq(_sun(lv).directional_shadow_mode, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"no shadow_splits: the scene's own mode back")
	assert_near(_sun(lv).directional_shadow_max_distance, 50.0, 0.001, "no shadow_arms: the preset's 50 m again")


## Look 6: on the web the canvas is drawn at the screen's devicePixelRatio; a preset's max_3d_mp caps the 3D view's
## megapixels with the viewport's 3D scale (the UI keeps the canvas), follows the view's size and is put back when the
## level leaves; a native window keeps 1.0 below NATIVE_MAX_3D_MP.
func test_the_web_caps_the_3d_resolution_and_follows_the_canvas() -> void:
	assert_near(LevelRoot.scale_3d_for(Vector2i(1280, 720), 1.5), 1.0, 0.0001, "1,280 x 720 fits 1.5 megapixels")
	assert_near(LevelRoot.scale_3d_for(Vector2i(2560, 1440), 1.5), 0.63, 0.0001, "devicePixelRatio 2: 0.63")
	assert_near(LevelRoot.scale_3d_for(Vector2i(2560, 1440), 2.3), 0.78, 0.0001, "medium's 2.3 megapixels: 0.78")
	assert_near(LevelRoot.scale_3d_for(Vector2i(1920, 1080), 1.5), 0.85, 0.0001, "devicePixelRatio 1.5 (1,920 x 1,080)")
	assert_near(LevelRoot.scale_3d_for(Vector2i(7680, 4320), 1.5), LevelRoot.MIN_3D_SCALE, 0.0001, "never under the floor")
	assert_near(LevelRoot.scale_3d_for(Vector2i(2560, 1440), 0.0), 1.0, 0.0001, "no cap: 1.0")
	for size: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(3000, 2000)]:
		var s3 := LevelRoot.scale_3d_for(size, 1.5)
		assert_true(float(size.x) * s3 * float(size.y) * s3 <= 1.5e6 + 1.0, "%s at %.2f stays within the cap" % [size, s3])
	assert_near(LevelRoot.scale_3d_for(Vector2i(2560, 1440), LevelRoot.NATIVE_MAX_3D_MP), 1.0, 0.0001,
		"a native 2,560 x 1,440 window keeps 1.0")
	TestFixtures.record_override(LEVEL_ID, {"render": {"low": {"max_3d_mp": 1.5}, "medium": {"max_3d_mp": 2.3}}})
	LevelRoot.force_web_for_tests = true
	Settings.values[Settings.GRAPHICS_WEB_KEY] = ""
	var sv := SubViewport.new()
	sv.size = Vector2i(2560, 1440)
	sv.scaling_3d_scale = 1.0
	world.add_child(sv)
	var lv := LevelRoot.new()
	lv.level_id = LEVEL_ID
	sv.add_child(lv)
	await step_ticks(1)
	assert_eq(lv.graphics_quality(), "low", "the web runs low")
	assert_near(sv.scaling_3d_scale, 0.63, 0.0001, "a 2,560 x 1,440 canvas: the 3D view at 0.63 (1.6 x 0.9 thousand)")
	assert_near(float(lv.applied_graphics.get("scale_3d", 0.0)), 0.63, 0.0001, "reported")
	sv.size = Vector2i(1280, 720)
	await step_ticks(1)
	assert_near(sv.scaling_3d_scale, 1.0, 0.0001, "the canvas back to 1,280 x 720 (devicePixelRatio 1): full resolution")
	sv.size = Vector2i(1920, 1080)
	await step_ticks(1)
	assert_near(sv.scaling_3d_scale, 0.85, 0.0001, "devicePixelRatio 1.5: 0.85")
	Settings.values[Settings.GRAPHICS_WEB_KEY] = "medium"
	lv.apply_graphics()
	assert_near(sv.scaling_3d_scale, 1.0, 0.0001, "medium's 2.3 megapixels hold 1,920 x 1,080 whole")
	sv.size = Vector2i(2560, 1440)
	await step_ticks(1)
	assert_near(sv.scaling_3d_scale, 0.78, 0.0001, "and 0.78 of 2,560 x 1,440")
	LevelRoot.force_web_for_tests = false
	lv.apply_graphics()
	assert_near(sv.scaling_3d_scale, 1.0, 0.0001, "native: 1.0 below 8.3 megapixels")
	LevelRoot.force_web_for_tests = true
	Settings.values[Settings.GRAPHICS_WEB_KEY] = ""
	lv.apply_graphics()
	assert_near(sv.scaling_3d_scale, 0.63, 0.0001, "web low again")
	sv.remove_child(lv)
	lv.free()
	assert_near(sv.scaling_3d_scale, 1.0, 0.0001, "the level gone: the viewport's own scale back")
	sv.size = Vector2i(2560, 1440)
	await step_ticks(1)
	assert_near(sv.scaling_3d_scale, 1.0, 0.0001, "and no longer followed")
	sv.queue_free()


## Look 6, after the stills: a weapon in a hand casts no shadow (carried on the giant's shoulder its shadow smudged his
## back at the sun's shadow resolution); a rack's weapon keeps its own. The sky that lights the sun's shadows is a
## greyer blue, and the Valley's stone is the open world's (its blue-grey went violet in the shade).
func test_held_weapons_cast_no_shadow_and_the_shade_is_grey() -> void:
	const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	const ON := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for id: String in ["weapon.club", "weapon.club_titan", "weapon.hammer_reinforced", "weapon.sword", "weapon.axe",
			"weapon.tree_pine", "weapon.tree_oak", "weapon.fists"]:
		var rec: Dictionary = GameData.get_record(id)
		assert_false(rec.is_empty(), "%s exists" % id)
		var held := WeaponVisuals.build(rec)
		var racked := WeaponVisuals.build(rec, true)
		var parts := held.find_children("*", "GeometryInstance3D", true, false)
		assert_true(parts.size() > 0, "%s has parts" % id)
		for g: GeometryInstance3D in parts:
			assert_eq(g.cast_shadow, OFF, "%s in a hand: %s casts no shadow" % [id, g.name])
		for g: GeometryInstance3D in racked.find_children("*", "GeometryInstance3D", true, false):
			assert_eq(g.cast_shadow, ON, "%s on a rack: %s keeps its shadow" % [id, g.name])
		held.free()
		racked.free()
	for warm: float in [0.0, 0.3]:
		var top := (LevelLight.sky_for(Color(0.56, 0.64, 0.74), warm).sky_material as ProceduralSkyMaterial).sky_top_color
		assert_true(top.b / top.r <= 1.85 and top.b / top.r >= 1.1, "sky_warm %.1f: the sky's top a blue (%s)" % [warm, top])
		if warm == 0.3:
			assert_true(top.b / top.r <= 1.35, "at the presets' 0.3 a greyer blue: blue / red %.2f" % (top.b / top.r))
	for m: String in ["stone", "stone_dark"]:
		var kit: Color = SceneKit.MATERIALS[m][0]
		assert_true(kit.is_equal_approx(WorldLayout.PALETTE[m]), "%s: the Valley's kit is the world's (%s)" % [m, kit])
		assert_true(kit.b <= kit.r, "%s: no blue in the stone" % m)


func test_the_presets_light_block_sets_the_daylight_and_comes_back_off() -> void:
	# look step 1: the Valley's and the open world's presets carry a `light` block (LevelLight): the sky lights the
	# scene, filmic tone mapping, a warmer and stronger sun; never glow on low (an extra pass). A preset without it
	# gives the scene's own light back, and applying twice gives the same result.
	for id: String in ["level.valley", "level.world"]:
		var render: Dictionary = GameData.get_record(id).get("render", {})
		for q: String in ["low", "medium"]:
			var light: Variant = (render.get(q, {}) as Dictionary).get("light", null)
			assert_eq(typeof(light), TYPE_DICTIONARY, "%s %s: a light block" % [id, q])
			if typeof(light) == TYPE_DICTIONARY:
				assert_eq(str(light.get("tonemap", "")), "filmic", "%s %s: filmic" % [id, q])
				if q == "low":
					assert_near(float(light.get("glow", 0.0)), 0.0, 0.0001, "%s low: no glow" % id)
	var env := Environment.new()
	env.ambient_light_energy = 0.6
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.0
	var light := {"ambient": 0.8, "sun": 1.25, "tonemap": "filmic", "exposure": 0.95, "saturation": 1.2}
	var out := LevelLight.apply(env, sun, light)
	LevelLight.apply(env, sun, light)
	assert_eq(env.tonemap_mode, Environment.TONE_MAPPER_FILMIC, "filmic")
	assert_eq(env.ambient_light_source, Environment.AMBIENT_SOURCE_SKY, "the sky lights the scene")
	assert_true(env.sky != null, "a sky")
	assert_eq(env.background_mode, Environment.BG_CLEAR_COLOR, "the background stays a flat colour (no sky pass)")
	assert_near(env.ambient_light_energy, 0.8, 0.0001, "ambient")
	assert_near(sun.light_energy, 1.25, 0.0001, "the sun times the scene's own, not compounded")
	assert_false(env.glow_enabled, "no glow asked: none")
	assert_true(bool(out.get("sky", false)), "reported")
	LevelLight.apply(env, sun, {})
	assert_eq(env.tonemap_mode, Environment.TONE_MAPPER_LINEAR, "no block: the scene's own tone mapping")
	assert_near(env.ambient_light_energy, 0.6, 0.0001, "and ambient")
	assert_near(sun.light_energy, 1.0, 0.0001, "and sun")
	sun.free()


## Look 6: the light block's haze - fog_m [from, to] in place of the level's depth fog distances, fog_curve and
## fog_sun_scatter - and the level's own back without them; the Valley's and the world's presets carry it.
func test_the_light_blocks_haze_and_its_way_back() -> void:
	for id: String in ["level.valley", "level.world"]:
		var render: Dictionary = GameData.get_record(id).get("render", {})
		for q: String in ["low", "medium"]:
			var light: Dictionary = (render.get(q, {}) as Dictionary).get("light", {})
			var fog_m: Variant = light.get("fog_m")
			assert_true(typeof(fog_m) == TYPE_ARRAY and (fog_m as Array).size() == 2 and float(fog_m[0]) < float(fog_m[1]),
				"%s %s: a haze from near to far" % [id, q])
	var env := Environment.new()
	env.fog_depth_begin = 120.0
	env.fog_depth_end = 300.0
	env.fog_depth_curve = 1.0
	env.fog_sun_scatter = 0.0
	var light := {"ambient": 0.85, "sun": 1.35, "tonemap": "filmic", "fog_m": [25, 400], "fog_curve": 0.9,
		"fog_sun_scatter": 0.2}
	var out := LevelLight.apply(env, null, light)
	LevelLight.apply(env, null, light)
	assert_near(env.fog_depth_begin, 25.0, 0.0001, "the haze from 25 m")
	assert_near(env.fog_depth_end, 400.0, 0.0001, "to 400 m")
	assert_near(env.fog_depth_curve, 0.9, 0.0001, "its curve")
	assert_near(env.fog_sun_scatter, 0.2, 0.0001, "its sun scatter")
	assert_eq(out.get("fog_m", []), [25.0, 400.0], "reported")
	LevelLight.apply(env, null, {"ambient": 0.85, "tonemap": "filmic"})
	assert_near(env.fog_depth_begin, 120.0, 0.0001, "a block without fog_m: the level's own distances")
	assert_near(env.fog_depth_end, 300.0, 0.0001, "both")
	assert_near(env.fog_depth_curve, 1.0, 0.0001, "and curve")
	LevelLight.apply(env, null, light)
	LevelLight.apply(env, null, {})
	assert_near(env.fog_depth_begin, 120.0, 0.0001, "no block: the level's own fog")
	assert_near(env.fog_sun_scatter, 0.0, 0.0001, "and no scatter")


## DESK1: the desktop build (feature tag desktop_full: Forward+) lays a preset's `desktop` block over it - its light
## key by key, the rest whole - and drops the block on the web's renderer; apply_full sets the ambient occlusion,
## indirect light and the sun's shadow bias, and every level's low and medium presets carry such a block.
func test_the_desktop_block_is_laid_over_the_preset_on_forward_plus_only() -> void:
	var preset := {"shadow_distance_m": 120, "light": {"ambient": 0.85, "sun": 1.35, "exposure": 1.0},
		"desktop": {"light": {"sun": 2.0, "exposure": 1.15}, "ssao": 1.0, "sun_bias": 0.2}}
	var web := LevelRoot.desktop_preset(preset, false)
	assert_false(web.has("desktop"), "the web drops the block")
	assert_false(web.has("ssao"), "and none of it is laid on")
	assert_near(float(web.light.sun), 1.35, 0.0001, "the web's sun as the preset's")
	var desk := LevelRoot.desktop_preset(preset, true)
	assert_false(desk.has("desktop"), "the desktop drops the block too, once laid on")
	assert_near(float(desk.light.sun), 2.0, 0.0001, "the desktop's sun from the block")
	assert_near(float(desk.light.exposure), 1.15, 0.0001, "its exposure")
	assert_near(float(desk.light.ambient), 0.85, 0.0001, "a light key the block leaves out stays the preset's")
	assert_near(float(desk.ssao), 1.0, 0.0001, "the block's own keys laid on")
	assert_eq(int(desk.shadow_distance_m), 120, "the preset's other keys kept")
	assert_near(float((preset.light as Dictionary).sun), 1.35, 0.0001, "the record itself is not changed")
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	var out := LevelLight.apply_full(env, sun, desk)
	assert_true(env.ssao_enabled, "ambient occlusion on")
	assert_near(env.ssao_intensity, 1.0, 0.0001, "at the block's strength")
	assert_false(env.ssil_enabled, "no indirect light without ssil")
	assert_near(sun.shadow_bias, 0.2, 0.0001, "the sun's shadow bias")
	assert_eq(out.get("ssao"), 1.0, "reported")
	LevelLight.apply_full(env, sun, {})
	assert_false(env.ssao_enabled, "a preset without it: off again")
	sun.free()
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "gl_compatibility",
		"the editor, the tests and the web stay on the compatibility renderer")
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://project.godot"), OK, "project.godot read")
	assert_eq(cfg.get_value("rendering", "renderer/rendering_method.desktop_full", ""), "forward_plus",
		"the desktop_full tag picks Forward+")
	var presets := ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK, "export_presets.cfg read")
	for sec in presets.get_sections():
		if not sec.contains(".options") and str(presets.get_value(sec, "platform", "")) in ["Windows Desktop", "Linux"]:
			assert_true(str(presets.get_value(sec, "custom_features", "")).contains("desktop_full"),
				"%s exports with the desktop_full tag" % presets.get_value(sec, "name"))
		elif not sec.contains(".options") and str(presets.get_value(sec, "platform", "")) == "Web":
			assert_false(str(presets.get_value(sec, "custom_features", "")).contains("desktop_full"),
				"%s does not" % presets.get_value(sec, "name"))
	for path in ["res://data/world/level_world.json", "res://data/world/level_valley.json"]:
		var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for q in ["low", "medium"]:
			var p: Dictionary = ((rec.get("render", {}) as Dictionary).get(q, {})) as Dictionary
			assert_true(p.get("desktop", null) is Dictionary, "%s %s carries a desktop block" % [path.get_file(), q])


## DESK1: a vertex colour is authored as a screen (sRGB) colour; Forward+ lights in linear space, so a shader that
## reads COLOR as a colour converts it there (desk_vc, unchanged on the web) and a material made in code that takes
## its albedo from the vertex colours says they are sRGB (Godot converts them on Forward+ only). Without it the
## desktop's ground came out pale cream.
func test_vertex_colours_are_read_as_screen_colours() -> void:
	for f in ["frost_ground", "skyline", "landmark", "castle_stone", "person", "person_crowd", "ice_plate", "stone_plate",
			"storm_plate"]:
		var src := FileAccess.get_file_as_string("res://assets/shaders/%s.gdshader" % f)
		assert_true(src.contains("desk_vc(COLOR.rgb, OUTPUT_IS_SRGB)"), "%s converts its vertex colour" % f)
	for d in ["res://scripts/presentation", "res://scripts/world", "res://scripts/world/jack"]:
		for file in DirAccess.get_files_at(d):
			if not file.ends_with(".gd"):
				continue
			var src := FileAccess.get_file_as_string(d.path_join(file))
			assert_true(src.count("vertex_color_is_srgb = true") >= src.count("vertex_color_use_as_albedo = true"),
				"%s: every vertex-coloured material says its colours are sRGB" % file)


## DESK2: the desktop's Display settings (DisplaySettings): saved values are checked like every setting, the 3D
## resolution scales the level's 3D view (not on the Web), the shadow size follows Shadow detail, and the settings page
## shows a Display section of six rows on the desktop.
func test_the_display_settings_scale_the_3d_view_and_are_on_the_page() -> void:
	var saved := {}
	for k in ["render_scale", "shadow_detail", "ambient_occlusion", "max_fps", "window_mode", "vsync"]:
		saved[k] = Settings.values.get(k)
	assert_eq(DisplaySettings.fps_limit("60"), 60, "a limit of 60")
	assert_eq(DisplaySettings.fps_limit("0"), 0, "none")
	assert_eq(DisplaySettings.fps_limit("75"), 0, "an unknown value: none")
	Settings._merge({"max_fps": "75", "window_mode": "huge", "render_scale": 0.1, "shadow_detail": "normal"})
	assert_eq(Settings.get_value("max_fps"), saved.max_fps, "a saved limit not offered is ignored")
	assert_eq(Settings.get_value("window_mode"), saved.window_mode, "so is an unknown window mode")
	assert_near(float(Settings.get_value("render_scale")), 0.5, 0.0001, "a scale under 0.5 is held at 0.5")
	assert_eq(DisplaySettings.shadow_size(), 2048, "Shadow detail normal: 2048 px")
	Settings.values["shadow_detail"] = "high"
	assert_eq(DisplaySettings.shadow_size(), 4096, "high: 4096 px")
	var sv := SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.scaling_3d_scale = 1.0
	world.add_child(sv)
	var lv := LevelRoot.new()
	lv.level_id = LEVEL_ID
	sv.add_child(lv)
	await step_ticks(1)
	Settings.set_value("render_scale", 0.75, false)
	await step_ticks(1)
	assert_near(sv.scaling_3d_scale, 0.75, 0.0001, "the 3D view at the chosen 75 %")
	Settings.set_value("render_scale", 1.0, false)
	await step_ticks(1)
	assert_near(sv.scaling_3d_scale, 1.0, 0.0001, "and back at 100 %")
	LevelRoot.force_web_for_tests = true
	Settings.set_value("render_scale", 0.5, false)
	await step_ticks(1)
	assert_near(sv.scaling_3d_scale, 1.0, 0.0001, "the Web ignores it (its own cap rules)")
	LevelRoot.force_web_for_tests = false
	var pages := SettingsPages.new()
	var page := pages.build_settings()
	add_child(page)
	var labels: Array[String] = []
	# GUIDE1: the Display section is on the Advanced sub-page
	var grid: Node = page.get_node("Advanced").get_child(0)
	for c in grid.get_children():
		if c is Label:
			labels.append((c as Label).text)
	var at := labels.find("Display")
	assert_true(at > 0, "a Display section on the desktop")
	if at > 0:
		assert_eq(labels[at + 1], "Window", "first the window")
		assert_eq(labels[at + 6].begins_with("Ambient occlusion"), true, "last ambient occlusion (six rows)")
		assert_eq(labels[at + 7], "Saving", "then the Saving section")
	page.queue_free()
	sv.queue_free()
	for k in saved:
		Settings.values[k] = saved[k]
