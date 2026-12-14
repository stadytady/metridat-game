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
			check(is_equal_approx(v.y, Topo.terrain(v.x, v.z)), "%s off the ground at %s" % [kind, Vector2(v.x, v.z)])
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
