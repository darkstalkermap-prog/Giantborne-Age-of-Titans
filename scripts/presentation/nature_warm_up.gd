class_name NatureWarmUp
extends Node3D
## WORLD1: the nature look's shader programs made behind the loading screen (Main.hold_until_drawn, beside
## PeopleWarmUp and GearWarmUp), not on the first frame they are seen: a fir's bark and needles, a far tree's crown,
## the grass field's cards, a boulder's triplanar stone, the cliffs' rock and the textured ground - a piece of each
## (the nature builder's meshes and materials) shrunk to a few millimetres just in front of the camera, drawn under the
## level's own lights, fog and shadows for the loading screen's frames, then freed. Once a process (`warmed`). Never
## made without a display (the loading screen's warm-up runs only there) or when the nature meshes are not built.

const MESH_DIR := "res://assets/world/nature/meshes/"
const GROUND := "res://assets/world/nature/mat_ground.tres"
## The pieces (MESH_DIR keys): each draws one or two of the programs.
const PIECES := ["fir_a", "fir_a_far", "broad_a_far", "grass", "boulder_a", "rock_block_a"]
const SHRINK := 0.0004
const AHEAD_M := 1.5

static var warmed := false


static func place(camera: Camera3D, level: Node) -> NatureWarmUp:
	if warmed or camera == null or level == null or not ResourceLoader.exists(MESH_DIR + "fir_a.res"):
		return null
	var w := NatureWarmUp.new()
	w.name = "NatureWarmUp"
	level.add_child(w)
	w.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * SHRINK),
		camera.global_position - camera.global_transform.basis.z * AHEAD_M)
	w._fill()
	return w


## Frees the warm-up and marks the process warmed.
static func remove(w: NatureWarmUp) -> void:
	if w == null or not is_instance_valid(w):
		return
	warmed = true
	w.queue_free()


func _fill() -> void:
	var x := 0.0
	for key: String in PIECES:
		var path := MESH_DIR + key + ".res"
		if not ResourceLoader.exists(path):
			continue
		var mi := MeshInstance3D.new()
		mi.name = key.to_pascal_case()
		mi.mesh = load(path) as Mesh
		mi.position = Vector3(x, 0.0, 0.0)
		add_child(mi)
		x += 1.0
	if ResourceLoader.exists(GROUND):
		var g := MeshInstance3D.new()
		g.name = "Ground"
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		g.mesh = plane
		g.material_override = load(GROUND) as Material
		g.position = Vector3(x, 0.0, 0.0)
		add_child(g)
