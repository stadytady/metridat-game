extends "res://tests/qa/scenario.gd"


func fixture() -> Dictionary:
	return {"hour": 0.15, "at": Vector2(14, -17), "timeout": 90.0}


func run() -> void:
	var world: Node = main().world
	main().get_node("HUD").visible = false
	var eye: Vector3 = player().camera.global_position - player().global_position
	await seconds(2.5)
	for label: String in ["BreadHouse", "SupperHouse"]:
		var room: Homes = world.get_node("Backdrop/" + label)
		var xf := room.global_transform
		var goal := xf * Vector3(0, 0, -2.2)
		player().global_position = xf * Vector3(0, 0.44, 1.66)
		player().velocity = Vector3.ZERO
		await frames(10)
		check(await walk_to(Vector2(goal.x, goal.z)), "blocked entrance " + label)
		check(absf(player().global_position.y - xf.origin.y - 0.81) < 0.14, "room floor")
		await look(xf * Vector3(-0.49, 1.59, -4.8))
		await shot(label)
		goal = xf * Vector3(0, 0, 1.85)
		check(await walk_to(Vector2(goal.x, goal.z)), "blocked exit " + label)
		player().set_physics_process(false)
		var sill := room.get_node("SillCat") as Node3D
		player().global_position = sill.global_position + xf.basis * Vector3(-0.65, 0.46, 1.45) - eye
		await look(sill.global_position + Vector3.UP * 0.24)
		await shot(label + "_window")
		var roof := room.get_node("RoofCat") as Node3D
		player().global_position = roof.global_position + xf.basis * Vector3(1.33, 0.78, 1.67) - eye
		await look(roof.global_position + Vector3.UP * 0.28)
		await shot(label + "_roof")
		player().set_physics_process(true)
	player().set_physics_process(false)
	await view("hill")
	await shot("hill_roofs")
	var bakery: Homes = world.get_node("Backdrop/BreadHouse")
	player().global_position = bakery.to_global(Vector3(-3.2, 6.2, 3.8)) - eye
	await look(bakery.to_global(Vector3(0, 4.55, -1.5)))
	await shot("tiles")
	player().global_position = bakery.to_global(Vector3(-2.2, 4.12, 1.76)) - eye
	await look(bakery.to_global(Vector3(-1, 4.13, 0)))
	await shot("eaves")
	player().global_position = bakery.to_global(Vector3(1.3, 10.1, 1.7)) - eye
	await look(bakery.to_global(Vector3(-3.6, 3.0, -6.5)))
	await shot("quarter")
	var yard: Transform3D = world.get_node("Street").courtyards[0]
	player().global_position = yard * Vector3(0, 1.68, -0.23) - eye
	await look(yard * Vector3(-0.47, 2.1, -3))
	await shot("vines")
	var room: Homes = world.get_node("Backdrop/BreadHouse")
	player().global_position = room.to_global(Vector3(0, 1.85, 2.32)) - eye
	await look(room.to_global(Vector3(0.6, 2.0, 0)))
	await shot("day")
	check(room._open > 0.99 and room._smoke.emitting, "cold kitchen or shut window")
	Game.weather_override = Weather.STORM
	Game.time_override = 0.32
	await seconds(4.0)
	check(room._open < 0.01, "window open in storm")
	await shot("storm")
	Game.weather_override = Weather.DRY
	Game.time_override = 1.0
	await seconds(5.0)
	check(room._open < 0.01 and not room._smoke.emitting, "night shutters or smoke")
	await shot("night")
	player().set_physics_process(true)
