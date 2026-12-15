extends "res://tests/test_case.gd"
## The doors of the town: three leaves (planks with straps, a raised frame with
## panels, two halves with a cover batten), three handles (a ring, a knob, a pull
## bar) and two metals - nine sorts of door, one of each from the house's own
## seed. Iron and wood are what a lane was hung with; bronze is the rarity.

const LEAVES := ["plank", "panel", "double"]
const HANDLES := ["ring", "knob", "bar"]


static func _tris(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var idx: int = mesh.surface_get_array_index_len(s)
		n += (idx if idx > 0 else mesh.surface_get_array_len(s)) / 3
	return n


static func _style(leaf: String, handle: String, metal: String = "iron") -> Dictionary:
	return {"leaf": leaf, "handle": handle, "metal": metal}


## The vertices of the metal fittings of a door of the given metal: iron is the
## rock texture tinted cold, bronze is the bronze texture.
static func _metal_vertices(mesh: Mesh, metal: String) -> PackedVector3Array:
	return MeshKit.vertices_of(mesh, Arch.door_metal_mat(metal))


## A house built with one style forced on it, with the relief either in the
## house's own kit or in a kit of its own, the way Backdrop builds them.
func _house(style: Dictionary, split: bool = false) -> Dictionary:
	var kit := MeshKit.new()
	var rk := MeshKit.new() if split else kit
	var opts := {"door": true, "door_x": 0.0, "windows": 0, "roof": "flat", "drop": 1.0,
			"style": style, "seed": 1}
	if split:
		opts["relief"] = rk
	Arch.house(kit, Transform3D.IDENTITY, 3.0, 3.0, 3.0, opts)
	return {"main": kit.commit(), "relief": rk.commit()}


## Every one of the nine sorts stands somewhere in the town's own plan.
func test_nine_sorts_of_door_stand_in_the_town() -> void:
	var seen := {}
	for hs: Dictionary in load("res://scripts/world/backdrop.gd").plan():
		var st: Dictionary = Arch.door_style(int(hs.opts.get("seed", 0)))
		seen[String(st.leaf) + "/" + String(st.handle)] = true
	check(seen.size() == 9, "the town shows %d sorts of door, not nine" % seen.size())


## The style is drawn from the seed and from nothing else, and the seeds deal
## all nine combinations out between them.
func test_a_door_style_comes_from_the_seed_alone() -> void:
	var seen := {}
	for s in 200:
		var a: Dictionary = Arch.door_style(s)
		var b: Dictionary = Arch.door_style(s)
		check(a == b, "seed %d gave two different doors" % s)
		check(a.leaf in Arch.DOOR_LEAVES and a.handle in Arch.DOOR_HANDLES and a.metal in Arch.DOOR_METALS,
				"unknown door %s" % a)
		seen[String(a.leaf) + "/" + String(a.handle)] = true
	check(seen.size() == 9, "the seeds cover only %d of the nine doors" % seen.size())


## Bronze is the exception: in the town's own plan only a handful of the doors
## are hung with it (about one in twelve), the rest are iron and wood.
func test_bronze_is_rare_in_the_town() -> void:
	var doors := 0
	var bronze := 0
	for hs: Dictionary in load("res://scripts/world/backdrop.gd").plan():
		if not hs.opts.get("door", true):
			continue
		doors += 1
		if Arch.door_style(int(hs.opts.get("seed", 0))).metal == "bronze":
			bronze += 1
	check(doors > 50, "the plan has only %d doors" % doors)
	check(bronze >= 1, "not one door in the town is hung with bronze")
	check(float(bronze) / float(doors) <= 0.15, "%d of %d doors are bronze - not a rarity" % [bronze, doors])
	var sample := 0
	var bronze_sample := 0
	for s in 1000:
		sample += 1
		if Arch.door_style(s).metal == "bronze":
			bronze_sample += 1
	var share := float(bronze_sample) / float(sample)
	check(share >= 0.04 and share <= 0.15, "bronze is %.1f%% of the doors, wanted about 8%%" % (share * 100.0))


## Each door is drawn as its leaf says: a painted plank face (or two halves of
## one) on the boards, a plain wood face under the frame on a panelled door.
func test_the_leaf_is_drawn_as_its_kind_says() -> void:
	for leaf: String in LEAVES:
		var mesh: ArrayMesh = _house(_style(leaf, "ring")).main
		var has_board := MeshKit.materials_of(mesh).find("door") != -1
		check(has_board == (leaf != "panel"), "the %s leaf has the wrong face" % leaf)
		check(MeshKit.vertices_of(mesh, "wood").size() > 0, "the %s leaf has no wood on it" % leaf)


## Every door is hung with metal on its face, and no two of the nine carry the
## same fittings - metal and wood together: nine sorts of door, nine distinct
## pieces of work.
func test_every_door_has_metal_on_its_face_and_a_shape_of_its_own() -> void:
	var fittings := {}
	for leaf: String in LEAVES:
		for handle: String in HANDLES:
			var mesh: ArrayMesh = _house(_style(leaf, handle)).main
			var metal: PackedVector3Array = _metal_vertices(mesh, "iron")
			check(metal.size() > 0, "a %s/%s door has no metal on it" % [leaf, handle])
			var on_face := 0
			var off := Vector3.ZERO
			for v: Vector3 in metal:
				if absf(v.x) <= 0.55 and v.y >= 0.25 and v.y <= 1.9 and v.z >= -0.05 and v.z <= 0.3:
					on_face += 1
				elif off == Vector3.ZERO:
					off = v
			check(on_face == metal.size(), "a %s/%s door has metal off its face at %s" % [leaf, handle, off])
			var relief: ArrayMesh = _house(_style(leaf, handle), true).relief
			var all := PackedVector3Array()
			all.append_array(_metal_vertices(relief, "iron"))
			all.append_array(MeshKit.vertices_of(relief, "wood"))
			all.append_array(MeshKit.vertices_of(relief, "bone"))
			fittings[leaf + "/" + handle] = all
	var names: Array = fittings.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			check(fittings[names[i]] != fittings[names[j]],
					"the %s and %s doors carry the same fittings" % [names[i], names[j]])


## A wooden knob or pull bar turns into bronze on the rare bronze door, and on
## the doors of the lanes the same handle is wood: the count of metal vertices
## is higher on the bronze one because the handle itself is metal there.
func test_a_wooden_handle_turns_to_bronze_on_the_bronze_door() -> void:
	for handle: String in ["knob", "bar"]:
		var iron_mesh: ArrayMesh = _house(_style("plank", handle, "iron")).main
		var bronze_mesh: ArrayMesh = _house(_style("plank", handle, "bronze")).main
		var iron_metal := _metal_vertices(iron_mesh, "iron").size()
		var bronze_metal := _metal_vertices(bronze_mesh, "bronze").size()
		check(bronze_metal > iron_metal, "the %s is not made bronze on the bronze door" % handle)
		check(iron_metal > 0, "the %s door has no iron on it at all" % handle)
		check(_metal_vertices(iron_mesh, "bronze").size() == 0, "iron door of %s carries bronze" % handle)


## The relief goes to its own kit for Backdrop: metal and straps three
## centimetres proud cast no shadow anyone sees, and the shadow pass would draw
## every one of their triangles again. Only the face of the leaf stays behind.
func test_door_relief_leaves_the_shadow_casting_mesh() -> void:
	var both := MeshKit.new()
	Arch._leaf(both, both, "double", "ring", "iron", 1.0, 1.95)
	var main := MeshKit.new()
	var relief := MeshKit.new()
	Arch._leaf(main, relief, "double", "ring", "iron", 1.0, 1.95)
	var m_both: ArrayMesh = both.commit()
	var m_main: ArrayMesh = main.commit()
	var m_relief: ArrayMesh = relief.commit()
	check(MeshKit.materials_of(m_main).find("rock") == -1, "metal stayed in the shadow-casting mesh")
	check(MeshKit.materials_of(m_main).find("bronze") == -1, "bronze stayed in the shadow-casting mesh")
	check(MeshKit.materials_of(m_main).find("wood") == -1, "straps and frames stayed in the shadow-casting mesh")
	check(MeshKit.materials_of(m_relief).find("rock") != -1, "the relief kit has no metal in it")
	check(_tris(m_main) + _tris(m_relief) == _tris(m_both), "splitting the relief lost or added triangles")
	check(_tris(m_main) == 6, "the shadow-casting leaf is %d triangles, not the two faces of it" % _tris(m_main))
	check(_tris(m_relief) > _tris(m_main), "the relief is no more than the face it lies on")


## A different door does not move the house: plaster and stone come out the same.
func test_the_style_does_not_move_the_house() -> void:
	var a: ArrayMesh = _house(_style("plank", "ring")).main
	var b: ArrayMesh = _house(_style("double", "bar", "bronze")).main
	for mat: String in ["plaster", "limestone"]:
		check(MeshKit.vertices_of(a, mat) == MeshKit.vertices_of(b, mat), "the %s walls moved with the door" % mat)
