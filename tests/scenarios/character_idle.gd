extends "res://tests/qa/scenario.gd"


func fixture() -> Dictionary:
	return {"found": 3, "hour": 0.24, "at": Vector2(-85, 19), "look": Vector3(-80, 30, 20)}


func run() -> void:
	var life: Node = main().world.get_node("AmbientLife")
	main().get_node("HUD").visible = false
	Game.weather_override = Weather.DRY
	await frames(20)
	player().bot_enabled = true
	player().bot_move = Vector2.UP
	await press(&"sprint", 32)
	player().bot_move = Vector2.ZERO
	step("steps %d at %s" % [player().steps_played, player().global_position])
	check(not life._prints.is_empty(), "no dust while running")
	player().set_physics_process(false)
	var eye: Vector3 = player().camera.global_position - player().global_position
	if not life._prints.is_empty():
		var ground: Vector3 = life._prints[-1].at
		player().global_position = ground + Vector3(0.55, 0.34, 0.5) - eye
		await look(ground)
		await frames(4)
		await shot("sand")
	Game.weather_override = Weather.SHOWER
	await frames(40)
	life.kick_dust(player().global_position, 1.0)
	check(life._prints.is_empty(), "dust on wet ground")
	Game.weather_override = Weather.DRY
	var n := npc("sailor")
	var face: Vector3 = n.joints.head.global_position + Vector3.UP * 0.14
	player().global_position = face + n.global_basis * Vector3(-0.25, 0, -0.46) - eye
	await look(face - Vector3.UP * 0.065)
	await frames(40)
	check(n._head_yaw > 20.0 and n._head_yaw < 53.0, "not watching the player")
	n.set_process(false)
	n._t = 2.0
	n._process(0.0)
	var chest: Node3D = n.joints.chest
	var inhale := chest.scale.y
	await shot("watch")
	n._t = 0.07
	n._process(0.0)
	check(n._expression.x > 0.5, "no blink")
	check(not is_equal_approx(inhale, chest.scale.y), "no breathing")
	await shot("blink")
	player().global_position = face + n.global_basis * Vector3(0.44, -0.26, -1.32) - eye
	await look(face - Vector3.UP * 0.4)
	n._t = 0.25
	n._process(0.6)
	check(n._head_yaw < -10.0 and n._expression.x == 0.0, "gaze stuck after blink")
	await shot("tunic")
	player().global_position = face + n.global_basis.z - eye
	n._process(2.0)
	check(is_zero_approx(n._head_yaw) and n._expression.y == 0.0, "looking behind back")
