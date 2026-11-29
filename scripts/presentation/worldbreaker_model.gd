class_name WorldbreakerModel
extends StormcallerModel
## F1 (decision F1-2), F3 (decision F3-1): the Worldbreaker - the first titan, 60 m (197 ft). F3 gave him a modelled
## body (assets/creatures/worldbreaker.glb, tools/giant/kit/worldbreaker.py: the heaviest MakeHuman man retargeted
## onto the Stormcaller's 23 bones and sculpted into a titan's, his hide weathered stone baked into his own atlas) in
## place of F1's body made at load. The skeleton is the Stormcaller's (the same 23 bones at the same rest, checked by the
## pipeline) with the people's 30 finger bones under the hands, so WorldbreakerClips' clips, his hit shapes and every
## attachment carry over; WorldbreakerRig scales him to 60 m (SCALE: the frame is the Stormcaller's 34 m) and poses him;
## the model faces +Z.
##
## What he is: a giant of the first age chained under the mountains so long that his hide has gone to weathered stone and
## the rock has grown over him - crags on his shoulders and along his spine, a cleft crest of rock on his brow and two
## great horns, a beard of hanging stone, the old kings' iron still on him (manacles, a collar, a chain wound round his
## waist, fetters round his ankles) and the last chain hanging from his left wrist. Under the slab of rock on his breast
## his heart burns cold and white.
##
##   WorldbreakerModel
##   └ Model                      assets/creatures/worldbreaker.glb
##     └ worldbreaker_rig
##       ├ Skeleton3D             53 bones: the clips key the 23; the fingers close by set_grip
##       │ ├ worldbreaker         his body (hide): worldbreaker_hide.gdshader on his atlas; his wrath in its seams
##       │ ├ crown, mantle_l, mantle_r, breaststone, shackle_l, shackle_r
##       │ │                      the crags that break (the record's pieces): worldbreaker_rock.gdshader on Stoneback's
##       │ │                      stone, each its own material (its cracks)
##       │ ├ beard, dressing      the stone beard; the rock and the iron that never come off him
##       │ ├ wrap, eyes           the rotted hide round his loins; the eyes deep in their sockets
##       │ ├ On_spine_03 -> Heart the heart (worldbreaker_heart.gdshader), its hollow, glow and light (made here)
##       └ AnimationPlayer        his own clips (WorldbreakerClips.LIBRARY)

const SCALE := 60.0 / 34.0
const CREATURE_WB := "worldbreaker"
const SKIN_SHADER := "res://assets/shaders/worldbreaker_skin.gdshader"
const HIDE_SHADER := "res://assets/shaders/worldbreaker_hide.gdshader"
const ROCK_SHADER := "res://assets/shaders/worldbreaker_rock.gdshader"
const HEART_SHADER := "res://assets/shaders/worldbreaker_heart.gdshader"
const HEART_GLOW_SHADER := "res://assets/shaders/worldbreaker_heart_glow.gdshader"
## The crags that break (the record's pieces) and the bone each rides.
const PLATE_PIECES := {"crown": "head", "mantle_l": "spine_03", "mantle_r": "spine_03", "breaststone": "spine_03",
	"shackle_l": "calf_l", "shackle_r": "calf_r"}
## His heart in his breast (model space, the rest pose) when the asset does not say (F2's).
const HEART_AT := Vector3(0.0, 24.9, 3.05)
## Where a palm's middle is along the hand bone (model metres: the boulder rests between them).
const PALM_ALONG := 1.45
## How far each finger joint closes from the rest hand's curl into a fist (degrees; [joint 1, 2, 3]) and the thumb's.
const FIST := {"index": [52.0, 55.0, 37.0], "middle": [45.0, 45.0, 31.0], "ring": [40.0, 39.0, 27.0],
	"pinky": [34.0, 33.0, 23.0], "thumb": [24.0, 24.0, 30.0]}
## A grip closes or opens over this long (s).
const GRIP_RAMP_S := 0.2

var life := 1.0
var heart_bare := false
var wrath := 0.0
var heart_at := HEART_AT
## The procedural stone (F1's shader): the last chain's links and his boulders (WorldbreakerRig).
var skin_material: ShaderMaterial = null
var hide_material: ShaderMaterial = null
var rock_material: ShaderMaterial = null
var heart_material: ShaderMaterial = null
var wrap_material: StandardMaterial3D = null
var eye_material: StandardMaterial3D = null
var heart_light: OmniLight3D = null
var heart_glow: MeshInstance3D = null
var heart_glow_material: ShaderMaterial = null
## Piece name -> its bone; the bones' attachments.
var piece_bones := {}
var attachments := {}
var hide: MeshInstance3D = null
var dressing: MeshInstance3D = null
var wrap: MeshInstance3D = null
var triangle_count := 0
## The hands' closing (0 the rest hand, 1 a fist), Vector2(left, right).
var grip_amount := Vector2.ZERO
var grip := Vector2i(0, 0)
var _fingers := {}      # bone index -> [rest rotation (Quaternion), curl axis (bone local), fist degrees]
var _e := {}


static func wb_entry() -> Dictionary:
	return BruteRig.creature_index().get(CREATURE_WB, {})


## Loads his body and sets its materials, makes his heart, installs his clips; false when the asset is missing.
func build() -> bool:
	_e = wb_entry()
	if _e.is_empty() or not ResourceLoader.exists(str(_e.get("scene", ""))):
		push_warning("WorldbreakerModel: the asset is missing (tools/giant/build_people.py --worldbreaker)")
		return false
	model = (load(str(_e.scene)) as PackedScene).instantiate() as Node3D
	model.name = MODEL_NAME
	add_child(model)
	var piece_names: Dictionary = _e.get("pieces", {})
	for mi: Node in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var n := str(m.name)
		if n == str(_e.get("node", CREATURE_WB)):
			hide = m
		elif piece_names.has(n):
			pieces[n] = m
		triangle_count += _triangles(m.mesh)
	if hide == null:
		return false
	body = hide
	skeleton = hide.get_node_or_null(hide.skeleton) as Skeleton3D
	if skeleton == null:
		return false
	skeleton.name = "Skeleton3D"
	var ha: Array = _e.get("heart_at", [])
	if ha.size() == 3:
		heart_at = Vector3(float(ha[0]), float(ha[1]), float(ha[2]))
	_make_materials()
	hide.material_override = hide_material
	for n: String in pieces.keys():
		var mi := pieces[n] as MeshInstance3D
		piece_bones[n] = str(((piece_names.get(n, {}) as Dictionary).get("bone", "spine_03")))
		if PLATE_PIECES.has(n):
			var own := rock_material.duplicate() as ShaderMaterial
			plate_materials[n] = own
			mi.material_override = own
			piece_bones[n] = PLATE_PIECES[n]
		elif n == "wrap":
			mi.material_override = wrap_material
			wrap = mi
		elif n == "eyes":
			mi.material_override = eye_material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.material_override = rock_material
			if n == "dressing":
				dressing = mi
	player = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	skeleton.get_parent().add_child(player)
	player.root_node = NodePath("..")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_build_heart()
	_install_fingers()
	WorldbreakerClips.install(self)
	pose("idle", 0.0)
	return true


static func _triangles(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var n := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		n += idx.size() / 3 if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


func _make_materials() -> void:
	skin_material = ShaderMaterial.new()
	skin_material.shader = load(SKIN_SHADER)
	skin_material.set_shader_parameter(&"heart_pos", heart_at)
	hide_material = ShaderMaterial.new()
	hide_material.shader = load(HIDE_SHADER)
	for key: String in ["albedo", "normal", "orm"]:
		if ResourceLoader.exists(str(_e.get(key, ""))):
			hide_material.set_shader_parameter(StringName(key + "_tex"), load(str(_e[key])))
	if ResourceLoader.exists(str(_e.get("rock_normal", ""))):
		hide_material.set_shader_parameter(&"detail_tex", load(str(_e.rock_normal)))
	rock_material = ShaderMaterial.new()
	rock_material.shader = load(ROCK_SHADER)
	for key: String in ["albedo", "normal"]:
		var path := str(_e.get("rock_" + key, ""))
		if ResourceLoader.exists(path):
			rock_material.set_shader_parameter(StringName(key + "_tex"), load(path))
	rock_material.set_shader_parameter(&"heart_pos", heart_at)
	wrap_material = StandardMaterial3D.new()
	wrap_material.albedo_color = Color(0.085, 0.07, 0.055)
	wrap_material.roughness = 0.95
	wrap_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	eye_material = StandardMaterial3D.new()
	eye_material.albedo_color = Color(0.05, 0.06, 0.07)
	eye_material.emission_enabled = true
	eye_material.emission = Color(0.7, 0.82, 0.95)
	eye_material.emission_energy_multiplier = 0.18
	eye_material.metallic_specular = 0.0
	eye_material.roughness = 1.0


# --------------------------------------------------------------------------- frames

func rest(bone: String) -> Transform3D:
	var i := skeleton.find_bone(bone)
	return skeleton.get_bone_global_rest(i) if i >= 0 else Transform3D.IDENTITY


func joint(bone: String) -> Vector3:
	return rest(bone).origin


func _builder(skinned := false) -> WorldbreakerBody:
	return WorldbreakerBody.new(skinned, {})


## Hangs a mesh made in model space (the rest pose) under the bone that carries it.
func _hang(piece: String, b: WorldbreakerBody, bone: String, mat: Material) -> MeshInstance3D:
	var mesh := b.mesh()
	var i := skeleton.find_bone(bone)
	if mesh == null or i < 0:
		return null
	triangle_count += b.triangles()
	var a: BoneAttachment3D = attachments.get(bone)
	if a == null:
		a = BoneAttachment3D.new()
		a.name = "On_" + bone
		a.bone_name = bone
		skeleton.add_child(a)
		attachments[bone] = a
	var mi := MeshInstance3D.new()
	mi.name = piece
	mi.mesh = mesh
	mi.transform = skeleton.get_bone_global_rest(i).affine_inverse()
	mi.material_override = mat
	a.add_child(mi)
	piece_bones[piece] = bone
	return mi


# --------------------------------------------------------------------------- his hands

## The finger bones' curl axes: each joint turns toward the palm (the index's palm normal) about the axis across its
## own bone, in its own frame at rest.
func _install_fingers() -> void:
	var hands: Dictionary = _e.get("hands", {})
	for s: String in ["l", "r"]:
		var h: Dictionary = hands.get(s, {})
		var pn: Array = h.get("palm", [0, 0, 1])
		var palm_n := Vector3(float(pn[0]), float(pn[1]), float(pn[2])).normalized()
		for f: String in FIST:
			for k in 3:
				var b := "%s_%02d_%s" % [f, k + 1, s]
				var i := skeleton.find_bone(b)
				if i < 0:
					continue
				var g := skeleton.get_bone_global_rest(i)
				var dir := g.basis.y.normalized()
				var axis := dir.cross(palm_n)
				if axis.length() < 1e-4:
					continue
				var local_axis := (g.basis.inverse() * axis).normalized()
				_fingers[i] = [skeleton.get_bone_rest(i).basis.get_rotation_quaternion(), local_axis,
					deg_to_rad(float((FIST[f] as Array)[k])), s]


## The hands' closing: 0 the rest hand, 1 a fist (each hand).
func set_grip_amount(left: float, right: float) -> void:
	grip_amount = Vector2(clampf(left, 0.0, 1.0), clampf(right, 0.0, 1.0))
	grip = Vector2i(1 if grip_amount.x > 0.5 else 0, 1 if grip_amount.y > 0.5 else 0)
	for i: int in _fingers:
		var spec: Array = _fingers[i]
		var amount := grip_amount.x if str(spec[3]) == "l" else grip_amount.y
		var q := (spec[0] as Quaternion) * Quaternion(spec[1] as Vector3, float(spec[2]) * amount)
		skeleton.set_bone_pose_rotation(i, q)


## The hands' grip: true closes that hand (a fist).
func set_grip(left: bool, right: bool) -> void:
	set_grip_amount(1.0 if left else 0.0, 1.0 if right else 0.0)


## Which hands are closed at `t` s of `clip` (F2): Vector2i(left, right), 1 closed. Round the boulder from the stoop to
## the throw, the chain in his left hand while he swings and hauls it, the Grasp's hand shut once it has closed, fists in
## Hammerfall, the Backhand, Rupture and the Sundering's tearing.
static func grip_of(clip: String, t: float) -> Vector2i:
	match clip:
		"heave":
			return Vector2i(1, 1) if t >= 0.95 and t < 2.4 else Vector2i(0, 0)
		"cast":
			return Vector2i(1, 0) if t < 1.6 else Vector2i(0, 0)
		"haul":
			return Vector2i(1, 1) if t >= 0.3 and t < 2.3 else Vector2i(0, 0)
		"grasp":
			return Vector2i(1, 0) if t >= 2.3 else Vector2i(0, 0)
		"hammer":
			return Vector2i(1, 1) if t >= 0.4 and t < 2.7 else Vector2i(0, 0)
		"backhand":
			return Vector2i(0, 1) if t >= 0.5 and t < 2.3 else Vector2i(0, 0)
		"rupture":
			return Vector2i(0, 1) if t >= 0.6 and t < 2.4 else Vector2i(0, 0)
		"sunder":
			return Vector2i(1, 1) if t >= 0.6 and t < 2.4 else Vector2i(0, 0)
		"roar":
			return Vector2i(1, 1)
	return Vector2i(0, 0)


## F3: the grip eased over GRIP_RAMP_S (the mean of grip_of over the last ramp): Vector2(left, right), 0..1.
static func grip_eased(clip_name: String, t: float) -> Vector2:
	var acc := Vector2.ZERO
	for k in 5:
		var g := grip_of(clip_name, maxf(t - GRIP_RAMP_S * float(k) / 4.0, 0.0))
		acc += Vector2(g.x, g.y)
	return acc / 5.0


func set_grip_for(clip_name: String, t: float) -> void:
	var g := grip_eased(clip_name, t)
	set_grip_amount(g.x, g.y)


# --------------------------------------------------------------------------- the heart

func _build_heart() -> void:
	heart_material = ShaderMaterial.new()
	heart_material.shader = load(HEART_SHADER)
	heart_material.set_shader_parameter(&"centre", heart_at)
	# F2 (decision F2-4): a knot of long crystals breaking outward from a white-hot core sunk in a hollow of his breast
	# (F1's five blunt shards read as a flat blue disc): a ring of shards splayed out of the hollow, a second ring nearer
	# the core thrust forward, the core itself; each shard a faceted crag drawn out along its own direction, so its
	# facets catch the light differently and the cluster has depth
	var b := _builder(false)
	var core := heart_at + Vector3(0, 0, -0.35)
	b.crag(core, Basis().scaled_local(Vector3(0.5, 0.58, 0.45)), 500, {}, 1.0, 12)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	for k in 9:
		var a := TAU * float(k) / 9.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(a) * 0.78, sin(a) * 0.85, rng.randf_range(0.55, 0.85)).normalized()
		var length := rng.randf_range(0.95, 1.35)
		var thick := rng.randf_range(0.16, 0.24)
		_shard(b, core + dir * (length * 0.55), dir, length, thick, 510 + k)
	for k in 5:
		var a := TAU * float(k) / 5.0 + 0.4 + rng.randf_range(-0.25, 0.25)
		var dir := Vector3(cos(a) * 0.35, sin(a) * 0.4, 1.0).normalized()
		var length := rng.randf_range(0.75, 1.05)
		_shard(b, core + dir * (length * 0.5), dir, length, rng.randf_range(0.18, 0.26), 530 + k)
	pieces["heart"] = _hang("heart", b, "spine_03", heart_material)
	# the hollow it sits in: a dark socket of broken rock behind and round it, lipped by crags
	var r := _builder(false)
	r.crag(heart_at + Vector3(0, 0, -0.75), Basis().scaled_local(Vector3(1.25, 1.35, 0.45)), 519, {}, 0.12, 14, 1.0, 0.25)
	for k in 8:
		var a := TAU * float(k) / 8.0 + 0.2 * sin(float(k) * 2.3)
		var at := heart_at + Vector3(cos(a) * 1.35, sin(a) * 1.45, -0.1)
		var size := Vector3(0.62 + 0.14 * sin(float(k) * 1.7), 0.34 + 0.08 * cos(float(k) * 2.9), 0.5)
		r.crag(at, Basis(Vector3.BACK, a).scaled_local(size), 520 + k, {}, 0.42, 12, 1.0, 0.8)
	_hang("heart_rift", r, "spine_03", skin_material)
	# the light it gives: on the hollow's lip, his breast and beard, and the air before it
	heart_glow_material = ShaderMaterial.new()
	heart_glow_material.shader = load(HEART_GLOW_SHADER)
	heart_glow = MeshInstance3D.new()
	heart_glow.name = "HeartGlow"
	var quad := QuadMesh.new()
	quad.size = Vector2(8.0, 8.0)   # (metres: the billboard drops his scale)
	heart_glow.mesh = quad
	heart_glow.material_override = heart_glow_material
	heart_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(attachments["spine_03"] as Node3D).add_child(heart_glow)
	heart_glow.transform = Transform3D(Basis(), (skeleton.get_bone_global_rest(skeleton.find_bone("spine_03")).affine_inverse()
		* (heart_at + Vector3(0, 0, 0.5))))
	heart_light = OmniLight3D.new()
	heart_light.name = "HeartLight"
	heart_light.light_color = Color(0.78, 0.88, 1.0)
	heart_light.omni_range = 12.0
	heart_light.light_energy = 0.0
	heart_light.shadow_enabled = false
	(attachments["spine_03"] as Node3D).add_child(heart_light)
	heart_light.transform = Transform3D(Basis(), (skeleton.get_bone_global_rest(skeleton.find_bone("spine_03")).affine_inverse()
		* (heart_at + Vector3(0, 0, 1.6))))
	_update_heart()


## One crystal of his heart: a faceted crag drawn out `length` along `dir` (its middle at `at`), `thick` across.
func _shard(b: WorldbreakerBody, at: Vector3, dir: Vector3, length: float, thick: float, seed_value: int) -> void:
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.1:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(dir).normalized()
	var basis := Basis(side * thick, up * thick * 0.85, dir * length * 0.5)
	b.crag(at, basis, seed_value, {}, 1.0, 8)


# --------------------------------------------------------------------------- his state

func _set_all(param: StringName, value: Variant) -> void:
	for mat: ShaderMaterial in [skin_material, hide_material, rock_material]:
		if mat != null:
			mat.set_shader_parameter(param, value)
	for n: String in plate_materials:
		(plate_materials[n] as ShaderMaterial).set_shader_parameter(param, value)


## His wrath (0..1): the cold light in him rising through his cracks (his second and last phases, his roars).
func set_wrath(amount: float) -> void:
	wrath = clampf(amount, 0.0, 1.0)
	_set_all(&"wrath", wrath)
	_update_heart()


## His life (1 .. 0 at his fall): the light going out of him.
func set_life(amount: float) -> void:
	life = clampf(amount, 0.0, 1.0)
	_set_all(&"life", life)
	if eye_material != null:
		eye_material.emission_energy_multiplier = 0.18 * life
	_update_heart()


func set_heart_bare(on: bool) -> void:
	heart_bare = on
	_update_heart()


func _update_heart() -> void:
	if heart_material != null:
		heart_material.set_shader_parameter(&"glow", (0.45 + 0.55 * wrath) * life * (1.0 if heart_bare else 0.6))
	if pieces.has("heart"):
		(pieces["heart"] as MeshInstance3D).visible = heart_bare
	if heart_light != null:
		heart_light.light_energy = (3.0 + 2.0 * wrath) * life if heart_bare else 0.0
		heart_light.visible = heart_bare and life > 0.02
	if heart_glow != null:
		heart_glow.visible = heart_bare and life > 0.02
		heart_glow_material.set_shader_parameter(&"glow", (0.55 + 0.45 * wrath) * life)


## (no storm in him)
func set_charge(amount: float) -> void:
	charge = clampf(amount, 0.0, 1.0)


func plate_names() -> PackedStringArray:
	var out := PackedStringArray()
	for n: String in PLATE_PIECES:
		if pieces.has(n):
			out.append(n)
	return out


func set_plate_crack(name: String, amount: float) -> void:
	var m: ShaderMaterial = plate_materials.get(name)
	if m == null:
		return
	plate_cracks[name] = amount
	m.set_shader_parameter(&"crack", clampf(amount, 0.0, 1.0))


func gear_bone(name: String) -> String:
	return str(piece_bones.get(name, "spine_03"))


## A piece's mesh posed now: one hung on a bone (the heart) as it hangs; a skinned one (the plates, rigid to their bone)
## by its bone's motion over its rest.
func piece_transform(name: String) -> Transform3D:
	var mi := piece(name)
	if mi == null:
		return global_transform
	if mi.get_parent() is BoneAttachment3D:
		return mi.global_transform
	return bone_motion(gear_bone(name)) * mi.global_transform


func piece_centre(name: String) -> Vector3:
	var mi := piece(name)
	if mi == null or mi.mesh == null:
		return global_position + Vector3.UP * 30.0 * SCALE
	return piece_transform(name) * mi.mesh.get_aabb().get_center()


## Where a hand is in the world: the palm's middle (`left`: his left hand: the last chain's end hangs from it).
func palm(left: bool) -> Vector3:
	var s := "l" if left else "r"
	var i := skeleton.find_bone("hand_" + s) if skeleton != null else -1
	if i < 0:
		return global_position
	return skeleton.global_transform * (skeleton.get_bone_global_pose(i) * Vector3(0, PALM_ALONG, 0))


## The left manacle's eye, where the last chain hangs from (world).
func chain_eye() -> Vector3:
	var i := skeleton.find_bone("lowerarm_l") if skeleton != null else -1
	if i < 0:
		return global_position
	var el := rest("lowerarm_l")
	var wr := rest("hand_l")
	var p := el.origin + (wr.origin - el.origin).normalized() * (el.origin.distance_to(wr.origin) - 0.55) - Vector3.UP * 1.25
	return skeleton.global_transform * (skeleton.get_bone_global_pose(i) * (el.affine_inverse() * p))


func rod_point(_which := "head_local") -> Vector3:
	return palm(false)


func mouth() -> Vector3:
	var i := skeleton.find_bone("head") if skeleton != null else -1
	if i < 0:
		return global_position + Vector3.UP * 55.0
	return skeleton.global_transform * (skeleton.get_bone_global_pose(i) * (rest("head").affine_inverse()
		* _mouth_rest()))


## His mouth at rest (model space): under his eyes.
func _mouth_rest() -> Vector3:
	var eyes: Array = _e.get("eyes", [])
	if eyes.size() == 2:
		var a: Array = eyes[0]
		var b: Array = eyes[1]
		return Vector3(0.0, (float(a[1]) + float(b[1])) * 0.5 - 1.1, (float(a[2]) + float(b[2])) * 0.5 + 0.2)
	return Vector3(0, 31.7, 2.4)


func clip_length(name: String) -> float:
	var own := WorldbreakerClips.length_of(self, name)
	return own if own > 0.0 else super(name)


func has_clip(name: String) -> bool:
	return WorldbreakerClips.has(self, name)


func pose(name: String, t: float) -> void:
	if not WorldbreakerClips.has(self, name):
		return
	clip = name
	clip_time = clampf(t, 0.0, clip_length(name))
	var full := StringName(String(WorldbreakerClips.LIBRARY) + "/" + name)
	player.play(full)
	player.seek(clip_time, true)
	player.advance(0.0)
	set_grip_for(name, clip_time)   # F2
