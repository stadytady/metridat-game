extends "res://tests/qa/scenario.gd"
## An odd job: Myrto gives a basket of bread for Nikon's porters, it is carried
## down to the grain quay and paid for there, two obols in the purse; she has
## work twice a walk and no more, and a save keeps what was done.


func fixture() -> Dictionary:
	return {"found": 6, "hour": 0.3, "at": Vector2(27.3, 18.2), "look": Vector3(29.6, 5.5, 18.6), "obols": 1}


func run() -> void:
	step("work from Myrto")
	await talk("baker", "LOC_JOB_BREAD_ASK", 2)
	check(Game.has_item("bread_basket"), "Myrto gave no basket: %s" % [Game.bag])
	check(not Game.can_take_job("bread_round"), "Myrto offers a second basket while one is carried")
	check(Game.obols == 1, "taking the work cost money")
	step("down to the grain quay")
	player().global_position = Vector3(56.0, Topo.terrain(56.0, 6.0) + 0.3, 6.0)
	await frames(3)
	await walk_to(Vector2(60.6, -3.0))
	await walk_to(Vector2(62.0, -7.6))
	step("Nikon pays")
	await talk("measurer", "LOC_JOB_BREAD_BRING", 2)
	check(not Game.has_item("bread_basket"), "the basket is still in the bag")
	check(Game.obols == 3, "Nikon paid %d obols" % (Game.obols - 1))
	check(int(Game.jobs.get("bread_round", 0)) == 1, "the job is not counted: %s" % [Game.jobs])
	check(Game.can_take_job("bread_round"), "Myrto has no work a second time")
	step("a save keeps it")
	var snap := SaveGame.snapshot(player().global_position, player().rotation.y)
	Game.jobs = {"bread_round": 2}
	check(not Game.can_take_job("bread_round"), "Myrto has work a third time")
	Game.jobs = {}
	SaveGame.apply(snap)
	check(int(Game.jobs.get("bread_round", 0)) == 1 and Game.obols == 3, "a restored walk forgets the job or its pay")
