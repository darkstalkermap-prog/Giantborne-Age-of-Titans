extends IntegrationSuite
## U1 (docs/systems/U1.md §1.1, §1.2, §1.4): the pictures and the cards -
##   * every talent, every ability of the library and every ancestry has its picture (SkillPictures: a file that
##     loads), the abilities' pictures all different, the passive talents' too and none of them an ability's; an
##     ItemIcon of an ability draws its picture, the hotbar's atlas holds every picture;
##   * no picture is empty or cuts the giant off: each passed tools/u1_pictures.py's check (SkillPictureAtlas.COVER:
##     the giant fills at least MIN_COVER of it - MIN_COVER_CLOSE in a close-up -, his figure spans at least MIN_SPAN
##     of its side and he sits inside the frame), each
##     has a family (its tone and frame) and real contrast in its middle (not a bare ground), and every picture
##     shipped is one something shows;
##   * every titan of the roster has its portrait (rendered from his own model), and the Titans tab shows a card a
##     titan with it - a dark silhouette while he has not been seen, in colour once seen;
##   * every settlement has a population at every tier (never falling), a faction and an emblem; Millford's card
##     names its people, its standing in a word (and "Hostile" once its folk turn on the giant) and its quest givers
##     (Reeve Tamsin, Jack and Old Bram, from the encounters' data, with the marks QuestMarks puts over them now); the
##     Settlements tab builds a card a settlement found.

const QFx := preload("res://tests/support/quest_fixtures.gd")
const LIBRARY := "res://data/progression/progression_default.json"
const SCHEMA := preload("res://scripts/core/schemas/settlement_schema.gd")

var stack: ScreenStack = null


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()
	stack = null


func after_each() -> void:
	if stack != null and is_instance_valid(stack):
		stack.close_all()
	GameSession.expansion = ExpansionState.defaults()
	await super()


func _library() -> Array:
	return (JSON.parse_string(FileAccess.get_file_as_string(LIBRARY)) as Dictionary).ability_library


func _md5(path: String) -> String:
	return FileAccess.get_md5(path)


func test_every_talent_ability_and_ancestry_has_its_picture() -> void:
	var missing := PackedStringArray()
	var ids: Array = _library()
	var talents := GameData.records_of_type("talent").map(func(r: Dictionary) -> String: return str(r.id))
	var ancestries := GameData.records_of_type("ancestry").map(func(r: Dictionary) -> String: return str(r.id))
	assert_eq(talents.size(), 27, "the 27 talents")
	assert_eq(ancestries.size(), 4, "the four ancestries")
	for id: String in ids + talents + ancestries:
		if SkillPictures.texture_for(id) == null:
			missing.append("%s (%s)" % [id, SkillPictures.path_for(id)])
	assert_eq(missing, PackedStringArray(), "every one has a picture that loads")
	var seen := {}
	var same := PackedStringArray()
	for id: String in ids:
		var h := _md5(SkillPictures.path_for(id))
		if seen.has(h):
			same.append("%s = %s" % [id, seen[h]])
		seen[h] = id
	for id: String in talents:
		if not SkillPictures.TALENT_SHOTS.has(id):
			continue   # (a talent that teaches an ability shows that ability's picture)
		var h := _md5(SkillPictures.path_for(id))
		if seen.has(h):
			same.append("%s = %s" % [id, seen[h]])
		seen[h] = id
	assert_eq(same, PackedStringArray(), "no two abilities, no two passive talents and no passive talent and ability share a picture")
	var ic := ItemIcon.of("ability.heavy_footfall")
	assert_true(ic.picture != null, "an ability's icon is its picture")
	ic.free()
	var club := ItemIcon.of("weapon.club")
	assert_true(club.picture == null, "(a plain weapon keeps its drawn icon)")
	club.free()
	var ingot := ItemIcon.of("item.iron_ingot")
	assert_true(ingot.picture != null and ingot.crafted, "(C5: a material shows its rendered still life)")
	ingot.free()
	for id: String in ids:
		assert_true(SkillPictures.hotbar_texture(id) is AtlasTexture, "%s: the hotbar's atlas has it" % id)


func test_no_picture_is_empty_or_cuts_the_giant_off() -> void:
	var used := {}
	for id: String in _library() + GameData.records_of_type("talent").map(func(r: Dictionary) -> String: return str(r.id)) \
			+ GameData.records_of_type("ancestry").map(func(r: Dictionary) -> String: return str(r.id)):
		used[SkillPictures.shot_for(id)] = true
	var bad := PackedStringArray()
	for shot: String in SkillPictureAtlas.INDEX:
		if not used.has(shot):
			bad.append("%s: shipped but nothing shows it" % shot)
		var cover: Array = SkillPictureAtlas.COVER.get(shot, [0.0, 0.0, false])
		if float(cover[0]) < SkillPictureAtlas.MIN_COVER or float(cover[1]) < SkillPictureAtlas.MIN_SPAN or not bool(cover[2]):
			bad.append("%s: the giant fills %.3f of it, spans %.3f, inside %s" % [shot, float(cover[0]), float(cover[1]), cover[2]])
		if not ["attack", "defence", "heal", "storm", "movement", "passive"].has(str(SkillPictureAtlas.FAMILY.get(shot, ""))):
			bad.append("%s: no family" % shot)
		var img := Image.load_from_file(ProjectSettings.globalize_path(SkillPictures.DIR + shot + ".png"))
		if img == null or img.is_empty():
			bad.append("%s: no picture" % shot)
			continue
		var sum := 0.0
		var sq := 0.0
		var n := 0
		for y in range(img.get_height() / 4, img.get_height() * 3 / 4, 3):
			for x in range(img.get_width() / 4, img.get_width() * 3 / 4, 3):
				var v := img.get_pixel(x, y).get_luminance()
				sum += v
				sq += v * v
				n += 1
		var sd := sqrt(maxf(0.0, sq / n - (sum / n) * (sum / n)))
		if sd < 0.06:
			bad.append("%s: flat in its middle (%.3f): nothing in it" % [shot, sd])
	for id: String in used:
		if id != "" and not SkillPictureAtlas.INDEX.has(id):
			bad.append("%s: shown but not shipped" % id)
	assert_eq(bad, PackedStringArray(), "every picture shows the giant whole and big enough, in its family, and is used")
	var fams := {}
	for id: String in _library():
		fams[str(SkillPictureAtlas.FAMILY.get(SkillPictures.shot_for(id), ""))] = true
	assert_eq(fams.size(), 5, "the abilities span five families - attack, defence, heal, storm, movement: %s" % [fams.keys()])


func test_the_hotbar_shows_the_slot_s_picture() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	var layer := CanvasLayer.new()
	world.add_child(layer)
	var hud := Hud.new()
	layer.add_child(hud)
	await get_tree().process_frame
	p.set_loadout_slot("slot_1", "ability.heavy_footfall")
	hud.refresh()
	for i in 3:
		await get_tree().process_frame
	var slot: Dictionary = (hud.get("_slots") as Array)[0]
	var pic := slot.pic as TextureRect
	assert_true(pic.visible and pic.texture is AtlasTexture, "slot 1 shows Heavy Footfall's picture")
	assert_eq(pic.z_index, HudKit.Z_BACK - 1, "on its own layer under the boxes (one batch)")
	var help := hud.help_rows()
	var row: Array = help.filter(func(r: Array) -> bool: return r.size() > 3 and str(r[3]) == "ability.heavy_footfall")
	assert_eq(row.size(), 1, "the help's row for it carries its id (its picture)")


func test_every_titan_has_his_portrait_and_the_tab_shows_them() -> void:
	var roster := ExpansionState.roster()
	assert_eq(roster.size(), 10, "the ten titans")
	for t: Dictionary in roster:
		var tex := InfoPages.titan_portrait(str(t.id))
		assert_true(tex != null and tex.get_height() > tex.get_width(), "%s: his portrait (upright)" % t.id)
	var slain := ExpansionState.titan_defaults()
	slain.state = ExpansionState.STATE_SLAIN
	GameSession.expansion["titans"] = {"titan.stoneback": slain}
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	stack = ScreenStack.new()
	world.add_child(stack)
	var ps := stack.open("player", {"player": p, "tab": "Titans"}) as PlayerScreen
	await get_tree().process_frame
	await get_tree().process_frame
	var page := ps.page("Titans") as InfoPages.TitansPage
	assert_eq(page.portraits.size(), roster.size(), "a card a titan")
	var rows := CharacterScreen.titan_rows(GameSession.expansion)
	for i in rows.size():
		var pic := page.portraits[i].find_children("*", "Control", true, false).filter(
			func(c: Node) -> bool: return c is InfoPages.TitanPortrait)
		assert_eq(pic.size(), 1, "%s: the card holds his portrait" % rows[i].id)
		if pic.size() == 1:
			var tp := pic[0] as InfoPages.TitanPortrait
			assert_true(tp.texture != null, "%s: with its picture" % rows[i].id)
			assert_eq(tp.silhouette, str(rows[i].state) == ExpansionState.STATE_UNSEEN,
				"%s: a silhouette exactly while unseen (%s)" % [rows[i].id, rows[i].state])
	# FEATS1: the Titans tab holds a second page (Feats), so its sub-row (Titans, Feats) comes between the tabs and the cards.
	assert_eq(ps.focus_rows()[1].size(), 2, "the Titans tab's pages under the tabs (Titans, Feats)")
	assert_eq(ps.focus_rows()[2].size(), InfoPages.TitansPage.COLUMNS, "the cards in rows of five for the pad (under the pages)")
	assert_eq(page.focus_rows()[0][0], page.portraits[0], "the first row starts at the first titan")
	# a card says its state in the words of the line under the cards (CharacterScreen.STATE_TEXT): one word a state
	assert_eq(InfoPages.titan_state_word(ExpansionState.STATE_UNSEEN), "Not yet seen", "unseen: \"Not yet seen\"")
	assert_eq(InfoPages.titan_state_word(ExpansionState.STATE_SIGHTED), "Sighted", "sighted: \"Sighted\"")
	assert_eq(InfoPages.titan_state_word(ExpansionState.STATE_SLAIN), "Slain", "slain: \"Slain\"")
	for i in rows.size():
		var words: Array = page.portraits[i].find_children("*", "Label", true, false).map(
			func(l: Node) -> String: return (l as Label).text)
		assert_true(words.has(str(CharacterScreen.STATE_TEXT[str(rows[i].state)])),
			"%s: its card says %s (%s)" % [rows[i].id, CharacterScreen.STATE_TEXT[str(rows[i].state)], words])


func test_every_settlement_has_its_people_and_emblem() -> void:
	for r: Dictionary in SettlementRules.records():
		var last := 0
		for t: Dictionary in SettlementRules.tiers(r):
			var n := int(t.get("population", 0))
			assert_true(n > 0 and n >= last, "%s tier %s: %d people" % [r.id, t.tier, n])
			last = n
		assert_true(SCHEMA.EMBLEMS.has(str(r.get("emblem", ""))), "%s: an emblem" % r.id)
		assert_false(GameData.get_record(str(r.get("faction", ""))).is_empty(), "%s: its folk's faction" % r.id)
	assert_eq(SettlementCards.population(SettlementRules.record("settlement.last_hearth"), 3), 14,
		"Last Hearth's hold: fourteen, as its tier's words say")


func test_millford_s_card_and_its_quest_givers() -> void:
	QFx.activate(["quest.millrace", "quest.barrow_fields"])
	var mill := SettlementRules.record("settlement.millford")
	var c := SettlementCards.card(mill)
	assert_eq([c.name, c.population, c.standing_text], ["Millford", 30, "Friendly"], "its name, people and standing")
	var names: Array = (c.givers as Array).map(func(g: Dictionary) -> String: return str(g.name))
	assert_eq(names, ["Reeve Tamsin", "Jack", "Old Bram"], "its quest givers, the steward first (J1: Jack by his beanstalk): %s" % [names])
	var marks := {}
	for m: Dictionary in QuestMarks.world_marks("level.world"):
		marks[str(m.id)] = str(m.mark)
	for g: Dictionary in c.givers:
		assert_eq(str(g.mark), str(marks.get(str(g.id), "")), "%s: the mark over them now (%s)" % [g.name, g.mark])
	assert_true((c.givers as Array).any(func(g: Dictionary) -> bool: return str(g.mark) == QuestMarks.GIVE),
		"Tamsin has work for him now")
	assert_true(SettlementCards.is_quest_dialogue("dialogue.toll_captain"), "a talker whose choices set a quest's flag gives quests")
	assert_false(SettlementCards.is_quest_dialogue("dialogue.no_such"), "(nothing for a conversation that is not there)")
	WorldState.set_flag(FactionState.flag_id("faction.millford", "hostile"), true)
	assert_eq(str(SettlementCards.card(mill).standing_text), "Hostile", "a word for a town that fights him")
	var hollow := SettlementCards.card(SettlementRules.record("settlement.hollowmere"))
	assert_eq((hollow.givers as Array).map(func(g: Dictionary) -> String: return str(g.name)),
		["Sedge", "Wren the woodwright"], "Hollowmere's: Sedge, its steward, and Wren")


func test_the_settlements_tab_builds_a_card_each() -> void:
	WorldState.set_flag(Discovery.discovered_flag("poi.millford"), true)
	WorldState.set_flag(Discovery.discovered_flag("poi.hollowmere"), true)
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	stack = ScreenStack.new()
	world.add_child(stack)
	var ps := stack.open("player", {"player": p, "tab": "Settlements"}) as PlayerScreen
	await get_tree().process_frame
	await get_tree().process_frame
	var page := ps.page("Settlements") as InfoPages.SettlementsPage
	var shown: Array = page.cards.map(func(c: Dictionary) -> String: return str(c.id))
	assert_true(shown.has("settlement.millford") and shown.has("settlement.hollowmere"), "a card a town found: %s" % [shown])
	var text := "\n".join(page.lines())
	assert_true(text.contains("People: 30") and text.contains("They feel: Friendly"), "its people and standing in words")
	assert_true(text.contains("Quest giver: Reeve Tamsin"), "its quest givers")
	assert_eq(page.buttons.size(), page.cards.size(), "a Details button a card (the pad walks them)")
