class_name HomeHeads
extends RefCounted
## HOME3 (docs/systems/HOME3.md): the slain titans' heads in the giant's hall. Each head is cut from that titan's own
## model at the neck by tools/home3_heads.gd and kept as a plain mesh under assets/home/heads/ (the creature assets
## are only read). Here: where each head comes from, how big it stands, and the head as the hall draws it - one static
## mesh in one trophy shader (home_trophy.gdshader: his own painted picture, a warm key light on the face and a rim
## from behind so the silhouette stands out in the evening, a faint glow of his element in his eyes), or, for a
## titan still to hunt, the same head as a dim see-through silhouette. A titan whose head would not come out cleanly
## is a statue of his whole body in gilt bronze instead (the same shader, its `statue` switch on).

const DIR := "res://assets/home/heads"
const SHADER := "res://assets/shaders/home_trophy.gdshader"
## The statue's look: gilt bronze.
const BRONZE := Color(0.72, 0.52, 0.24)

## titan id -> where his head comes from: "model" (his model's class, or "giant" for Orrik with his "appearance"),
## "scene" (the source file whose MD5 the head keeps); for Orrik "meshes" (his head's meshes by name), "cut": "weights"
## (the cut where the head bone stops carrying his neck), "own_materials" (his surfaces keep the giant's materials),
## "face" -1 (the giant's model faces -Z) and "trim" (his braid's end, lower than half his head's height under the cut,
## left off: it would hang down over his plaque).
const SOURCES := {
	"titan.stoneback": {"model": "StonebackRig", "scene": "res://assets/creatures/stoneback_own.glb"},
	"titan.ogre_king": {"model": "OgreKingModel", "scene": "res://assets/creatures/ogre_king_own.glb"},
	"titan.rootwarden": {"model": "RootwardenModel", "scene": "res://assets/creatures/rootwarden_own.glb"},
	"titan.bastion": {"model": "BastionModel", "scene": "res://assets/creatures/bastion_own.glb"},
	"titan.frostbound": {"model": "FrostboundModel", "scene": "res://assets/creatures/frostbound_own.glb"},
	"titan.harrok": {"model": "giant", "appearance": "appearance_preset.npc_orrik", "scene": "res://assets/giant/giant.glb",
		"meshes": ["head", "eye", "hair", "beard", "helm", "bead"], "cut": "weights", "own_materials": true, "face": -1.0,
		"trim": 0.5},
	"titan.stormcaller": {"model": "StormcallerModel", "scene": "res://assets/creatures/stormcaller_own.glb"},
	"titan.cinder": {"model": "CinderModel", "scene": "res://assets/creatures/cinder.glb"},
	"titan.hollow": {"model": "HollowModel", "scene": "res://assets/creatures/hollow_own.glb"},
	"titan.worldbreaker": {"model": "WorldbreakerModel", "scene": "res://assets/creatures/worldbreaker_own.glb"},
}

## Each titan's element: his backboard's colour and the glow in his eyes.
const MOTIF := {
	"titan.stoneback": Color(0.55, 0.5, 0.42), "titan.ogre_king": Color(0.62, 0.36, 0.16),
	"titan.rootwarden": Color(0.3, 0.52, 0.22), "titan.bastion": Color(0.6, 0.58, 0.52),
	"titan.frostbound": Color(0.55, 0.82, 1.0), "titan.harrok": Color(0.42, 0.44, 0.48),
	"titan.stormcaller": Color(0.45, 0.6, 1.0), "titan.cinder": Color(1.0, 0.45, 0.12),
	"titan.hollow": Color(1.0, 0.84, 0.5), "titan.worldbreaker": Color(0.62, 0.3, 0.85),
}

static var _meshes := {}
static var _shader: Shader = null


## The head's file name.
static func file_of(titan_id: String) -> String:
	return titan_id.trim_prefix("titan.") + ".res"


## The height a head stands (m, the cut to its crown's top): every head big enough to read down the hall, a greater
## titan's a little greater. A statue stands a little taller than a head.
static func height_m(titan_id: String, kind := "head") -> float:
	var tall := 20.0
	for t: Dictionary in ExpansionState.roster():
		if str(t.get("id", "")) == titan_id:
			tall = float(t.get("height_m", tall))
	var h := 13.5 + 0.08 * minf(tall, 60.0)
	return h * (1.25 if kind == "statue" else 1.0)


## Titan `titan_id`'s head mesh (null when its file is missing), loaded once a session.
static func mesh_of(titan_id: String) -> ArrayMesh:
	if _meshes.has(titan_id):
		return _meshes[titan_id]
	var path := DIR.path_join(file_of(titan_id))
	var m: ArrayMesh = load(path) as ArrayMesh if ResourceLoader.exists(path) else null
	_meshes[titan_id] = m
	return m


## "head" or "statue" (what the file holds), "" when there is none.
static func kind_of(titan_id: String) -> String:
	var m := mesh_of(titan_id)
	return str(m.get_meta("kind", "head")) if m != null else ""


## The trophy as the hall draws it: a MeshInstance3D of the head in its own picture under the trophy shader (or the
## statue's gilt bronze); `ghost` a dim see-through silhouette in `ghost_mat`. Null without a head file.
static func make(titan_id: String, ghost: bool, ghost_mat: Material) -> MeshInstance3D:
	var m := mesh_of(titan_id)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "Head"
	mi.mesh = m
	if ghost:
		mi.material_override = ghost_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi
	var statue := str(m.get_meta("kind", "head")) == "statue"
	for s in m.get_surface_count():
		# (Orrik's surfaces keep the giant's own materials, saved with them)
		if not m.surface_get_name(s).begins_with("own:"):
			mi.set_surface_override_material(s, material(m.surface_get_name(s), titan_id, statue))
	return mi


## One surface's material: the trophy shader on picture `pic` (his own albedo, read from the creature's files).
static func material(pic: String, titan_id: String, statue: bool) -> ShaderMaterial:
	if _shader == null:
		_shader = load(SHADER) as Shader
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	if not statue and pic != "" and ResourceLoader.exists(pic):
		mat.set_shader_parameter(&"albedo_tex", load(pic))
		mat.set_shader_parameter(&"has_tex", true)
	mat.set_shader_parameter(&"statue", statue)
	mat.set_shader_parameter(&"bronze", BRONZE)
	mat.set_shader_parameter(&"glow_color", MOTIF.get(titan_id, Color(1.0, 0.8, 0.5)))
	return mat
