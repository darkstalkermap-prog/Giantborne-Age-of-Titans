class_name FeatsPage
extends ScrollContainer
## FEATS1 (docs/systems/FEATS1.md): the Giant screen's Feats page, beside Titans - every giant feat (GiantFeat.SITES),
## grouped by kind, with where it is and the best score ("Best: 7 towers", "Not tried yet"), or what the giant needs
## first ("Grow bigger first"). A line says how to find one (the gold star on the compass) and, with the setting
## off, that they are hidden. Read-only: lines() for tests. (A page like InfoPages.Page: a scrolling column.)

const GOLD := Color(1.0, 0.86, 0.45)

var screen: UiScreen
var player: GiantPlayer
var body: VBoxContainer
var _lines: PackedStringArray = []


func setup(p_screen: UiScreen, p: GiantPlayer) -> void:
	screen = p_screen
	player = p


func _ready() -> void:
	name = "Feats"
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	add_child(body)


func on_shown() -> void:
	refresh()


func refresh() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	_lines = PackedStringArray()
	build()


func first_focus() -> Control:
	return null


func focus_rows() -> Array:
	return []


func lines() -> PackedStringArray:
	return _lines


func heading(text: String) -> void:
	body.add_child(UiKit.label(text, 18, GOLD))
	_lines.append("# " + text)


func line(text: String, color := UiKit.TEXT, size := 14) -> Label:
	var l := UiKit.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(l)
	_lines.append(text)
	return l


func build() -> void:
	heading("Giant feats")
	line("Short challenges for a giant, near the paths. Look for a gold star on your compass, walk to the feat stone "
		+ "and press %s. Try again to beat your best!" % InputBindings.describe_action("interact", false),
		UiKit.MUTED, UiKit.BODY_PX)
	if not GiantFeat.shown():
		line("Feats are hidden. Turn on \"Show feats\" in Settings to play them.", UiKit.WARN, UiKit.BODY_PX)
	var stage := GiantFeat._stage(player)
	for k: String in GiantFeat.KINDS:
		var rec := GiantFeat.kind_of(k)
		var card := UiKit.card()
		body.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)
		var t := UiKit.label(str(rec.title), UiKit.TITLE_PX, GOLD)
		t.add_theme_constant_override("outline_size", 0)
		v.add_child(t)
		_lines.append("# " + str(rec.title))
		v.add_child(_text(str(rec.line), UiKit.TEXT))
		if stage < int(rec.get("stage", 1)):
			v.add_child(_text("Too small for this yet. Grow bigger first!", UiKit.MUTED))
		elif str(rec.get("ability", "")) != "" and player != null and player.progression != null \
				and not player.progression.knows(str(rec.ability)):
			v.add_child(_text(str(rec.get("needs", "Learn its ability first.")), UiKit.MUTED))
		if k == "camp":   # POL2: the camp grows with the giant
			var tier: Dictionary = GiantFeat.CAMP_TIERS[GiantFeat.camp_tier_for(stage)]
			v.add_child(_text("At your size: the %s - %d pieces, par %d s." % [str(tier.name), 8 + int(tier.extra),
				int(tier.par_s)], UiKit.MUTED))
			var late_tier := GiantFeat.camp_tier_for(stage, true)   # LATE2: the camps beyond the rim
			if late_tier == GiantFeat.LATE_CAMP_TIER:
				var lt: Dictionary = GiantFeat.CAMP_TIERS[late_tier]
				v.add_child(_text("Beyond the rim: the %s - %d pieces, par %d s." % [str(lt.name), 8 + int(lt.extra),
					int(lt.par_s)], UiKit.MUTED))
		for s: Dictionary in GiantFeat.all_sites():
			if str(s.kind) != k:
				continue
			var best := GiantFeat.best_for(str(s.id), k, stage, WorldState.flags, bool(s.get("late", false)))   # POL2
			var place := str(s.get("where", ""))   # LATE2: the sites beyond the rim name their land
			if place == "":
				place = "the Valley" if str(s.level) == "level.valley" else "the Old Kingdom"
			var where := "%s (%s)" % [str(s.name), place]
			var what := "Best: %s" % GiantFeat.score_text(k, best) if best >= 0.0 else "Not tried yet"
			if best < 0.0 and not GiantFeat.site_open(s):   # LATE2: its land is a titan's until he falls
				what = "Opens later"
			elif best < 0.0 and stage < GiantFeat.site_stage_of(s):
				what = "Grow bigger first"
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 16)
			v.add_child(row)
			var a := _text(where, UiKit.TEXT)
			a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(a)
			var w := _text(what, GOLD if best >= 0.0 else UiKit.MUTED)
			w.autowrap_mode = TextServer.AUTOWRAP_OFF
			w.custom_minimum_size = Vector2(180, 0)
			w.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(w)


func _text(text: String, color: Color) -> Label:
	var l := UiKit.body(text, UiKit.BODY_PX, color)
	_lines.append(text)
	return l
