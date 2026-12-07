class_name WorldbreakerModel
extends StormcallerModel
## F1 (decision F1-2), F3 (decision F3-1): the Worldbreaker - the first titan, 80 m (262 ft; G1-1). F3 gave him a modelled
## body (assets/creatures/worldbreaker.glb, tools/giant/kit/worldbreaker.py: the heaviest MakeHuman man retargeted
## onto the Stormcaller's 23 bones and sculpted into a titan's, his hide weathered stone baked into his own atlas) in
## place of F1's body made at load. The skeleton is the Stormcaller's (the same 23 bones at the same rest, checked by the
## pipeline) with the people's 30 finger bones under the hands, so WorldbreakerClips' clips, his hit shapes and every
## attachment carry over; WorldbreakerRig scales him to HEIGHT_M (SCALE: the frame is the Stormcaller's 34 m) and poses him;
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
##
## The titans' look (2026-12-07; wear_own_body, the default; _wear_own_body): his own body, generated from the owner's
## four-view sheet with Hunyuan3D-2 and fitted on this skeleton by tools/titans/fit_body.py, as the Stormcaller's is -
## the body (in the hide's place) and its own head, each in its own painted picture under storm_body.gdshader, his wrath
## in the dark seams of its stone. His hands are the modelled ones, re-skinned, so the fingers still close round the
## boulder and the chain. A plate cut out of the generated skin takes the plate's place (the plate shader's cracks), and
## the bare skin under it shows once it breaks; under the breaststone that skin lies in the modelled breast's hollow,
## where his heart is. The stone beard, the dressing, the wrap and the modelled eyes are the generated body's own: not
## drawn. Without the files he wears the modelled body as before.

## G1 (decision G1-1): his height in the world - 80 m (262 ft), 1.87 x a stage-10 giant's 42.7 m (F1-F3: 60 m). The
## whole actor is carried up by it: the model (SCALE: his model space is the Stormcaller's 34 m frame), his hit shapes
## and kneel (tools/builders/f1_titans.gd: K = SCALE), and what the rig draws in world metres (SIZE over F1's 60 m: the
## boulders, the chain's links, the dust); his record and his blows' shapes were carried up by SIZE in the data.
const HEIGHT_M := 80.0
const SCALE := HEIGHT_M / 34.0
const SIZE := HEIGHT_M / 60.0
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
## His own body's files (the titans' look; assets/creatures/PROVENANCE.md).
const WB_OWN_SCENE := "res://assets/creatures/worldbreaker_own.glb"
const WB_OWN_MESH := "worldbreaker_own"
const WB_OWN_ALBEDO := "res://assets/creatures/worldbreaker_own_albedo.png"
const WB_OWN_HEAD_MESH := "worldbreaker_own_head"
const WB_OWN_HEAD_ALBEDO := "res://assets/creatures/worldbreaker_own_head_albedo.png"
## What his own body carries in itself (the generated stone beard, rock, iron, wrap and eyes): not drawn.
const WB_WORN_IN_OWN_BODY := ["beard", "dressing", "wrap", "eyes"]
## (a sheet's paint bleaches under the game's sun at full strength; dry stone, no rain's sheen; how bright his wrath
##  burns in the seams of his painted stone)
const WB_OWN_PAINT_GAIN := 0.7
## (his hands and the bare stone under his plates are one slate tone: at the paint's gain they were darker than the
##  painted stone round them)
const WB_OWN_GRAFT_GAIN := 0.9
const WB_OWN_SHEEN := 0.1
const WB_OWN_WRATH_GLOW := 2.2
## (his heart stays where the modelled body had it - in the fight's heart hurtbox; the fit sinks the bare skin under
##  the breaststone into a socket there, `pit:` in tools/titans/plates.py. Within this reach of it across that skin is
##  measured: tests)
const WB_OWN_HEART_REACH := 1.2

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
	if wear_own_body:
		own_body = _wear_own_body()
	if own_body:
		# (his triangles are what is drawn of him now, and the bare skin that waits under the plates)
		triangle_count = 0
		for mi: Node in model.find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).layers != 0:
				triangle_count += _triangles((mi as MeshInstance3D).mesh)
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


## His own body on his skeleton (TitanBody): WB_OWN_SCENE's body in the hide's place, its head a mesh of its own, both
## in their own painted pictures; a mesh named as one of his plates takes that plate's place, and the bare skin under a
## plate cut out of the skin waits unseen until it breaks. False, and nothing changed, when a file is missing.
func _wear_own_body() -> bool:
	if not (ResourceLoader.exists(WB_OWN_ALBEDO) and ResourceLoader.exists(OWN_SHADER)):
		return false
	var read := TitanBody.read(WB_OWN_SCENE, skeleton)
	var meshes: Dictionary = read.get("meshes", {})
	if not meshes.has(WB_OWN_MESH):
		return false
	head_shift = read.get("head_shift", Vector3.ZERO)
	for n: String in meshes:
		if n == WB_OWN_MESH:
			TitanBody.put(skeleton, hide, meshes[n])
		elif n == WB_OWN_HEAD_MESH and ResourceLoader.exists(WB_OWN_HEAD_ALBEDO):
			own_head = TitanBody.put(skeleton, null, meshes[n], "own_head")
			head_material = _wb_head_material(OWN_SHADER)
			own_head.material_override = head_material
		elif PLATE_PIECES.has(n) and pieces.has(n):
			TitanBody.put(skeleton, pieces[n], meshes[n])
			if TitanBody.is_cut(meshes[n]):
				cut_plates[n] = true
	# (the hide's material is his own body's now: his wrath and his life reach it as they reached the hide)
	hide_material = _wb_material(WB_OWN_ALBEDO, OWN_SHADER)
	hide.material_override = hide_material
	for n: String in cut_plates:
		var under := "under_" + n
		var of_head := meshes.has(under + "_of_head") and ResourceLoader.exists(WB_OWN_HEAD_ALBEDO)
		if of_head:
			under += "_of_head"
		var own := _wb_head_material(OWN_PLATE_SHADER) if of_head else _wb_material(WB_OWN_ALBEDO, OWN_PLATE_SHADER)
		plate_materials[n] = own
		(pieces[n] as MeshInstance3D).material_override = own
		if meshes.has(under):
			var u := TitanBody.put(skeleton, null, meshes[under], "under_" + n)
			u.material_override = head_material if of_head and head_material != null else hide_material
			u.visible = false
			unders[n] = u
	# (a plate the fit could not cut stays the rules' own, undrawn: the generated body wears its rock already)
	for n: String in PLATE_PIECES:
		if pieces.has(n) and not cut_plates.has(n):
			(pieces[n] as MeshInstance3D).layers = 0
	for n: String in WB_WORN_IN_OWN_BODY:
		if pieces.has(n):
			(pieces[n] as MeshInstance3D).visible = false
			(pieces[n] as MeshInstance3D).layers = 0
	return true


## How far forward (z) the skin of `mi` stands before `at`: the mean of its points within `reach` of `at` across
## (x, y), in the rest pose; `at.z` when none is that near.
static func _skin_before(mi: MeshInstance3D, at: Vector3, reach: float) -> float:
	if mi == null or mi.mesh == null:
		return at.z
	var sum := 0.0
	var n := 0
	for s in mi.mesh.get_surface_count():
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v in verts:
			if Vector2(v.x - at.x, v.y - at.y).length() < reach:
				sum += v.z
				n += 1
	return sum / float(n) if n > 0 else at.z


## His own body's picture under `shader`: dry stone, his wrath in its darkest seams.
func _wb_material(albedo: String, shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	m.set_shader_parameter(&"albedo_tex", load(albedo))
	m.set_shader_parameter(&"wet", WB_OWN_SHEEN)
	m.set_shader_parameter(&"storm_light", 0.0)
	m.set_shader_parameter(&"scar_gain", 0.0)
	m.set_shader_parameter(&"paint_gain", WB_OWN_PAINT_GAIN)
	m.set_shader_parameter(&"graft_gain", WB_OWN_GRAFT_GAIN)
	m.set_shader_parameter(&"wrath_glow", WB_OWN_WRATH_GLOW)
	m.set_shader_parameter(&"wrath", wrath)
	m.set_shader_parameter(&"life", life)
	return m


## The head's picture under `shader`: its eyes' cold light where the paint is bright and blue (marked on the vertices
## by the fit), as the modelled eyes glowed; it goes out with his life.
func _wb_head_material(shader: String) -> ShaderMaterial:
	var m := _wb_material(WB_OWN_HEAD_ALBEDO, shader)
	m.set_shader_parameter(&"storm_light", 1.0)
	m.set_shader_parameter(&"paint_glow", 1.0)
	m.set_shader_parameter(&"blue_from", 0.08)
	m.set_shader_parameter(&"blue_to", 0.22)
	m.set_shader_parameter(&"bright_from", 0.35)
	m.set_shader_parameter(&"glow_color", Color(0.7, 0.84, 1.0))
	m.set_shader_parameter(&"glow_energy", 1.6)
	return m


## His clips' names (his own library, not the Stormcaller's).
func clips() -> PackedStringArray:
	return WorldbreakerClips.clips()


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
		var hand_i := skeleton.find_bone("hand_" + s)
		if hand_i >= 0:
			var hb := skeleton.get_bone_global_rest(hand_i).basis
			_palm_local[s] = (hb.inverse() * palm_n).normalized()
			var ac: Array = h.get("across", [1, 0, 0])
			_across_local[s] = (hb.inverse() * Vector3(float(ac[0]), float(ac[1]), float(ac[2]))).normalized()
		var order := 0
		for f: String in FIST:
			# G1: the finger as a chain (wrap_sphere): its three bones, their fist degrees, curl axes and rest rotations,
			# the tip's length past the last joint, the spread's axis (the palm normal in the first bone's frame) and
			# which way it spreads (index -1 .. little finger +1; the thumb none)
			var chain := [[], [], [], [], 0.0, Vector3.UP, 0.0, f]
			for k in 3:
				var bn := "%s_%02d_%s" % [f, k + 1, s]
				var bi := skeleton.find_bone(bn)
				if bi < 0:
					chain = []
					break
				var gr := skeleton.get_bone_global_rest(bi)
				var dr := gr.basis.y.normalized()
				var ax := dr.cross(palm_n)
				(chain[0] as Array).append(bi)
				(chain[1] as Array).append(float((FIST[f] as Array)[k]))
				(chain[2] as Array).append((gr.basis.inverse() * ax).normalized() if ax.length() > 1e-4 else Vector3.RIGHT)
				(chain[3] as Array).append(skeleton.get_bone_rest(bi).basis.get_rotation_quaternion())
				if k == 0:
					chain[5] = (gr.basis.inverse() * palm_n).normalized()
				if k == 2:
					var prev := skeleton.get_bone_global_rest((chain[0] as Array)[1]).origin
					chain[4] = gr.origin.distance_to(prev) * 0.85
			if not chain.is_empty():
				chain[6] = 0.0 if f == "thumb" else [-1.0, -0.3, 0.3, 1.0][order]
				if f != "thumb":
					order += 1
				(_chains[s] as Array).append(chain)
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


# --------------------------------------------------------------------------- G1: grips shaped to what he holds

## G1 (decision G1-4): a hand closes on what it holds, not through it. F3's fingers curled one amount about one axis a
## joint (a fist), so round the boulder and the chain they passed into it. Now each finger of a hand that holds a boulder
## curls until it lies on the boulder's surface (wrap_sphere: its joints and tip solved against the sphere, no deeper
## than GRIP_CLEAR_M), spreading a little (GRIP_SPREAD_DEG) as a hand spreads round a ball, and the boulder is set
## against the palms (held_boulder: a sphere touching both); a hand on the chain closes to CHAIN_FIST of a fist and the
## chain runs through the fist's middle (chain_grip: the rig and FetterChains draw it from there).
const GRIP_CLEAR_M := 0.04          # (model metres: how near a finger may come to the boulder's surface)
const GRIP_SPREAD_DEG := 9.0
const CHAIN_FIST := 0.9
## The boulder's radius against the half distance between his palms (and its bounds, model metres).
const BOULDER_FIT := 0.94
const BOULDER_R_MIN := 2.2
const BOULDER_R_MAX := 3.6
## Each hand's fingers as chains (_install_fingers).
var _chains := {"l": [], "r": []}
var _palm_local := {"l": Vector3.BACK, "r": Vector3.BACK}
var _across_local := {"l": Vector3.RIGHT, "r": Vector3.RIGHT}
## What each hand holds now: "" (grip_of's fist or open hand), "boulder", "chain".
var holding := {"l": "", "r": ""}
## The finger curls (share of FIST, a joint each: [[a1, a2, a3], ...] per finger) the last wrap set - tests.
var wrap_curls := {"l": {}, "r": {}}


## A hand's palm normal (world: out of the palm, the way the fingers close).
func palm_normal(left: bool) -> Vector3:
	var sd := "l" if left else "r"
	var i := skeleton.find_bone("hand_" + sd) if skeleton != null else -1
	if i < 0:
		return Vector3.FORWARD
	return (skeleton.global_transform.basis * skeleton.get_bone_global_pose(i).basis * (_palm_local[sd] as Vector3)).normalized()


## The boulder in his hands now: between his palms, BOULDER_FIT of the half distance between them (it touches both),
## within BOULDER_R_MIN..MAX (the Heave's hold sets his hands that far apart).
func held_boulder() -> Dictionary:
	var pl := palm(true)
	var pr := palm(false)
	var k := skeleton.global_transform.basis.get_scale().x if skeleton != null else SCALE
	var r := clampf(pl.distance_to(pr) * 0.5 * BOULDER_FIT, BOULDER_R_MIN * k, BOULDER_R_MAX * k)
	return {"at": (pl + pr) * 0.5, "r": r}


## Where the last chain runs through his left fist while it holds it (the cast's swing, the haul), else INF.
func chain_grip() -> Vector3:
	if str(holding.l) != "chain" or skeleton == null:
		return Vector3.INF
	return fist_centre(true)


## The middle of a closed hand (world): between the palm and the fingers' middle joints.
func fist_centre(left: bool) -> Vector3:
	var sd := "l" if left else "r"
	var acc := palm(left)
	var n := 1.0
	for f: String in ["index", "middle", "ring"]:
		var i := skeleton.find_bone("%s_02_%s" % [f, sd])
		if i >= 0:
			acc += skeleton.global_transform * skeleton.get_bone_global_pose(i).origin
			n += 1.0
	return acc / n


## G1: sets what each hand holds for `clip` at `t` (the rig: the boulder in the Heave's hold, the chain in the cast
## and the haul) and shapes the hands to it; anything else keeps grip_of's fist or open hand.
func hold_for(clip_name: String, t: float) -> void:
	holding = {"l": "", "r": ""}
	var g := grip_of(clip_name, t)
	if clip_name == "heave" and g.x == 1 and g.y == 1 and t >= HELD_FROM_S and t < HELD_BOTH_TO_S:
		holding = {"l": "boulder", "r": "boulder"}
	elif clip_name in ["cast", "haul"] and g.x == 1:
		holding["l"] = "chain"
	if holding.l == "chain":
		_set_hand("l", CHAIN_FIST * grip_amount.x)
	if holding.l == "boulder" or holding.r == "boulder":
		var hb := held_boulder()
		for sd: String in ["l", "r"]:
			wrap_sphere(sd, hb.at, float(hb.r))


## The Heave's hold, both hands on the boulder (the rig's HELD_FROM until it lifts it over his right shoulder).
const HELD_FROM_S := 1.0
const HELD_BOTH_TO_S := 1.9


func _set_hand(sd: String, amount: float) -> void:
	for spec: Array in _chains[sd]:
		var bones: Array = spec[0]
		for k in 3:
			var i: int = bones[k]
			skeleton.set_bone_pose_rotation(i, (spec[3][k] as Quaternion) * Quaternion(spec[2][k] as Vector3,
				deg_to_rad(float(spec[1][k])) * amount))


## A finger's joints and tip (skeleton space) curled `a` of its fist from `hand` (the hand's posed global transform),
## spread `spread` degrees about the palm normal.
func _finger_points(spec: Array, hand: Transform3D, a: float, spread: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var g := hand
	for k in 3:
		var i: int = spec[0][k]
		var rest := skeleton.get_bone_rest(i)
		var q := (spec[3][k] as Quaternion) * Quaternion(spec[2][k] as Vector3, deg_to_rad(float(spec[1][k])) * a)
		if k == 0 and absf(spread) > 1e-4:
			q = Quaternion(spec[5] as Vector3, deg_to_rad(spread)) * q
		g = g * Transform3D(Basis(q), rest.origin)
		out.append(g.origin)
	out.append(g * Vector3(0, float(spec[4]), 0))
	return out


## G1: each finger of hand `sd` curled as far as it goes without passing into the sphere (world `centre`, `radius`).
func wrap_sphere(sd: String, centre: Vector3, radius: float) -> void:
	var hi := skeleton.find_bone("hand_" + sd)
	if hi < 0:
		return
	var hand := skeleton.get_bone_global_pose(hi)
	var inv := skeleton.global_transform.affine_inverse()
	var c := inv * centre
	var r := radius / maxf(skeleton.global_transform.basis.get_scale().x, 1e-4) + GRIP_CLEAR_M
	var out := {}
	for spec: Array in _chains[sd]:
		var spread := float(spec[6]) * GRIP_SPREAD_DEG
		var clear := func(a: float) -> bool:
			for p: Vector3 in _finger_points(spec, hand, a, spread):
				if p.distance_to(c) < r:
					return false
			return true
		var lo := -0.5
		var hi_a := 1.0
		var a := 1.0
		if not clear.call(hi_a):
			if not clear.call(lo):
				a = lo
			else:
				for _it in 8:
					var mid := (lo + hi_a) * 0.5
					if clear.call(mid):
						lo = mid
					else:
						hi_a = mid
				a = lo
		var bones: Array = spec[0]
		for k in 3:
			var q := (spec[3][k] as Quaternion) * Quaternion(spec[2][k] as Vector3, deg_to_rad(float(spec[1][k])) * a)
			if k == 0:
				q = Quaternion(spec[5] as Vector3, deg_to_rad(spread)) * q
			skeleton.set_bone_pose_rotation(bones[k], q)
		out[str(spec[7])] = a
	wrap_curls[sd] = out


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
	hold_for(clip_name, t)   # G1: shaped to the boulder or the chain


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
	quad.size = Vector2(8.0, 8.0) * SIZE   # (metres: the billboard drops his scale)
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
	for mat: ShaderMaterial in [skin_material, hide_material, rock_material, head_material]:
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
