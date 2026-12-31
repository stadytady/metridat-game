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
	var steps: Array[String] = []
	ex.checkpoint.connect(func(s: String) -> void: steps.append(s))
	ex.begin()
	await seconds(Expedition.FADE + 0.3)
	step("the dig is the world")
	check(main.player() == ex.actor and ex.actor != city, "Main does not answer with the digger")
	check(main.world.process_mode == Node.PROCESS_MODE_DISABLED, "the city goes on under the dig")
	check(get_tree_players() == [ex.actor], "more than one player in the group: %s" % [get_tree_players()])
	check(Game.expedition and main.save_now() == OK, "the dig is not marked, or a save is attempted")
	check(not main.get_node("HUD").purse.visible, "city coins at the dig")
	for path: String in ["GoalsPanel", "JournalPanel"]:
		var book := main.get_node(path)
		book.open()
		check(not book.is_open(), path + " opened at the dig")
		if book.is_open():
			book.close()
	var original_mode := Game.low_graphics
	for reduced: bool in [true, false, original_mode]:
		Game.low_graphics = reduced
		Game.settings_changed.emit()
		await frames(2)
		check(ex.viewport.size == main.viewport.size, "dig resolution differs from city")
	await shot("dig")
	var roofs := []
	for roof: MeshInstance3D in ex.site.roofs:
		roofs.append([roof, roof.mesh])
	check(roofs.size() == DigSite.TENTS.size(), "every tent needs a wind-driven roof")
	roofs.append([ex.site.shade, ex.site.shade.mesh])
	await seconds(0.5)
	for pair: Array in roofs:
		var before: Mesh = pair[1]
		var after: Mesh = pair[0].mesh
		var a: PackedVector3Array = before.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var b: PackedVector3Array = after.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		check(a != b, "the cloth on %s stands still" % pair[0].name)
	if DisplayServer.get_name() != "headless":
		ex.tool.hide()
		var original := ex.site.get_viewport().get_camera_3d()
		var camera := Camera3D.new()
		ex.site.add_child(camera)
		camera.make_current()
		camera.look_at_from_position(Vector3(-7.2, 1.75, 5.1), Vector3(0, 2.7, -0.4))
		await shot("morning")
		camera.look_at_from_position(Vector3(-3.9, 1.55, 3.55), Vector3(-1.35, 2.12, 1.25))
		await shot("shade")
		camera.look_at_from_position(Vector3(2.58, 1.32, 0.65), Vector3(3.56, 0.48, -0.91))
		await shot("barrow")
		camera.look_at_from_position(Vector3(-0.2, 0.88, 3.35), Vector3(0.72, 0.23, 2.39))
		await shot("tools")
		camera.look_at_from_position(Vector3(3.56, 1.68, -1.86), Vector3(4.14, 0.65, -2.94))
		await shot("sieve")
		camera.look_at_from_position(Vector3(-9.4, 1.55, 7.63), Vector3(-12.6, 0.56, 5.38))
		await shot("camp")
		camera.look_at_from_position(Vector3(-11.04, 0.68, 5.49), Vector3(-13.1, 0.23, 5.5))
		await shot("inside")
		camera.look_at_from_position(Vector3(-11.55, 1.02, -3.04), Vector3(-14.5, 0.42, -2.5))
		await shot("supplies")
		camera.look_at_from_position(Vector3(-10.95, 1.15, 3.55), Vector3(-9.45, 0.55, 2.13))
		await shot("chairs")
		original.make_current()
		ex.tool.show()
		camera.queue_free()
	ex.actor.bot_enabled = true
	var bot: Node = runner.bot
	step("the trail home")
	var ok: bool = await bot._walk_to(ex.actor, Vector2(-5.3, 5.3))
	ok = ok and await bot._walk_to(ex.actor, Vector2(DigSite.trail_x(11), 11))
	ex.actor.bot_move = Vector2.ZERO
	ex.actor.look_at_point(Vector3(DigSite.trail_x(21), 1.75, 21))
	await seconds(0.4)
	check(ok and main.get_node("HUD").bark_shown().contains(tr("UI_DIG_EARLY")), "no reminder on the way home")
	await shot("trail")
	step("down into the square")
	ok = ok and await bot._walk_to(ex.actor, Vector2(-5.3, 5.3))
	ok = ok and await bot._walk_to(ex.actor, Vector2(-1.5, 2.9))
	ok = ok and await bot._walk_to(ex.actor, Vector2(-1.5, 0.4))
	ok = ok and await bot._walk_to(ex.actor, Vector2(-0.2, -0.3))
	ex.actor.bot_move = Vector2.ZERO
	check(ok, "the digger cannot get down into the square")
	check(ex.actor.global_position.y < -DigSite.PIT_DEPTH + 0.2, "the digger is not on the square's floor: %s" % ex.actor.global_position)
	step("break the crust and fetch a brush")
	var contacts: Array[AudioStream] = []
	ex.dig_spot.child_entered_tree.connect(func(n: Node) -> void:
		if n is AudioStreamPlayer3D and n.bus == &"Camp":
			contacts.append(n.stream))
	check(not ex.brush_spot.on and not ex.site.mirror.visible, "premature brush or mirror")
	for i in 2:
		ex.actor.look_at_point(DigSite.MIRROR + Vector3(0, 0.1, 0))
		await frames(3)
		await shot("pick_%d" % i)
		check(ex.actor.interactor.try_interact(), "pick cannot reach the soil")
		await seconds(0.1)
		check(ex.site.blocks.size() == 2 - i and not ex.dig_spot.on, "soil moved during wind-up")
		await seconds(0.75)
		check(ex.site.blocks.size() == 1 - i, "each swing should remove one block")
		check(contacts.size() == i + 1 and contacts.back() == Expedition.PICKS[i], "missing pick sound")
	check(ex.stage == "fetch" and ex.site.mirror.visible and ex.brush_spot.on, "no brush offered")
	check(not ex.actor.interactor.try_interact() and ex.strokes == 0, "cleared soil without the brush")
	ok = await bot._walk_to(ex.actor, Vector2(-1.5, 0.4))
	ok = ok and await bot._walk_to(ex.actor, Vector2(-1.5, 2.9))
	ok = ok and await bot._walk_to(ex.actor, Vector2(0.25, 3.35))
	ex.actor.bot_move = Vector2.ZERO
	ex.actor.look_at_point(ex.brush_spot.global_position)
	await frames(3)
	await shot("fetch")
	check(ok and ex.actor.interactor.try_interact() and ex.stage == "dig", "cannot take brush from %s" % ex.actor.global_position)
	ok = await bot._walk_to(ex.actor, Vector2(-1.5, 3.0))
	ok = ok and await bot._walk_to(ex.actor, Vector2(-1.5, 0.4))
	ok = ok and await bot._walk_to(ex.actor, Vector2(-0.2, -0.3))
	ex.actor.bot_move = Vector2.ZERO
	check(ok, "cannot return to the mirror")
	step("three strokes of the brush")
	var y0: float = ex.site.mirror.position.y
	check(ex.site.crew.get_child_count() == 3, "missing field crew")
	var cover: Mesh = ex.site.loose.mesh
	for i in Expedition.STROKES:
		ex.actor.look_at_point(DigSite.MIRROR + Vector3(0, 0.1, 0))
		await frames(3)
		await shot("soil_%d" % i)
		check(ex.actor.interactor.try_interact(), "the brush finds nothing to clear (stroke %d)" % (i + 1))
		await seconds(0.55)
		check(cover != ex.site.loose.mesh, "the brush left the ground unchanged")
		check(contacts.size() == i + 3 and contacts.back() == Expedition.BRUSHES[i], "missing brush sound")
		cover = ex.site.loose.mesh
		await frames(2)
	check(ex.stage == "found", "the mirror is not found after %d strokes: %s" % [Expedition.STROKES, ex.stage])
	check(ex.site.mirror.position.y > y0 and is_equal_approx(ex.site.mirror.position.y, DigSite.MIRROR.y), "the mirror does not come up out of the floor")
	await shot("found")
	step("report the find")
	var panel := main.get_node("DialoguePanel")
	var deadline := tree().create_timer(8.0)
	while not panel.is_open() and deadline.time_left > 0.0:
		await frames(3)
	await frames(4)
	await shot("chief")
	await seconds(0.25)
	var camp := AudioServer.get_bus_index(&"Camp")
	check(camp > 0 and AudioServer.get_bus_volume_db(camp) < -8.0, "camp masks the chief")
	check(panel.is_open() and panel.choose("LOC_DIG_CHOICE_OWNER"), "chief did not respond")
	for i in 6:
		if not panel.is_open():
			break
		panel.advance()
		await frames(4)
	check(panel.lines_shown() == 3 and not Game.talks.has("dig_chief"), "wrong conversation or city progress")
	step("dusk at the camp")
	deadline = tree().create_timer(8.0)
	while ex.stage != "evening" and deadline.time_left > 0.0:
		await frames(5)
	check(ex.stage == "evening" and is_equal_approx(ex.light.hour, Expedition.EVENING_HOUR), "no evening: %s" % ex.stage)
	check(is_zero_approx(AudioServer.get_bus_volume_db(camp)), "camp still quiet after dialogue")
	await seconds(Expedition.FADE + 0.2)
	await shot("evening")
	check(ex.site.mirror.position.distance_to(DigSite.TABLE + Vector3.UP * 0.82) < 0.2,
			"the mirror is not in the finds tray")
	step("to sleep")
	var tent: Vector3 = DigSite.TENTS[DigSite.own_tent()][0]
	ex.actor.look_at_point(tent + Vector3(0, 0.5, 0))
	await frames(3)
	check(ex.actor.interactor.try_interact(), "the bed is not in reach from the door")
	deadline = tree().create_timer(8.0)
	while not done[0] and deadline.time_left > 0.0:
		await frames(5)
	check(done[0], "sleep does not end the dig")
	await frames(3)
	check(steps == ["chipped", "fetch", "brush", "brush_1", "brush_2", "found", "evening", "voyage"],
			"unexpected checkpoints %s" % [steps])
	step("the city again")
	check(main.player() == city, "Main still answers with the digger")
	check(main.world.process_mode == Node.PROCESS_MODE_INHERIT and main.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"the city does not come back")
	check(get_tree_players() == [city], "the city's player is not the one in the group")
	check(not Game.expedition and not Game.ui_blocking, "the dig leaves its marks")
	check(main.get_node("HUD").purse.visible, "the city purse is still hidden")
	check(main.screen.get_node_or_null("DigView") == null, "the dig's view is left over the city")
	step("resume a partly brushed mirror")
	var resumed := Expedition.new()
	main.add_child(resumed)
	resumed.begin("brush_2")
	await seconds(Expedition.FADE + 0.1)
	check(resumed.site.blocks.is_empty() and resumed.strokes == 2 and resumed.stage == "dig", "lost work")
	check(resumed.tool == resumed.site.brush_tool and resumed.dig_spot.on, "brush unavailable")
	resumed.close()
	resumed.queue_free()


func get_tree_players() -> Array:
	return tree().get_nodes_in_group(&"player")
