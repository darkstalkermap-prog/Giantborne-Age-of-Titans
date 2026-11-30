class_name BagOrder
extends RefCounted
## H1: where each thing sits in the bag (decision H1-4) - the player's own arrangement, kept in the save as
## GameSession.expansion["bag"] (ExpansionState: {"order": [id or "" a cell], "got": [ids as they first came]}).
## Pure but for the dictionary it is handed. A thing not placed yet goes into the first empty cell (in the bag's kind
## order: weapons, armour, trophies, quest things, keys, materials - InventoryScreen.bag_entries); one no longer held
## frees its cell. An old save without an arrangement shows the bag as before (by kind) until the player moves
## something.

const COLS := 8
const SORTS := ["kind", "newest", "name"]
const SORT_NAMES := {"kind": "Sort: by kind", "newest": "Sort: newest first", "name": "Sort: by name"}


## The bag state `bag` made whole ({"order": [], "got": []} when missing or broken).
static func normalized(bag: Variant) -> Dictionary:
	var out := {"order": [], "got": []}
	if typeof(bag) == TYPE_DICTIONARY:
		for k: String in ["order", "got"]:
			if typeof((bag as Dictionary).get(k)) == TYPE_ARRAY:
				for v: Variant in bag[k]:
					out[k].append(str(v) if typeof(v) == TYPE_STRING else "")
	return out


## The cells of the bag: `entries` (InventoryScreen.bag_entries) placed by `bag` (updated in place: what is gone
## leaves, what came is placed and noted in "got"), at least `min_cells` and always a whole row more than the last
## thing (room to move into). Each cell is its entry, or {} when empty.
static func arrange(entries: Array, bag: Dictionary, min_cells := COLS * 5) -> Array:
	var by_id := {}
	for e: Dictionary in entries:
		by_id[str(e.id)] = e
	var order: Array = bag.get("order", [])
	var got: Array = bag.get("got", [])
	var placed := {}
	for i in order.size():
		var id := str(order[i])
		if id == "" or not by_id.has(id) or placed.has(id):
			order[i] = ""
		else:
			placed[id] = true
	var gone: Array = []
	for id: Variant in got:
		if not by_id.has(str(id)):
			gone.append(id)
	for id: Variant in gone:
		got.erase(id)
	var free := 0
	for e: Dictionary in entries:
		var id := str(e.id)
		if not got.has(id):
			got.append(id)
		if placed.has(id):
			continue
		while free < order.size() and str(order[free]) != "":
			free += 1
		if free < order.size():
			order[free] = id
		else:
			order.append(id)
		placed[id] = true
	while not order.is_empty() and str(order.back()) == "":
		order.pop_back()
	bag["order"] = order
	bag["got"] = got
	var n := maxi(min_cells, (ceili(float(order.size()) / COLS) + 1) * COLS)
	var cells: Array = []
	for i in n:
		var id := str(order[i]) if i < order.size() else ""
		cells.append(by_id.get(id, {}) if id != "" else {})
	return cells


## Moves the thing in cell `from` to cell `to` (swapping with what is there). False when `from` is empty or the same.
static func move(bag: Dictionary, from: int, to: int) -> bool:
	var order: Array = bag.get("order", [])
	if from == to or from < 0 or to < 0 or from >= order.size() or str(order[from]) == "":
		return false
	while order.size() <= to:
		order.append("")
	var a: Variant = order[from]
	order[from] = order[to]
	order[to] = a
	while not order.is_empty() and str(order.back()) == "":
		order.pop_back()
	bag["order"] = order
	return true


## Lays the bag out afresh by `mode` (SORTS): by kind (the bag's own order), newest first ("got" backwards) or by name.
static func sort(entries: Array, bag: Dictionary, mode: String) -> void:
	var list := entries.duplicate()
	var got: Array = bag.get("got", [])
	match mode:
		"newest":
			list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return got.find(str(a.id)) > got.find(str(b.id)))
		"name":
			list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return str(a.name).naturalnocasecmp_to(str(b.name)) < 0)
	var order: Array = []
	for e: Dictionary in list:
		order.append(str(e.id))
	bag["order"] = order


## The live bag state (GameSession.expansion["bag"], made whole and kept there).
static func live() -> Dictionary:
	var bag := normalized(GameSession.expansion.get("bag"))
	GameSession.expansion["bag"] = bag
	return bag
