extends "res://tests/test_case.gd"
## The crossroads where a terrace street of the back lanes goes through the
## Street of Jars: the street leaves out its houses over it, and the lane is
## paved on through, level with the street.

const STREET := preload("res://scripts/world/street.gd")
const BD := preload("res://scripts/world/backdrop.gd")


func _plan() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	return STREET.plan(rng)


func test_the_street_opens_over_the_crossing() -> void:
	var open := 0
	for h: Dictionary in _plan():
		# the house the lane's middle runs into at the street front, and only it
		var front := Topo.street_z(float(h.cx)) + float(h.side) * (Topo.STREET_HALF + 0.2)
		var lane_x := _lane_x(front)
		var hit := absf(float(h.cx) - lane_x) < float(h.w) / 2.0
		check(bool(h.open) == hit, "the house at %.1f (side %d) is %s, the lane meets the front at %.1f"
				% [h.cx, h.side, "left out" if h.open else "built", lane_x])
		if h.open:
			open += 1
	check(open == 2, "%d houses leave the crossing open, want one a side" % open)
	for side: float in [1.0, -1.0]:
		var n := 0
		for h: Dictionary in _plan():
			if h.open and float(h.side) == side:
				n += 1
		check(n == 1, "side %d opens %d houses: the lane ends at a back wall" % [side, n])


## The stamped amphora's courtyard, the first, is never left out: its find
## would stand in the lane.
func test_the_stamped_courtyard_stays() -> void:
	for h: Dictionary in _plan():
		if h.courtyard:
			check(not h.open, "the stamped amphora's courtyard at %.1f is left out" % h.cx)
			return


## Where the terrace street runs at depth z (its x, the nearest point).
func _lane_x(z: float) -> float:
	var best := INF
	var x := NAN
	for run: PackedVector2Array in BD.streets():
		for i in run.size() - 1:
			var a := run[i]
			var b := run[i + 1]
			if absf(a.x - STREET.CROSSING.x) > 4.0 or (a.y - z) * (b.y - z) > 0.0 or a.y == b.y:
				continue
			var px := lerpf(a.x, b.x, (z - a.y) / (b.y - a.y))
			if absf(px - STREET.CROSSING.x) < best:
				best = absf(px - STREET.CROSSING.x)
				x = px
	return x


## Leaving houses out does not move the rest: the courtyards (the first holds
## the stamped amphora) stand where they stood before the crossing was opened.
func test_the_rest_of_the_street_stays_put() -> void:
	var plan := _plan()
	check(plan.size() == 21, "the street has %d plots, was 21" % plan.size())
	var yards: Array[float] = []
	for h: Dictionary in plan:
		if h.courtyard:
			yards.append(float(h.cx))
	var was := [-51.03, -28.24, -6.12, -47.59, -21.21]  # their centres, as built before the opening
	check(yards.size() == was.size(), "%d courtyards, was %d" % [yards.size(), was.size()])
	for i in mini(yards.size(), was.size()):
		check(absf(yards[i] - float(was[i])) < 0.01, "courtyard %d moved to %.2f, was %.2f" % [i, yards[i], was[i]])


func test_dirt_meets_both_sloping_kerbs() -> void:
	var along := (Topo.STREET[4] - Topo.STREET[3]) * Vector3(1, 0, 1)
	var normal := Vector2(-along.z, along.x).normalized()
	for side: float in [-1, 1]:
		for i in 11:
			var x := STREET.CROSSING.x - 1.0 + i * 0.2
			var p := Vector2(x, Topo.street_z(x)) + normal * side * Topo.STREET_HALF
			var gap := Topo.street_height(x) - Topo.crossing_height(p)
			check(gap >= 0.0 and gap < 0.018, "kerb height mismatch %.3f at %s" % [gap, p])


func test_both_arms_have_no_gaps_or_house_corners() -> void:
	var plots := _plan()
	var pieces := BD.lanes(BD.plan())
	for side: float in [-1, 1]:
		for i in range(3, 25):
			var z := side * i * 0.5
			if z > -3.0 and z < 2.0:
				continue
			var found := false
			for s: Array in pieces:
				var a: Vector2 = s[0]
				var b: Vector2 = s[1]
				if absf(a.x + 47) > 5.5 or (a.y - z) * (b.y - z) > 0 or a.y == b.y:
					continue
				found = true
				var p := a.lerp(b, (z - a.y) / (b.y - a.y))
				for h: Dictionary in plots:
					if h.open or absf(h.cx - p.x) > 6:
						continue
					var dir := STREET._street_dir(h.cx)
					var delta := Vector3(p.x - h.cx, 0, p.y - Topo.street_z(h.cx))
					var depth: float = delta.dot(Vector3(-dir.z, 0, dir.x)) * h.side - Topo.STREET_HALF - 0.2
					var distance := Vector2(maxf(absf(delta.dot(dir)) - h.w / 2, 0), maxf(-depth, depth - h.d)).max(Vector2.ZERO)
					check(distance.length() > BD.LANE_HALF + 0.08, "lane touches plot %.2f at %s" % [h.cx, p])
			check(found, "missing lane at z=%.2f" % z)


func test_the_lane_goes_through_level() -> void:
	var houses: Array = BD.plan()
	var north := 0
	var south := 0
	for s: Array in BD.lanes(houses):
		var m: Vector2 = ((s[0] as Vector2) + (s[1] as Vector2)) / 2.0
		if absf(m.x - STREET.CROSSING.x) > 3.5 or absf(m.y) > 10.0:
			continue
		var off := m.y - Topo.street_z(m.x)
		check(absf(off) > Topo.STREET_HALF, "a lane piece lies on the street's paving at %s" % m)
		check(absf(Topo.terrain(m.x, m.y) - Topo.street_height(m.x)) < 0.8, "the lane is not level with the street at %s" % m)
		if off < 0.0:
			north += 1
		else:
			south += 1
	check(north >= 4 and south >= 4, "the lane is paved %d pieces north, %d south of the street" % [north, south])
