extends "res://tests/qa/scenario.gd"
## People remember what the player found: with the lead anchor stock already
## picked up on the pier, Damon has a word about it (a choice that is not there
## before the find; test_dialogue checks that half).


func fixture() -> Dictionary:
	return {"found": ["anchor_stock"], "hour": 0.4, "at": Vector2(Topo.pier_x1() - 7.0, Topo.PIER_Z - 0.4)}


func run() -> void:
	check(not Achievements._persistent, "scenario shares the player profile")
	step("ask about the anchor")
	await talk("sailor", "LOC_SAILOR_CHOICE_SAW", 3)
	check(Game.talked.get("sailor", false), "the talk with Damon did not finish")
	step("a second visit to Fedr")
	player().global_position = Vector3(-88.4, Topo.HILL_PLATFORM_TOP + 0.1, -0.8)
	await talk("actor")
	check(not Achievements.is_unlocked("ACH_AGAIN"), "already earned on first talk")
	await talk("actor")
	check(Achievements.is_unlocked("ACH_AGAIN"), "second conversation did not unlock immediately")
