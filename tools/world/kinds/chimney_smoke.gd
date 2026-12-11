extends RefCounted
## Element kind "chimney_smoke" (TOWN1): the smoke of a town's chimneys - one ChimneySmoke (a CPUParticles3D,
## scripts/presentation/chimney_smoke.gd) in its chunk's props sub-scene whose emission points are the chimney tops of
## every house within `radius` m of pos (breakable_site houses, house cottages, town_life cottages: their kinds'
## chimneys()), so the whole town's smoke is one draw call. `share` (0..1, default 0.7) of the chimneys smoke, picked
## by each chimney's place; `wind` [x, z] m/s² leans the wisps. The Valley's Thornwick builds the same node itself
## (tools/builders/valley.gd). Not in the scenery group: it shows while its chunk is loaded and the setting is on.

const L := preload("res://tools/world/layout.gd")
const SCRIPTED := true
const S_SMOKE := "res://scripts/presentation/chimney_smoke.gd"
const PUFFS_PER_CHIMNEY := 7
const SMOKE_KIND := preload("res://tools/world/kinds/smoke.gd")


static func parts(_el: Dictionary, _ctx: Dictionary) -> Array:
	return []


static func solids(_el: Dictionary, _ctx: Dictionary) -> Array:
	return []


## The chimney tops (world) of the houses within the element's radius that smoke.
static func tops(el: Dictionary, ctx: Dictionary) -> Array:
	var c := L.pos2(el)
	var r := float(el.get("radius", 80.0))
	var share := float(el.get("share", 0.7))
	var out: Array = []
	for it: Dictionary in ctx.get("items", []):
		if str(it.get("_section", "elements")) != "elements" or not it.has("pos"):
			continue
		if L.pos2(it).distance_to(c) > r:
			continue
		var s := L.kind_script(str(it.get("kind", "")))
		if s == null or not s.has_method("chimneys"):
			continue
		for p: Vector3 in s.call("chimneys", it, ctx):
			if float(absi(hash(Vector2i(roundi(p.x * 10.0), roundi(p.z * 10.0)))) % 1000) / 1000.0 < share:
				out.append(p)
	return out


static func build(kit: SceneKit, el: Dictionary, ctx: Dictionary) -> Node3D:
	var xf := L.frame(el, ctx)
	var local := PackedVector3Array()
	for p: Vector3 in tops(el, ctx):
		local.append(xf.affine_inverse() * p)
	return make(kit, str(el.get("id", "chimney_smoke")), local, el.get("wind", [0.35, 0.15]))


## The node: a ChimneySmoke emitting from `points` (its own frame).
static func make(kit: SceneKit, node_name: String, points: PackedVector3Array, wind: Array) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = node_name.validate_node_name()
	kit.scripted(p, S_SMOKE)
	p.amount = maxi(1, points.size()) * PUFFS_PER_CHIMNEY
	p.lifetime = 7.0
	p.preprocess = 3.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	p.emission_points = points if not points.is_empty() else PackedVector3Array([Vector3.ZERO])
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 1.5
	p.gravity = Vector3(float(wind[0]), 0.04, float(wind[1]))
	p.damping_min = 0.05
	p.damping_max = 0.1
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -10.0
	p.angular_velocity_max = 10.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.2))
	grow.add_point(Vector2(0.4, 0.55))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.6, 0.59, 0.58, 0.0))
	ramp.set_color(1, Color(0.8, 0.8, 0.82, 0.0))
	ramp.add_point(0.1, Color(0.5, 0.49, 0.48, 0.58))
	ramp.add_point(0.55, Color(0.66, 0.66, 0.68, 0.32))
	p.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 4.2
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = SMOKE_KIND._soft_puff()
	m.roughness = 1.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_receive_shadows = true
	quad.material = m
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if points.is_empty():
		p.emitting = false
		p.visible = false
	return p
