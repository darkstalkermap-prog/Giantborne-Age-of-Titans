class_name HeavenLight
extends Node3D
## OPEN1: the column of golden light the giant comes down in (the opening, CutsceneScreen's "beams"; the title's
## backdrop). Presentation only, nothing in the simulation reads it. One node at the column's foot:
##   * the opening in the sky: a wide disc at the column's top, bright gold at its heart, fading out (seen looking up),
##     in a roof of dark cloud whose hole opens as the light comes down (`reach`);
##   * the column: an open cylinder of additive light, brightest along its axis and soft at its edges, with slow
##     bands running down it; `reach` (0..1) is how far down from the sky it has come (1: it stands on the ground);
##   * its inner core (a third of its width, brighter);
##   * the pool on the ground (a soft gold disc) and a gold omni light that lights the giant and the ground round it;
##   * motes: gold specks drifting down inside the column (CPU particles: the Web's renderer draws them as the
##     desktop does, at their quad's size);
##   * ring(): a gold ring running out over the ground from the foot (the landing);
##   * `lift` (0..1): the column drawing back up into the sky from its foot (after it has set the giant down).
## set_state(strength, reach, lift) drives it (strength 0 hides it). Unshaded, additive and never written to depth, so the
## ground and the cliffs still hide it and it costs a few draw calls.

const GOLD := Color(1.0, 0.80, 0.42)
const CORE := Color(1.0, 0.93, 0.74)
const RING_S := 1.6

var radius := 4.0
var height := 160.0
var strength := 0.0
var reach := 0.0
var lift := 0.0

var _beam: MeshInstance3D
var _core: MeshInstance3D
var _sky: MeshInstance3D
var _clouds: MeshInstance3D
var _pool: MeshInstance3D
var _light: OmniLight3D
var _motes: CPUParticles3D
var _ring: MeshInstance3D
var _ring_t := -1.0

static var _beam_shader: Shader = null
static var _disc_shader: Shader = null
static var _cloud_shader: Shader = null
static var _mote_texture: GradientTexture2D = null


## A column of `p_radius` metres standing `p_height` metres from its foot (this node's place) into the sky.
func setup(p_radius: float, p_height: float) -> void:
	radius = maxf(p_radius, 0.5)
	height = maxf(p_height, 10.0)


func _ready() -> void:
	_beam = _column(radius, 1.0, GOLD, 0.45)
	_beam.name = "Column"
	_core = _column(radius * 0.2, 1.0, CORE, 0.7)
	_core.name = "Core"
	_sky = _disc(radius * 9.0, GOLD, 1.4, 0.0)
	_sky.name = "SkyOpening"
	_sky.position = Vector3(0.0, height, 0.0)
	_sky.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	_clouds = MeshInstance3D.new()
	_clouds.name = "Clouds"
	var plane := PlaneMesh.new()
	plane.size = Vector2(520.0, 520.0)
	plane.subdivide_width = 0
	_clouds.mesh = plane
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cmat := ShaderMaterial.new()
	cmat.shader = cloud_shader()
	_clouds.material_override = cmat
	_clouds.position = Vector3(0.0, height - 6.0, 0.0)
	_clouds.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	add_child(_clouds)
	_pool = _disc(radius * 3.2, GOLD, 0.9, 0.0)
	_pool.name = "Pool"
	_pool.position = Vector3(0.0, 0.08, 0.0)
	_ring = _disc(1.0, CORE, 1.2, 0.86)
	_ring.name = "Ring"
	_ring.position = Vector3(0.0, 0.12, 0.0)
	_ring.visible = false
	_light = OmniLight3D.new()
	_light.name = "Glow"
	_light.light_color = GOLD
	_light.omni_range = radius * 7.0
	_light.omni_attenuation = 1.2
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 3.5, 0.0)
	add_child(_light)
	_motes = _make_motes()
	add_child(_motes)
	set_state(strength, reach)


## Strength 0..1 (0 hides everything) and reach 0..1 (how far down the column has come from the sky).
func set_state(p_strength: float, p_reach: float, p_lift := 0.0) -> void:
	strength = clampf(p_strength, 0.0, 1.0)
	reach = clampf(p_reach, 0.0, 1.0)
	lift = clampf(p_lift, 0.0, 1.0)
	if _beam == null:
		return
	var on := strength > 0.002
	visible = on or _ring.visible
	for m: MeshInstance3D in [_beam, _core]:
		m.visible = on
		var mat := m.material_override as ShaderMaterial
		mat.set_shader_parameter("strength", strength)
		mat.set_shader_parameter("reach", reach)
		mat.set_shader_parameter("lift", lift)
	_sky.visible = on
	_clouds.visible = on
	var cm := _clouds.material_override as ShaderMaterial
	cm.set_shader_parameter("strength", strength)
	cm.set_shader_parameter("hole", 0.015 + 0.075 * clampf(reach * 1.4, 0.0, 1.0) + 0.1 * lift)
	(_sky.material_override as ShaderMaterial).set_shader_parameter("strength", strength)
	var landed := smoothstep(0.85, 1.0, reach) * (1.0 - smoothstep(0.0, 0.25, lift))
	_pool.visible = on and landed > 0.0
	(_pool.material_override as ShaderMaterial).set_shader_parameter("strength", strength * landed)
	_light.visible = on and landed > 0.0
	_light.light_energy = 2.6 * strength * landed
	_motes.emitting = on and reach > 0.2 and lift < 0.1
	(_motes.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(GOLD, 0.9 * strength)


## A gold ring running out over the ground from the foot to `out_m` metres (the landing's shock).
func ring(out_m := 14.0) -> void:
	_ring_t = 0.0
	_ring.set_meta("out", out_m)
	_ring.visible = true
	visible = true


func _process(delta: float) -> void:
	if _ring_t < 0.0:
		return
	_ring_t += delta
	var u := clampf(_ring_t / RING_S, 0.0, 1.0)
	var out := float(_ring.get_meta("out", 14.0))
	var s := lerpf(radius * 0.8, out, 1.0 - pow(1.0 - u, 3.0))
	_ring.scale = Vector3(s, 1.0, s)
	(_ring.material_override as ShaderMaterial).set_shader_parameter("strength", (1.0 - u) * 1.4)
	if u >= 1.0:
		_ring_t = -1.0
		_ring.visible = false
		visible = strength > 0.002


func _column(r: float, _len: float, color: Color, alpha: float) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = height
	cyl.radial_segments = 28
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.position = Vector3(0.0, height * 0.5, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = beam_shader()
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("alpha", alpha)
	mat.set_shader_parameter("height", height)
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-r, -height * 0.5, -r), Vector3(r * 2.0, height, r * 2.0))
	add_child(mi)
	return mi


## A flat disc of radius `r` (a plane) drawn as a soft radial glow; `ring_at` > 0 draws a thin ring at that fraction
## of the radius instead.
func _disc(r: float, color: Color, alpha: float, ring_at: float) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(r * 2.0, r * 2.0)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = disc_shader()
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("alpha", alpha)
	mat.set_shader_parameter("ring_at", ring_at)
	mi.material_override = mat
	add_child(mi)
	return mi


func _make_motes() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Motes"
	p.amount = 90
	p.lifetime = 7.0
	p.preprocess = 4.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radius * 0.8, 14.0, radius * 0.8)
	p.position = Vector3(0.0, 16.0, 0.0)
	p.direction = Vector3.DOWN
	p.spread = 12.0
	p.gravity = Vector3(0.0, -0.4, 0.0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.3)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(GOLD, 0.0)
	mat.albedo_texture = mote_texture()
	mat.no_depth_test = false
	quad.material = mat
	p.mesh = quad
	p.emitting = false
	return p


static func beam_shader() -> Shader:
	if _beam_shader == null:
		_beam_shader = Shader.new()
		_beam_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.8, 0.42, 1.0);
uniform float alpha = 0.6;
uniform float strength = 1.0;
uniform float reach = 1.0;
uniform float lift = 0.0;
uniform float height = 160.0;
varying float up;
varying float ang;
void vertex() {
	up = VERTEX.y / height + 0.5;
	ang = atan(VERTEX.x, VERTEX.z);
}
void fragment() {
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float soft = pow(edge, 2.2);
	float front = smoothstep(1.0 - reach - 0.04, 1.0 - reach + 0.02, up) * smoothstep(lift - 0.02, lift + 0.04, up);
	float top = 1.0 - smoothstep(0.82, 1.0, up);
	float foot = 1.0 + 0.8 * (1.0 - smoothstep(0.0, 0.08, up));
	float bands = 0.82 + 0.18 * sin(ang * 7.0 + up * 30.0 + TIME * 2.3) * sin(ang * 3.0 - TIME * 0.7 + up * 11.0);
	float a = alpha * strength * soft * front * top * foot * bands;
	ALBEDO = color.rgb * a;
	ALPHA = 1.0;
}
"""
	return _beam_shader


static func disc_shader() -> Shader:
	if _disc_shader == null:
		_disc_shader = Shader.new()
		_disc_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.8, 0.42, 1.0);
uniform float alpha = 1.0;
uniform float strength = 1.0;
uniform float ring_at = 0.0;
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a;
	if (ring_at > 0.0) {
		a = 1.0 - smoothstep(0.0, 0.08, abs(d - ring_at));
	} else {
		a = pow(1.0 - smoothstep(0.0, 1.0, d), 2.0);
	}
	ALBEDO = color.rgb * a * alpha * strength;
	ALPHA = 1.0;
}
"""
	return _disc_shader


static func mote_texture() -> GradientTexture2D:
	if _mote_texture == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.55))
		_mote_texture = GradientTexture2D.new()
		_mote_texture.gradient = g
		_mote_texture.fill = GradientTexture2D.FILL_RADIAL
		_mote_texture.fill_from = Vector2(0.5, 0.5)
		_mote_texture.fill_to = Vector2(1.0, 0.5)
		_mote_texture.width = 32
		_mote_texture.height = 32
	return _mote_texture


## The roof of cloud the light breaks through: soft value-noise cloud, dark, its hole (`hole`, a fraction of the
## disc's half-width) rimmed in gold, fading out toward the disc's edge.
static func cloud_shader() -> Shader:
	if _cloud_shader == null:
		_cloud_shader = Shader.new()
		_cloud_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float strength = 1.0;
uniform float hole = 0.05;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * noise(p); p *= 2.07; a *= 0.5; }
	return v;
}
void fragment() {
	vec2 q = UV - vec2(0.5);
	float d = length(q) * 2.0;
	float ang = atan(q.y, q.x);
	float swirl = fbm(vec2(ang * 2.0, d * 9.0 - TIME * 0.05));
	float c = fbm(q * 9.0 + vec2(TIME * 0.01, 0.0) + swirl * 0.6);
	float h = hole * (0.85 + 0.3 * swirl);
	float open_edge = smoothstep(h, h + 0.05, d);
	float outer = 1.0 - smoothstep(0.55, 1.0, d);
	float a = strength * open_edge * outer * clamp(0.55 + c * 0.6, 0.0, 1.0);
	float rim = (1.0 - smoothstep(h, h + 0.12, d)) * open_edge;
	vec3 col = mix(vec3(0.10, 0.11, 0.14), vec3(0.32, 0.31, 0.33), c);
	col = mix(col, vec3(1.0, 0.78, 0.40), rim * 0.85);
	ALBEDO = col;
	ALPHA = a;
}
"""
	return _cloud_shader
