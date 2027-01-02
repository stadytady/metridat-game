extends District
## The stepped street from the hill down to the agora: paving and stairs,
## houses on both sides following the street, walled courtyards with storage
## jars. The first courtyard on the south side holds the stamped amphora.

const START_X := -64.0
const END_X := 3.0

var courtyards: Array[Transform3D] = []
## Every courtyard in the plan's order, null where the crossing leaves it out.
var _yards: Array = []
## The flower beds of the yards: {at, yaw, kind}.
var _beds: Array = []
const BED_KINDS := ["violet", "rose", "lily"]
## Where a yard's flower bed stands in the yard's own frame: along the west wall,
## clear of the jars, the stamped amphora, the olive and the gate.
const BED_LOCAL := Vector3(-1.95, 0, -1.6)
var _glow: Node3D
var _glow_kit := MeshKit.new()
var _roof_trim := MeshKit.new()
var _atm: Node


func _ready() -> void:
	var kit := MeshKit.new()
	Arch.path(kit, Topo.STREET, Topo.STREET_HALF)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for h: Dictionary in plan(rng):
		if not h.open:
			_build(kit, h)
		elif h.courtyard:
			_yards.append(null)  # its jars are still drawn, so the rest stay put
	add_child(kit.build("Street"))
	add_child(preload("res://scripts/world/world.gd").shadowless(_roof_trim.build("RoofTrim")))
	_glow = _glow_kit.build("WindowGlow")
	add_child(_glow)
	_atm = get_parent().get_node_or_null("Atmosphere")
	_furnish(rng)
	_beds_build()
	Homes.pergolas(self, courtyards)


static func _street_dir(x: float) -> Vector3:
	var dz := (Topo.street_z(x + 0.5) - Topo.street_z(x - 0.5))
	return Vector3(1, 0, dz).normalized()


## Where a terrace street of the back lanes (Backdrop.streets()) runs across
## the Street of Jars, by Phormion's jars: the house the lane runs into is left
## out on each side, so it goes through instead of ending at a back wall. Only
## the one whose front the lane's middle meets: the courtyard next to it on the
## south holds the stamped amphora and stays.
const CROSSING := Vector2(-47.0, 0.0)


## The street's houses, both sides, in the order the rng draws them:
## {cx, w, d, side, courtyard, open, h, opts}. `open` marks the houses over the
## crossing: drawn like the rest (nothing after them moves), never built.
static func plan(rng: RandomNumberGenerator) -> Array:
	var out := []
	for side: float in [1.0, -1.0]:
		var x := START_X + (0.0 if side > 0 else 2.5)
		var slot := 0
		while x < END_X:
			var steep := absf(Topo.street_height(x + 3) - Topo.street_height(x - 3)) > 2.0
			var courtyard := slot % 4 == 2
			var w := rng.randf_range(6.0, 7.0) if courtyard else (rng.randf_range(4.2, 5.4) if steep else rng.randf_range(5.0, 7.5))
			var cx := x + w / 2.0
			if cx + w / 2.0 > END_X:
				break
			var d := rng.randf_range(5.0, 7.0)
			var h := {"cx": cx, "w": w, "d": d, "side": side, "courtyard": courtyard,
				"open": absf(cx - CROSSING.x) < w / 2.0}
			if not courtyard:
				h.h = rng.randf_range(3.3, 4.6)
				h.opts = {
					"roof": "gable" if rng.randf() < 0.72 else "flat",
					"door": rng.randf() < 0.85,
					"door_x": rng.randf_range(-w / 2.0 + 1.0, w / 2.0 - 1.0),
					# a few slipped tiles on some roofs; seeded by the house's place, not the
					# street's rng, so nothing else on the street moves
					"missing_tiles": 2 if int(absf(cx) * 7.0) % 3 == 0 else 0,
					"seed": int(cx * 100.0),
					"windows": rng.randi_range(0, 2),
				}
			out.append(h)
			x += w + (rng.randf_range(0.0, 1.4) if rng.randf() < 0.35 else 0.0)
			slot += 1
	return out


static func facade(h: Dictionary) -> Transform3D:
	var cx: float = h.cx
	var dir := _street_dir(cx)
	var out := Vector3(-dir.z, 0, dir.x) * float(h.side)  # away from the street
	var floor_y := Topo.street_height(cx)
	var front := Vector3(cx, floor_y, Topo.street_z(cx)) + out * (Topo.STREET_HALF + 0.2)
	# local +z must face the street, i.e. -out
	var z_axis := -out
	var x_axis := Vector3.UP.cross(z_axis)
	return Transform3D(Basis(x_axis, Vector3.UP, z_axis), front)


func _build(kit: MeshKit, h: Dictionary) -> void:
	var cx: float = h.cx
	var w: float = h.w
	var d: float = h.d
	var dir := _street_dir(cx)
	var xf := facade(h)
	var front := xf.origin
	var floor_y := front.y
	var out := -xf.basis.z
	var lowest := floor_y
	for k in [-0.5, 0.5]:
		lowest = minf(lowest, Topo.street_height(cx + k * w))
		lowest = minf(lowest, Topo.terrain(front.x + dir.x * k * w + out.x * d, front.z + dir.z * k * w + out.z * d))
	var drop := floor_y - lowest + 1.2
	if h.courtyard:
		Arch.courtyard(kit, xf, w, d, 2.4, drop)
		courtyards.append(xf)
		_yards.append(xf)
	else:
		var opts: Dictionary = h.opts.duplicate()
		opts["drop"] = drop
		opts["roof_trim"] = _roof_trim
		opts["tile_ends"] = true
		opts["glow"] = _glow_kit  # lamps in some windows after dusk
		Arch.house(kit, xf, w, d, float(h.h), opts)


## Storage jars, amphorae and a tree in each courtyard; jars along house walls.
func _furnish(rng: RandomNumberGenerator) -> void:
	var batches: Array[MeshKit] = [MeshKit.new(), MeshKit.new(), MeshKit.new()]
	var first := true
	for yard: Variant in _yards:
		if yard == null:
			for i in 6:
				rng.randf_range(0, 360)
			continue
		var xf: Transform3D = yard
		var p := func(local: Vector3) -> Vector3:
			return xf * local
		place("pithos", p.call(Vector3(-1.8, 0, -3.8)), rng.randf_range(0, 360), Vector3.ONE, 0.5, 1.3)
		place("pithos", p.call(Vector3(-0.8, 0, -4.4)), rng.randf_range(0, 360), Vector3.ONE * 0.85, 0.42, 1.1)
		for i in 3:
			var at: Vector3 = p.call(Vector3(1.4 + i * 0.32, 0, -4.6 + i * 0.1))
			var jars := batches[_street_section(at.x)]
			jars.xform = Transform3D(Basis(Vector3.UP, deg_to_rad(rng.randf_range(0, 360))), at)
			Props.amphora(jars)
		place("olive_tree", p.call(Vector3(1.6, 0, -2.0)), rng.randf_range(0, 360), Vector3.ONE * 0.8, 0.18, 2.0)
		# a bed of garden flowers along the west wall, clear of the jars and the
		# olive: a kerb of slabs with three clumps, one kind of flower per yard
		_beds.append({"at": p.call(BED_LOCAL), "yaw": xf.basis.get_euler().y,
				"kind": BED_KINDS[_beds.size() % BED_KINDS.size()]})
		if first:
			# local yaw: face the gate
			var yaw := rad_to_deg(xf.basis.get_euler().y)
			spawn_inspectable("amphora_stamped", p.call(Vector3(-0.3, 0, -2.6)), yaw)
			first = false
	# loose amphorae leaning by doorways along the street
	for i in 10:
		var x := rng.randf_range(START_X + 4, END_X - 4)
		var side := 1.0 if i % 2 == 0 else -1.0
		var dir := _street_dir(x)
		var out := Vector3(-dir.z, 0, dir.x) * side
		var pos := Vector3(x, Topo.street_height(x), Topo.street_z(x)) + out * (Topo.STREET_HALF - 0.25)
		var jars := batches[_street_section(pos.x)]
		jars.xform = Transform3D(Basis(Vector3.UP, deg_to_rad(rng.randf_range(0, 360))), pos)
		Props.amphora(jars)
		prop_cylinder(pos, 0.17, 0.8)
	for kit in batches:
		var batch := kit.build("Amphorae")
		batch.get_node("Mesh").add_to_group("small_props")
		add_child(batch)


## Keep distance culling local even when reduced graphics limits it to 48 m.
static func _street_section(x: float) -> int:
	return clampi(floori(3.0 * inverse_lerp(START_X, END_X, x)), 0, 2)


## The flower beds of the yards, into a kit of their own built shadowless: petals
## and grass cast no shadow, and the shadow pass would draw them again.
func _beds_build() -> void:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	for b: Dictionary in _beds:
		rng.seed = hash(int(float(b.at.x) * 100.0) * 17 + int(float(b.at.z) * 100.0))
		Arch.flower_bed(kit, Transform3D(Basis.from_euler(Vector3(0, float(b.yaw), 0)), b.at), String(b.kind), rng)
	add_child(preload("res://scripts/world/world.gd").shadowless(kit.build("YardBeds", &"dirt")))


func _process(_delta: float) -> void:
	_glow.visible = _atm != null and _atm.t >= DayCycle.LAMPS_ON
