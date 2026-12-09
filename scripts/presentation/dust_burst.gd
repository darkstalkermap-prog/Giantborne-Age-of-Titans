class_name DustBurst
extends CPUParticles3D
## A3: a one-shot cloud of ground dust (presentation only; nothing in the simulation reads it): a titan's blow on
## the ground, his footfalls, a plate breaking, the trunk falling from his fist. Soft lit billboards in a dust colour
## that rise, spread and fade; the node frees itself when the cloud has settled. CPU particles, so the Web's
## compatibility renderer draws them as the desktop does.

const DUST := Color(0.58, 0.53, 0.45)
const LIFETIME_S := 2.4

## C1b: the puff's quad per size (metres, to the half): the compatibility renderer (the Web's, and llvmpipe's)
## draws a CPU particle at its mesh's own size, leaving out the particle's scale - every puff was a quad of 1 m, a
## speck at a titan's scale. The quad is the puff's size at its largest now; the scale only grows it on the way
## there where a renderer applies it.
static var _meshes: Dictionary = {}
static var _material: StandardMaterial3D = null


## A cloud at `at` (the ground under it) of `count` puffs about `size` metres across at their largest, thrown out
## about `speed` m/s. Returns the node (added under `parent`, top level), or null without a parent in the tree.
static func puff(parent: Node, at: Vector3, size := 4.0, count := 18, speed := 6.0, color := DUST) -> DustBurst:
	if parent == null or not parent.is_inside_tree():
		return null
	var d := DustBurst.new()
	d.name = "DustBurst"
	d.top_level = true
	d.setup(size, count, speed, color)
	parent.add_child(d)
	d.global_position = at
	d.emitting = true
	return d


func setup(size: float, count: int, speed: float, color: Color) -> void:
	one_shot = true
	explosiveness = 0.92
	amount = maxi(count, 1)
	lifetime = LIFETIME_S
	local_coords = false
	mesh = _quad(size * 0.6)
	emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emission_sphere_radius = size * 0.25
	direction = Vector3.UP
	spread = 80.0
	flatness = 0.55
	initial_velocity_min = speed * 0.45
	initial_velocity_max = speed
	gravity = Vector3(0.0, -1.2, 0.0)
	damping_min = speed * 0.5
	damping_max = speed * 0.8
	angle_min = 0.0
	angle_max = 360.0
	scale_amount_min = 0.6
	scale_amount_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.45))
	grow.add_point(Vector2(0.4, 0.9))
	grow.add_point(Vector2(1.0, 1.0))
	scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(color, 0.55))
	ramp.set_color(1, Color(color, 0.0))
	ramp.add_point(0.35, Color(color, 0.4))
	color_ramp = ramp
	finished.connect(queue_free)


static func _quad(width: float) -> QuadMesh:
	var key := maxf(0.5, snappedf(width, 0.5))
	if _meshes.has(key):
		return _meshes[key]
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
		_material.albedo_texture = _soft_disc()
		_material.roughness = 1.0
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_material.disable_receive_shadows = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * key
	q.material = _material
	_meshes[key] = q
	return q


## A puff of dust (E5: a billow, not a disc): a few soft lobes run together, lit a little from above (the lobes' tops
## lighter, their undersides darker), its edge broken (made once, 48 px).
static func _soft_disc() -> ImageTexture:
	var n := 48
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var lobes := [[0.0, 0.05, 0.62], [-0.32, -0.12, 0.42], [0.3, -0.18, 0.44], [-0.18, 0.3, 0.38], [0.24, 0.28, 0.36],
		[0.05, -0.38, 0.34]]
	for y in n:
		for x in n:
			var u := (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var a := 0.0
			var lit := 0.0
			for l: Array in lobes:
				var du := u - float(l[0])
				var dv := v - float(l[1])
				var rr := sqrt(du * du + dv * dv) / float(l[2])
				var w := clampf(1.0 - rr, 0.0, 1.0)
				w = w * w * (3.0 - 2.0 * w)
				a = maxf(a, w)
				lit += w * clampf(0.5 - dv / float(l[2]) * 0.5, 0.0, 1.0)
			var grain := 0.85 + 0.15 * sin(u * 17.0 + v * 11.0) * sin(v * 13.0 - u * 7.0)
			a = clampf(a * grain, 0.0, 1.0)
			var shade := clampf(0.72 + 0.3 * lit / maxf(a, 0.2), 0.7, 1.0)
			img.set_pixel(x, y, Color(shade, shade, shade, a * a * 0.95))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
