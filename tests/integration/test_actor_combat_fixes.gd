extends IntegrationSuite
## Regressions from the actors/combat review: a freed ally in a ranged unit's cached ally list, and the giant's
## fall out of the world taking the full respawn path.


func test_crowded_skips_an_ally_freed_inside_the_cache_window() -> void:
	var s := spawn_soldier(Vector3(0, 0.05, -6), 0.0)
	var ally := spawn_soldier(Vector3(1, 0.05, -6), 0.0, "soldier_02")
	await step_ticks(2)
	assert_true(s._crowded(ally.global_position, 3.0, [ally]), "a live ally within the spread crowds the point")
	ally.free()
	# Casting a freed object with `as` is a script error; _crowded must check validity first.
	assert_false(s._crowded(Vector3(1, 0.05, -6), 3.0, [ally]), "a freed ally is skipped, not cast")


func test_fall_out_of_the_world_respawns_like_place_player() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0), 0.7)
	await step_ticks(2)
	var spawn := p.spawn_transform
	p.facing_yaw = -2.0
	p.global_position = Vector3(5, GiantPlayer.OUT_OF_WORLD_Y - 10.0, 5)
	p.knockback_velocity = Vector3(6, 0, 0)
	await step_ticks(1)
	assert_true(p.global_position.distance_to(spawn.origin) < 0.5, "back at the spawn point")
	assert_eq(p.knockback_velocity, Vector3.ZERO, "no residual knockback after the teleport")
	assert_near(wrapf(p.facing_yaw - spawn.basis.get_euler().y, -PI, PI), 0.0, 1e-4, "facing the spawn's way")
	assert_near(wrapf(p.camera_rig.yaw - p.facing_yaw, -PI, PI), 0.0, 1e-4, "the camera turned with him")
