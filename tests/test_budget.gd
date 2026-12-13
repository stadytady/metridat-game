extends "res://tests/test_case.gd"
## The frame and the start have budgets (docs/AUDIT.md): the world's draw calls
## seen from the hill, and the time each node of world.tscn takes to build. Both
## regressed unnoticed before - a figure drawn at 300 m, Flora.spots() at 25 s,
## Backdrop's walkers at 8 s - and only a person looking caught them.

## Surfaces drawn from the hill's lookout (a shadow-casting one twice: the
## shadow pass draws it again). Measured 3592 surfaces / ~5500 draws before
## draw ranges, ~3000 after, ~2400 with the figure atlas; keep a margin over
## what it is now, not over what it was.
const HILL_BUDGET := 2700
## Triangles that cast a shadow, the whole world: the shadow pass draws them all
## again. Grass, flowers and the straw sheet cast none (World.shadowless): with
## them it was ~320k, without ~230k (terrain, houses, park, mounds).
const SHADOW_TRIS := 250000
## Per node and in all (native; CI machines run slower, hence the slack).
const NODE_MS := 5000
const TOTAL_MS := 20000


func _hill_eye() -> Vector3:
	return (load("res://scripts/world/world.gd").viewpoints()["hill"] as Array)[0]


## Draw calls a camera at `eye` would issue: visible meshes, not past their draw
## range, a surface each, twice if it casts a shadow.
static func draws_from(root: Node, eye: Vector3) -> int:
	var n := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		if mi.visibility_range_end > 0.0:
			var c := mi.global_transform * mi.get_aabb().get_center()
			if c.distance_to(eye) > mi.visibility_range_end:
				continue
		var k := 2 if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 1
		n += mi.mesh.get_surface_count() * k
	return n


func test_the_hill_view_keeps_to_its_budget() -> void:
	var w: Node = load("res://scenes/environment/world.tscn").instantiate()
	Engine.get_main_loop().root.add_child(w)
	var was := Game.low_graphics
	Game.low_graphics = false
	Game.settings_changed.emit()
	var normal := draws_from(w, _hill_eye())
	Game.low_graphics = true
	Game.settings_changed.emit()
	var reduced := draws_from(w, _hill_eye())
	print("     hill draws normal %d reduced %d" % [normal, reduced])
	check(reduced < normal, "reduced graphics did not trim small meshes")
	check(w._sun.directional_shadow_max_distance == 70.0, "sun shadow distance")
	check(w._lights[0].distance_fade_begin == 38.0, "local light distance")
	check(w._plumes[0].fixed_fps == 10, "smoke rate")
	Game.low_graphics = false
	Game.settings_changed.emit()
	check(draws_from(w, _hill_eye()) == normal, "draw ranges not restored")
	check(w._sun.directional_shadow_max_distance == 140.0, "sun shadows not restored")
	check(w._plumes[0].fixed_fps == 15 and w._plumes[0].visibility_range_end == 0.0, "smoke not restored")
	Game.low_graphics = was
	Game.settings_changed.emit()
	w.free()
	print("     draws from the hill: %d" % normal)
	check(normal < HILL_BUDGET, "the hill view issues %d draw calls (budget %d)" % [normal, HILL_BUDGET])


func test_the_world_builds_in_time() -> void:
	var scene: Node = load("res://scenes/environment/world.tscn").instantiate()
	var kids: Array[Node] = []
	for c in scene.get_children():
		kids.append(c)
		scene.remove_child(c)
	scene.free()
	# a plain parent: the world's own _ready wants its player, not part of this
	var w := Node3D.new()
	w.name = "World"
	Engine.get_main_loop().root.add_child(w)
	var total := 0
	var worst := ""
	var worst_ms := 0
	for c in kids:
		var t := Time.get_ticks_msec()
		w.add_child(c)
		var ms := Time.get_ticks_msec() - t
		total += ms
		if ms > worst_ms:
			worst_ms = ms
			worst = String(c.name)
		check(ms < NODE_MS, "%s takes %d ms to build" % [c.name, ms])
	w.free()
	print("     world built in %d ms (slowest %s, %d ms)" % [total, worst, worst_ms])
	check(total < TOTAL_MS, "the world takes %d ms to build" % total)


func test_shadows_are_cast_by_what_shows_them() -> void:
	var w: Node = load("res://scenes/environment/world.tscn").instantiate()
	Engine.get_main_loop().root.add_child(w)
	var tris := 0
	for mi: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		for s in mi.mesh.get_surface_count():
			var n: int = mi.mesh.surface_get_array_index_len(s)
			tris += (n if n > 0 else mi.mesh.surface_get_array_len(s)) / 3
	w.free()
	print("     shadow-casting triangles: %d" % tris)
	check(tris < SHADOW_TRIS, "%d triangles cast shadows (budget %d)" % [tris, SHADOW_TRIS])
