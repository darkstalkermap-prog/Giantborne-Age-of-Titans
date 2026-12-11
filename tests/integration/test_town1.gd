extends TestSuite
## TOWN1 (docs/systems/TOWN1.md): the towns' houses come from one kit (tools/world/kinds/_town_kit.gd), a town's
## everyday life is a "town_life" element merged into its chunk's structures mesh, and the chimneys smoke from one
## particle system a town (ChimneySmoke, Settings "chimney_smoke", on by default).
##   * a cottage is the same for the same seed, its walls and roofs are flat-shaded, its chimney stands above its
##     ridge and the smoke comes from the chimney's top;
##   * every item style of the kit has parts, and the solid ones stop the feet;
##   * the five towns have their life, and nothing solid of it stands on a road or in a house;
##   * the built chunks and Thornwick carry their smoke, and Thornwick's houses are one merged mesh.
## Data and scenes only (the default tier).

const TK := preload("res://tools/world/kinds/_town_kit.gd")
const TOWN_LIFE := preload("res://tools/world/kinds/town_life.gd")
const STYLES := ["well", "cart", "hay", "haystack", "woodpile", "washing", "garden", "stall", "lantern", "bench",
	"barrels", "cross", "beehives", "trough", "signpost", "rack", "boat", "net", "shields", "pen", "flowers",
	"banner", "sacks"]
## The towns with their life: the element's seed_key and its chunk's props parts with the smoke.
const TOWNS := {"millford": "res://scenes/world/chunks/c2_6_0.tscn", "brannock": "res://scenes/world/chunks/c4_5_0.tscn",
	"hollowmere": "res://scenes/world/chunks/c1_3_0.tscn", "skarn": "res://scenes/world/chunks/c5_1_0.tscn",
	"harrok": "res://scenes/world/chunks/c1_1_0.tscn"}
const VILLAGE := "res://scenes/world/valley/village.tscn"
const HOUSE_KINDS := ["breakable_site", "house", "hall", "longhouse", "stilt_hut"]


static func _max_y(parts: Array, shapes: Array) -> float:
	var top := -INF
	for p: Dictionary in parts:
		if str(p.shape) in shapes:
			top = maxf(top, (p.pos as Vector3).y + (p.size as Vector3).y)
	return top


func test_a_cottage_is_its_seed_flat_shaded_with_its_chimney_above_the_ridge() -> void:
	var s := Vector3(8, 4, 6)
	for look: String in TK.LOOKS:
		for seed in [0, 1, 7, 12345]:
			var opts := {"look": look, "seed": seed}
			var a := TK.cottage(s, opts)
			assert_eq(var_to_str(a), var_to_str(TK.cottage(s, opts)), "%s/%d: the same seed builds the same cottage" % [look, seed])
			assert_true(a.size() > 30, "%s/%d: a cottage of many parts (%d)" % [look, seed, a.size()])
			for p: Dictionary in a:
				if str(p.shape) in ["box", "roof", "pyramid", "wedge"]:
					assert_true(bool(p.get("flat", false)), "%s/%d: a %s is flat-shaded" % [look, seed, p.shape])
					break
			var top := TK.chimney_top(s, opts)
			var ridge := _max_y(a, ["roof"])
			assert_true(top.y > ridge, "%s/%d: the chimney's top (%.2f) stands above the ridge (%.2f)" % [look, seed, top.y, ridge])
			var stack := false
			for p: Dictionary in a:
				var q: Vector3 = p.pos
				if str(p.shape) == "box" and absf(q.x - top.x) < 0.01 and absf(q.z - top.z) < 0.01 \
						and absf(q.y + (p.size as Vector3).y - (top.y + 0.2)) < 0.3:
					stack = true
			assert_true(stack, "%s/%d: the smoke rises from the chimney's cap" % [look, seed])
	assert_true(var_to_str(TK.cottage(s, {"seed": 1})) != var_to_str(TK.cottage(s, {"seed": 2})), "two seeds, two cottages")


static func _tris_of(shape: String) -> PackedVector3Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	WorldLayout.add_parts(st, [WorldLayout.part(shape, Vector3.ZERO, Vector3(1, 2, 1), Color.WHITE)], Transform3D.IDENTITY)
	return st.commit_to_arrays()[Mesh.ARRAY_VERTEX]


## +1 or -1 when every (non-degenerate) face of a shape centred on (0, 1, 0) winds the same way about it, else 0.
static func _winding(v: PackedVector3Array) -> int:
	var way := 0
	for t in v.size() / 3:
		var a := v[t * 3]
		var n := (v[t * 3 + 1] - a).cross(v[t * 3 + 2] - a)
		if n.length() < 1e-6:
			continue
		var w := 1 if n.dot((a + v[t * 3 + 1] + v[t * 3 + 2]) / 3.0 - Vector3(0, 1, 0)) > 0.0 else -1
		if way == 0:
			way = w
		elif w != way:
			return 0
	return way


func test_small_round_things_are_cheap_gems() -> void:
	# A gem is an octahedron of 8 faces spanning its height, wound the same way as a sphere (normals out).
	var gem := _tris_of("gem")
	assert_eq(gem.size(), 24, "a gem is 8 triangles")
	var lo := INF
	var hi := -INF
	for v: Vector3 in gem:
		lo = minf(lo, v.y)
		hi = maxf(hi, v.y)
	assert_true(is_equal_approx(lo, 0.0) and is_equal_approx(hi, 2.0), "a gem spans its height (%.2f..%.2f)" % [lo, hi])
	var sphere_way := _winding(_tris_of("sphere"))
	assert_true(sphere_way != 0, "a sphere's faces all wind one way")
	assert_eq(_winding(gem), sphere_way, "a gem's faces wind as a sphere's do")
	# A plate is a box without its back and bottom (8 triangles): a window's or a timber's back to its wall.
	var plate := _tris_of("plate")
	assert_eq(plate.size(), 24, "a plate is 8 triangles")
	var box := _tris_of("box")
	var kept := 0
	for t in plate.size() / 3:
		for u in box.size() / 3:
			if plate[t * 3] == box[u * 3] and plate[t * 3 + 1] == box[u * 3 + 1] and plate[t * 3 + 2] == box[u * 3 + 2]:
				kept += 1
	assert_eq(kept, 8, "a plate's faces are its box's own")
	var plates := 0
	for p: Dictionary in TK.cottage(Vector3(8, 4, 6), {"seed": 2}):
		if str(p.shape) == "plate":
			plates += 1
			assert_true(bool(p.get("flat", false)), "a plate is flat-shaded")
	assert_true(plates > 20, "a cottage's windows and timbers are plates (%d)" % plates)
	# The kit turns its small spheres into gems and keeps the big ones round.
	var parts := TK.flat([WorldLayout.part("sphere", Vector3.ZERO, Vector3(0.5, 0.4, 0.5), Color.RED),
		WorldLayout.part("sphere", Vector3.ZERO, Vector3(2.9, 1.2, 1.6), Color.YELLOW)])
	assert_eq(str(parts[0].shape), "gem", "a flower head is a gem")
	assert_true(bool(parts[0].get("flat", false)), "a gem is flat-shaded")
	assert_eq(str(parts[1].shape), "sphere", "a hay heap stays a sphere")
	for style: String in ["garden", "flowers", "stall"]:
		for p: Dictionary in TK.item(style, Vector3.ZERO, 0.0, {"seed": 3}):
			assert_true(str(p.shape) != "sphere" or not TK._small(p), "%s: no small sphere left" % style)


func test_every_item_style_has_parts_and_the_solid_ones_stop_the_feet() -> void:
	for style: String in STYLES:
		var parts := TK.item(style, Vector3.ZERO, 30.0, {"seed": 3})
		assert_true(parts.size() > 0, "%s has parts" % style)
		for p: Dictionary in parts:
			assert_true(p.has("shape") and p.has("pos") and p.has("size"), "%s: a whole part" % style)
	var lines := TK.item("fence", Vector3.ZERO, 0.0, {"points_local": [Vector3(0, 0, 0), Vector3(12, 0, 0), Vector3(12, 0, 9)]})
	assert_true(lines.size() >= 6, "a fence runs along its points (%d parts)" % lines.size())
	var el := {"kind": "town_life", "pos": [0, 0], "seed_key": "test", "items": [
		{"style": "well", "at": [0, 0]}, {"style": "cart", "at": [10, 0]}, {"style": "stall", "at": [0, 10]},
		{"style": "cross", "at": [-10, 0]}, {"style": "cottage", "at": [0, -20]}, {"style": "hay", "at": [5, 5]},
		{"style": "washing", "at": [-5, 5]}]}
	assert_eq(TOWN_LIFE.solids(el, {}).size(), 5, "the well, cart, stall, cross and cottage are solid; hay and washing are not")
	assert_true(TOWN_LIFE.parts(el, {}).size() > 60, "and the life has its parts")
	assert_eq(TOWN_LIFE.chimneys(el, {"field": _flat_field()}).size(), 1, "the cottage smokes")


static func _flat_field() -> HeightField:
	return HeightField.make(Vector2(-64, -64), 4.0, Vector2i(33, 33))


func test_the_towns_have_their_life_clear_of_the_roads_and_the_houses() -> void:
	var layout := WorldLayout.load_all()
	var feats := WorldFeatures.new(layout.world)
	var lives := {}
	var houses: Array = []
	for el: Dictionary in layout.items:
		if str(el.get("kind", "")) == "town_life":
			lives[str(el.get("seed_key", ""))] = el
		elif str(el.get("kind", "")) in HOUSE_KINDS and (str(el.kind) != "breakable_site" or str(el.get("style", "")) in ["house", "longhouse"]):
			houses.append(el)
	for town: String in TOWNS:
		assert_true(lives.has(town), "%s has its life" % town)
	for town: String in lives:
		var el: Dictionary = lives[town]
		var items: Array = el.get("items", [])
		assert_true(items.size() >= 6, "%s: a lived-in town (%d items)" % [town, items.size()])
		for it: Dictionary in items:
			var style := str(it.get("style", ""))
			if not (TOWN_LIFE.SOLID.has(style) or style in ["cottage", "shed"]):
				continue
			var w := WorldLayout.pos2(el) + Vector2(float(it.at[0]), float(it.at[1]))
			for road: Dictionary in feats.roads:
				var d := WorldFeatures.polyline_distance(w, road.points).x
				assert_true(d > float(road.width) * 0.5, "%s: the %s at %s stands off road %s (%.1f m)" % [town, style, w, road.id, d])
			for h: Dictionary in houses:
				var s := WorldLayout.size3(h, Vector3(8, 5, 8))
				var local := (w - WorldLayout.pos2(h)).rotated(WorldLayout.yaw_rad(h))
				var inside := absf(local.x) < s.x * 0.5 + 0.5 and absf(local.y) < s.z * 0.5 + 0.5
				assert_false(inside, "%s: the %s at %s stands clear of the house %s" % [town, style, w, h.get("id", h.pos)])


func test_the_chimneys_smoke_in_the_built_towns_and_the_setting_turns_it_off() -> void:
	assert_true(bool(Settings.DEFAULTS.get(ChimneySmoke.SETTING, false)), "chimney smoke is on by default")
	for town: String in TOWNS:
		var path: String = TOWNS[town]
		if path == "":
			continue
		var part := (load(path) as PackedScene).instantiate()
		var smokes := part.find_children("*", "CPUParticles3D", true, false).filter(func(n: Node) -> bool: return n is ChimneySmoke)
		assert_eq(smokes.size(), 1, "%s: one smoke system for the town's chimneys" % town)
		if smokes.size() == 1:
			var ps := smokes[0] as ChimneySmoke
			assert_eq(ps.emission_shape, CPUParticles3D.EMISSION_SHAPE_POINTS, "%s: the smoke comes from points" % town)
			assert_true(ps.emission_points.size() >= 1, "%s: from the chimneys (%d)" % [town, ps.emission_points.size()])
			assert_eq(ps.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s: and casts no shadow" % town)
		part.free()
	var village := (load(VILLAGE) as PackedScene).instantiate()
	var town_mesh := village.get_node_or_null("Visual/Town") as MeshInstance3D
	assert_true(town_mesh != null and town_mesh.mesh != null, "Thornwick's houses and life are one merged mesh")
	if town_mesh != null and town_mesh.mesh != null:
		assert_eq(town_mesh.mesh.get_surface_count(), 1, "one surface, one draw call")
	assert_true(village.get_node_or_null("ChimneySmoke") is ChimneySmoke, "Thornwick's chimneys smoke")
	village.free()


func test_the_smoke_follows_the_setting() -> void:
	var ps := ChimneySmoke.new()
	var before: Variant = Settings.get_value(ChimneySmoke.SETTING)
	add_child(ps)
	Settings.set_value(ChimneySmoke.SETTING, false, false)
	assert_false(ChimneySmoke.wanted(), "off: not wanted")
	assert_false(ps.visible, "off: hidden")
	Settings.set_value(ChimneySmoke.SETTING, true, false)
	assert_true(ChimneySmoke.wanted(), "on: wanted")
	assert_eq(ps.visible, DisplayServer.get_name() != "headless", "on: shown where there is a screen (never headless)")
	Settings.set_value(ChimneySmoke.SETTING, before, false)
	ps.queue_free()
