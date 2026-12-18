extends "res://tests/test_case.gd"
## The steppe in the wind and the far horizon west of the hill: the grass shader
## blows the town's one wind; blades are rooted at uv.y 1 and tipped at 0, so
## their tops move and their roots stay; the wind is stronger in a storm and
## never so strong the tips go through the ground; the ridges stand one behind
## another, paler further off, west of the town, facing the hill.

const F := preload("res://scripts/world/flora.gd")
const H := preload("res://scripts/world/horizon.gd")
const W := preload("res://scripts/world/weather.gd")


func test_field_keeps_its_pattern_across_cells() -> void:
	var steppe := preload("res://scripts/world/steppe.gd").new()
	steppe._field()
	var mesh: Mesh = steppe.get_node("Field/Mesh").mesh
	var data := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	check(vertices.size() > 12, "empty field")
	for i in vertices.size():
		var p := vertices[i]
		if uv[i].distance_to(Vector2(p.x, p.z)) > 0.001:
			check(false, "straw pattern restarts at %s" % p)
			break
	steppe.free()


func test_the_grass_blows_the_town_wind() -> void:
	var text := FileAccess.get_file_as_string("res://assets/shaders/psx_sway.gdshader")
	var re := RegEx.create_from_string("const vec2 WIND = vec2\\(([-0-9.]+), ([-0-9.]+)\\)")
	var m := re.search(text)
	check(m != null, "no WIND in psx_sway")
	if m != null:
		var w := Vector2(float(m.get_string(1)), float(m.get_string(2)))
		check(w.is_equal_approx(Sea.ONSHORE.normalized()), "the grass blows %s, the town wind is %s" % [w, Sea.ONSHORE])
	for name: String in ["steppe_sway", "steppe_field"]:
		var mat: ShaderMaterial = load("res://assets/materials/%s.tres" % name)
		check(mat.shader.resource_path.ends_with("psx_sway.gdshader"), "%s is not on the wind shader" % name)
	var field: ShaderMaterial = load("res://assets/materials/steppe_field.tres")
	check(not field.get_shader_parameter("rooted"), "the flat straw sheet would lift off the ground")


## Roots at uv.y 1 (they stay put), tips at 0 (they move most).
func _rooted(kit: MeshKit, label: String) -> void:
	var mesh := kit.commit()
	var top := -INF
	var top_uv := 1.0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for i in v.size():
			if v[i].y < 0.001:
				check(is_equal_approx(uv[i].y, 1.0), "%s: a root moves (uv.y %.2f)" % [label, uv[i].y])
			if v[i].y > top:
				top = v[i].y
				top_uv = uv[i].y
	check(top > 0.1 and is_equal_approx(top_uv, 0.0), "%s: the top does not move most (uv.y %.2f)" % [label, top_uv])


func test_blades_are_rooted() -> void:
	var k := MeshKit.new()
	Props.tuft(k, Vector3.ZERO, 0.5, 0.3, 1.0, "steppe_sway")
	_rooted(k, "a tuft")
	var s := MeshKit.new()
	F.stipa(s, Vector3.ZERO, 1.0, 0.7)
	_rooted(s, "feather grass")


func test_the_wind_rises_with_the_weather() -> void:
	var fair := W.grass_wind(Vector2.ZERO, 0.5)
	var shower := W.grass_wind(Vector2(1.0, 0.0), 0.5)
	var storm := W.grass_wind(Vector2(1.0, 1.0), 0.5)
	check(fair > 0.8 and fair < 1.2, "a fair day blows %.2f" % fair)
	check(shower > fair and storm > fair * 1.6, "the weather does not stir the grass: %.2f, %.2f, %.2f" % [fair, shower, storm])
	check(W.grass_wind(Vector2(1.0, 1.0), 1.0) <= 3.0, "the storm lays the grass through the ground")
	check(W.grass_wind(Vector2.ZERO, 1.0) > W.grass_wind(Vector2.ZERO, 0.0), "a gust does not blow harder")


func test_the_ridges_stand_one_behind_another() -> void:
	var eye := Vector3(Topo.HILL_CENTER.x - 7.0, Topo.HILL_PLATFORM_TOP + 1.6, Topo.HILL_CENTER.y)
	var prev_r := 0.0
	var prev_haze := 0.0
	var prev: PackedVector3Array
	for i in H.LAYERS.size():
		var l: Array = H.LAYERS[i]
		check(float(l[0]) > prev_r and float(l[3]) > prev_haze, "band %d is not further and paler than the one before" % i)
		check(float(l[0]) > 560.0, "band %d stands inside the fog" % i)
		prev_r = l[0]
		prev_haze = l[3]
		var c := H.crest(i)
		for p: Vector3 in c:
			# west of the town's west wall (Backdrop.WALL_X0), never over the town or the strait
			check(p.x < preload("res://scripts/world/backdrop.gd").WALL_X0 - 40.0, "band %d reaches round to the town (x %.0f)" % [i, p.x])
		# a quad faces the hill: its normal points back at the eye
		var a := c[0]
		var b := c[1]
		var n := (Vector3(a.x, H.FOOT, a.z) - Vector3(b.x, H.FOOT, b.z)).cross(a - Vector3(b.x, H.FOOT, b.z))
		check(n.dot(eye - a) > 0.0, "band %d turns its back on the hill" % i)
		if i > 0:
			var shows := 0
			for j in c.size():
				var far := atan2(c[j].y - eye.y, Vector2(c[j].x - eye.x, c[j].z - eye.z).length())
				var near := atan2(prev[j].y - eye.y, Vector2(prev[j].x - eye.x, prev[j].z - eye.z).length())
				if far > near:
					shows += 1
			check(shows > c.size() * 0.6, "band %d hides behind band %d (%d of %d)" % [i, i - 1, shows, c.size()])
		prev = c
