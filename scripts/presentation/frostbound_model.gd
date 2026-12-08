class_name FrostboundModel
extends Node3D
## The Frostbound Titan (D1): his model as the asset pipeline made it (tools/giant/kit/frostbound.py), posed by clip and
## time - FrostboundRig poses it under his actor, the stills and the capture tours pose it alone. 28.0 m to the top of
## his head in his file; the model faces +Z.
##
##   FrostboundModel
##   └ Model                      assets/creatures/frostbound.glb
##     └ frostbound_rig           the armature
##       ├ Skeleton3D             23 bones (the people's): the clips (frostbound_clips.glb)
##       │ ├ frostbound           his body, frozen: the cold grey-blue skin rimed white, the frozen hide kilt
##       │ │                      (person.gdshader on his atlas)
##       │ ├ crown, pauldron_l, pauldron_r, serac, heart, gauntlet, greave_l, greave_r
##       │ │                      the breakable ice, each its own material (its fractures): the cairn-crown, the
##       │ │                      shoulders' ice, the serac crest on his back, the heart-ice, the ice fist, the greaves
##       │ └ beard, rime          the icicles of his jaw, his arms and his belt (gear)
##       └ AnimationPlayer        manual: pose(clip, time)
##
## Each plate shows its state alone: fractured as its ice wears (set_plate_crack), gone (set_plate_visible: the rig
## throws its shards). The heart's core pulses (set_heart_pulse).
##
## The titans' look (2026-12-06): when assets/creatures/frostbound_own.glb is there he wears a body of his own in place
## of `frostbound` (_wear_own_body: generated from the owner's sheet, fitted on this skeleton by
## tools/titans/fit_body.py): his ice is in its skin, and each plate is that skin's own part, cut out as a mesh in the
## plate's node with the bare skin under it (`unders`). The ice fist is the sheet's too: the ice over his right forearm
## and fist, one block on the forearm, with a bare arm and hand under it. The modelled beard and rime are in the skin
## and not drawn.

const CREATURE := "frostbound"
const MODEL_NAME := "Model"
const LIBRARY := &"frostbound"
const SHADER := "res://assets/shaders/ice_plate.gdshader"
## Look step 1: his body - his palette atlas, and ice over his skin from the relief map (frostbound_relief.py).
const BODY_SHADER := "res://assets/shaders/frostbound_body.gdshader"
## Look step 2: the scanned ice (veins as cracks deep in it, clouded and clear ice, its relief) on his body and his
## plates: [its share, its tiles over the UVs] (the body's atlas spans him; a plate's UVs repeat its stone maps).
const ICE_SCAN := "res://assets/scans/ice.png"
const BODY_SCAN := [1.0, 9.0]
const PLATE_SCAN := [1.0, 1.6]
const PLATES := ["crown", "pauldron_l", "pauldron_r", "serac", "heart", "gauntlet", "greave_l", "greave_r"]
const GEAR := ["beard", "rime"]
const CRACK_AT := 0.6
const BADLY_AT := 0.3
const CRACKED := 0.5
const BADLY_CRACKED := 0.9
## His colours: a cold grey-blue skin (the bake's skin band times this), the frost-white of his scalp, the frozen hide.
const PALETTE := {"skin": "#a3b2bf", "hair": "#d8e0e6", "cloth": "#5a5650", "faction": "#4a5058"}
const ICE_TONE := Color(1.0, 1.0, 1.0)
## The titans' look (2026-12-06): a body of his own - generated from the owner's concept sheet and fitted on this
## skeleton by tools/titans/fit_body.py (assets/creatures/PROVENANCE.md) - worn in place of the modelled one when its
## files are there, as the Stormcaller wears his (StormcallerModel._wear_own_body; the same shader: its rain's sheen is
## his ice's).
const OWN_SCENE := "res://assets/creatures/frostbound_own.glb"
const OWN_MESH := "frostbound_own"
const OWN_ALBEDO := "res://assets/creatures/frostbound_own_albedo.png"
const OWN_HEAD_MESH := "frostbound_own_head"
const OWN_HEAD_ALBEDO := "res://assets/creatures/frostbound_own_head_albedo.png"
const OWN_SHADER := "res://assets/shaders/storm_body.gdshader"
const OWN_PLATE_SHADER := "res://assets/shaders/storm_body_plate.gdshader"
## His own body wears these in itself (the cairn-crown, the shoulders' ice, the serac, the heart-ice, the wrapped
## shins, his beard and the rime on him are modelled and painted into it). A plate the body's file carries cut out of
## its skin (tools/titans/plates.py) takes the modelled plate's place and is drawn; any other of these stays for the
## rules and is not drawn. The ice fist is not among them: cut from the skin it is drawn as every cut plate is, and a
## file without it keeps the modelled fist on his hand.
const WORN_IN_OWN_BODY := ["crown", "pauldron_l", "pauldron_r", "serac", "heart", "greave_l", "greave_r", "beard", "rime"]
## The bone a plate cut from his own skin rides as one block, where that is not the modelled plate's (the manifest's):
## the sheet's ice fist cases forearm and fist together, so it rides the forearm and does not bend at the wrist.
const OWN_PLATE_BONE := {"gauntlet": "lowerarm_r"}
## (his cracks' cells against the Stormcaller's: he is five sixths as tall; ice splits wider than bronze)
const OWN_CRACK_SCALE := 0.82
const OWN_CRACK_WIDTH := 1.6
## (ice splits white - a fracture's faces inside it catch the light - with the ice beside it in its shade)
const OWN_CRACK_COLOR := Color(0.9, 0.96, 1.0)
const OWN_CRACK_LIP := 0.5
## (his sheet's pale ice under the game's sun)
const OWN_PAINT_GAIN := 0.8
## (the sheen of ice on all of him: the storm shader's rain, a cold sky in it)
const OWN_SHEEN := 0.75
const OWN_RIM := Color(0.74, 0.88, 1.0)
## (the heart-ice's light, and his eyes')
const OWN_LIGHT := Color(0.42, 0.84, 1.0)
## (the heart-ice: how much bluer than red its paint is where it begins to burn and where it burns whole - his skin is
##  a grey a little blue itself - how bright that paint must be, and the light's strength)
const OWN_HEART_BLUE := Vector2(0.08, 0.2)
const OWN_HEART_BRIGHT := 0.15
const OWN_HEART_ENERGY := 0.6

var model: Node3D = null
var skeleton: Skeleton3D = null
var body: MeshInstance3D = null
var player: AnimationPlayer = null
var pieces := {}          # node name -> MeshInstance3D
var body_material: ShaderMaterial = null
var ice_material: ShaderMaterial = null
var plate_materials := {}
var plate_cracks := {}
var clip := ""
var clip_time := 0.0
## True when he wears a body of his own (the titans' look), false when the modelled one.
var own_body := false
## Set false before he is built to keep the modelled body (the before-and-after: tools/titans/compare_cinder.gd).
var wear_own_body := true
## His own head (a generated bust on the skeleton) and its material, when his own body's file carries one.
var own_head: MeshInstance3D = null
var head_material: ShaderMaterial = null
## How far his own head sits from the modelled one (model space, the rest pose; the file's head_shift).
var head_shift := Vector3.ZERO
## His own body's plates that are cut out of its skin (tools/titans/plates.py): drawn, each hidden when it breaks ...
var cut_plates := {}
## ... and what is under each (plate name -> MeshInstance3D: bare skin, shown once the plate is gone).
var unders := {}
## His own skin's ice fist: its middle in the forearm bone's rest frame (fist_centre), when the fist is a cut plate.
var own_fist := false
var own_fist_local := Vector3.ZERO


func _ready() -> void:
	if model == null:
		build()


static func entry() -> Dictionary:
	return BruteRig.creature_index().get(CREATURE, {})


static func facts() -> Dictionary:
	BruteRig.creature_index()
	return BruteRig._facts.get(CREATURE, {})


static func clip_keys() -> Dictionary:
	return entry().get("clip_keys", {})


## Loads the model and its clips and sets the materials; false when the asset is missing.
func build() -> bool:
	var e := entry()
	if e.is_empty() or not ResourceLoader.exists(str(e.get("scene", ""))):
		push_warning("FrostboundModel: the asset is missing (tools/giant/build_people.py --frostbound)")
		return false
	model = (load(str(e.scene)) as PackedScene).instantiate() as Node3D
	model.name = MODEL_NAME
	add_child(model)
	var piece_names: Dictionary = e.get("pieces", {})
	var far := str(((e.get("variants", {}) as Dictionary).get(CREATURE, {}) as Dictionary).get("far", CREATURE + "_far"))
	for mi: Node in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var n := str(m.name)
		if n == CREATURE:
			body = m
		elif piece_names.has(n):
			pieces[n] = m
		elif n == far:
			m.visible = false
	if body == null:
		return false
	skeleton = body.get_node_or_null(body.skeleton) as Skeleton3D
	skeleton.name = "Skeleton3D"
	body_material = _person_material(e)
	ice_material = ice_material_of(e)
	body.material_override = body_material
	for n: String in pieces:
		var own := ice_material
		if n in PLATES:
			own = ice_material.duplicate() as ShaderMaterial
			plate_materials[n] = own
		(pieces[n] as MeshInstance3D).material_override = own
	if wear_own_body:
		own_body = _wear_own_body()
	player = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	skeleton.get_parent().add_child(player)
	player.root_node = NodePath("..")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var lib := BruteRig.clip_library(CREATURE)
	if lib != null:
		player.add_animation_library(LIBRARY, lib)
	pose("idle", 0.0)
	return true


func _person_material(e: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	# look step 1: the ice body where his relief map is shipped (the person shader without it)
	var relief := str(e.get("relief", ""))
	var iced := ResourceLoader.exists(relief)
	m.shader = TitanBody.kept_shader(BODY_SHADER if iced else PersonModel.PERSON_SHADER)
	if iced:
		m.set_shader_parameter(&"relief_tex", load(relief))
		_scan(m, BODY_SCAN)
	for key: String in ["albedo", "normal", "orm"]:
		if ResourceLoader.exists(str(e.get(key, ""))):
			m.set_shader_parameter(StringName(key + "_tex"), load(str(e[key])))
	if ResourceLoader.exists(str(e.get("orm", ""))):
		m.set_shader_parameter(&"band_tex", load(str(e.orm)))
	for band: String in ["skin", "hair", "cloth", "faction"]:
		m.set_shader_parameter(StringName(band + "_color"), Color.html(str(PALETTE[band])))
	return m


## His own body on his skeleton (TitanBody): OWN_SCENE's body in place of the modelled one, its head a mesh of its
## own, both in their own painted pictures; a mesh named as one of his plates takes that plate's place - the plate cut
## out of the generated skin (drawn, with the bare skin under it waiting unseen). What the body wears in itself and is
## not such a cut is not drawn (WORN_IN_OWN_BODY: layers 0, so `visible`, the rules' own switch, is untouched). False,
## and nothing changed, when a file is missing.
func _wear_own_body() -> bool:
	if not (ResourceLoader.exists(OWN_ALBEDO) and ResourceLoader.exists(OWN_SHADER)):
		return false
	var read := TitanBody.read(OWN_SCENE, skeleton)
	var meshes: Dictionary = read.get("meshes", {})
	if not meshes.has(OWN_MESH):
		return false
	head_shift = read.get("head_shift", Vector3.ZERO)
	for n: String in meshes:
		if n == OWN_MESH:
			TitanBody.put(skeleton, body, meshes[n])
		elif n == OWN_HEAD_MESH and ResourceLoader.exists(OWN_HEAD_ALBEDO):
			own_head = TitanBody.put(skeleton, null, meshes[n], "own_head")
			head_material = _own_material(OWN_HEAD_ALBEDO)
			# (his eyes: on the face the paint's bright blue burns, as the Stormcaller's does)
			head_material.set_shader_parameter(&"paint_glow", 1.0)
			head_material.set_shader_parameter(&"storm_light", 1.0)
			own_head.material_override = head_material
		elif n in PLATES and pieces.has(n):
			TitanBody.put(skeleton, pieces[n], meshes[n])
			if TitanBody.is_cut(meshes[n]):
				cut_plates[n] = true
	body_material = _own_material(OWN_ALBEDO)
	body.material_override = body_material
	# a plate cut out of the generated skin is drawn - in the skin's own paint, with its own cracks - and what is
	# under it (under_<plate>: bare skin) waits unseen until it breaks
	# (a plate cut from the head's mesh - his cairn-crown - wears the head's picture; its under-mesh says so in its name)
	for n: String in cut_plates:
		var under := "under_" + n
		var of_head := meshes.has(under + "_of_head") and ResourceLoader.exists(OWN_HEAD_ALBEDO)
		if of_head:
			under += "_of_head"
		var own := _own_material(OWN_HEAD_ALBEDO if of_head else OWN_ALBEDO, OWN_PLATE_SHADER)
		if n == "heart":
			# (the heart-ice is lit through, brighter with his pulse: what of this plate is painted blue - the cut
			#  takes a rim of grey skin with it, which stays dark - and not so bright that its facets burn out)
			own.set_shader_parameter(&"plate_light", 1.0)
			own.set_shader_parameter(&"paint_glow", 1.0)
			own.set_shader_parameter(&"blue_from", OWN_HEART_BLUE.x)
			own.set_shader_parameter(&"blue_to", OWN_HEART_BLUE.y)
			own.set_shader_parameter(&"bright_from", OWN_HEART_BRIGHT)
			own.set_shader_parameter(&"glow_energy", OWN_HEART_ENERGY)
		plate_materials[n] = own
		(pieces[n] as MeshInstance3D).material_override = own
		if meshes.has(under):
			var u := TitanBody.put(skeleton, null, meshes[under], "under_" + n)
			u.material_override = head_material if of_head and head_material != null else body_material
			u.visible = false
			unders[n] = u
	for n: String in WORN_IN_OWN_BODY:
		if pieces.has(n) and not cut_plates.has(n):
			(pieces[n] as MeshInstance3D).layers = 0
	if cut_plates.has("gauntlet"):
		_find_own_fist(pieces["gauntlet"] as MeshInstance3D)
	return true


## Where his own skin's ice fist is: the middle of what the plate's mesh has past the wrist (the rest pose), kept in
## the forearm bone's rest frame - the block rides that bone.
func _find_own_fist(mi: MeshInstance3D) -> void:
	var fore := skeleton.find_bone(str(OWN_PLATE_BONE["gauntlet"]))
	var hand := skeleton.find_bone("hand_r")
	if mi == null or mi.mesh == null or fore < 0 or hand < 0:
		return
	var wrist := skeleton.get_bone_global_rest(hand).origin
	var along := (wrist - skeleton.get_bone_global_rest(fore).origin).normalized()
	var sum := Vector3.ZERO
	var count := 0
	for v: Vector3 in mi.mesh.get_faces():
		var p := mi.transform * v
		if (p - wrist).dot(along) > 0.0:
			sum += p
			count += 1
	if count == 0:
		return
	own_fist_local = skeleton.get_bone_global_rest(fore).affine_inverse() * (sum / float(count))
	own_fist = true


## His own body's picture under `shader` (the Stormcaller's body shader: its rain's sheen is the ice's, nothing marked
## for the storm's light, the light it has his cold blue).
func _own_material(albedo: String, shader := OWN_SHADER) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TitanBody.kept_shader(shader)
	m.set_shader_parameter(&"albedo_tex", load(albedo))
	m.set_shader_parameter(&"wet", OWN_SHEEN)
	m.set_shader_parameter(&"rim_color", OWN_RIM)
	m.set_shader_parameter(&"storm_light", 0.0)
	m.set_shader_parameter(&"scar_gain", 0.0)
	m.set_shader_parameter(&"paint_gain", OWN_PAINT_GAIN)
	m.set_shader_parameter(&"graft_gain", OWN_PAINT_GAIN)
	m.set_shader_parameter(&"glow_color", OWN_LIGHT)
	m.set_shader_parameter(&"stone_color", OWN_LIGHT)
	m.set_shader_parameter(&"crack_width", OWN_CRACK_WIDTH)
	m.set_shader_parameter(&"crack_scale", OWN_CRACK_SCALE)
	m.set_shader_parameter(&"crack_color", OWN_CRACK_COLOR)
	m.set_shader_parameter(&"crack_lip", OWN_CRACK_LIP)
	return m


## Look step 2: the scanned ice (assets/scans/ice.png) on a material of his: the scan's share, its tiles over the UVs.
static func _scan(m: ShaderMaterial, at: Array) -> void:
	if ResourceLoader.exists(ICE_SCAN):
		m.set_shader_parameter(&"scan_tex", load(ICE_SCAN))
		m.set_shader_parameter(&"scan_mix", float(at[0]))
		m.set_shader_parameter(&"scan_scale", float(at[1]))


## His ice's material: the ice shader on Stoneback's stone maps (the Frostbound set's pieces share it).
static func ice_material_of(e: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TitanBody.kept_shader(SHADER)
	for key: String in ["albedo", "normal"]:
		var path := str(e.get("ice_" + key, ""))
		if ResourceLoader.exists(path):
			m.set_shader_parameter(StringName(key + "_tex"), load(path))
	m.set_shader_parameter(&"tone", ICE_TONE)
	_scan(m, PLATE_SCAN)
	return m


# --------------------------------------------------------------------------- poses

func clips() -> PackedStringArray:
	return player.get_animation_library(LIBRARY).get_animation_list() if player != null and player.has_animation_library(LIBRARY) else PackedStringArray()


func clip_length(name: String) -> float:
	return BruteRig.clip_length(CREATURE, name)


func has_clip(name: String) -> bool:
	return player != null and player.has_animation(StringName(String(LIBRARY) + "/" + name))


## Poses the skeleton at `t` seconds of `name` (now: the skeleton is updated before this returns).
func pose(name: String, t: float) -> void:
	if player == null or not player.has_animation_library(LIBRARY):
		return
	var full := StringName(String(LIBRARY) + "/" + name)
	if not player.has_animation(full):
		push_warning("FrostboundModel: no clip %s" % name)
		return
	clip = name
	clip_time = clampf(t, 0.0, clip_length(name))
	player.play(full)
	player.seek(clip_time, true)
	player.advance(0.0)


# --------------------------------------------------------------------------- the plates

func plate_names() -> PackedStringArray:
	var out := PackedStringArray()
	for n: String in PLATES:
		if pieces.has(n):
			out.append(n)
	return out


func set_plate_visible(name: String, on: bool) -> void:
	if pieces.has(name):
		(pieces[name] as MeshInstance3D).visible = on
	if unders.has(name):
		(unders[name] as MeshInstance3D).visible = not on


func plate_visible(name: String) -> bool:
	return pieces.has(name) and (pieces[name] as MeshInstance3D).visible


## Plate `name` fractured: 0 whole, CRACKED (about half its ice gone), BADLY_CRACKED (little left).
func set_plate_crack(name: String, amount: float) -> void:
	var m: ShaderMaterial = plate_materials.get(name)
	if m == null:
		return
	plate_cracks[name] = amount
	m.set_shader_parameter(&"crack", clampf(amount, 0.0, 1.0))


func plate_crack(name: String) -> float:
	return float(plate_cracks.get(name, 0.0))


static func crack_for(frac: float) -> float:
	if frac > CRACK_AT:
		return 0.0
	return CRACKED if frac > BADLY_AT else BADLY_CRACKED


func set_plates(on: bool) -> void:
	for n in plate_names():
		set_plate_visible(n, on)


## The heart's core's light (0..1: his cold welling up as he draws breath or gathers his nova).
func set_heart_pulse(amount: float) -> void:
	var m: ShaderMaterial = plate_materials.get("heart")
	if m != null:
		# (the modelled heart's shader calls it `pulse`; cut out of his own skin it is the storm shader's `charge`)
		m.set_shader_parameter(&"charge" if cut_plates.has("heart") else &"pulse", clampf(amount, 0.0, 1.0))


func piece(name: String) -> MeshInstance3D:
	return pieces.get(name)


static func piece_bone(name: String) -> String:
	return str(((entry().get("pieces", {}) as Dictionary).get(name, {}) as Dictionary).get("bone", "spine_02"))


func bone_position(bone: String) -> Vector3:
	var i := skeleton.find_bone(bone) if skeleton != null else -1
	return skeleton.global_transform * skeleton.get_bone_global_pose(i).origin if i >= 0 else global_position


func bone_motion(bone: String) -> Transform3D:
	var i := skeleton.find_bone(bone) if skeleton != null else -1
	if i < 0:
		return Transform3D.IDENTITY
	var now := skeleton.global_transform * skeleton.get_bone_global_pose(i)
	var rest := skeleton.global_transform * skeleton.get_bone_global_rest(i)
	return now * rest.affine_inverse()


## A piece's mesh posed now (its bone's rigid motion over its rest: the rigid fist exactly, a plate coarsely).
func piece_transform(name: String) -> Transform3D:
	var mi := piece(name)
	if mi == null:
		return global_transform
	var bone := str(OWN_PLATE_BONE[name]) if cut_plates.has(name) and OWN_PLATE_BONE.has(name) else piece_bone(name)
	return bone_motion(bone) * mi.global_transform


func piece_centre(name: String) -> Vector3:
	var mi := piece(name)
	if mi == null or mi.mesh == null:
		return global_position + Vector3.UP * 14.0
	return piece_transform(name) * mi.mesh.get_aabb().get_center()


## The ice fist's mass's centre in the world (the manifest's mass_local in the right hand's frame; his own skin's fist
## where it is, on his forearm).
func fist_centre() -> Vector3:
	if own_fist and skeleton != null:
		var f := skeleton.find_bone(str(OWN_PLATE_BONE["gauntlet"]))
		return skeleton.global_transform * (skeleton.get_bone_global_pose(f) * own_fist_local)
	var local: Array = ((entry().get("pieces", {}) as Dictionary).get("gauntlet", {}) as Dictionary).get("mass_local",
		[0, 0, 0])
	var i := skeleton.find_bone("hand_r") if skeleton != null else -1
	if i < 0:
		return global_position
	return skeleton.global_transform * (skeleton.get_bone_global_pose(i) * Vector3(float(local[0]), float(local[1]),
		float(local[2])))


## His mouth (the breath's source): the head bone's position pushed forward and down a little.
func mouth() -> Vector3:
	var i := skeleton.find_bone("head") if skeleton != null else -1
	if i < 0:
		return global_position + Vector3.UP * 24.0
	var t := skeleton.global_transform * skeleton.get_bone_global_pose(i)
	return t * Vector3(0.0, 0.6, 1.4)
