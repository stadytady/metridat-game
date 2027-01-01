extends "res://tests/qa/scenario.gd"


func fixture() -> Dictionary:
	return {"hour": 0.19, "at": Vector2(-85, 19), "timeout": 60.0}


func run() -> void:
	player().set_physics_process(false)
	main().get_node("HUD").visible = false
	var eye: Vector3 = player().camera.global_position - player().global_position
	await seconds(2.2)
	for label: String in ["park", "park_south", "hill"]:
		await view(label)
		await shot(label)
	var grove := preload("res://scripts/world/park.gd")
	var olive: Vector2 = grove.tree_spots()[0]
	var cypress: Vector2 = grove.cypress_spots()[0]
	for label: String in ["olive", "cypress", "street"]:
		var p := cypress if label == "cypress" else olive
		if label == "street":
			p = Vector2(36, 12)
		var focus := Vector3(p.x, Topo.mesh_height(p) + 1.5, p.y)
		var offset := Vector3(2.9, 0.06, 2.62)
		if label == "street":
			offset = Vector3(-3.1, 0.11, 2.86)
		if label == "cypress":
			focus.y += 1.0
			offset = Vector3(2.6, -0.75, -4.8)
		var from := focus + offset
		from.y = maxf(from.y, Topo.surface(from.x, from.z) + 1.56)
		player().global_position = from - eye
		await look(focus)
		await shot(label)
	var bush: Vector3 = main().world.get_node("Nature").bee_sites[0]
	player().global_position = bush + Vector3(1.05, 0.62, 1.37) - eye
	await look(bush - Vector3.UP * 0.28)
	await shot("shrub")
	var yard: Transform3D = main().world.get_node("Street").courtyards[0]
	player().global_position = yard * Vector3(-0.88, 1.57, -0.5) - eye
	await look(yard * Vector3(1.6, 1.45, -2.0))
	await shot("courtyard")
	check(main().world.get_node("Nature/Trees2").has_node("Mesh"), "east grove missing")
	player().set_physics_process(true)
