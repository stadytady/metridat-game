extends "res://tests/qa/scenario.gd"


func fixture() -> Dictionary:
	return {"hour": 0.22, "at": Vector2(65.0, 20.0), "timeout": 100.0}


func run() -> void:
	var world: Node = main().world
	var camp := world.get_node("FishingCamp")
	step("bringing a basket ashore")
	await seconds(3.35)
	check(camp._runner.carrying and camp._load_basket.visible, "empty hands on the way from boat")
	await look(camp._runner.global_position + Vector3.UP)
	await shot("catch")
	var life := world.get_node("AmbientLife")
	step("sandal tracks on the beach")
	player().global_position = Vector3(63, Topo.surface(63, 33) + 0.1, 33)
	await seconds(0.35)
	check(await walk_to(Vector2(63, 39)), "beach blocked")
	await look(Vector3(63, Topo.surface(63, 36.3), 36.3))
	await frames(5)
	check(life._soles.multimesh.visible_instance_count >= 2, "no sandal tracks")
	await shot("tracks")
	await seconds(4.5)
	check(camp._delivery.visible and not camp._runner.carrying and camp._delivery.position.x < 65, "no delivery at saltery")
	for id: String in ["Joiner", "BasketMaker"]:
		step(id)
		var room: Node3D = world.get_node("Backdrop").get_node_or_null(id)
		check(room != null, "missing " + id)
		if not room:
			continue
		var door := room.to_global(Vector3(0, 0, 1.65))
		player().global_position = Vector3(door.x, Topo.surface(door.x, door.z) + 0.2, door.z)
		await look(room.to_global(Vector3(0, 2, -2)))
		await seconds(0.4)
		await shot(id + "_door")
		var inside := room.to_global(Vector3(0, 0, -1.65))
		check(await walk_to(Vector2(inside.x, inside.z)), "blocked doorway " + id)
		await look(room.to_global(Vector3(0, 1.6, -4)))
		await shot(id)
	step("a trader recognises a returning customer")
	var talk: TownTalk = world.get_node("TownTalk")
	var wine := npc("wine_seller")
	var lines: Array[String] = []
	var collect := func(_who: String, key: String) -> void: lines.append(key)
	Game.bark_requested.connect(collect)
	talk._last_any = -INF
	check(talk._passers(wine.global_position), "silent wine seller")
	check(lines.has("BARK_LOCAL_WINE"), "missing invitation")
	Game.talked[wine.npc_id] = true
	talk._clock += 90.0
	check(not talk._passers(wine.global_position), "repeat while standing still")
	talk._passers(Vector3(0, 100, 0))
	check(talk._passers(wine.global_position), "missing greeting")
	check(lines.size() == 2 and lines.back() in TownTalk.GREET, "did not recognise customer")
	Game.bark_requested.disconnect(collect)
	Game.talked.erase(wine.npc_id)
	step("a sprint across the lane")
	var crossing: Crossroads = world.get_node("Crossroads")
	crossing.race()
	for child in crossing.children():
		check(child.patrol_speed > Crossroads.HOOP_SPEED, "no sprint")
	await seconds(4.2)
	for child in crossing.children():
		check(child.patrol_speed == Crossroads.HOOP_SPEED, "sprint never ended")
	step("the market closes")
	Game.time_override = 1.0
	await view("market_stall")
	await seconds(2.2)
	var agora := world.get_node("Agora")
	check(not agora._wares[0].visible and agora._screen.scale.y > 0.99, "stall still open")
	for item: Node3D in tree().get_first_node_in_group(&"street_life")._stock:
		check(not item.visible, "street trader left merchandise out")
	await shot("closed")
