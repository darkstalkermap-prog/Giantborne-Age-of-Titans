extends Node
## HOME3 (docs/systems/HOME3.md): writes the trophy heads of the giant's hall - each titan's own head, cut from his own
## model at the neck - to assets/home/heads/<titan>.res (HomeHeads reads them). Reads the creature assets, never writes
## them. Run it again whenever a titan's model changes (test_home3 says so when a source no longer matches):
##
##   tools/gd.sh --headless --path . res://tools/home3_heads.tscn
##   tools/gd.sh --headless --path . res://tools/home3_heads.tscn -- --only=titan.frostbound --verbose
##
## For each titan: his model is built as his rig builds it (his own body and head where he has them) and set in its
## rest pose. Every mesh drawn in his head's own picture (his head, and the crown, helm, brow plate or horns cut from
## it) - for Orrik, a giant like the player, the meshes of his head, eyes, hair, beard and helm - is skinned on the CPU
## to plain triangles in model space, and each corner keeps how much of it the head bone (and the bones under it: the
## jaw, the hair) carries. A triangle mostly carried by the head stays; the neck under it goes, so the cut follows the
## line where his head turns on his neck - behind the jaw, under the beard - and not a flat slice through his face.
## The head is then stood up (the neck's line straight up, his face toward +Z), the cut's middle at the origin, scaled
## to its display height (HomeHeads.height_m), and saved with LODs, one surface per picture (named by the picture's
## path). The collar that hides the cut is sized from the neck's ring (the metadata's collar_r). A titan whose head
## does not come out (no head meshes, or too few triangles left) gets a statue instead: his whole model in its rest
## pose, saved the same way (kind "statue"). The mesh's metadata says which, what it came from and the source's MD5.

const OUT_DIR := "res://assets/home/heads"
const MIN_TRIS := 400
## A triangle stays when the head carries at least this share of its corners on average.
const KEEP := 0.5

var only := ""
var verbose := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
		elif a == "--verbose":
			verbose = true
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for titan: String in HomeHeads.SOURCES:
		if only != "" and titan != only:
			continue
		var r: Dictionary = await _one(titan)
		print("HOME3_HEADS %s %s" % [titan, JSON.stringify(r)])
	get_tree().quit(0)


func _one(titan: String) -> Dictionary:
	var src: Dictionary = HomeHeads.SOURCES[titan]
	var holder := Node3D.new()
	get_tree().root.add_child(holder)
	var model := _build(src, holder)
	if model == null:
		holder.queue_free()
		return {"ok": false, "why": "no model"}
	await get_tree().process_frame
	var sk := _skeleton(model)
	if sk != null:
		sk.reset_bone_poses()
		sk.force_update_all_bone_transforms()
	await get_tree().process_frame
	await get_tree().process_frame
	var to_model := holder.global_transform.affine_inverse()
	var head_b := sk.find_bone("head") if sk != null else -1
	var neck_b := sk.find_bone("neck_01") if sk != null else -1
	var head_p := to_model * (sk.global_transform * sk.get_bone_global_pose(head_b).origin) if head_b >= 0 else Vector3.ZERO
	var neck_p := to_model * (sk.global_transform * sk.get_bone_global_pose(neck_b).origin) if neck_b >= 0 else Vector3.ZERO
	var head_set := _under(sk, head_b)
	var kind := "head"
	var tris := _collect(model, to_model, src, true, head_set)
	if verbose:
		_describe(tris, neck_p, head_p)
	var by_weights := str(src.get("cut", "")) == "weights"
	if by_weights:
		tris = _keep_head(tris)
	var count := _count(tris)
	if count < MIN_TRIS or head_b < 0 or neck_b < 0 or bool(src.get("statue", false)):
		kind = "statue"
		tris = _collect(model, to_model, src, false, head_set)
		count = _count(tris)
	var mesh := _finish(tris, kind, titan, neck_p, by_weights and kind == "head", float(src.get("face", 1.0)) < 0.0,
		float(src.get("trim", 0.0)) if kind == "head" else 0.0)
	var md5 := FileAccess.get_md5(str(src.scene)) if FileAccess.file_exists(str(src.scene)) else ""
	mesh.set_meta("titan", titan)
	mesh.set_meta("kind", kind)
	mesh.set_meta("source", str(src.scene))
	mesh.set_meta("source_md5", md5)
	var path := OUT_DIR.path_join(HomeHeads.file_of(titan))
	var err := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	holder.queue_free()
	await get_tree().process_frame
	var nv := 0
	for s in mesh.get_surface_count():
		nv += mesh.surface_get_array_len(s)
	return {"ok": err == OK, "kind": kind, "tris": count, "verts": nv, "surfaces": mesh.get_surface_count(),
		"aabb": str(mesh.get_aabb()), "collar_r": mesh.get_meta("collar_r", 0.0)}


## The titan's model under `holder`, built as his rig builds it.
func _build(src: Dictionary, holder: Node3D) -> Node3D:
	if str(src.get("model", "")) == "giant":
		return _build_giant(src, holder)
	var scr: Script = null
	for c in ProjectSettings.get_global_class_list():
		if str(c["class"]) == str(src.model):
			scr = load(str(c["path"]))
	if scr == null:
		return null
	var m := scr.new() as Node3D
	holder.add_child(m)
	return m


## Orrik: the player's giant model in his look (HeirEnemy's), its materials built (the web tier).
func _build_giant(src: Dictionary, holder: Node3D) -> Node3D:
	var m := (load("res://scenes/player/giant_model.tscn") as PackedScene).instantiate() as Node3D
	holder.add_child(m)
	var rec := Appearance.preset_record("appearance_preset." + str(src.get("preset", "")))
	var index: Dictionary = m.get("index")
	GiantLook.build_materials(m, index, "web")
	GiantLook.apply(m, index, Appearance.to_look(rec))
	return m


func _skeleton(model: Node) -> Skeleton3D:
	var s: Variant = model.get("skeleton")
	if s is Skeleton3D:
		return s
	var found := model.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null


## Bone `b` and every bone under it.
static func _under(sk: Skeleton3D, b: int) -> Dictionary:
	var out := {}
	if sk == null or b < 0:
		return out
	var todo := [b]
	while not todo.is_empty():
		var x: int = todo.pop_back()
		out[x] = true
		for c in sk.get_bone_children(x):
			todo.append(c)
	return out


## The picture a mesh is drawn in (its material's albedo texture path; "" when none).
static func picture(mi: MeshInstance3D) -> String:
	var mat := mi.material_override
	if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		mat = mi.get_active_material(0)
	if mat is ShaderMaterial:
		for key: String in ["albedo_tex", "albedo_texture", "texture_albedo"]:
			var t: Variant = (mat as ShaderMaterial).get_shader_parameter(key)
			if t is Texture2D:
				return (t as Texture2D).resource_path
	elif mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
		return (mat as BaseMaterial3D).albedo_texture.resource_path
	return ""


## Every drawn mesh's triangles in model space, by picture: {picture: {"v", "n", "uv", "w" (the head's share)}}.
## `head_only`: only the meshes in the head's picture (or, with the source's "meshes", those named so).
func _collect(model: Node3D, to_model: Transform3D, src: Dictionary, head_only: bool, head_set: Dictionary) -> Dictionary:
	var out := {}
	var names: Array = src.get("meshes", [])
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.layers == 0:
			continue
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var pic := picture(mi)
		if head_only:
			if not names.is_empty():
				var hit := false
				for n: Variant in names:
					hit = hit or str(mi.name).to_lower().contains(str(n))
				if not hit:
					continue
			elif not pic.contains("head_albedo"):
				continue
		var mesh: Mesh = mi.mesh
		var xf := to_model * mi.global_transform
		var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin != null else null
		if sk != null:
			xf = to_model * sk.global_transform
		# a mesh riding a bone (the Hollow's helm) is all head when that bone is
		var fixed_w := 0.0
		var att := mi.get_parent() as BoneAttachment3D
		if att != null and head_set.has(att.bone_idx):
			fixed_w = 1.0
		var key := pic
		if bool(src.get("own_materials", false)):
			key = "own:" + str(mi.name)
		if not out.has(key):
			out[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
				"w": PackedFloat32Array(), "c": PackedColorArray(), "uv2": PackedVector2Array(),
				"mat": mi.material_override if mi.material_override != null else mi.get_active_material(0)}
		var d: Dictionary = out[key]
		var ov: PackedVector3Array = d.v
		var on: PackedVector3Array = d.n
		var ou: PackedVector2Array = d.uv
		var ow: PackedFloat32Array = d.w
		var oc: PackedColorArray = d.c
		var ou2: PackedVector2Array = d.uv2
		for s in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var a := mesh.surface_get_arrays(s)
			var pu: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var pc: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var pu2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
			var hw := PackedFloat32Array()
			if sk != null:
				hw = _skin(a, mi, mesh as ArrayMesh, s, sk, head_set)
			var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			if idx.is_empty():
				idx.resize(pv.size())
				for i in pv.size():
					idx[i] = i
			var nb := xf.basis.inverse().transposed()
			for i in idx.size():
				var j := idx[i]
				ov.append(xf * pv[j])
				on.append((nb * pn[j]).normalized() if j < pn.size() else Vector3.UP)
				ou.append(pu[j] if j < pu.size() else Vector2.ZERO)
				ow.append(hw[j] if j < hw.size() else fixed_w)
				oc.append(pc[j] if j < pc.size() else Color.WHITE)
				ou2.append(pu2[j] if j < pu2.size() else Vector2.ZERO)
		d.v = ov
		d.c = oc
		d.uv2 = ou2
		d.n = on
		d.uv = ou
		d.w = ow
	return out


## Surface `s`'s arrays `a` as drawn now: its blend shapes mixed by `mi`'s weights (the giant's face), then skinned on
## `sk` as it is posed (the rest pose), in the skeleton's space. Returns each vertex's head share (its weights on the
## bones of `head_set`).
static func _skin(a: Array, mi: MeshInstance3D, mesh: ArrayMesh, s: int, sk: Skeleton3D, head_set: Dictionary) -> PackedFloat32Array:
	var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var hw := PackedFloat32Array()
	hw.resize(pv.size())
	if mesh != null and mesh.get_blend_shape_count() > 0:
		var base := pv.duplicate()
		var shapes := mesh.surface_get_blend_shape_arrays(s)
		for b in mini(shapes.size(), mesh.get_blend_shape_count()):
			var w := mi.get_blend_shape_value(b)
			if absf(w) < 0.001:
				continue
			var sv: PackedVector3Array = (shapes[b] as Array)[Mesh.ARRAY_VERTEX]
			for i in mini(sv.size(), pv.size()):
				pv[i] += (sv[i] - base[i]) * w
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] != null else PackedInt32Array()
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
	if bones.is_empty() or pv.is_empty():
		a[Mesh.ARRAY_VERTEX] = pv
		return hw
	var per := bones.size() / pv.size()
	var mats: Array[Transform3D] = []
	var is_head: Array[bool] = []
	for b in mi.skin.get_bind_count():
		var bone := mi.skin.get_bind_bone(b)
		var bn := str(mi.skin.get_bind_name(b))
		if bn != "":
			bone = sk.find_bone(bn)
		mats.append(sk.get_bone_global_pose(bone) * mi.skin.get_bind_pose(b) if bone >= 0 else Transform3D())
		is_head.append(head_set.has(bone))
	for i in pv.size():
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		var tw := 0.0
		var h := 0.0
		for k in per:
			var w := weights[i * per + k]
			if w <= 0.0:
				continue
			var bi := bones[i * per + k]
			var t: Transform3D = mats[bi]
			p += (t * pv[i]) * w
			if i < pn.size():
				n += (t.basis * pn[i]) * w
			tw += w
			if is_head[bi]:
				h += w
		if tw > 0.0:
			pv[i] = p / tw
			hw[i] = h / tw
			if i < pn.size():
				pn[i] = n.normalized()
	a[Mesh.ARRAY_VERTEX] = pv
	a[Mesh.ARRAY_NORMAL] = pn
	return hw


## Keeps the triangles the head carries (KEEP).
static func _keep_head(tris: Dictionary) -> Dictionary:
	return _filter(tris, func(pv: PackedVector3Array, dw: PackedFloat32Array, i: int) -> bool:
		return (dw[i] + dw[i + 1] + dw[i + 2]) / 3.0 >= KEEP)


## The triangles `keep` (pv, dw, first corner) says to keep.
static func _filter(tris: Dictionary, keep: Callable) -> Dictionary:
	var out := {}
	for k: String in tris:
		var d: Dictionary = tris[k]
		var pv: PackedVector3Array = d.v
		var dn: PackedVector3Array = d.n
		var du: PackedVector2Array = d.uv
		var dw: PackedFloat32Array = d.w
		var dc: PackedColorArray = d.c
		var du2: PackedVector2Array = d.uv2
		var ov := PackedVector3Array()
		var on := PackedVector3Array()
		var ou := PackedVector2Array()
		var ow := PackedFloat32Array()
		var oc := PackedColorArray()
		var ou2 := PackedVector2Array()
		for i in range(0, pv.size(), 3):
			if not bool(keep.call(pv, dw, i)):
				continue
			for j in 3:
				ov.append(pv[i + j])
				on.append(dn[i + j])
				ou.append(du[i + j])
				ow.append(dw[i + j])
				oc.append(dc[i + j])
				ou2.append(du2[i + j])
		if not ov.is_empty():
			out[k] = {"v": ov, "n": on, "uv": ou, "w": ow, "c": oc, "uv2": ou2, "mat": d.mat}
	return out


static func _count(tris: Dictionary) -> int:
	var n := 0
	for k: String in tris:
		n += (tris[k].v as PackedVector3Array).size() / 3
	return n


func _describe(tris: Dictionary, neck_p: Vector3, head_p: Vector3) -> void:
	for k: String in tris:
		var pv: PackedVector3Array = tris[k].v
		var dw: PackedFloat32Array = tris[k].w
		var lo := Vector3.INF
		var hi := -Vector3.INF
		var heady := 0
		for i in pv.size():
			lo = lo.min(pv[i])
			hi = hi.max(pv[i])
			if dw[i] >= KEEP:
				heady += 1
		print("  %s: %d tris (%d corners on the head), %s .. %s (neck %s, head %s)" % [k, pv.size() / 3, heady, lo, hi,
			neck_p, head_p])


## The triangles stood up (his face toward +Z), centred, scaled and made one mesh with LODs, a surface per picture.
## The head's origin is the middle of his neck where it is cut (`by_weights`: the ring of corners the neck still
## shares; else under his neck bone `neck_p`, at the lowest point of the back of his neck - a beard or jaw hanging
## lower in front stays whole); the collar's radius (collar_r, display metres) goes in the metadata. A statue stands
## on its origin.
func _finish(tris: Dictionary, kind: String, titan: String, neck_p: Vector3, by_weights: bool, flip: bool,
		trim := 0.0) -> ArrayMesh:
	var turn := Basis(Vector3.UP, PI) if flip else Basis()
	var neck := turn * neck_p
	var ring := PackedVector3Array()
	var origin := Vector3.ZERO
	if kind == "head" and by_weights:
		for k: String in tris:
			var pv: PackedVector3Array = tris[k].v
			var dw: PackedFloat32Array = tris[k].w
			for i in pv.size():
				if dw[i] < 0.95:
					ring.append(turn * pv[i])
		var sum := Vector3.ZERO
		for p: Vector3 in ring:
			sum += p
		origin = sum / float(maxi(ring.size(), 1))
	elif kind == "head":
		# his skull's middle (the middle of what lies between 40 and 75 % of his height), then the bottom of his neck
		# under and behind it (a beard or jaw hanging lower in front is not the neck)
		var bot := INF
		var top := -INF
		var wide := 0.0
		for k: String in tris:
			for p: Vector3 in tris[k].v:
				var q := turn * p
				bot = minf(bot, q.y)
				top = maxf(top, q.y)
		var skull := Vector3.ZERO
		var n := 0
		var lo_x := INF
		var hi_x := -INF
		for k: String in tris:
			for p: Vector3 in tris[k].v:
				var q := turn * p
				var f := (q.y - bot) / maxf(top - bot, 0.01)
				if f > 0.4 and f < 0.75:
					skull += q
					n += 1
					lo_x = minf(lo_x, q.x)
					hi_x = maxf(hi_x, q.x)
		skull /= float(maxi(n, 1))
		wide = hi_x - lo_x
		var low := INF
		for k: String in tris:
			for p: Vector3 in tris[k].v:
				var q := turn * p
				if q.z <= skull.z and Vector2(q.x - skull.x, q.z - skull.z).length() < wide * 0.4:
					low = minf(low, q.y)
		if not is_finite(low):
			low = bot
		var band := (top - bot) * 0.12
		for k: String in tris:
			for p: Vector3 in tris[k].v:
				var q := turn * p
				if q.y < low + band and q.z <= skull.z + band:
					ring.append(q)
		origin = Vector3(skull.x, low + band * 0.5, skull.z)
	var shift := origin
	if trim > 0.0:
		# (what hangs lower than `trim` of his height under the cut - a long braid's end - is left off)
		var crown := -INF
		for k: String in tris:
			for p: Vector3 in tris[k].v:
				crown = maxf(crown, (turn * p - shift).y)
		var floor_y := -trim * crown
		tris = _filter(tris, func(pv: PackedVector3Array, _dw: PackedFloat32Array, i: int) -> bool:
			return (turn * pv[i] - shift).y > floor_y or (turn * pv[i + 1] - shift).y > floor_y \
				or (turn * pv[i + 2] - shift).y > floor_y)
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for k: String in tris:
		for p: Vector3 in tris[k].v:
			var q := turn * p - shift
			lo = lo.min(q)
			hi = hi.max(q)
	var tall := hi.y - (0.0 if kind == "head" else lo.y)
	var k_scale := HomeHeads.height_m(titan, kind) / maxf(tall, 0.01)
	var base := Vector3.ZERO
	if kind == "statue":
		base = Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)
	# the collar: round the cut, out to the neck ring's far corners
	var dists: Array[float] = []
	for q: Vector3 in ring:
		dists.append(Vector2(q.x - origin.x, q.z - origin.z).length())
	dists.sort()
	var collar_r := dists[int(dists.size() * 0.9)] if dists.size() > 12 else tall * 0.2
	var im := ImporterMesh.new()
	for key: String in tris:
		var d: Dictionary = tris[key]
		var pv: PackedVector3Array = d.v
		var pn: PackedVector3Array = d.n
		var pu: PackedVector2Array = d.uv
		var pc: PackedColorArray = d.c
		var pu2: PackedVector2Array = d.uv2
		var own := key.begins_with("own:")
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in pv.size():
			st.set_normal((turn * pn[i]).normalized())
			st.set_uv(pu[i])
			if own:
				st.set_color(pc[i])
				st.set_uv2(pu2[i])
			st.add_vertex((turn * pv[i] - shift - base) * k_scale)
		# weld identical corners so the LODs can simplify
		st.index()
		st.generate_tangents()
		# (the giant's own materials, Orrik's, go with his surfaces: the shaders his kind is drawn with already)
		var mat: Material = (d.mat as Material).duplicate() if own and d.mat is Material else null
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, mat, key)
	im.generate_lods(25.0, 60.0, [])
	var mesh := im.get_mesh()
	mesh.set_meta("collar_r", collar_r * k_scale)
	mesh.set_meta("height_m", (hi.y - lo.y) * k_scale)
	mesh.set_meta("low_m", (lo.y - base.y) * k_scale)
	return mesh
