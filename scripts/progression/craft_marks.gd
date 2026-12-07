class_name CraftMarks
extends RefCounted
## C5 fix-up (docs/systems/C5.md §1.7): the crafting loop's marks on the compass, the mini-map and the world map.
##
## * The pin's materials (material_marks): for every material the pinned recipe still lacks, the nearest known place
##   it comes again from on this level - a region its wanderers walk (the region's anchor: the road node nearest the
##   middle of its roads; known once the giant has entered it, else the nearest of all) or a fallen titan's remains
##   (his site) - with its distance; "here" (distance 0) while the giant stands in that region. They go when enough is
##   held or the pin is taken off (they are worked out from the pin and the bag each time).
## * A fallen titan's remains (remains_marks): every defeated titan with something to harvest whose remains lie on
##   this level, ready or not, and when not, how long until they are (TitanSalvage's clock).
## The HUD's compass works both out every few frames (refresh) and the mini-map and the tracker read what it holds
## (now()), so they are worked out once. Pure reads of GameData, WorldState and the world index.

## The marks' colour: the tracker's "need" green.
const MATERIAL := Color(0.56, 0.88, 0.64)
const REMAINS := Color(0.93, 0.86, 0.66)

## region id -> its anchor (Vector3, level space).
static var _anchors := {}
## What the HUD shows now: {"level", "materials": material_marks, "remains": remains_marks}.
static var _now := {"level": "", "materials": [], "remains": []}


## The anchor of region `region_id`: the road node of the region nearest the middle of its road nodes, else the
## middle of its bounds (Vector3.INF for an unknown region).
static func region_anchor(region_id: String) -> Vector3:
	if _anchors.has(region_id):
		return _anchors[region_id]
	var rec := GameData.get_record(region_id)
	var out := Vector3.INF
	var b: Variant = rec.get("bounds_m")
	if typeof(b) == TYPE_ARRAY and (b as Array).size() == 2:
		out = Vector3((float(b[0][0]) + float(b[1][0])) * 0.5, 0.0, (float(b[0][1]) + float(b[1][1])) * 0.5)
	var idx := WorldIndex.for_level(str(rec.get("level", "")))
	if idx != null:
		var mine := PackedVector3Array()
		for p: Vector3 in idx.road_nodes():
			if idx.region_at(p) == region_id:
				mine.append(p)
		if not mine.is_empty():
			var mid := Vector3.ZERO
			for p: Vector3 in mine:
				mid += p
			mid /= float(mine.size())
			var best_d := INF
			for p: Vector3 in mine:
				var d := Vector2(p.x - mid.x, p.z - mid.z).length()
				if d < best_d:
					best_d = d
					out = p
	_anchors[region_id] = out
	return out


## The places on level `level_id` item `item_id` comes again from: [{"kind": wander | salvage, "text" (the forge's
## words), "position" (level space), "region", "titan", "known"}] - the regions its wanderers walk, the remains of
## the fallen titans that give it.
static func places_of(item_id: String, level_id: String, flags: Dictionary = {}) -> Array:
	var out: Array = []
	var f := flags if not flags.is_empty() else WorldState.flags
	for s: Dictionary in CraftGuide.repeatable_sources(item_id):
		match str(s.kind):
			"wander":
				var region := str(s.region)
				if str(GameData.get_record(region).get("level", "")) != level_id:
					continue
				var at := region_anchor(region)
				if at.is_finite():
					out.append({"kind": "wander", "text": str(s.text), "position": at, "region": region, "titan": "",
						"known": QuestConditions.truthy(f.get(Discovery.region_flag(region)))})
			"salvage":
				var t := CraftGuide.titan(str(s.titan))
				if not CraftGuide.is_defeated(t):
					continue
				var site := TitanSalvage.site(t)
				if site.is_empty() or str(site.level) != level_id:
					continue
				out.append({"kind": "salvage", "text": "%s's remains" % str(t.get("display_name", "")),
					"position": site.at, "region": "", "titan": str(t.id), "known": true})
	return out


## The pinned recipe's missing materials, each at its nearest known place on level `level_id` for a giant at `pos`
## (level space): [{"item", "name", "short" (how many more), "kind", "text", "position", "distance" (m, 0 = here),
## "here"}] - a material with no place on this level is left out; [] when nothing is pinned.
static func material_marks(level_id: String, pos: Vector3) -> Array:
	var out: Array = []
	var rid := CraftGuide.pinned()
	if rid == "" or level_id == "":
		return out
	var idx := WorldIndex.for_level(level_id)
	var here_region := idx.region_at(pos) if idx != null and pos.is_finite() else ""
	for n: Dictionary in CraftGuide.missing(rid):
		var places := places_of(str(n.item), level_id)
		var known: Array = places.filter(func(p: Dictionary) -> bool: return bool(p.known))
		var best := nearest(known if not known.is_empty() else places, pos, here_region)
		if best.is_empty():
			continue
		out.append({"item": str(n.item), "name": str(n.name), "short": int(n.need) - int(n.have), "kind": best.kind,
			"text": best.text, "position": best.position, "distance": best.distance, "here": best.here})
	return out


## The nearest of `places` (places_of) to `pos`, with its "distance" (0 inside its region `here_region`, INF when
## `pos` is not known) and "here"; ties go to the first. {} when there is none.
static func nearest(places: Array, pos: Vector3, here_region := "") -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for p: Dictionary in places:
		var at: Vector3 = p.position
		var here := str(p.region) != "" and str(p.region) == here_region
		var d := 0.0 if here or not pos.is_finite() else Vector2(at.x - pos.x, at.z - pos.z).length()
		if best.is_empty() or d < best_d:
			best_d = d
			best = p.duplicate()
			best["distance"] = d if here or pos.is_finite() else INF
			best["here"] = here
	return best


## The fallen titans' remains on level `level_id` at play time `at_s`: [{"titan", "name" ("Stoneback's remains"),
## "position", "ready", "left_s" (0 when ready), "text" (ready_text)}], in the roster's order.
static func remains_marks(level_id: String, at_s: float) -> Array:
	var out: Array = []
	for t: Dictionary in CraftGuide.roster():
		if not CraftGuide.is_defeated(t) or (t.get("salvage", []) as Array).is_empty():
			continue
		var site := TitanSalvage.site(t)
		if site.is_empty() or str(site.level) != level_id:
			continue
		var left := TitanSalvage.left_s(t, at_s)
		out.append({"titan": str(t.id), "name": "%s's remains" % str(t.get("display_name", "")),
			"position": site.at, "ready": left <= 0.0, "left_s": left, "text": ready_text(left)})
	return out


## "Ready to harvest" or "Ready again in about 4 minutes" (whole minutes, rounded up; "about 1 minute").
static func ready_text(left_s: float) -> String:
	if left_s <= 0.0:
		return "Ready to harvest"
	var m := maxi(1, ceili(left_s / 60.0))
	return "Ready again in about %d minute%s" % [m, "" if m == 1 else "s"]


## "640 m" (to the next 10 m), "here" at 0, "" when not known (INF).
static func distance_text(d: float) -> String:
	if not is_finite(d):
		return ""
	return "here" if d <= 0.0 else "%d m" % maxi(10, roundi(d / 10.0) * 10)


# --------------------------------------------------------------------------- what the HUD shows now

## Works the marks out for the HUD (the compass, every few frames): the giant at `pos` on level `level_id`.
static func refresh(level_id: String, pos: Vector3) -> void:
	_now = {"level": level_id, "materials": material_marks(level_id, pos),
		"remains": remains_marks(level_id, WanderDirector.clock_s())}


## The marks the HUD shows now: {"level", "materials", "remains"}.
static func now() -> Dictionary:
	return _now


static func clear() -> void:
	_now = {"level": "", "materials": [], "remains": []}
	_anchors.clear()
