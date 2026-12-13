extends "res://tests/qa/scenario.gd"
## The walk's first scene, the dig in our own day (Expedition): the city stops
## and the dig's own player walks down the steps into the square, three strokes
## of the brush bring the mirror up, dusk at the camp, the tent, sleep; then the
## city is the world again, its player the one Main answers with.


func run() -> void:
	var main := main()
	var city: CharacterBody3D = main.player()
	var ex := Expedition.new()
	ex.name = "Expedition"
	main.add_child(ex)
	var done := [false]
	ex.finished.connect(func() -> void: done[0] = true)
	ex.begin()
	await seconds(Expedition.FADE + 0.3)
	step("the dig is the world")
	check(main.player() == ex.actor and ex.actor != city, "Main does not answer with the digger")
	check(main.world.process_mode == Node.PROCESS_MODE_DISABLED, "the city goes on under the dig")
	check(get_tree_players() == [ex.actor], "more than one player in the group: %s" % [get_tree_players()])
	check(Game.expedition and main.save_now() == OK, "the dig is not marked, or a save is attempted")
	await shot("dig")
	step("down into the square")
	ex.actor.bot_enabled = true
	var bot: Node = runner.bot
	var ok: bool = await bot._walk_to(ex.actor, Vector2(-1.5, 2.9))
	ok = ok and await bot._walk_to(ex.actor, Vector2(-1.5, 0.4))
	ok = ok and await bot._walk_to(ex.actor, Vector2(-0.2, -0.3))
	ex.actor.bot_move = Vector2.ZERO
	check(ok, "the digger cannot get down into the square")
	check(ex.actor.global_position.y < -DigSite.PIT_DEPTH + 0.2, "the digger is not on the square's floor: %s" % ex.actor.global_position)
	step("three strokes of the brush")
	var y0: float = ex.site.mirror.position.y
	for i in Expedition.STROKES:
		ex.actor.look_at_point(DigSite.MIRROR + Vector3(0, 0.1, 0))
		await frames(3)
		check(ex.actor.interactor.try_interact(), "the brush finds nothing to clear (stroke %d)" % (i + 1))
		await frames(2)
	check(ex.stage == "found", "the mirror is not found after %d strokes: %s" % [Expedition.STROKES, ex.stage])
	check(ex.site.mirror.position.y > y0 and is_equal_approx(ex.site.mirror.position.y, DigSite.MIRROR.y), "the mirror does not come up out of the floor")
	await shot("found")
	step("dusk at the camp")
	var t0 := Time.get_ticks_msec()
	while ex.stage != "evening" and Time.get_ticks_msec() - t0 < 15000:
		await frames(5)
	check(ex.stage == "evening" and is_equal_approx(ex.light.hour, Expedition.EVENING_HOUR), "no evening: %s" % ex.stage)
	await seconds(Expedition.FADE + 0.2)
	await shot("evening")
	step("to sleep")
	var tent: Vector3 = DigSite.TENTS[DigSite.own_tent()][0]
	ex.actor.look_at_point(tent + Vector3(0, 0.5, 0))
	await frames(3)
	check(ex.actor.interactor.try_interact(), "the bed is not in reach from the door")
	t0 = Time.get_ticks_msec()
	while not done[0] and Time.get_ticks_msec() - t0 < 15000:
		await frames(5)
	check(done[0], "sleep does not end the dig")
	await frames(3)
	step("the city again")
	check(main.player() == city, "Main still answers with the digger")
	check(main.world.process_mode == Node.PROCESS_MODE_INHERIT and main.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"the city does not come back")
	check(get_tree_players() == [city], "the city's player is not the one in the group")
	check(not Game.expedition and not Game.ui_blocking, "the dig leaves its marks")
	check(main.screen.get_node_or_null("DigView") == null, "the dig's view is left over the city")


func get_tree_players() -> Array:
	return tree().get_nodes_in_group(&"player")
