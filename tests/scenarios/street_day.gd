extends "res://tests/qa/scenario.gd"
## The Street of Jars by day: Phormion at his door among his jars, the cobbler
## tapping, the fig seller, two walkers going up and down; a word with
## Phormion about the stamped jar; under cover from a shower while the player
## looks away; all gone home at dusk.


func fixture() -> Dictionary:
	return {"found": ["amphora_stamped"], "hour": 0.3, "at": Vector2(-38.5, Topo.street_z(-38.5)), "look": Vector3(-46.0, 16.0, -1.4)}


func run() -> void:
	var sl: StreetLife = main().world.find_child("StreetLife", true, false)
	check(sl != null, "no street life in the world")
	if sl == null:
		return
	step("the street at work")
	check(sl.people().all(func(n: Npc) -> bool: return n.visible), "someone is missing from the street by day")
	var walkers: Array = sl.people().filter(func(n: Npc) -> bool: return n.name.begins_with("StreetWalker"))
	var was: Array = walkers.map(func(n: Npc) -> Vector3: return n.global_position)
	# they rest a few seconds at each end of the street: give them time to set off
	await seconds(9.0)
	var moved := 0
	for i in walkers.size():
		if (walkers[i] as Npc).global_position.distance_to(was[i]) > 1.0:
			moved += 1
	check(moved == walkers.size(), "%d of %d walkers walk" % [moved, walkers.size()])
	await shot("trades")
	step("a word with Phormion")
	check(sl.phormion().collision_layer == 2, "Phormion has a body in the way, or none to talk to")
	await walk_to(Vector2(-45.0, Topo.street_z(-45.0) - 0.6))
	await talk("wine_seller", "LOC_WINE_CHOICE_SAW", 2)
	step("the cobbler taps")
	var heard := false
	for i in 30:
		await seconds(0.5)
		var tap: AudioStreamPlayer3D = null
		for c in sl.get_children():
			if c is AudioStreamPlayer3D:
				tap = c
		if tap != null and tap.playing:
			heard = true
			break
	check(heard, "the cobbler never taps")
	step("a shower sends them in")
	Game.weather_override = Weather.SHOWER
	player().global_position = Vector3(9.0, Topo.AGORA_H, 0.0)
	look(Vector3(30.0, 6.0, 0.0))
	await seconds(0.5)
	check(sl.people().all(func(n: Npc) -> bool: return not n.visible), "someone stays out on the street in the rain")
	Game.weather_override = Weather.DRY
	await seconds(0.5)
	check(sl.people().all(func(n: Npc) -> bool: return n.visible), "the street does not come back after the rain")
	Game.weather_override = -1
	step("home at dusk")
	Game.time_override = DayCycle.LAMPS_ON + 0.02
	await frames(3)
	check(sl.people().all(func(n: Npc) -> bool: return not n.visible), "the street works on after dusk")
	Game.time_override = -1.0
