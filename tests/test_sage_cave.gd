extends "res://tests/test_case.gd"
## The sage's cave: the shelf fills the terrain's hole to the edge and stands
## over the ground, the way in is one narrow mouth on the edge, the passage goes
## down in steps a player climbs with room over the head, the chamber keeps off
## the shelf's sunlit skin, it gets darker the deeper you go, and the hermit,
## his lamp and the spot to speak to him are in the chamber.

const C := preload("res://scripts/world/sage_cave.gd")
const STEPPE := preload("res://scripts/world/steppe.gd")
const PLAYER_H := 1.75
const STEP_UP := 0.4
const RAY := 2.6


func _cell_xz(i: int, j: int) -> Vector2:
	return Vector2(C.x0() + (i + 0.5) * C.CELL, C.RECT.position.y + (j + 0.5) * C.CELL)


func test_the_shelf_fills_the_hole_and_stands_over_the_ground() -> void:
	var r := C.RECT
	check(is_equal_approx(fmod(r.position.x + 180.0, 3.0), 0.0) and is_equal_approx(fmod(r.end.x + 180.0, 3.0), 0.0), "the hole is off the terrain's x grid")
	check(is_equal_approx(fmod(r.position.y + 120.0, 3.0), 0.0) and is_equal_approx(fmod(r.end.y + 120.0, 3.0), 0.0), "the hole is off the terrain's z grid")
	var low := INF
	for i in C.cols():
		for j in C.rows():
			var p := _cell_xz(i, j)
			var ground := -INF
			for d: Vector2 in [Vector2(-0.25, -0.25), Vector2(0.25, -0.25), Vector2(-0.25, 0.25), Vector2(0.25, 0.25)]:
				ground = maxf(ground, Topo.terrain(p.x + d.x, p.y + d.y))
			low = minf(low, C.top(i, j) - ground)
			var sp := C.space(i, j)
			if sp != Vector2.INF:
				check(sp.x > C.base() and C.top(i, j) - C.CAP > sp.y, "cell %d,%d: the rock does not close over the space" % [i, j])
	check(low > 0.1, "the shelf sinks into the ground somewhere (%.2f m)" % low)


func test_one_narrow_mouth_on_the_edge() -> void:
	var open := 0
	for i in C.cols():
		for j in C.rows():
			var edge := i == 0 or j == 0 or i == C.cols() - 1 or j == C.rows() - 1
			if edge and C.space(i, j) != Vector2.INF:
				open += 1
				check(i == 0, "an opening in the shelf's side other than the mouth: %d,%d" % [i, j])
	check(open * C.CELL <= 1.01 and open * C.CELL >= 0.99, "the mouth is %.1f m wide, not a narrow way in" % (open * C.CELL))
	check(is_equal_approx(C.mouth_floor(), Topo.terrain(C.x0(), C.MOUTH_Z)), "the mouth's floor is off the ground at the edge")
	# the chamber does not open onto the edge columns, which are the sunlit skin
	for i in range(1, C.cols() - 1):
		for j in range(1, C.rows() - 1):
			if C.space(i, j) == Vector2.INF:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var a := i + d.x
				var b := j + d.y
				var edge := a == 0 or b == 0 or a == C.cols() - 1 or b == C.rows() - 1
				if edge and not (a == 0 and C.space(a, b) != Vector2.INF):
					check(i == 1 and absf(_cell_xz(i, j).y - C.MOUTH_Z) < C.GALLERY_HALF, "cell %d,%d looks at the sunlit skin" % [i, j])


func test_the_way_down_is_walkable() -> void:
	var j := int((C.MOUTH_Z - C.RECT.position.y) / C.CELL)
	var stand := C.LISTEN
	var last := C.space(0, j)
	check(last != Vector2.INF, "no mouth on the passage's line")
	var i := 1
	while _cell_xz(i, j).x < stand.x:
		var sp := C.space(i, j)
		check(sp != Vector2.INF, "the passage is closed at x %.2f" % _cell_xz(i, j).x)
		if sp == Vector2.INF:
			return
		check(absf(sp.x - last.x) <= STEP_UP, "a step of %.2f m at x %.2f" % [absf(sp.x - last.x), _cell_xz(i, j).x])
		# room to step up: the player lifts by a step's height before moving on
		check(sp.y - sp.x >= PLAYER_H + STEP_UP + 0.15, "%.2f m of headroom at x %.2f" % [sp.y - sp.x, _cell_xz(i, j).x])
		last = sp
		i += 1
	check(is_equal_approx(last.x, C.chamber_floor()), "the passage does not come down to the chamber floor")
	check(C.chamber_floor() < Topo.terrain(C.CHAMBER.x, C.CHAMBER.y) - 2.5, "the chamber is not under the ground")


func test_it_gets_darker_the_deeper_you_go() -> void:
	var prev := 2.0
	var x := C.x0()
	while x < C.CHAMBER.x:
		var a := C.ambient_at(x)
		check(a <= prev + 1e-6, "lighter deeper in at x %.2f" % x)
		prev = a
		x += 0.25
	check(C.ambient_at(C.CHAMBER.x) <= 0.05, "the chamber is not dark")
	check(C.ambient_at(C.x0() + 0.1) == 1.0, "the mouth is dark")


func test_the_hermit_is_in_his_chamber() -> void:
	for p: Vector2 in [C.SAGE, C.LAMP, C.JAR, C.SHERDS, C.LISTEN]:
		check(C.inside(p.x, p.y), "%s is in the rock" % p)
		for d: Vector2 in [Vector2(0.3, 0), Vector2(-0.3, 0), Vector2(0, 0.3), Vector2(0, -0.3)]:
			check(C.inside(p.x + d.x, p.y + d.y), "%s is against the wall" % p)
	var head := C.sage_pos() + Vector3(0, 0.9, 0)
	var eye := Vector3(C.LISTEN.x, C.chamber_floor() + 1.6, C.LISTEN.y)
	check(eye.distance_to(head) < RAY - 0.2, "the hermit is out of reach from where one stands (%.2f m)" % eye.distance_to(head))
	check(C.LISTEN.distance_to(C.SAGE) > 1.2, "one stands on the hermit's mat")


func test_no_straw_or_grass_on_the_shelf() -> void:
	for i in 40:
		var p := C.RECT.position + C.RECT.size * Vector2(fmod(i * 0.618, 1.0), fmod(i * 0.371, 1.0))
		check(C.covers(p.x, p.y) and not STEPPE._open(p.x, p.y), "the steppe grows on the shelf at %s" % p)
		check(C.hole(p.x, p.y), "the terrain is not cut at %s" % p)


## No rain under rock: in the cave and the kurgan's chamber; but on the shelf
## and on the mound over the chamber it falls as anywhere.
func test_the_rain_stays_out_of_the_rock() -> void:
	var W := preload("res://scripts/world/weather.gd")
	var K := preload("res://scripts/world/royal_kurgan.gd")
	var cave := Vector3(C.LISTEN.x, C.chamber_floor() + 1.6, C.LISTEN.y)
	check(W.under_rock(cave), "it rains in the sage's cave")
	check(not W.under_rock(Vector3(C.LISTEN.x, C.top(20, 12) + 1.6, C.LISTEN.y)), "no rain on top of the shelf")
	check(not W.under_rock(Vector3(C.x0() - 2.0, C.mouth_floor() + 1.6, C.MOUTH_Z)), "no rain in front of the mouth")
	var k := Topo.KURGAN_CENTER
	check(W.under_rock(Vector3(k.x, Topo.KURGAN_H + 1.6, k.y)), "it rains in the kurgan's chamber")
	check(not W.under_rock(Vector3(k.x, Topo.KURGAN_H + K.MOUND_H + 1.6, k.y)), "no rain on top of the mound")
