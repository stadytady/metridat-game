extends "res://tests/qa/scenario.gd"


func fixture() -> Dictionary:
	return {"hour": 0.045, "at": Vector2(68, 19), "timeout": 60.0}


func run() -> void:
	var world: Node = main().world
	var camp: Node = world.get_node("FishingCamp")
	var boat: Node3D = camp.get_node("Boat")
	var repair: Node3D = camp.get_node("UpturnedBoat")
	var afloat: Node3D = world.get_node("TownDay/Boat0")
	player().set_physics_process(false)
	var eye: Vector3 = player().camera.global_position - player().global_position
	await seconds(3.1)
	check(boat.has_node("Mesh") and repair.has_node("Mesh"), "missing hull")
	check(afloat.has_node("Rower") and afloat.has_node("Port") and afloat.has_node("Starboard"), "missing crew or oars")
	var first: Basis = afloat.get_node("Port").basis
	for label: String in ["side", "inside", "repair", "sea"]:
		var focus := boat.global_position + Vector3.UP * 0.45
		var offset := Vector3(1.72, 0.8, 3.35)
		if label == "inside":
			offset = Vector3(0.68, 2.46, -1.45)
		elif label == "repair":
			focus = repair.global_position
			offset = Vector3(1.37, 1.05, 2.45)
		elif label == "sea":
			focus = afloat.global_position + Vector3.UP * 0.48
			offset = Vector3(-3.85, 1.83, -2.3)
		player().global_position = focus + offset - eye
		main().get_node("HUD").clear_bark()
		await look(focus)
		await frames(3)
		await shot(label)
	check(not first.is_equal_approx(afloat.get_node("Port").basis), "stationary oars")
	player().set_physics_process(true)
