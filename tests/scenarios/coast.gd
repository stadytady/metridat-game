extends "res://tests/qa/scenario.gd"


func fixture() -> Dictionary:
	return {"hour": 0.32, "at": Vector2(66, 34), "timeout": 90.0}


func run() -> void:
	player().set_physics_process(false)
	var eye: Vector3 = player().camera.global_position - player().global_position
	var x := Topo.waterline_x(34)
	for state: String in ["day", "dawn", "storm"]:
		Game.weather_override = Weather.STORM if state == "storm" else Weather.DRY
		Game.time_override = 0.01 if state == "dawn" else 0.32
		player().global_position = Vector3(x - 3.2, Topo.mesh_height(Vector2(x - 3.2, 34)) + 1.6, 34) - eye
		await look(Vector3(x + 0.6, 0.42, 29))
		Sea.swell = Weather.swell_at(Game.time_override, Weather.now(Game.time_override))
		await seconds(2.0)
		main().get_node("HUD").clear_bark()
		var water: ShaderMaterial = main().world.get_node("Sea/Water").material_override
		var ground := Mats.get_mat("ground") as ShaderMaterial
		check(is_equal_approx(ground.get_shader_parameter("swell"), water.get_shader_parameter("amplitude")), "beach out of sync")
		check(absf(ground.get_shader_parameter("sea_time") - water.get_shader_parameter("sea_time")) < 0.001, "different wave clocks")
		await shot(state)
	Game.weather_override = Weather.DRY
	Sea.swell = Weather.swell_at(Game.time_override, Vector2.ZERO)
	player().global_position = Vector3(64, Topo.mesh_height(Vector2(64, 36)) + 1.5, 36) - eye
	await look(Vector3(65, Topo.mesh_height(Vector2(65, 35)), 35))
	await seconds(0.6)
	await shot("sand")
	await view("fishing")
	await shot("camp")
	player().global_position = Vector3(66.2, 4.1, 15.6) - eye
	await look(Vector3(69.25, 2.6, 11.6))
	await frames(5)
	await shot("repair")
	var camp: Node = main().world.get_node("FishingCamp")
	check(camp.get_node("Sailcloth").material_override.get_shader_parameter("canopy"), "rigid sailcloth")
	player().global_position = Vector3(69.7, 2.55, 24.5) - eye
	await look(Vector3(73.5, 1.1, 22))
	Sea.clock = 0.44
	await frames(4)
	check(camp._cast_net.visible and camp._cast_net.position.x > camp._caster.position.x, "net not cast seaward")
	await shot("net")
	var life: Node = main().world.get_node("AmbientLife")
	var p: Vector3 = life._burrows[7]
	player().global_position = p + Vector3(-1.3, 1.05, 0.28) - eye
	await look(p)
	await seconds(0.35)
	check(absf(life._crabs[7].z - p.z) > 0.12, "crab did not move")
	await look(life._crabs[7])
	check(life._shells.multimesh.visible_instance_count > 0, "missing crab mesh")
	await shot("crab")
	player().global_position = Vector3(69.0, 2.65, 26.4) - eye
	await look(Vector3(73, 0.1, 26.4))
	await frames(6)
	await shot("shallows")
	player().set_physics_process(true)
