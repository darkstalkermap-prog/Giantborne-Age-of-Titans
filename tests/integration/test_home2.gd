extends IntegrationSuite
## HOME2 (docs/systems/HOME2.md): the giant's home made a hall worth coming home to.
##   * the trophy display: every slain titan's trophy large over a tall plinth with a gilt top, in the gods' light,
##     its plaque naming the titan and the trophy; a titan still to hunt shows his trophy's dim silhouette and "?";
##     the hall's trophies and fire still (no per-frame work) while he is away;
##   * coming home turns the light to the golden evening (HomeLook) and shows the sea of clouds (HomeSky); going back
##     down puts the level's light back exactly; with the setting off the home keeps the day's light;
##   * a trophy he has not seen at home flares the first time he comes home, once; one put back flares as it is set;
##   * a save made at home wakes him at home (and the way down still leads where he came from); a save made down
##     below, a death's reload and an older save wake him at the respawn as before.

const FLOW := "res://scenes/test/flow_test_level.tscn"


## A level root as LevelRoot is to HomeLook: its WorldEnvironment (a sky) and its sun.
class LitLevel extends Node3D:
	var env := WorldEnvironment.new()
	var sun := DirectionalLight3D.new()

	func _init() -> void:
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_SKY
		env.environment.sky = Sky.new()
		env.environment.ambient_light_energy = 0.8
		env.environment.tonemap_exposure = 0.95
		sun.light_energy = 1.3
		sun.rotation = Vector3(-0.9, 0.6, 0.0)
		add_child(env)
		add_child(sun)

	func world_environment() -> WorldEnvironment:
		return env

	func sun_light() -> DirectionalLight3D:
		return sun


var _holder: Node3D = null
var level: Node3D = null
var player: GiantPlayer = null


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()


func after_each() -> void:
	for n: Node in [_holder, level]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_holder = null
	level = null
	player = null
	await get_tree().process_frame
	GameSession.expansion = ExpansionState.defaults()
	Settings.values.erase(HomeLook.SETTING)
	await super()


func _site() -> HomeSite:
	_holder = LitLevel.new()
	world.add_child(_holder)
	var b := BeanstalkSite.new()
	_holder.add_child(b)
	b.refresh(false)
	var h := HomeSite.new()
	_holder.add_child(h)
	return h


func _slay(titan: String) -> void:
	WorldState.set_flag("boss.%s.defeated" % titan, true)
	TitanTrophy.grant(GameSession.expansion.equipment, "titan." + titan)


func _flares(h: HomeSite) -> int:
	var n := 0
	for c: Node in h.hall.get_children():
		if c.name.begins_with("Flare") and not c.name.begins_with("FlareRing") and not c.is_queued_for_deletion():
			n += 1
	return n


## The largest size across of a trophy's meshes (m).
static func _span(holder: Node3D) -> float:
	var big := 0.0
	for c: Node in holder.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.name == "Halo" or mi.mesh == null:
			continue
		var box := mi.transform * mi.mesh.get_aabb()
		big = maxf(big, maxf(box.size.x, maxf(box.size.y, box.size.z)))
	return big


func test_the_hall_shows_its_trophies_large_and_the_ones_to_win_as_silhouettes() -> void:
	_slay("stoneback")
	_slay("frostbound")
	var h := _site()
	await step_ticks(2)
	var hall := h.hall
	assert_eq(hall.shown_count(), 2, "both trophies on their plinths")
	assert_eq(hall.ghost_count(), 8, "the eight still to hunt as silhouettes")
	assert_eq((hall.plinths[0].plaque as Label3D).text, "STONEBACK", "the titan's name")
	# (HOME3: the line under the name says he was slain and names the relic standing at the plinth's foot)
	assert_eq((hall.plinths[0].sub as Label3D).text, "%s\n%s" % [HomeHall.SLAIN, str(TitanTrophy.of("titan.stoneback").name)],
		"and his relic's")
	assert_eq(hall.relic_count(), 2, "both relics at their plinths' feet")
	assert_eq((hall.plinths[1].plaque as Label3D).text, "?", "a titan still to hunt: ?")
	assert_eq((hall.plinths[1].sub as Label3D).text, HomeHall.STILL_OUT, "still out there")
	assert_true(hall.plinths[1].trophy == null and hall.plinths[1].ghost != null, "his trophy's silhouette, not it")
	var ghost: Node3D = hall.plinths[1].ghost
	var dim := true
	for c: Node in ghost.get_children():
		if c is MeshInstance3D:
			var m := (c as MeshInstance3D).material_override as StandardMaterial3D
			dim = dim and m != null and m.albedo_color.a < 1.0 and m.albedo_color.v < 0.7
	assert_true(dim, "the silhouette is dim and see-through")
	# large enough to read from a giant's eye: over 10 m across, standing over a plinth half his height
	var trophy: Node3D = hall.plinths[0].trophy
	assert_true(_span(trophy) >= 10.0, "the trophy is large (%.1f m)" % _span(trophy))
	assert_true(HomeHall.TOP_Y >= 19.0, "on a plinth 19 m tall")
	assert_true(trophy.position.y - (hall.plinths[0].at as Vector3).y > HomeHall.TOP_Y + 4.0, "floating over it")
	assert_true(hall.shafts.mesh != null, "the gods' light falls on the trophies shown")
	assert_true(hall.banners != null and hall.banners.mesh.get_surface_count() == 1, "the banners: one mesh")
	# a relic he wears leaves its plinth's foot (HOME3: the head stays); its silhouette does not come back
	assert_true(TitanTrophy.equip(GameSession.expansion.equipment, "titan.stoneback"), "worn")
	h.tick()
	assert_eq(hall.relic_count(), 1, "worn: off its plinth")
	assert_eq(hall.shown_count(), 2, "his head stays on it")
	assert_eq((hall.plinths[0].sub as Label3D).text, HomeHall.WORN, "the plaque says so")
	assert_true(hall.plinths[0].ghost == null, "no silhouette for a trophy won")
	# away from home nothing turns
	assert_false(hall.is_processing(), "the hall is still while he is away")
	assert_false(h.sky.visible, "the sea of clouds is not drawn while he is away")


func test_coming_home_lights_the_evening_and_flares_new_trophies_once() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	_slay("stoneback")
	var h := _site()
	await step_ticks(2)
	var lit := _holder as LitLevel
	var env := lit.env.environment
	var sky_before := env.sky
	var amb := env.ambient_light_energy
	var sun_before := lit.sun.global_transform.basis
	assert_false(h.home_view, "away: no home view")
	assert_eq(h.go_home(p), "", "home")
	assert_true(h.home_view and h.look.active, "home: the evening light")
	assert_true(h.sky.visible, "the sea of clouds below")
	assert_true(h.hall.is_processing(), "the trophies turn and the fire burns")
	assert_near(env.ambient_light_energy, amb * HomeLook.AMBIENT_SHARE, 1e-4, "the sky's fill lower, the shade reads")
	var shine := -lit.sun.global_transform.basis.z
	assert_near(rad_to_deg(asin(-shine.y)), HomeLook.SUN_ELEVATION_DEG, 0.5, "a low evening sun")
	assert_true(shine.x > 0.5, "shining in through his west gate down the hall")
	if not LevelLight.panorama_info(HomeLook.PANORAMA).is_empty():
		assert_true(env.sky != sky_before, "the evening sky")
	assert_true(QuestConditions.truthy(WorldState.flags.get(HomeSite.SEEN_PREFIX + "titan.stoneback")), "seen now")
	assert_eq(_flares(h), 1, "Stoneback's trophy flares as he first sees it")
	assert_eq(h.go_down(p), "", "back down")
	assert_false(h.home_view or h.look.active, "the home view is down")
	assert_true(env.sky == sky_before, "the day's sky back")
	assert_near(env.ambient_light_energy, amb, 1e-6, "its fill back")
	assert_true(lit.sun.global_transform.basis.is_equal_approx(sun_before), "the sun back where it was")
	assert_false(h.sky.visible, "no sea of clouds down here")
	assert_false(h.hall.is_processing(), "the hall still again")
	await get_tree().create_timer(HomeHall.FLARE_S + 0.4).timeout
	assert_eq(_flares(h), 0, "the flare is over")
	assert_eq(h.go_home(p), "", "home again")
	assert_eq(_flares(h), 0, "a trophy he has seen does not flare again")
	# worn and put back while he is home: it flares as it is set on its plinth
	assert_true(TitanTrophy.equip(GameSession.expansion.equipment, "titan.stoneback"), "worn")
	h.tick()
	assert_true(GiantHome.put_back(GameSession.expansion.equipment, "titan.stoneback"), "put back")
	h.tick()
	assert_eq(_flares(h), 1, "put back: it flares on its plinth")
	h.go_down(p)
	# with the setting off the home keeps the day's light
	Settings.values[HomeLook.SETTING] = false
	h.go_home(p)
	assert_false(h.look.active, "setting off: no evening")
	assert_true(env.sky == sky_before and is_equal_approx(env.ambient_light_energy, amb), "the day's light kept")
	assert_true(h.sky.visible, "the clouds below are still his view")
	h.go_down(p)


# --------------------------------------------------------------------------- a save made at home

## The flow test level with the beanstalk's site and the home in it (as the world level has them), then
## GameSession.on_level_ready, as main.gd does after a (re)load.
func _load_level() -> void:
	level = (load(FLOW) as PackedScene).instantiate() as Node3D
	var b := BeanstalkSite.new()
	b.name = "BeanstalkSite"
	level.add_child(b)
	level.add_child(HomeSite.new())
	world.add_child(level)
	player = level.get_node("Player") as GiantPlayer
	player.router.use_injection = true
	GameSession.on_level_ready(level, player)


func _reload(reason: String) -> void:
	GameSession.reload_checkpoint(reason)
	level.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_load_level()
	await step_ticks(2)


func test_a_save_made_at_home_wakes_him_at_home() -> void:
	GameSession.test_checkpoints = true
	_load_level()
	await step_ticks(2)
	_slay("stoneback")
	var h := HomeSite.instance
	h.tick()
	await TestWait.until(self, func() -> bool: return player.is_on_floor(), 60)
	var from := player.global_position
	assert_eq(h.go_home(player), "", "home")
	await step_ticks(2)
	var taken: Dictionary = GameSession.take_checkpoint("test")
	assert_true(bool(taken.ok), "saved at home")
	var cp: Dictionary = GameSession.checkpoint_doc.checkpoint
	assert_true(bool(cp.get("home", false)), "the save says he was home")
	var back: Array = cp.get("home_return", [])
	assert_eq(back.size(), 4, "and where the way down leads")
	assert_true(Vector3(float(back[0]), float(back[1]), float(back[2])).distance_to(from) < 0.5, "where he came from")
	assert_true(SaveSlots.validate(GameSession.checkpoint_doc).is_empty(), "a valid save")
	await _reload("debug")
	h = HomeSite.instance
	assert_true(h.at_home(player), "the load wakes him at home (%s)" % player.global_position)
	assert_true(h.home_view, "in the evening light")
	assert_eq(h.go_down(player), "", "and he goes back down")
	assert_true(player.global_position.distance_to(from) < 1.0, "to where he went home from (%s)" % player.global_position)
	# a save made down below wakes him down below
	await step_ticks(2)
	GameSession.take_checkpoint("test")
	assert_false(GameSession.checkpoint_doc.checkpoint.has("home"), "saved down below: no note")
	await _reload("debug")
	assert_false(HomeSite.instance.at_home(player), "down below he wakes down below")
	# a death's reload of a save made at home wakes him at the respawn, not at home
	assert_eq(HomeSite.instance.go_home(player), "", "home again")
	await step_ticks(2)
	GameSession.take_checkpoint("test")
	await _reload("death")
	assert_false(HomeSite.instance.at_home(player), "a death's reload wakes at the respawn")


func test_an_older_save_without_the_note_wakes_at_its_respawn() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	_slay("stoneback")
	var h := _site()
	await step_ticks(2)
	var doc := {"checkpoint": {"respawn": "world.cp.somewhere", "reason": "rest"}}
	assert_false(HomeSite.wake_at_home(p, doc), "no note: no wake at home")
	assert_false(h.at_home(p), "he stays where the respawn put him")
	doc.checkpoint["home"] = true
	assert_true(HomeSite.wake_at_home(p, doc), "with the note")
	assert_true(h.at_home(p), "home")
	assert_false(h.has_return, "no return kept: the way down leads to his respawn")
	WorldState.set_flag(GiantHome.FLAG_GIVEN, false)
	h.go_down(p)
	assert_false(HomeSite.wake_at_home(p, doc), "no home given: no wake there")
