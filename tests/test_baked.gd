extends "res://tests/test_case.gd"
## Baked geometry (Baked): a node saved by the bake and read back is the node
## the code builds - the same meshes, materials, collision and metas - and
## reading it is faster than building it, or the bake is not worth having.
## Outside an export nothing is read unless a test asks (force_read).

const OUT := "user://test_baked/"
const NODES := {
	"terrain": "res://scripts/world/terrain.gd",
	"flora": "res://scripts/world/flora.gd",
	"steppe": "res://scripts/world/steppe.gd",
}


func _add(script: String) -> Node3D:
	var n: Node3D = (load(script) as GDScript).new()
	Engine.get_main_loop().root.add_child(n)
	return n


## Everything that matters about a built node, as text: names, transforms,
## meshes (surface counts, vertex counts, materials, aabb), shapes, metas,
## shadow and range settings.
static func describe(n: Node, depth := 0) -> String:
	# names the engine made up ("@Node3D@5", and the script's own root) differ run to run
	var name := "@" if depth == 0 or String(n.name).begins_with("@") else String(n.name)
	var s := "%s%s:%s" % ["  ".repeat(depth), name, n.get_class()]
	if n is Node3D:
		s += " %s" % (n as Node3D).transform
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		s += " shadow=%d range=%s" % [g.cast_shadow, g.visibility_range_end]
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var m := (n as MeshInstance3D).mesh
		s += " aabb=%s" % m.get_aabb()
		for i in m.get_surface_count():
			var mat := m.surface_get_material(i)
			s += " [%d %s]" % [m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX].size(), mat.resource_path if mat else "-"]
	if n is CollisionShape3D and (n as CollisionShape3D).shape is ConcavePolygonShape3D:
		s += " faces=%d" % ((n as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces().size()
	for k: StringName in n.get_meta_list():
		s += " %s=%s" % [k, n.get_meta(k)]
	for c: Node in n.get_children():
		s += "\n" + describe(c, depth + 1)
	return s


func test_a_bake_reads_back_as_built() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for key: String in NODES:
		var t0 := Time.get_ticks_usec()
		var built := _add(NODES[key])
		var build_us := Time.get_ticks_usec() - t0
		var want := describe(built)
		built.free()

		Baked.record_to = OUT
		_add(NODES[key]).free()
		Baked.record_to = ""
		check(FileAccess.file_exists(Baked.path_of(OUT, key)), "%s was not baked" % key)

		Baked.force_read = OUT
		t0 = Time.get_ticks_usec()
		var read := _add(NODES[key])
		var read_us := Time.get_ticks_usec() - t0
		Baked.force_read = ""
		var got := describe(read)
		read.free()
		check(got == want, "%s reads back otherwise than it is built: %s" % [key, first_difference(got, want)])
		print("  baked %s: built in %d ms, read in %d ms" % [key, build_us / 1000, read_us / 1000])
		check(read_us < build_us, "%s reads slower (%d ms) than it builds (%d ms)" % [key, read_us / 1000, build_us / 1000])


static func first_difference(got: String, want: String) -> String:
	var a := got.split("\n")
	var b := want.split("\n")
	for i in maxi(a.size(), b.size()):
		var x := a[i] if i < a.size() else "(none)"
		var y := b[i] if i < b.size() else "(none)"
		if x != y:
			return "read: %s | built: %s" % [x.left(300), y.left(300)]
	return "(same)"


## In the editor, tests and the walkthrough a stale file must never stand in
## for the code: without force_read and outside an export, it is built.
func test_outside_an_export_it_is_built() -> void:
	check(not OS.has_feature("template"), "tests run in an exported build")
	var calls := [0]
	var build := func() -> Node:
		calls[0] += 1
		var r := Node3D.new()
		r.add_child(Node3D.new())
		return r
	var host := Node3D.new()
	Baked.into(host, "terrain", build)
	check(calls[0] == 1 and host.get_child_count() == 1, "a node was read from a bake outside an export")
	host.free()
