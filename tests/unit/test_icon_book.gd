extends TestSuite
## H1 (decision H1-3): every icon the player sees is its own. IconBook.all_ids() - the weapons a giant carries, every
## armour piece, every item, the abilities a giant can learn, every talent - each has a spec of its own (none falls
## back to the generic glyph), no two share a signature (glyph, head, mark and colour), every glyph and mark the specs
## name is one IconPaint draws (a dry run: no polygon crosses itself), the categories have their frames, and the
## things that share a name (a titan's trophy and the trinket forged from it) still look different.


func test_every_thing_has_its_own_icon() -> void:
	var ids := IconBook.all_ids()
	assert_true(ids.size() >= 180, "the book covers the weapons, armour, items, abilities and talents (%d)" % ids.size())
	var missing := PackedStringArray()
	for id: String in ids:
		var sp := IconBook.spec(id)
		if not bool(sp.own) or str(sp.glyph) == "item":
			missing.append(id)
	assert_true(missing.is_empty(), "every thing has a spec of its own: %s" % ", ".join(missing))
	for t: String in ["weapon", "armour", "item", "talent"]:
		for rec: Dictionary in GameData.records_of_type(t):
			if t == "weapon" and not rec.has("scales_with_growth"):
				continue
			if t == "armour" and str(rec.get("slot", "")) == "":
				continue
			assert_true(ids.has(str(rec.id)), "%s is in the book" % rec.id)


func test_no_two_things_share_an_icon() -> void:
	var seen := {}
	var clashes := PackedStringArray()
	for id: String in IconBook.all_ids():
		var sig := IconBook.signature(id)
		if seen.has(sig):
			clashes.append("%s = %s (%s)" % [id, seen[sig], sig])
		seen[sig] = id
	assert_true(clashes.is_empty(), "no two things share an icon: %s" % "; ".join(clashes))


func test_namesakes_look_different() -> void:
	for pair: Array in [["item.cinder_heart", "armour.cinder_heartcoal"], ["item.frostbound_heart", "armour.frostbound_heart"],
			["item.stormcaller_lodestone", "armour.storm_lodestone"], ["item.heir_torc", "armour.heir_torc"],
			["ability.bulwark", "talent.guardian_bulwark"], ["item.hide", "item.ogre_hide"]]:
		assert_true(IconBook.signature(str(pair[0])) != IconBook.signature(str(pair[1])),
			"%s and %s are told apart" % pair)
		assert_true(IconBook.spec(str(pair[0])).glyph != IconBook.spec(str(pair[1])).glyph
			or IconBook.spec(str(pair[0])).frame != IconBook.spec(str(pair[1])).frame
			or IconBook.spec(str(pair[0])).color != IconBook.spec(str(pair[1])).color, "by shape, frame or colour")


func test_every_glyph_draws() -> void:
	var dry := IconPaint.new(null, Rect2(0, 0, 48, 48))
	var unknown := PackedStringArray()
	for id: String in IconBook.all_ids():
		var sp := IconBook.spec(id)
		dry.paint(sp)
		if not _known_glyph(str(sp.glyph)):
			unknown.append("%s (%s)" % [id, sp.glyph])
	for slot: String in ["head", "shoulders", "chest", "arms", "waist", "legs", "trinket", "club"]:
		dry.paint({"glyph": slot, "color": Color.WHITE})
	assert_true(unknown.is_empty(), "every glyph is drawn by its own branch: %s" % ", ".join(unknown))
	assert_true(dry.broken.is_empty(), "no polygon crosses itself: %s" % ", ".join(dry.broken))


func test_categories_and_rarity() -> void:
	assert_eq(str(IconBook.spec("ability.heavy_footfall").frame), "round", "abilities are round")
	assert_eq(str(IconBook.spec("talent.guardian_bulwark").frame), "hex", "talents are hexagons")
	assert_eq(str(IconBook.spec("weapon.club").frame), "square", "things carried are square")
	assert_eq(str(IconBook.spec("item.ogre_tusk").category), "trophy", "a trophy")
	assert_eq(int(IconBook.spec("item.ogre_tusk").rarity), 4, "a trophy is legendary")
	assert_true(int(IconBook.spec("weapon.sword_highforged").rarity) > int(IconBook.spec("weapon.sword").rarity),
		"a highforged blade outranks the plain one")
	assert_true(int(IconBook.spec("armour.cinder_coat").rarity) > int(IconBook.spec("armour.iron_hauberk").rarity),
		"the Cinder set outranks the Iron")
	assert_eq(str(IconBook.spec("ability.titan_surge").category), "ultimate", "the ultimate")
	assert_eq(IconBook.kind_line("item.ogre_tusk"), "Legendary trophy", "the tooltip's kind line")
	var ic := ItemIcon.of("item.iron_ingot", 3, true)
	assert_true(ic.kind == "ingot" and ic.count == 3 and ic.fresh, "ItemIcon keeps its fields")
	ic.free()


static func _known_glyph(g: String) -> bool:
	var src := (load("res://ui/icon_paint.gd") as Script).source_code
	return src.contains("\"%s\"" % g)
