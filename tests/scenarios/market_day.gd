extends "res://tests/qa/scenario.gd"
## Small trade on a walk: a flatbread bought from Myrto, a skein of wool swapped
## with her for another, a fish given to her for the household's supper (the
## plate at the hearth); a lamp set on Hecate's ledge, burning at dusk; all of
## it back from a save.


func fixture() -> Dictionary:
	return {"found": 6, "hour": 0.3, "at": Vector2(27.3, 18.2), "look": Vector3(29.6, 5.5, 18.6),
			"obols": 6, "bag": {"wool": 1, "fish": 1, "lamp": 1}}


func run() -> void:
	var barter: Barter = main().world.find_child("Barter", true, false)
	check(barter != null, "no barter in the world")
	if barter == null:
		return
	step("a flatbread from Myrto")
	await talk("baker", "LOC_BAKER_BUY_BREAD", 2)
	check(Game.obols == 5 and Game.bag.get("bread", 0) == 1, "the bread was not bought: %d obols, %s" % [Game.obols, Game.bag])
	step("wool for bread")
	await talk("baker", "LOC_BAKER_SWAP_WOOL", 2)
	check(not Game.has_item("wool") and Game.bag.get("bread", 0) == 2, "the wool was not swapped: %s" % [Game.bag])
	check(Game.obols == 5, "a swap cost money")
	step("a fish for the supper")
	await talk("baker", "LOC_BAKER_GIVE_FISH", 2)
	await frames(2)
	check(Game.deed("fish_supper") and not Game.has_item("fish"), "the fish was not given")
	check(barter.plate().visible, "no plate at Myrto's hearth")
	step("a lamp on Hecate's ledge")
	var l: Vector3 = Barter.LEDGE
	player().global_position = Vector3(l.x - 1.4, Topo.SANCT_H, l.z)
	await frames(3)
	look(l + Vector3(0, 0.1, 0))
	await tree().physics_frame
	await tree().physics_frame
	check(player().interactor.try_interact(), "the ledge does not take the lamp")
	await frames(2)
	check(Game.deed("hecate_lamp") and barter.ledge_lamp().visible and not Game.has_item("lamp"), "the lamp is not on the ledge")
	check(not barter.ledge_light().visible, "the lamp burns by day")
	await shot("hecate_lamp")
	Game.time_override = DayCycle.LAMPS_ON + 0.02
	await frames(3)
	check(barter.ledge_light().visible, "the lamp does not burn at dusk")
	Game.time_override = -1.0
	step("a save keeps it")
	var snap := SaveGame.snapshot(player().global_position, player().rotation.y)
	Game.deeds = {}
	Game.bag = {}
	Game.state_restored.emit()
	await frames(2)
	check(not barter.plate().visible and not barter.ledge_lamp().visible, "the scenes stay without their deeds")
	SaveGame.apply(snap)
	await frames(2)
	check(barter.plate().visible and barter.ledge_lamp().visible and Game.bag.get("bread", 0) == 2 and Game.obols == 5,
			"a restored walk loses its trade")
