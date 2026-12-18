extends "res://tests/qa/scenario.gd"


func fixture() -> Dictionary:
	return {"found": 3, "hour": 0.24, "at": Vector2(-85, 19), "look": Vector3(-80, 30, 20)}


func _watch(p: Vector3, offset: Vector3, label: String) -> void:
	var eye: Vector3 = player().camera.global_position - player().global_position
	player().global_position = p + offset - eye
	await look(p)
	await frames(9)
	var batch: MultiMesh = main().world.get_node("AmbientLife").multimesh
	step("%s: %d facets" % [label, batch.visible_instance_count])
	await shot(label)


func run() -> void:
	var world: Node = main().world
	var nature := world.get_node("Nature")
	var life := world.get_node("AmbientLife")
	player().set_physics_process(false)
	Game.weather_override = Weather.DRY
	var plant: Vector4 = Flora.spots()["park_sage"][0]
	var flower := Vector3(plant.x, plant.y + 0.46, plant.z)
	await _watch(flower, Vector3(0.9, 0.68, 1.16), "flowers")
	check(life.multimesh.visible_instance_count > 0, "no butterflies by the flowers")
	await _watch(nature.bee_sites[0], Vector3(0.55, 0.44, 0.85), "bees")
	check(life.multimesh.visible_instance_count > 0, "no bees around shrub")
	Game.time_override = 1.0
	await _watch(flower, Vector3(-1.0, 0.7, -1.6), "fireflies")
	check(life.multimesh.visible_instance_count > 0, "no fireflies after dark")
	Game.time_override = 0.24
	var inv: Transform3D = world.get_node("Mint").get_meta("room_frame")
	var xf := inv.affine_inverse()
	await _watch(xf * Vector3(0.8, 1.65, -0.5), xf.basis * Vector3(-1, 0.12, -1.65), "dust")
	Game.weather_override = Weather.SHOWER
	await _watch(flower, Vector3(0.9, 0.68, 1.16), "shower")
	check(life.multimesh.visible_instance_count == 0, "flying in rain")
	await _watch(Vector3(79, 0, 6), Vector3(0, 2.7, -2.1), "rings")
	var water: ShaderMaterial = world.get_node("Sea/Water").material_override
	check(water.get_shader_parameter("rainfall") > 0.0, "shower did not reach sea")
	Game.weather_override = Weather.STORM
	check(not nature.surf_sites.is_empty(), "no surf rocks")
	if nature.surf_sites.is_empty():
		player().set_physics_process(true)
		return
	var rock: Vector3 = nature.surf_sites[0]
	for candidate: Vector3 in nature.surf_sites:
		if absf(candidate.z - 12.0) < absf(rock.z - 12.0):
			rock = candidate
	await _watch(rock, Vector3(2.6, 1.65, 2.5), "surf")
	for i in 100:
		if life.multimesh.visible_instance_count > 0:
			break
		await frames(4)
	check(life.multimesh.visible_instance_count > 0, "no spray on shore")
	await frames(9)
	await shot("splash")
	Game.weather_override = Weather.DRY
	Game.time_override = 1.0
	var lamp: Lamp = Game.lamps[0]
	var flame := lamp.global_position + Vector3.UP * float(Props.FLAME_Y[lamp.kind])
	lamp.interact()
	await _watch(flame + Vector3.UP * 0.2, Vector3(1.25, 0.21, 1.1), "ignition")
	check(life.smoke_count > 0, "missing ignition smoke")
	await seconds(1.7)
	check(life.smoke_count == 0, "smoke still rising from a steady lamp")
	check(life.moth_count > 0, "no moths around burning lamp")
	await shot("moths")
	var fire := Vector3(64.4, Topo.terrain(64.4, 17.0) + 0.4, 17.0)
	await _watch(fire, Vector3(-1.6, 0.6, 1.2), "embers")
	check(life.spark_count > 0, "missing embers over the campfire")
	var sky := world.get_node("Atmosphere")
	# At 15 fps the camera and screenshot waits outlast the entire streak.
	var weather: Weather = world.get_node("Weather")
	var was_running := weather.is_processing()
	var saved := Weather.clock
	weather.set_process(false)
	Weather.clock = 2.4
	await _watch(Vector3(105, 30, 17), Vector3(-40, -28, 0), "meteor")
	check(sky.sky_mat.get_shader_parameter("meteor").w > 0.9, "no bright meteor over the beach")
	Weather.clock = saved
	weather.set_process(was_running)
	player().set_physics_process(true)
