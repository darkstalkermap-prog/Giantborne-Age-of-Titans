class_name TextUtil
extends RefCounted
## M9 gate (lane review): the words the game writes round a display name. Many names begin with "The" (The Iron
## Regiment, The Giantforge, The Kings' Annals, The Broken Stair); written mid-sentence they read "until The Iron
## Regiment is beaten" or "Take the The Kings' Annals". Pure, no state.


## A display name as it reads mid-sentence: a leading "The " lower-cased ("until the Iron Regiment is beaten"),
## any other name as it is ("by Kingsgate ramp"). It only lower-cases - with_the() also gives a name its "the".
static func mid_sentence(display_name: String) -> String:
	if display_name.begins_with("The "):
		return "the " + display_name.substr(4)
	return display_name


## A display name after a "the" the sentence wants: "the Giantforge" for "The Giantforge" and for "Giantforge"
## alike ("Reforge at the Giantforge", "You wake at the Broken Stair"). TitleScreen.mid_sentence's rule.
static func with_the(display_name: String) -> String:
	if display_name.begins_with("The "):
		return "the " + display_name.substr(4)
	return "the " + display_name


## Two sentences as one message: joined by a space, either alone when the other is empty (the save and load
## messages).
static func join_sentences(a: String, b: String) -> String:
	if a == "":
		return b
	if b == "":
		return a
	return a + " " + b


## FIX1: a line for the player without growth-stage numbers - the map's and the region banner's plain words
## (GUIDE1): "Grow to stage 6." -> "Grow bigger.", "grow to stage 7" -> "grow bigger", "Too small to uproot this oak
## (stage 3)." -> "Too small to uproot this oak.", "a giant of stage 4 or less" -> "a smaller giant", "opens to a giant
## of stage 5" -> "opens to a bigger giant", "SEALED - STAGE 4" -> "SEALED". Any other text is returned as it is.
## The safety net under the lines the built world scenes still word with a stage (a size gate's message, the Needle's,
## an interactable's stage_message, a sign): what the player reads never names a stage number.
static func plain_growth(text: String) -> String:
	if not text.contains("tage ") and not text.contains("TAGE "):
		return text
	if _rules.is_empty():
		for r: Array in [["\\b([Gg])row to stage \\d+", "$1row bigger"],
				["\\s*\\((?:at )?stages? \\d+(?:\\s*-\\s*\\d+)?\\)", ""],
				["\\ba giant of stages? \\d+(?:\\s*-\\s*\\d+)? or less\\b", "a smaller giant"],
				["\\ba giant (?:of|at) stage \\d+\\b", "a bigger giant"],
				["\\s*[-\u2014]\\s*STAGE \\d+\\b", ""]]:
			_rules.append([RegEx.create_from_string(str(r[0])), str(r[1])])
	var out := text
	for r: Array in _rules:
		out = (r[0] as RegEx).sub(out, str(r[1]), true)
	return out


static var _rules: Array = []


## MID1: a record's words as the player reads them (an ability's, an item's): no development notes in brackets ("(P32,
## plan M6-M9 section 5.12; evolves at stage 6 into its slot)"), no growth-stage numbers in brackets ("(7.7 m at stage
## 4)", "(32 / 38 / 44 m at stages 4-6)") - plain_growth for the rest - and the HUD's words for the pools ("100 fury"
## -> "100 rage", "essence" -> "magic"; GUIDE1). Any other text is returned as it is.
static func player_words(text: String) -> String:
	if _word_rules.is_empty():
		for r: Array in [["\\s*\\([^()]*\\b(?:stages?|P\\d+[a-z]?|plan|docs/|section)\\b[^()]*\\)", ""],
				["\\bfury\\b", "rage"], ["\\bFury\\b(?= (?:gained|per kill|costs))", "Rage"],
				["\\bessence\\b", "magic"], ["\\bstage-\\d+ giant\\b", "giant"]]:
			_word_rules.append([RegEx.create_from_string(str(r[0])), str(r[1])])
	var out := text
	for r: Array in _word_rules:
		out = (r[0] as RegEx).sub(out, str(r[1]), true)
	return plain_growth(out)


static var _word_rules: Array = []
