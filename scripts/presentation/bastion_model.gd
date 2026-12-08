class_name BastionModel
extends Node3D
## The Broken Warden (C2): his model as the asset pipeline made it (tools/giant/kit/bastion.py), posed by clip and
## time - BastionRig poses it under his actor, the stills and the capture tours pose it alone. 22.4 m to the top of his
## head in his file; the model faces +Z.
##
##   BastionModel
##   └ Model                      assets/creatures/bastion.glb
##     └ bastion_rig              the armature
##       ├ Skeleton3D             23 bones (the people's): the clips (bastion_clips.glb)
##       │ ├ bastion              his body, the old wound down his right side, the hide kilt (person.gdshader on his
##       │ │                      atlas)
##       │ ├ shield               the wall-shield on his left hand (ashlar, merlons, an arrow slit; the gate's oak and
##       │ │                      iron at its back): Stoneback's stone texture
##       │ ├ pauldron_l, back, helm, mend, greave_l, greave_r
##       │ │                      the breakable plates, each its own material (its cracks): the battlement pauldron,
##       │ │                      the portcullis, the tower-cap helm, the mend's iron, the mason's greaves
##       │ ├ pauldron_r           the split right shoulder-slab and its staples (armour only)
##       │ └ bar                  the gate's bar (the Ogre King's oak texture)
##       └ AnimationPlayer        manual: pose(clip, time)
##
## Each plate shows its state alone: cracked as its stone wears (set_plate_crack), gone (set_plate_visible: the rig
## drops a copy of it; the shield's copy stays where it fell).
##
## The titans' look (2026-12-06): when assets/creatures/bastion_own.glb is there he wears a body of his own in place
## of `bastion` (_wear_own_body: generated from the owner's sheet, fitted on this skeleton by tools/titans/fit_body.py):
## his stone and iron are in its skin, and each plate but the shield is that skin's own part, cut out as a mesh in the
## plate's node with the bare skin under it (`unders`). The shield and the bar stay the modelled ones; pauldron_r is
## in the skin and not drawn.

const CREATURE := "bastion"
const MODEL_NAME := "Model"
const LIBRARY := &"bastion"
const SHADER := "res://assets/shaders/stone_plate.gdshader"
const PLATES := ["shield", "pauldron_l", "back", "helm", "mend", "greave_l", "greave_r"]
const CRACK_AT := 0.6
const BADLY_AT := 0.3
const CRACKED := 0.5
const BADLY_CRACKED := 0.9
## His colours: a weathered, sun-dark skin (the bake's skin band times this), dark hair, the hide kilt.
const PALETTE := {"skin": "#9a7d6a", "hair": "#2c241f", "cloth": "#5b4a38", "faction": "#4f4840"}
const STONE_TONE := Color(0.98, 0.96, 0.92)
const OAK_TONE := Color(0.86, 0.80, 0.74)
## The clips that hold the bar two-handed (the shield gone).
const TWO_HANDED := ["idle2", "walk2", "run2", "rearm", "smash2", "sweep2"]
## The titans' look (2026-12-06): a body of his own - generated from the owner's concept sheet and fitted on this
## skeleton by tools/titans/fit_body.py (assets/creatures/PROVENANCE.md) - worn in place of the modelled one when its
## files are there, as the Stormcaller wears his (StormcallerModel._wear_own_body; the same shader, dry).
const OWN_SCENE := "res://assets/creatures/bastion_own.glb"
const OWN_MESH := "bastion_own"
const OWN_ALBEDO := "res://assets/creatures/bastion_own_albedo.png"
const OWN_HEAD_MESH := "bastion_own_head"
const OWN_HEAD_ALBEDO := "res://assets/creatures/bastion_own_head_albedo.png"
const OWN_SHADER := "res://assets/shaders/storm_body.gdshader"
const OWN_PLATE_SHADER := "res://assets/shaders/storm_body_plate.gdshader"
## His own body wears these in itself (the battlement, the split slab, the portcullis, the tower-cap, the harness over
## his old wound and the shin plates are modelled and painted into it). A plate the body's file carries cut out of its
## skin (tools/titans/plates.py) takes the modelled plate's place and is drawn; any other of these stays for the rules
## and is not drawn. The wall-shield and the gate's bar stay in his hands.
const WORN_IN_OWN_BODY := ["pauldron_l", "pauldron_r", "back", "helm", "mend", "greave_l", "greave_r"]
## (his cracks' cells against the Stormcaller's: he is two thirds as tall)
const OWN_CRACK_SCALE := 0.68
## (and they gape: stone and old iron split wider than the Stormcaller's bronze)
const OWN_CRACK_WIDTH := 2.2
## (his sheet's pale stone and warm skin under the game's sun)
const OWN_PAINT_GAIN := 0.8

var model: Node3D = null
var skeleton: Skeleton3D = null
var body: MeshInstance3D = null
var player: AnimationPlayer = null
var pieces := {}          # node name -> MeshInstance3D
var body_material: ShaderMaterial = null
var stone_material: ShaderMaterial = null
var oak_material: ShaderMaterial = null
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
		push_warning("BastionModel: the asset is missing (tools/giant/build_people.py --bastion)")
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
	stone_material = stone_material_of(e)
	oak_material = oak_material_of(e)
	body.material_override = body_material
	for n: String in pieces:
		var own := oak_material if n == "bar" else stone_material
		if n in PLATES:
			own = stone_material.duplicate() as ShaderMaterial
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
	m.shader = TitanBody.kept_shader(PersonModel.PERSON_SHADER)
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
## out of the generated skin (drawn, with the bare skin under it waiting unseen), or the modelled one moved out onto
## the broader body. What the body wears in itself and is not such a cut is not drawn (WORN_IN_OWN_BODY: layers 0, so
## `visible`, the rules' own switch, is untouched). False, and nothing changed, when a file is missing.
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
			own_head.material_override = head_material
		elif n in PLATES and pieces.has(n):
			TitanBody.put(skeleton, pieces[n], meshes[n])
			if TitanBody.is_cut(meshes[n]):
				cut_plates[n] = true
	body_material = _own_material(OWN_ALBEDO)
	body.material_override = body_material
	# a plate cut out of the generated skin is drawn - in the skin's own paint, with its own cracks - and what is
	# under it (under_<plate>: bare skin) waits unseen until it breaks
	# (a plate cut from the head's mesh - his tower-cap - wears the head's picture; its under-mesh says so in its name)
	for n: String in cut_plates:
		var under := "under_" + n
		var of_head := meshes.has(under + "_of_head") and ResourceLoader.exists(OWN_HEAD_ALBEDO)
		if of_head:
			under += "_of_head"
		var own := _own_material(OWN_HEAD_ALBEDO if of_head else OWN_ALBEDO, OWN_PLATE_SHADER)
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
	return true


## His own body's picture under `shader` (the Stormcaller's body shader, dry: no rain's sheen, no storm in it).
func _own_material(albedo: String, shader := OWN_SHADER) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TitanBody.kept_shader(shader)
	m.set_shader_parameter(&"albedo_tex", load(albedo))
	m.set_shader_parameter(&"wet", 0.0)
	m.set_shader_parameter(&"storm_light", 0.0)
	m.set_shader_parameter(&"scar_gain", 0.0)
	m.set_shader_parameter(&"paint_gain", OWN_PAINT_GAIN)
	m.set_shader_parameter(&"graft_gain", OWN_PAINT_GAIN)
	m.set_shader_parameter(&"crack_width", OWN_CRACK_WIDTH)
	m.set_shader_parameter(&"roughness", 0.9)
	m.set_shader_parameter(&"crack_scale", OWN_CRACK_SCALE)
	return m


## His stone's material: the stone shader on Stoneback's stone texture (the Bastion set's pieces share it).
static func stone_material_of(e: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TitanBody.kept_shader(SHADER)
	for key: String in ["albedo", "normal"]:
		var path := str(e.get("stone_" + key, ""))
		if ResourceLoader.exists(path):
			m.set_shader_parameter(StringName(key + "_tex"), load(path))
	m.set_shader_parameter(&"tone", STONE_TONE)
	return m


## The bar's oak: the stone shader on the Ogre King's oak texture.
static func oak_material_of(e: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TitanBody.kept_shader(SHADER)
	for key: String in ["albedo", "normal"]:
		var path := str(e.get("oak_" + key, ""))
		if ResourceLoader.exists(path):
			m.set_shader_parameter(StringName(key + "_tex"), load(path))
	m.set_shader_parameter(&"tone", OAK_TONE)
	m.set_shader_parameter(&"roughness_value", 0.85)
	m.set_shader_parameter(&"macro_strength", 0.3)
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
		push_warning("BastionModel: no clip %s" % name)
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


## Plate `name` cracked: 0 whole, CRACKED (about half its stone gone), BADLY_CRACKED (little left).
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


## A piece's mesh posed now (its bone's rigid motion over its rest: the rigid shield and bar exactly, a plate coarsely).
func piece_transform(name: String) -> Transform3D:
	var mi := piece(name)
	if mi == null:
		return global_transform
	return bone_motion(piece_bone(name)) * mi.global_transform


func piece_centre(name: String) -> Vector3:
	var mi := piece(name)
	if mi == null or mi.mesh == null:
		return global_position + Vector3.UP * 12.0
	return piece_transform(name) * mi.mesh.get_aabb().get_center()


## A point the manifest gives in a hand's bone frame (the bar's tip and butt), in the world.
func hand_point(piece_name: String, key: String, bone: String) -> Vector3:
	var local: Array = ((entry().get("pieces", {}) as Dictionary).get(piece_name, {}) as Dictionary).get(key, [0, 0, 0])
	var i := skeleton.find_bone(bone) if skeleton != null else -1
	if i < 0:
		return global_position
	return skeleton.global_transform * (skeleton.get_bone_global_pose(i) * Vector3(float(local[0]), float(local[1]),
		float(local[2])))


func bar_tip() -> Vector3:
	return hand_point("bar", "tip_local", "hand_r")
