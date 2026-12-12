class_name Mats
extends RefCounted
## Shared material registry: assets/materials/<name>.tres, loaded once.

static var _cache := {}


static func get_mat(name: String) -> Material:
	var m: Material = _cache.get(name)
	if m == null:
		var path := "res://assets/materials/%s.tres" % name
		assert(ResourceLoader.exists(path), "missing material " + path)
		m = load(path)
		_cache[name] = m
	return m


## Sets a shader parameter on every material under `node` that uses the shader
## whose path ends with `shader`, giving each geometry its own copy of that
## material the first time (marked with the meta "own_<shader name>"), so one ship's
## furl or one figure's fade does not reach the others that share it.
## Not `instance uniform`: the web build's renderer (Compatibility) left those
## at 0, and a priest whose robe read fade 0 walked about without a body.
static func set_param(node: Node, shader: String, param: StringName, value: Variant) -> void:
	var list: Array[Node] = node.find_children("*", "GeometryInstance3D", true, false)
	if node is GeometryInstance3D:
		list.append(node)
	for g: GeometryInstance3D in list:
		for m: ShaderMaterial in _own(g, shader):
			m.set_shader_parameter(param, value)


## The value of a parameter on the first material of `g` using `shader` (tests).
static func param_of(g: GeometryInstance3D, shader: String, param: StringName) -> Variant:
	for m: ShaderMaterial in _own(g, shader):
		return m.get_shader_parameter(param)
	return null


static func _uses(m: Material, shader: String) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null \
			and (m as ShaderMaterial).shader.resource_path.ends_with(shader)


## This geometry's own copies of its materials that use `shader`.
static func _own(g: GeometryInstance3D, shader: String) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var mark := StringName("own_" + shader.get_file().get_basename())
	if _uses(g.material_override, shader):
		if not g.has_meta(mark):
			g.material_override = g.material_override.duplicate()
		out.append(g.material_override)
	elif g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
		var mi := g as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if not _uses(m, shader):
				continue
			if not g.has_meta(mark):
				m = m.duplicate()
				mi.set_surface_override_material(i, m)
			out.append(m)
	if not out.is_empty():
		# Keep overrides alive until the rendering instance has been released.
		g.set_meta(mark, out)
	return out


## Replaces materials of an imported model by name: a glTF material called
## "clay" becomes assets/materials/clay.tres (glTF cannot carry our shaders).
static func apply_to(node: Node) -> void:
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_material(i)
			if src == null:
				continue
			var key := material_key(src.resource_name)
			if key != "":
				mi.set_surface_override_material(i, get_mat(key))


## Which of our materials a model's surface means. The glTF export renames a
## material that clashes with a node ("cypress" became "cypress2"), so a
## trailing number is dropped when the name itself is not one of ours; without
## this the surface stayed the importer's plain white (the slope's cypresses).
static func material_key(name: String) -> String:
	var key := name.to_lower()
	if ResourceLoader.exists("res://assets/materials/%s.tres" % key):
		return key
	var bare := key.rstrip("0123456789").trim_suffix("_").trim_suffix(".")
	if bare != key and ResourceLoader.exists("res://assets/materials/%s.tres" % bare):
		return bare
	return ""


static func clear() -> void:
	_cache.clear()
