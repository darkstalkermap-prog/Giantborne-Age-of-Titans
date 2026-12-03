extends IntegrationSuite
## W2: the titans' rear hand on the haft (TitanGrip). Over each titan's weapon blows on its own clips (the actions the
## grip study draws), wherever the correction holds the left fist in full (weight 1) the fist's centre is on the
## weapon's haft line, within ON_HAFT forearms; where the blow takes the haft in both hands (OVERHEAD: the smashes and
## slams) it does so for a part of the action; the timing is the clip's own (the correction only moves the left arm).

const ON_HAFT := 0.3
## [scene, actions, whether the blow takes the haft in both hands (the correction must engage)].
const TITANS := [
	["res://scenes/enemies/ogre.tscn", ["ability.ogre_smash"], true],
	["res://scenes/enemies/troll.tscn", ["ability.troll_club"], false],
	["res://scenes/enemies/ogre_king.tscn", ["ability.boss_slam", "ability.boss_combo_1"], true],
	["res://scenes/enemies/stoneback.tscn", ["ability.stoneback_smash", "ability.stoneback_sweep"], true],
	["res://scenes/enemies/stormcaller.tscn", ["ability.stormcaller_slam", "ability.stormcaller_sweep"], true],
	["res://scenes/enemies/cinder.tscn", ["ability.cinder_slam", "ability.cinder_sweep"], true],
]


func before_each() -> void:
	super()
	PersonRig.enable_for_tests()


func test_the_rear_fist_is_on_the_haft_where_it_holds_it() -> void:
	var n := 0
	for spec: Array in TITANS:
		n += 1
		var e := TestSpawn.enemy(world, str(spec[0]), Vector3(0, 0.05, -20), "test.titan_grip_%d" % n, false, 0.0)
		e.set("ai_enabled", false)
		await step_ticks(5)
		if e.has_method("wake") and bool(e.get("dormant")):
			e.call("wake", "test")
			await step_ticks(400)
		await step_ticks(30)
		var rig: Object = e.get_node("Visual")
		var tg: TitanGrip = rig.get("grip") if "grip" in rig else null
		assert_true(tg != null, "%s: its rig has the grip" % spec[0])
		if tg == null:
			e.queue_free()
			continue
		var w := {"held": 0, "worst": 0.0, "clip_min": INF, "frames": 0}
		for id: String in spec[1]:
			var act := GameData.get_action(id)
			if act == null:
				continue
			e.controller.force_action(act)
			for k in 600:
				await get_tree().process_frame
				if e.controller.action == null:
					break
				w.frames = int(w.frames) + 1
				w.clip_min = minf(float(w.clip_min), tg.clip_gap)
				if tg.w >= 0.999:
					w.held = int(w.held) + 1
					w.worst = maxf(float(w.worst), tg.held_gap)
			await step_ticks(60)
		print("    test_titan_grip: %s held %d of %d frames, worst %.2f forearms off the haft, the clip's nearest %.2f" % [
			str(spec[0]).get_file(), int(w.held), int(w.frames), float(w.worst), float(w.clip_min)])
		assert_true(int(w.frames) > 30, "%s: the blows were drawn (%d frames)" % [spec[0], int(w.frames)])
		assert_true(float(w.worst) <= ON_HAFT, "%s: the left fist on the haft where it holds it (%.2f forearms)" % [
			spec[0], float(w.worst)])
		if bool(spec[2]):
			assert_true(int(w.held) >= 5, "%s: both hands on the haft in its two-handed blow (%d frames)" % [spec[0], int(w.held)])
		e.queue_free()
		await step_ticks(3)
