extends TestSuite
## M8 gate (F31; plan M6-M9 §6.6: at each release "the launcher's notes describe the build"): the play
## page and the project's own description keep step with the build they ship with. Before, at 0.8.0-m8's
## content, web/launcher.html still read "build 0.7.0-m7", growth "to 36 and 48 feet", "Growth to
## 48 ft" and a main quest that "pauses after Brannock's oath", and project.godot described "the Valley
## of Broken Kings slice (milestones M0-M5)" under version 0.7.0-m7.
##   * the page's masthead names config/version ("build 0.8.0-m8");
##   * the project's description counts the milestones up to its version's ("M0-M8" for "-m8");
##   * the page names the tallest growth stage's height (the growth records' display names: "62 ft") in
##     its pitch and in "About this build";
##   * the page names where the main quest ends (quest.world_main's last stage: the Stone Throne) and no
##     longer says it pauses.
## Files only (the default tier). tests/integration/test_web_presets.gd keeps the page's script.

const LAUNCHER := "res://web/launcher.html"
const MAIN_QUEST := "quest.world_main"


## The page's text with every run of white space made one space (its lines wrap mid-sentence).
func _html() -> String:
	var f := FileAccess.open(LAUNCHER, FileAccess.READ)
	var text := f.get_as_text() if f != null else ""
	return RegEx.create_from_string("\\s+").sub(text, " ", true)


## The tallest growth stage's height in feet, from its record's display name ("Titan (62 ft)" -> 62).
static func tallest_feet() -> int:
	var best := 0
	var re := RegEx.create_from_string("\\((\\d+) ft\\)")
	for rec: Dictionary in GameData.records_of_type("growth_profile"):
		var m := re.search(str(rec.get("display_name", "")))
		if m != null:
			best = maxi(best, int(m.get_string(1)))
	return best


func test_the_masthead_names_the_version() -> void:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	assert_true(version.contains("-m"), "config/version names its milestone (%s)" % version)
	assert_true(_html().contains("&middot; build %s</p>" % version), "the page's masthead names build %s" % version)


func test_the_description_counts_the_milestones_of_the_version() -> void:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	var milestone := int(version.get_slice("-m", 1))
	var description := str(ProjectSettings.get_setting("application/config/description", ""))
	assert_true(description.ends_with("(milestones M0-M%d)." % milestone),
		"the description ends with the milestones up to M%d: %s" % [milestone, description])
	assert_false(description.contains("slice"), "and no longer calls the game the Valley slice")


func test_the_page_names_the_tallest_growth() -> void:
	var feet := tallest_feet()
	assert_true(feet >= 62, "the growth records reach %d ft" % feet)
	var html := _html()
	assert_true(html.contains("%d feet" % feet), "the pitch names %d feet" % feet)
	assert_true(html.contains("Growth to %d&nbsp;ft" % feet), "About this build: growth to %d ft" % feet)


func test_the_page_names_where_the_main_quest_ends() -> void:
	var stages: Array = GameData.get_record(MAIN_QUEST).get("stages", [])
	assert_true(not stages.is_empty(), "the main quest has stages")
	var last := str((stages[-1] as Dictionary).get("objective", "")) if not stages.is_empty() else ""
	assert_true(last.contains("Stone Throne"), "it ends on the Stone Throne (%s)" % last)
	var html := _html()
	assert_true(html.contains("<strong>the Stone Throne</strong>"), "the pitch says where the campaign ends")
	assert_true(html.contains("the campaign's end on the Stone Throne"), "and so does About this build")
	assert_false(html.contains("main quest pauses"), "and no longer that the main quest pauses")


## A5: the controls sheet names every screen a key opens in play (ScreenStack.HOTKEYS: the Character menu, A4, was
## missing) by its default key, as the game binds it.
func test_the_controls_sheet_names_every_screen_key() -> void:
	var html := _html()
	var defaults: Dictionary = JsonIO.read_file("res://data/input/default_bindings.json").data.actions
	for action: String in ScreenStack.HOTKEYS:
		var key := ""
		for ev: Dictionary in defaults.get(action, []):
			if ev.has("key"):
				key = str(ev.key)
				break
		assert_true(key != "" and html.contains("<kbd>%s</kbd>" % key), "the sheet names %s's key %s" % [action, key])
	# (B4: and its armour and materials, B1's tabs)
	assert_true(html.contains("Character: growth, attributes, armour, titans, materials (its Character tab)</td><td><kbd>C</kbd>"),
		"the Character menu's row")
	# H1: I opens the one screen, its tabs named, and how to change them
	assert_true(html.contains("one screen, its tabs)</td><td><kbd>I</kbd>"), "the player screen's row")
	assert_true(html.contains("<kbd>Q</kbd> <kbd>E</kbd> or <kbd>1</kbd>"), "and its tab keys")


## B4 (the milestone B gate): the page's words on this build - the milestone it completes (B3's "the first of the
## second milestone" was the B1 preview's), the Ogre King's trophies in the Valley's advice, and the old saves.
func test_the_page_says_what_this_build_is() -> void:
	var html := _html()
	assert_false(html.contains("This build is the first of the expansion's second milestone"), "not the B1 preview's words")
	assert_true(html.contains("completed the expansion's second milestone"), "the milestone 0.15 completed")
	# (C1: and the third this build opens - act one's end and the land beyond the rim; the C gate: it completes it;
	# the D gate: 0.16 completed the third, this build the fourth)
	assert_true(html.contains("completed the expansion's third milestone"), "the milestone 0.16 completed")
	assert_true(html.contains("completed the expansion's fourth milestone"), "the milestone 0.17 completed")
	assert_true(html.contains("completed the expansion's fifth milestone"), "the milestone 0.18 completed")
	assert_true(html.contains("completes the expansion's sixth and last milestone"), "the milestone this build completes")
	assert_true(html.contains("<b>New in 0.17.0-m17.</b>"), "0.17's notes kept, as the builds before it")
	assert_true(html.contains("<b>New in 0.18.0-m18.</b>"), "0.18's notes kept, as the builds before it")
	assert_true(html.contains("<b>Build 0.19.0-m19</b>"), "this build's notes")
	for words: String in ["the Worldbreaker", "the first titan", "262 feet", "the Sundered Horns"]:
		assert_true(html.contains(words), "the 0.19 notes say: %s" % words)
	for words: String in ["the Cinder Titan", "the Hollow Titan", "the Hornstone", "140 feet", "the last chain"]:
		assert_true(html.contains(words), "the 0.18 notes say: %s" % words)
	assert_true(html.contains("<b>New in 0.16.0-m16.</b>"), "0.16's notes kept, as the builds before it")
	assert_false(html.contains("is a development build"), "a finished milestone, not a development build")
	assert_true(html.contains("act two beyond the rim"), "About this build names act two")
	assert_true(html.contains("the mouse wheel picks the trophy you strike"), "the Valley's advice on the Ogre King")
	assert_true(html.contains("finds his hide, crown-iron and bell-bronze in its pack"), "an old save's parts")


## The D gate: the 0.17 notes name both titans and their places, stage 9's requirement and its height, and what an
## older save keeps.
func test_the_0_17_notes() -> void:
	var html := _html()
	for words: String in ["the Frostbound Titan", "the Rimeglass", "the Stormcaller", "the Drowned Steps",
			"once the Frostbound has fallen and you are level 15", "once the Stormcaller has fallen and you are level 17",
			"Saves from 0.16, 0.15 and 0.14 carry over", "you keep your stage and your level"]:
		assert_true(html.contains(words), "the 0.17 notes say: %s" % words)
	assert_false(html.contains("Maera's trials then grow you to 96"), "not D2's route (the trials no longer grow a giant)")
