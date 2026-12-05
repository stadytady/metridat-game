extends "res://tests/qa/scenario.gd"
## The music's cues in the town: a find on the pier plays the lyre's run, and
## the hour passing the lamps brings the aulos, once. Automation has no Music
## of its own (Main adds it with the title screen), so the scenario adds one.


func fixture() -> Dictionary:
	return {"hour": 0.4, "at": Vector2(76.0, Topo.PIER_Z - 0.2)}


func run() -> void:
	var m := Music.new()
	m.name = "Music"
	main().add_child(m)
	step("the anchor stock")
	# looked at the moment of the find: the run is 3 s, the panel stays longer
	var ran := [false]
	var on_find := func(_d: Discovery, _new: bool) -> void:
		ran[0] = m._sting.playing and m._sting.stream == Music.TRACKS["find"]
	Game.discovered.connect(on_find, CONNECT_DEFERRED)
	await inspect("anchor_stock")
	Game.discovered.disconnect(on_find)
	check(Game.has_found("anchor_stock"), "the anchor stock was not found")
	check(ran[0], "the find played no run")
	step("the lamps come on")
	await seconds(1.0)
	check(m.playing() == "", "music plays by day before any cue (%s)" % m.playing())
	Game.time_override = DayCycle.LAMPS_ON + 0.03
	var t0 := Time.get_ticks_msec()
	while m.playing() != "dusk" and Time.get_ticks_msec() - t0 < 20000:
		await seconds(0.25)
	check(m.playing() == "dusk", "the hour passed the lamps and no aulos played (%s)" % m.playing())
	step("only once")
	m.stop(0.1)
	await seconds(0.5)
	Game.time_override = DayCycle.LAMPS_ON - 0.05
	await seconds(3.0)
	Game.time_override = DayCycle.LAMPS_ON + 0.03
	await seconds(3.0)
	check(m.playing() != "dusk", "the dusk's tune played a second time")
	m.queue_free()
