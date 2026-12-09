class_name GearWarmUp
extends Node3D
## The giant's gear shaders made before a piece is first worn (GEAR1; docs/PERFORMANCE.md, "The gear's first wear").
## The giant's own shaders - skin, eyes, hair, beard, cloth and the shell styles - are drawn by the giant himself behind
## the loading screen and by the title's warm-up (GiantPreview.WarmUp), but three of the ways his gear draws were drawn
## first where a piece was first put on, in the inventory: a worn piece of two sides (giant_piece: the Wayfarer's,
## Tanner's and Bonewright sets, the Fetterer's), a worn piece of one side (giant_piece_one_sided: the Plate set's
## forged parts) and an armour set's forged plate (giant_plate: the Iron, Quarry, Bastion ... sets' index meshes). That
## first frame made their programs: 0.3-1.4 s on a software GPU with no shader cache, once a session (their shaders are
## kept: GiantLook.piece_material, PLATE_SHADER), in the world and again in the inventory's preview.
##   * Behind the loading screen (Main.hold_until_drawn, beside PeopleWarmUp): the first time in a process this node
##     stands inside the giant's body (as TitanWarmUp does) holding a giant's model shrunk to a few centimetres, in the
##     look look() gives - one piece of each of the three (PIECES) - drawn under the level's own lights, fog and
##     shadows for the loading screen's frames, then freed.
##   * The title's warm-up draws the same look (GiantPreview.WarmUp) under the preview's two lights, so the inventory's
##     and the creator's previews have them made too.
## Never made without a display (the loading screen's warm-up runs only there) or where the giant draws no model.

## One piece of each way the gear draws that the giant's own look does not: a worn part of two sides, a worn part of
## one side, a forged plate (an index mesh among the look's accessories). The test test_gear_warm_up holds every
## armour piece's look to these shaders.
const PIECES := ["armour.wayfarer_trousers", "armour.plate_bracers", "armour.iron_greaves"]
const MODEL_SCENE := "res://scenes/player/giant_model.tscn"
## A warm model's scale: the 3.66 m model at stage 1 is under 2 cm, well inside the giant's body.
const SHRINK := 0.005
## Ahead of the camera where the giant has no body shape (a level without the player).
const AHEAD_M := 5.0
static var warmed := false

var model: Node3D = null


## The warm-up placed inside the giant's body under `level` (before `camera` when there is no giant), its model
## built (null when it is not wanted: done already in this process, no camera or level, or no giant model drawn).
static func place(camera: Camera3D, level: Node) -> GearWarmUp:
	if warmed or camera == null or level == null or not PersonRig.layers_enabled() \
			or not ResourceLoader.exists(MODEL_SCENE):
		return null
	var w := GearWarmUp.new()
	w.name = "GearWarmUp"
	level.add_child(w)
	w._stand(camera)
	if not w._fill():
		w.queue_free()
		return null
	return w


## Frees the warm-up and marks the process warmed.
static func remove(w: GearWarmUp) -> void:
	if w == null or not is_instance_valid(w):
		return
	warmed = true
	w.queue_free()


## `base` (a look: GiantLook.DEFAULT_LOOK by default) wearing PIECES as well: their worn parts added to its garments and
## their forged plates to its accessories (Armour.look_of's, without the slots they clear, so every garment of `base`
## is still drawn). `base` unchanged when the data has none of the pieces.
static func look(base: Dictionary = GiantLook.DEFAULT_LOOK) -> Dictionary:
	var out := base.duplicate(true)
	var eq := Armour.equipment_with(PIECES)
	if Armour.worn(eq).is_empty():
		return out
	var dressed := Armour.look_of(Appearance.default_record(), eq)
	var garments: Array = (out.get("garments", []) as Array).duplicate() if out.get("garments") is Array else []
	for g: Variant in dressed.get("garments", []):
		if typeof(g) == TYPE_DICTIONARY and str((g as Dictionary).get("part", "")) != "" and not garments.has(g):
			garments.append(g)
	out["garments"] = garments
	var acc: Array = (out.get("accessories", []) as Array).duplicate() if out.get("accessories") is Array else []
	for m: Variant in Armour.look_meshes(eq):
		if not acc.has(m):
			acc.append(m)
	out["accessories"] = acc
	return out


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # it stands where it is put


## The model in look(), its materials built as the player's are (SkinnedRig: "auto"). False when it does not build.
func _fill() -> bool:
	var scene := load(MODEL_SCENE) as PackedScene
	model = scene.instantiate() as Node3D if scene != null else null
	if model == null or model.get("index") == null:
		if model != null:
			model.free()
		model = null
		return false
	model.name = "WarmGiant"
	add_child(model)
	model.scale = Vector3.ONE * SHRINK
	var index: Dictionary = model.get("index")
	GiantLook.build_materials(model, index, "auto")
	GiantLook.apply(model, index, look())
	return true


## Stands the node inside the giant's body (the middle of his capsule), else a few metres before the camera.
func _stand(camera: Camera3D) -> void:
	var giant := get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	var shape := giant.get("body_shape") as Node3D if giant != null else null
	if shape != null and shape.is_inside_tree():
		global_position = shape.global_position
	elif camera.is_inside_tree():
		global_position = camera.global_position - camera.global_transform.basis.z * AHEAD_M
