class_name Topo
extends RefCounted
## Layout and ground height of the whole slice, in one place. Pure functions:
## terrain, buildings and props all ask here, so nothing floats or sinks.
##
## Axes: +x is east (towards the strait), y is up, sea level is y = 0.
## The hill (acropolis, cf. Mount Mithridates) is in the west, the city steps
## down eastwards to the shore.

const SEA_LEVEL := 0.0

## Street centerline: Vector3(x, height, z). Steep segments get stairs.
const STREET: Array[Vector3] = [
	Vector3(-80, 27.5, 0.0),
	Vector3(-66, 21.5, 1.0),
	Vector3(-62, 21.0, 1.5),
	Vector3(-52, 17.5, -1.0),
	Vector3(-40, 15.5, 0.5),
	Vector3(-30, 12.0, 2.0),
	Vector3(-18, 10.5, 0.5),
	Vector3(-8, 7.0, -1.0),
	Vector3(2, 5.5, 0.0),
	Vector3(9, 5.0, 0.0),
]
const STREET_HALF := 2.2
const CROSSING_RUN := [Vector2(-43.8, -9.1), Vector2(-44.5, -8.0), Vector2(-45.7, -5.5), Vector2(-46.85, -2.45),
		Vector2(-46.72, 1.82), Vector2(-46.57, 4.5), Vector2(-46.0, 7.0), Vector2(-45.42, 9.5)]
const STAIR_SLOPE := 0.22

const HILL_CENTER := Vector2(-90, 0)
const HILL_HALF := Vector2(9, 8)
const HILL_H := 27.5
const HILL_PLATFORM_TOP := 28.1

const AGORA_CENTER := Vector2(22, 0)
const AGORA_HALF := Vector2(13, 11)
const AGORA_H := 5.0
## The forecourt: where the street widens into a square before the agora, from
## the last houses (x 3) to the agora's west edge, as wide as the agora. Its
## pavement keeps the street's own height at each x, so it meets the street and
## the agora (street_height(9) = AGORA_H) with no step. South of the street
## the mule's yard takes the ground, on its own earth and grass. Rect2: (x, z)
## and size.
const FORECOURTS: Array[Rect2] = [Rect2(3.0, -11.0, 6.0, 11.0)]

## The Royal Kurgan out on the steppe below the park (royal_kurgan.gd): a level
## terrace cut into the west slope of the hill for the tomb and its mound.
const KURGAN_CENTER := Vector2(-153.0, 52.0)
const KURGAN_PAD := Vector2(23.0, 23.0)
const KURGAN_H := 22.4
const KURGAN_FALLOFF := 6.0
const SANCT_CENTER := Vector2(46, -27)
const SANCT_HALF := Vector2(8, 7)
const SANCT_H := 8.5
## A courtyard house south of the agora that you can walk into, reached by a
## footpath through a gap in the agora's south parapet.
const HOUSE_CENTER := Vector2(26, 21.5)
const HOUSE_HALF := Vector2(6.5, 5.5)
const HOUSE_H := AGORA_H
const LANE: Array[Vector3] = [Vector3(26, AGORA_H, 10.4), Vector3(26, AGORA_H, 16.2)]
const LANE_HALF := 1.0
## A wooden pier from the beach north of the fisherman's camp out into the
## strait, with a merchant ship moored alongside. The deck is level; the land
## end starts where the sand is low enough to pass under it.
const PIER_Z := -6.0
const PIER_HALF := 1.3
const PIER_H := 2.4  # above the highest surf crests (about 2.3 m inshore)
const PIER_OUT := 20.0  # deck length beyond the waterline
## Where the walk to the pier leaves the way down to the beach.
const PIER_FROM := Vector2(56.0, 6.0)
## Fisherman's camp on the beach below the agora.
const CAMP_CENTER := Vector2(66.5, 14.0)
const CAMP_HALF := Vector2(5.5, 4.0)

## Stair from the agora's north-east corner (past the stoa's end) up to the sanctuary terrace.
const SANCT_STAIR: Array[Vector3] = [Vector3(34, 5.0, -10.5), Vector3(40.5, 8.5, -19.6)]
const SANCT_STAIR_HALF := 1.6

## Ground height along x, before street/plaza pads. Linear between points:
## low-poly creases are part of the look.
const _PROFILE: Array[Vector2] = [
	Vector2(-900, 4), Vector2(-300, 10), Vector2(-160, 18), Vector2(-115, 24), Vector2(-98, 27.5),
	Vector2(-80, 27.5), Vector2(-66, 21.5), Vector2(-62, 21), Vector2(-52, 17.5), Vector2(-40, 15.5), Vector2(-30, 12),
	Vector2(-18, 10.5), Vector2(-8, 7), Vector2(2, 5.5), Vector2(9, 5), Vector2(36, 5),
	Vector2(48, 4.2), Vector2(58, 2.6), Vector2(66, 0.8), Vector2(74, -1.6), Vector2(90, -5),
	Vector2(140, -9), Vector2(2000, -12),
]

static var _noise: FastNoiseLite


static func _n() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 413
		_noise.frequency = 0.012
		_noise.fractal_octaves = 3
	return _noise


static func profile(x: float) -> float:
	for i in _PROFILE.size() - 1:
		var a := _PROFILE[i]
		var b := _PROFILE[i + 1]
		if x <= b.x:
			return lerpf(a.y, b.y, clampf((x - a.x) / (b.x - a.x), 0, 1))
	return _PROFILE[-1].y


## Coastline wobble so the shore is not a straight line.
static func coast_shift(z: float) -> float:
	return 6.0 * sin(z * 0.021) + 4.0 * sin(z * 0.057 + 1.3)


static func natural(x: float, z: float) -> float:
	var shore := smoothstep(25.0, 60.0, x)
	var xs := x - coast_shift(z) * shore
	# Two shallow coves outside the landing and the salt works.
	if absf(z) > 26 and absf(z) < 70 and xs > 60 and xs < 86:
		var beach := smoothstep(60, 67, xs) * (1.0 - smoothstep(74, 86, xs))
		var envelope := smoothstep(26, 34, absf(z)) * (1.0 - smoothstep(58, 70, absf(z)))
		xs += beach * envelope * (1.25 * sin(z * 0.39) + 0.45 * cos(z * 0.82))
	var h := profile(xs)
	# The city sits in a shallow bowl: ground rises away from the street axis.
	var side := maxf(0.0, absf(z) - 10.0) * 0.07 * (1.0 - smoothstep(40.0, 72.0, xs))
	h += side
	h += 2.0 * exp(-((x + 100.0) ** 2 + z * z) / 700.0)
	var amp := 1.6 if xs < 60.0 else 0.6
	h += _n().get_noise_2d(x, z) * amp * smoothstep(0.0, 14.0, absf(z))
	return h


static func in_forecourt(x: float, z: float, margin: float = 0.0) -> bool:
	for r: Rect2 in FORECOURTS:
		if x >= r.position.x - margin and x <= r.end.x + margin and z >= r.position.y - margin and z <= r.end.y + margin:
			return true
	return false


## The forecourt's pavement height: the street's, so the two are one surface.
static func forecourt_height(x: float) -> float:
	return street_height(clampf(x, FORECOURTS[0].position.x, FORECOURTS[0].end.x))


static func _rect_weight(x: float, z: float, c: Vector2, half: Vector2, falloff: float) -> float:
	var dx := maxf(absf(x - c.x) - half.x, 0.0)
	var dz := maxf(absf(z - c.y) - half.y, 0.0)
	return 1.0 - smoothstep(0.0, falloff, sqrt(dx * dx + dz * dz))


## Returns Vector3(distance, height on the segment, t) for the closest segment point.
static func _segment(x: float, z: float, a: Vector3, b: Vector3) -> Vector3:
	var p := Vector2(x, z)
	var pa := Vector2(a.x, a.z)
	var pb := Vector2(b.x, b.z)
	var ab := pb - pa
	var t := clampf((p - pa).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var q := pa + ab * t
	return Vector3(p.distance_to(q), lerpf(a.y, b.y, t), t)


static func _apply_path(h: float, x: float, z: float, path: Array[Vector3], half: float, falloff: float, sink: float) -> float:
	var best_d := INF
	var best_h := h
	for i in path.size() - 1:
		var s := _segment(x, z, path[i], path[i + 1])
		if s.x < best_d:
			best_d = s.x
			best_h = s.y
	var w := 1.0 - smoothstep(half, half + falloff, best_d)
	return lerpf(h, best_h - sink, w)


## Terrain height (the dirt/grass mesh). Paved areas sit slightly above it.
static func terrain(x: float, z: float) -> float:
	var h := natural(x, z)
	h = lerpf(h, HILL_H - 0.3, _rect_weight(x, z, HILL_CENTER, HILL_HALF, 7.0))
	h = _apply_path(h, x, z, STREET, STREET_HALF + 1.5, 4.0, 0.25)
	h = lerpf(h, AGORA_H - 0.25, _rect_weight(x, z, AGORA_CENTER, AGORA_HALF, 6.0))
	for r: Rect2 in FORECOURTS:
		h = minf(h, lerpf(h, forecourt_height(x) - 0.25, _rect_weight(x, z, r.get_center(), r.size / 2.0, 3.0)))
	h = lerpf(h, HOUSE_H - 0.25, _rect_weight(x, z, HOUSE_CENTER, HOUSE_HALF, 4.0))
	h = _apply_path(h, x, z, LANE, LANE_HALF + 1.0, 2.0, 0.25)
	h = _apply_path(h, x, z, SANCT_STAIR, SANCT_STAIR_HALF + 1.0, 2.0, 0.25)
	h = lerpf(h, SANCT_H - 0.25, _rect_weight(x, z, SANCT_CENTER, SANCT_HALF, 3.0))
	h = lerpf(h, KURGAN_H, _rect_weight(x, z, KURGAN_CENTER, KURGAN_PAD, KURGAN_FALLOFF))
	return h


const GATE_X := -86.0
const PARK_WALK_Z := 19.0
const PARK_WEST := -96.0
const PARK_EAST := -71.0
const PARK_CROSS := [-92.0, -78.0]
const PARK_INNER := 12.4
const PARK_OUTER := 30.4


## Cut the mesh under paving, keeping the uncut centreline for the walks.
static func grid_height(x: float, z: float) -> float:
	var y := terrain(x, z)
	if x < PARK_WEST - 2 or x > PARK_EAST + 2 or absf(z) < HILL_HALF.y or absf(z) > PARK_OUTER + 3:
		return y
	if absf(x - GATE_X) <= 2.0 and absf(z) <= PARK_WALK_Z + 2.0:
		y = minf(y, terrain(GATE_X, z) - 0.22)
	if absf(absf(z) - PARK_WALK_Z) <= 2.5:
		y = minf(y, terrain(x, signf(z) * PARK_WALK_Z) - 0.18)
	if absf(absf(z) - PARK_OUTER) <= 2.7 and x >= PARK_CROSS[0] - 2 and x <= PARK_CROSS[1] + 2:
		y = minf(y, terrain(x, signf(z) * PARK_OUTER) - 0.18)
	if absf(z) >= PARK_INNER - 1.5 and absf(z) <= PARK_OUTER + 1.5:
		for cx: float in PARK_CROSS:
			if absf(x - cx) <= 2.0:
				# The eastern path sits on a grid line. A third of its uphill
				# edge height comes from the next vertex three metres away.
				var depth := 0.22
				if x == cx:
					depth += maxf(0.0, terrain(x - 3.0, z) - terrain(cx, z) - 0.18) * 0.5
				y = minf(y, terrain(cx, z) - depth)
	return y


## Reuse the fixed grid corners across adjacent lane strips and plant roots.
static var _grid_corners := {}


static func _corner(p: Vector2) -> float:
	if not _grid_corners.has(p):
		_grid_corners[p] = grid_height(p.x, p.y)
	return _grid_corners[p]


## Interpolate the same two triangles as Terrain in the city's three-metre grid.
static func mesh_height(p: Vector2) -> float:
	var origin := (p / 3.0).floor() * 3.0
	var uv := (p - origin) / 3.0
	var step := 3.0
	if uv.x + uv.y > 1.0:
		origin += Vector2.ONE * step
		uv = Vector2.ONE - uv
		step = -step
	return _corner(origin) * (1.0 - uv.x - uv.y) + _corner(origin + Vector2(step, 0)) * uv.x + _corner(origin + Vector2(0, step)) * uv.y


## Project onto the same sloping plane as Arch.path, including its lateral offset.
static func crossing_sample(p: Vector2) -> Vector3:
	return _segment(p.x, p.y, STREET[3], STREET[4])


static func crossing_height(p: Vector2) -> float:
	var sample := crossing_sample(p)
	var edge := sample.x - STREET_HALF
	if edge <= 0.0:
		return sample.y - 0.012
	return lerpf(sample.y - 0.012, mesh_height(p) + 0.045, smoothstep(0.0, 1.45, edge))


## Street centerline height at a given x (the street runs west to east).
static func street_height(x: float) -> float:
	if x <= STREET[0].x:
		return STREET[0].y
	for i in STREET.size() - 1:
		var a := STREET[i]
		var b := STREET[i + 1]
		if x <= b.x:
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return STREET[-1].y


static func street_z(x: float) -> float:
	if x <= STREET[0].x:
		return STREET[0].z
	for i in STREET.size() - 1:
		var a := STREET[i]
		var b := STREET[i + 1]
		if x <= b.x:
			return lerpf(a.z, b.z, (x - a.x) / (b.x - a.x))
	return STREET[-1].z


## x where the terrain goes below sea level at this z (first crossing from the
## city side). The sea shader foams along it; Nature's boundary follows it too.
static func waterline_x(z: float) -> float:
	var x := 30.0
	while x < 200.0 and terrain(x, z) > SEA_LEVEL:
		x += 0.5
	# refine between the last dry and first wet sample
	var lo := x - 0.5
	var hi := x
	for i in 8:
		var mid := (lo + hi) * 0.5
		if terrain(mid, z) > SEA_LEVEL:
			lo = mid
		else:
			hi = mid
	return hi


static func in_rect(x: float, z: float, c: Vector2, half: Vector2, margin: float = 0.0) -> bool:
	return absf(x - c.x) <= half.x + margin and absf(z - c.y) <= half.y + margin


## The lowest ground within r of (x, z): where a trunk on a slope must start,
## or its downhill side stands on air.
static func lowest_ground(x: float, z: float, r: float) -> float:
	var low := terrain(x, z)
	for k in 8:
		var a := TAU * float(k) / 8.0
		low = minf(low, terrain(x + cos(a) * r, z + sin(a) * r))
	return low


## The way up to the sanctuary, from a little before the foot of the stair to
## its top: lamps, braziers and trunks keep clear of it by SANCT_WAY_CLEAR.
const SANCT_WAY_CLEAR := 2.2
const SANCT_WAY_LEAD := 4.0


static func sanct_way_distance(x: float, z: float) -> float:
	var s0 := SANCT_STAIR[0]
	var s1 := SANCT_STAIR[1]
	var dir := Vector3(s1.x - s0.x, 0, s1.z - s0.z).normalized()
	return _segment(x, z, s0 - dir * SANCT_WAY_LEAD, s1).x


## Walkable surface height where props stand: paving if paved, else terrain.
static func surface(x: float, z: float) -> float:
	if in_rect(x, z, AGORA_CENTER, AGORA_HALF):
		return AGORA_H
	if in_forecourt(x, z):
		return forecourt_height(x)
	if in_rect(x, z, SANCT_CENTER, SANCT_HALF):
		return SANCT_H
	if in_house(x, z, 0.0):
		return HOUSE_H
	if x >= pier_x0() and x <= pier_x1() and absf(z - PIER_Z) <= PIER_HALF:
		return PIER_H
	if in_rect(x, z, HILL_CENTER, HILL_HALF - Vector2(1, 1)):
		return HILL_PLATFORM_TOP
	if x >= STREET[0].x and x <= STREET[-1].x and absf(z - street_z(x)) <= STREET_HALF:
		return street_height(x)
	if x > -48 and x < -42 and absf(z) < 11:
		var p := Vector2(x, z)
		for i in CROSSING_RUN.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, CROSSING_RUN[i], CROSSING_RUN[i+1]).distance_to(p) <= 0.9:
				return crossing_height(p)
	return terrain(x, z)


## The courtyard house and its footpath (kept apart from is_reserved: the
## backdrop and the shrubs skip it without shifting their random sequences).
static func in_house(x: float, z: float, margin: float) -> bool:
	if in_rect(x, z, HOUSE_CENTER, HOUSE_HALF, margin):
		return true
	return _segment(x, z, LANE[0], LANE[1]).x < LANE_HALF + margin


## Land end of the pier: the first x (coming inland from the water) where the
## sand would rise into the deck.
static var _pier_x0 := NAN


static func pier_x0() -> float:
	if not is_nan(_pier_x0):
		return _pier_x0
	_pier_x0 = _find_pier_x0()
	return _pier_x0


static func _find_pier_x0() -> float:
	var x := waterline_x(PIER_Z)
	while x > waterline_x(PIER_Z) - 12.0:
		for dz: float in [-PIER_HALF, 0.0, PIER_HALF]:
			if terrain(x - 0.5, PIER_Z + dz) > PIER_H - 0.3:
				return x
		x -= 0.5
	return x


static var _pier_x1 := NAN


static func pier_x1() -> float:
	if is_nan(_pier_x1):
		_pier_x1 = waterline_x(PIER_Z) + PIER_OUT
	return _pier_x1


## On the pier deck, or on the walk from the beach path to it (rocks keep off).
static func on_pier(x: float, z: float, margin: float) -> bool:
	if x >= pier_x0() - margin and x <= pier_x1() + margin and absf(z - PIER_Z) <= PIER_HALF + margin:
		return true
	var a := Vector3(PIER_FROM.x, 0, PIER_FROM.y)
	var b := Vector3(pier_x0(), 0, PIER_Z)
	return _segment(x, z, a, b).x < 1.5 + margin


## Areas the backdrop city must keep clear of.
static func is_reserved(x: float, z: float, margin: float) -> bool:
	if in_rect(x, z, AGORA_CENTER, AGORA_HALF, margin):
		return true
	if in_forecourt(x, z, margin):
		return true
	if in_rect(x, z, SANCT_CENTER, SANCT_HALF, margin):
		return true
	if in_rect(x, z, HILL_CENTER, HILL_HALF, margin + 6.0):
		return true
	if _segment(x, z, SANCT_STAIR[0], SANCT_STAIR[1]).x < SANCT_STAIR_HALF + margin:
		return true
	if x > STREET[0].x - 4 and x < STREET[-1].x + 2 and absf(z - street_z(x)) < 10.0 + margin:
		return true
	return false


static func spawn_point() -> Vector3:
	# Near the east edge of the terrace, so the city is in view below.
	return Vector3(HILL_CENTER.x + HILL_HALF.x - 4.0, HILL_PLATFORM_TOP + 0.1, HILL_CENTER.y)
