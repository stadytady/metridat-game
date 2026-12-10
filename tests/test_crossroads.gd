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
		var near := absf(float(h.cx) - STREET.CROSSING.x) < float(h.w) / 2.0 + STREET.CROSSING_HALF
		check(bool(h.open) == near, "the house at %.1f (side %d) is %s" % [h.cx, h.side, "left out" if h.open else "built"])
		check(not (h.open and h.courtyard), "a courtyard is left out at %.1f: its jars stay in the lane" % h.cx)
		if h.open:
			open += 1
	check(open >= 2, "only %d houses leave the crossing open" % open)
	# both sides are open: the lane goes through, not into a back wall
	for side: float in [1.0, -1.0]:
		var gap := true
		for h: Dictionary in _plan():
			if float(h.side) == side and not h.open and absf(float(h.cx) - STREET.CROSSING.x) < float(h.w) / 2.0 + STREET.CROSSING_HALF:
				gap = false
		check(gap, "a house still closes the crossing on side %d" % side)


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


func test_the_lane_goes_through_level() -> void:
	var houses: Array = BD.plan()
	var north := 0
	var south := 0
	for s: Array in BD.lanes(houses):
		var m: Vector2 = ((s[0] as Vector2) + (s[1] as Vector2)) / 2.0
		if absf(m.x - STREET.CROSSING.x) > 3.0 or absf(m.y) > 12.0:
			continue
		var off := m.y - Topo.street_z(m.x)
		check(absf(off) > Topo.STREET_HALF, "a lane piece lies on the street's paving at %s" % m)
		check(absf(Topo.terrain(m.x, m.y) - Topo.street_height(m.x)) < 0.8, "the lane is not level with the street at %s" % m)
		if off < 0.0:
			north += 1
		else:
			south += 1
	check(north >= 4 and south >= 4, "the lane is paved %d pieces north, %d south of the street" % [north, south])
