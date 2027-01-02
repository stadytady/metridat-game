extends "res://tests/test_case.gd"
## The steppe's and the park's plants: every kind grows somewhere, only on open
## steppe (not on the mounds, the kurgan, the sage's shelf, the terrace) and in
## the park off the walks and clear of its figures, benches, trees and finds;
## the same spots each time; and the lot stays within a triangle budget.

const F := preload("res://scripts/world/flora.gd")
const STEPPE := preload("res://scripts/world/steppe.gd")
const PARK := preload("res://scripts/world/park.gd")
## Triangles the whole flora may cost (one mesh, no bodies).
const BUDGET := 60000


func test_night_effects_follow_light_and_weather() -> void:
	var life := preload("res://scripts/world/ambient_life.gd")
	check(life.insects(0.25, 0.0) and not life.insects(0.25, 0.8), "butterflies in rain")
	check(life.glow(0.95, 0.0) and not life.glow(0.2, 0.0), "fireflies before dusk")
	check(not life.glow(DayCycle.DREAM, 0.0), "fireflies in the dream")
	var sky := preload("res://scripts/world/atmosphere.gd")
	check(sky.meteor(2.4, 1.0, Vector2.ZERO).w > 0.9, "no falling stars in clear sky")
	check(sky.meteor(2.4, 1.0, Vector2.ONE) == Vector4.ZERO, "meteor in rain")
	check(sky.meteor(2.4, 0.2, Vector2.ZERO) == Vector4.ZERO, "meteor in sunlight")
	check(sky.meteor(3.0, 1.0, Vector2.ZERO) == Vector4.ZERO, "meteor did not fade")


func test_only_tree_crowns_take_the_branch_wind() -> void:
	for key: String in ["foliage", "olive_spray", "cypress", "leaves_static", "bark", "tree_bark", "wood"]:
		var mat := Mats.get_mat(key) as ShaderMaterial
		var bend: Variant = mat.get_shader_parameter("branch_sway")
		check((bend != null and float(bend) > 0.0) == (key in ["foliage", "olive_spray", "cypress"]), "wrong sway for " + key)


func test_rain_has_its_own_water_parameter() -> void:
	var mat := Mats.get_mat("water") as ShaderMaterial
	check(mat.shader.code.contains("uniform float rainfall"), "rain rings must not depend on wave height")


func test_every_kind_grows() -> void:
	var s := F.spots()
	for k: Array in F.STEPPE_KINDS:
		check(s.get(String(k[0]), []).size() > int(k[1]) / 4, "%s hardly grows: %d" % [k[0], s.get(String(k[0]), []).size()])
	for k: Array in F.PARK_KINDS:
		check(s.get("park_" + String(k[0]), []).size() > 5, "no %s in the park" % k[0])
	check(str(F.spots()) == str(s), "the flowers move from one start to the next")


func test_only_on_open_steppe_and_off_the_park_walks() -> void:
	var s := F.spots()
	var finds: Array[Vector2] = [PARK.HEAD_FIND, PARK.VOTIVE_FIND]
	for kind: String in s:
		for v: Vector4 in s[kind]:
			if kind.begins_with("park_"):
				var p := Vector2(v.x, v.z)
				check(PARK.walk_clearance(p) >= F.PARK_WALK_CLEAR, "%s on a park walk at %s" % [kind, p])
				for q: Vector2 in finds:
					check(p.distance_to(q) >= F.PARK_THING_CLEAR, "%s hides a find at %s" % [kind, p])
				for t: Vector2 in PARK.tree_spots():
					check(p.distance_to(t) >= F.PARK_TREE_CLEAR, "%s in an olive's trunk at %s" % [kind, p])
			else:
				check(STEPPE._open(v.x, v.z), "%s off the open steppe at %s" % [kind, Vector2(v.x, v.z)])
				check(not SageCave.covers(v.x, v.z) and not RoyalKurgan.covers(v.x, v.z), "%s on stone at %s" % [kind, Vector2(v.x, v.z)])
			var ground := Topo.mesh_height(Vector2(v.x, v.z)) if kind.begins_with("park_") else Topo.terrain(v.x, v.z)
			check(is_equal_approx(v.y, ground), "%s off the ground at %s" % [kind, Vector2(v.x, v.z)])
	for h: Array in F.HAWTHORNS:
		check(STEPPE._open(h[0], h[1]), "a hawthorn off the open steppe at %s, %s" % [h[0], h[1]])


func test_the_flora_stays_within_budget() -> void:
	var f: Node3D = F.new()
	Engine.get_main_loop().root.add_child(f)
	var tris := 0
	for mi: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			tris += mi.mesh.surface_get_array_len(i) / 3
	var bodies := f.find_children("*", "CollisionObject3D", true, false).size()
	f.free()
	print("     flora: %d triangles" % tris)
	check(tris > 0 and tris < BUDGET, "the flora costs %d triangles" % tris)
	check(bodies == 0, "the flora has bodies in the way")


func test_wall_plants_grow_in_the_margins() -> void:
	var nature := preload("res://scripts/world/nature.gd")
	var spots := nature.wall_spots()
	check(spots.size() >= 80, "too few patches across the city")
	var near := 0
	for p: Vector2 in spots:
		check(absf(p.y - Topo.street_z(p.x)) > Topo.STREET_HALF + 0.5, "growth on paving at %s" % p)
		if p.distance_to(Crossroads.HERM) < 6.0:
			near += 1
		for i in Topo.CROSSING_RUN.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, Topo.CROSSING_RUN[i], Topo.CROSSING_RUN[i+1])
			check(q.distance_to(p) >= 1.05, "growth in the hoop run at %s" % p)
		check(p.distance_to(Crossroads.HERM) > 0.8, "herm hidden by plants")
	check(near >= 4, "bare walls near the herm")


func test_park_shrubs_keep_paths_and_finds_clear() -> void:
	var nature := preload("res://scripts/world/nature.gd")
	var sites := nature.park_shrubs()
	var ctx := Flora.park_context()
	var north := 0
	for p in sites:
		check(Flora.park_ok(p, ctx), "shrub crowds a walk or landmark at %s" % p)
		if p.y < 0:
			north += 1
	print("     park shrubs: %d north, %d south" % [north, sites.size() - north])
	check(north >= 18 and sites.size() - north >= 18, "sparse park shrubs")
