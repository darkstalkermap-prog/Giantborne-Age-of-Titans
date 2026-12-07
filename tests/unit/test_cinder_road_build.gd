extends TestSuite
## CinderRoad's build on ground that loads late: its scorch discs, fires and ruins wait for the chunk that holds
## them (the chunk-loaded listener stays until all of them stand), and a retry never adds a spot's disc twice (the
## disc pool has one slot per spot, so a duplicate left the later spots with no slot and no scorch).


## A road whose ground east of `hole_x` is not loaded yet (NaN, as WorldRoot.height_at off the loaded chunks).
class GapRoad extends CinderRoad:
	var hole_x := 50.0

	func _ground(p: Vector2) -> float:
		return NAN if p.x >= hole_x else 0.0


func _road() -> GapRoad:
	var road := GapRoad.new()
	road.road_id = "test.cinder"
	road.points = PackedVector2Array([Vector2(-60, 0), Vector2(-10, 0)])
	road.spots = [[-20.0, 0.0, 5.0], [100.0, 0.0, 5.0]]
	road.fires = 4
	add_child(road)
	# (headless draws nothing: give it its fire layer and build by hand, as _ready does where it draws)
	road.fx = CinderFx.new(road.fires, road.spots.size())
	road.add_child(road.fx)
	return road


func test_a_late_spot_waits_and_is_scorched_once() -> void:
	var road := _road()
	road._build()
	assert_true(road.quads > 0, "the ribbon stands on its loaded ground")
	assert_eq(road.flames_lit, 0, "a spot off the loaded ground: no fires yet")
	assert_true(Events.world_chunk_loaded.is_connected(road._on_chunk_loaded), "it waits for that ground")
	road._on_chunk_loaded("c0_0_0")
	road._on_chunk_loaded("c0_0_0")
	assert_true(Events.world_chunk_loaded.is_connected(road._on_chunk_loaded), "still waiting")
	road.hole_x = 1e9
	road._on_chunk_loaded("c1_0_0")
	assert_eq(road.flames_lit, 4, "the fires lit once the ground is there")
	assert_eq(road._discs.size(), 2, "one disc per spot, however many retries")
	for d: Array in road._discs:
		assert_true(d.size() > 4 and int(d[4]) >= 0, "each spot's disc has its slot")
	assert_false(Events.world_chunk_loaded.is_connected(road._on_chunk_loaded), "done: no longer waiting")
	road.free()


func test_a_late_ruin_is_built_when_its_ground_loads() -> void:
	var road := _road()
	road.spots = [[-20.0, 0.0, 5.0]]
	road.ruins = [[100.0, 0.0, 0.0, 6.0, 5.0]]
	road._build()
	assert_eq(road.flames_lit, 4, "the fires on loaded ground")
	assert_true(road.ruin_mesh == null, "the ruin off the loaded ground: not yet")
	assert_true(Events.world_chunk_loaded.is_connected(road._on_chunk_loaded), "it waits for the ruin's ground")
	road.hole_x = 1e9
	road._on_chunk_loaded("c1_0_0")
	assert_true(road.ruin_mesh != null, "the ruin built once its ground is there")
	assert_false(Events.world_chunk_loaded.is_connected(road._on_chunk_loaded), "done: no longer waiting")
	road.free()
