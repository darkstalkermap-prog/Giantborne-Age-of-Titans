extends IntegrationSuite
## N1 / the bindings' layout 3: the eat came in on Q and pad Y. A settings file of an older layout whose overrides put
## Q, or pad Y, on another action of the player's (one that acts on the press while he holds someone) migrates once:
## the eat goes without that key or button rather than share it, and the load says so in plain words. Every reader of
## the eat's binding takes an eat without one: "[-] Eat" on the prompt, "-" in the help overlay and on the Controls
## page, and the stage-6 notice says where to give it one. A player who never rebound, kept off Q and pad Y, or rebound
## the eat himself keeps what he has; a layout-1 file takes layout 2's step first.

const PROMPT := preload("res://ui/hud/interact_prompt.gd")
## What the load says for Q on the dodge, and for pad Y on the jump.
const SAID_Q := "Eat people now has its own key, Q. You had Q on Dodge, so Eat has no key yet: " \
	+ "pick one on the Controls page."
const SAID_Y := "Eat people now uses the pad's Y button. You had Y on Jump, so Eat has no pad button yet: " \
	+ "pick one on the Controls page."
## Layout 2's sentence (Settings._migrate_saved_bindings).
const SAID_LAYOUT2 := "Jump is now Space and dodge Ctrl; you had rebound keys, so your dodge and jump stay as they " \
	+ "were."
## Q on the dodge, pad Y on the jump: the eat keeps neither.
const BOTH_TAKEN := {"dodge": [{"key": "Q"}, {"joy_button": "b"}], "jump": [{"key": "Space"}, {"joy_button": "y"}]}

var _message := ""
var _persist := true


func before_each() -> void:
	await super()
	_message = Settings.load_message
	_persist = Settings.persist
	Settings.persist = false   # never write the user's file
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_PEOPLE, false)   # HUNT1: eating people chosen
	Settings.values["bindings"] = {}
	Settings.apply_bindings()


func after_each() -> void:
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_FOOD, false)
	Settings.values["bindings"] = {}
	Settings.values["bindings_layout"] = Settings.BINDINGS_LAYOUT
	Settings.load_message = _message
	Settings.persist = _persist
	Settings.apply_bindings()
	InputRouter.eat_claims_input = false
	await super()


func _key(code: Key, pressed: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = pressed
	return e


func _pad(button: JoyButton, pressed: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = pressed
	return e


## The edges one press (and its release) gives the router.
func _press(r: InputRouter, down: InputEvent, up: InputEvent, pad: bool) -> Array:
	r._route(down, pad)
	var edges: Array = r.consume().edges
	r._route(up, pad)
	r.consume()
	return edges


func _apply(overrides: Dictionary) -> void:
	Settings.values["bindings"] = overrides.duplicate(true)
	Settings.apply_bindings()


# --------------------------------------------------------------------------- the migration

func test_q_on_another_action_leaves_the_eat_without_a_key() -> void:
	var saved := {"dodge": [{"key": "Q"}, {"joy_button": "b"}]}
	var m := Settings.migrate_eat_binding(saved)
	assert_eq(m.get("eat"), [{"joy_button": "y"}], "the eat takes no key, keeps pad Y")
	assert_eq(m.dodge, saved.dodge, "his dodge stands")
	assert_eq(m.size(), 2, "nothing else is touched")
	assert_eq(Settings.eat_migration_message(saved), SAID_Q, "said in plain words, with the action's name")
	m = Settings.migrate_eat_binding({"dodge": [{"key": "Q"}], "sprint": [{"key": "Q"}]})
	assert_eq(m.get("eat"), [{"joy_button": "y"}], "two actions on Q: still no key")
	assert_true(Settings.eat_migration_message({"dodge": [{"key": "Q"}], "sprint": [{"key": "Q"}]})
		.contains("You had Q on Dodge and Sprint, so Eat has no key yet"), "both named")


func test_pad_y_on_another_action_leaves_the_eat_without_a_pad_button() -> void:
	var saved := {"jump": [{"key": "Space"}, {"key": "F"}, {"joy_button": "y"}]}
	var m := Settings.migrate_eat_binding(saved)
	assert_eq(m.get("eat"), [{"key": "Q"}], "the eat keeps Q, takes no pad button")
	assert_eq(m.jump, saved.jump, "his jump stands")
	assert_eq(Settings.eat_migration_message(saved), SAID_Y, "its own sentence")


func test_q_and_pad_y_both_taken() -> void:
	var m := Settings.migrate_eat_binding(BOTH_TAKEN)
	assert_eq(m.get("eat"), [], "the eat has neither")
	assert_eq(m.dodge, BOTH_TAKEN.dodge, "his dodge stands")
	assert_eq(m.jump, BOTH_TAKEN.jump, "his jump stands")
	assert_eq(Settings.eat_migration_message(BOTH_TAKEN), SAID_Q + " " + SAID_Y, "both sentences, the key's first")


func test_a_player_who_never_rebound_or_kept_off_q_and_y_gets_the_defaults() -> void:
	assert_eq(Settings.migrate_eat_binding({}), {}, "never rebound: nothing to keep")
	assert_eq(Settings.eat_migration_message({}), "", "and nothing said")
	var unrelated := {"interact": [{"key": "G"}, {"joy_button": "x"}], "dodge": [{"key": "Z"}, {"joy_button": "b"}]}
	assert_eq(Settings.migrate_eat_binding(unrelated), unrelated, "rebinds that keep off Q and pad Y: unchanged")
	assert_eq(Settings.eat_migration_message(unrelated), "", "nothing said")
	# shared by design: the Character menu's Y (rebound on its keyboard half), the map's pin, an LT combo, and a menu
	# on Q (while he holds someone the eat takes the press and keeps the menu shut, as it does the Character menu's Y)
	var shared := {"character": [{"key": "K"}, {"joy_button": "y"}], "map_pin": [{"key": "O"}, {"joy_button": "y"}],
		"ability_2": [{"key": "2"}, {"joy_button": "y"}], "inventory": [{"key": "Q"}, {"joy_button": "back"}]}
	assert_eq(Settings.migrate_eat_binding(shared), shared, "what may share the eat's key or button: unchanged")
	assert_eq(Settings.eat_migration_message(shared), "", "nothing said")
	for menu: String in ScreenStack.HOTKEYS:
		assert_true(Settings.EAT_SHARERS.has(menu), "%s: a menu the eat keeps shut may share its key" % menu)
	_apply(Settings.migrate_eat_binding(unrelated))
	assert_eq(InputBindings.describe_action("eat", false), "Q", "the default key")
	assert_eq(InputBindings.describe_action("eat", true), "Pad Y / Triangle", "the default pad button")


func test_his_own_eat_binding_is_kept_exactly() -> void:
	var own := {"eat": [{"key": "K"}], "dodge": [{"key": "Q"}], "jump": [{"joy_button": "y"}]}
	assert_eq(Settings.migrate_eat_binding(own), own, "his eat stands, whatever else is on Q and Y")
	assert_eq(Settings.eat_migration_message(own), "", "nothing said")
	var shared := {"eat": [{"key": "Q"}, {"joy_button": "y"}], "dodge": [{"key": "Q"}]}
	assert_eq(Settings.migrate_eat_binding(shared), shared, "he chose to share Q: it stands")
	assert_eq(Settings.migrate_eat_binding({"eat": []}), {"eat": []}, "an eat he unbound stays unbound")


func test_migrating_twice_changes_nothing_more() -> void:
	var once := Settings.migrate_eat_binding(BOTH_TAKEN)
	assert_eq(Settings.migrate_eat_binding(once), once, "the second pass is a no-op")
	assert_eq(Settings.eat_migration_message(once), "", "and says nothing")
	Settings.load_message = ""
	Settings.values["bindings"] = {"dodge": [{"key": "Q"}]}
	Settings._migrate_saved_bindings(2.0)
	var after: Dictionary = Settings.values.bindings.duplicate(true)
	assert_eq(Settings.load_message, SAID_Q, "the first load says it")
	assert_eq(float(Settings.values.bindings_layout), Settings.BINDINGS_LAYOUT, "marked as layout 3")
	Settings._migrate_saved_bindings(float(Settings.values.bindings_layout))
	assert_eq(Settings.values.bindings, after, "a file of layout 3 is left as it is")
	assert_eq(Settings.load_message, SAID_Q, "and nothing more is said")


func test_a_layout_1_file_takes_layout_2s_step_then_layout_3s() -> void:
	Settings.load_message = ""
	var dodge := [{"key": "Q"}, {"joy_button": "b"}]
	Settings.values["bindings"] = {"dodge": dodge.duplicate(true)}
	Settings._migrate_saved_bindings(1.0)
	var b: Dictionary = Settings.values.bindings
	assert_eq(b.dodge, dodge, "his dodge stands")
	assert_eq(b.get("jump"), [{"key": "F"}, {"joy_button": "a"}], "layout 2's rule: his jump pinned as it was")
	assert_eq(b.get("eat"), [{"joy_button": "y"}], "layout 3's rule: the eat without his Q")
	assert_eq(b.size(), 3, "nothing else")
	assert_eq(float(Settings.values.bindings_layout), Settings.BINDINGS_LAYOUT, "marked as layout 3")
	assert_eq(Settings.load_message, SAID_LAYOUT2 + " " + SAID_Q, "both changes said, in order")
	# a layout-2 file takes layout 3's step only: Ctrl on his sprint does not pin the dodge again
	Settings.load_message = ""
	Settings.values["bindings"] = {"sprint": [{"key": "Ctrl"}]}
	Settings._migrate_saved_bindings(2.0)
	assert_eq(Settings.values.bindings, {"sprint": [{"key": "Ctrl"}]}, "layout 2's rule is not run again")
	assert_eq(Settings.load_message, "", "nothing said")


func test_one_press_does_one_thing_after_the_migration() -> void:
	var r := InputRouter.new()
	add_child(r)
	InputRouter.eat_claims_input = true   # he holds someone he may eat
	_apply(BOTH_TAKEN)
	var q := _press(r, _key(KEY_Q, true), _key(KEY_Q, false), false)
	assert_true(q.has(&"dodge") and q.has(&"eat"), "before: Q dodged and ate (%s)" % [q])
	var y := _press(r, _pad(JOY_BUTTON_Y, true), _pad(JOY_BUTTON_Y, false), true)
	assert_true(y.has(&"jump") and y.has(&"eat"), "before: Y jumped and ate (%s)" % [y])
	_apply(Settings.migrate_eat_binding(BOTH_TAKEN))
	q = _press(r, _key(KEY_Q, true), _key(KEY_Q, false), false)
	assert_true(q.has(&"dodge") and not q.has(&"eat"), "after: Q only dodges (%s)" % [q])
	y = _press(r, _pad(JOY_BUTTON_Y, true), _pad(JOY_BUTTON_Y, false), true)
	assert_true(y.has(&"jump") and not y.has(&"eat"), "after: Y only jumps (%s)" % [y])
	r.queue_free()


# --------------------------------------------------------------------------- an eat without a key

func test_an_eat_without_a_key_reads_as_unbound() -> void:
	assert_eq(Settings._sanitize_bindings({"eat": []}), {"eat": []}, "an empty eat is a valid saved override")
	_apply(Settings.migrate_eat_binding(BOTH_TAKEN))
	for pad: bool in [false, true]:
		assert_eq(InputBindings.describe_action("eat", pad), "-", "no binding (pad %s)" % pad)
		assert_eq(PROMPT.action_label("eat", pad), "-", "the prompt's label (pad %s)" % pad)
	var row: Array = []
	for r: Array in Hud.help_rows_for({}):
		if str(r[0]).begins_with("Eat the person you hold"):
			row = r
	assert_eq(row.slice(1), ["-", "-"], "the help overlay's row")
	var pages := SettingsPages.new()
	var page := pages.build_controls()
	var buttons: Array = pages.controls_rows()[InputBindings.ACTIONS.find("eat")]
	assert_eq([(buttons[0] as Button).text, (buttons[1] as Button).text], ["-", "-"], "the Controls page")
	page.queue_free()
	assert_eq(NaturalAbilities.unlock_notices(5, 6, false)[0],
		"You are big enough to eat people. Eat has no key yet: pick one on the Controls page.", "the stage-6 notice")
	assert_eq(NaturalAbilities.unlock_notices(5, 6, true)[0],
		"You are big enough to eat people. Eat has no pad button yet: pick one on the Controls page.", "on a pad")
	_apply(Settings.migrate_eat_binding({"dodge": [{"key": "Q"}]}))
	assert_eq(NaturalAbilities.unlock_notices(5, 6, true)[0], "You are big enough to eat people. Pick someone up, "
		+ "then press Pad Y / Triangle to eat them for a little health.", "its pad button kept: the pad's notice names it")


func test_the_prompt_shows_an_eat_without_a_key() -> void:
	Settings.set_value(NaturalAbilities.PICKUP_SETTING, true, false)
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_PEOPLE, false)
	_apply(Settings.migrate_eat_binding(BOTH_TAKEN))
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	assert_true((p.growth.debug_set_stage(NaturalAbilities.EAT_STAGE) as Dictionary).ok, "stage 6")
	await step_ticks(20)
	var d := float(p.profile.get("capsule_radius_m", 1.0)) + 1.2
	spawn_soldier(p.global_position + Vector3(0, 0, -d), PI, "test.n1_bind_meal")
	await step_ticks(4)
	p.router.inject_edge(&"interact")
	assert_true(await TestWait.until(self, func() -> bool: return p.grab.is_holding(), 90), "picked up")
	await step_ticks(4)
	assert_true(p.grab.eat_offered(), "he may eat them")
	var text := PROMPT.prompt_for(p, false)
	assert_true(text.contains("[Mouse Left] Throw") and text.ends_with("[-] Eat"), "Eat without a key: %s" % text)
	text = PROMPT.prompt_for(p, true)
	assert_true(text.ends_with("[-] Eat"), "and without a pad button: %s" % text)
	Settings.set_action_binding("eat", false, {"key": "K"})
	text = PROMPT.prompt_for(p, false)
	assert_true(text.ends_with("[K] Eat"), "given a key on the Controls page, the prompt names it: %s" % text)
