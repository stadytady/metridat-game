extends "res://tests/qa/scenario.gd"
## The sage's cave by the quarry, in a shower: from the quarry floor in at the
## narrow mouth, down the steps (no rain falls under the rock), a word with the
## hermit and oil for his lamp, which then burns full; out again into the rain.


func fixture() -> Dictionary:
	return {"found": 4, "hour": 0.3, "at": Vector2(-125.5, 66.0), "look": Vector3(-117.0, 29.0, 69.0),
			"obols": 3, "bag": {"oil": 1}}


func run() -> void:
	var cave: SageCave = main().world.find_child("SageCave", true, false)
	var weather: Weather = main().world.find_child("Weather", true, false)
	check(cave != null and weather != null, "no cave or no weather in the world")
	if cave == null or weather == null:
		return
	Game.weather_override = Weather.SHOWER
	await seconds(1.0)
	check(weather.falling(), "no rain on the quarry floor in a shower")
	step("in at the mouth")
	var m := SageCave.mouth()
	check(await walk_to(Vector2(m.x - 2.5, m.z)), "the player cannot reach the rock face")
	await shot("sage_mouth")
	check(await walk_to(Vector2(m.x + 0.6, m.z)), "the mouth does not let the player in")
	step("down the steps")
	check(await walk_to(Vector2(-110.0, m.z)), "the steps are blocked")
	check(await walk_to(SageCave.LISTEN), "the chamber is out of reach")
	var p := player().global_position
	check(SageCave.under(p + Vector3(0, 1.6, 0)), "the player is not in the cave: %s" % p)
	check(absf(p.y - SageCave.chamber_floor()) < 0.3, "the player stands at %.2f, not on the chamber floor (%.2f)" % [p.y, SageCave.chamber_floor()])
	await seconds(0.5)
	check(not weather.falling(), "it rains in the cave")
	var bus := AudioServer.get_bus_index(&"LocalSounds")
	check(bus > 0 and AudioServer.is_bus_effect_enabled(bus, 0), "no cave reverb")
	check(player().footsteps.bus == &"LocalSounds", "steps bypass the cave reverb")
	step("a word with the hermit, and oil for his lamp")
	var low: float = cave.lamp().base_energy
	await talk("sage")
	check(Game.talks.get("sage", 0) > 0 or Game.talked.has("sage"), "the hermit would not talk")
	await talk("sage", "LOC_SAGE_GIVE_OIL", 1)
	check(Game.deed("sage_oil") and not Game.has_item("oil"), "the oil was not given")
	check(cave.lamp().base_energy > low, "the lamp does not burn fuller with the oil")
	look(SageCave.sage_pos() + Vector3(0, 0.9, 0))
	await shot("sage")
	step("out into the rain")
	check(await walk_to(Vector2(-110.0, m.z)), "the way back up is blocked")
	check(await walk_to(Vector2(m.x - 2.5, m.z)), "the mouth does not let the player out")
	await seconds(0.5)
	check(weather.falling(), "the rain did not come back outside")
	check(bus > 0 and not AudioServer.is_bus_effect_enabled(bus, 0), "echo follows player outside")
	Game.weather_override = -1
