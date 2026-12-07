extends IntegrationSuite
## C5 (docs/systems/C5.md): the crafting loop - every titan has a charm against him, made at any forge from materials
## that something repeatable leaves before he is hunted (a wanderer's farm drop of a wander entry open at his hunt
## stage); every material any recipe needs comes again (a wanderer, a fallen titan's remains) or is a keepsake its
## titan gives as often as the recipes need it; a wanderer's farm drop comes on every kill; a titan's remains pay once
## every TitanSalvage.EVERY_S; the next titan and the Make tab's groups; pin / unpin and the tracker's lines; making a
## charm takes its materials and gives it; the pin goes through a save document and back.

const FORGE := "res://scenes/world/forge.tscn"


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()


func after_each() -> void:
	Quests.tracked_quest_id = ""
	CraftMarks.clear()
	GameSession.expansion = ExpansionState.defaults()
	SaveSlots.delete_slot(true)
	GameSession.persist = false
	WorldState.clear()
	await super()


func _forge() -> Forge:
	var f := (load(FORGE) as PackedScene).instantiate() as Forge
	f.world_id = "test.c5_forge"
	f.position = Vector3(10, 0, 0)
	world.add_child(f)
	return f


## The wander entries' farm drops: item -> the lowest growth stage some entry that leaves it walks at.
func _farm_stage() -> Dictionary:
	var out := {}
	for table: Dictionary in GameData.records_of_type("wander_table"):
		for e: Variant in table.get("entries", []):
			if typeof(e) != TYPE_DICTIONARY or typeof(e.get("farm")) != TYPE_DICTIONARY:
				continue
			var lo := int(e.get("min_stage", 1))
			for def: Variant in e.farm:
				var t := GameData.get_record(str(e.farm[def]))
				for list: String in ["guaranteed", "entries"]:
					for g: Variant in t.get(list, []):
						var item := str(g.get("item", ""))
						out[item] = mini(int(out.get(item, 99)), lo)
	return out


func test_every_titan_has_a_charm_farmable_before_he_is_hunted() -> void:
	var farm := _farm_stage()
	var roster := CraftGuide.roster()
	assert_eq(roster.size(), 10, "the ten titans of the roster")
	for t: Dictionary in roster:
		var charms := CraftGuide.charms_for(str(t.id))
		assert_eq(charms.size(), 1, "%s: one charm against him" % t.id)
		var stage := int(t.get("hunt_stage", 0))
		assert_true(stage >= 1 and stage <= 10, "%s: the stage he is hunted at (%d)" % [t.id, stage])
		for rid: String in charms:
			var rec := GameData.get_record(rid)
			assert_true(str(rec.get("plain", "")).length() > 8, "%s: what it does in plain words" % rid)
			assert_eq(str(rec.get("forge_tier", "iron")), "iron", "%s: any forge makes it" % rid)
			assert_eq(str(rec.get("works", "")), "", "%s: no titan stone" % rid)
			assert_eq(str(rec.get("requires_flag", "")), "", "%s: no titan must fall first" % rid)
			for c: Dictionary in rec.cost:
				var item := str(c.item)
				assert_true(farm.has(item), "%s: %s is left by a wanderer" % [rid, item])
				assert_true(int(farm.get(item, 99)) <= stage,
					"%s: %s is farmable by stage %d (from stage %d)" % [rid, item, stage, int(farm.get(item, 99))])
				assert_false(CraftGuide.repeatable_sources(item).is_empty(), "%s: the forge names where" % item)


func test_every_recipe_material_comes_again_or_is_a_keepsake() -> void:
	var farm := _farm_stage()
	var need := {}       # item -> total the recipes take
	var users := {}
	for rec: Dictionary in GameData.records_of_type("recipe"):
		for c: Dictionary in rec.cost:
			need[str(c.item)] = int(need.get(str(c.item), 0)) + int(c.count)
			users[str(c.item)] = int(users.get(str(c.item), 0)) + 1
	var salvage := {}
	var given := {}
	for t: Dictionary in CraftGuide.roster():
		for g: Dictionary in t.get("salvage", []):
			salvage[str(g.item)] = true
		for g: Dictionary in GameData.get_record(str(t.get("loot_table", ""))).get("guaranteed", []):
			given[str(g.item)] = int(given.get(str(g.item), 0)) + int(g.count)
	for item: String in need:
		if farm.has(item) or salvage.has(item):
			assert_false(CraftGuide.repeatable_sources(item).is_empty(), "%s: a repeatable source the forge names" % item)
			continue
		# a keepsake: one titan's heart, ring or torc - one recipe takes exactly what he gives (or a quest's ring)
		assert_eq(int(users[item]), 1, "%s: a keepsake only one recipe takes" % item)
		assert_true(int(given.get(item, 0)) >= int(need[item]) or item == "item.harrok_oath",
			"%s: its titan gives as many as that recipe takes" % item)


func test_every_recipes_thing_has_a_picture() -> void:
	for rec: Dictionary in GameData.records_of_type("recipe"):
		var ids: Array = [str(rec.get("makes", ""))]
		for c: Dictionary in rec.cost:
			ids.append(str(c.item))
		for id: String in ids:
			if id == "":
				continue
			assert_true(CraftPictures.has_picture(id), "%s (%s): a rendered picture" % [id, rec.id])
	var icon := ItemIcon.new()
	icon.set_thing("armour.charm_frost")
	assert_true(icon.crafted and icon.picture != null, "the bag draws the frost charm's picture")
	icon.set_thing("ability.stomp")
	assert_false(icon.crafted, "an ability keeps its own picture")
	icon.free()


func test_a_wanderer_leaves_its_farm_drop_every_time() -> void:
	var table := GameData.get_record("wander.greywood")
	var entry: Dictionary = {}
	for e: Dictionary in table.entries:
		if str(e.id) == "troll_pair":
			entry = e
	var tpl := GameData.get_record(str(entry.template))
	var rec := EncounterDirector.p37_copy_record(tpl, 7, Vector3.ZERO, 0.0)
	WanderDirector.set_farm_loot(rec, entry)
	for sp: Dictionary in rec.spawns:
		assert_eq(str(sp.get("farm_loot", "")), "loot.farm_troll", "%s: a troll leaves tallow" % sp.entity_id)
		assert_eq(str(sp.get("loot_table", "")), "", "and no once-only loot")
	var drops := Loot.roll("loot.farm_troll")
	assert_true(drops.any(func(d: Dictionary) -> bool: return str(d.item) == "item.troll_tallow"), "tallow: %s" % [drops])
	var srcs := CraftGuide.sources_of("item.troll_tallow")
	assert_true(srcs.any(func(s: Dictionary) -> bool: return str(s.text) == "Trolls in the Greywood"),
		"the forge says where: %s" % [srcs])
	assert_eq(CraftGuide.found_text("item.rimestone").get_slice(", ", 0), "Rimkin giants in the Hoarfell", "plain words")


## Review fix: sources_of is kept per item until the data changes - a loot table patched in a test is seen at once,
## and a caller's change to what it is handed stays its own.
func test_sources_follow_a_data_change() -> void:
	var before := CraftGuide.sources_of("item.troll_tallow")
	assert_false(before.is_empty(), "tallow has sources")
	before[0]["text"] = "changed by the caller"
	before.clear()
	assert_eq(CraftGuide.sources_of("item.troll_tallow").size(), CraftGuide._find_sources("item.troll_tallow").size(),
		"the memo is untouched by its caller")
	assert_eq(CraftGuide.sources_of("item.troll_tallow"), CraftGuide._find_sources("item.troll_tallow"), "and right")
	assert_false(CraftGuide.sources_of("item.troll_tallow").any(func(x: Dictionary) -> bool: return str(x.kind) == "cache"),
		"no chest gives tallow")
	TestFixtures.record_override("loot.cache_test_tallow", {"schema_version": 1, "type": "loot_table",
		"guaranteed": [{"item": "item.troll_tallow", "count": 1}], "entries": []})
	assert_true(CraftGuide.sources_of("item.troll_tallow").any(func(x: Dictionary) -> bool: return str(x.kind) == "cache"),
		"a patched loot table is seen at once")
	TestFixtures.restore_all()
	assert_false(CraftGuide.sources_of("item.troll_tallow").any(func(x: Dictionary) -> bool: return str(x.kind) == "cache"),
		"and its restore")


func test_a_killed_wanderer_drops_its_farm_loot_each_time() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(1)
	for k in 2:
		# (the same id twice: a wanderer's copy number comes round again after a load)
		var w := spawn_soldier(Vector3(8, 0.05, 0), 0.0, "world.test.wander_raider_1.1")
		w.farm_loot = "loot.farm_wolf"
		await step_ticks(1)
		var before := WorldState.count_of("item.hide")
		Events.entity_died.emit(Sim.tick, w.entity.entity_id, p.entity.entity_id)
		await step_ticks(1)
		assert_eq(WorldState.count_of("item.hide"), before + 1, "kill %d: its drop each time" % (k + 1))
		w.queue_free()
		await step_ticks(2)


func test_a_fallen_titans_remains_pay_again_after_a_while() -> void:
	var t := CraftGuide.titan("titan.stoneback")
	assert_false(TitanSalvage.site(t).is_empty(), "his remains lie where he was fought")
	assert_eq(TitanSalvage.take(t, 100.0), [], "not before he falls")
	WorldState.set_flag(str(t.defeated_flag), true)
	assert_eq(TitanSalvage.take(t, 100.0), [], "the first visit starts the clock")
	assert_eq(TitanSalvage.take(t, 100.0 + TitanSalvage.EVERY_S - 1.0), [], "not again too soon")
	var drops := TitanSalvage.take(t, 100.0 + TitanSalvage.EVERY_S)
	assert_eq(WorldState.count_of("item.stoneback_slab"), 2, "two slabs: %s" % [drops])
	assert_eq(WorldState.count_of("item.stoneback_heart_stone"), 0, "never his heart")
	for t2: Dictionary in CraftGuide.roster():
		assert_false(TitanSalvage.site(t2).is_empty(), "%s: his remains have a place" % t2.id)


func test_the_next_titan_and_the_make_tabs_groups() -> void:
	assert_eq(str(CraftGuide.next_titan().id), "titan.stoneback", "first: Stoneback")
	var g := CraftGuide.groups()
	assert_eq(str(g[0].titan), "titan.stoneback", "his group first")
	assert_true(bool(g[0].next), "marked next")
	assert_eq(Array(g[0].charms), ["recipe.charm_steady"], "his charm first")
	assert_true((g[0].parts as Array).has("recipe.quarry_maul"), "then what his parts make")
	assert_eq(str(g[g.size() - 1].titan), "", "the plain gear last")
	assert_true((g[g.size() - 1].parts as Array).has("recipe.hide_kilt"), "the hide set there")
	WorldState.set_flag("boss.stoneback.defeated", true)
	assert_eq(str(CraftGuide.next_titan().id), "titan.ogre_king", "then the Ogre King")
	assert_eq(CraftGuide.helps_text("titan.ogre_king"), "Thick-hide Charm - His big hits hurt less.", "and what helps")
	var seen := {}
	for grp: Dictionary in CraftGuide.groups():
		for rid: Variant in grp.charms + grp.parts:
			assert_false(seen.has(rid), "%s in one group only" % rid)
			seen[rid] = true
	assert_eq(seen.size(), GameData.records_of_type("recipe").size(), "every recipe in a group")


func test_pin_unpin_and_the_trackers_lines() -> void:
	assert_eq(CraftGuide.pin_lines(), {}, "nothing pinned")
	CraftGuide.pin("recipe.charm_frost")
	assert_eq(CraftGuide.pinned(), "recipe.charm_frost", "pinned")
	var l := CraftGuide.pin_lines()
	assert_eq(str(l.title), "Make: Frost Charm", "the title")
	assert_true(str(l.text).contains("2 Rimestone (Rimkin giants in the Hoarfell)"), "what is missing and where: %s" % l.text)
	assert_eq(str(l.need), "0 of 2 things ready", "how many are ready")
	WorldState.add_item("item.rimestone", 2, "test")
	WorldState.add_item("item.hide", 2, "test")
	assert_eq(str(CraftGuide.pin_lines().need), "Ready", "all there")
	var lines: Dictionary = (load("res://ui/hud/quest_tracker.gd") as Script).call("with_pin",{"side_title": "Side", "side_text": "x", "side_need": ""}, CraftGuide.pin_lines())
	assert_eq(str(lines.side_title), "Make: Frost Charm", "the tracker's second place")
	CraftGuide.unpin()
	assert_eq(CraftGuide.pinned(), "", "unpinned")
	assert_eq(CraftGuide.pin_lines(), {}, "and gone from the tracker")


func test_making_a_charm_takes_the_materials_and_gives_it() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	var f := _forge()
	await step_ticks(1)
	assert_eq(str(f.can_craft(p, "recipe.charm_frost").reason), "missing_items", "nothing carried")
	WorldState.add_item("item.rimestone", 3, "test")
	WorldState.add_item("item.hide", 2, "test")
	var out := f.craft(p, "recipe.charm_frost")
	assert_true(out.ok, "made: %s" % out.message)
	assert_eq(WorldState.count_of("item.rimestone"), 1, "two rimestones taken")
	assert_eq(WorldState.count_of("item.hide"), 0, "two hides taken")
	var eq: Dictionary = GameSession.expansion.equipment
	assert_true(Armour.owns(eq, "armour.charm_frost"), "the charm is owned")
	Armour.equip(eq, "armour.charm_frost")
	Armour.refresh_player(p)
	assert_true(p.entity.combatant.modifier("rime_taken_mult") <= 0.56, "worn: frost takes a little over half the hold")


func test_the_pin_goes_through_a_save_and_back() -> void:
	spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(1)
	CraftGuide.pin("recipe.charm_fire")
	var snap := GameSession.snapshot_document("test_c5")
	assert_eq(SaveSlots.validate(snap), PackedStringArray(), "the document validates")
	GameSession.persist = true
	assert_true(SaveSlots.write(snap).ok, "written")
	WorldState.clear()
	assert_eq(CraftGuide.pinned(), "", "cleared")
	var back := SaveSlots.read()
	assert_true(back.ok, "read back")
	assert_true(WorldState.from_save_dict(back.data.world as Dictionary), "the world's state loaded")
	assert_eq(CraftGuide.pinned(), "recipe.charm_fire", "the pin came back")


# --------------------------------------------------------------------------- C5 fix-up: the next titan follows the player

func _id(pick: Dictionary) -> String:
	return str((pick.titan as Dictionary).get("id", ""))


## Each rule of CraftGuide.next_pick, in its order: the tracked quest's titan, another active quest's (a lead too), the
## nearest titan on this level the giant is big enough for, one ready elsewhere, the roster's order - never one beaten.
func test_the_next_titan_follows_the_player() -> void:
	var stone := TitanSalvage.site(CraftGuide.titan("titan.stoneback"))
	var root := TitanSalvage.site(CraftGuide.titan("titan.rootwarden"))
	# nothing known of the giant: the roster's order
	var p := CraftGuide.next_pick({})
	assert_eq([_id(p), str(p.why)], ["titan.stoneback", CraftGuide.WHY_ROSTER], "no giant: the roster's first")
	# the tracked quest's titan
	p = CraftGuide.next_pick({"tracked": "quest.rootwarden", "active": PackedStringArray(["quest.rootwarden"]),
		"stages": {"quest.rootwarden": ""}, "stage": 4, "level": "level.world", "pos": stone.at})
	assert_eq([_id(p), str(p.why)], ["titan.rootwarden", CraftGuide.WHY_TRACKED], "the tracked quest wins over the nearest")
	# the main quest of the Valley leads to the Ogre King (the act-one case: not Stoneback, the roster's first)
	p = CraftGuide.next_pick({"tracked": "quest.main", "active": PackedStringArray(["quest.main"]),
		"stages": {"quest.main": "leave_hollow"}, "stage": 1, "level": "level.valley", "pos": Vector3.ZERO})
	assert_eq([_id(p), str(p.why)], ["titan.ogre_king", CraftGuide.WHY_TRACKED], "the Valley's main quest: the Ogre King")
	# a tracked quest past its titan's step names no titan: the next rule decides
	assert_eq(CraftGuide.quest_titans("quest.stoneback", "thanks"), PackedStringArray(), "past the slaying: none")
	assert_eq(CraftGuide.quest_titans("quest.stoneback", "bram"), PackedStringArray(["titan.stoneback"]), "before: him")
	# another active quest (the tracker's order), the world's main quest naming none
	p = CraftGuide.next_pick({"tracked": "quest.world_main",
		"active": PackedStringArray(["quest.world_main", "quest.bastion", "quest.rootwarden"]),
		"stages": {"quest.world_main": "oaths", "quest.bastion": "hode", "quest.rootwarden": ""}, "stage": 4,
		"level": "level.world", "pos": stone.at})
	assert_eq([_id(p), str(p.why)], ["titan.bastion", CraftGuide.WHY_QUEST], "an active quest's titan, in tracker order")
	# a lead that names no titan in its data
	p = CraftGuide.next_pick({"tracked": "", "active": PackedStringArray(["quest.hearth_frost_lead"]), "stages": {}})
	assert_eq([_id(p), str(p.why)], ["titan.frostbound", CraftGuide.WHY_QUEST], "the beacon's lead: the Frostbound")
	# the nearest titan of this level the giant is big enough for
	p = CraftGuide.next_pick({"stage": 5, "level": "level.world", "pos": root.at + Vector3(30, 0, 0)})
	assert_eq([_id(p), str(p.why)], ["titan.rootwarden", CraftGuide.WHY_NEAR], "stage 5 by the grove: the Rootwarden")
	p = CraftGuide.next_pick({"stage": 5, "level": "level.world", "pos": stone.at + Vector3(0, 0, 40)})
	assert_eq([_id(p), str(p.why)], ["titan.stoneback", CraftGuide.WHY_NEAR], "stage 5 by the quarry: Stoneback")
	p = CraftGuide.next_pick({"stage": 4, "level": "level.world", "pos": root.at})
	assert_eq([_id(p), str(p.why)], ["titan.stoneback", CraftGuide.WHY_NEAR],
		"stage 4 by the grove: the Rootwarden (stage 5) is not ready, Stoneback is")
	# ready elsewhere (no titan of this level): the roster's order among the ready
	p = CraftGuide.next_pick({"stage": 3, "level": "level.world", "pos": root.at})
	assert_eq([_id(p), str(p.why)], ["titan.ogre_king", CraftGuide.WHY_READY], "stage 3: only the Ogre King is ready")
	# too small for any: the roster's order
	p = CraftGuide.next_pick({"stage": 1, "level": "level.world", "pos": root.at})
	assert_eq([_id(p), str(p.why)], ["titan.stoneback", CraftGuide.WHY_ROSTER], "stage 1: the roster's first")
	# never one beaten, whatever leads to him
	WorldState.set_flag("boss.rootwarden.defeated", true)
	p = CraftGuide.next_pick({"tracked": "quest.rootwarden", "stages": {"quest.rootwarden": ""}, "stage": 5,
		"level": "level.world", "pos": root.at})
	assert_false(_id(p) == "titan.rootwarden", "a beaten titan is never next")
	assert_eq([_id(p), str(p.why)], ["titan.stoneback", CraftGuide.WHY_NEAR], "the nearest one standing instead")
	for t: Dictionary in CraftGuide.roster():
		WorldState.set_flag(str(t.defeated_flag), true)
	assert_eq(CraftGuide.next_pick({"tracked": "quest.rootwarden"}).titan, {}, "all fallen: none")
	# deterministic
	WorldState.clear()
	var ctx := {"stage": 6, "level": "level.world", "pos": Vector3(0, 0, 0)}
	assert_eq(CraftGuide.next_pick(ctx), CraftGuide.next_pick(ctx), "the same context, the same titan")


## The live rule (Quests' tracked and active quests) drives next_titan and the Make tab's order.
func test_the_live_next_titan_and_the_groups_follow_the_tracked_quest() -> void:
	assert_true(Quests.start_quest("quest.rootwarden"), "his quest started")
	assert_true(Quests.track("quest.rootwarden"), "and tracked")
	assert_eq(str(CraftGuide.next_titan().id), "titan.rootwarden", "next: the Rootwarden")
	var g := CraftGuide.groups()
	assert_eq(str(g[0].titan), "titan.rootwarden", "his group first")
	assert_true(bool(g[0].next), "marked next")
	assert_eq(str(g[1].titan), "titan.stoneback", "then the others standing, in the roster's order")
	WorldState.set_flag("boss.stoneback.defeated", true)
	g = CraftGuide.groups()
	assert_eq(str(g[g.size() - 1].titan), "titan.stoneback", "a beaten titan goes to the bottom")
	assert_eq(str(g[g.size() - 2].titan), "", "under the plain gear")
	assert_true(bool(g[g.size() - 1].defeated), "marked beaten")
