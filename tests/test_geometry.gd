extends "res://tests/test_case.gd"
## Winding: with cull_back, an inward-facing triangle is an invisible hole.


func test_mound_faces_up_and_shares_the_field_uv() -> void:
	var kit := MeshKit.new()
	preload("res://scripts/world/steppe.gd")._bank(kit, Vector3(-114, 28, -18), 11, 4.6)
	var mesh := kit.commit()
	var data := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	check(points.size() == 24 * 13 * 3, "missing mound faces")
	for i in range(0, points.size(), 3):
		var normal := (points[i+2] - points[i]).cross(points[i+1] - points[i])
		if normal.y <= 0.0:
			check(false, "back-facing mound")
			return
	for i in points.size():
		if not uv[i].is_equal_approx(Vector2(points[i].x, points[i].z)):
			check(false, "stretched straw on mound")
			return


func test_bend_fills_only_the_outer_wedge() -> void:
	var kit := MeshKit.new()
	var bend := Vector3(3, 3, 0)
	Arch.path(kit, [Vector3(0, 3, 0), bend, Vector3(7, 1, 2)], 1.0)
	var outer := false
	var mesh := kit.commit()
	for p: Vector3 in MeshKit.vertices_of(mesh, "paving"):
		if absf(p.y - bend.y) < 0.001:
			check(p.x <= bend.x + 0.46, "level landing overhangs descending stairs")
			if p.is_equal_approx(bend + Vector3(2, 0, -4).normalized()):
				outer = true
	check(outer, "outside of turn is open")
	var found := false
	var stone := MeshKit.vertices_of(mesh, "limestone")
	for i in range(0, stone.size(), 3):
		var a := stone[i]
		var b := stone[i+1]
		var c := stone[i+2]
		var mid := (a + b + c) / 3.0
		if mid.z < -0.9 and mid.x > 3.0 and mid.x < 3.4:
			# MeshKit reverses winding when writing the surface.
			var normal := (c - a).cross(b - a).normalized()
			if absf(normal.z) > 0.9:
				check(normal.z < 0, "back-facing kerb at bend")
				found = true
	check(found, "missing kerb at bend")


func test_paving_uses_one_projection_across_bends_and_steps() -> void:
	var kit := MeshKit.new()
	Arch.path(kit, [Vector3(10, 4, 1), Vector3(12, 4.1, 2), Vector3(15, 5, 2)], 1.0)
	var mesh := kit.commit()
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i).resource_name != "paving":
			continue
		var data := mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
		for j in vertices.size():
			var p := vertices[j]
			if uv[j].distance_to(Vector2(p.x, p.z)) > 0.001:
				check(false, "paving texture jumps at %s" % p)
				return
		return
	check(false, "no paving")


func test_stoa_walls_reach_the_roof() -> void:
	var kit := MeshKit.new()
	var cols := Arch.stoa(kit, Transform3D.IDENTITY, 20.0, 5.5, 6, 3.6)
	var mesh := kit.commit()
	var ridge := -INF
	for p: Vector3 in MeshKit.vertices_of(mesh, "wood"):
		if is_equal_approx(p.z, -5.5):
			ridge = maxf(ridge, p.y)
	check(ridge > 5.8, "missing roof bed")
	var back := -INF
	var sides := [false, false]
	for p: Vector3 in MeshKit.vertices_of(mesh, "plaster"):
		if absf(p.x) < 9.0 and is_equal_approx(p.z, -4.9):
			back = maxf(back, p.y)
		if is_equal_approx(absf(p.x), 9.4) and p.z < -4.8 and p.y > ridge - 0.15:
			sides[0 if p.x < 0 else 1] = true
	check(back >= ridge - 0.15, "daylight above the rear wall")
	check(sides[0] and sides[1], "the inner gables do not meet the roof")
	var cap := Props.build("column_doric").commit().get_aabb().end.y
	var beam := INF
	for p: Vector3 in MeshKit.vertices_of(mesh, "limestone"):
		if p.z > 0.3 and p.y > 3.0:
			beam = minf(beam, p.y)
	check(is_equal_approx(cols[0].y + cap, beam), "architrave must sit on the capitals")


func _faces_outward(mesh: ArrayMesh, center: Vector3, label: String) -> void:
	var bad := 0
	var count := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 3):
			# Godot front faces are clockwise: normal = (c - a) x (b - a)
			var n := (v[i + 2] - v[i]).cross(v[i + 1] - v[i])
			var mid := (v[i] + v[i + 1] + v[i + 2]) / 3.0
			count += 1
			if n.dot(mid - center) <= 0.0:
				bad += 1
	check(count > 0, label + ": no triangles")
	check(bad == 0, "%s: %d of %d triangles face inward" % [label, bad, count])


func test_boot_stater_faces_outward() -> void:
	var boot := preload("res://scripts/core/boot.gd")
	var mesh := boot.stater()
	_faces_outward(mesh, Vector3.ZERO, "boot stater")
	check(mesh.get_surface_count() == 2, "missing die or edge")
	check(mesh.get_aabb().size.z > 0.1, "the coin disappears edge on")
	check(not boot.automated([]), "a normal start bypasses the stater")
	for flag: String in ["--walkthrough", "--qa=expedition", "--shots", "--clip=hill", "--benchmark", "--trailer"]:
		check(boot.automated([flag]), "the stater delays " + flag)


func test_box_faces_outward() -> void:
	var kit := MeshKit.new()
	kit.box("limestone", Vector3(1, 2, 3), Vector3(2, 4, 6), [])
	_faces_outward(kit.commit(), Vector3(1, 2, 3), "box")


func test_tessellated_box_faces_outward() -> void:
	var kit := MeshKit.new()
	kit.box("limestone", Vector3.ZERO, Vector3(20, 9, 13), [])
	var mesh := kit.commit()
	_faces_outward(mesh, Vector3.ZERO, "big box")
	check(mesh.surface_get_array_len(0) > 36, "big box was not tessellated")


func test_frustum_faces_outward() -> void:
	# narrow at the bottom, wide at the top (a torso) and the other way (a hem)
	for sizes: Array in [[Vector2(0.3, 0.2), Vector2(0.45, 0.25)], [Vector2(0.5, 0.4), Vector2(0.3, 0.2)]]:
		var kit := MeshKit.new()
		kit.frustum("chiton", Vector3(1, 0, -2), sizes[0], sizes[1], 0.6, [], 3)
		var mesh := kit.commit()
		_faces_outward(mesh, Vector3(1, 0.3, -2), "frustum %s" % [sizes])
		# six faces, the four sides in three fold strips each: 2 + 4 * 3 quads
		check(mesh.surface_get_array_len(0) == (2 + 4 * 3) * 6, "frustum: %d vertices" % mesh.surface_get_array_len(0))
		var shades := {}
		for c: Color in mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
			shades[snappedf(c.r, 0.01)] = true
		check(shades.size() >= 2, "frustum: the folds are not shaded")


func test_lathe_faces_outward() -> void:
	var kit := MeshKit.new()
	kit.lathe("clay", PackedVector2Array([Vector2(0.2, 0), Vector2(0.5, 0.5), Vector2(0.3, 1.0)]), 8,
			Vector3.ZERO, 1.0, true, "", true)
	_faces_outward(kit.commit(), Vector3(0, 0.5, 0), "lathe")


func test_blob_faces_outward() -> void:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	kit.blob("rock", Vector3(3, 1, 2), Vector3.ONE, 0.2, rng)
	_faces_outward(kit.commit(), Vector3(3, 1, 2), "blob")


func test_lantern_frame_reaches_its_hook() -> void:
	var kit := MeshKit.new()
	kit.xform.origin = Vector3(2, 1, -3)
	var at := kit.xform
	Props.lantern_frame(kit, "bronze", 0.18, 0.2, 0.26)
	var bounds := kit.commit().get_aabb()
	check(kit.xform == at, "the frame displaced the panes")
	check(bounds.position.y < at.origin.y - 0.1, "the foot stops above the pane bottom")
	check(bounds.end.y >= at.origin.y + 0.26, "the lantern hangs in mid-air")
	check(bounds.size.x > 0.18 and bounds.size.z > 0.18, "the panes protrude through the frame")


func test_all_props_build() -> void:
	for name: String in Props.MODELS + Props.EXTRA:
		var kit := Props.build(name)
		check(not kit.is_empty(), "prop %s is empty" % name)


## The plank hull must be closed: every edge is shared by two triangles,
## except along the open top (the sheer). Open ends showed as a slit.
func test_hull_is_closed_below_the_sheer() -> void:
	var kit := MeshKit.new()
	var sec := Props.hull(kit, 16.0, 2.4, 1.3, 0.9, 1.3, 13, "dark", "hull")
	check(is_zero_approx(sec[0][1]) and is_zero_approx(sec[-1][1]), "hull ends must close to zero beam")
	var key := func(v: Vector3) -> String:
		var u := v + Vector3.ZERO  # -0.0 -> 0.0
		return "%.4f,%.4f,%.4f" % [u.x, u.y, u.z]
	var sheer := {}
	for a: Array in sec:
		for s: float in [1.0, -1.0]:
			sheer[key.call(Vector3(a[0], a[3], a[1] * s))] = true
	var edges := {}
	var mesh := kit.commit()
	var outward := 0
	var total := 0
	for si in mesh.get_surface_count():
		var v: PackedVector3Array = mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 3):
			var n := (v[i + 2] - v[i]).cross(v[i + 1] - v[i])
			var mid := (v[i] + v[i + 1] + v[i + 2]) / 3.0
			total += 1
			outward += int(n.dot(mid - Vector3(mid.x, 6.0, 0.0)) > 0.0)
			for e in [[v[i], v[i + 1]], [v[i + 1], v[i + 2]], [v[i + 2], v[i]]]:
				var ka: String = key.call(e[0])
				var kb: String = key.call(e[1])
				var k := ka + "|" + kb if ka < kb else kb + "|" + ka
				edges[k] = edges.get(k, 0) + 1
	check(outward == total, "hull: %d of %d triangles face inward" % [total - outward, total])
	var open := 0
	for k: String in edges:
		if edges[k] == 1:
			var ends := k.split("|")
			if not (sheer.has(ends[0]) and sheer.has(ends[1])):
				open += 1
	check(open == 0, "hull has %d open edges below the sheer" % open)


func test_beached_boat_is_unloaded_before_repair() -> void:
	var landed := Props.build("boat").commit()
	var repair := MeshKit.new()
	Props.boat(repair, Props.BoatUse.REPAIR)
	var empty := repair.commit()
	for mat: String in ["fish", "net"]:
		check(not MeshKit.vertices_of(landed, mat).is_empty(), "missing gear " + mat)
		check(MeshKit.vertices_of(empty, mat).is_empty(), "loose gear under upturned boat")
	check(empty.get_aabb().position.y < -0.06, "no repair on exposed keel")


func test_coastal_rock_faces_out_and_keeps_its_foot_and_peak() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 923
	for i in 16:
		var kit := MeshKit.new()
		var radius := Vector3(1.6, 2.8, 1.3)
		CoastRock.build(kit, Vector3.ZERO, radius, rng, i == 0)
		var mesh := kit.commit()
		var bounds := mesh.get_aabb()
		check(is_equal_approx(bounds.end.y, radius.y) and is_equal_approx(bounds.position.y, -radius.y), "short rock")
		var points := MeshKit.vertices_of(mesh, CoastRock.MAT)
		check(points.size() >= 3 * CoastRock.SIDES * 7, "missing rock faces")
		for n in range(0, points.size(), 3):
			var a := points[n]
			var b := points[n + 1]
			var c := points[n + 2]
			var normal := (c - a).cross(b - a)
			if normal.dot(a) <= 0.0:
				check(false, "inverted coastal rock face")
				return


func test_feathers_and_bill_face_outwards() -> void:
	for feather: bool in [false, true]:
		var k := MeshKit.new()
		var centre := Vector3(0.1, 0.2, 0.3)
		if feather:
			Plumage.oval(k, Color.WHITE, centre, Vector3(0.02, 0.04, 0.09), 0.3)
		else:
			var d := Vector3(0, 0.03, -0.1)
			Plumage.shaft(k, Color.WHITE, centre - d, centre + d, 0.03, 0.006, 0.4)
		var pts := MeshKit.vertices_of(k.commit(), "hen_white")
		check(pts.size() >= 72, "missing feather faces")
		for i in range(0, pts.size(), 3):
			var normal := (pts[i+2] - pts[i]).cross(pts[i+1] - pts[i])
			if normal.dot(pts[i] - centre) <= 0.0:
				check(false, "back-facing feather")
				return


func test_roof_caps_face_out_and_meet_the_tiles() -> void:
	var k := MeshKit.new()
	Arch._ridge(k, 3.4, 1.32)
	var caps := MeshKit.vertices_of(k.commit(), "clay")
	check(caps.size() > 0, "missing ridge")
	for i in range(0, caps.size(), 3):
		var p := caps[i]
		var normal := (caps[i+2] - p).cross(caps[i+1] - p).normalized()
		if absf(normal.x) < 0.9:
			check(normal.y > 0.0, "inverted ridge")
		elif is_equal_approx(absf(p.x), 3.4):
			check(normal.x * p.x > 0, "inverted end cap")
	k = MeshKit.new()
	Arch._cover_ends(k, 6, 6, 1.32)
	var mesh := k.commit()
	var ends := MeshKit.vertices_of(mesh, "clay")
	check(ends.size() == MeshKit.tile_columns(6.8) * 18, "missing row ends")
	for i in range(0, ends.size(), 3):
		var p := ends[i]
		var normal := (ends[i+2] - p).cross(ends[i+1] - p)
		check(normal.y > 0, "upside-down tile end")
		check(absf(p.y - (1.32 - 0.44 * p.z)) < 0.06, "floating tile")


func test_tree_rings_face_out_and_leaves_have_area() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var rings := MeshKit.new()
	Props._tree_rings(rings, "tree_bark", [Vector3.ZERO, Vector3.UP, Vector3.UP * 2], [0.28, 0.21, 0.14], 5, rng)
	_faces_outward(rings.commit(), Vector3.UP, "olive trunk")
	var tree := Props.build("olive_tree").commit()
	check(not MeshKit.vertices_of(tree, "olive_spray").is_empty(), "missing outer leaves")
	var leaves := MeshKit.vertices_of(tree, "foliage")
	check(not leaves.is_empty(), "missing crown")
	for s in tree.get_surface_count():
		if tree.surface_get_material(s).resource_name != "foliage":
			continue
		var arrays := tree.surface_get_arrays(s)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for i in range(0, uv.size(), 3):
			var area := (leaves[i+1] - leaves[i]).cross(leaves[i+2] - leaves[i]).length()
			var mapped := absf((uv[i+1] - uv[i]).cross(uv[i+2] - uv[i]))
			if area <= 0.0 or absf(mapped - area) > 0.001:
				check(false, "stretched leaf texture")
				return
