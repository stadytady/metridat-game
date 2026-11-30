extends "res://tests/test_case.gd"
## The Street of Jars by day: the trades stand on level paving at its edge,
## clear of its lamps, the sherds and the basket already there, the supper
## party's door and the way down the middle; the walkers keep the north half,
## clear of the donkeys and of each other, on the street's own width; all of it
## goes home at the town's dusk; Phormion can be talked to and has no body.

const SL := preload("res://scripts/world/street_life.gd")
const LIFE := preload("res://scripts/world/life.gd")
const TD := preload("res://scripts/world/town_day.gd")


## The street's lamps, as lamps.gd sets them: alternate sides from +1.
func _lamps() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var side := 1.0
	for x: float in [-60.0, -50.0, -41.0, -32.0, -22.0, -12.0, -2.0]:
		out.append(LIFE.street_edge(x, side, 0.35))
		side = -side
	return out


func test_the_trades_stand_at_the_edge_of_level_paving() -> void:
	var flats := LIFE.flat_street_x()
	var sherds: Array[Vector3] = []
	for i in flats.size():
		sherds.append(LIFE.street_edge(flats[i], 1.0 if i % 2 == 0 else -1.0, 0.45))
	var basket := LIFE.street_edge(flats[1] + 2.0, -1.0, 0.3) if flats.size() > 1 else Vector3.INF
	var spots: Array[Vector3] = []
	for t: Array in SL.TRADES:
		var p := SL.trade_pos(t)
		var x := float(t[1])
		var slope := absf(Topo.street_height(x + 0.8) - Topo.street_height(x - 0.8)) / 1.6
		check(slope < Topo.STAIR_SLOPE * 0.8, "the %s stands on the stairs at x %.1f" % [t[0], x])
		var off := Vector2(p.x, p.z).distance_to(Vector2(x, Topo.street_z(x)))
		check(off > Topo.STREET_HALF - 0.7 and off < Topo.STREET_HALF, "the %s stands %.2f m off the middle" % [t[0], off])
		for l: Vector3 in _lamps():
			check(Vector2(p.x, p.z).distance_to(Vector2(l.x, l.z)) > 2.0, "the %s stands at a street lamp" % t[0])
		for s: Vector3 in sherds:
			check(Vector2(p.x, p.z).distance_to(Vector2(s.x, s.z)) > 1.2, "the %s sits in the sherds at %s" % [t[0], s])
		check(Vector2(p.x, p.z).distance_to(Vector2(basket.x, basket.z)) > 1.2, "the %s stands in the forgotten basket" % t[0])
		check(absf(x - TD.SYMPOSIUM_X) > 4.0, "the %s blocks the supper party's door" % t[0])
		spots.append(p)
	for i in spots.size():
		for j in range(i + 1, spots.size()):
			check(Vector2(spots[i].x, spots[i].z).distance_to(Vector2(spots[j].x, spots[j].z)) > 2.0, "two trades share a doorway")


func test_the_walkers_keep_the_north_half() -> void:
	check(SL.WALKERS.size() >= 2, "nobody walks the street")
	var lanes: Array[float] = []
	for w: Array in SL.WALKERS:
		var lane := float(w[2])
		check(lane <= -0.3, "a walker's lane %.2f is in the donkeys' half" % lane)
		check(absf(lane) < Topo.STREET_HALF - 0.6, "a walker's lane %.2f brushes the house fronts" % lane)
		check(float(w[0]) >= Topo.STREET[0].x and float(w[1]) <= Topo.STREET[-1].x, "a walker leaves the street")
		var pts := SL.walker_points(w)
		check(pts.size() >= 3, "a walker's route has %d points" % pts.size())
		for k in range(1, pts.size()):
			check(pts[k].distance_to(pts[k - 1]) < SL.STEP + 1.5, "a walker's route jumps at %s" % pts[k])
		for p: Vector3 in pts:
			check(absf(p.y - Topo.surface(p.x, p.z)) < 0.01, "a walker floats at %s" % p)
		lanes.append(lane)
	for i in lanes.size():
		for j in range(i + 1, lanes.size()):
			check(absf(lanes[i] - lanes[j]) > 0.6, "two walkers share a lane")
	# the donkeys walk 0.7 south of the middle (TownDay.street_stretch)
	for l: float in lanes:
		check(absf(l - 0.7) > 1.0, "a walker walks in the donkeys' lane")
	# and nobody walks into a trade
	for w: Array in SL.WALKERS:
		for p: Vector3 in SL.walker_points(w):
			for t: Array in SL.TRADES:
				var q := SL.trade_pos(t)
				check(Vector2(p.x, p.z).distance_to(Vector2(q.x, q.z)) > 0.55, "a walker walks into the %s" % t[0])


func test_they_go_home_at_dusk() -> void:
	check(SL.at_work(DayCycle.LAMPS_ON - 0.01) and not SL.at_work(DayCycle.LAMPS_ON), "the street works into the night")


func test_trades_face_the_street() -> void:
	for t: Array in SL.TRADES:
		var p := SL.trade_pos(t)
		var c := Vector3(float(t[1]), p.y, Topo.street_z(float(t[1])))
		var yaw := SL.face(p, c)
		var look := Vector2(-sin(yaw), -cos(yaw))
		var to := Vector2(c.x - p.x, c.z - p.z).normalized()
		check(look.dot(to) > 0.95, "the %s turns their back on the street" % t[0])
