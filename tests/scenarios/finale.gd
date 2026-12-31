extends "res://tests/qa/scenario.gd"
## The end of the walk: from the dream's tomb to the morning after, lying in
## the tent at the dig with the canvas moving in the wind while the credits
## run over it (Dream.the_end, Expedition.begin_morning); Enter, and the city
## again, the dreamer on the fleece in the abaton.


func run() -> void:
	var main := main()
	var dream: Node = main.world.get_node("Dream")
	var city: CharacterBody3D = main.player()
	var abaton := city.global_position
	dream.enter()
	await seconds(4.0)
	check(Game.dreaming, "no dream")
	step("the end of the dream")
	Game.mark_found(Game.registry[&"bronze_mirror"])
	dream.the_end()
	var morning: Expedition = null
	# Match the fade clock even when software rendering runs slower than real time.
	var deadline := tree().create_timer(10.0)
	while morning == null and deadline.time_left > 0.0:
		await frames(5)
		morning = main.get_node_or_null("Morning")
	check(morning != null and morning.stage == "morning", "no morning in the tent")
	if morning == null:
		return
	var end: Node = main.get_node_or_null("EndScreen")
	check(end != null and end.over_view, "the credits are not over the morning")
	check(main.world.process_mode == Node.PROCESS_MODE_DISABLED, "the city goes on under the morning")
	check(morning.viewport.get_camera_3d() == morning.lying, "the morning is not seen lying down")
	await seconds(3.3)  # the fade up from black (Dream.MORNING_FADE)
	var path := "user://qa_finale.cfg"
	check(SaveGame.write(main.walk_snapshot(), path) == OK, "cannot save from credits")
	var saved := SaveGame.read(path)
	SaveGame.erase(path)
	check(&"bronze_mirror" in saved.found and saved.pos.distance_to(abaton) < 0.1, "wrong city checkpoint")
	step("the canvas in the wind")
	var a: Mesh = morning.site.canvas.mesh
	await seconds(0.5)
	var b: Mesh = morning.site.canvas.mesh
	check(a != b and _first_vertex_moved(a, b), "the canvas stands still")
	await shot("morning")
	await seconds(4.0)
	await shot("credits")
	step("back to the city")
	end.skip_to_keys()
	await frames(2)
	var accept := InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	end._input(accept)
	await seconds(0.15)
	end._input(accept)
	deadline = tree().create_timer(10.0)
	# The player returns before the overlay has faded and control is restored.
	while (Game.dreaming or Game.ui_blocking or dream._fade.modulate.a > 0.0) and deadline.time_left > 0.0:
		await frames(5)
	await frames(5)
	check(not Game.dreaming, "still dreaming after Enter")
	check(not Game.ui_blocking and dream._fade.modulate.a == 0.0, "the city is still covered or input blocked")
	check(main.screen.get_node_or_null("DigView") == null and main.world.process_mode == Node.PROCESS_MODE_INHERIT,
			"the morning is left over the city")
	check(main.player() == city and city.global_position.distance_to(abaton) < 1.5,
			"the dreamer is not back where they lay down: %s" % city.global_position)
	check(not Game.expedition, "the morning leaves its mark")


func _first_vertex_moved(a: Mesh, b: Mesh) -> bool:
	var va: PackedVector3Array = a.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var vb: PackedVector3Array = b.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if va.size() != vb.size():
		return true
	for i in va.size():
		if not va[i].is_equal_approx(vb[i]):
			return true
	return false
