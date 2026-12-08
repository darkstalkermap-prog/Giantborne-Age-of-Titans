class_name StormcallerModel
extends Node3D
## The Stormcaller (D2): his model as the asset pipeline made it (tools/giant/kit/stormcaller.py), posed by clip and
## time - StormcallerRig poses it under his actor, the stills and the capture tours pose it alone. 34.0 m to the top of
## his head in his file (36.7 m to his crown's tines, 37-40 m to the storm-rod's fork); the model faces +Z.
##
##   StormcallerModel
##   └ Model                      assets/creatures/stormcaller.glb
##     └ stormcaller_rig          the armature
##       ├ Skeleton3D             23 bones (the people's): the clips (stormcaller_clips.glb)
##       │ ├ stormcaller          his body: slate-grey skin drenched, the lightning's pale branching scars, the sodden
##       │ │                      hide kilt (person.gdshader on his atlas)
##       │ ├ crown, pauldron_l, pauldron_r, bell, lodestone, bracer, greave_l, greave_r
##       │ │                      the breakable bronze, each its own material (its cracks): the copper crown and its
##       │ │                      tines, the shoulders' bronze, the great bell on his back, the lodestone in his breast,
##       │ │                      the wire-bound bracer of his rod arm, the greaves
##       │ └ rod, beard           the storm-rod (rigid to the right hand) and his braided beard (gear)
##       └ AnimationPlayer        manual: pose(clip, time)
##
## Each plate shows its state alone: split as its bronze wears (set_plate_crack), gone (set_plate_visible: the rig
## throws its pieces). The storm's light in him - the lodestone's veins, the tines and the fork's points - burns with
## set_charge (his calls, his chain, his ring).

const CREATURE := "stormcaller"
const MODEL_NAME := "Model"
const LIBRARY := &"stormcaller"
const SHADER := "res://assets/shaders/storm_plate.gdshader"
const PLATES := ["crown", "pauldron_l", "pauldron_r", "bell", "lodestone", "bracer", "greave_l", "greave_r"]
const GEAR := ["rod", "beard"]
const CRACK_AT := 0.6
const BADLY_AT := 0.3
const CRACKED := 0.5
const BADLY_CRACKED := 0.9
## His colours: a slate-grey skin (the bake's skin band times this), dark wet hair, the sodden hide.
const PALETTE := {"skin": "#a8a8a6", "hair": "#2e2f33", "cloth": "#4c4a47", "faction": "#3e4652"}
const METAL_TONE := Color(1.0, 1.0, 1.0)
## The titans' look (2026-12-06, after the Cinder pilot): a body of his own - generated from the owner's concept sheet
## and fitted on this skeleton by tools/titans/fit_body.py (assets/creatures/PROVENANCE.md) - worn in place of the
## modelled one when its files are there. Only the Stormcaller himself wears this one: the titans built on his model
## (CinderModel, HollowModel, WorldbreakerModel) have bodies of their own.
const OWN_SCENE := "res://assets/creatures/stormcaller_own.glb"
const OWN_MESH := "stormcaller_own"
const OWN_ALBEDO := "res://assets/creatures/stormcaller_own_albedo.png"
const OWN_HEAD_MESH := "stormcaller_own_head"
const OWN_HEAD_ALBEDO := "res://assets/creatures/stormcaller_own_head_albedo.png"
const OWN_SHADER := "res://assets/shaders/storm_body.gdshader"
## (the same paint drawn on both faces: a plate cut out of the skin is a shell, and its fallen copy lies hollow side up)
const OWN_PLATE_SHADER := "res://assets/shaders/storm_body_plate.gdshader"
## His own body wears these in itself (the crown, the bronze, the bell, the lodestone and his beard are modelled and
## painted into it). A plate the body's file carries cut out of its skin (tools/titans/plates.py: cut_plates) takes the
## modelled plate's place and is drawn; any other of these stays for the rules - where a blow lands - and is not drawn.
## The storm-rod stays in his hand.
const WORN_IN_OWN_BODY := ["crown", "pauldron_l", "pauldron_r", "bell", "lodestone", "bracer", "greave_l", "greave_r", "beard"]

var model: Node3D = null
var skeleton: Skeleton3D = null
var body: MeshInstance3D = null
var player: AnimationPlayer = null
var pieces := {}          # node name -> MeshInstance3D
var body_material: ShaderMaterial = null
var metal_material: ShaderMaterial = null
var plate_materials := {}
var plate_cracks := {}
var clip := ""
var clip_time := 0.0
var charge := 0.0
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
# The last value each per-frame state setter (charge, life, heat ...) sent to the materials and lights, by key: the rigs
# call them every frame, and an unchanged value is not sent again (build() forgets them with its new materials).
var _sent := {}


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
	_sent.clear()
	var e := entry()
	if e.is_empty() or not ResourceLoader.exists(str(e.get("scene", ""))):
		push_warning("StormcallerModel: the asset is missing (tools/giant/build_people.py --stormcaller)")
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
	metal_material = metal_material_of(e)
	body.material_override = body_material
	for n: String in pieces:
		var own := metal_material
		if n in PLATES:
			own = metal_material.duplicate() as ShaderMaterial
			plate_materials[n] = own
		(pieces[n] as MeshInstance3D).material_override = own
	if wear_own_body and get_script() == StormcallerModel:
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
## own, both under storm_body.gdshader on their own painted pictures; a mesh named as one of his plates takes that
## plate's place - the plate cut out of the generated skin (drawn, with the bare skin under it waiting unseen), or the
## modelled one moved out onto the broader body. What the body wears in itself and is not such a cut is not drawn
## (WORN_IN_OWN_BODY: layers 0, so `visible`, the rules' own switch, is untouched). False, and nothing changed, when a
## file is missing.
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
			head_material = _own_head_material(OWN_SHADER)
			own_head.material_override = head_material
		elif n in PLATES and pieces.has(n):
			TitanBody.put(skeleton, pieces[n], meshes[n])
			if TitanBody.is_cut(meshes[n]):
				cut_plates[n] = true
	body_material = _own_material(OWN_ALBEDO)
	body.material_override = body_material
	# a plate cut out of the generated skin is drawn - in the skin's own paint, with its own cracks - and what is
	# under it (under_<plate>: bare skin) waits unseen until it breaks
	# (a plate cut from the head's mesh - his crown - wears the head's picture and lights as the head does; its
	#  under-mesh says so in its name)
	for n: String in cut_plates:
		var under := "under_" + n
		var of_head := meshes.has(under + "_of_head") and ResourceLoader.exists(OWN_HEAD_ALBEDO)
		if of_head:
			under += "_of_head"
		var own := _own_head_material(OWN_PLATE_SHADER) if of_head else _own_material(OWN_ALBEDO, OWN_PLATE_SHADER)
		plate_materials[n] = own
		(pieces[n] as MeshInstance3D).material_override = own
		if meshes.has(under):
			var u := TitanBody.put(skeleton, null, meshes[under], "under_" + n)
			u.material_override = body_material
			u.visible = false
			unders[n] = u
	for n: String in WORN_IN_OWN_BODY:
		if pieces.has(n) and not cut_plates.has(n):
			(pieces[n] as MeshInstance3D).layers = 0
	return true


func _own_material(albedo: String, shader := OWN_SHADER) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TitanBody.kept_shader(shader)
	m.set_shader_parameter(&"albedo_tex", load(albedo))
	return m


## The head's picture under `shader`, lit as the head is: the storm's light where its paint is bright and blue - his
## eyes' cores and the crown's points, no more (the sheet paints a pale halo round each eye, and lit as well it reads as
## a visor across his brow). Where it may burn at all is marked on the vertices (fit_body.py).
func _own_head_material(shader: String) -> ShaderMaterial:
	var m := _own_material(OWN_HEAD_ALBEDO, shader)
	m.set_shader_parameter(&"paint_glow", 1.0)
	m.set_shader_parameter(&"blue_from", 0.08)
	m.set_shader_parameter(&"blue_to", 0.22)
	m.set_shader_parameter(&"bright_from", 0.45)
	m.set_shader_parameter(&"glow_energy", 1.6)
	return m


## His metal's material: the storm plate shader on Stoneback's stone maps (the Stormcaller set's pieces share it).
static func metal_material_of(e: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TitanBody.kept_shader(SHADER)
	for key: String in ["albedo", "normal"]:
		var path := str(e.get("metal_" + key, ""))
		if ResourceLoader.exists(path):
			m.set_shader_parameter(StringName(key + "_tex"), load(path))
	m.set_shader_parameter(&"tone", METAL_TONE)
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
		push_warning("StormcallerModel: no clip %s" % name)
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


## Plate `name` split: 0 whole, CRACKED (its casting split), BADLY_CRACKED (little holds it).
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


## The storm's light in him (0..1): the lodestone's veins, his crown's tines and the rod's fork burn with it.
func set_charge(amount: float) -> void:
	charge = clampf(amount, 0.0, 1.0)
	if not _changed(&"charge", charge):
		return
	if metal_material != null:
		metal_material.set_shader_parameter(&"charge", charge)
	for n: String in plate_materials:
		(plate_materials[n] as ShaderMaterial).set_shader_parameter(&"charge", charge)
	if own_body:
		for m: ShaderMaterial in [body_material, head_material]:
			if m != null:
				m.set_shader_parameter(&"charge", charge)


## True when `value` differs from the last one sent for `key` (and remembers it): the per-frame setters skip the
## materials and lights when it is false.
func _changed(key: StringName, value: Variant) -> bool:
	if _sent.has(key) and _sent[key] == value:
		return false
	_sent[key] = value
	return true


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


## A piece's mesh posed now (its bone's rigid motion over its rest: the rigid rod and bell exactly, a plate coarsely).
func piece_transform(name: String) -> Transform3D:
	var mi := piece(name)
	if mi == null:
		return global_transform
	return bone_motion(piece_bone(name)) * mi.global_transform


func piece_centre(name: String) -> Vector3:
	var mi := piece(name)
	if mi == null or mi.mesh == null:
		return global_position + Vector3.UP * 17.0
	return piece_transform(name) * mi.mesh.get_aabb().get_center()


## A point of the rod in the world: "head_local" (the fork) or "butt_local" (its foot), in the right hand's frame.
func rod_point(which := "head_local") -> Vector3:
	var local: Array = ((entry().get("pieces", {}) as Dictionary).get("rod", {}) as Dictionary).get(which, [0, 0, 0])
	var i := skeleton.find_bone("hand_r") if skeleton != null else -1
	if i < 0:
		return global_position
	return skeleton.global_transform * (skeleton.get_bone_global_pose(i) * Vector3(float(local[0]), float(local[1]),
		float(local[2])))


## His mouth (his roar's source): the head bone's position pushed forward and down a little.
func mouth() -> Vector3:
	var i := skeleton.find_bone("head") if skeleton != null else -1
	if i < 0:
		return global_position + Vector3.UP * 30.0
	var t := skeleton.global_transform * skeleton.get_bone_global_pose(i)
	return t * Vector3(0.0, 0.6, 1.6)
