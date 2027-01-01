extends "res://tests/qa/scenario.gd"


func fixture() -> Dictionary:
	return {"hour": 0.11, "at": Vector2(66, 39), "timeout": 90.0}


func run() -> void:
	player().set_physics_process(false)
	main().get_node("HUD").visible = false
	var eye: Vector3 = player().camera.global_position - player().global_position
	await seconds(1.0)
	var tree := main().get_tree()
	var subjects := {}
	for b: Cormorant in tree.get_nodes_in_group("cormorant"):
		if b.on_rock:
			subjects["dry"] = b
			subjects["stand"] = b
		elif b.diving:
			subjects["swim"] = b
	for b: Bird in tree.get_nodes_in_group("bird"):
		if b.feeding:
			subjects["gull"] = b
		elif b.kind == Bird.Kind.PIGEON:
			subjects["pigeon"] = b
		else:
			subjects["flight"] = b
	for c: Chicken in tree.get_nodes_in_group("chicken"):
		if c.rooster:
			subjects["rooster"] = c
		elif c.feathers == "hen":
			subjects["hen"] = c
	check(subjects.size() == 8, "missing birds")
	for b: Node3D in subjects.values():
		b.set_process(false)
	for label: String in subjects:
		var b: Node3D = subjects[label]
		var offset := Vector3(0.61, 0.22, -0.53)
		var height := 0.22
		if b is Cormorant:
			height = 0.36
			offset = Vector3(1.02, 0.32, -1.03)
			if b.diving:
				b._t = 1.0
				b._swim()
				height = 0.26
				offset = Vector3(0.75, 0.93, -0.52)
				main().world.get_node("Sea").set_process(false)
			else:
				b.state = Cormorant.State.DRY if label == "dry" else Cormorant.State.STAND
				b._t = 1.4
				b._spread = Cormorant.wing_spread(b.state, 1.0)
				b._animate()
				if label == "dry":
					offset = Vector3(0.66, 0.15, -1.17)
		elif b is Bird:
			b._t = 0.0
			if b.feeding:
				b._feed()
				offset.x = -0.57
			elif b.kind == Bird.Kind.GULL:
				b._soar()
				offset = Vector3(0.8, 1.14, -1.64)
			else:
				b._peck(0)
				offset *= 0.74
				height = 0.12
		elif b is Chicken:
			b.state = Chicken.State.IDLE
			b._animate()
		var focus := b.global_position + Vector3.UP * height
		player().global_position = focus + b.global_basis.orthonormalized() * offset - eye
		await look(focus)
		await frames(4)
		await shot(label)
		main().world.get_node("Sea").set_process(true)
	player().set_physics_process(true)
