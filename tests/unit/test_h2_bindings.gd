extends TestSuite
## H2 (decision H2-2): jump on Space (F kept), dodge on Ctrl, the pad unchanged; a settings file of the old layout
## migrates once: a player who never rebound gets the new defaults, one who rebound the jump or the dodge (or put
## Space or Ctrl on another action) keeps both where he had them; the double tap of a direction dodges.


func after_each() -> void:
	Settings.values["bindings"] = {}
	Settings.values["double_tap_dodge"] = true
	Settings.apply_bindings()


func _defaults() -> Dictionary:
	return GameData.get_record("input.default")


func test_the_new_defaults() -> void:
	Settings.reset_bindings()
	assert_eq(InputBindings.describe_action("jump", false), "Space / F", "jump on Space, F kept")
	assert_eq(InputBindings.describe_action("dodge", false), "Ctrl", "dodge on Ctrl")
	assert_eq(InputBindings.describe_action("jump", true), "Pad A / Cross", "the pad's jump unchanged")
	assert_eq(InputBindings.describe_action("dodge", true), "Pad B / Circle", "the pad's dodge unchanged")
	for other: String in InputBindings.ACTIONS:
		if other in ["jump", "dodge"]:
			continue
		for d: Dictionary in InputBindings.current_events(other):
			assert_false(str(d.get("key", "")) in ["Space", "Ctrl"], "%s does not share Space or Ctrl" % other)


func test_a_player_who_never_rebound_gets_the_new_defaults() -> void:
	assert_eq(Settings.migrate_bindings({}, _defaults()), {}, "nothing to keep")
	var unrelated := {"interact": [{"key": "G"}, {"joy_button": "x"}]}
	assert_eq(Settings.migrate_bindings(unrelated, _defaults()), unrelated,
		"an unrelated rebind that clashes with nothing: the new jump and dodge")


func test_a_player_who_rebound_keeps_his_dodge_and_jump() -> void:
	# he moved the dodge to Q: the jump stays on F (not Space, which he never had as a jump)
	var m := Settings.migrate_bindings({"dodge": [{"key": "Q"}, {"joy_button": "b"}]}, _defaults())
	assert_eq(m.dodge, [{"key": "Q"}, {"joy_button": "b"}], "his dodge stands")
	assert_eq(m.jump, [{"key": "F"}, {"joy_button": "a"}], "his jump as it was")
	# he rebound the dodge's pad half only (the override kept Space): Space stays his dodge
	m = Settings.migrate_bindings({"dodge": [{"key": "Space"}, {"joy_button": "y"}]}, _defaults())
	assert_eq(m.jump, [{"key": "F"}, {"joy_button": "a"}], "no clash: the jump stays on F")
	# he put Ctrl on the sprint: the dodge must not land on it
	m = Settings.migrate_bindings({"sprint": [{"key": "Ctrl"}]}, _defaults())
	assert_eq(m.dodge, [{"key": "Space"}, {"joy_button": "b"}], "the dodge stays on Space")
	assert_eq(m.jump, [{"key": "F"}, {"joy_button": "a"}], "the jump stays on F")
	Settings.values["bindings"] = m
	Settings.apply_bindings()
	assert_eq(InputBindings.describe_action("dodge", false), "Space", "applied: dodge Space")
	assert_eq(InputBindings.describe_action("sprint", false), "Ctrl", "applied: his sprint")


func test_an_old_settings_file_migrates_once_and_a_new_one_not() -> void:
	var before: Dictionary = Settings.values.duplicate(true)
	var was_persist := Settings.persist
	Settings.persist = false   # never write the user's file
	Settings.values["bindings"] = {"dodge": [{"key": "Q"}]}
	Settings._migrate_saved_bindings()
	assert_eq(float(Settings.values.bindings_layout), Settings.BINDINGS_LAYOUT, "marked as the new layout")
	assert_eq(Settings.values.bindings.jump, [{"key": "F"}, {"joy_button": "a"}], "his jump pinned")
	Settings.persist = was_persist
	Settings.values = before
	assert_eq(float(Settings.DEFAULTS.bindings_layout), Settings.BINDINGS_LAYOUT, "a new file starts at the new layout")


func _key(code: Key, pressed: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = pressed
	return e


func test_a_double_tap_of_a_direction_dodges() -> void:
	Settings.reset_bindings()
	var r := InputRouter.new()
	add_child(r)
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	r._route(_key(KEY_A, true), false)
	r._route(_key(KEY_A, false), false)
	r._route(_key(KEY_A, true), false)
	assert_true((r.consume().edges as Array).has(&"dodge"), "A, A: a dodge")
	r._route(_key(KEY_A, false), false)
	# a held walk, then a press again: no dodge
	r._route(_key(KEY_D, true), false)
	r._tap_down["move_right"] = int(r._tap_down["move_right"]) - 300   # held 0.3 s
	r._route(_key(KEY_D, false), false)
	r._route(_key(KEY_D, true), false)
	assert_false((r.consume().edges as Array).has(&"dodge"), "a walk let go, then a step: no dodge")
	r._route(_key(KEY_D, false), false)
	Settings.values["double_tap_dodge"] = false
	r._route(_key(KEY_W, true), false)
	r._route(_key(KEY_W, false), false)
	r._route(_key(KEY_W, true), false)
	assert_false((r.consume().edges as Array).has(&"dodge"), "turned off in the settings")
	r.queue_free()
