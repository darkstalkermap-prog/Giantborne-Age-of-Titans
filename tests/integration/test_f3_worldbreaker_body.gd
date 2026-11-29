extends TestSuite
## F3 (decisions F3-1, F3-2): the Worldbreaker's modelled body (assets/creatures/worldbreaker.glb, made by
## tools/giant/kit/worldbreaker.py) in place of F1's body made at load. What the rest of the game relies on (F2.md §5a):
##   * his skeleton's 23 bones stand at the Stormcaller's rest exactly (the clips, hit shapes and attachments were made
##     there), with the people's 30 finger bones under the hands, which the clips never key;
##   * his own clips play on it (all 19), and the fingers close into a fist and open again (set_grip, grip_eased);
##   * the plates the record names (crown, mantles, breaststone, fetters) are his own meshes that hide and crack one by
##     one; the breaststone covers his heart, and the heart sits inside the heart's hurtbox (f1_titans BOXES);
##   * his wrath and his life reach the hide's and the rock's materials;
##   * his triangles and meshes stay within the package's budget (docs/systems/F3.md §6).

const STORM_SCENE := "res://assets/creatures/stormcaller.glb"
## The heart's hurtbox in model space (tools/builders/f1_titans.gd BOXES "Heart": centre, size).
const HEART_BOX := [Vector3(0, 24.9, 2.3), Vector3(2.8, 3.0, 2.4)]
const MAX_TRIANGLES := 45000
const MAX_MESHES := 12

var _m: WorldbreakerModel = null
var _root: Node3D = null


func before_each() -> void:
	_root = Node3D.new()
	Engine.get_main_loop().root.add_child(_root)
	_m = WorldbreakerModel.new()
	_root.add_child(_m)


func after_each() -> void:
	if is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_m = null


func test_his_skeleton_is_the_stormcallers_with_fingers() -> void:
	assert_true(_m.model != null, "his model is built from the asset")
	assert_eq(_m.model.scene_file_path, "res://assets/creatures/worldbreaker.glb", "the modelled body")
	var storm := (load(STORM_SCENE) as PackedScene).instantiate() as Node3D
	var ssk: Skeleton3D = storm.find_children("*", "Skeleton3D", true, false)[0]
	var worst := 0.0
	for b: String in WorldbreakerClips.BONES:
		var i := _m.skeleton.find_bone(b)
		var j := ssk.find_bone(b)
		assert_true(i >= 0 and j >= 0, "the bone %s" % b)
		if i < 0 or j < 0:
			continue
		var a := _m.skeleton.get_bone_global_rest(i)
		var c := ssk.get_bone_global_rest(j)
		worst = maxf(worst, a.origin.distance_to(c.origin))
		for k in 3:
			worst = maxf(worst, (a.basis[k] - c.basis[k]).length())
		var pa := _m.skeleton.get_bone_parent(i)
		var pc := ssk.get_bone_parent(j)
		assert_eq(_m.skeleton.get_bone_name(pa) if pa >= 0 else "", ssk.get_bone_name(pc) if pc >= 0 else "",
			"%s's parent" % b)
	storm.free()
	assert_true(worst < 1e-3, "his 23 bones at the Stormcaller's rest (worst %.6f)" % worst)
	var fingers := 0
	for s: String in ["l", "r"]:
		for f: String in ["thumb", "index", "middle", "ring", "pinky"]:
			for k in 3:
				var i := _m.skeleton.find_bone("%s_%02d_%s" % [f, k + 1, s])
				if i >= 0:
					fingers += 1
			var root := _m.skeleton.find_bone("%s_01_%s" % [f, s])
			assert_eq(_m.skeleton.get_bone_name(_m.skeleton.get_bone_parent(root)), "hand_" + s, "%s_01_%s on the hand" % [f, s])
	assert_eq(fingers, 30, "the people's 30 finger bones")
	assert_eq(_m.skeleton.get_bone_count(), 53, "23 bones and 30 fingers")


func test_his_clips_play_and_his_hands_close() -> void:
	for c: String in WorldbreakerClips.clips():
		assert_true(_m.has_clip(c), "his own %s" % c)
	_m.pose("idle", 0.0)
	for s: String in ["l", "r"]:
		var hand := _m.skeleton.find_bone("hand_" + s)
		var amount := Vector2(1.0, 0.0) if s == "l" else Vector2(0.0, 1.0)
		for f: String in ["index", "middle", "ring", "pinky"]:
			var tip := _m.skeleton.find_bone("%s_03_%s" % [f, s])
			_m.set_grip_amount(0.0, 0.0)
			var open_d := _m.skeleton.get_bone_global_pose(tip).origin.distance_to(_palm_point(hand))
			_m.set_grip_amount(amount.x, amount.y)
			var fist_d := _m.skeleton.get_bone_global_pose(tip).origin.distance_to(_palm_point(hand))
			assert_true(fist_d < open_d - 0.15, "hand %s closes: its %s finger's tip nears the palm (%.2f -> %.2f m)" % [
				s, f, open_d, fist_d])
		assert_eq(_m.grip, Vector2i(int(amount.x), int(amount.y)), "the grip reads closed on the %s" % s)
		_m.set_grip_amount(0.0, 0.0)
		var t3 := _m.skeleton.find_bone("middle_03_" + s)
		var back := _m.skeleton.get_bone_global_pose(t3).origin.distance_to(_palm_point(hand))
		_m.set_grip_amount(amount.x, amount.y)
		_m.set_grip_amount(0.0, 0.0)
		assert_near(_m.skeleton.get_bone_global_pose(t3).origin.distance_to(_palm_point(hand)), back, 1e-3,
			"and hand %s opens again" % s)
	# the clips close them: a fist in Hammerfall, eased over the ramp (not snapped)
	_m.pose("hammer", 1.0)
	assert_eq(_m.grip, Vector2i(1, 1), "fists while Hammerfall is raised")
	var half := WorldbreakerModel.grip_eased("hammer", 0.4 + WorldbreakerModel.GRIP_RAMP_S * 0.5)
	assert_true(half.x > 0.2 and half.x < 0.8, "the fist closes over the ramp (%.2f half way)" % half.x)
	_m.pose("idle", 0.0)
	assert_eq(_m.grip, Vector2i(0, 0), "open again in his stance")


func _palm_point(hand: int) -> Vector3:
	return _m.skeleton.get_bone_global_pose(hand) * Vector3(0, WorldbreakerModel.PALM_ALONG, 0)


func test_his_plates_heart_and_materials() -> void:
	for n: String in WorldbreakerModel.PLATE_PIECES:
		assert_true(_m.piece(n) != null and _m.piece(n).visible, "his %s" % n)
	assert_eq(Array(_m.plate_names()), WorldbreakerModel.PLATE_PIECES.keys(), "the record's plates, his own meshes")
	_m.set_plate_visible("mantle_l", false)
	assert_false(_m.plate_visible("mantle_l"), "a plate breaks alone")
	assert_true(_m.plate_visible("mantle_r"), "the others stay")
	_m.set_plate_crack("crown", 0.5)
	assert_near(float((_m.plate_materials["crown"] as ShaderMaterial).get_shader_parameter(&"crack")), 0.5, 1e-6, "a crack shows")
	assert_true((_m.plate_materials["mantle_r"] as ShaderMaterial).get_shader_parameter(&"crack") == null
		and _m.plate_crack("mantle_r") == 0.0, "on that plate only")
	# the heart in its hollow: inside the heart's hurtbox, under the breaststone
	var h := _m.heart_at
	var box := AABB(HEART_BOX[0] - HEART_BOX[1] * 0.5, HEART_BOX[1])
	assert_true(box.has_point(h), "his heart (%s) inside the heart's hurtbox" % h)
	var slab := _m.piece("breaststone")
	var sa := slab.mesh.get_aabb()
	assert_true(absf(h.x - sa.get_center().x) < sa.size.x * 0.25 and h.y > sa.position.y and h.y < sa.end.y
		and sa.end.z > h.z + 0.5, "the breaststone covers it (%s over %s)" % [sa, h])
	assert_false(_m.piece("heart").visible, "dark under the slab")
	_m.set_heart_bare(true)
	assert_true(_m.piece("heart").visible and _m.heart_light.visible, "bare: it shows and burns")
	_m.set_wrath(0.8)
	assert_near(float(_m.hide_material.get_shader_parameter(&"wrath")), 0.8, 1e-6, "his wrath in his hide's seams")
	assert_near(float(_m.rock_material.get_shader_parameter(&"wrath")), 0.8, 1e-6, "and in his rock")
	_m.set_life(0.0)
	assert_near(float(_m.hide_material.get_shader_parameter(&"life")), 0.0, 1e-6, "the light goes out at his fall")
	assert_false(_m.heart_light.visible, "his heart dark")


func test_his_size_on_the_budget() -> void:
	var meshes := 0
	for mi: Node in _m.model.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).visible:
			meshes += 1
	assert_true(meshes <= MAX_MESHES, "%d meshes drawn from his file (at most %d)" % [meshes, MAX_MESHES])
	assert_true(_m.triangle_count > 20000 and _m.triangle_count <= MAX_TRIANGLES, "his triangles (%d, at most %d)" % [
		_m.triangle_count, MAX_TRIANGLES])
	var e := WorldbreakerModel.wb_entry()
	assert_eq(int(e.get("tris_total", 0)) <= MAX_TRIANGLES, true, "the index's count within the budget too")
	assert_true(_m.hide.mesh.get_surface_count() == 1 and _m.hide.skin != null, "one skinned surface for the hide")
