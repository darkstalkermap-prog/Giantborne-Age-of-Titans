class_name TrophyMeshes
extends RefCounted
## The trophy hall's look at the giant's own part meshes (LATE1): a ring, torc or bone a trophy is made of, read
## from the giant's parts the way the body reads them, so the hall at home (scripts/world/home/home_hall.gd) never
## names the skinned body itself.

const PARTS_DIR := "res://assets/giant/parts/%s.glb"


## The mesh of one of the giant's parts by its name, or null when there is none.
static func part(mesh_name: String) -> Mesh:
	var got: Dictionary = GiantModel.load_part(PARTS_DIR % mesh_name)
	return got.get("mesh") as Mesh
