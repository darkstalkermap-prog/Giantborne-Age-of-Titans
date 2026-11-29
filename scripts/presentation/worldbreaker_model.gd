class_name WorldbreakerModel
extends StormcallerModel
## F1 (decision F1-2): the Worldbreaker - the first titan, 60 m (197 ft): his own body, made here (WorldbreakerBody: no
## file) and carried by the Stormcaller's 23 bones by WorldbreakerClips' clips (the Stormcaller's body, his bronze, his
## rod and his beard are hidden; nothing of his is drawn). WorldbreakerRig scales him to 60 m (SCALE: the frame is the
## Stormcaller's 34 m) and poses him; the model faces +Z.
##
## What he is: a giant of the first age chained under the mountains so long that his hide has gone to weathered stone and
## the rock has grown over him - crags on his shoulders and along his spine, a cleft crest of rock on his brow like the
## Horns above the cleft he came out of, the old kings' iron still on him (manacles, a collar, a chain wound round his
## waist, fetters round his ankles) and the last chain hanging from his left wrist. Under the slab of rock on his breast
## his heart burns cold and white.
##
##   WorldbreakerModel
##   └ Model                      assets/creatures/stormcaller.glb (its meshes hidden: only its skeleton is used)
##     └ stormcaller_rig
##       ├ Skeleton3D             the clips
##       │ ├ Hide                 his body: one skinned mesh (worldbreaker_skin.gdshader)
##       │ ├ Dressing             the rock and iron that never comes off him, skinned (the same shader)
##       │ ├ Wrap                 the rotten hide wound round his loins, skinned
##       │ ├ On_<bone> -> <plate> the crags that break (the record's pieces): crown, mantle_l, mantle_r, breaststone,
##       │ │                      shackle_l, shackle_r - each its own material (its cracks)
##       │ └ On_spine_03 -> Heart the heart (worldbreaker_heart.gdshader) and its light; On_head -> Eyes
##       └ AnimationPlayer        the Stormcaller's library and his own (WorldbreakerClips.LIBRARY)

const SCALE := 60.0 / 34.0
const SKIN_SHADER := "res://assets/shaders/worldbreaker_skin.gdshader"
const HEART_SHADER := "res://assets/shaders/worldbreaker_heart.gdshader"
const HEART_GLOW_SHADER := "res://assets/shaders/worldbreaker_heart_glow.gdshader"
## The Stormcaller's pieces, none drawn.
const HIDDEN := ["beard", "bell", "rod", "crown", "pauldron_l", "pauldron_r", "lodestone", "bracer", "greave_l", "greave_r"]
## The crags that break (the record's pieces) and the bone each rides.
const PLATE_PIECES := {"crown": "head", "mantle_l": "spine_03", "mantle_r": "spine_03", "breaststone": "spine_03",
	"shackle_l": "calf_l", "shackle_r": "calf_r"}
## His heart in his breast (model space, the rest pose).
const HEART_AT := Vector3(0.0, 24.9, 3.05)
## F2: how much broader his shoulders and chest are than F1 made them, and how much bigger his hands.
const SHOULDER_BROADEN := 0.1
const HAND_SCALE := 1.2

var life := 1.0
var heart_bare := false
var wrath := 0.0
var skin_material: ShaderMaterial = null
var heart_material: ShaderMaterial = null
var wrap_material: StandardMaterial3D = null
var eye_material: StandardMaterial3D = null
var heart_light: OmniLight3D = null
var heart_glow: MeshInstance3D = null
var heart_glow_material: ShaderMaterial = null
## Piece name -> its bone; the bones' attachments.
var piece_bones := {}
var attachments := {}
var hide: MeshInstance3D = null
var dressing: MeshInstance3D = null
var wrap: MeshInstance3D = null
var triangle_count := 0
## F2: the finger meshes ("l_open", "l_closed", "r_open", "r_closed") and the grip shown (Vector2i(left, right)).
var fingers := {}
var grip := Vector2i(-1, -1)
var _skin: Skin = null
var _bind_of := {}


func build() -> bool:
	if not super():
		return false
	body.visible = false
	for n: String in pieces.keys():
		(pieces[n] as MeshInstance3D).visible = false
	pieces.clear()
	plate_materials.clear()
	skin_material = ShaderMaterial.new()
	skin_material.shader = load(SKIN_SHADER)
	skin_material.set_shader_parameter(&"heart_pos", HEART_AT)
	_skin = Skin.new()
	for b: String in WorldbreakerClips.BONES:
		var i := skeleton.find_bone(b)
		if i >= 0:
			_bind_of[b] = _skin.get_bind_count()
			_skin.add_bind(i, skeleton.get_bone_global_rest(i).affine_inverse())
	_build_hide()
	_build_fingers()
	_build_dressing()
	_build_wrap()
	_build_plates()
	_build_heart()
	_build_eyes()
	WorldbreakerClips.install(self)
	pose("idle", 0.0)
	return true


# --------------------------------------------------------------------------- frames

func rest(bone: String) -> Transform3D:
	var i := skeleton.find_bone(bone)
	return skeleton.get_bone_global_rest(i) if i >= 0 else Transform3D.IDENTITY


func joint(bone: String) -> Vector3:
	return rest(bone).origin


## A limb's frame from bone `a`'s head toward `b`'s: [along, x (outward: toward `out`), z (toward `front`)].
static func frame(from: Vector3, to: Vector3, out: Vector3, front := Vector3.BACK) -> Array:
	var along := (to - from).normalized()
	var z := front - along * along.dot(front)
	if z.length() < 1e-3:
		z = Vector3.UP - along * along.dot(Vector3.UP)
	z = z.normalized()
	var x := along.cross(z).normalized()
	if x.dot(out) < 0.0:
		x = -x
	return [along, x, z]


static func g(y: float, at: float, w: float) -> float:
	return exp(-((y - at) / w) * ((y - at) / w))


static func lw(a: String, b: String, t: float) -> Dictionary:
	t = clampf(t, 0.0, 1.0)
	return {a: 1.0 - t, b: t}


## A section's bones along the spine at height `y` (model space).
static func spine_w(y: float) -> Dictionary:
	var chain := [["pelvis", 18.4], ["spine_01", 20.8], ["spine_02", 22.1], ["spine_03", 23.7], ["spine_03", 29.2],
		["neck_01", 30.3], ["head", 31.4]]
	if y <= float(chain[0][1]):
		return {"pelvis": 1.0}
	for i in chain.size() - 1:
		var y0 := float(chain[i][1])
		var y1 := float(chain[i + 1][1])
		if y <= y1:
			var t := (y - y0) / (y1 - y0)
			if str(chain[i][0]) == str(chain[i + 1][0]):
				return {str(chain[i][0]): 1.0}
			return lw(str(chain[i][0]), str(chain[i + 1][0]), t)
	return {"head": 1.0}


func _builder(skinned := true) -> WorldbreakerBody:
	return WorldbreakerBody.new(skinned, _bind_of)


func _skinned_instance(name: String, b: WorldbreakerBody, mat: Material) -> MeshInstance3D:
	var m := b.mesh()
	if m == null:
		return null
	triangle_count += b.triangles()
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = m
	mi.skin = _skin
	mi.material_override = mat
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	return mi


## Hangs a mesh made in model space (the rest pose) under the bone that carries it.
func _hang(piece: String, b: WorldbreakerBody, bone: String, mat: Material) -> MeshInstance3D:
	var mesh := b.mesh()
	var i := skeleton.find_bone(bone)
	if mesh == null or i < 0:
		return null
	triangle_count += b.triangles()
	var a: BoneAttachment3D = attachments.get(bone)
	if a == null:
		a = BoneAttachment3D.new()
		a.name = "On_" + bone
		a.bone_name = bone
		skeleton.add_child(a)
		attachments[bone] = a
	var mi := MeshInstance3D.new()
	mi.name = piece
	mi.mesh = mesh
	mi.transform = skeleton.get_bone_global_rest(i).affine_inverse()
	mi.material_override = mat
	a.add_child(mi)
	piece_bones[piece] = bone
	return mi


# --------------------------------------------------------------------------- the hide

func _build_hide() -> void:
	var b := _builder()
	_torso(b)
	_head(b)
	for s: String in ["l", "r"]:
		_arm(b, s)
		_hand(b, s)
		_leg(b, s)
		_foot(b, s)
	hide = _skinned_instance("Hide", b, skin_material)


## The torso and the neck: one tube from his seat to under his jaw - the great barrel of his chest, the shoulders'
## mass, the trapezius running up into a neck like a tree's bole, the hunch of his upper back.
func _torso(b: WorldbreakerBody) -> void:
	var ys := [15.9, 16.6, 17.4, 18.3, 19.2, 20.1, 21.0, 21.9, 22.8, 23.7, 24.6, 25.5, 26.4, 27.2, 27.9, 28.5, 29.0,
		29.5, 30.0, 30.5, 31.0]
	var rx := [2.4, 3.0, 3.4, 3.65, 3.7, 3.45, 3.3, 3.35, 3.55, 3.85, 4.2, 4.45, 4.55, 4.5, 4.25, 3.8, 3.1, 2.4, 2.0,
		1.85, 1.75]
	var rz := [1.9, 2.4, 2.6, 2.6, 2.55, 2.45, 2.4, 2.45, 2.6, 2.8, 3.0, 3.15, 3.15, 3.05, 2.85, 2.6, 2.35, 2.05, 1.85,
		1.72, 1.62]
	var zc := [0.0, -0.05, -0.15, -0.15, -0.05, 0.05, 0.12, 0.18, 0.24, 0.28, 0.32, 0.36, 0.3, 0.18, 0.02, -0.18, -0.25,
		-0.02, 0.3, 0.48, 0.58]
	var front := PI * 0.5
	var back := -PI * 0.5
	var rings: Array = []
	for i in ys.size():
		var y := float(ys[i])
		var bumps := [
			[back - 0.55, 0.55 * g(y, 17.7, 0.9), 0.5], [back + 0.55, 0.55 * g(y, 17.7, 0.9), 0.5],   # the seat
			[front, 0.22 * g(y, 21.4, 1.2), 0.7],   # the belly
			[front - 0.62, 0.5 * g(y, 25.6, 1.0), 0.42], [front + 0.62, 0.5 * g(y, 25.6, 1.0), 0.42],   # the breast
			[front, -0.18 * g(y, 25.4, 1.6), 0.14],   # the breastbone's groove
			[back, -0.22 * g(y, 24.0, 4.0), 0.14],   # the spine's groove
			[back - 1.0, 0.35 * g(y, 25.0, 1.6), 0.4], [back + 1.0, 0.35 * g(y, 25.0, 1.6), 0.4],   # the back's wings
			[back - 0.5, 0.45 * g(y, 28.3, 0.7), 0.5], [back + 0.5, 0.45 * g(y, 28.3, 0.7), 0.5],   # the trapezius
			[back, 0.5 * g(y, 28.0, 1.1), 0.9],   # the hunch over his shoulders
			[0.0, 0.18 * g(y, 19.6, 0.6), 0.3], [PI, 0.18 * g(y, 19.6, 0.6), 0.3],   # the hips' crests
			[0.0, -0.12 * g(y, 21.2, 0.8), 0.4], [PI, -0.12 * g(y, 21.2, 0.8), 0.4],   # the waist
			[front - 0.6, -0.12 * g(y, 24.3, 0.4), 0.5], [front + 0.6, -0.12 * g(y, 24.3, 0.4), 0.5],   # under the breast
		]
		var ao := 0.75 if y < 16.8 else 1.0
		# F2: the shoulders' and the chest's breadth (a titan's yoke, not a man's), the waist kept
		var broad := 1.0 + SHOULDER_BROADEN * g(y, 27.4, 1.9)
		rings.append(WorldbreakerBody.ring(Vector3(0, y, float(zc[i])), Vector3.RIGHT, Vector3.BACK, float(rx[i]) * broad,
			float(rz[i]) * (1.0 + 0.4 * (broad - 1.0)), spine_w(y), bumps, 0.5, ao))
	b.tube(rings, 36, true, false)


## The head: a heavy jaw and a broad mouth set in a stone face, a ridge of brow over deep sockets, a broad nose.
func _head(b: WorldbreakerBody) -> void:
	var front := PI * 0.5
	var spec := [
		# [y, rx, rz, zc, bumps]
		[30.45, 1.6, 1.55, 0.5, []],
		[30.85, 1.35, 1.3, 1.0, [[front, 0.28, 0.3], [front - 0.8, 0.12, 0.3], [front + 0.8, 0.12, 0.3]]],
		[31.2, 1.6, 1.45, 1.0, [[front, 0.3, 0.38], [front - 0.95, 0.28, 0.3], [front + 0.95, 0.28, 0.3]]],
		[31.55, 1.68, 1.5, 0.95, [[front, -0.2, 0.5], [front - 1.0, 0.22, 0.3], [front + 1.0, 0.22, 0.3]]],
		[31.9, 1.72, 1.52, 0.9, [[front, 0.42, 0.17], [front - 0.62, 0.3, 0.22], [front + 0.62, 0.3, 0.22],
			[front - 1.1, 0.12, 0.3], [front + 1.1, 0.12, 0.3]]],
		[32.3, 1.72, 1.5, 0.82, [[front, 0.75, 0.15], [front - 0.55, 0.3, 0.2], [front + 0.55, 0.3, 0.2]]],
		[32.65, 1.72, 1.5, 0.75, [[front, 0.4, 0.11], [front - 0.42, -0.5, 0.17], [front + 0.42, -0.5, 0.17],
			[front - 0.85, 0.15, 0.2], [front + 0.85, 0.15, 0.2]]],
		[33.0, 1.8, 1.6, 0.68, [[front, 0.75, 0.8], [front - 0.42, 0.35, 0.25], [front + 0.42, 0.35, 0.25]]],
		[33.35, 1.7, 1.55, 0.5, [[front, 0.25, 0.7]]],
		[33.75, 1.45, 1.38, 0.3, [[front, 0.05, 0.6]]],
		[34.1, 1.0, 0.98, 0.12, []],
		[34.32, 0.42, 0.42, 0.0, []],
	]
	var rings: Array = []
	for s: Array in spec:
		var y := float(s[0])
		var w := {"head": 1.0} if y > 30.9 else {"neck_01": 0.4, "head": 0.6}
		rings.append(WorldbreakerBody.ring(Vector3(0, y, float(s[3])), Vector3.RIGHT, Vector3.BACK, float(s[1]),
			float(s[2]), w, s[4], 0.45))
	b.tube(rings, 36, false, true)
	# his beard: slabs of stone hanging from his jaw and chin, long as the age he slept
	var beard := [[Vector3(0.0, 30.2, 2.25), Vector3(0.7, 1.35, 0.45), 0.0], [Vector3(0.85, 30.45, 2.0),
		Vector3(0.55, 1.15, 0.4), 12.0], [Vector3(-0.85, 30.45, 2.0), Vector3(0.55, 1.15, 0.4), -12.0],
		[Vector3(1.45, 30.9, 1.45), Vector3(0.42, 0.95, 0.38), 20.0], [Vector3(-1.45, 30.9, 1.45),
		Vector3(0.42, 0.95, 0.38), -20.0], [Vector3(0.35, 29.4, 2.4), Vector3(0.45, 0.9, 0.35), 6.0],
		[Vector3(-0.4, 29.3, 2.35), Vector3(0.4, 0.85, 0.32), -8.0]]
	for k in beard.size():
		var at: Vector3 = beard[k][0]
		b.crag(at, Basis(Vector3.BACK, deg_to_rad(float(beard[k][2]))).rotated(Vector3.RIGHT, deg_to_rad(-12.0))
			.scaled_local(beard[k][1]), 700 + k, {"head": 1.0}, 0.35, 12, 0.85)


## An arm: the deltoid's cap, the long muscles of the upper arm, the elbow, the forearm thick as a tower.
func _arm(b: WorldbreakerBody, s: String) -> void:
	var out := Vector3(1.0 if s == "l" else -1.0, 0, 0)
	var sh := joint("upperarm_" + s)
	var el := joint("lowerarm_" + s)
	var wr := joint("hand_" + s)
	var up := "upperarm_" + s
	var low := "lowerarm_" + s
	var hand := "hand_" + s
	var f := frame(sh, el, out)
	var along: Vector3 = f[0]
	var x: Vector3 = f[1]
	var z: Vector3 = f[2]
	var la := sh.distance_to(el)
	var front := PI * 0.5
	var back := -PI * 0.5
	var rings: Array = []
	# F2: the deltoid's cap starts inside the torso's shoulder and swells over the joint (the arm grows out of the yoke
	# instead of meeting it as a tube), the upper arm and the forearm a size heavier
	for sp: Array in [[-1.6, 2.3, 2.5, {"spine_03": 0.9, up: 0.1}, [[0.0, 0.2, 0.8]]],
			[-0.7, 2.55, 2.6, {"spine_03": 0.65, up: 0.35}, [[0.0, 0.35, 0.8], [front, 0.15, 0.5]]],
			[0.35, 2.55, 2.45, {"spine_03": 0.3, up: 0.7}, [[0.0, 0.45, 0.75], [front, 0.18, 0.5], [back, 0.15, 0.5]]],
			[1.5, 2.2, 2.15, {up: 1.0}, [[0.0, 0.3, 0.6], [front, 0.16, 0.5]]],
			[2.6, 1.9, 2.0, {up: 1.0}, [[front, 0.34, 0.45], [back, 0.26, 0.5]]],
			[3.8, 1.62, 1.68, {up: 1.0}, [[front, 0.2, 0.45], [back, 0.2, 0.5]]],
			[la - 0.5, 1.42, 1.45, {up: 0.8, low: 0.2}, []],
			[la + 0.0, 1.38, 1.38, {up: 0.5, low: 0.5}, [[back, 0.22, 0.4]]],
			[la + 0.7, 1.34, 1.34, {up: 0.2, low: 0.8}, [[back, 0.12, 0.4]]]]:
		var t := float(sp[0])
		rings.append(WorldbreakerBody.ring(sh + along * t, x, z, float(sp[1]), float(sp[2]), sp[3], sp[4], 0.5))
	b.tube(rings, 26, true, false)
	var f2 := frame(el, wr, out)
	along = f2[0]
	x = f2[1]
	z = f2[2]
	var lf := el.distance_to(wr)
	rings = []
	for sp: Array in [[-1.0, 1.4, 1.4, {up: 0.75, low: 0.25}, [[back, 0.22, 0.4]]],
			[-0.4, 1.45, 1.42, {up: 0.55, low: 0.45}, [[back, 0.24, 0.4]]],
			[0.5, 1.55, 1.46, {up: 0.25, low: 0.75}, [[0.0, 0.24, 0.6]]],
			[1.5, 1.62, 1.46, {low: 1.0}, [[0.0, 0.26, 0.6], [front, 0.12, 0.5]]],
			[2.8, 1.4, 1.22, {low: 1.0}, []],
			[4.0, 1.18, 1.0, {low: 1.0}, []],
			[lf - 0.35, 1.08, 0.86, {low: 0.75, hand: 0.25}, []],
			[lf + 0.3, 1.06, 0.8, {low: 0.3, hand: 0.7}, []]]:
		rings.append(WorldbreakerBody.ring(el + along * float(sp[0]), x, z, float(sp[1]), float(sp[2]), sp[3], sp[4], 0.5))
	b.tube(rings, 24, false, true)


## The hand's frame: [along (wrist to knuckles), width (across the knuckles), palm (the way the palm faces)].
func hand_frame(s: String) -> Array:
	var wr := rest("hand_" + s)
	var along: Vector3 = wr.basis.y.normalized()
	var inward := Vector3(-1.0 if s == "l" else 1.0, 0, 0)
	var palm := (inward - along * along.dot(inward)).normalized()
	var width := along.cross(palm).normalized()
	return [along, width, palm]


## A great hand (F2: HAND_SCALE the size it was, so a hand reads as big as the boulders it throws). The palm is the
## hide's; the fingers and the thumb are their own meshes, two sets a hand (no finger bones): half closed (open, a
## heavy hand reaching) and closed (a fist round the boulder, the chain or in a blow) - grip_of() picks one by his clip.
func _hand(b: WorldbreakerBody, s: String) -> void:
	var w := {"hand_" + s: 1.0}
	var at := joint("hand_" + s)
	var hf := hand_frame(s)
	var along: Vector3 = hf[0]
	var width: Vector3 = hf[1]
	var palm: Vector3 = hf[2]
	var k := HAND_SCALE
	var rings: Array = []
	for sp: Array in [[0.05, 0.95, 0.68], [0.6, 1.12, 0.62], [1.3, 1.22, 0.56], [1.85, 1.2, 0.52]]:
		rings.append(WorldbreakerBody.ring(at + (along * float(sp[0]) - palm * 0.05) * k, width, palm, float(sp[1]) * k,
			float(sp[2]) * k, w, [], 0.5))
	b.tube(rings, 18, true, true)


## The fingers and the thumb of hand `s`, curled `curl` (0 half closed as he stands, 1 a fist).
func _fingers(b: WorldbreakerBody, s: String, curl: float) -> void:
	var w := {"hand_" + s: 1.0}
	var at := joint("hand_" + s)
	var hf := hand_frame(s)
	var along: Vector3 = hf[0]
	var width: Vector3 = hf[1]
	var palm: Vector3 = hf[2]
	var k := HAND_SCALE
	var sg := -1.0 if s == "l" else 1.0
	# the four fingers, each three joints curling toward the palm
	for f in 4:
		var u := lerpf(-0.82, 0.82, float(f) / 3.0)
		var length: float = [0.62, 0.68, 0.64, 0.5][f] * k
		var r: float = [0.27, 0.28, 0.27, 0.23][f] * k
		var p := at + (along * 1.95 + width * u * 1.05) * k
		var dir := along
		var pts: Array = [p]
		for seg in 3:
			var bend := lerpf(38.0 * (1.0 + 0.25 * seg), 58.0 + 12.0 * seg, curl)
			dir = dir.rotated(width.normalized(), deg_to_rad(bend * sg))
			if dir.dot(palm) < 0.0 and seg > 0 and curl < 0.5:
				dir = dir.rotated(width.normalized(), deg_to_rad(-76.0 * sg))
			p = p + dir * length * (1.0 - 0.12 * curl * seg)
			pts.append(p)
		var fr: Array = []
		for j in pts.size():
			var a: Vector3 = pts[maxi(j - 1, 0)]
			var c: Vector3 = pts[mini(j + 1, pts.size() - 1)]
			var ax := (c - a).normalized()
			var side := width - ax * ax.dot(width)
			fr.append(WorldbreakerBody.ring(pts[j], side, ax.cross(side), r * (1.0 - 0.12 * j), r * (0.92 - 0.1 * j), w, [],
				0.48, 0.85))
		b.tube(fr, 8, true, true)
	# the thumb, from the palm's root across its face (closed: over the curled fingers)
	var tb := at + (along * 0.55 + width * 0.95 + palm * 0.35) * k
	var td := (along * lerpf(0.7, 0.55, curl) + palm * lerpf(0.55, 0.75, curl) - width * lerpf(0.25, 0.7, curl)).normalized()
	var tp: Array = [tb, tb + td * 0.75 * k, tb + (td * 1.3 + palm * 0.15 * (1.0 - curl) - width * 0.25 * curl) * k]
	var tr: Array = []
	for j in tp.size():
		var ax := ((tp[mini(j + 1, 2)] as Vector3) - (tp[maxi(j - 1, 0)] as Vector3)).normalized()
		var side := width - ax * ax.dot(width)
		tr.append(WorldbreakerBody.ring(tp[j], side, ax.cross(side), (0.34 - 0.05 * j) * k, (0.3 - 0.05 * j) * k, w, [],
			0.48, 0.85))
	b.tube(tr, 8, true, true)


func _build_fingers() -> void:
	for s: String in ["l", "r"]:
		for grip: String in ["open", "closed"]:
			var b := _builder()
			_fingers(b, s, 1.0 if grip == "closed" else 0.0)
			var mi := _skinned_instance("Fingers_%s_%s" % [s, grip], b, skin_material)
			if mi != null:
				fingers[s + "_" + grip] = mi
	set_grip(false, false)


## The hands' grip: true closes that hand (a fist).
func set_grip(left: bool, right: bool) -> void:
	for s: String in ["l", "r"]:
		var closed := left if s == "l" else right
		if fingers.has(s + "_open"):
			(fingers[s + "_open"] as MeshInstance3D).visible = not closed
		if fingers.has(s + "_closed"):
			(fingers[s + "_closed"] as MeshInstance3D).visible = closed
	grip = Vector2i(1 if left else 0, 1 if right else 0)


## Which hands are closed at `t` s of `clip` (F2): Vector2i(left, right), 1 closed. Round the boulder from the stoop to
## the throw, the chain in his left hand while he swings and hauls it, the Grasp's hand shut once it has closed, fists in
## Hammerfall, the Backhand, Rupture and the Sundering's tearing.
static func grip_of(clip: String, t: float) -> Vector2i:
	match clip:
		"heave":
			return Vector2i(1, 1) if t >= 0.95 and t < 2.4 else Vector2i(0, 0)
		"cast":
			return Vector2i(1, 0) if t < 1.6 else Vector2i(0, 0)
		"haul":
			return Vector2i(1, 1) if t >= 0.3 and t < 2.3 else Vector2i(0, 0)
		"grasp":
			return Vector2i(1, 0) if t >= 2.3 else Vector2i(0, 0)
		"hammer":
			return Vector2i(1, 1) if t >= 0.4 and t < 2.7 else Vector2i(0, 0)
		"backhand":
			return Vector2i(0, 1) if t >= 0.5 and t < 2.3 else Vector2i(0, 0)
		"rupture":
			return Vector2i(0, 1) if t >= 0.6 and t < 2.4 else Vector2i(0, 0)
		"sunder":
			return Vector2i(1, 1) if t >= 0.6 and t < 2.4 else Vector2i(0, 0)
		"roar":
			return Vector2i(1, 1)
	return Vector2i(0, 0)


func set_grip_for(clip_name: String, t: float) -> void:
	var gr := grip_of(clip_name, t)
	if gr != grip:
		set_grip(gr.x == 1, gr.y == 1)


## A leg: a thigh like a buttress, the knee, the calf's mass behind, a heavy ankle.
func _leg(b: WorldbreakerBody, s: String) -> void:
	var out := Vector3(1.0 if s == "l" else -1.0, 0, 0)
	var hip := joint("thigh_" + s)
	var knee := joint("calf_" + s)
	var ankle := joint("foot_" + s)
	var th := "thigh_" + s
	var ca := "calf_" + s
	var ft := "foot_" + s
	var front := PI * 0.5
	var back := -PI * 0.5
	var f := frame(hip, knee, out)
	var along: Vector3 = f[0]
	var x: Vector3 = f[1]
	var z: Vector3 = f[2]
	var lt := hip.distance_to(knee)
	var rings: Array = []
	for sp: Array in [[-2.4, 2.5, 2.55, {"pelvis": 1.0}, [[0.0, 0.3, 0.8], [back, 0.3, 0.8]]],
			[-1.4, 2.7, 2.65, {"pelvis": 0.85, th: 0.15}, [[0.0, 0.35, 0.7], [back, 0.25, 0.7]]],
			[-0.3, 2.65, 2.6, {"pelvis": 0.55, th: 0.45}, [[0.0, 0.3, 0.6]]],
			[1.2, 2.45, 2.45, {"pelvis": 0.15, th: 0.85}, [[0.0, 0.25, 0.7], [front, 0.15, 0.6]]],
			[3.0, 2.3, 2.3, {th: 1.0}, [[front, 0.3, 0.6], [back, 0.2, 0.6], [0.0, 0.15, 0.5]]],
			[5.0, 2.0, 1.95, {th: 1.0}, [[front - 0.3, 0.3, 0.45], [back, 0.2, 0.6]]],
			[6.6, 1.68, 1.62, {th: 0.9, ca: 0.1}, [[front + 0.4, 0.2, 0.4]]],
			[lt - 0.4, 1.5, 1.48, {th: 0.6, ca: 0.4}, [[front, 0.28, 0.35]]],
			[lt + 0.1, 1.46, 1.46, {th: 0.42, ca: 0.58}, [[front, 0.2, 0.35]]]]:
		rings.append(WorldbreakerBody.ring(hip + along * float(sp[0]), x, z, float(sp[1]), float(sp[2]), sp[3], sp[4], 0.5))
	b.tube(rings, 28, true, false)
	var f2 := frame(knee, ankle, out)
	along = f2[0]
	x = f2[1]
	z = f2[2]
	var lc := knee.distance_to(ankle)
	rings = []
	for sp: Array in [[-0.5, 1.45, 1.45, {th: 0.5, ca: 0.5}, []],
			[0.6, 1.42, 1.5, {th: 0.15, ca: 0.85}, [[back, 0.25, 0.6]]],
			[2.0, 1.45, 1.62, {ca: 1.0}, [[back - 0.3, 0.35, 0.45], [back + 0.35, 0.3, 0.45], [front, -0.05, 0.4]]],
			[3.6, 1.32, 1.45, {ca: 1.0}, [[back, 0.22, 0.6]]],
			[5.4, 1.12, 1.1, {ca: 1.0}, []],
			[7.2, 0.96, 0.92, {ca: 1.0}, []],
			[lc - 0.6, 0.98, 1.0, {ca: 0.75, ft: 0.25}, [[0.0, 0.12, 0.3], [PI, 0.12, 0.3]]],
			[lc + 0.1, 1.02, 1.05, {ca: 0.35, ft: 0.65}, []]]:
		rings.append(WorldbreakerBody.ring(knee + along * float(sp[0]), x, z, float(sp[1]), float(sp[2]), sp[3], sp[4], 0.5))
	b.tube(rings, 24, false, true)


## A foot: broad and flat under him, a heel like a boulder, the toes in a heavy blunt row.
func _foot(b: WorldbreakerBody, s: String) -> void:
	var ankle := joint("foot_" + s)
	var ball := joint("ball_" + s)
	var ft := "foot_" + s
	var bl := "ball_" + s
	var x0 := ankle.x
	var spec := [[-1.25, 0.85, 0.85, 0.78, {ft: 1.0}], [-0.7, 1.02, 1.02, 0.98, {ft: 1.0}],
		[0.3, 1.1, 1.2, 1.1, {ft: 1.0}], [1.5, 0.85, 1.3, 0.82, {ft: 1.0}], [2.6, 0.62, 1.38, 0.58, {ft: 0.5, bl: 0.5}],
		[3.35, 0.5, 1.36, 0.48, {bl: 1.0}], [3.95, 0.42, 1.15, 0.38, {bl: 1.0}]]
	var rings: Array = []
	for sp: Array in spec:
		var zz := ankle.z + float(sp[0])
		var xx := lerpf(x0, ball.x, clampf((zz - ankle.z) / maxf(ball.z - ankle.z, 0.1), 0.0, 1.2))
		var bumps := [[-PI * 0.5, -0.22 * float(sp[3]), 0.9]]   # (the sole flattened)
		if float(sp[0]) > 3.0:
			for t in 4:
				bumps.append([PI * 0.5 + lerpf(-1.0, 1.0, t / 3.0), 0.06, 0.18])
		rings.append(WorldbreakerBody.ring(Vector3(xx, float(sp[1]), zz), Vector3.RIGHT, Vector3.UP, float(sp[2]),
			float(sp[3]), sp[4], bumps, 0.47))
	b.tube(rings, 22, true, true)


# --------------------------------------------------------------------------- the rock and the iron on him

func _build_dressing() -> void:
	var b := _builder()
	# the ridge of crags down his spine and over the hunch of his back
	var seed_value := 11
	for spec: Array in [[21.4, 0.75, 0.0], [22.7, 0.95, 0.15], [24.0, 1.15, -0.2], [25.3, 1.3, 0.25], [26.6, 1.35, -0.15],
			[27.8, 1.2, 0.3], [28.9, 0.9, 0.0]]:
		var y := float(spec[0])
		var s := float(spec[1])
		var zb := -2.55 - 0.35 * g(y, 27.5, 2.0) - 0.15
		var at := Vector3(float(spec[2]), y, zb)
		var basis := Basis(Vector3.RIGHT, deg_to_rad(-35.0)).scaled_local(Vector3(s * 0.9, s * 0.85, s * 0.75))
		b.crag(at, basis, seed_value, spine_w(y), 0.42)
		seed_value += 7
		if y > 22.0 and y < 28.5:
			for side: float in [1.0, -1.0]:
				var at2 := Vector3(side * (1.4 + 0.25 * s), y - 0.4, zb + 0.55)
				b.crag(at2, Basis(Vector3.BACK, side * 0.5).scaled_local(Vector3(s * 0.55, s * 0.5, s * 0.45)), seed_value,
					spine_w(y), 0.4)
				seed_value += 5
	for s: String in ["l", "r"]:
		var sg := 1.0 if s == "l" else -1.0
		var el := joint("lowerarm_" + s)
		var wr := joint("hand_" + s)
		var f := frame(el, wr, Vector3(sg, 0, 0))
		var along: Vector3 = f[0]
		var x: Vector3 = f[1]
		var low := "lowerarm_" + s
		# crags along the outside of the forearm
		for k in 3:
			var t := 1.0 + 1.15 * k
			var at := el + along * t + x * (1.15 - 0.12 * k)
			b.crag(at, Basis.looking_at(along, x).scaled_local(Vector3(0.6 - 0.08 * k, 0.55 - 0.08 * k, 0.85 - 0.1 * k)),
				40 + k + (10 if s == "r" else 0), {low: 1.0}, 0.44)
		# the manacle: a band of the old kings' iron round the wrist
		var lf := el.distance_to(wr)
		b.iron_ring(el + along * (lf - 0.55), along, 1.12, 0.3, {low: 0.8, "hand_" + s: 0.2}, 26, 1.6)
		b.iron_ring(el + along * (lf - 1.15), along, 1.16, 0.18, {low: 1.0}, 26, 1.0)
		# the right manacle's broken chain: three links hanging from its ring
		if s == "r":
			var hang := el + along * (lf - 0.55) - Vector3.UP * 1.1 + x * 0.2
			var pts := PackedVector3Array([hang + Vector3.UP * 0.4, hang - Vector3.UP * 0.8, hang - Vector3.UP * 2.0 + along * 0.3])
			b.chain(pts, 0.95, 0.15, {low: 1.0})
		# crags on the outer thigh and the calf
		var hip := joint("thigh_" + s)
		var knee := joint("calf_" + s)
		var fl := frame(hip, knee, Vector3(sg, 0, 0))
		b.crag(hip + (fl[0] as Vector3) * 2.0 + (fl[1] as Vector3) * 2.3, Basis.looking_at(fl[0], fl[1]).scaled_local(
			Vector3(0.7, 0.9, 1.3)), 60 + (5 if s == "r" else 0), {"thigh_" + s: 1.0}, 0.43)
	# the collar: the old kings' iron round the root of his neck, a broken chain hanging down his back from it
	var collar_axis := Vector3(0, 1, 0.12).normalized()
	b.iron_ring(Vector3(0, 29.9, 0.15), collar_axis, 2.12, 0.26, {"spine_03": 0.8, "neck_01": 0.2}, 32, 1.5)
	var stub := PackedVector3Array([Vector3(0, 29.0, -2.0), Vector3(0.2, 27.6, -2.95), Vector3(0.3, 26.2, -3.35),
		Vector3(0.1, 24.9, -3.25)])
	b.chain(stub, 1.1, 0.2, {"spine_03": 1.0})
	# the chain wound twice round his waist
	for loop: Array in [[20.55, 0.2, 0.0], [19.65, -0.25, 0.35]]:
		var pts := PackedVector3Array()
		var n := 26
		for k in n + 1:
			var a := TAU * float(k) / float(n)
			var y := float(loop[0]) + float(loop[2]) * sin(a)
			pts.append(Vector3(cos(a) * 3.62, y, float(loop[1]) + sin(a) * 2.72))
		b.chain(pts, 1.05, 0.17, {"spine_01": 0.5, "pelvis": 0.5}, 0.32)
	dressing = _skinned_instance("Dressing", b, skin_material)


## The rotten hide wound round his loins: an apron before and behind, ragged at the hem.
func _build_wrap() -> void:
	wrap_material = StandardMaterial3D.new()
	wrap_material.albedo_color = Color(0.3, 0.25, 0.19)
	wrap_material.vertex_color_use_as_albedo = false
	wrap_material.roughness = 0.95
	wrap_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var b := _builder()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var n := 22
	for k in n:
		var a0 := TAU * float(k) / float(n) + rng.randf_range(-0.05, 0.05)
		var a1 := a0 + TAU / float(n) * rng.randf_range(0.95, 1.25)
		var front := sin((a0 + a1) * 0.5)
		var sideways := absf(cos((a0 + a1) * 0.5))
		# long before and behind, short over the hips (the legs move there)
		var bottom := lerpf(15.2, 17.6, sideways) + rng.randf_range(-0.6, 0.6) + (0.4 if front < 0.0 else 0.0)
		var thigh := "thigh_l" if cos((a0 + a1) * 0.5) > 0.0 else "thigh_r"
		var rows := 4
		var grid: Array = []
		for i in rows + 1:
			var t := float(i) / float(rows)
			var y := lerpf(20.4, bottom, t)
			var flare := 0.12 + 0.55 * t
			var row: Array = []
			for a: float in [a0, a1]:
				row.append(Vector3(cos(a) * (3.66 + flare), y - (rng.randf_range(0.0, 0.35) if i == rows else 0.0),
					-0.1 + sin(a) * (2.76 + flare)))
			grid.append(row)
		for i in rows:
			var t := float(i) / float(rows)
			var t2 := float(i + 1) / float(rows)
			var w0 := {"pelvis": 1.0 - 0.5 * t * sideways, thigh: 0.5 * t * sideways}
			var w1 := {"pelvis": 1.0 - 0.5 * t2 * sideways, thigh: 0.5 * t2 * sideways}
			var p00: Vector3 = grid[i][0]
			var p01: Vector3 = grid[i][1]
			var p10: Vector3 = grid[i + 1][0]
			var p11: Vector3 = grid[i + 1][1]
			var nn := (p01 - p00).cross(p10 - p00).normalized()
			if nn.dot(Vector3(p00.x, 0, p00.z)) < 0.0:
				nn = -nn
			var col := Color(0.0, 0.0, rng.randf_range(0.2, 0.5), 1.0)
			var i0 := b._vert(p00, nn, col, b._weights(w0))
			var i1 := b._vert(p01, nn, col, b._weights(w0))
			var i2 := b._vert(p11, nn, col, b._weights(w1))
			var i3 := b._vert(p10, nn, col, b._weights(w1))
			b._i.append_array(PackedInt32Array([i0, i1, i2, i0, i2, i3]))
	wrap = _skinned_instance("Wrap", b, wrap_material)


# --------------------------------------------------------------------------- the crags that break

func _plate_material(name: String) -> ShaderMaterial:
	var m := skin_material.duplicate() as ShaderMaterial
	plate_materials[name] = m
	return m


func _build_plates() -> void:
	# the crown: a crest of rock on his brow cleft in two, its horns sweeping up and back
	var b := _builder(false)
	b.crag(Vector3(0, 34.05, -0.05), Basis().scaled_local(Vector3(1.1, 0.42, 1.05)), 101, {}, 0.4)
	for sg: float in [1.0, -1.0]:
		var pts := [Vector3(0.95 * sg, 33.55, 0.55), Vector3(2.15 * sg, 34.0, 0.15), Vector3(3.45 * sg, 34.6, 0.1),
			Vector3(4.35 * sg, 35.65, 0.5), Vector3(4.65 * sg, 36.95, 1.25), Vector3(4.45 * sg, 38.05, 2.1),
			Vector3(3.95 * sg, 38.8, 2.85)]
		var rings: Array = []
		for k in pts.size():
			var a: Vector3 = pts[maxi(k - 1, 0)]
			var c: Vector3 = pts[mini(k + 1, pts.size() - 1)]
			var ax := (c - a).normalized()
			var side := Vector3(sg, 0, 0) - ax * ax.dot(Vector3(sg, 0, 0))
			var r := 1.05 * pow(1.0 - float(k) / float(pts.size()), 0.8) + 0.06
			var ridges := [[0.4, 0.06 * r / 0.78, 0.3], [2.5, 0.05 * r / 0.78, 0.4], [4.4, 0.07 * r / 0.78, 0.3]]
			rings.append(WorldbreakerBody.ring(pts[k], side, ax.cross(side), r, r * 0.82, {}, ridges, 0.4 + 0.04 * k))
		b.tube(rings, 9, true, true)
	pieces["crown"] = _hang("crown", b, "head", _plate_material("crown"))
	# the mantles: the mountain on his shoulders, crags piled over the trapezius and the shoulder's root
	for s: String in ["l", "r"]:
		var sg := 1.0 if s == "l" else -1.0
		b = _builder(false)
		var cr := [[Vector3(2.35, 29.25, -0.45), Vector3(1.55, 1.15, 1.5), 20.0], [Vector3(3.55, 28.75, 0.05),
			Vector3(1.2, 0.95, 1.25), -15.0], [Vector3(1.4, 29.75, -1.05), Vector3(0.95, 1.05, 0.95), 10.0],
			[Vector3(2.85, 28.55, -1.45), Vector3(1.15, 0.85, 1.0), 35.0], [Vector3(2.6, 30.2, -0.9),
			Vector3(0.7, 1.0, 0.7), 5.0]]
		for k in cr.size():
			var at: Vector3 = cr[k][0]
			at.x *= sg
			var size: Vector3 = cr[k][1]
			var basis := Basis(Vector3.BACK, deg_to_rad(float(cr[k][2]) * sg)).scaled_local(size)
			b.crag(at, basis, 200 + k + (20 if s == "r" else 0), {}, 0.4 + 0.03 * k)
		pieces["mantle_" + s] = _hang("mantle_" + s, b, "spine_03", _plate_material("mantle_" + s))
	# the breaststone: a slab of the mountain grown over his heart
	b = _builder(false)
	b.crag(Vector3(0.0, 25.35, 3.35), Basis(Vector3.RIGHT, deg_to_rad(-8)).scaled_local(Vector3(2.15, 2.2, 0.62)), 301, {}, 0.44,
		18)
	b.crag(Vector3(1.45, 26.55, 3.0), Basis(Vector3.BACK, 0.4).scaled_local(Vector3(0.95, 0.7, 0.5)), 302, {}, 0.4)
	b.crag(Vector3(-1.3, 24.15, 3.05), Basis(Vector3.BACK, -0.3).scaled_local(Vector3(0.9, 0.85, 0.5)), 303, {}, 0.42)
	b.crag(Vector3(-0.4, 26.95, 3.05), Basis(Vector3.BACK, 0.1).scaled_local(Vector3(0.8, 0.5, 0.45)), 304, {}, 0.46)
	pieces["breaststone"] = _hang("breaststone", b, "spine_03", _plate_material("breaststone"))
	# the fetters: the kings' iron round each ankle, the stone grown up over it onto the shin
	for s: String in ["l", "r"]:
		var sg := 1.0 if s == "l" else -1.0
		var knee := joint("calf_" + s)
		var ankle := joint("foot_" + s)
		var f := frame(knee, ankle, Vector3(sg, 0, 0))
		var along: Vector3 = f[0]
		var z: Vector3 = f[2]
		var lc := knee.distance_to(ankle)
		b = _builder(false)
		b.iron_ring(knee + along * (lc - 1.25), along, 1.22, 0.36, {}, 28, 1.7)
		b.iron_ring(knee + along * (lc - 2.15), along, 1.2, 0.2, {}, 28, 1.0)
		b.crag(knee + along * (lc - 3.6) + z * 1.05, Basis.looking_at(along, z).scaled_local(Vector3(1.05, 0.7, 1.7)),
			400 + (10 if s == "r" else 0), {}, 0.42)
		b.crag(knee + along * (lc - 2.6) + z * 0.75 + (f[1] as Vector3) * 0.75, Basis.looking_at(along, z).scaled_local(
			Vector3(0.6, 0.55, 0.8)), 405 + (10 if s == "r" else 0), {}, 0.45)
		# two links left on the fetter's eye where the chain was cut
		var eye := knee + along * (lc - 1.25) + (f[1] as Vector3) * 1.35
		b.chain(PackedVector3Array([eye, eye - Vector3.UP * 0.9 + z * 0.4, eye - Vector3.UP * 1.3 + z * 1.4]), 0.95, 0.17, {})
		pieces["shackle_" + s] = _hang("shackle_" + s, b, "calf_" + s, _plate_material("shackle_" + s))


# --------------------------------------------------------------------------- the heart and the eyes

func _build_heart() -> void:
	heart_material = ShaderMaterial.new()
	heart_material.shader = load(HEART_SHADER)
	heart_material.set_shader_parameter(&"centre", HEART_AT)
	# F2 (decision F2-4): a knot of long crystals breaking outward from a white-hot core sunk in a hollow of his breast
	# (F1's five blunt shards read as a flat blue disc): a ring of shards splayed out of the hollow, a second ring nearer
	# the core thrust forward, the core itself; each shard a faceted crag drawn out along its own direction, so its
	# facets catch the light differently and the cluster has depth
	var b := _builder(false)
	var core := HEART_AT + Vector3(0, 0, -0.35)
	b.crag(core, Basis().scaled_local(Vector3(0.5, 0.58, 0.45)), 500, {}, 1.0, 12)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	for k in 9:
		var a := TAU * float(k) / 9.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(a) * 0.78, sin(a) * 0.85, rng.randf_range(0.55, 0.85)).normalized()
		var length := rng.randf_range(0.95, 1.35)
		var thick := rng.randf_range(0.16, 0.24)
		_shard(b, core + dir * (length * 0.55), dir, length, thick, 510 + k)
	for k in 5:
		var a := TAU * float(k) / 5.0 + 0.4 + rng.randf_range(-0.25, 0.25)
		var dir := Vector3(cos(a) * 0.35, sin(a) * 0.4, 1.0).normalized()
		var length := rng.randf_range(0.75, 1.05)
		_shard(b, core + dir * (length * 0.5), dir, length, rng.randf_range(0.18, 0.26), 530 + k)
	pieces["heart"] = _hang("heart", b, "spine_03", heart_material)
	# the hollow it sits in: a dark socket of broken rock behind and round it, lipped by crags
	var r := _builder(false)
	r.crag(HEART_AT + Vector3(0, 0, -0.75), Basis().scaled_local(Vector3(1.25, 1.35, 0.45)), 519, {}, 0.12, 14, 1.0, 0.25)
	for k in 8:
		var a := TAU * float(k) / 8.0 + 0.2 * sin(float(k) * 2.3)
		var at := HEART_AT + Vector3(cos(a) * 1.35, sin(a) * 1.45, -0.1)
		var size := Vector3(0.62 + 0.14 * sin(float(k) * 1.7), 0.34 + 0.08 * cos(float(k) * 2.9), 0.5)
		r.crag(at, Basis(Vector3.BACK, a).scaled_local(size), 520 + k, {}, 0.42, 12, 1.0, 0.8)
	_hang("heart_rift", r, "spine_03", skin_material)
	# the light it gives: on the hollow's lip, his breast and beard, and the air before it
	heart_glow_material = ShaderMaterial.new()
	heart_glow_material.shader = load(HEART_GLOW_SHADER)
	heart_glow = MeshInstance3D.new()
	heart_glow.name = "HeartGlow"
	var quad := QuadMesh.new()
	quad.size = Vector2(8.0, 8.0)   # (metres: the billboard drops his scale)
	heart_glow.mesh = quad
	heart_glow.material_override = heart_glow_material
	heart_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(attachments["spine_03"] as Node3D).add_child(heart_glow)
	heart_glow.transform = Transform3D(Basis(), (skeleton.get_bone_global_rest(skeleton.find_bone("spine_03")).affine_inverse()
		* (HEART_AT + Vector3(0, 0, 0.5))))
	heart_light = OmniLight3D.new()
	heart_light.name = "HeartLight"
	heart_light.light_color = Color(0.78, 0.88, 1.0)
	heart_light.omni_range = 12.0
	heart_light.light_energy = 0.0
	heart_light.shadow_enabled = false
	(attachments["spine_03"] as Node3D).add_child(heart_light)
	heart_light.transform = Transform3D(Basis(), (skeleton.get_bone_global_rest(skeleton.find_bone("spine_03")).affine_inverse()
		* (HEART_AT + Vector3(0, 0, 1.6))))
	_update_heart()


## One crystal of his heart: a faceted crag drawn out `length` along `dir` (its middle at `at`), `thick` across.
func _shard(b: WorldbreakerBody, at: Vector3, dir: Vector3, length: float, thick: float, seed_value: int) -> void:
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.1:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(dir).normalized()
	var basis := Basis(side * thick, up * thick * 0.85, dir * length * 0.5)
	b.crag(at, basis, seed_value, {}, 1.0, 8)


func _build_eyes() -> void:
	eye_material = StandardMaterial3D.new()
	eye_material.albedo_color = Color(0.05, 0.06, 0.07)
	eye_material.emission_enabled = true
	eye_material.emission = Color(0.7, 0.82, 0.95)
	eye_material.emission_energy_multiplier = 0.55
	var b := _builder(false)
	for sg: float in [1.0, -1.0]:
		b.crag(Vector3(0.6 * sg, 32.55, 1.85), Basis().scaled_local(Vector3(0.15, 0.09, 0.1)), 600 + int(sg), {}, 0.5, 8)
	_hang("eyes", b, "head", eye_material)


# --------------------------------------------------------------------------- his state

func _set_all(param: StringName, value: Variant) -> void:
	if skin_material != null:
		skin_material.set_shader_parameter(param, value)
	for n: String in plate_materials:
		(plate_materials[n] as ShaderMaterial).set_shader_parameter(param, value)


## His wrath (0..1): the cold light in him rising through his cracks (his second and last phases, his roars).
func set_wrath(amount: float) -> void:
	wrath = clampf(amount, 0.0, 1.0)
	_set_all(&"wrath", wrath)
	_update_heart()


## His life (1 .. 0 at his fall): the light going out of him.
func set_life(amount: float) -> void:
	life = clampf(amount, 0.0, 1.0)
	_set_all(&"life", life)
	if eye_material != null:
		eye_material.emission_energy_multiplier = 0.55 * life
	_update_heart()


func set_heart_bare(on: bool) -> void:
	heart_bare = on
	_update_heart()


func _update_heart() -> void:
	if heart_material != null:
		heart_material.set_shader_parameter(&"glow", (0.45 + 0.55 * wrath) * life * (1.0 if heart_bare else 0.6))
	if pieces.has("heart"):
		(pieces["heart"] as MeshInstance3D).visible = heart_bare
	if heart_light != null:
		heart_light.light_energy = (3.0 + 2.0 * wrath) * life if heart_bare else 0.0
		heart_light.visible = heart_bare and life > 0.02
	if heart_glow != null:
		heart_glow.visible = heart_bare and life > 0.02
		heart_glow_material.set_shader_parameter(&"glow", (0.55 + 0.45 * wrath) * life)


## (no storm in him)
func set_charge(amount: float) -> void:
	charge = clampf(amount, 0.0, 1.0)


func plate_names() -> PackedStringArray:
	var out := PackedStringArray()
	for n: String in PLATE_PIECES:
		if pieces.has(n):
			out.append(n)
	return out


func set_plate_crack(name: String, amount: float) -> void:
	var m: ShaderMaterial = plate_materials.get(name)
	if m == null:
		return
	plate_cracks[name] = amount
	m.set_shader_parameter(&"crack", clampf(amount, 0.0, 1.0))


func gear_bone(name: String) -> String:
	return str(piece_bones.get(name, "spine_03"))


func piece_transform(name: String) -> Transform3D:
	var mi := piece(name)
	return mi.global_transform if mi != null else global_transform


func piece_centre(name: String) -> Vector3:
	var mi := piece(name)
	if mi == null or mi.mesh == null:
		return global_position + Vector3.UP * 30.0 * SCALE
	return mi.global_transform * mi.mesh.get_aabb().get_center()


## Where a hand is in the world: the palm's middle (`left`: his left hand: the last chain's end hangs from it).
func palm(left: bool) -> Vector3:
	var s := "l" if left else "r"
	var i := skeleton.find_bone("hand_" + s) if skeleton != null else -1
	if i < 0:
		return global_position
	return skeleton.global_transform * (skeleton.get_bone_global_pose(i) * Vector3(0, 1.2 * HAND_SCALE, 0))


## The left manacle's eye, where the last chain hangs from (world).
func chain_eye() -> Vector3:
	var i := skeleton.find_bone("lowerarm_l") if skeleton != null else -1
	if i < 0:
		return global_position
	var el := rest("lowerarm_l")
	var wr := rest("hand_l")
	var p := el.origin + (wr.origin - el.origin).normalized() * (el.origin.distance_to(wr.origin) - 0.55) - Vector3.UP * 1.25
	return skeleton.global_transform * (skeleton.get_bone_global_pose(i) * (el.affine_inverse() * p))


func rod_point(_which := "head_local") -> Vector3:
	return palm(false)


func mouth() -> Vector3:
	var i := skeleton.find_bone("head") if skeleton != null else -1
	if i < 0:
		return global_position + Vector3.UP * 55.0
	return skeleton.global_transform * (skeleton.get_bone_global_pose(i) * (rest("head").affine_inverse()
		* Vector3(0, 31.7, 2.4)))


func clip_length(name: String) -> float:
	var own := WorldbreakerClips.length_of(self, name)
	return own if own > 0.0 else super(name)


func has_clip(name: String) -> bool:
	return WorldbreakerClips.has(self, name)


func pose(name: String, t: float) -> void:
	if not WorldbreakerClips.has(self, name):
		return
	clip = name
	clip_time = clampf(t, 0.0, clip_length(name))
	var full := StringName(String(WorldbreakerClips.LIBRARY) + "/" + name)
	player.play(full)
	player.seek(clip_time, true)
	player.advance(0.0)
	set_grip_for(name, clip_time)   # F2
