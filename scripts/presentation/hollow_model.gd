class_name HollowModel
extends StormcallerModel
## The Hollow Titan (E3, decision E3-1): the shell of the last giant king - a full harness of plate made here
## (HollowArmour: no file) on the Stormcaller's skeleton, which carries it by his clips and by HollowClips' own (the
## Stormcaller's body, his bronze, his rod and his beard are not drawn: there is nothing inside the armour). HollowRig
## scales him to 39.6 m (SCALE: the Stormcaller is 34.0) and poses him; the model faces +Z.
##
##   HollowModel
##   └ Model                      assets/creatures/stormcaller.glb (its meshes hidden)
##     └ stormcaller_rig
##       ├ Skeleton3D             the clips
##       │ ├ <piece> (BoneAttachment3D: its bone) -> the plate's mesh: the breakable helm (and crown), pauldron_l/r,
##       │ │                      cuirass (the breastplate), vambrace (the sword arm's), greave_l/r; the rest of the
##       │ │                      harness (backplate, faulds, tassets, culet, cuisses, poleyns, sabatons, gorget,
##       │ │                      rerebraces, couters, the left vambrace, gauntlets); the Kingsword in his right hand
##       │ └ Knot (spine_03)      the oath-knot: a ball of chain in his breast, the strands of chain from it into the
##       │                        shell, its light (pale gold: hollow_knot.gdshader, an OmniLight)
##       └ AnimationPlayer        the Stormcaller's library and his own (HollowClips.LIBRARY)
##
## set_resonance (his echo), set_life (his fall: the light going out of him), set_knot_bare (the breastplate off).

const SCALE := 39.6 / 34.0
const ARMOUR_SHADER := "res://assets/shaders/hollow_armour.gdshader"
const KNOT_SHADER := "res://assets/shaders/hollow_knot.gdshader"
## The Stormcaller's pieces, none drawn.
const HIDDEN := ["beard", "bell", "rod", "crown", "pauldron_l", "pauldron_r", "lodestone", "bracer", "greave_l", "greave_r"]
## The plates that break (the record's pieces).
const PLATE_PIECES := ["helm", "pauldron_l", "pauldron_r", "cuirass", "vambrace", "greave_l", "greave_r"]
## The oath-knot in his breast (model space).
const KNOT_AT := Vector3(0.0, 24.4, 1.4)
const BLADE_M := 15.5
## His own harness (the titans' look, 2026-12): the suit of armour generated from the owner's sheet, cut into these
## same pieces (tools/titans/fit_body.py --pieces; tools/titans/README.md). Each one's mesh takes the place of the one
## made here - same node, same bone or follower - so the plates crack, break off, fly back and fall as before. All of
## it or none: wear_own_body off, or a piece missing from the file, and he is the harness made here.
const HARNESS_SCENE := "res://assets/creatures/hollow_own.glb"
const HARNESS_ALBEDO := "res://assets/creatures/hollow_own_albedo.png"
## The helm's own picture: his helm is cut from a bust generated from the sheet's close crops (fit_body.py --helm),
## not from the whole suit, and is painted in that bust's picture. Without the file the helm is in the suit's.
const HARNESS_HELM_ALBEDO := "res://assets/creatures/hollow_own_head_albedo.png"
const HARNESS_SHADER := "res://assets/shaders/hollow_harness.gdshader"
const HARNESS_CLOTH_SHADER := "res://assets/shaders/hollow_harness_cloth.gdshader"
## Made here whatever he wears: his sword and the oath-knot.
const HARNESS_KEPT := ["kingsword", "knot"]
## Pieces of the generated harness that ride their bone and not the joint's follower: its knee plate lies below the
## knee, on the shin (a plate turned half a bend about a joint it does not straddle swings off the leg).
const HARNESS_ON_BONE := ["poleyn_l", "poleyn_r"]

## True when he wears the generated harness.
var own_harness := false
var harness_material: ShaderMaterial = null
var mantle_material: ShaderMaterial = null
var resonance := 0.0
var life := 1.0
var knot_bare := false
var armour_material: ShaderMaterial = null
var knot_material: ShaderMaterial = null
## The oath-chains' links (HollowRig): the armour's iron.
var chain_material: ShaderMaterial = null
var knot_light: OmniLight3D = null
## Piece name -> its bone; the gear's attachments.
var piece_bones := {}
var attachments := {}
## E5: the joints' followers - a node at each knee, elbow and shoulder turned between the bones either side (halfway;
## the shoulder's 0.62 of the arm's turn), carrying the poleyn, the couter or the pauldron, so the plate sits over the
## bend instead of riding one bone through the next.
var joints := {}
## E5: the mail under the plates (skinned across the joints: it bends where the plates cannot), by name.
var mail := {}
var mail_material: StandardMaterial3D = null
var _skin: Skin = null
var _bind_of := {}
var sword_tip_local := Vector3.ZERO
var sword_hilt_local := Vector3.ZERO
var triangle_count := 0


func build() -> bool:
	if not super():
		return false
	body.visible = false
	for n: String in pieces.keys():
		(pieces[n] as MeshInstance3D).visible = false
	pieces.clear()
	plate_materials.clear()
	armour_material = ShaderMaterial.new()
	armour_material.shader = TitanBody.kept_shader(ARMOUR_SHADER)
	armour_material.set_shader_parameter(&"knot_pos", KNOT_AT)
	chain_material = armour_material.duplicate() as ShaderMaterial
	chain_material.set_shader_parameter(&"seed_offset", 3.7)
	_build_harness()
	_build_joints()
	_build_sword()
	_build_knot()
	if wear_own_body:
		own_harness = _wear_harness()
	_build_mail()
	HollowClips.install(self)
	pose("idle", 0.0)
	return true


func _process(_delta: float) -> void:
	update_joints()


# --------------------------------------------------------------------------- frames

## A bone's rest frame in model space.
func rest(bone: String) -> Transform3D:
	var i := skeleton.find_bone(bone)
	return skeleton.get_bone_global_rest(i) if i >= 0 else Transform3D.IDENTITY


## A section ring round bone `bone`'s axis `t` m along it, its half-axes along the bone's x and z, its centre moved by
## `off` (bone frame).
func bring(bone: String, t: float, rx: float, rz: float, gilt := 0.0, off := Vector3.ZERO, extra := Callable()) -> Array:
	var f := rest(bone)
	return HollowArmour.ring(f * (Vector3(0, t, 0) + off), f.basis.x, f.basis.z, rx, rz, gilt, extra)


## A section ring in model space at height `y` round the body's axis (x his left, z his front).
static func mring(y: float, rx: float, rz: float, zc := 0.0, gilt := 0.0, xc := 0.0, extra := Callable()) -> Array:
	return HollowArmour.ring(Vector3(xc, y, zc), Vector3.RIGHT, Vector3.BACK, rx, rz, gilt, extra)


static func ridge(at: float, height: float, width := 0.28) -> Callable:
	return func(a: float) -> float:
		var d := wrapf(a - at, -PI, PI)
		return height * exp(-(d / width) * (d / width))


## Hangs a mesh made in model space (the rest pose) under the bone that carries it.
func _hang(piece: String, ab: HollowArmour, bone: String, breakable := false) -> MeshInstance3D:
	var mesh := ab.mesh()
	var i := skeleton.find_bone(bone)
	if mesh == null or i < 0:
		return null
	triangle_count += ab.triangles()
	var key := bone
	var a: BoneAttachment3D = attachments.get(key)
	if a == null:
		a = BoneAttachment3D.new()
		a.name = "On_" + bone
		a.bone_name = bone
		skeleton.add_child(a)
		attachments[key] = a
	var mi := MeshInstance3D.new()
	mi.name = piece
	mi.mesh = mesh
	mi.transform = skeleton.get_bone_global_rest(i).affine_inverse()
	if breakable:
		var m := armour_material.duplicate() as ShaderMaterial
		plate_materials[piece] = m
		mi.material_override = m
	else:
		mi.material_override = armour_material
	a.add_child(mi)
	pieces[piece] = mi
	piece_bones[piece] = bone
	return mi


func _ab(t := 0.5) -> HollowArmour:
	var ab := HollowArmour.new()
	ab.tone = t
	return ab


# --------------------------------------------------------------------------- the harness

func _build_harness() -> void:
	var front := PI * 0.5
	var back := -PI * 0.5
	# the breastplate: from the waist to the collar, round his front past his flanks, a ridge down its middle
	var ab := _ab(0.55)
	var r := ridge(front, 0.22, 0.3)
	ab.loft([mring(21.0, 2.95, 2.55, 0.25, 1.0, 0.0, r), mring(21.5, 3.0, 2.7, 0.3, 0.35, 0.0, r),
		mring(23.0, 3.15, 3.0, 0.4, 0.0, 0.0, r), mring(24.8, 3.45, 3.3, 0.45, 0.0, 0.0, r),
		mring(26.4, 3.55, 3.25, 0.45, 0.0, 0.0, r), mring(27.6, 3.4, 2.95, 0.4, 0.0, 0.0, r),
		mring(28.5, 2.85, 2.4, 0.35, 0.3, 0.0, r), mring(29.0, 2.35, 2.0, 0.3, 1.0, 0.0, r)],
		front - 1.95, front + 1.95, 30, 0.3, Transform3D.IDENTITY, 1.0)
	_hang("cuirass", ab, "spine_03", true)
	# the backplate: round his back, its top standing up behind the neck
	ab = _ab(0.45)
	r = ridge(back, 0.12, 0.25)
	ab.loft([mring(21.1, 3.05, 2.65, 0.2, 1.0, 0.0, r), mring(23.0, 3.25, 3.05, 0.25, 0.0, 0.0, r),
		mring(25.0, 3.6, 3.3, 0.3, 0.0, 0.0, r), mring(27.0, 3.6, 3.15, 0.35, 0.0, 0.0, r),
		mring(28.7, 2.9, 2.5, 0.35, 0.0, 0.0, r), mring(29.9, 2.25, 2.05, 0.2, 1.0, 0.0, r)],
		back - 1.85, back + 1.85, 26, 0.28, Transform3D.IDENTITY, 1.0)
	_hang("backplate", ab, "spine_03")
	# the faulds: two lames round the belly and the small of his back, each over the one below
	ab = _ab(0.4)
	ab.loft([mring(20.0, 3.05, 2.7, 0.2, 0.2), mring(21.35, 3.0, 2.62, 0.25, 0.0)], 0.0, TAU, 32, 0.22)
	ab.loft([mring(18.9, 3.2, 2.85, 0.15, 1.0), mring(20.25, 3.12, 2.76, 0.2, 0.0)], 0.0, TAU, 32, 0.22)
	_hang("faulds", ab, "spine_01")
	# the tassets over his thighs (three lames each) and the culet over his seat
	ab = _ab(0.5)
	for s: float in [1.0, -1.0]:
		var u := Vector3(s, 0, 0)
		var lames := [[18.9, 17.3, 2.45], [17.6, 15.9, 2.6], [16.2, 14.4, 2.75]]
		for l: Array in lames:
			var c0 := Vector3(1.95 * s, float(l[0]), 0.35)
			var c1 := Vector3(2.15 * s, float(l[1]), 0.55)
			var rr := float(l[2])
			ab.loft([HollowArmour.ring(c0, u, Vector3.BACK, rr - 0.12, rr * 0.92, 0.0),
				HollowArmour.ring(c1, u, Vector3.BACK, rr + 0.1, rr * 0.98, 1.0)], -0.55, 2.0, 12, 0.18, Transform3D.IDENTITY, 0.6)
	ab.loft([mring(19.2, 3.25, 2.9, 0.0, 0.0), mring(17.0, 3.5, 3.15, -0.2, 1.0)], back - 1.05, back + 1.05, 14, 0.2,
		Transform3D.IDENTITY, 0.6)
	_hang("tassets", ab, "pelvis")
	for side: String in ["l", "r"]:
		# the cuisses: open at the back of the thigh
		var thigh := "thigh_" + side
		ab = _ab(0.5)
		var rf := ridge(-PI * 0.5, 0.18, 0.35)
		ab.loft([bring(thigh, 1.4, 2.0, 2.05, 0.0, Vector3.ZERO, rf), bring(thigh, 3.2, 2.05, 2.1, 0.0, Vector3.ZERO, rf),
			bring(thigh, 5.4, 1.8, 1.85, 0.0, Vector3.ZERO, rf), bring(thigh, 7.1, 1.5, 1.55, 1.0, Vector3.ZERO, rf)],
			PI * 0.5 + 0.6, PI * 0.5 + TAU - 0.6, 22, 0.2, Transform3D.IDENTITY, 0.5)
		_hang("cuisse_" + side, ab, thigh)
		# the poleyn over the knee and its fan
		var calf := "calf_" + side
		ab = _ab(0.6)
		var kf := -PI * 0.5
		ab.loft([bring(calf, -1.3, 0.5, 0.5, 0.0, Vector3(0, 0, -0.9)), bring(calf, -0.9, 1.35, 1.25, 0.0, Vector3(0, 0, -0.5)),
			bring(calf, -0.1, 1.75, 1.6, 0.0, Vector3(0, 0, -0.3)), bring(calf, 0.7, 1.6, 1.45, 0.0, Vector3(0, 0, -0.25)),
			bring(calf, 1.2, 1.4, 1.3, 1.0, Vector3(0, 0, -0.2))], kf - 1.75, kf + 1.75, 16, 0.2, Transform3D.IDENTITY, 1.0)
		_hang("poleyn_" + side, ab, calf)
		# the greave: closed round the shin, a ridge down its front, gilt at its top
		ab = _ab(0.5)
		var rg := ridge(-PI * 0.5, 0.14, 0.3)
		ab.loft([bring(calf, 1.0, 1.5, 1.55, 1.0, Vector3(0, 0, 0.05), rg), bring(calf, 2.6, 1.62, 1.75, 0.0, Vector3(0, 0, 0.15), rg),
			bring(calf, 4.6, 1.5, 1.6, 0.0, Vector3(0, 0, 0.1), rg), bring(calf, 6.6, 1.25, 1.3, 0.0, Vector3.ZERO, rg),
			bring(calf, 8.4, 1.18, 1.22, 1.0, Vector3.ZERO, rg)], 0.0, TAU, 26, 0.24)
		_hang("greave_" + side, ab, calf, true)
		# the sabaton: over the foot (open under it), lames to the toe
		var foot := "foot_" + side
		ab = _ab(0.45)
		var top := -PI * 0.5
		ab.loft([bring(foot, -1.0, 1.1, 1.35, 1.0, Vector3(0, 0, -0.1)), bring(foot, 0.4, 1.3, 1.35),
			bring(foot, 1.8, 1.3, 1.0, 0.0, Vector3(0, 0, -0.2)), bring(foot, 3.0, 1.15, 0.75, 1.0, Vector3(0, 0, -0.4))],
			top - 2.2, top + 2.2, 16, 0.18, Transform3D.IDENTITY, 0.0)
		_hang("sabaton_" + side, ab, foot)
		var ball := "ball_" + side
		ab = _ab(0.45)
		ab.loft([bring(ball, -0.3, 1.15, 0.75, 0.0, Vector3(0, 0, -0.35)), bring(ball, 0.8, 1.05, 0.62, 0.0, Vector3(0, 0, -0.3)),
			bring(ball, 1.6, 0.66, 0.42, 1.0, Vector3(0, 0, -0.2)), bring(ball, 2.0, 0.08, 0.06, 1.0, Vector3(0, 0, -0.12))],
			-PI * 0.5 - 2.0, -PI * 0.5 + 2.0, 12, 0.16)
		_hang("toe_" + side, ab, ball)
		_arm(side)
	# the gorget round his neck, flaring onto the shoulders
	ab = _ab(0.5)
	ab.loft([bring("neck_01", -1.4, 2.65, 2.45, 1.0, Vector3(0, 0, -0.1)), bring("neck_01", -0.7, 2.1, 2.0, 0.0),
		bring("neck_01", 0.5, 1.75, 1.75, 0.0, Vector3(0, 0, 0.2)), bring("neck_01", 1.15, 1.68, 1.7, 1.0, Vector3(0, 0, 0.25))],
		0.0, TAU, 28, 0.2)
	_hang("gorget", ab, "neck_01")
	_helm()
	_mantle()


const MANTLE_SHADER := preload("res://assets/shaders/mantle_sway.gdshader")


## The mantle: a king's cloak hung from his shoulders down his back to his thighs, its hem torn ragged (cloth: its own
## material, both faces drawn).
func _mantle() -> void:
	var ab := _ab(0.5)
	var rows := 9
	var cols := 18
	var back := -PI * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 4402
	var hem: Array[float] = []
	for k in cols + 1:
		hem.append(rng.randf_range(0.0, 3.6) * (0.4 + 0.6 * absf(sin(float(k) * 1.7))))
	var grid: Array = []
	for i in rows:
		var f := float(i) / float(rows - 1)
		var row: Array[Vector3] = []
		for k in cols + 1:
			var y := lerpf(29.6, 11.5, f)
			if i == rows - 1:
				y += hem[k]
			elif i == rows - 2:
				y += hem[k] * 0.35
			var g := clampf((29.6 - y) / 18.0, 0.0, 1.0)
			var rx := lerpf(3.05, 4.9, pow(g, 0.8))
			var rz := lerpf(2.75, 4.4, pow(g, 0.8))
			var zc := lerpf(0.1, -1.4, g)
			var a := back + lerpf(-1.75, 1.75, float(k) / float(cols)) * lerpf(1.0, 0.92, g)
			var fold := 0.18 * sin(float(k) * 2.4) * g
			row.append(Vector3(cos(a) * (rx + fold), y, zc + sin(a) * (rz + fold)))
		grid.append(row)
	ab.sheet(grid, false, 0.12, [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], 0.0, 0.08)
	var mi := _hang("mantle", ab, "spine_03")
	if mi != null:
		# H2: the cloth hangs and swings (MantleSway's pendulum, bent into the sheet by its shader)
		var cloth := ShaderMaterial.new()
		cloth.shader = MANTLE_SHADER
		cloth.set_shader_parameter("albedo", Color(0.2, 0.075, 0.06))
		cloth.set_shader_parameter("top_y", 29.6)
		cloth.set_shader_parameter("hem_y", 11.5)
		mi.material_override = cloth
		var sway := MantleSway.new()
		sway.name = "MantleSway"
		sway.material = cloth
		mi.add_child(sway)


## The helm: a great helm closed round an empty head, its eye-slit open on the dark, a ridge down its face, the crown
## on it (one piece: they break together).
func _helm() -> void:
	var ab := _ab(0.6)
	var face := PI * 0.5
	var rf := ridge(face, 0.2, 0.2)
	var o := Vector3(0, 0, 0.35)
	ab.loft([bring("head", -1.75, 1.85, 2.0, 1.0, o + Vector3(0, 0, -0.1), rf), bring("head", -0.9, 1.95, 2.2, 0.0, o, rf),
		bring("head", -0.1, 2.02, 2.3, 0.0, o, rf), bring("head", 0.42, 2.04, 2.32, 0.5, o, rf)], 0.0, TAU, 30, 0.22)
	ab.loft([bring("head", 0.74, 2.04, 2.32, 0.5, o, rf), bring("head", 1.5, 1.98, 2.24, 0.0, o, rf),
		bring("head", 2.25, 1.75, 1.95, 0.0, o, rf), bring("head", 2.75, 1.3, 1.45, 0.0, o, rf),
		bring("head", 3.05, 0.75, 0.85, 0.0, o), bring("head", 3.2, 0.15, 0.18, 0.0, o)], 0.0, TAU, 30, 0.22)
	# the slit's back: closed behind the eyes
	ab.loft([bring("head", 0.38, 2.04, 2.32, 0.0, o, rf), bring("head", 0.78, 2.04, 2.32, 0.0, o, rf)],
		face + 0.75, face + TAU - 0.75, 22, 0.22)
	# the crown: a gilt circlet and its tines, the front one tallest
	var f := rest("head")
	ab.loft([bring("head", 2.05, 1.95, 2.17, 1.0, o), bring("head", 2.6, 2.0, 2.22, 1.0, o)], 0.0, TAU, 30, 0.12)
	for k in 9:
		var a := face + TAU * float(k) / 9.0
		var dir_l := Vector3(cos(a) * 2.0, 0.0, sin(a) * 2.22)
		var base := f * (Vector3(0, 2.5, 0) + o + dir_l)
		var out := (f.basis * (dir_l.normalized() * 0.28 + Vector3.UP)).normalized()
		var tall := 2.4 if k == 0 else (1.5 if k % 2 == 0 else 1.1)
		ab.spike(base, out, tall, 0.32 if k == 0 else 0.24, 1.0, 7)
	_hang("helm", ab, "head", true)


## An arm's harness: the pauldron (three lames over the shoulder), the rerebrace, the couter, the vambrace and the
## gauntlet.
func _arm(side: String) -> void:
	var up := "upperarm_" + side
	var low := "lowerarm_" + side
	var hand := "hand_" + side
	var ab := _ab(0.55)
	# the lames: the arm's outer side all round but the armpit (the bone's +x points to the body's side, down)
	var a0 := 1.0
	var a1 := TAU - 1.0
	ab.loft([bring(up, -1.7, 0.9, 0.95, 0.0, Vector3(0.35, 0, 0)), bring(up, -1.1, 2.0, 2.05, 0.0, Vector3(0.2, 0, 0)),
		bring(up, -0.3, 2.45, 2.5), bring(up, 0.7, 2.55, 2.6, 0.0), bring(up, 1.05, 2.58, 2.62, 1.0)], a0, a1, 22, 0.24,
		Transform3D.IDENTITY, 1.0)
	ab.loft([bring(up, 0.75, 2.4, 2.45), bring(up, 1.95, 2.62, 2.66, 1.0)], a0 + 0.1, a1 - 0.1, 20, 0.22,
		Transform3D.IDENTITY, 0.6)
	ab.loft([bring(up, 1.7, 2.3, 2.35), bring(up, 2.8, 2.45, 2.5, 1.0)], a0 + 0.2, a1 - 0.2, 20, 0.22,
		Transform3D.IDENTITY, 0.6)
	_hang("pauldron_" + side, ab, up, true)
	ab = _ab(0.45)
	ab.loft([bring(up, 2.6, 1.3, 1.3), bring(up, 3.8, 1.2, 1.22), bring(up, 4.7, 1.1, 1.12, 1.0)], 0.0, TAU, 18, 0.18)
	_hang("rerebrace_" + side, ab, up)
	ab = _ab(0.6)
	ab.loft([bring(low, -1.0, 0.7, 0.7), bring(low, -0.5, 1.4, 1.35), bring(low, 0.3, 1.45, 1.4),
		bring(low, 0.9, 1.15, 1.12, 1.0)], 0.0, TAU, 18, 0.18)
	_hang("couter_" + side, ab, low)
	ab = _ab(0.5)
	ab.loft([bring(low, 0.8, 1.12, 1.06), bring(low, 2.4, 1.15, 1.08), bring(low, 4.0, 0.98, 0.92),
		bring(low, 5.0, 0.95, 0.9, 1.0)], 0.0, TAU, 20, 0.2)
	_hang("vambrace" if side == "r" else "vambrace_l", ab, low, side == "r")
	ab = _ab(0.5)
	ab.loft([bring(hand, -0.4, 1.3, 1.2, 1.0), bring(hand, 0.5, 1.12, 1.0)], 0.0, TAU, 18, 0.16)
	ab.loft([bring(hand, 0.4, 1.0, 0.6), bring(hand, 1.5, 1.05, 0.62), bring(hand, 2.5, 0.98, 0.55, 0.6)], 0.0, TAU, 16, 0.16)
	ab.loft([bring(hand, 2.35, 0.95, 0.55), bring(hand, 3.0, 0.9, 0.52), bring(hand, 3.5, 0.7, 0.42)], 0.0, TAU, 14, 0.14)
	_hang("gauntlet_" + side, ab, hand)


# --------------------------------------------------------------------------- his own harness

## The generated harness on him: every piece's mesh from HARNESS_SCENE in place of the one made here, set so that it
## stands in the rest pose where fit_body.py put it; the plates that break each get a material of their own (their
## cracks), the mantle its cloth and its swing. False, and nothing changed, when a file or a piece is missing.
func _wear_harness() -> bool:
	if not (ResourceLoader.exists(HARNESS_ALBEDO) and ResourceLoader.exists(HARNESS_SHADER)
			and ResourceLoader.exists(HARNESS_CLOTH_SHADER)):
		return false
	var meshes: Dictionary = TitanBody.read(HARNESS_SCENE, skeleton).get("meshes", {})
	for n: String in pieces:
		if n not in HARNESS_KEPT and not meshes.has(n):
			return false
	var paint := load(HARNESS_ALBEDO) as Texture2D
	harness_material = ShaderMaterial.new()
	harness_material.shader = TitanBody.kept_shader(HARNESS_SHADER)
	harness_material.set_shader_parameter(&"albedo_tex", paint)
	harness_material.set_shader_parameter(&"knot_pos", KNOT_AT)
	for n: String in pieces:
		if n in HARNESS_KEPT:
			continue
		var mi := pieces[n] as MeshInstance3D
		var mesh := meshes[n][0] as Mesh
		var skin := meshes[n][1] as Skin
		# the file's mesh in the model's space (the rest pose): where a bone of its skin rests, through that bone's bind
		var in_model := skeleton.get_bone_global_rest(skeleton.find_bone(str(skin.get_bind_name(0)))) * skin.get_bind_pose(0)
		if n in HARNESS_ON_BONE and not (mi.get_parent() is BoneAttachment3D) and attachments.has(piece_bones.get(n, "")):
			mi.get_parent().remove_child(mi)
			(attachments[piece_bones[n]] as BoneAttachment3D).add_child(mi)
		var on := mi.get_parent() as BoneAttachment3D
		if on != null:
			in_model = skeleton.get_bone_global_rest(skeleton.find_bone(on.bone_name)).affine_inverse() * in_model
		triangle_count += _triangles(mesh) - _triangles(mi.mesh)
		mi.mesh = mesh
		mi.transform = in_model
		if n == "mantle":
			# the cloth hangs and swings as the one made here did (MantleSway), bent from its own top to its own hem
			mantle_material = ShaderMaterial.new()
			mantle_material.shader = TitanBody.kept_shader(HARNESS_CLOTH_SHADER)
			mantle_material.set_shader_parameter(&"albedo_tex", paint)
			var box := mesh.get_aabb()
			mantle_material.set_shader_parameter(&"top_y", box.end.y)
			mantle_material.set_shader_parameter(&"hem_y", box.position.y)
			mi.material_override = mantle_material
			var sway := mi.get_node_or_null("MantleSway") as MantleSway
			if sway != null:
				sway.material = mantle_material
		elif n in PLATE_PIECES:
			var m := harness_material.duplicate() as ShaderMaterial
			if n == "helm" and ResourceLoader.exists(HARNESS_HELM_ALBEDO):
				m.set_shader_parameter(&"albedo_tex", load(HARNESS_HELM_ALBEDO) as Texture2D)
			plate_materials[n] = m
			mi.material_override = m
		else:
			mi.material_override = harness_material
	return true


static func _triangles(mesh: Mesh) -> int:
	var am := mesh as ArrayMesh
	if am == null:
		return 0
	var n := 0
	for s in am.get_surface_count():
		var count := am.surface_get_array_index_len(s)
		if count <= 0:
			count = am.surface_get_array_len(s)
		n += count / 3
	return n


# --------------------------------------------------------------------------- the joints (E5)

## The knees, the elbows and the shoulders: a follower each, and the poleyn, the couter and the pauldron moved onto it.
func _build_joints() -> void:
	for side: String in ["l", "r"]:
		for spec: Array in [["knee_" + side, "thigh_" + side, "calf_" + side, "poleyn_" + side, 0.5],
				["elbow_" + side, "upperarm_" + side, "lowerarm_" + side, "couter_" + side, 0.5],
				["shoulder_" + side, "clavicle_" + side, "upperarm_" + side, "pauldron_" + side, 0.62]]:
			var pi := skeleton.find_bone(str(spec[1]))
			var ci := skeleton.find_bone(str(spec[2]))
			if pi < 0 or ci < 0:
				continue
			var n := Node3D.new()
			n.name = "Joint_" + str(spec[0])
			skeleton.add_child(n)
			joints[str(spec[0])] = {"node": n, "p": pi, "c": ci, "rp": skeleton.get_bone_global_rest(pi),
				"rc": skeleton.get_bone_global_rest(ci), "w": float(spec[4])}
			var mi: MeshInstance3D = pieces.get(str(spec[3]))
			if mi != null:
				mi.get_parent().remove_child(mi)
				n.add_child(mi)
				mi.transform = Transform3D.IDENTITY
	update_joints()


## Each follower: the bones either side's turn from their rest, halfway between, about the joint where it now is.
func update_joints() -> void:
	if skeleton == null:
		return
	for k: String in joints:
		var j: Dictionary = joints[k]
		var pp := skeleton.get_bone_global_pose(int(j.p))
		var pc := skeleton.get_bone_global_pose(int(j.c))
		var dp := pp.basis.get_rotation_quaternion() * (j.rp as Transform3D).basis.get_rotation_quaternion().inverse()
		var dc := pc.basis.get_rotation_quaternion() * (j.rc as Transform3D).basis.get_rotation_quaternion().inverse()
		var b := Basis(dp.slerp(dc, float(j.w)))
		(j.node as Node3D).transform = Transform3D(b, pc.origin - b * (j.rc as Transform3D).origin)


## The mail under the plates: dark riveted rings, skinned across the waist, the hips, the shoulders, the elbows and the
## knees, so a bend shows mail where the plates part, not the empty dark or the sky through him.
func _build_mail() -> void:
	mail_material = StandardMaterial3D.new()
	mail_material.albedo_texture = _mail_texture()
	mail_material.albedo_color = Color(0.36, 0.35, 0.36)
	mail_material.metallic = 0.75
	mail_material.roughness = 0.55
	mail_material.uv1_scale = Vector3(14, 6, 1)
	mail_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_skin = Skin.new()
	for b: String in HollowClips.BONES:
		var i := skeleton.find_bone(b)
		if i >= 0:
			_bind_of[b] = _skin.get_bind_count()
			_skin.add_bind(i, skeleton.get_bone_global_rest(i).affine_inverse())
	# the waist: the pelvis to the breast's foot, under the faulds
	var waist: Array = []
	var chain := [["pelvis", 18.4], ["spine_01", 20.77], ["spine_02", 22.03], ["spine_03", 23.1]]
	for y: float in [18.2, 19.0, 19.8, 20.6, 21.4, 22.2, 23.0]:
		waist.append([Vector3(0, y, 0.15), Vector3.RIGHT, Vector3.BACK, 2.82, 2.45, _blend(chain, y)])
	_mail_tube("mail_waist", waist)
	for side: String in ["l", "r"]:
		var sgn := 1.0 if side == "l" else -1.0
		# the hips: the seat and the thigh's top, under the tassets
		var thigh := "thigh_" + side
		var ft := rest(thigh)
		var hip: Array = []
		for t: float in [-0.6, 0.4, 1.4, 2.4, 3.4]:
			var w := clampf((t + 0.4) / 2.4, 0.0, 1.0)
			hip.append([ft * Vector3(0, t, 0) + Vector3(-0.25 * sgn, 0, 0), ft.basis.x, ft.basis.z, 2.0 - 0.08 * t,
				1.95 - 0.08 * t, {"pelvis": 1.0 - w, thigh: w}])
		_mail_tube("mail_hip_" + side, hip)
		# the knees
		var calf := "calf_" + side
		var fk := rest(calf)
		var kl := (fk.origin - ft.origin).length()
		var knee: Array = []
		for t: float in [-3.6, -2.4, -1.2, 0.0, 1.2, 2.4]:
			var w := clampf((t + 1.6) / 3.2, 0.0, 1.0)
			var at := ft * Vector3(0, kl + t, 0) if t < 0.0 else fk * Vector3(0, t, 0)
			var f := ft if t < 0.0 else fk
			knee.append([at, f.basis.x, f.basis.z, 1.46, 1.5, {thigh: 1.0 - w, calf: w}])
		_mail_tube("mail_knee_" + side, knee)
		# the shoulders: the armpit, under the pauldron
		var up := "upperarm_" + side
		var fu := rest(up)
		var shoulder: Array = []
		# (his own harness slopes down from the collar to the shoulder plates: the tube's start, inward of the joint,
		#  stood up out of it beside the neck - under that harness it starts at the joint)
		for t: float in ([0.0, 0.65, 1.3, 1.95, 2.6] if own_harness else [-1.4, -0.4, 0.6, 1.6, 2.6]):
			var w := clampf((t + 1.0) / 2.6, 0.0, 1.0)
			shoulder.append([fu * Vector3(0, t, 0), fu.basis.x, fu.basis.z, 1.5, 1.55, {"spine_03": 1.0 - w, up: w}])
		_mail_tube("mail_shoulder_" + side, shoulder)
		# the elbows
		var low := "lowerarm_" + side
		var fl := rest(low)
		var al := (fl.origin - fu.origin).length()
		var elbow: Array = []
		for t: float in [-2.4, -1.4, -0.4, 0.6, 1.6, 2.4]:
			var w := clampf((t + 1.0) / 2.0, 0.0, 1.0)
			var at := fu * Vector3(0, al + t, 0) if t < 0.0 else fl * Vector3(0, t, 0)
			var f := fu if t < 0.0 else fl
			elbow.append([at, f.basis.x, f.basis.z, 1.04, 1.04, {up: 1.0 - w, low: w}])
		_mail_tube("mail_elbow_" + side, elbow)


## A chain of bones' weights at height `y`: the two bones it lies between (chain: [[bone, y], ...] upward).
static func _blend(chain: Array, y: float) -> Dictionary:
	if y <= float(chain[0][1]):
		return {str(chain[0][0]): 1.0}
	for i in chain.size() - 1:
		var y0 := float(chain[i][1])
		var y1 := float(chain[i + 1][1])
		if y <= y1:
			var w := (y - y0) / (y1 - y0)
			return {str(chain[i][0]): 1.0 - w, str(chain[i + 1][0]): w}
	return {str(chain[chain.size() - 1][0]): 1.0}


## A closed tube of mail through `rings` ([centre, x axis, z axis, rx, rz, {bone: weight}] in model space), skinned.
func _mail_tube(name: String, rings: Array) -> void:
	var cols := 16
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var idx := PackedInt32Array()
	var v := 0.0
	for r in rings.size():
		var ring: Array = rings[r]
		if r > 0:
			v += ((ring[0] as Vector3) - (rings[r - 1][0] as Vector3)).length() / 6.0
		var bw: Dictionary = ring[5]
		var bi := [0, 0, 0, 0]
		var ww := [0.0, 0.0, 0.0, 0.0]
		var k := 0
		for b: String in bw:
			if k < 4 and _bind_of.has(b):
				bi[k] = int(_bind_of[b])
				ww[k] = float(bw[b])
				k += 1
		var x := (ring[1] as Vector3).normalized()
		var z := (ring[2] as Vector3).normalized()
		for c in cols + 1:
			var a := TAU * float(c) / float(cols)
			var d := x * cos(a) * float(ring[3]) + z * sin(a) * float(ring[4])
			verts.append((ring[0] as Vector3) + d)
			norms.append((x * cos(a) / float(ring[3]) + z * sin(a) / float(ring[4])).normalized())
			uvs.append(Vector2(float(c) / float(cols), v))
			for q in 4:
				bones.append(int(bi[q]))
				weights.append(float(ww[q]))
	for r in rings.size() - 1:
		for c in cols:
			var i0 := r * (cols + 1) + c
			var i1 := i0 + cols + 1
			idx.append_array(PackedInt32Array([i0, i1, i0 + 1, i0 + 1, i1, i1 + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = m
	mi.skin = _skin
	mi.material_override = mail_material
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	triangle_count += idx.size() / 3
	mail[name] = mi


## The mail's rings: 32 px, two rows of riveted rings, dark between them.
static func _mail_texture() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var best := 9.0
			for cy in [0, 16, 32]:
				for cx in [0, 16, 32]:
					best = minf(best, Vector2(x - cx, y - cy).length())
			for cy in [8, 24]:
				for cx in [8, 24]:
					best = minf(best, Vector2(x - cx, y - cy).length())
			var ring := 1.0 - clampf(absf(best - 6.0) / 2.2, 0.0, 1.0)
			var c := 0.18 + 0.82 * ring
			img.set_pixel(x, y, Color(c, c * 0.97, c * 0.93))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Shows or hides the mail (his fall: it goes with the harness).
func set_mail_visible(on: bool) -> void:
	for n: String in mail:
		(mail[n] as MeshInstance3D).visible = on


# --------------------------------------------------------------------------- the Kingsword

## The Kingsword in his right hand, along the rod's line (the clips hold the rod: the hilt in his fist, the blade toward
## the rod's head).
func _build_sword() -> void:
	var rod: Dictionary = (entry().get("pieces", {}) as Dictionary).get("rod", {})
	var hl: Array = rod.get("head_local", [7.3, 7.4, 13.8])
	var bl: Array = rod.get("butt_local", [-9.4, -3.5, -15.8])
	var head := Vector3(float(hl[0]), float(hl[1]), float(hl[2]))
	var butt := Vector3(float(bl[0]), float(bl[1]), float(bl[2]))
	var axis := (head - butt).normalized()
	# the grip: the rod's point nearest the palm
	var palm := Vector3(0, 1.3, 0)
	var grip := butt + axis * (palm - butt).dot(axis)
	var xf := rest("hand_r")
	var ab := _ab(0.97)
	var guard := grip + axis * 1.35
	var edge := Vector3.RIGHT - axis * Vector3.RIGHT.dot(axis)
	edge = edge.normalized()
	var flat := axis.cross(edge).normalized()
	ab.blade(guard + axis * 0.2, axis, edge, BLADE_M, 1.7, 0.55, 0.42, xf)
	# the guard's bar, its quillons turned toward the blade, the grip and the pommel
	ab.loft([HollowArmour.ring(guard - edge * 2.5, axis, flat, 0.16, 0.2, 1.0), HollowArmour.ring(guard - edge * 1.2, axis, flat,
		0.3, 0.36, 1.0), HollowArmour.ring(guard, axis, flat, 0.38, 0.42, 1.0), HollowArmour.ring(guard + edge * 1.2, axis, flat,
		0.3, 0.36, 1.0), HollowArmour.ring(guard + edge * 2.5, axis, flat, 0.16, 0.2, 1.0)], 0.0, TAU, 10, 0.12, xf)
	ab.spike(guard + edge * 2.3, (edge + axis * 0.6).normalized(), 0.9, 0.3, 1.0, 6, xf)
	ab.spike(guard - edge * 2.3, (-edge + axis * 0.6).normalized(), 0.9, 0.3, 1.0, 6, xf)
	var g0 := grip - axis * 1.5
	ab.loft([HollowArmour.ring(g0, edge, flat, 0.46, 0.46), HollowArmour.ring(guard, edge, flat, 0.42, 0.42)], 0.0, TAU,
		10, 0.1, xf)
	var pm := grip - axis * 1.9
	ab.loft([HollowArmour.ring(pm - axis * 0.6, edge, flat, 0.25, 0.25, 1.0), HollowArmour.ring(pm - axis * 0.3, edge,
		flat, 0.65, 0.65, 1.0), HollowArmour.ring(pm + axis * 0.2, edge, flat, 0.7, 0.7, 1.0), HollowArmour.ring(pm + axis
		* 0.5, edge, flat, 0.35, 0.35, 1.0)], 0.0, TAU, 12, 0.3, xf)
	sword_hilt_local = guard
	sword_tip_local = guard + axis * (BLADE_M + 0.2)
	_hang("kingsword", ab, "hand_r")


## A point of the sword in the world: its tip ("head_local", as the rod's head is read) or its hilt.
func rod_point(which := "head_local") -> Vector3:
	var i := skeleton.find_bone("hand_r") if skeleton != null else -1
	if i < 0:
		return global_position
	var local := sword_tip_local if which == "head_local" else sword_hilt_local
	return skeleton.global_transform * (skeleton.get_bone_global_pose(i) * local)


# --------------------------------------------------------------------------- the oath-knot

func _build_knot() -> void:
	knot_material = ShaderMaterial.new()
	knot_material.shader = TitanBody.kept_shader(KNOT_SHADER)
	var ab := _ab(0.5)
	# a ball of chain: three loops round the knot's middle, turned to each other, and a fourth through them
	var c := KNOT_AT
	for k in 4:
		var pts := PackedVector3Array()
		var axis := [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(1, 1, 0).normalized()][k] as Vector3
		var u := axis.cross(Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
		var v := axis.cross(u).normalized()
		var rr := 1.05 + 0.12 * float(k)
		for s in 17:
			var a := TAU * float(s) / 16.0
			pts.append(c + (u * cos(a) + v * sin(a)) * rr)
		ab.chain(pts, 0.95, 0.62, 0.13)
	# the strands from it into the shell: up the neck into the helm, to each shoulder, down to the hips, to the back
	for end: Vector3 in [Vector3(0, 29.6, 0.6), Vector3(2.9, 27.7, 0.4), Vector3(-2.9, 27.7, 0.4), Vector3(0.6, 19.6, 0.4),
			Vector3(-0.7, 20.1, -0.2), Vector3(0, 25.4, -1.9)]:
		var mid := c.lerp(end, 0.5) + Vector3(0, -0.5, 0)
		var pts := PackedVector3Array([c + (end - c).normalized() * 1.1, mid, end])
		ab.chain(pts, 0.9, 0.58, 0.12)
	var mi := _hang("knot", ab, "spine_03")
	if mi != null:
		mi.material_override = knot_material
	knot_light = OmniLight3D.new()
	knot_light.name = "KnotLight"
	knot_light.light_color = Color(1.0, 0.72, 0.38)
	knot_light.omni_range = 9.0
	knot_light.light_energy = 1.0
	knot_light.shadow_enabled = false
	var a: BoneAttachment3D = attachments.get("spine_03")
	if a != null:
		a.add_child(knot_light)
		knot_light.transform = Transform3D(Basis(), skeleton.get_bone_global_rest(skeleton.find_bone("spine_03")).affine_inverse() * c)
	_update_knot()


func _update_knot() -> void:
	# (all three evaluated: each remembers its value)
	var fresh := int(_changed(&"knot_life", life)) + int(_changed(&"knot_resonance", resonance)) \
		+ int(_changed(&"knot_bare", knot_bare))
	if fresh == 0:
		return
	var glow := life * (1.0 if knot_bare else 0.55) * (0.8 + 0.4 * resonance)
	if knot_material != null:
		knot_material.set_shader_parameter(&"glow", glow)
		knot_material.set_shader_parameter(&"life", life)
	if knot_light != null:
		knot_light.light_energy = glow * (1.6 if knot_bare else 0.7)
		knot_light.omni_range = 8.0 if knot_bare else 5.5
		knot_light.visible = life > 0.02


# --------------------------------------------------------------------------- his state

func _set_all(param: StringName, value: Variant) -> void:
	if armour_material != null:
		armour_material.set_shader_parameter(param, value)
	if harness_material != null:
		harness_material.set_shader_parameter(param, value)
	for n: String in plate_materials:
		(plate_materials[n] as ShaderMaterial).set_shader_parameter(param, value)


## His echo (0..1): the shell's edges shimmer as it fills.
func set_resonance(amount: float) -> void:
	resonance = clampf(amount, 0.0, 1.0)
	if _changed(&"resonance", resonance):
		_set_all(&"resonance", resonance)
	_update_knot()


## His life (1 .. 0 at his fall): the knot's light going out of the shell.
func set_life(amount: float) -> void:
	life = clampf(amount, 0.0, 1.0)
	if _changed(&"life", life):
		_set_all(&"life", life)
	_update_knot()


func set_knot_bare(on: bool) -> void:
	knot_bare = on
	_update_knot()


## (no storm in him: the charge is the knot's own)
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


## The bone a piece rides.
func gear_bone(name: String) -> String:
	return str(piece_bones.get(name, "spine_03"))


## A piece's mesh posed now: it rides its bone already (its node's own transform).
func piece_transform(name: String) -> Transform3D:
	var mi := piece(name)
	return mi.global_transform if mi != null else global_transform


func piece_centre(name: String) -> Vector3:
	var mi := piece(name)
	if mi == null or mi.mesh == null:
		return global_position + Vector3.UP * 20.0
	return mi.global_transform * mi.mesh.get_aabb().get_center()


func clip_length(name: String) -> float:
	var own := HollowClips.length_of(self, name)
	return own if own > 0.0 else super(name)


func has_clip(name: String) -> bool:
	return HollowClips.has(self, name) or super(name)


func pose(name: String, t: float) -> void:
	if HollowClips.has(self, name):
		clip = name
		clip_time = clampf(t, 0.0, clip_length(name))
		var full := StringName(String(HollowClips.LIBRARY) + "/" + name)
		player.play(full)
		player.seek(clip_time, true)
		player.advance(0.0)
		update_joints()
		return
	super(name, t)
	update_joints()
