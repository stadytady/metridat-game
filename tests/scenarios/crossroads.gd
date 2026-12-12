extends "res://tests/qa/scenario.gd"
## The crossroads by Phormion's door: the barber at work and a word with him,
## the boys running their hoop across the paving, the traveller laying a stone
## at the herm and greeting the god, the strop now and then; at dusk all go
## home and the herm's lamp is lit.


func fixture() -> Dictionary:
	return {"found": ["amphora_stamped"], "hour": 0.3, "at": Vector2(-41.5, Topo.street_z(-41.5)), "look": Vector3(-46.0, 16.0, 0.0)}


func run() -> void:
	var cr: Crossroads = main().world.find_child("Crossroads", true, false)
	check(cr != null, "no crossroads in the world")
	if cr == null:
		return
	step("the crossroads at work")
	check(cr.people().all(func(n: Npc) -> bool: return n.visible), "someone is missing from the crossroads by day")
	check(not cr.herm_light().visible, "the herm's lamp burns by day")
	await shot("crossroads")
	step("the hoop runs")
	var was := cr.hoop().global_position
	var rattled := false
	for i in 12:
		await seconds(0.5)
		rattled = rattled or cr.rattling()
	check(cr.hoop().global_position.distance_to(was) > 1.5, "the hoop stands still")
	check(rattled, "the hoop runs without a sound")
	step("the traveller lays his stone")
	var tr := cr.traveller()
	var h := Crossroads.at_herm()
	var carried := false
	var laid := false
	var greeted := false
	for i in 90:  # he reaches the herm within ~20 s of setting off
		await seconds(0.5)
		var near := Vector2(tr.global_position.x, tr.global_position.z).distance_to(h) < 1.0
		if cr.stone().visible and near:
			carried = true
		if carried and near and not cr.stone().visible:
			laid = true
		if laid and near and tr.pose_now() == "adore":
			greeted = true
		if greeted and not near:
			break
	check(carried, "the traveller never brings a stone to the herm")
	check(laid, "the traveller keeps his stone")
	check(greeted, "the traveller does not greet the god")
	check(not cr.stone().visible, "the stone goes on with him")
	await shot("traveller")
	step("a word with the barber")
	check(cr.barber().collision_layer == 2, "the barber has a body in the way, or none to talk to")
	# the walkthrough's own spot: the paving's edge before him (Director._route)
	var shave := Crossroads.barber_pos()
	var stand := Vector2(shave.x + 0.6, Topo.street_z(shave.x) - Topo.STREET_HALF - 0.6)
	await walk_to(Vector2(stand.x, Topo.street_z(stand.x)))
	await walk_to(stand)
	await talk("barber", "LOC_BARBER_CHOICE_SAW", 2)
	step("the strop")
	var heard := false
	for i in 30:
		await seconds(0.5)
		if cr.strop_player().playing:
			heard = true
			break
	check(heard, "the barber never strops his razor")
	step("home at dusk")
	Game.time_override = DayCycle.LAMPS_ON + 0.02
	await frames(3)
	check(cr.people().all(func(n: Npc) -> bool: return not n.visible), "the crossroads works on after dusk")
	check(cr.herm_light().visible, "the herm's lamp is not lit at dusk")
	Game.time_override = -1.0
