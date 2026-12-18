extends "res://tests/qa/scenario.gd"
## The view west from the hill on a fair day: the steppe grass and the straw
## sheet move with the wind (psx_wind set every frame), the ridges of the far
## horizon stand one behind another; in a storm the wind blows harder.


func fixture() -> Dictionary:
	return {"found": 3, "hour": 0.25, "at": Vector2(-97.0, 0.0), "look": Vector3(-300.0, 18.0, 0.0)}


func run() -> void:
	var horizon: Node = main().world.find_child("Horizon", true, false)
	var weather: Weather = main().world.find_child("Weather", true, false)
	check(weather != null, "no weather in the world")
	if weather == null:
		return
	check(horizon != null and horizon.get_child_count() == Horizon.LAYERS.size(), "no ridges on the horizon")
	step("a fair wind over the steppe")
	await seconds(1.0)
	var fair: float = weather.wind_now
	var leaves: AudioStreamPlayer = main().world.get_node("Ambience/Leaves")
	var night: AudioStreamPlayer = main().world.get_node("Ambience/Crickets")
	var market: AudioStreamPlayer3D = main().world.get_node("Ambience/Market")
	var rustle := leaves.volume_db
	var chatter := market.volume_db
	check(leaves.playing and leaves.bus == &"Outside" and rustle > -55.0, "trees are silent")
	check(night.volume_db < -60.0, "crickets in daytime")
	check(fair > 0.5 and fair < 1.5, "the fair-day wind is %.2f" % fair)
	await shot("steppe_wind_a")
	await seconds(1.6)
	await shot("steppe_wind_b")
	step("a storm")
	Game.weather_override = Weather.STORM
	await seconds(1.0)
	var storm: float = weather.wind_now
	await shot("storm_horizon")
	check(storm > fair * 1.6, "the storm does not blow harder: %.2f against %.2f" % [storm, fair])
	Game.weather_override = -1
	check(leaves.volume_db > rustle + 3.0, "the storm does not stir the leaves")
	Game.time_override = 1.0
	await seconds(2.4)
	await shot("night_horizon")
	check(night.volume_db > -50.0 and market.volume_db < chatter - 15.0, "no change after dusk")
	Game.time_override = -1.0
