class_name MeshKit
extends RefCounted
## Low-poly mesh builder. Collects flat-shaded triangles per material and
## commits them into one ArrayMesh (one surface per material), so a whole
## district is a handful of draw calls. Also collects box colliders.
##
## Convention: polygons are passed counter-clockwise as seen from the front
## (right-hand normal points outward). Godot's front faces are clockwise, so
## triangles are emitted reversed.

## Current transform applied to every added vertex.
var xform := Transform3D.IDENTITY
## Vertex color multiplied into albedo (cheap baked shading).
var color := Color.WHITE
## Per-material tints on top of `color` (material name -> Color; alpha ignored):
## one person's skin, hair and dye shade without a material of their own.
var tints := {}
## Route materials drawn from one of ATLAS_TILES into the single `figure_atlas`
## surface (material tint baked into the vertex colour, uv_scale into the UV,
## the tile in CUSTOM0): a figure segment of skin, cloth, belt and face is one
## draw call instead of three or four.
var atlas := false

const ATLAS := "figure_atlas"
const ATLAS_SIZE := 128.0
## texture -> [x, y, size] in pixels; the same layout as ATLAS_TILES in
## tools/gen_assets.py, which draws the sheet (test_figure_atlas compares).
const ATLAS_TILES := {
	"chiton": [0, 0, 64],
	"skin": [64, 0, 32], "hair": [96, 0, 32],
	"fleece": [64, 32, 32], "basket": [96, 32, 32],
	"fur": [0, 64, 32], "white": [32, 64, 32], "face_bare": [64, 64, 32], "face_short": [96, 64, 32],
	"face_beard": [0, 96, 32], "face_woman": [32, 96, 32],
}
static var _atlas_of := {}
## Atlas materials in the order met: CUSTOM0.w holds the index, so a mesh still
## tells which material each triangle was (hem from belt, though both are white).
static var _atlas_names: Array[String] = []

var _tools := {}
var _colliders: Array = []


func _st(mat: String) -> SurfaceTool:
	var st: SurfaceTool = _tools.get(mat)
	if st == null:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if mat == ATLAS:
			st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
		_tools[mat] = st
	return st


## [tile (x, y, size in 0..1, material index), linear tint, uv_scale] for a psx_lit material
## whose texture is on the atlas; empty for any other.
static func atlas_entry(mat: String) -> Array:
	if _atlas_of.has(mat):
		return _atlas_of[mat]
	var e := []
	var m := Mats.get_mat(mat) as ShaderMaterial
	if m != null and m.shader != null and m.shader.resource_path.ends_with("psx_lit.gdshader"):
		var tex := m.get_shader_parameter("albedo_tex") as Texture2D
		var key := tex.resource_path.get_file().get_basename() if tex != null else ""
		if ATLAS_TILES.has(key):
			var t: Array = ATLAS_TILES[key]
			var tint: Color = m.get_shader_parameter("tint")
			var sc: Vector2 = m.get_shader_parameter("uv_scale")
			# the shader reads `tint` as source_color: sRGB, so linear it here
			e = [Color(t[0] / ATLAS_SIZE, t[1] / ATLAS_SIZE, t[2] / ATLAS_SIZE, _atlas_names.size()),
				tint.srgb_to_linear(), sc]
			_atlas_names.append(mat)
	_atlas_of[mat] = e
	return e


## Vertices (three per triangle) that `mesh` draws with material `mat`, on its
## own surface or on the atlas: tests look for a face or a belt either way.
static func vertices_of(mesh: Mesh, mat: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in mesh.get_surface_count():
		var name := mesh.surface_get_material(s).resource_name
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if name == mat:
			out.append_array(v)
		elif name == ATLAS:
			var c: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
			for i in v.size():
				if _atlas_names[int(c[i * 4 + 3])] == mat:
					out.append(v[i])
	return out


## Every material `mesh` draws with, those on the atlas by their own name.
static func materials_of(mesh: Mesh) -> PackedStringArray:
	var out := PackedStringArray()
	for s in mesh.get_surface_count():
		var name := mesh.surface_get_material(s).resource_name
		if name != ATLAS:
			out.append(name)
			continue
		var c: PackedFloat32Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_CUSTOM0]
		for i in range(3, c.size(), 4):
			var m := _atlas_names[int(c[i])]
			if not m in out:
				out.append(m)
	return out


func is_empty() -> bool:
	return _tools.is_empty()


func tri(mat: String, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	var pa := xform * a
	var pb := xform * b
	var pc := xform * c
	var n := (pb - pa).cross(pc - pa)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var col := color
	if tints.has(mat):
		var t: Color = tints[mat]
		col = Color(color.r * t.r, color.g * t.g, color.b * t.b, color.a)
	var e := atlas_entry(mat) if atlas else []
	if not e.is_empty():
		var k: Color = e[1]
		var sc: Vector2 = e[2]
		col = Color(col.r * k.r, col.g * k.g, col.b * k.b, col.a)
		ua *= sc
		ub *= sc
		uc *= sc
	var st := _st(ATLAS if not e.is_empty() else mat)
	for v: Array in [[pa, ua], [pc, uc], [pb, ub]]:
		st.set_normal(n)
		st.set_color(col)
		st.set_uv(v[1])
		if not e.is_empty():
			st.set_custom(0, e[0])
		st.add_vertex(v[0])


## Quads longer than this get tessellated: affine texture mapping (PS1) warps
## badly across big polygons, so PS1 games subdivided large surfaces too.
var max_edge := 3.0


## Planar UVs from the quad's own edges: u along a->b, v along a->d, in meters
## of local space, so adjacent quads on one wall line up.
func quad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uvs: PackedVector2Array = PackedVector2Array()) -> void:
	# A turn, a tread and a plaza may each have their own local frame.
	if uvs.is_empty() and mat in ["paving", "path", "earth"] and (b - a).cross(d - a).normalized().y > 0.7:
		for p: Vector3 in [a, b, c, d]:
			var world := xform * p
			uvs.append(Vector2(world.x, world.z))
	if uvs.is_empty():
		var t := (b - a).normalized()
		var s := (d - a).normalized()
		uvs = PackedVector2Array([
			Vector2(a.dot(t), -a.dot(s)), Vector2(b.dot(t), -b.dot(s)),
			Vector2(c.dot(t), -c.dot(s)), Vector2(d.dot(t), -d.dot(s)),
		])
	var nu := maxi(1, ceili(maxf(a.distance_to(b), d.distance_to(c)) / max_edge))
	var nv := maxi(1, ceili(maxf(a.distance_to(d), b.distance_to(c)) / max_edge))
	if nu == 1 and nv == 1:
		tri(mat, a, b, c, uvs[0], uvs[1], uvs[2])
		tri(mat, a, c, d, uvs[0], uvs[2], uvs[3])
		return
	for j in nv:
		for i in nu:
			var u0 := float(i) / nu
			var u1 := float(i + 1) / nu
			var v0 := float(j) / nv
			var v1 := float(j + 1) / nv
			var pa := _bilerp(a, b, c, d, u0, v0)
			var pb := _bilerp(a, b, c, d, u1, v0)
			var pc := _bilerp(a, b, c, d, u1, v1)
			var pd := _bilerp(a, b, c, d, u0, v1)
			var ta := _bilerp2(uvs, u0, v0)
			var tb := _bilerp2(uvs, u1, v0)
			var tc := _bilerp2(uvs, u1, v1)
			var td := _bilerp2(uvs, u0, v1)
			tri(mat, pa, pb, pc, ta, tb, tc)
			tri(mat, pa, pc, pd, ta, tc, td)


static func _bilerp(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: float, v: float) -> Vector3:
	return a.lerp(b, u).lerp(d.lerp(c, u), v)


static func _bilerp2(uv: PackedVector2Array, u: float, v: float) -> Vector2:
	return uv[0].lerp(uv[1], u).lerp(uv[3].lerp(uv[2], u), v)


## Axis-aligned box in local space. `skip` lists faces to omit: "top", "bottom", "px", "nx", "pz", "nz".
## `mats` may override the material per face.
func box(mat: String, center: Vector3, size: Vector3, skip: Array = ["bottom"], mats: Dictionary = {}) -> void:
	var h := size / 2.0
	var p := func(sx: float, sy: float, sz: float) -> Vector3:
		return center + Vector3(sx * h.x, sy * h.y, sz * h.z)
	var faces := {
		"top": [p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(-1, 1, -1)],
		"bottom": [p.call(-1, -1, -1), p.call(1, -1, -1), p.call(1, -1, 1), p.call(-1, -1, 1)],
		"px": [p.call(1, -1, 1), p.call(1, -1, -1), p.call(1, 1, -1), p.call(1, 1, 1)],
		"nx": [p.call(-1, -1, -1), p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(-1, 1, -1)],
		"pz": [p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, 1, 1), p.call(-1, 1, 1)],
		"nz": [p.call(1, -1, -1), p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(1, 1, -1)],
	}
	for f: String in faces:
		if f in skip:
			continue
		var q: Array = faces[f]
		quad(mats.get(f, mat), q[0], q[1], q[2], q[3])


## A box whose top is a different size from its bottom (a tapered torso, a
## flaring hem). `base` is the centre of the bottom face; `bottom`/`top` are
## (width, depth). Faces as in box(), counter-clockwise from outside. With
## `folds` > 1 each side face is cut into that many vertical strips shaded in
## turn through the vertex colour: cloth folds, the PS1 way, with no texture.
func frustum(mat: String, base: Vector3, bottom: Vector2, top: Vector2, height: float, skip: Array = [], folds: int = 1) -> void:
	var b := func(sx: float, sz: float) -> Vector3:
		return base + Vector3(sx * bottom.x / 2.0, 0, sz * bottom.y / 2.0)
	var t := func(sx: float, sz: float) -> Vector3:
		return base + Vector3(sx * top.x / 2.0, height, sz * top.y / 2.0)
	var faces := {
		"top": [t.call(-1, 1), t.call(1, 1), t.call(1, -1), t.call(-1, -1)],
		"bottom": [b.call(-1, -1), b.call(1, -1), b.call(1, 1), b.call(-1, 1)],
		"px": [b.call(1, 1), b.call(1, -1), t.call(1, -1), t.call(1, 1)],
		"nx": [b.call(-1, -1), b.call(-1, 1), t.call(-1, 1), t.call(-1, -1)],
		"pz": [b.call(-1, 1), b.call(1, 1), t.call(1, 1), t.call(-1, 1)],
		"nz": [b.call(1, -1), b.call(-1, -1), t.call(-1, -1), t.call(1, -1)],
	}
	var base_color := color
	for f: String in faces:
		if f in skip:
			continue
		var q: Array = faces[f]
		var n := folds if f != "top" and f != "bottom" else 1
		for i in n:
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var a: Vector3 = (q[0] as Vector3).lerp(q[1], u0)
			var bb: Vector3 = (q[0] as Vector3).lerp(q[1], u1)
			var c: Vector3 = (q[3] as Vector3).lerp(q[2], u1)
			var d: Vector3 = (q[3] as Vector3).lerp(q[2], u0)
			if n > 1:
				color = base_color * (1.0 if i % 2 == 0 else 0.82)
				color.a = base_color.a
			quad(mat, a, bb, c, d)
	color = base_color


## Box that also gets a collider.
func solid_box(mat: String, center: Vector3, size: Vector3, skip: Array = ["bottom"], mats: Dictionary = {}) -> void:
	box(mat, center, size, skip, mats)
	add_collider(center, size)


func add_collider(center: Vector3, size: Vector3) -> void:
	_colliders.append([xform * Transform3D(Basis.IDENTITY, center), size])


## Surface of revolution around local +Y. profile: Vector2(radius, y) bottom to top.
## v_fit: texture v spans the whole profile once (pots); otherwise v = -y in meters.
func lathe(mat: String, profile: PackedVector2Array, segments: int, center: Vector3 = Vector3.ZERO,
		u_repeat: float = 1.0, v_fit: bool = true, cap_mat: String = "", top_cap: bool = false) -> void:
	var y0 := profile[0].y
	var y1 := profile[profile.size() - 1].y
	var span := maxf(y1 - y0, 0.001)
	var ring := func(r: float, y: float, i: int) -> Vector3:
		var ang := TAU * float(i) / float(segments)
		return center + Vector3(cos(ang) * r, y, sin(ang) * r)
	for i in segments:
		var u0 := float(i) / segments * u_repeat
		var u1 := float(i + 1) / segments * u_repeat
		for j in profile.size() - 1:
			var lo := profile[j]
			var hi := profile[j + 1]
			var v_lo := (y1 - lo.y) / span if v_fit else -lo.y
			var v_hi := (y1 - hi.y) / span if v_fit else -hi.y
			var a: Vector3 = ring.call(lo.x, lo.y, i)
			var b: Vector3 = ring.call(lo.x, lo.y, i + 1)
			var c: Vector3 = ring.call(hi.x, hi.y, i + 1)
			var d: Vector3 = ring.call(hi.x, hi.y, i)
			# Angle grows towards +z from +x, so a,d,c,b is counter-clockwise from outside.
			var ua := Vector2(u0, v_lo)
			var ub := Vector2(u1, v_lo)
			var uc := Vector2(u1, v_hi)
			var ud := Vector2(u0, v_hi)
			if lo.x < 0.0001:
				tri(mat, a, d, c, ua, ud, uc)
			elif hi.x < 0.0001:
				tri(mat, a, d, b, ua, ud, ub)
			else:
				tri(mat, a, d, c, ua, ud, uc)
				tri(mat, a, c, b, ua, uc, ub)
	var cm := cap_mat if cap_mat != "" else mat
	if profile[0].x > 0.0001:
		_cap(cm, profile[0], segments, center, ring, false)
	if top_cap and profile[profile.size() - 1].x > 0.0001:
		_cap(cm, profile[profile.size() - 1], segments, center, ring, true)


func _cap(mat: String, pr: Vector2, segments: int, center: Vector3, ring: Callable, up: bool) -> void:
	var mid := center + Vector3(0, pr.y, 0)
	for i in segments:
		var a: Vector3 = ring.call(pr.x, pr.y, i)
		var b: Vector3 = ring.call(pr.x, pr.y, i + 1)
		var ua := Vector2(a.x - center.x, a.z - center.z)
		var ub := Vector2(b.x - center.x, b.z - center.z)
		if up:
			tri(mat, mid, b, a, Vector2.ZERO, ub, ua)
		else:
			tri(mat, mid, a, b, Vector2.ZERO, ua, ub)


static func tile_columns(span: float) -> int:
	return maxi(1, roundi(span / 0.365))


## Gable roof whose eaves line sits on the wall tops (local y = 0), ridge along x.
## Slopes continue past the walls by `overhang` and get an underside.
func gable_roof(roof_mat: String, gable_mat: String, w: float, d: float, h: float, overhang: float,
		under_mat: String = "wood", gable_inside: bool = false) -> void:
	var hw := w / 2.0 + overhang
	var hd := d / 2.0
	var od := hd + overhang
	var drop := -h * overhang / hd
	# south (+z) and north (-z) slopes
	var s := [Vector3(-hw, drop, od), Vector3(hw, drop, od), Vector3(hw, h, 0), Vector3(-hw, h, 0)]
	var n := [Vector3(hw, drop, -od), Vector3(-hw, drop, -od), Vector3(-hw, h, 0), Vector3(hw, h, 0)]
	for q: Array in [s, n]:
		var saved := color
		var uv := PackedVector2Array()
		if roof_mat == "house_tiles":
			# Whole pans across, whole courses from the ridge to the drip edge.
			var u := tile_columns(2.0 * hw) / 8.0
			var v := roundf(q[0].distance_to(q[3]) / 0.48) / 8.0
			uv = PackedVector2Array([Vector2(0, v), Vector2(u, v), Vector2(u, 0), Vector2.ZERO])
		quad(roof_mat, q[0], q[1], q[2], q[3], uv)
		if roof_mat == "house_tiles":
			color = Color.WHITE
		quad(under_mat, q[1], q[0], q[3], q[2])
		color = saved
	var gx := w / 2.0
	for sx: float in [1.0, -1.0]:
		var a := Vector3(gx * sx, 0, hd * sx)
		var b := Vector3(gx * sx, 0, -hd * sx)
		var c := Vector3(gx * sx, h, 0)
		tri(gable_mat, a, b, c, Vector2(a.z, 0), Vector2(b.z, 0), Vector2(0, -h))
		if gable_inside:  # seen from inside (an open temple): the sky must not show through
			tri(gable_mat, b, a, c, Vector2(b.z, 0), Vector2(a.z, 0), Vector2(0, -h))


## Jittered icosahedron: the basic PS1 rock / canopy blob.
func blob(mat: String, center: Vector3, radius: Vector3, jitter: float, rng: RandomNumberGenerator) -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v := [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	var f := [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	var pts: Array[Vector3] = []
	for p: Vector3 in v:
		var k := 1.0 + rng.randf_range(-jitter, jitter)
		pts.append(center + p.normalized() * radius * k)
	for face: Array in f:
		# Icosahedron table is counter-clockwise from outside, as tri() expects.
		var a: Vector3 = pts[face[0]]
		var b: Vector3 = pts[face[1]]
		var c: Vector3 = pts[face[2]]
		if mat == "foliage" or mat == "shrub_leaf":
			# Project each facet in its own plane, including horizontal faces.
			var u := a.direction_to(b)
			var across := u.cross(c - a).normalized().cross(u)
			tri(mat, a, b, c, Vector2.ZERO, Vector2(a.distance_to(b), 0), Vector2((c - a).dot(u), (c - a).dot(across)))
			continue
		tri(mat, a, b, c, Vector2(a.x + a.z, -a.y), Vector2(b.x + b.z, -b.y), Vector2(c.x + c.z, -c.y))


func commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat: String in _tools:
		var st: SurfaceTool = _tools[mat]
		st.set_material(Mats.get_mat(mat))
		st.commit(mesh)
	return mesh


## MeshInstance3D + StaticBody3D with the collected box colliders.
func build(name: String, surface: StringName = &"stone") -> Node3D:
	var root := Node3D.new()
	root.name = name
	if not is_empty():
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = commit()
		root.add_child(mi)
	if not _colliders.is_empty():
		var body := StaticBody3D.new()
		body.name = "Collision"
		body.set_meta(&"surface", surface)
		for c: Array in _colliders:
			var cs := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = c[1]
			cs.shape = shape
			cs.transform = c[0]
			body.add_child(cs)
		root.add_child(body)
	return root
