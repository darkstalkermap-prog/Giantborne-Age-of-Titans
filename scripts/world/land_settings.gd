class_name LandSettings
extends RefCounted
## E5: where the places' settings (LandSetting) are laid - each with the world point whose chunk carries it. Called by
## ChunkStreamer as a chunk finishes loading: a setting is added under the chunk that holds its point (and goes with
## it when the chunk unloads). The Hornstone's (HornSetting) rides its last chain's prop instead. Presentation only.

## The Ashfell's burned ground for the terrain's shader (frost_ground.gdshader's ash_rect: x0, z0, x1, z1), a little
## inside the land's edges (tools/data/world/world.json: [500..860] x [-1400..-1080]).
const ASH_RECT := Vector4(512, -1390, 852, -1088)

## [node name, script, the point (x, z) whose chunk carries it]
const SITES := [["KingsFieldSetting", "res://scripts/world/kings_field_setting.gd", Vector2(-700, -1460)],
	["AshfellSetting", "res://scripts/world/ashfell_setting.gd", Vector2(700, -1240)]]


static func on_chunk_loaded(chunk: TerrainChunk) -> void:
	if chunk == null or chunk.data == null or not chunk.is_inside_tree():
		return
	var o := chunk.data.origin
	var size := chunk.data.size_m
	for s: Array in SITES:
		var p: Vector2 = s[2]
		if p.x < o.x or p.x >= o.x + size or p.y < o.z or p.y >= o.z + size:
			continue
		if chunk.get_node_or_null(str(s[0])) != null:
			continue
		var n := (load(str(s[1])) as GDScript).new() as Node3D
		n.name = str(s[0])
		n.top_level = true
		chunk.add_child(n)
