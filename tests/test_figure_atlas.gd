extends "res://tests/test_case.gd"
## A figure's segments draw from one atlas sheet (MeshKit.atlas), so each is one
## surface, one draw call: the town has ~70 people and they were ~20 calls each.


## The layout MeshKit reads is the one gen_assets.py draws.
func test_the_layout_matches_the_sheet_drawn() -> void:
	var src := FileAccess.get_file_as_string("res://tools/gen_assets.py")
	var block := src.substr(src.find("ATLAS_TILES = {"))
	block = block.substr(0, block.find("}"))
	var rx := RegEx.create_from_string("\"(\\w+)\": \\((\\d+), (\\d+), (\\d+)\\)")
	var py := {}
	for m in rx.search_all(block):
		py[m.get_string(1)] = [int(m.get_string(2)), int(m.get_string(3)), int(m.get_string(4))]
	check(py.size() > 5, "read no layout from gen_assets.py")
	check(py == MeshKit.ATLAS_TILES, "MeshKit.ATLAS_TILES %s, gen_assets %s" % [MeshKit.ATLAS_TILES, py])


## Tiles lie on the sheet and do not overlap, and each holds its texture: one
## repeat scaled to the tile, so a UV of 1 is still one repeat.
func test_each_tile_holds_its_texture() -> void:
	var sheet := (load("res://assets/textures/figure_atlas.png") as Texture2D).get_image()
	check(sheet.get_width() == int(MeshKit.ATLAS_SIZE), "the sheet is %d px" % sheet.get_width())
	var rects := []
	for key: String in MeshKit.ATLAS_TILES:
		var t: Array = MeshKit.ATLAS_TILES[key]
		var r := Rect2i(t[0], t[1], t[2], t[2])
		check(Rect2i(0, 0, sheet.get_width(), sheet.get_height()).encloses(r), "%s falls off the sheet" % key)
		for o: Rect2i in rects:
			check(not o.intersects(r), "%s overlaps another tile" % key)
		rects.append(r)
		var img := (load("res://assets/textures/%s.png" % key) as Texture2D).get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(t[2], t[2], Image.INTERPOLATE_NEAREST)
		var bad := 0
		for y in t[2]:
			for x in t[2]:
				if not sheet.get_pixel(t[0] + x, t[1] + y).is_equal_approx(img.get_pixel(x, y)):
					bad += 1
		check(bad == 0, "%s: %d pixels differ from its texture" % [key, bad])


## A person in a chiton: every segment one surface, on the atlas. Anyone else:
## one atlas surface at most, and of their own only what the sheet lacks (cloth).
func test_a_segment_is_one_surface() -> void:
	for key: String in Figure.LOOKS:
		var root := Node3D.new()
		var joints := Figure.build(root, "chiton", Figure.look_for(key), hash(key))
		for name: String in Figure.RIG:
			for mi: MeshInstance3D in (joints[name] as Node3D).find_children("*", "MeshInstance3D", false, false):
				var on_atlas := 0
				for s in mi.mesh.get_surface_count():
					var m := mi.mesh.surface_get_material(s).resource_name
					if m == MeshKit.ATLAS:
						on_atlas += 1
					else:
						check(MeshKit.atlas_entry(m).is_empty(), "%s's %s draws %s off the atlas" % [key, name, m])
				check(on_atlas <= 1, "%s's %s has %d atlas surfaces" % [key, name, on_atlas])
				if key in ["potter", "turner"]:
					check(mi.mesh.get_surface_count() == 1, "%s's %s is %d surfaces" % [key, name, mi.mesh.get_surface_count()])
		root.free()


## The material's tint and uv_scale go into the vertex: a red chiton stays red
## and skin keeps its finer grain, though both draw with the plain sheet.
func test_tint_and_scale_are_baked() -> void:
	var kit := MeshKit.new()
	kit.atlas = true
	kit.tri("chiton_red", Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector2.ZERO, Vector2(1, 0), Vector2(0, 1))
	kit.tri("skin", Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector2.ZERO, Vector2(1, 0), Vector2(0, 1))
	var mesh := kit.commit()
	check(mesh.get_surface_count() == 1, "two atlas materials made %d surfaces" % mesh.get_surface_count())
	var a := mesh.surface_get_arrays(0)
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var red := ((Mats.get_mat("chiton_red") as ShaderMaterial).get_shader_parameter("tint") as Color).srgb_to_linear()
	check(absf(col[0].r - red.r) < 0.01 and absf(col[0].b - red.b) < 0.01, "red chiton's vertex colour %s, tint %s" % [col[0], red])
	var sc: Vector2 = (Mats.get_mat("skin") as ShaderMaterial).get_shader_parameter("uv_scale")
	var top := 0.0
	for i in range(3, 6):
		top = maxf(top, uv[i].x)
	check(is_equal_approx(top, sc.x), "skin's UV reaches %.2f, its uv_scale is %.2f" % [top, sc.x])
	check(MeshKit.materials_of(mesh) == PackedStringArray(["chiton_red", "skin"]),
		"the atlas reads back as %s" % [MeshKit.materials_of(mesh)])
	check(MeshKit.vertices_of(mesh, "skin").size() == 3, "skin's triangle is not found on the atlas")
	# and without the flag nothing changes
	var plain := MeshKit.new()
	plain.tri("chiton_red", Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector2.ZERO, Vector2(1, 0), Vector2(0, 1))
	check(plain.commit().surface_get_material(0).resource_name == "chiton_red", "a kit without the atlas used it")


## What is not on the sheet keeps its own surface: a ghost's robe, cloth.
func test_others_keep_their_material() -> void:
	check(MeshKit.atlas_entry("cloth").is_empty(), "cloth is on the atlas but not on the sheet")
	check(MeshKit.atlas_entry("robe").is_empty(), "the ghost robe went onto the lit atlas")
	check(MeshKit.atlas_entry("roof").is_empty(), "roof tiles went onto the figure atlas")
