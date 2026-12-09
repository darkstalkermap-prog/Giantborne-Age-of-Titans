extends RefCounted
## Builder (WORLD1): the world's natural look - the materials of the ground, the cliffs, the stones, the trees and the
## plants, and the meshes of the trees (firs and broadleaves, each with a far LOD), saplings, bushes, ferns, grass,
## flowers and boulders (NatureMeshes, tools/world/nature_meshes.gd), saved under assets/world/nature/ for the Valley's
## builder, the world's builder (its shared scenery meshes, assets/world/shared/, are these trees and plants) and the
## grass field (GrassField) to use. The textures they use are tools/world/build_nature.py's (CC0 Poly Haven scans,
## assets/world/PROVENANCE.md). Runs before the Valley and the world (tools/build_scenes.gd BUILDERS).

const DIR := "res://assets/world/nature/"
const MESH_DIR := "res://assets/world/nature/meshes/"
const SHARED_DIR := "res://assets/world/shared/"

const SH_GROUND := "res://assets/shaders/nature_ground.gdshader"
const SH_CLIFF := "res://assets/shaders/nature_cliff.gdshader"
const SH_FOLIAGE := "res://assets/shaders/nature_foliage.gdshader"
const SH_BARK := "res://assets/shaders/nature_bark.gdshader"
const SH_GRASS := "res://assets/shaders/nature_grass.gdshader"

## The materials (file name -> what it is): ground (the world's terrain: vertex surfaces), cliff and cliff_dark
## (the Valley's rock), stone (standing stones, shrines, boulders: a triplanar scan), bark, needles (firs), leaves
## (broadleaves), plants (bushes, ferns), grass (the grass field's cards).
const MATERIALS := ["mat_ground", "mat_cliff", "mat_cliff_dark", "mat_stone", "mat_stone_dark", "mat_bark",
	"mat_needles", "mat_leaves", "mat_plants", "mat_grass", "mat_crown_needles", "mat_crown_leaves"]
const SH_CROWN := "res://assets/shaders/nature_crown.gdshader"

## The meshes (MESH_DIR + key + ".res"): [kind, seed, size...]. Trees: fir [seed, height, trunk radius, bare, dense],
## broadleaf [seed, height, trunk radius]; a "_far" twin of each tree is built with fewer, larger cards.
const MESHES := {
	"fir_a": ["fir", 11, 16.0, 0.45, 0.16, 1.0],
	"fir_b": ["fir", 23, 18.0, 0.5, 0.12, 1.15],
	"fir_c": ["fir", 37, 14.0, 0.4, 0.22, 0.9],
	"broad_a": ["broadleaf", 5, 11.0, 0.42],
	"broad_b": ["broadleaf", 17, 9.5, 0.38],
	"sapling": ["fir", 41, 3.4, 0.08, 0.06, 0.8],
	"bush_a": ["bush", 3, 2.6],
	"bush_b": ["bush", 9, 2.0],
	"fern": ["fern", 7, 1.3],
	"grass": ["clump", 13, 1.1, 0.55, ["grass_a", "grass_b", "grass_c", "grass_d"], 3],
	"tufts": ["clump", 19, 0.6, 0.45, ["tuft_a", "tuft_b", "tuft_c", "tuft_d"], 2],
	"flowers_yellow": ["clump", 29, 0.8, 0.42, ["flowers_yellow"], 2],
	"flowers_white": ["clump", 31, 0.8, 0.42, ["flowers_white"], 2],
	"boulder_a": ["boulder", 3, 0.72],
	"boulder_b": ["boulder", 8, 0.6],
	"boulder_c": ["boulder", 15, 0.85],
	# the title backdrop's rock walls (TitleBackdrop: placed and turned whole)
	"rock_block_a": ["block", 51, 40.0, 36.0, 18.0],
	"rock_block_b": ["block", 57, 52.0, 46.0, 22.0],
}
## The world's shared scenery meshes this builder makes (assets/world/shared/<key>.res; tools/builders/world.gd
## leaves these keys to it): key -> a MESHES spec, each as tall as the blockout it replaces (the pine 18 m, the
## broadleaf 11.6, the sapling 3.2, the bush 2.2: PlayerTrees reads a tree's height from its mesh).
const SHARED := {
	"tree_pine": ["fir", 11, 17.4, 0.5, 0.14, 1.0],
	"tree_broadleaf": ["broadleaf", 5, 11.8, 0.44],
	"sapling": ["fir", 41, 3.15, 0.08, 0.06, 0.8],
	"bush": ["bush", 3, 3.4],
}


static func build_all(kit: SceneKit) -> void:
	var mats := materials(kit)
	DirAccess.make_dir_recursive_absolute(kit.output_path(MESH_DIR))
	var made := {}
	for key: String in MESHES:
		made[key] = _save(kit, mesh(key, mats), MESH_DIR + key + ".res")
		if MESHES[key][0] in ["fir", "broadleaf"]:
			_save(kit, mesh(key, mats, true), MESH_DIR + key + "_far.res")
	DirAccess.make_dir_recursive_absolute(kit.output_path(SHARED_DIR))
	for key: String in SHARED:
		_save(kit, mesh_of(SHARED[key], mats), SHARED_DIR + key + ".res")
	print("nature: %d materials, %d meshes" % [mats.size(), made.size()])


static func _save(kit: SceneKit, res: Resource, path: String) -> Resource:
	var out := kit.output_path(path)
	var flags := ResourceSaver.FLAG_COMPRESS
	if kit.out_root == "":
		flags |= ResourceSaver.FLAG_CHANGE_PATH
	var err := ResourceSaver.save(res, out, flags)
	if err != OK:
		push_error("nature: could not save %s (error %d)" % [out, err])
	return res


## The mesh `key` of MESHES (its far LOD with `far`).
static func mesh(key: String, mats: Dictionary, far := false) -> ArrayMesh:
	return mesh_of(MESHES[key], mats, far, key)


## The mesh of a spec ([kind, seed, size...]).
static func mesh_of(s: Array, mats: Dictionary, far := false, key := "") -> ArrayMesh:
	match str(s[0]):
		"fir":
			if far:
				return NatureMeshes.fir_hull(int(s[1]), float(s[2]), float(s[3]), mats.mat_bark, mats.mat_crown_needles, float(s[4]))
			return NatureMeshes.fir(int(s[1]), float(s[2]), float(s[3]), mats.mat_bark, mats.mat_needles, float(s[4]), float(s[5]))
		"broadleaf":
			if far:
				return NatureMeshes.broadleaf_hull(int(s[1]), float(s[2]), float(s[3]), mats.mat_bark, mats.mat_crown_leaves)
			return NatureMeshes.broadleaf(int(s[1]), float(s[2]), float(s[3]), mats.mat_bark, mats.mat_leaves)
		"bush":
			return NatureMeshes.bush(int(s[1]), float(s[2]), mats.mat_plants)
		"fern":
			return NatureMeshes.fern(int(s[1]), float(s[2]), mats.mat_plants)
		"clump":
			return NatureMeshes.clump(int(s[1]), float(s[2]), float(s[3]), mats.mat_grass, s[4], int(s[5]))
		"boulder":
			return NatureMeshes.boulder(int(s[1]), mats.mat_stone, float(s[2]))
		"block":
			var size := Vector3(float(s[2]), float(s[3]), float(s[4]))
			return NatureMeshes.cliffs([AABB(Vector3(-size.x * 0.5, 0.0, -size.z * 0.5), size)], int(s[1]), mats.mat_cliff,
				Rect2(), 3.0, 1.4)
	push_error("nature: unknown mesh kind for %s" % key)
	return ArrayMesh.new()


## The materials, saved as DIR/<name>.tres (loaded back when they exist and nothing changed them: the meshes keep
## pointing at the same files).
static func materials(kit: SceneKit) -> Dictionary:
	var albedo := load(DIR + "ground_albedo.webp")
	var normal := load(DIR + "ground_normal.webp")
	var atlas := load(DIR + "foliage.webp")
	var out := {}
	var ground := ShaderMaterial.new()
	ground.shader = load(SH_GROUND)
	ground.set_shader_parameter("ground_albedo", albedo)
	ground.set_shader_parameter("ground_normal", normal)
	ground.set_shader_parameter("vertex_surface", true)
	out.mat_ground = ground
	for k: String in ["mat_cliff", "mat_cliff_dark"]:
		var c := ShaderMaterial.new()
		c.shader = load(SH_CLIFF)
		c.set_shader_parameter("ground_albedo", albedo)
		c.set_shader_parameter("ground_normal", normal)
		c.set_shader_parameter("albedo", Color(0.66, 0.64, 0.6) if k == "mat_cliff" else Color(0.52, 0.5, 0.48))
		out[k] = c
	out.mat_stone = stone_material(Color(0.78, 0.78, 0.76))
	out.mat_stone_dark = stone_material(Color(0.56, 0.55, 0.54))
	var bark := ShaderMaterial.new()
	bark.shader = load(SH_BARK)
	bark.set_shader_parameter("bark_albedo", load(DIR + "bark_albedo.webp"))
	bark.set_shader_parameter("bark_normal", load(DIR + "bark_normal.webp"))
	bark.set_shader_parameter("tint", Color(0.82, 0.78, 0.74))
	bark.set_shader_parameter("wind_strength", 0.25)
	out.mat_bark = bark
	out.mat_needles = foliage_material(atlas, Color(0.78, 0.86, 0.78), 0.2, 0.42)
	out.mat_leaves = foliage_material(atlas, Color(0.95, 1.0, 0.9), 0.4, 0.45)
	out.mat_plants = foliage_material(atlas, Color(0.92, 0.98, 0.88), 0.25, 0.4)
	# bushes and ferns stand in the giant's way only knee-high: they keep drawing (only trees fade, as before)
	(out.mat_plants as ShaderMaterial).set_shader_parameter("scenery_fade_on", false)
	# the far trees' hulls in the cards' average colour (times their tint)
	var img := Image.load_from_file(ProjectSettings.globalize_path(DIR + "foliage.webp"))
	for pair: Array in [["mat_crown_needles", ["fir_a", "fir_b"], out.mat_needles], ["mat_crown_leaves", ["leaves_a", "leaves_b", "leaves_c"], out.mat_leaves]]:
		var c := ShaderMaterial.new()
		c.shader = load(SH_CROWN)
		var avg := atlas_average(img, pair[1])
		var tint := (pair[2] as ShaderMaterial).get_shader_parameter("tint") as Color
		# (a bit darker than the cards' average: a hull has no gaps of shade between its leaves)
		var k := 0.78
		c.set_shader_parameter("albedo", Color(avg.r * tint.r * k, avg.g * tint.g * k, avg.b * tint.b * k))
		out[pair[0]] = c
	var grass := ShaderMaterial.new()
	grass.shader = load(SH_GRASS)
	grass.set_shader_parameter("atlas", atlas)
	grass.set_shader_parameter("tint", Color(1.08, 1.1, 0.82))
	out.mat_grass = grass
	DirAccess.make_dir_recursive_absolute(kit.output_path(DIR))
	for k: String in MATERIALS:
		var path := DIR + k + ".tres"
		_save(kit, out[k], path)
	return out


## The average colour of the atlas's opaque texels in `keys`' regions (sRGB).
static func atlas_average(img: Image, keys: Array) -> Color:
	var sum := Vector3.ZERO
	var n := 0
	if img == null:
		return Color(0.2, 0.3, 0.16)
	for k: String in keys:
		var r := NatureMeshes.region(k)
		var x0 := int(r.position.x * img.get_width())
		var y0 := int(r.position.y * img.get_height())
		var x1 := int(r.end.x * img.get_width())
		var y1 := int(r.end.y * img.get_height())
		for y in range(y0, y1, 3):
			for x in range(x0, x1, 3):
				var c := img.get_pixel(x, y)
				if c.a > 0.6:
					# averaged in linear light
					var l := c.srgb_to_linear()
					sum += Vector3(l.r, l.g, l.b)
					n += 1
	if n == 0:
		return Color(0.2, 0.3, 0.16)
	sum /= float(n)
	return Color(sum.x, sum.y, sum.z).linear_to_srgb()


static func foliage_material(atlas: Texture2D, tint: Color, wind: float, cut: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH_FOLIAGE)
	m.set_shader_parameter("atlas", atlas)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("wind_strength", wind)
	m.set_shader_parameter("alpha_cut", cut)
	return m


## Stone in the scan (lichen-flecked rock), mapped three ways in world space, in `color`.
static func stone_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = load(DIR + "stone_albedo.webp")
	m.normal_enabled = true
	m.normal_texture = load(DIR + "stone_normal.webp")
	m.normal_scale = 1.0
	m.roughness = 0.9
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	m.uv1_triplanar_sharpness = 4.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m
