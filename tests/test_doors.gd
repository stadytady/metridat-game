extends "res://tests/test_case.gd"
## The doors of the town: three leaves (planks with straps, a raised frame with
## panels, two halves with a cover batten) and three bronze handles (a ring, a
## knob, a pull bar) - nine sorts of door, one of each from the house's own seed.

const LEAVES := ["plank", "panel", "double"]
const HANDLES := ["ring", "knob", "bar"]


static func _tris(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var idx: int = mesh.surface_get_array_index_len(s)
		n += (idx if idx > 0 else mesh.surface_get_array_len(s)) / 3
	return n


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
		check(a.leaf in Arch.DOOR_LEAVES and a.handle in Arch.DOOR_HANDLES, "unknown door %s" % a)
		seen[String(a.leaf) + "/" + String(a.handle)] = true
	check(seen.size() == 9, "the seeds cover only %d of the nine doors" % seen.size())


## Each door is drawn as its leaf says: a painted plank face (or two halves of
## one) on the boards, a plain wood face under the frame on a panelled door.
func test_the_leaf_is_drawn_as_its_kind_says() -> void:
	for leaf: String in LEAVES:
		var mesh: ArrayMesh = _house({"leaf": leaf, "handle": "ring"}).main
		var has_board := MeshKit.materials_of(mesh).find("door") != -1
		check(has_board == (leaf != "panel"), "the %s leaf has the wrong face" % leaf)
		check(MeshKit.vertices_of(mesh, "wood").size() > 0, "the %s leaf has no wood on it" % leaf)


## Every handle is bronze, it sits on the face of its door, and no two of the
## nine doors carry the same bronze: nine sorts of door, nine distinct pieces.
func test_every_door_has_bronze_on_its_face_and_a_shape_of_its_own() -> void:
	var bronze_of := {}
	for leaf: String in LEAVES:
		for handle: String in HANDLES:
			var mesh: ArrayMesh = _house({"leaf": leaf, "handle": handle}).main
			var bronze: PackedVector3Array = MeshKit.vertices_of(mesh, "bronze")
			check(bronze.size() > 0, "a %s/%s door has no bronze on it" % [leaf, handle])
			var on_face := 0
			var off := Vector3.ZERO
			for v: Vector3 in bronze:
				if absf(v.x) <= 0.55 and v.y >= 0.25 and v.y <= 1.9 and v.z >= -0.05 and v.z <= 0.3:
					on_face += 1
				elif off == Vector3.ZERO:
					off = v
			check(on_face == bronze.size(), "a %s/%s door has bronze off its face at %s" % [leaf, handle, off])
			bronze_of[leaf + "/" + handle] = bronze
	var names: Array = bronze_of.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			check(bronze_of[names[i]] != bronze_of[names[j]],
					"the %s and %s doors are hung with the same bronze" % [names[i], names[j]])


## The relief goes to its own kit for Backdrop: bronze and straps three
## centimetres proud cast no shadow anyone sees, and the shadow pass would draw
## every one of their triangles again. Only the face of the leaf stays behind.
func test_door_relief_leaves_the_shadow_casting_mesh() -> void:
	var both := MeshKit.new()
	Arch._leaf(both, both, "double", "ring", 1.0, 1.95)
	var main := MeshKit.new()
	var relief := MeshKit.new()
	Arch._leaf(main, relief, "double", "ring", 1.0, 1.95)
	var m_both: ArrayMesh = both.commit()
	var m_main: ArrayMesh = main.commit()
	var m_relief: ArrayMesh = relief.commit()
	check(MeshKit.materials_of(m_main).find("bronze") == -1, "bronze stayed in the shadow-casting mesh")
	check(MeshKit.materials_of(m_main).find("wood") == -1, "straps and frames stayed in the shadow-casting mesh")
	check(MeshKit.materials_of(m_relief).find("bronze") != -1, "the relief kit has no bronze in it")
	check(_tris(m_main) + _tris(m_relief) == _tris(m_both), "splitting the relief lost or added triangles")
	check(_tris(m_main) == 6, "the shadow-casting leaf is %d triangles, not the two faces of it" % _tris(m_main))
	check(_tris(m_relief) > _tris(m_main), "the relief is no more than the face it lies on")


## A different door does not move the house: plaster and stone come out the same.
func test_the_style_does_not_move_the_house() -> void:
	var a: ArrayMesh = _house({"leaf": "plank", "handle": "ring"}).main
	var b: ArrayMesh = _house({"leaf": "double", "handle": "bar"}).main
	for mat: String in ["plaster", "limestone"]:
		check(MeshKit.vertices_of(a, mat) == MeshKit.vertices_of(b, mat), "the %s walls moved with the door" % mat)
