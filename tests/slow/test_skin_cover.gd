extends TestSuite
## ARM1: the skin under worn armour sinks inside it (SkinCover; docs/systems/ARM1.md), on the real model, headless (the
## sinks are worked out on the meshes' own vertex arrays; tests/gate/test_armour_skin.gd renders them):
##   * every legs piece sinks the shins' skin it covers (the calves were seen through the greaves and the boots), and
##     none of the head's, the arms' or the hands';
##   * every piece of the head, shoulders, chest, arms and waist slots sinks some skin of its own regions, and no piece
##     sinks the skin of the regions far from it;
##   * a sink is never more than SkinCover.MAX_M, and the skin at the edge of a piece does not sink (no gap opens under a
##     rim);
##   * a vertex the three body meshes share at a seam sinks the same in each (no crack opens between them);
##   * the body's materials take the sinks when a piece is put on and give them back when it is taken off, and a
##     look's sinks are made again only when what is worn changes.

const MODEL := "res://scenes/player/giant_model.tscn"
## The share of the shin's skin (region 13: the calf with it) a greave or a tall boot sinks at least.
const MIN_SHIN_SHARE := 0.5
## The regions a legs piece never sinks: the scalp, the face, the upper arms, the forearms and the hands. (A waist
## piece's trousers reach the shins.)
const NOT_LEGS := [0, 1, 8, 9, 10]
## A slot's regions, of which a piece of it sinks some; and the regions it never sinks.
const SLOT_REGIONS := {"head": [0], "shoulders": [3, 5, 8], "chest": [3, 4, 5, 6], "arms": [9, 10], "waist": [4, 6, 7, 11]}
const SLOT_FAR := {"head": [9, 10, 12, 13, 14], "shoulders": [10, 12, 13, 14], "chest": [10, 13, 14],
	"arms": [0, 1, 12, 13, 14], "waist": [0, 1, 9, 10]}
## Pieces whose look is only a small charm or ring (nothing of their slot to sink).
const SMALL := ["armour.trophy_harrok", "armour.trophy_hollow", "armour.trophy_rootwarden", "armour.trophy_cinder",
	"armour.trophy_ogre_king"]
## The pieces that leave the shins bare by design (wrapped shoes).
const SHOES := ["armour.wayfarer_wraps"]

var _root: GiantModel
var _regions := {}   # body mesh id -> PackedInt32Array of each vertex's region


func before_each() -> void:
	if not ResourceLoader.exists(MODEL):
		return
	_root = (load(MODEL) as PackedScene).instantiate() as GiantModel
	add_child(_root)
	GiantLook.build_materials(_root, _root.index, "web")
	for id: String in SkinCover.bodies_of(_root, _root.index):
		var cols: PackedColorArray = _root.mesh(id).mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var r := PackedInt32Array()
		r.resize(cols.size())
		for v in cols.size():
			r[v] = clampi(int(cols[v].r * 16.0), 0, 15)
		_regions[id] = r


func after_each() -> void:
	if is_instance_valid(_root):
		_root.free()
	_root = null


## {region: [sunk vertices, vertices]} of `sinks` (a share of a region's vertices that sink).
func _by_region(sinks: Dictionary) -> Dictionary:
	var out := {}
	for id: String in sinks:
		var s: PackedFloat32Array = sinks[id]
		var r: PackedInt32Array = _regions[id]
		for v in s.size():
			if not out.has(r[v]):
				out[r[v]] = [0, 0]
			out[r[v]][1] += 1
			if s[v] > 0.0:
				out[r[v]][0] += 1
	return out


## The piece's own covering meshes (its index meshes and worn parts, not the default look's clothes) after wearing it.
func _covers_of(id: String) -> Array:
	var rec := Appearance.default_record()
	var eq := Armour.equipment_with([id])
	var look := Armour.look_of(rec, eq, "")
	GiantLook.apply(_root, _root.index, look)
	var plain := Armour.look_of(rec, Armour.empty(), "")
	var own := {}
	var mine := GiantLook.garment_meshes(_root.index, look)
	var base := GiantLook.garment_meshes(_root.index, plain)
	for m: Variant in mine:
		if not base.has(m) or (mine[m] as Dictionary).get("dye") != (base[m] as Dictionary).get("dye"):
			own[str(m)] = true
	for m: Variant in Armour.look_meshes(eq):
		own[str(m)] = true
	var plain_parts := {}
	for w: Dictionary in GiantLook.worn_parts(plain):
		plain_parts[str(w.path)] = true
	var out: Array = []
	for m: String in own:
		var mi := _root.mesh(m)
		if mi != null and mi.visible and mi.mesh != null:
			out.append(mi)
	for mi: MeshInstance3D in GiantLook.worn_nodes(_root):
		if not plain_parts.has(str(mi.get_meta(GiantLook.PART_WORN))):
			out.append(mi)
	return out


func test_every_piece_sinks_the_skin_it_covers_and_no_other() -> void:
	if _root == null:
		print("    test_skin_cover: skipped - %s does not exist" % MODEL)
		return
	var report := PackedStringArray()
	for sid: String in Armour.set_ids():
		for pid: Variant in Armour.set_pieces(sid):
			var id := str(pid)
			var slot := str(Armour.piece(id).slot)
			if slot == "trinket" or id in SMALL:
				continue
			var covers := _covers_of(id)
			assert_true(not covers.is_empty(), "%s: its meshes are worn" % id)
			var sinks := SkinCover.sinks_of(_root, _root.index, covers)
			var most := 0.0
			for m: String in sinks:
				for v: float in sinks[m]:
					most = maxf(most, v)
			assert_true(most <= SkinCover.MAX_M + 0.0001, "%s: no sink over %.2f m (%.3f)" % [id, SkinCover.MAX_M, most])
			var by := _by_region(sinks)
			if slot == "legs":
				var shin: Array = by.get(13, [0, 1])
				var share := float(shin[0]) / maxf(1.0, float(shin[1]))
				if id in SHOES:
					assert_true(int((by.get(14, [0, 0]) as Array)[0]) > 0, "%s sinks the feet it covers" % id)
				else:
					assert_true(share >= MIN_SHIN_SHARE, "%s sinks the shins it covers (%.2f of them)" % [id, share])
				report.append("%s %.2f" % [id.trim_prefix("armour."), share])
				for r: int in NOT_LEGS:
					assert_eq(int((by.get(r, [0, 0]) as Array)[0]), 0, "%s sinks nothing of region %d" % [id, r])
				continue
			var some := 0
			for r: int in SLOT_REGIONS.get(slot, []):
				some += int((by.get(r, [0, 0]) as Array)[0])
			assert_true(some > 0, "%s sinks some skin of its slot's regions %s" % [id, str(SLOT_REGIONS.get(slot))])
			for r: int in SLOT_FAR.get(slot, []):
				assert_eq(int((by.get(r, [0, 0]) as Array)[0]), 0, "%s sinks nothing of region %d" % [id, r])
	print("    test_skin_cover: the shins' share sunk under each legs piece: %s" % ", ".join(report))


func test_the_rim_stays_and_the_seams_hold() -> void:
	if _root == null:
		return
	var sinks := SkinCover.sinks_of(_root, _root.index, _covers_of("armour.iron_greaves") + _covers_of("armour.plate_cuirass"))
	# the seams: a rest position the meshes share sinks the same in each
	var at := {}
	var mismatched := 0
	var shared := 0
	for id: String in sinks:
		var pos: PackedVector3Array = _root.mesh(id).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var s: PackedFloat32Array = sinks[id]
		for v in pos.size():
			var q := Vector3i((pos[v] / SkinCover.WELD_M).round())
			if at.has(q) and at[q][0] != id:
				shared += 1
				if absf(float(at[q][1]) - s[v]) > 0.0001:
					mismatched += 1
			at[q] = [id, s[v]]
	assert_true(shared > 50, "the body meshes meet at seams (%d shared positions)" % shared)
	assert_eq(mismatched, 0, "every shared position sinks alike in each mesh")
	# the rim: a sunk vertex next to one that does not sink is sunk by little
	for id: String in sinks:
		var arr := _root.mesh(id).mesh.surface_get_arrays(0)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var s: PackedFloat32Array = sinks[id]
		var worst := 0.0
		for t in range(0, idx.size() - 2, 3):
			for e in 3:
				var a := idx[t + e]
				var b := idx[t + (e + 1) % 3]
				if s[a] > 0.0 and s[b] == 0.0:
					worst = maxf(worst, s[a])
		# (SINK_M eased in over FADE_M; an edge longer than FADE_M reaches a little of the deeper sink)
		assert_true(worst <= SkinCover.SINK_M * 1.2, "%s: the skin at a rim sinks %.3f m at most" % [id, worst])


func test_the_sinks_follow_what_is_worn() -> void:
	if _root == null:
		return
	var rec := Appearance.default_record()
	var limbs := _root.mesh("Body_Limbs").material_override as ShaderMaterial
	GiantLook.apply(_root, _root.index, Armour.look_of(rec, Armour.empty(), ""))
	var plain: Variant = limbs.get_shader_parameter("cover_tex")
	GiantLook.apply(_root, _root.index, Armour.look_of(rec, Armour.equipment_with(["armour.tanner_boots"]), ""))
	var booted: Variant = limbs.get_shader_parameter("cover_tex")
	assert_eq(int(limbs.get_shader_parameter("cover_width")), SkinCover.WIDTH, "the limbs take the boots' sinks")
	assert_true(booted != plain and booted is Texture2D, "a texture of their own")
	var rows := (booted as Texture2D).get_height()
	assert_eq(rows, ceili(float(_root.mesh("Body_Limbs").mesh.surface_get_array_len(0)) / SkinCover.WIDTH),
		"a texel a vertex")
	GiantLook.apply(_root, _root.index, Armour.look_of(rec, Armour.equipment_with(["armour.tanner_boots"]), ""))
	assert_true(is_same(limbs.get_shader_parameter("cover_tex"), booted), "the same look keeps its sinks (not made again)")
	GiantLook.apply(_root, _root.index, Armour.look_of(rec, Armour.empty(), ""))
	var off: Variant = limbs.get_shader_parameter("cover_tex")
	assert_true(not is_same(off, booted), "taken off: the boots' sinks are gone")
	var shown := SkinCover.covers_of(_root, _root.index, [])
	for mi: MeshInstance3D in shown:
		assert_false(str(mi.name).contains("leather_boots"), "the boots no longer cover the skin")
	# rebuilt materials take the sinks again
	GiantLook.apply(_root, _root.index, Armour.look_of(rec, Armour.equipment_with(["armour.iron_greaves"]), ""))
	GiantLook.build_materials(_root, _root.index, "web")
	var again := _root.mesh("Body_Limbs").material_override as ShaderMaterial
	assert_eq(int(again.get_shader_parameter("cover_width")), SkinCover.WIDTH, "new materials take the greaves' sinks")
