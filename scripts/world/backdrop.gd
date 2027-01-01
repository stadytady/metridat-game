extends District
## The rest of the city on the slopes of the hill, built as Panticapaeum was:
## the slopes cut into terraces held up by stone retaining walls, a street
## along each terrace following the lie of the ground, rows of houses fronting
## it, wall to wall, and steep stepped lanes running straight down the slope
## between the terraces. On the flatter ground east of the agora the streets
## keep the same north-south run. Batched into one mesh; everything collides,
## and the city wall bounds the play area north and south.
##
## Lived in: hearth smoke rises from some roofs through the day, and after
## dusk lamps show in some windows.

const JARS := preload("res://scripts/world/street.gd")
const WALL_Z := 78.0
## Terrace streets: about every ten metres down the slope, each following the
## contour through that point; north-south runs at these x on the flatter
## ground east of the agora.
const TERRACES_X := [-58.0, -48.0, -38.0, -28.0, -18.0, -8.0]
const FLAT_STREETS_X := [14.0, 28.0, 42.0]
const TERRACE_SLOPE_END := 4.0
## Stepped lanes down the slope, at about these z.
const STAIRS_Z := [-64.0, -46.0, -28.0, 20.0, 37.0, 55.0]
const Z_SPAN := Vector2(-73.0, 73.0)
const Z_STEP := 2.5
const LANE_HALF := 0.9
const LANE_SEG := 1.5
const CROSSING_RUN := Topo.CROSSING_RUN
## Hearths smoking: one roof in this many.
const SMOKE_EVERY := 7
## Windows lit from this hour, with the town's lamps.
const GLOW_FROM := DayCycle.LAMPS_ON

var _glow: Node3D
## The one house you can walk into, and the lamp beside its door.
var _cottage_lamp: WallLamp
var _cottage_at := Transform3D.IDENTITY
## The householder in the cottage: a woman with her hair under a kerchief.
var _woman: Npc
var _smoke: Array[GPUParticles3D] = []
var _last_day := -1
var _last_dusk := -1
## Lamps on the walls of the back lanes: with the cottage's one they make the
## town a scatter of fires at night instead of one lit street and a black map.
var _lane_lamps: Array[WallLamp] = []
var _atm: Node


## Where the ground falls through `level` going east (downhill) at z: the contour.
static func _contour_x(level: float, z: float) -> float:
	var x := -66.0
	while x < TERRACE_SLOPE_END:
		if Topo.terrain(x, z) <= level:
			var lo := x - 1.0
			var hi := x
			for i in 6:
				var mid := (lo + hi) / 2.0
				if Topo.terrain(mid, z) > level:
					lo = mid
				else:
					hi = mid
			return hi
		x += 1.0
	return NAN


## The terrace streets as polylines of (x, z), north to south. A contour that
## leaves the slope is broken there; each run is smoothed so the street bends
## with the hill, not with every bump in it.
## streets() worked out once: pure, ~0.15 s, and nearly every placement here
## asks for it again (lanes, walls, herms, porches, the fountain, the watch).
static var _streets: Array = []


static func streets() -> Array:
	if not _streets.is_empty():
		return _streets
	var out := []
	for x_at: float in TERRACES_X:
		# the terrace's height: the ground at that x, either side of the street axis
		var level := (Topo.terrain(x_at, 30.0) + Topo.terrain(x_at, -30.0)) / 2.0
		var run := PackedVector2Array()
		var z := Z_SPAN.x
		while z <= Z_SPAN.y:
			var x := _contour_x(level, z)
			if is_nan(x):
				if run.size() > 3:
					out.append(_smooth(run))
				run = PackedVector2Array()
			else:
				run.append(Vector2(x, z))
			z += Z_STEP
		if run.size() > 3:
			out.append(_smooth(run))
	for x0: float in FLAT_STREETS_X:
		var run := PackedVector2Array()
		var z := Z_SPAN.x
		while z <= Z_SPAN.y:
			run.append(Vector2(x0 + 2.2 * sin(z * 0.045 + x0) + 1.2 * sin(z * 0.11), z))
			z += Z_STEP
		out.append(run)
	_streets = out
	return out


static func _smooth(run: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in run.size():
		var sx := 0.0
		var n := 0
		for k in range(maxi(0, i - 2), mini(run.size(), i + 3)):
			sx += run[k].x
			n += 1
		out.append(Vector2(sx / n, run[i].y))
	return out


## The stepped lanes, straight down the slope (west to east), wandering a little.
static func stairs() -> Array:
	var out := []
	for z0: float in STAIRS_Z:
		var run := PackedVector2Array()
		var x := -66.0
		while x <= 56.0:
			run.append(Vector2(x, z0 + 2.0 * sin(x * 0.06 + z0) + 0.8 * sin(x * 0.17)))
			x += Z_STEP
		out.append(run)
	return out


static func _dist_to(runs: Array, p: Vector2) -> float:
	var best := INF
	for run: PackedVector2Array in runs:
		for i in run.size() - 1:
			var a := run[i]
			var b := run[i + 1]
			if minf(absf(p.x - a.x), absf(p.x - b.x)) > best + 4.0 and minf(absf(p.y - a.y), absf(p.y - b.y)) > best + 4.0:
				continue  # a segment (at most a few metres long) this far off cannot be nearer
			var ab := b - a
			var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * t))
	return best


static func _footprint(hs: Dictionary) -> Array[Vector2]:
	var basis := Basis.from_euler(Vector3(0, hs.yaw, 0))
	var out: Array[Vector2] = []
	for sx: float in [-0.5, 0.0, 0.5]:
		for sz: float in [-0.5, 0.0, 0.5]:
			var q := basis * Vector3(sx * hs.w, 0, sz * hs.d)
			out.append(hs.pos + Vector2(q.x, q.z))
	return out


## `others`: the street runs other than the one the house fronts (its own
## street bends under the corners of a straight house on a curve).
static func _site_ok(hs: Dictionary, houses: Array, stair_runs: Array, others: Array) -> bool:
	for p in _footprint(hs):
		if Topo.is_reserved(p.x, p.y, 1.0) or Topo.in_house(p.x, p.y, 2.0) or Topo.on_pier(p.x, p.y, 2.0):
			return false
		if Topo.terrain(p.x, p.y) < 2.2 or absf(p.y) > WALL_Z - 4.0:
			return false
		if _dist_to(stair_runs, p) < LANE_HALF + 0.4 or _dist_to(others, p) < LANE_HALF + 0.2:
			return false
		if on_house(houses, p.x, p.y, -0.15):  # neighbours may share a wall, not overlap
			return false
	return true


## The houses: rows along both sides of each street, fronts on the street,
## neighbours wall to wall with now and then a gap or a yard.
## {pos, yaw, w, d, h, opts}.
## Worked out once (~1 s): Backdrop, LaneFolk and the way-book's map all ask.
## Backdrop adds "front" to each house as it builds it; nothing else writes.
static var _plan: Array = []


static func plan() -> Array:
	if _plan.is_empty():
		_plan = _make_plan()
	return _plan


static func _make_plan() -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var street_runs := streets()
	var stair_runs := stairs()
	# every street gets a row on its uphill (west) side first, then a row on
	# its downhill side wherever the ground between the terraces is still free
	for r in street_runs.size() * 2:
		var run: PackedVector2Array = street_runs[r % street_runs.size()]
		var east := r >= street_runs.size()
		var others := street_runs.filter(func(o: PackedVector2Array) -> bool: return o != run)
		var i := 0
		var carry := rng.randf_range(0.0, 3.0)
		while i < run.size() - 1:
			var a := run[i]
			var b := run[i + 1]
			var seg := a.distance_to(b)
			if carry > seg:
				carry -= seg
				i += 1
				continue
			var w := rng.randf_range(4.5, 7.5)
			var d := rng.randf_range(4.5, 6.5)
			var p := a.lerp(b, carry / seg)
			var t := (b - a).normalized()
			var n := Vector2(-t.y, t.x)
			if (n.x > 0.0) != east:
				n = -n  # uphill (west) on the first pass, downhill (east) on the second
			var front := p + n * (LANE_HALF + 0.4)
			var hs := {
				"pos": front + n * (d / 2.0),
				"yaw": atan2(-n.x, -n.y),
				"w": w, "d": d,
				"h": rng.randf_range(3.0, 4.3),
				"opts": {
					"roof": "gable" if rng.randf() < 0.65 else "flat",
					"door": rng.randf() < 0.7,
					"door_x": rng.randf_range(-w / 2.0 + 1.0, w / 2.0 - 1.0),
					"windows": rng.randi_range(0, 2),
					"seed": int(p.x * 10.0) * 1000 + int(p.y * 10.0),
				},
			}
			# along the row: the next house about one width on, wall to wall,
			# sometimes after a gap (a yard, a passage)
			var step := w + (rng.randf_range(1.5, 3.5) if rng.randf() < 0.25 else 0.05)
			if _site_ok(hs, out, stair_runs, others):
				out.append(hs)
			else:
				step = 2.0
			carry += step
	return out


## Is (x, z) on a house's footprint (with a margin)?
static func on_house(houses: Array, x: float, z: float, margin: float) -> bool:
	for hs: Dictionary in houses:
		if absf(x - hs.pos.x) > 6.0 + margin or absf(z - hs.pos.y) > 6.0 + margin:
			continue  # far off: no house here is more than 12 m across
		var local := Basis.from_euler(Vector3(0, hs.yaw, 0)).inverse() * Vector3(x - hs.pos.x, 0, z - hs.pos.y)
		if absf(local.x) < hs.w / 2.0 + margin and absf(local.z) < hs.d / 2.0 + margin:
			return true
	return false


static func _lane_ok(houses: Array, m: Vector2) -> bool:
	return not (on_house(houses, m.x, m.y, LANE_HALF) or Topo.is_reserved(m.x, m.y, 1.0) or Topo.in_house(m.x, m.y, 1.0)
			or Topo.on_pier(m.x, m.y, 1.0) or Topo.terrain(m.x, m.y) < 2.4 or absf(m.y) > WALL_Z - 3.0)


## Lane pieces [a, b] along the terrace streets and down the stepped lanes,
## cut wherever a house, the city centre or the shore is in the way.
static func lanes(houses: Array) -> Array:
	var out := []
	for run: PackedVector2Array in streets() + stairs():
		for i in run.size() - 1:
			var a := run[i]
			var b := run[i + 1]
			var n := maxi(1, int(a.distance_to(b) / LANE_SEG))
			# Keep the bend inside the staggered gap between the two rows of houses.
			if absf((a.x + b.x) * 0.5 - JARS.CROSSING.x) < 4.5 and a.y >= -10.5 and b.y <= 12.0 and b.y > a.y:
				if a.y == -10.5:
					_crossing_arm(out, [a] + CROSSING_RUN.slice(0, 4))
				if b.y == 12.0:
					_crossing_arm(out, CROSSING_RUN.slice(4) + [b])
				continue
			for k in n:
				var p0 := a.lerp(b, float(k) / n)
				var p1 := a.lerp(b, float(k + 1) / n)
				var m := (p0 + p1) / 2.0
				if _lane_ok(houses, m):
					out.append([p0, p1])
	return out


static func _crossing_arm(out: Array, points: Array) -> void:
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var n := ceili(a.distance_to(b) / 0.45)
		for k in n:
			out.append([a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n)])


## The herms at the corners where a terrace street meets a stepped lane. Herms
## stood at Greek street corners; here they are what tells the eye that a side
## street is a street and not a gap between two walls. Each stands clear of both
## lanes - a lane is 1.8 m wide and a herm 1.35 m off its centre leaves room to
## pass with a jar on your head. [{pos, dir}]
static func crossing_herms(houses: Array) -> Array:
	var out := []
	var stair_runs := stairs()
	var street_runs := streets()
	for sx: float in TERRACES_X:
		for sz: float in STAIRS_Z:
			var at := Vector2(sx + 1.35, sz + 1.6)
			if Topo.terrain(at.x, at.y) < 2.4 or absf(at.y) > WALL_Z - 6.0:
				continue
			if Topo.is_reserved(at.x, at.y, 1.2) or Topo.in_house(at.x, at.y, 1.0):
				continue
			if on_house(houses, at.x, at.y, 0.5):
				continue
			# the streets are contours, not straight lines: the corner has to be
			# measured against where they actually run
			if _dist_to(stair_runs, at) < LANE_HALF + 0.45 or _dist_to(street_runs, at) < LANE_HALF + 0.45:
				continue
			out.append({"pos": Vector3(at.x, Topo.terrain(at.x, at.y), at.y),
					"dir": Vector3(-1.0, 0.0, -1.0).normalized()})
	return out


## What stands by the walls of the side streets: one house in three has something
## left beside its door - a pithos, a basket, a stack of firewood, an amphora, a
## quern, a bench. It is the cheapest way to stop a terrace of walls reading as
## scenery: somebody lives here, and put their jar down by the door.
## [{pos, kind, dir}]
const PROP_KINDS := ["pithos", "basket", "woodpile", "amphora", "quern", "bench", "jars", "washing"]

static func wall_props(houses: Array) -> Array:
	var out := []
	for hs: Dictionary in houses:
		var seed := hash(int(hs.opts.get("seed", 0)) * 7 + 11)
		if posmod(seed, 2) != 0:
			continue
		var basis := Basis.from_euler(Vector3(0, hs.yaw, 0))
		var front := Vector3(hs.pos.x, 0, hs.pos.y) + basis * Vector3(0, 0, hs.d / 2.0)
		var dx: float = hs.opts.get("door_x", 0.0) + (1.05 if posmod(seed >> 6, 2) == 0 else -1.05)
		dx = clampf(dx, -hs.w / 2.0 + 0.7, hs.w / 2.0 - 0.7)
		var at := front + basis * Vector3(dx, 0, 0.42)
		at.y = Topo.terrain(at.x, at.z)
		out.append({"pos": at, "kind": PROP_KINDS[posmod(seed >> 3, PROP_KINDS.size())], "dir": basis.z})
	return out


## Flowers in terracotta pots by a doorstep: one house in three, on the side of
## the door the wall props left free. What a Greek house kept instead of a flower
## bed - a pot or two of roses, violets or lilies against the plaster.
## [{pos, kind, count, dir}] - `dir` runs along the wall, to stand a second pot.
const FLOWER_POT_EVERY := 3
const POT_KINDS := ["rose", "violet", "lily"]

static func flower_pots(houses: Array) -> Array:
	var out := []
	for hs: Dictionary in houses:
		if not hs.opts.get("door", true):
			continue
		var s := hash(int(hs.opts.get("seed", 0)) * 41 + 3)
		if posmod(s, FLOWER_POT_EVERY) != 0:
			continue
		var basis := Basis.from_euler(Vector3(0, hs.yaw, 0))
		var front := Vector3(hs.pos.x, 0, hs.pos.y) + basis * Vector3(0, 0, hs.d / 2.0)
		# the side of the door a wall prop already took, if any: the pot goes to
		# the other one, so a bench and a flower pot never stand in each other
		var ps := hash(int(hs.opts.get("seed", 0)) * 7 + 11)
		var taken := 0.0
		if posmod(ps, 2) == 0:
			taken = 1.0 if posmod(ps >> 6, 2) == 0 else -1.0
		var side := -taken if taken != 0.0 else (1.0 if posmod(s >> 7, 2) == 0 else -1.0)
		var dx: float = clampf(float(hs.opts.get("door_x", 0.0)) + side * 0.98, -hs.w / 2.0 + 0.5, hs.w / 2.0 - 0.5)
		var at := front + basis * Vector3(dx, 0, 0.3)
		at.y = Topo.terrain(at.x, at.z)
		out.append({"pos": at, "kind": POT_KINDS[posmod(s >> 3, POT_KINDS.size())],
				"count": 1 + posmod(s >> 5, 2), "dir": basis.x})
	return out


## The pots themselves, into a kit of their own (built shadowless: a pot of
## flowers throws no shadow anyone sees, and the shadow pass would draw it again).
func _gardens(gk: MeshKit, houses: Array) -> void:
	var rng := RandomNumberGenerator.new()
	for p: Dictionary in flower_pots(houses):
		rng.seed = hash(int(float(p.pos.x) * 100.0) * 31 + int(float(p.pos.z) * 100.0))
		for i in int(p.count):
			var at: Vector3 = p.pos + (p.dir as Vector3) * (0.3 * float(i)) - (p.dir as Vector3) * (0.15 * float(int(p.count) - 1))
			Arch.flower_pot(gk, at, String(p.kind), rng)




## Wall lamps beside the doors of the back lanes: one house in nine, seeded, and
## never in the walked street's sight, so a night walk is a walk from one pool of
## lamplight to the next instead of a black corridor. [{pos, yaw}]
const LANE_LAMP_EVERY := 9
const LANE_LAMPS_MAX := 14

static func lane_lamps(houses: Array) -> Array:
	var out := []
	for hs: Dictionary in houses:
		if out.size() >= LANE_LAMPS_MAX:
			break
		if not hs.opts.get("door", false):
			continue
		var seed := hash(int(hs.opts.get("seed", 0)) * 29 + 11)
		if posmod(seed, LANE_LAMP_EVERY) != 0:
			continue
		var basis := Basis.from_euler(Vector3(0, hs.yaw, 0))
		# beside the door, on the plaster, a hand off the corner of the frame
		var at := Vector3(hs.pos.x, 0, hs.pos.y) + basis * Vector3(float(hs.opts.get("door_x", 0.0)) + 0.95, 0, hs.d / 2.0 + 0.07)
		at.y = Topo.surface(at.x, at.z)
		out.append({"pos": at, "yaw": hs.yaw})
	return out


## A second place to draw water: a well head in a back lane, on a terrace where
## the houses leave a gap, with a woman standing at it and her jar beside her.
## The one on the forecourt has the round and the dialogue; this one is what a
## lane needs - a corner where people come, not just a wall to walk past.
## {} when no spot along the terraces is free.
static func fountain_at(houses: Array) -> Dictionary:
	var runs := streets()
	for r in TERRACES_X.size():
		if r >= runs.size():
			break
		var run: PackedVector2Array = runs[r]
		var i := 14
		while i < run.size() - 10:
			var p := run[i]
			var next := run[mini(i + 1, run.size() - 1)]
			var t := (next - p).normalized()
			var side := Vector2(-t.y, t.x)
			for s: float in [1.0, -1.0]:
				var at := p + side * s * 1.55
				if Topo.terrain(at.x, at.y) < 2.6 or absf(at.y) > WALL_Z - 8.0:
					continue
				if Topo.is_reserved(at.x, at.y, 2.0) or on_house(houses, at.x, at.y, 0.9):
					continue
				return {"pos": Vector3(at.x, Topo.surface(at.x, at.y), at.y),
						"dir": Vector3(side.x * s, 0, side.y * s)}
			i += 7
	return {}


## The well head in the lane, with the woman who has come for water.
func _fountain(houses: Array) -> void:
	var spot := fountain_at(houses)
	if spot.is_empty():
		return
	var at: Vector3 = spot.pos
	var dir: Vector3 = spot.dir
	var kit := MeshKit.new()
	Arch.well_head(kit, at)
	add_child(kit.build("LaneWell"))
	var jar := Props.instance("amphora")
	jar.scale = Vector3.ONE * 0.8
	jar.position = at + dir * 0.75
	jar.position.y = Topo.surface(jar.position.x, jar.position.z) + 0.02
	add_child(jar)
	# the woman: standing with her hands on the rope, the way the carrier draws
	var woman: Npc = Npc.new()
	woman.name = "LaneCarrier"
	woman.npc_id = "water_carrier"
	woman.talkable = false
	woman.stops_for_player = false
	woman.solid = false
	woman.pose = "draw"
	woman.position = at + dir * 0.95
	woman.position.y = Topo.surface(woman.position.x, woman.position.z)  # the lane falls away from the curb
	# she stands on the far side and looks back at the curb: local -z must point
	# along -dir, so the yaw is atan2(dir.x, dir.z) and no half turn on top
	woman.rotation.y = atan2(dir.x, dir.z)
	add_child(woman)


func _ready() -> void:
	_atm = get_parent().get_node_or_null("Atmosphere")
	var kit := MeshKit.new()
	var glow := MeshKit.new()
	# door relief (straps, frames, rivets, hinges, handles) in a kit of its own:
	# three centimetres of bronze cast no shadow anyone sees, and the shadow pass
	# draws every triangle again - the door faces stay in `kit` and do cast
	var relief := MeshKit.new()
	var houses := plan()
	var cottage := _pick_cottage(houses)
	_lines_between(houses)
	if cottage:
		cottage["opts"]["cottage"] = true
	for hs: Dictionary in houses:
		_house(kit, glow, hs, relief)
	_walls(kit)
	_herms(kit, houses)
	_wall_props(kit, houses)
	add_child(kit.build("Backdrop"))
	add_child(preload("res://scripts/world/world.gd").shadowless(relief.build("DoorRelief")))
	# flowers in pots by the doorsteps, shadowless like the rest of the planting
	var garden := MeshKit.new()
	_gardens(garden, houses)
	add_child(preload("res://scripts/world/world.gd").shadowless(garden.build("FlowerPots", &"dirt")))
	_glow = glow.build("WindowGlow")
	add_child(_glow)
	_lanes(houses)
	_terraces(houses)
	_hearths(houses)
	_voices(houses)
	_lane_lamps_at(houses)
	_fountain(houses)
	var folk := LaneFolk.new()
	folk.name = "LaneFolk"
	folk.plan = houses
	folk.atm = _atm
	add_child(folk)
	var watch := WallWatch.new()
	watch.name = "WallWatch"
	watch.atm = _atm
	add_child(watch)
	if _cottage_lamp != null:
		_cottage_lamp.set_lit(false)


## The lamps of the back lanes, hung on the plaster beside a door. Their own
## process lights them with the town's dusk, like the cottage's one.
func _lane_lamps_at(houses: Array) -> void:
	for l: Dictionary in lane_lamps(houses):
		var lamp := WallLamp.new()
		lamp.position = l.pos + Vector3(0, 1.62, 0)
		lamp.rotation.y = l.yaw
		add_child(lamp)
		_lane_lamps.append(lamp)


## What goes on behind the walls: a hammer, a loom, a baby, a dog, a woman
## humming, each on its own house and its own clock.
func _voices(houses: Array) -> void:
	var voices := StreetVoices.new()
	voices.name = "Voices"
	voices.houses = houses
	add_child(voices)


func _house(kit: MeshKit, glow: MeshKit, hs: Dictionary, relief: MeshKit) -> void:
	var basis := Basis.from_euler(Vector3(0, hs.yaw, 0))
	var center := Vector3(hs.pos.x, 0, hs.pos.y)
	var lo := INF
	var hi := -INF
	for sx in [-0.5, 0.5]:
		for sz in [-0.5, 0.5]:
			var q := center + basis * Vector3(sx * hs.w, 0, sz * hs.d)
			var t := Topo.terrain(q.x, q.z)
			lo = minf(lo, t)
			hi = maxf(hi, t)
	var front := center + basis * Vector3(0, 0, hs.d / 2.0)
	# The house stands on its street, not on the highest corner of its plot: a
	# door hanging a metre over the lane is what makes a row of houses read as a
	# film set. The slope behind the house is taken up by the foundation, the way
	# a terraced town is cut into its hill.
	front.y = Topo.terrain(front.x, front.z)
	var opts: Dictionary = hs.opts.duplicate()
	# Facade detail is derived from the house's own seed and not drawn from
	# plan()'s sequence: the city must not shift by a metre because a door got a
	# frame. Two doors in five sit in a stone reveal, one in five stands open, and
	# most windows get a sill and shutters.
	var ds := hash(int(opts.get("seed", 0)))
	opts["recess"] = posmod(ds, 5) < 2
	opts["ajar"] = opts.get("door", false) and posmod(ds >> 2, 5) == 0
	opts["frames"] = posmod(ds >> 5, 3) != 0
	# the ground along the front is not flat either: a step or two by the door
	var door_at := front + basis * Vector3(float(opts.get("door_x", 0.0)), 0, 0.3)
	opts["steps"] = clampi(roundi((front.y - Topo.terrain(door_at.x, door_at.z)) / Arch.FLOOR_STEP), 0, 2)
	opts["drop"] = maxf(front.y - lo, 0.0) + 1.0
	opts["glow"] = glow
	opts["relief"] = relief
	opts["roof_trim"] = relief
	hs["front"] = front
	var xf := Transform3D(basis, front)
	if opts.seed in Homes.PLOTS:
		opts.sill = (hs.w * 0.5 + Arch.COTTAGE_DOOR * 0.5) * 0.5
		var info := Arch.cottage(kit, xf, hs.w, hs.d, hs.h, opts)
		var home := Homes.new()
		home.transform = xf
		home.name = Homes.PLOTS[opts.seed]
		add_child(home)
		_lane_lamps.append(home.furnish(hs, info, opts.sill, _smoke_plume(SMOKE_KINDS["puffs"])))
	elif opts.seed in [143662, 404309]:
		_workroom(kit, xf, hs, opts)
	elif opts.get("cottage", false):
		var info := Arch.cottage(kit, xf, hs.w, hs.d, hs.h, opts)
		_cottage_at = xf
		set_meta(&"room", AABB(Vector3(-hs.w * 0.5, 0, -hs.d), Vector3(hs.w, hs.h, hs.d)))
		set_meta(&"room_frame", xf.affine_inverse())
		_cottage_lamp = WallLamp.new()
		_cottage_lamp.name = "DoorLamp"
		_cottage_lamp.position = xf * (info["lamp"] as Vector3)
		_cottage_lamp.rotation.y = hs.yaw
		add_child(_cottage_lamp)
		_place_woman(xf, info, hs.yaw)
		# the room is not a cellar: a small warm light of its own
		var room := OmniLight3D.new()
		room.position = xf * Vector3(0, 1.7, -hs.d * 0.5)
		room.light_color = Color(1.0, 0.66, 0.35)
		room.omni_range = 5.0
		room.light_energy = 0.0
		room.set_script(preload("res://scripts/world/flicker.gd"))
		room.base_energy = 0.85
		room.amount = 0.2
		add_child(room)
	else:
		Arch.house(kit, xf, hs.w, hs.d, hs.h, opts)


## The woman of the house, standing on the new floor between the bench and the
## shelf, spinning wool. Her look (Figure.LOOKS) dresses her as a woman: hair,
## kerchief, long chiton, because an empty room with a bench in it could be anyone's.
func _place_woman(xf: Transform3D, info: Dictionary, yaw: float) -> void:
	var woman := Npc.new()
	woman.name = "CottageWoman"
	woman.npc_id = "cottage_woman"
	woman.talkable = false
	woman.stops_for_player = false
	woman.pose = "spin"
	woman.body_mat = "chiton"  # her own dye from Figure.LOOKS
	woman.position = xf * (info["woman"] as Vector3)
	woman.rotation.y = yaw
	add_child(woman)
	# she spins: distaff in the left hand, the spindle hanging from the right
	Spindle.hold_distaff(woman.joints)
	var spindle := Spindle.new()
	spindle.name = "Spindle"
	spindle.hand = Spindle.right_hand(woman.joints)
	add_child(spindle)
	_woman = woman

## The corner herms, batched into the city mesh: four boxes each.
func _herms(kit: MeshKit, houses: Array) -> void:
	for h: Dictionary in crossing_herms(houses):
		Arch.herm(kit, Arch.frame(h.pos, h.dir), 1.35)
	kit.xform = Transform3D.IDENTITY


## What the neighbours left by their walls, batched into the same mesh.
func _wall_props(kit: MeshKit, houses: Array) -> void:
	for p: Dictionary in wall_props(houses):
		var at: Vector3 = p.pos
		var xf := Transform3D(Basis(Vector3.UP, atan2(p.dir.x, p.dir.z)), at)
		kit.xform = xf
		match String(p.kind):
			"pithos":
				kit.lathe("clay", PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.26, 0.18), Vector2(0.28, 0.4),
						Vector2(0.22, 0.56), Vector2(0.17, 0.6)]), 8, Vector3.ZERO, 1.0, true)
			"basket":
				kit.lathe("basket", PackedVector2Array([Vector2(0.14, 0.0), Vector2(0.2, 0.2), Vector2(0.21, 0.26)]), 8,
						Vector3.ZERO, 2.0, true, "basket")
			"woodpile":
				for i in 4:
					kit.box("wood", Vector3(-0.42 + i * 0.28, 0.1, 0), Vector3(0.22, 0.2, 0.5), [])
				for i in 3:
					kit.box("wood", Vector3(-0.28 + i * 0.28, 0.3, 0), Vector3(0.22, 0.2, 0.5), [])
			"amphora":
				Props.amphora(kit)
			"quern":
				kit.box("limestone", Vector3(0, 0.06, 0), Vector3(0.56, 0.12, 0.44), [])
				kit.lathe("limestone", PackedVector2Array([Vector2(0.22, 0.12), Vector2(0.24, 0.2), Vector2(0.12, 0.24)]),
						10, Vector3.ZERO, 1.0, true)
				kit.box("wood", Vector3(0.28, 0.2, 0), Vector3(0.26, 0.04, 0.04), [])
			"jars":
				# a row of jars against the wall, the small jug in front
				for k in 3:
					kit.xform = xf * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.8 if k == 1 else 0.7)), Vector3(-0.42 + k * 0.42, 0, -0.06))
					Props.amphora(kit)
				kit.xform = xf
				kit.lathe("clay", PackedVector2Array([Vector2(0.06, 0.0), Vector2(0.1, 0.1), Vector2(0.05, 0.2), Vector2(0.06, 0.24)]),
						7, Vector3(0.2, 0, 0.22), 1.0, true)
			"washing":
				# two poles by the wall and a line between them, cloth hung over it
				for sx: float in [-0.75, 0.75]:
					kit.box("wood", Vector3(sx, 0.85, 0), Vector3(0.06, 1.7, 0.06), ["bottom"])
				kit.box("wood", Vector3(0, 1.62, 0), Vector3(1.56, 0.02, 0.02), [])
				for k in 3:
					var cx := -0.45 + k * 0.45
					var mat := "cloth" if k != 1 else "chiton_blue"
					kit.box(mat, Vector3(cx, 1.62 - 0.3 - k * 0.05, 0), Vector3(0.36, 0.6 + k * 0.1, 0.02), [])
			_:
				# a bench, built without a collider like the rest of the goods: the
				# streets of the backdrop are walked by the scripted route, and a
				# bench with a body in it stopped the bot dead on its way to the beach
				kit.box("limestone", Vector3(0, 0.42, 0), Vector3(1.2, 0.14, 0.5), ["bottom"])
				for sx: float in [1.0, -1.0]:
					kit.box("limestone", Vector3(sx * 0.3, 0.18, 0), Vector3(0.3, 0.36, 0.42), ["bottom"])
	kit.xform = Transform3D.IDENTITY


## Trodden earth between the rows, hugging the ground.
func _lanes(houses: Array) -> void:
	var kit := MeshKit.new()
	var pieces := lanes(houses)
	var row := PackedVector3Array()
	var detailed := false
	for i in pieces.size():
		var seg: Array = pieces[i]
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var side := (b - a).normalized().orthogonal() * LANE_HALF
		# Both strips use the very same edge, including the last bend into the kerb.
		if i == 0 or not a.is_equal_approx(pieces[i-1][1]):
			# Keep one subdivision count along the whole run to avoid T-junctions.
			detailed = _near_kerb(a)
			var last := i
			while not detailed and last < pieces.size():
				detailed = _near_kerb(pieces[last][1])
				last += 1
				if last < pieces.size() and not pieces[last-1][1].is_equal_approx(pieces[last][0]):
					break
			row = _lane_row(a, side, detailed)
		var end := side
		if i + 1 < pieces.size() and b.is_equal_approx(pieces[i+1][0]):
			end = (Vector2(pieces[i+1][1]) - a).normalized().orthogonal() * LANE_HALF
		var n := ceili(a.distance_to(b) / 0.65)
		for k in range(1, n + 1):
			var next := _lane_row(b, end, detailed) if k == n else _lane_row(a.lerp(b, float(k) / n), side, detailed)
			var strips := row.size() - 1
			for j in strips:
				var border := mini(j, strips - 1 - j)
				var mat := "earth" if border == 0 else "path"
				kit.color = Color("#d3c3a9") if border == 1 else Color.WHITE
				kit.quad(mat, row[j], next[j], next[j+1], row[j+1])
			row = next
	kit.color = Color.WHITE
	_kerb_stones(kit)
	var node := kit.build("Lanes")
	add_child(node)
	(node.get_node("Mesh") as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _near_kerb(center: Vector2) -> bool:
	return absf(center.x - JARS.CROSSING.x) < 5.0 and absf(center.y) <= 12.0


static func _lane_row(center: Vector2, side: Vector2, detailed: bool) -> PackedVector3Array:
	var row := PackedVector3Array()
	var crossing := _near_kerb(center)
	for j in 9:
		if not detailed and (j == 3 or j == 5):
			continue
		var f := j * 0.25 - 1.0
		if crossing:
			row.append(_lane_vertex(center, side, f))
		else:
			# Keep the full dirt width, then bury the shoulder in the terrain.
			var p := center + side * (f / 0.75)
			var rise := -0.018 if absf(f) == 1.0 else 0.045
			row.append(Vector3(p.x, Topo.mesh_height(p) + rise, p.y))
	return row


static func _lane_vertex(center: Vector2, side: Vector2, f: float) -> Vector3:
	var flare := 1.0 - smoothstep(0.0, 1.8, Topo.crossing_sample(center).x - Topo.STREET_HALF)
	var wear := sin(center.y * 3.1 + signf(f) * 1.7)
	var p := center + side * f * (1.0 + 0.21 * flare + 0.06 * wear)
	# Square the mouth to the kerb, even where the lane arrives obliquely.
	var axis := Topo.STREET[4] - Topo.STREET[3]
	var normal := Vector2(-axis.z, axis.x).normalized() * signf(center.y)
	p -= normal * (p - center).dot(normal) * flare
	var y := Topo.crossing_height(p)
	if absf(f) == 1.0:
		p += side * f * 0.22 * flare
		y = Topo.mesh_height(p) - 0.018
	return Vector3(p.x, y, p.y)


## Broken courses of worn stones thin out into the lane.
static func _kerb_stones(kit: MeshKit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7341
	var axis := Topo.STREET[4] - Topo.STREET[3]
	var along := Vector2(axis.x, axis.z).normalized()
	for s: float in [-1, 1]:
		var out := Vector2(-along.y, along.x) * s
		var mouth: Vector2 = CROSSING_RUN[3 if s < 0 else 4]
		var edge := mouth + out * (Topo.STREET_HALF - Topo.crossing_sample(mouth).x)
		for row in 4:
			var reach := 0.78 - row * 0.085
			var x := -reach + rng.randf_range(0.0, 0.11)
			while x < reach - 0.15:
				var width := minf(reach - x, rng.randf_range(0.26, 0.46) * (1.0 - row * 0.16))
				var depth := rng.randf_range(0.20, 0.26) * (1.0 - row * 0.15)
				var mid := edge + along * (x + width * 0.5) + out * (row * 0.256 + 0.125 + rng.randf_range(-0.02, 0.02))
				x += width + 0.012
				if rng.randf() < row * 0.245:
					continue
				var ring := PackedVector3Array()
				for corner: Vector2 in [Vector2(-0.5,-0.28), Vector2(-0.32,-0.5), Vector2(0.43,-0.5),
						Vector2(0.5,0.31), Vector2(0.31,0.5), Vector2(-0.43,0.49)]:
					var p := mid + along * width * corner.x + out * depth * (corner.y + rng.randf_range(-0.08, 0.08))
					ring.append(Vector3(p.x, Topo.crossing_height(p) + 0.032 - row * 0.005, p.y))
				if s > 0:
					ring.reverse()
				kit.color = Color.WHITE.lerp(Color("#947b60"), rng.randf_range(0.08, 0.29) + row * 0.15)
				var c := Vector3(mid.x, Topo.crossing_height(mid) + 0.044, mid.y)
				for i in ring.size():
					var a := ring[i]
					var b := ring[(i+1) % ring.size()]
					kit.tri("limestone", c, a, b, mid, Vector2(a.x,a.z), Vector2(b.x,b.z))
					kit.quad("limestone", b, a, a - Vector3.UP * 0.09, b - Vector3.UP * 0.09)
	kit.color = Color.WHITE


## Retaining walls along the downhill edge of each terrace street (left open
## where a stepped lane comes through), and stone steps down the steep lanes.
## The retaining walls along the downhill side of the terrace streets, where
## the ground falls away: [{centre (x, z), along (unit), length, top, foot}].
## The porches read it too: a scene in the trough behind one of these sinks.
static func terrace_walls(houses: Array) -> Array:
	var out := []
	var stair_runs := stairs()
	for run: PackedVector2Array in streets():
		for i in run.size() - 1:
			var a := run[i]
			var b := run[i + 1]
			var m := (a + b) / 2.0
			if not _lane_ok(houses, m) or _dist_to(stair_runs, m) < 2.2:
				continue
			var t := (b - a).normalized()
			var down := Vector2(t.y, -t.x)
			if down.x < 0.0:
				down = -down  # east, downhill
			var e := m + down * (LANE_HALF + 0.2)
			var top := Topo.terrain(m.x, m.y) + 0.35
			var foot := Topo.terrain(e.x + down.x * 0.8, e.y + down.y * 0.8)
			if top - foot < 0.5:
				continue  # the ground hardly falls here: no wall needed
			out.append({"centre": e, "along": t, "length": a.distance_to(b) + 0.08, "top": top, "foot": foot})
	return out


## How far p (x, z) is from the nearest retaining wall's face line.
static func terrace_wall_distance(walls: Array, p: Vector2) -> float:
	var best := INF
	for w: Dictionary in walls:
		var c: Vector2 = w.centre
		var t: Vector2 = w.along
		var u := clampf((p - c).dot(t), -float(w.length) / 2.0, float(w.length) / 2.0)
		best = minf(best, p.distance_to(c + t * u))
	return best


func _terraces(houses: Array) -> void:
	var kit := MeshKit.new()
	var stair_runs := stairs()
	for w: Dictionary in terrace_walls(houses):
		var e: Vector2 = w.centre
		var t: Vector2 = w.along
		var top := float(w.top)
		var foot := float(w.foot)
		kit.xform = Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), Vector3(e.x, (top + foot - 0.4) / 2.0, e.y))
		kit.solid_box("limestone", Vector3.ZERO, Vector3(float(w.length), top - foot + 0.4, 0.45), ["bottom"])
	for run: PackedVector2Array in stair_runs:
		for i in run.size() - 1:
			var a := run[i]
			var b := run[i + 1]
			var t := (b - a).normalized()
			var n := int(a.distance_to(b) / 1.1)
			for k in n:
				var p := a.lerp(b, (k + 0.5) / n)
				var q := p + t * 1.1
				var drop := Topo.terrain(p.x, p.y) - Topo.terrain(q.x, q.y)
				if drop < 0.15 or not _lane_ok(houses, p):
					continue
				kit.xform = Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), Vector3(p.x, Topo.terrain(p.x, p.y) + 0.02, p.y))
				kit.box("limestone", Vector3.ZERO, Vector3(0.3, 0.16, LANE_HALF * 2.0), ["bottom"])
	kit.xform = Transform3D.IDENTITY
	add_child(kit.build("Terraces"))


## Three hearths, three smokes, so the roofs do not all breathe alike:
## "wisp" - dry wood under a pot: a thin pale thread that climbs high and
##   leans with the breeze;
## "thick" - green wood or dung cakes smouldering: a dark, slow, heavy plume
##   that spreads wide and does not climb far;
## "puffs" - an oven being fed: brownish smoke that comes in bursts, a puff
##   and a pause, each time someone throws in brushwood.
## colour at the mouth and as it thins, size of a puff, how many, how long they
## live, how fast they rise, how wide they spread, how hard the breeze leans
## them, and how much they come in bursts (0 a steady stream).
## Colours are linear (the particles' vertex colour): 0.2 shows as a mid grey.
const SMOKE_KINDS := {
	"wisp": {"near": Color(0.36, 0.36, 0.36), "far": Color(0.26, 0.26, 0.27), "size": 0.3, "amount": 24,
		"life": 5.5, "rise": Vector2(0.4, 0.6), "spread": 7.0, "lean": 0.32, "bursts": 0.0},
	"thick": {"near": Color(0.035, 0.033, 0.03), "far": Color(0.09, 0.085, 0.08), "size": 0.62, "amount": 18,
		"life": 4.0, "rise": Vector2(0.15, 0.3), "spread": 30.0, "lean": 0.12, "bursts": 0.0},
	"puffs": {"near": Color(0.16, 0.1, 0.06), "far": Color(0.14, 0.11, 0.085), "size": 0.42, "amount": 14,
		"life": 3.6, "rise": Vector2(0.3, 0.55), "spread": 22.0, "lean": 0.2, "bursts": 0.7},
}


## Which smoke a house's hearth gives: from the house's own seed, not from
## plan()'s rng, so the city does not shift.
static func smoke_kind(hs: Dictionary) -> String:
	var kinds := SMOKE_KINDS.keys()
	return kinds[posmod(hash(int(hs.opts.get("seed", 0))) >> 9, kinds.size())]


## The houses that smoke: every SMOKE_EVERY-th, as _hearths builds them.
static func smoking(houses: Array) -> Array:
	var out := []
	for i in houses.size():
		if i % SMOKE_EVERY == 3:
			out.append(houses[i])
	return out


## Smoke from the hearths under some roofs, through the day.
func _hearths(houses: Array) -> void:
	var pots := MeshKit.new()
	for hs: Dictionary in smoking(houses):
		if hs.opts.seed in Homes.PLOTS:
			continue
		var basis := Basis.from_euler(Vector3(0, hs.yaw, 0))
		var gable: bool = hs.opts.roof == "gable"
		var ridge := minf(hs.d * 0.22, 1.4) if gable else 0.0
		var base: Vector3 = hs.front + basis * Vector3(hs.w * 0.25, hs.h + ridge, -hs.d / 2.0)
		# no chimneys: a terracotta smoke pot astride the ridge tiles, or on a flat
		# roof a smoke hole with a clay rim; the smoke leaves from its mouth
		var mouth := 0.55 if gable else 0.16
		if gable:
			pots.lathe("clay", PackedVector2Array([Vector2(0.24, -0.15), Vector2(0.2, 0.3), Vector2(0.15, 0.5), Vector2(0.17, mouth)]), 7,
					base, 2.0, false, "dark", true)
		else:
			pots.lathe("clay", PackedVector2Array([Vector2(0.4, -0.05), Vector2(0.36, mouth)]), 8, base, 2.0, false, "dark", true)
		var smoke := _smoke_plume(SMOKE_KINDS[smoke_kind(hs)])
		smoke.set_meta(&"kind", smoke_kind(hs))
		smoke.position = base + Vector3(0, mouth, 0)
		add_child(smoke)
		_smoke.append(smoke)
	add_child(pots.build("SmokePots"))


## One plume of the given kind (SMOKE_KINDS).
static func _smoke_plume(k: Dictionary) -> GPUParticles3D:
	var smoke := Lamp._make_flame(float(k.size))
	var pm: ParticleProcessMaterial = smoke.process_material
	var g := Gradient.new()
	g.set_color(0, k.near)
	g.set_color(1, k.far)
	(pm.color_ramp as GradientTexture1D).gradient = g
	var rise: Vector2 = k.rise
	pm.initial_velocity_min = rise.x
	pm.initial_velocity_max = rise.y
	pm.spread = float(k.spread)
	# the breeze off the strait leans it inland, the way the swell rolls (Sea.ONSHORE)
	pm.gravity = Vector3(Sea.ONSHORE.x, 0, Sea.ONSHORE.y) * float(k.lean) + Vector3(0, 0.1, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	# each puff swells as it rises, then shrinks away: a ragged plume, not a column
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.4))
	curve.add_point(Vector2(0.5, 1.0))
	curve.add_point(Vector2(1.0, 0.2))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var soot := ShaderMaterial.new()
	soot.shader = preload("res://assets/shaders/psx_smoke.gdshader")
	smoke.draw_pass_1.surface_set_material(0, soot)
	smoke.amount = int(k.amount)
	smoke.lifetime = float(k.life)
	smoke.explosiveness = float(k.bursts)
	smoke.randomness = 0.3
	smoke.visibility_aabb = AABB(Vector3(-3, 0, -3), Vector3(6, 7, 6))
	smoke.emitting = true
	smoke.visible = true
	return smoke


## The house nearest the sea on the right hand as you come down: the one you can
## walk into. Chosen as the easternmost house on the +z side, so it is always the
## same house whatever the city grows into.
func _pick_cottage(houses: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_x := -INF
	for hs: Dictionary in houses:
		var z: float = hs.pos.y
		if z < 0.0:
			continue
		if hs.pos.x > best_x:
			best_x = hs.pos.x
			best = hs
	return best


func _process(_delta: float) -> void:
	var hour: float = _atm.t if _atm else 0.0
	_glow.visible = hour >= GLOW_FROM
	var dry := Weather.wet_now(hour) < 0.05
	var wind := Weather.grass_wind(Weather.now(hour), Weather.gust(Weather.clock))
	for i in _linen.size():
		var panel := _linen[i]
		Weather.settle(panel, dry)
		if panel.visible:
			panel.rotation.x = sin(floorf(Weather.clock * 15) / 15.0 * 2.2 + i) * 0.15 * wind
	var dusk := hour >= WallLamp.DUSK
	if _last_dusk != int(dusk):
		_last_dusk = int(dusk)
		if _cottage_lamp != null:
			_cottage_lamp.set_lit(dusk)
		for lamp: WallLamp in _lane_lamps:
			lamp.set_lit(dusk)
	var day := hour < 0.95
	if _last_day == int(day):
		return
	_last_day = int(day)
	for s in _smoke:
		if s.emitting != day:
			s.emitting = day


## The town wall's run along x, its segment length, and every how many segments
## a tower stands.
const WALL_X0 := -110.0
const WALL_X1 := 62.0
const WALL_SEG := 10.0
const TOWER_EVERY := 4
## A tower's footprint (square), and how far its flat roof stands over the top
## of the curtain on either side: on a slope the uphill curtain used to rise
## over the roof, and a sentry stood in a pit below the wall walk.
const TOWER_SIZE := 6.0
const TOWER_OVER := 1.5
## How far the curtain's top stands over the higher of its two ends.
const CURTAIN_UP := 4.0


func _walls(kit: MeshKit) -> void:
	for side: float in [1.0, -1.0]:
		var x := WALL_X0
		while x < WALL_X1:
			var x2 := x + WALL_SEG
			var a := Vector3(x, Topo.terrain(x, side * WALL_Z), side * WALL_Z)
			var b := Vector3(x2, Topo.terrain(x2, side * WALL_Z), side * WALL_Z)
			var base := minf(a.y, b.y) - 1.5
			var top := maxf(a.y, b.y) + CURTAIN_UP
			kit.solid_box("limestone", Vector3((x + x2) / 2.0, (base + top) / 2.0, side * WALL_Z), Vector3(10.2, top - base, 1.8), ["bottom"])
			x = x2
	for t: Vector3 in wall_towers():
		var tb := Topo.terrain(t.x, t.z) - 1.5
		var body := t.y - 0.25 - tb
		kit.solid_box("limestone", Vector3(t.x, tb + body / 2.0, t.z), Vector3(TOWER_SIZE, body, TOWER_SIZE), ["bottom"])
		kit.box("roof", Vector3(t.x, t.y - 0.125, t.z), Vector3(TOWER_SIZE + 0.4, 0.25, TOWER_SIZE + 0.4), ["bottom"])


## The towers of the town wall: the middle of each flat roof, as _walls builds
## them. The night watch (WallWatch) stands on these.
static func wall_towers() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for side: float in [1.0, -1.0]:
		var x := WALL_X0
		var seg := 0
		while x < WALL_X1:
			if seg % TOWER_EVERY == 0:
				# over the curtain on both sides: each reaches its higher end + CURTAIN_UP
				var z := side * WALL_Z
				var high := Topo.terrain(x, z)
				for dx: float in [-WALL_SEG, WALL_SEG]:
					if x + dx >= WALL_X0 - 0.01 and x + dx <= WALL_X1 + WALL_SEG:
						high = maxf(high, Topo.terrain(x + dx, z))
				out.append(Vector3(x, high + CURTAIN_UP + TOWER_OVER, z))
			x += WALL_SEG
			seg += 1
	return out


## The hearth plumes (WeatherTown thins them in the rain).
func smokes() -> Array[GPUParticles3D]:
	return _smoke


## Two small workshops off the lanes. Keep the centre clear from sill to bench.
func _workroom(kit: MeshKit, xf: Transform3D, hs: Dictionary, opts: Dictionary) -> void:
	var info := Arch.cottage(kit, xf, hs.w, hs.d, hs.h, opts)
	var joiner: bool = opts.seed == 143662
	var space := Node3D.new()
	space.name = "Joiner" if joiner else "BasketMaker"
	space.set_meta(&"room", AABB(Vector3(-hs.w / 2, 0, -hs.d), Vector3(hs.w, hs.h, hs.d)))
	space.set_meta(&"room_frame", xf.affine_inverse())
	space.transform = xf
	add_child(space)
	var lamp := WallLamp.new()
	lamp.position = info.lamp
	space.add_child(lamp)
	_lane_lamps.append(lamp)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.6, -hs.d * 0.55)
	light.light_color = Color("#ffcd95")
	light.light_energy = 0.8
	light.omni_range = 5.2
	space.add_child(light)
	var bench := MeshKit.new()
	var z: float = -hs.d + 1.1
	var y: float = info.floor
	# Pigment band, hanging pegs and low shelves in the alcoves.
	for side: float in [-1, 1]:
		var edge: float = side * (hs.w / 2 - Arch.COTTAGE_WALL - 0.02)
		bench.box("awning_red", Vector3(edge, y + 1.15, -hs.d / 2), Vector3(0.035, 0.14, hs.d - 0.64), [])
		bench.box("wood", Vector3(edge - side * 0.19, y + 1.5, z + 0.79), Vector3(0.4, 0.07, 1.8), [])
		for j in 3:
			var jar := Vector3(edge - side * 0.2, y + 1.54, z + j * 0.51 + 0.18)
			bench.lathe("clay", [Vector2(0.08, 0), Vector2(0.15, 0.18), Vector2(0.07, 0.31), Vector2(0.09, 0.35)], 8, jar, 1, true, "dark")
	bench.box("awning_red", Vector3(0, y + 1.15, z - 0.756), Vector3(hs.w - 0.64, 0.14, 0.035), [])
	bench.box("wood", Vector3(0, y + 1.37, z - 0.67), Vector3(3.1, 0.11, 0.12), [])
	bench.box("wood", Vector3(0, y + 0.32, z - 0.67), Vector3(3.1, 0.11, 0.12), [])
	bench.solid_box("wood", Vector3(0, y + 0.75, z), Vector3(2.6, 0.12, 0.85), [])
	for side: float in [-1, 1]:
		bench.solid_box("wood", Vector3(side, y + 0.35, z), Vector3(0.15, 0.7, 0.68))
	for i in 4:
		var x: float = [-1.03, -0.52, 0.28, 0.87][i]
		if joiner:
			bench.xform = Transform3D(Basis(Vector3.UP, sin(i * 2.0 + 1.0) * 0.75), Vector3(x, y + 0.85, z))
			bench.box("wood", Vector3.ZERO, Vector3(0.06, 0.065, 0.52), [])
			bench.box("lead", Vector3(0, 0.02, -0.22), Vector3(0.22 if i % 2 == 0 else 0.09, 0.11, 0.12), [])
			bench.xform = Transform3D.IDENTITY
			var length: float = [1.32, 1.75, 1.69, 1.43][i]
			bench.box("wood", Vector3(x, y + 0.38 + length / 2, z - 0.57), Vector3(0.23, length, 0.09), [])
			bench.box("bronze", Vector3(x, y + 1.39, z - 0.51), Vector3(0.06, 0.06, 0.05), [])
			for j in 3:
				bench.xform = Transform3D(Basis(Vector3.UP, sin(i + j) * 0.7), Vector3(x + 0.16, y + 0.82, z + j * 0.08))
				bench.box("bone", Vector3.ZERO, Vector3(0.13, 0.014, 0.028), [])
			bench.xform = Transform3D.IDENTITY
		else:
			var r: float = [0.2, 0.135, 0.26, 0.18][i]
			bench.lathe("basket", [Vector2(r * 0.73, 0), Vector2(r, r * 1.4), Vector2(r, r * 1.52)], 10, Vector3(x, y + 0.81, z), 2, true, "dark")
			if i != 1 and i != 2:
				Props.beam_chain(bench, "basket", [Vector3(x - r, y + 0.8 + r * 1.5, z), Vector3(x, y + 0.88 + r * 2.45, z), Vector3(x + r, y + 0.8 + r * 1.5, z)], 0.023)
			for j in 9:
				bench.box("steppe", Vector3(x + 0.025 * j, y + 1.12, z - 0.56), Vector3(0.018, 1.48 + 0.1 * sin(j), 0.018))
			bench.box("basket", Vector3(x + 0.1, y + 1.34, z - 0.56), Vector3(0.26, 0.08, 0.06), [])
	space.add_child(bench.build("Bench"))


var _linen: Array[Node3D] = []


func _lines_between(houses: Array) -> void:
	var anchors := {}
	for hs: Dictionary in houses:
		var seed: int = hs.opts.seed
		if seed not in [140578, 141581, 140763, 141753, 146295, 142316, 404309, 405298]:
			continue
		var point: Vector3 = Vector3(hs.pos.x, 0, hs.pos.y) + Basis(Vector3.UP, hs.yaw).z * (hs.d * 0.5)
		point.y = Topo.terrain(point.x, point.z) + 2.98
		anchors[seed] = point
	var rope := MeshKit.new()
	for pair: Array in [[140578, 141581], [140763, 141753], [146295, 142316], [404309, 405298]]:
		if not anchors.has(pair[0]) or not anchors.has(pair[1]):
			continue
		var start: Vector3 = anchors[pair[0]]
		var end: Vector3 = anchors[pair[1]]
		var axis := start.direction_to(end)
		var normal := axis.cross(Vector3.UP).normalized()
		var base := Basis(axis, normal.cross(axis), normal)
		rope.xform = Transform3D(base, start.lerp(end, 0.5))
		rope.box("wood", Vector3.ZERO, Vector3(start.distance_to(end) + 0.08, 0.025, 0.025), [])
		for i in 3:
			var cloth := MeshKit.new()
			var height := 0.59 + i * 0.075
			for j in 6:
				cloth.xform = Transform3D(Basis(Vector3.UP, 0.28 if j % 2 else -0.28), Vector3((j - 2.5) * 0.09, 0, 0))
				cloth.box(["cloth", "chiton_blue", "awning_red"][i], Vector3(0, -height / 2, 0), Vector3(0.095, height, 0.013), [])
			var panel := cloth.build("Laundry")
			panel.transform = Transform3D(base, start.lerp(end, 0.22 + 0.28 * i))
			add_child(panel)
			_linen.append(panel)
	if not rope.is_empty():
		add_child(rope.build("Clotheslines"))
