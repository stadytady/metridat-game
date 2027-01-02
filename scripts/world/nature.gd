extends District
## Olive trees and cypresses, shrubs, the rocky shore, and the invisible
## boundary that keeps the player on land.

const TREE_SPOTS := [
	Vector2(-102, 11), Vector2(-76, 12), Vector2(-104, -12), Vector2(-75, -13), Vector2(-108, 3), Vector2(-94, 15),
	Vector2(-96, -16), Vector2(-60, 14), Vector2(-58, -15), Vector2(36, 12), Vector2(10, -12.5), Vector2(57, -22),
	Vector2(30, 15), Vector2(-110, 18), Vector2(-112, -20), Vector2(-120, 5),
]


const FISHING := preload("res://scripts/world/fishing.gd")
const BD := preload("res://scripts/world/backdrop.gd")
const STREET := preload("res://scripts/world/street.gd")


var bee_sites := PackedVector3Array()
var butterfly_sites := PackedVector3Array()
var surf_sites := PackedVector3Array()


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	# Group by hillside so the harbour never draws the western grove.
	var groups := [MeshKit.new(), MeshKit.new(), MeshKit.new()]
	for i in TREE_SPOTS.size():
		var p: Vector2 = TREE_SPOTS[i]
		var at := Vector3(p.x, Topo.lowest_ground(p.x, p.y, 0.5) - 0.1, p.y)
		var turn := deg_to_rad(rng.randf_range(0, 360))
		var size := rng.randf_range(0.85, 1.25)
		var group := 2 if p.x > 0 else (0 if p.y < 0 else 1)
		Props.olive_tree(groups[group], 7100 + i, _tree_site(at, turn, size))
	for i in 10:
		var z := rng.randf_range(-70, 70)
		var x := rng.randf_range(-130, -98)
		var batch: MeshKit = groups[0 if z < 0 else 1]
		var at := Vector3(x, Topo.lowest_ground(x, z, 0.7) - 0.1, z)
		batch.xform = _tree_site(at, i * 1.37, rng.randf_range(0.8, 1.2))
		Props.cypress(batch, 7200 + i)
	for i in groups.size():
		add_child(groups[i].build("Trees%d" % i))
	_shrubs(rng)
	_park_shrubs()
	_verges()
	_shore(rng)
	_strand()
	_seabirds(rng)
	_boundary()


func _tree_site(at: Vector3, turn: float, size: float) -> Transform3D:
	var source := Marker3D.new()
	source.position = at
	source.add_to_group(&"rustling_trees")
	add_child(source)
	prop_cylinder(at, 0.2, 2.0)
	return Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at)


func _seabirds(rng: RandomNumberGenerator) -> void:
	var diver := Cormorant.new()
	diver.diving = true
	diver.home = Vector3(Sea.shore_x(35) + 2.4, 0, 35)
	add_child(diver)
	var gull := Bird.new()
	gull.feeding = true
	gull.home = Vector3(Sea.shore_x(27) - 1.9, 0, 27)
	gull.home.y = Topo.mesh_height(Vector2(gull.home.x, gull.home.z)) + 0.32
	var ledge := MeshKit.new()
	CoastRock.build(ledge, gull.home - Vector3.UP * 0.4, Vector3(0.69, 0.4, 0.58), rng, true)
	ledge.box("fish", gull.home + Vector3(0.36, 0, 0), Vector3(0.08, 0.055, 0.25), [])
	add_child(ledge.build("GullRock"))
	add_child(gull)


func _shrubs(rng: RandomNumberGenerator) -> void:
	var kit := MeshKit.new()
	var tips := MeshKit.new()
	var sprigs := RandomNumberGenerator.new()
	sprigs.seed = 5520
	var n := 0
	while n < 160:
		var x := rng.randf_range(-130, 62)
		var z := rng.randf_range(-76, 76)
		if Topo.is_reserved(x, z, 0.5):
			continue
		var t := Topo.terrain(x, z)
		if t < 1.5:
			continue
		var r := rng.randf_range(0.35, 0.8)
		kit.color = Color(1, 1, 1) * rng.randf_range(0.8, 1.05)
		kit.color.a = 1
		# Not on the camp, the beach sand or the house; a scratch kit keeps the rng sequence.
		var k := MeshKit.new() if t < 3.4 or Topo.in_rect(x, z, Topo.CAMP_CENTER, Topo.CAMP_HALF, r) \
				or Topo.in_house(x, z, r + 1.0) else kit
		k.blob("shrub_leaf", Vector3(x, t + r * 0.4, z), Vector3(r * 0.94, r * 0.63, r * 0.91), 0.16, rng)
		if k == kit:
			bee_sites.append(Vector3(x, t + r * 1.15, z))
			for j in 3:
				var angle := sprigs.randf_range(-0.4, 0.4) + j * TAU / 3
				var at := Vector3(x, t, z) + Vector3(cos(angle), 0.43 + j * 0.17, sin(angle)) * r * 0.83
				tips.color = Color(0.74 + j * 0.12, 0.86 + j * 0.07, 0.68 + j * 0.13)
				tips.blob("shrub_leaf", at, Vector3(0.42, 0.37, 0.41) * r, 0.17, sprigs)
			_sprigs(tips, Vector3(x, t, z), r * 1.17, r * 1.22, sprigs)
		n += 1
	var node := kit.build("Shrubs")
	add_child(node)
	(node.get_node("Mesh") as GeometryInstance3D).visibility_range_end = 180.0
	_low_growth(tips, "ShrubTips")


const SHRUB_TINTS := [Color(0.82, 0.99, 0.76), Color(0.87, 0.98, 1.15), Color(1.13, 1.0, 0.69)]


static func _sprigs(kit: MeshKit, root: Vector3, radius: float, height: float, rng: RandomNumberGenerator) -> void:
	var spin := rng.randf() * TAU
	var tint: Color = SHRUB_TINTS[rng.randi() % SHRUB_TINTS.size()]
	var uv := PackedVector2Array([Vector2.DOWN, Vector2.ONE, Vector2.RIGHT, Vector2.ZERO])
	for i in (7 if radius < 0.22 else 16):
		var a := spin + i * 2.4
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3.UP.cross(out) * radius * rng.randf_range(0.41, 0.68)
		var inner := i % 3 == 0
		var foot := root + out * radius * (0.18 if inner else 0.62) + Vector3.UP * height * 0.12
		var reach := 0.62 if inner else 1.24
		var rise := rng.randf_range(1.02, 1.29) if inner else rng.randf_range(0.61, 1.04)
		var tip := root + out * radius * reach + Vector3.UP * height * rise
		kit.color = tint if inner else tint.darkened(rng.randf_range(0.04, 0.24))
		kit.quad("shrub_sprig", foot - side, foot + side, tip + side, tip - side, uv)
	kit.color = Color.WHITE


static func park_shrubs() -> Array[Vector2]:
	var ctx := Flora.park_context()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5523
	var sites: Array[Vector2] = []
	for i in 38:
		var x := rng.randf_range(Flora.PARK_X.x, Flora.PARK_X.y)
		var z := rng.randf_range(Flora.PARK_Z.x, Flora.PARK_Z.y)
		var centre := Vector2(x, z if i % 2 == 0 else -z)
		for j in 3:
			var p := centre + Vector2.from_angle(i + j * 2.1) * (0.0 if j == 0 else 0.82)
			if not Flora.park_ok(p, ctx):
				continue
			if sites.any(func(q: Vector2) -> bool: return p.distance_squared_to(q) < 0.49):
				continue
			sites.append(p)
	return sites


func _park_shrubs() -> void:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5524
	for p in park_shrubs():
		var root := Vector3(p.x, Topo.mesh_height(p) - 0.035, p.y)
		var r := rng.randf_range(0.26, 0.48)
		var h := r * rng.randf_range(0.77, 1.42)
		kit.color = Color(0.75, 0.86, 0.67)
		kit.blob("shrub_leaf", root + Vector3.UP * h * 0.37, Vector3(r * 0.85, h * 0.49, r * 0.85), 0.19, rng)
		_sprigs(kit, root, r, h, rng)
	_low_growth(kit, "ParkShrubs", 65.0)


func _low_growth(kit: MeshKit, label: String, distance := 0.0) -> void:
	var plants := MeshInstance3D.new()
	plants.name = label
	plants.mesh = kit.commit()
	plants.visibility_range_end = distance
	plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plants)


## Plan in wall space so a gap between buildings can grow a wider patch.
static func wall_spots() -> Dictionary:
	var houses := BD.plan()
	var obstacles := BD.wall_props(houses) + BD.crossing_herms(houses) + LaneFolk.porch_scenes(houses)
	var avoid: Array[Vector2] = [Crossroads.HERM, Crossroads.CHAIR, Crossroads.BENCH, Crossroads.barber_pos()]
	for obj: Dictionary in obstacles:
		avoid.append(Vector2(obj.pos.x, obj.pos.z))
	var plots := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for h: Dictionary in STREET.plan(rng):
		if h.open:
			continue
		var xf := STREET.facade(h)
		var c := xf * Vector3(0, 0, -h.d / 2)
		plots.append({"pos": Vector2(c.x, c.z), "yaw": xf.basis.get_euler().y, "w": h.w, "d": h.d})
	var all := houses + plots
	var out := {}
	var paths := BD.lanes(houses)
	rng.seed = 5521
	for h: Dictionary in all:
		var front := Vector2(sin(h.yaw), cos(h.yaw))
		var along := front.orthogonal()
		for side: float in [-1, 1]:
			for i in 4:
				if rng.randf() < 0.18:
					continue
				var p: Vector2 = h.pos + along * side * (h.w / 2 + rng.randf_range(0.21, 0.42))
				p += front * h.d * (0.4 - i * 0.27 + rng.randf_range(-0.075, 0.075))
				if not _free(p, all, avoid, paths):
					continue
				out[p] = front
			if not h.has("opts"):
				continue
			var dx: float = (h.w / 2 - 0.58) * side
			if h.opts.door and absf(dx - h.opts.door_x) < 1.0:
				continue
			var corner: Vector2 = h.pos + along * dx + front * (h.d / 2 + 0.18)
			if _free(corner, all, avoid, paths):
				out[corner] = along
	return out


static func _free(p: Vector2, houses: Array, avoid: Array[Vector2], paths: Array) -> bool:
	if BD.on_house(houses, p.x, p.y, 0.14) or Topo.in_house(p.x, p.y, 0.5):
		return false
	if absf(p.y - Topo.street_z(p.x)) < Topo.STREET_HALF + 0.55:
		return false
	for q in avoid:
		if q.distance_squared_to(p) < 0.72:
			return false
	for seg: Array in paths:
		var a: Vector2 = seg[0]
		if a.distance_squared_to(p) < 25 and Geometry2D.get_closest_point_to_segment(p, a, seg[1]).distance_to(p) < BD.LANE_HALF + 0.16:
			return false
	return true


func _verges() -> void:
	var chunks := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5522
	var blooms := ["sage", "bedstraw", "dropwort"]
	var spots := wall_spots()
	for p: Vector2 in spots:
		var cell := Vector2i((p / 36.0).floor())
		if not chunks.has(cell):
			chunks[cell] = MeshKit.new()
		var kit: MeshKit = chunks[cell]
		var tangent: Vector2 = spots[p]
		var base := Vector3(p.x, Topo.mesh_height(p) - 0.025, p.y)
		var lush := rng.randf() < 0.74
		var span := rng.randf_range(0.25, 0.6)
		for j in (9 if lush else 5):
			var q := p + tangent * rng.randf_range(-span, span) + tangent.orthogonal() * rng.randf_range(-0.1, 0.12)
			var root := Vector3(q.x, Topo.mesh_height(q) - 0.025, q.y)
			Props.tuft(kit, root, rng.randf_range(0.17, 0.44), rng.randf() * TAU, rng.randf_range(0.8, 1.0), "steppe_sway")
		if lush:
			var height := rng.randf_range(0.27, 0.59)
			bee_sites.append(base + Vector3.UP * height)
			for j in 3:
				var q := p + tangent * span * (j - 1) * 0.6
				var h := height if j == 1 else height * rng.randf_range(0.32, 0.78)
				var foot := Vector3(q.x, Topo.mesh_height(q), q.y)
				kit.color = Color(0.86, 0.96, 0.72) if j == 1 else Color(0.74, 0.88, 0.78)
				kit.blob("shrub_leaf", foot + Vector3.UP * h * 0.35, Vector3(0.22, h * 0.53, 0.21), 0.21, rng)
				if j != 1:
					_sprigs(kit, foot, 0.19, h, rng)
			_sprigs(kit, base, 0.29, height, rng)
		if rng.randf() < 0.63:
			butterfly_sites.append(base + Vector3.UP * 0.36)
			var kind: String = blooms[rng.randi() % blooms.size()]
			for j in 3:
				var q := p + tangent * rng.randf_range(-span, span)
				Flora.clump(kit, Vector3(q.x, Topo.mesh_height(q), q.y), kind, rng.randf_range(0.86, 1.42), rng)
		elif not lush:
			Flora.wormwood(kit, base, 1.15, rng)
	for kit: MeshKit in chunks.values():
		_low_growth(kit, "WallPlants", 48.0)


## A rock standing out in the strait: [centre, radii]. Out here a trough falls
## two metres below sea level, so the foot goes far deeper than that; else the
## rock shows its underside in every trough and seems to hang over the water.
static func sea_rock(x: float, z: float, r: float) -> Array[Vector3]:
	return [Vector3(x, -1.6, z), Vector3(r * 1.12, r * 0.82 + 1.6, r * 0.9)]


func _shore(rng: RandomNumberGenerator) -> void:
	var kit := MeshKit.new()
	var skerries := MeshKit.new()
	var chips := RandomNumberGenerator.new()
	chips.seed = 8473
	var z := -140.0
	while z < 140.0:
		var x := 62.0 + Topo.coast_shift(z) * 1.0 + rng.randf_range(-3, 6)
		var r := rng.randf_range(0.5, 2.4)
		var t := Topo.terrain(x, z)
		kit.color = Color(1, 1, 1) * rng.randf_range(0.8, 1.0)
		kit.color.a = 1
		# Rocks on the camp are built into a scratch kit: the rng sequence, and
		# with it every other rock, stays as it was.
		var k := MeshKit.new() if Topo.in_rect(x, z, Topo.CAMP_CENTER, Topo.CAMP_HALF, r) \
				or Topo.in_house(x, z, r + 1.0) or Topo.on_pier(x, z, r + 1.0) \
				or Vector2(x, z).distance_to(Vector2(Sea.shore_x(27) - 1.9, 27)) < 1.35 + 1.3 * r \
				or Vector2(x, z).distance_to(FISHING.CORMORANT_SAND) < FISHING.CORMORANT_CLEAR + r else kit
		if absf(z) > 76.0 and t >= 0.0:
			k.blob("rock", Vector3(x, t + r * 0.3, z), Vector3(r * 1.3, r * 0.8, r), 0.3, rng)
		elif t >= 0.0:
			var floor_y := Topo.lowest_ground(x, z, r * 1.06) - 0.15
			var h := (t + r * chips.randf_range(0.39, 0.76) - floor_y) * 0.5
			CoastRock.build(k, Vector3(x, floor_y + h, z), Vector3(r * 0.98, h, r * 0.81), rng)
			if k == kit:
				var turn := chips.randf_range(0, TAU)
				for i in 3:
					var offset := Vector2.from_angle(turn + i * 0.68) * r * chips.randf_range(0.75, 1.03)
					var p := Vector2(x, z) + offset
					var w := r * chips.randf_range(0.12, 0.32)
					var base := Topo.lowest_ground(p.x, p.y, w) - 0.09
					var half := (Topo.mesh_height(p) + w * 0.55 - base) * 0.5
					skerries.color = kit.color
					CoastRock.build(skerries, Vector3(p.x, base + half, p.y), Vector3(w, half, w * 0.73), chips)
		else:
			# In the surf: tall enough that its foot stays below the deepest trough.
			CoastRock.build(k, Vector3(x, -0.8 - r * 0.1, z), Vector3(r * 1.3, r + 1.0, r), rng)
			if k == kit:
				surf_sites.append(Vector3(x + r * 1.15, Topo.SEA_LEVEL, z))
		z += rng.randf_range(2.0, 5.0)
	for i in 6:
		var sx := rng.randf_range(75, 110)
		var sz := rng.randf_range(-90, 90)
		var r := rng.randf_range(1.5, 4.0)
		var rock := sea_rock(sx, sz, r)
		CoastRock.build(MeshKit.new() if Topo.on_pier(sx, sz, r + 4.0) else skerries, rock[0], rock[1], rng)
		if not Topo.on_pier(sx, sz, r + 4.0):
			surf_sites.append(Vector3(sx + r * 0.94, Topo.SEA_LEVEL, sz))
	# Submerged faces need no shadow pass.
	skerries.color = Color.WHITE
	for coast_z: float in [12.0, 13.8, 39.0, -22.5, -24.0, -55.0]:
		var radius := rng.randf_range(0.65, 1.2)
		var x := Topo.waterline_x(coast_z) + radius + 0.65
		var rock := sea_rock(x, coast_z, radius)
		CoastRock.build(skerries, rock[0], rock[1], rng)
		surf_sites.append(Vector3(x + radius * 0.9, Topo.SEA_LEVEL, coast_z))
	var rocks := skerries.build("Skerries")
	rocks.get_node("Mesh").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rocks)
	var shore := kit.build("Shore")
	add_child(shore)
	for root: Node3D in [rocks, shore]:
		Mats.set_param(root, "psx_lit.gdshader", &"sea_rock", true)


## Walls along the waterline (sampled from the terrain) and the western edge.
func _boundary() -> void:
	var body := StaticBody3D.new()
	body.name = "Boundary"
	add_child(body)
	for w: Array in boundary_walls():
		_wall(body, w[0], w[1])


## The wall segments [a, b]. Along the waterline, except where the pier goes
## out: there the wall runs round the pier's sides and end instead.
static func boundary_walls() -> Array:
	var out := []
	var prev := Vector3.INF
	var z := -80.0
	var lo := Topo.PIER_Z - Topo.PIER_HALF - 0.3
	var hi := Topo.PIER_Z + Topo.PIER_HALF + 0.3
	while z <= 80.0:
		var x := 40.0
		while x < 120.0 and Topo.terrain(x, z) > 0.4:
			x += 0.5
		var p := Vector3(x, 0, z)
		if prev != Vector3.INF:
			if prev.z < hi and p.z > lo:
				var a := prev.lerp(p, (lo - prev.z) / (p.z - prev.z))
				var b := prev.lerp(p, (hi - prev.z) / (p.z - prev.z))
				var end := Topo.pier_x1() + 0.3
				out.append([prev, a])
				out.append([a, Vector3(end, 0, lo)])
				out.append([Vector3(end, 0, lo), Vector3(end, 0, hi)])
				out.append([Vector3(end, 0, hi), b])
				out.append([b, p])
			else:
				out.append([prev, p])
		prev = p
		z += 4.0
	# the west edge, with a pocket out onto the steppe for the Royal Kurgan
	var p0 := POCKET_Z
	var px := POCKET_X
	out.append([Vector3(-128, 0, -80), Vector3(-128, 0, p0)])
	out.append([Vector3(-128, 0, p0), Vector3(px, 0, p0)])
	out.append([Vector3(px, 0, p0), Vector3(px, 0, 80)])
	out.append([Vector3(-128, 0, -80), Vector3(prev.x, 0, -80)])
	out.append([Vector3(px, 0, 80), Vector3(prev.x, 0, 80)])
	return out


## The pocket the west edge makes round the Royal Kurgan: from this z out to the
## south edge, as far west as this x.
const POCKET_Z := 26.0
const POCKET_X := -184.0


func _wall(body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	var d := b - a
	sh.size = Vector3(d.length() + 0.5, 80.0, 0.5)
	cs.shape = sh
	cs.transform = Arch.frame((a + b) / 2.0, d)
	body.add_child(cs)


## Small beach deposits share a local draw range and never block a footpath.
func _strand() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6041
	for band in range(-72, 72, 24):
		var kit := MeshKit.new()
		for i in 32:
			var z := band + rng.randf_range(0, 24)
			var x := Sea.shore_x(z) - rng.randf_range(0.9, 4.1)
			if Topo.on_pier(x, z, 2.0) or Topo.in_rect(x, z, Topo.CAMP_CENTER, Topo.CAMP_HALF, 0.6):
				continue
			var h := Topo.mesh_height(Vector2(x, z))
			if h < 0.12 or h > 1.75:
				continue
			var p := Vector3(x, h, z)
			kit.color = Color.WHITE
			match i % 8:
				0:
					# Sun-bleached forked driftwood.
					var end := Vector3(x + 0.16, Topo.mesh_height(Vector2(x + 0.16, z + 0.53)), z + 0.53)
					Props.beam_chain(kit, "wood", [p, end, end + Vector3(-0.06, 0.07, 0.24)], 0.052)
					Props.beam_chain(kit, "wood", [p.lerp(end, 0.62), end + Vector3(0.13, 0.04, -0.07)], 0.025)
				1, 2:
					kit.color = Color(0.42, 0.55, 0.25)
					for j in 4:
						var tip := Vector3(x + rng.randf_range(-0.19, 0.19), 0, z + rng.randf_range(0.13, 0.45))
						tip.y = Topo.mesh_height(Vector2(tip.x, tip.z)) + 0.015
						Props.beam_chain(kit, "grass", [p, p.lerp(tip, 0.55) + Vector3.UP * 0.045, tip], 0.028)
				3:
					kit.blob("clay", p, Vector3(0.09, 0.038, 0.12), 0.35, rng)
				_:
					for j in 4:
						var q := p + Vector3(rng.randf_range(-0.24, 0.24), 0, rng.randf_range(-0.38, 0.38))
						q.y = Topo.mesh_height(Vector2(q.x, q.z))
						var r := rng.randf_range(0.045, 0.145)
						kit.blob("bone" if j == 0 else "rock", q, Vector3(r, r * 0.55, r * 0.78), 0.18, rng)
		for j in 12:
			var z := band + rng.randf_range(0, 24)
			var x := Sea.shore_x(z) - rng.randf_range(9, 14)
			if Topo.is_reserved(x, z, 1.0) or Topo.on_pier(x, z, 1.0) or Topo.in_rect(x, z, Topo.CAMP_CENTER, Topo.CAMP_HALF, 1.6):
				continue
			for i in 6:
				var p := Vector2(x, z) + Vector2.from_angle(i) * rng.randf_range(0, 0.46)
				Props.tuft(kit, Vector3(p.x, Topo.mesh_height(p) - 0.018, p.y), rng.randf_range(0.18, 0.55), i, 0.85, "steppe_sway")
		if not kit.is_empty():
			var mesh := MeshInstance3D.new()
			mesh.name = "Strand%d" % (band + 72)
			mesh.mesh = kit.commit()
			mesh.visibility_range_end = 42
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mesh)
