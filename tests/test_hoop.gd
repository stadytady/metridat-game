extends "res://tests/test_case.gd"
## The children with the hoop at the crossroads (Crossroads): their run keeps
## to the lane and the paving, the hoop rolls ahead of the boy on open ground,
## turned by the way it covers, and his stick reaches it.

const C := preload("res://scripts/world/crossroads.gd")
const BD := preload("res://scripts/world/backdrop.gd")
const BARBER := preload("res://tests/test_barber.gd")


func _on_way(lanes: Array, p: Vector2, room: float) -> bool:
	if absf(p.y - Topo.street_z(p.x)) < Topo.STREET_HALF:  # the paving, kerb to kerb
		return true
	for l: Array in lanes:
		if Geometry2D.get_closest_point_to_segment(p, l[0], l[1]).distance_to(p) < BD.LANE_HALF - room:
			return true
	return false


## Every 0.25 m (`side` m to the right of the lane's middle) of the loop, with which way they run there.
func _samples(side := 0.0) -> Array:
	var loop := C.hoop_route(side)
	var out := []
	for i in loop.size():
		var a := loop[i]
		var b := loop[(i + 1) % loop.size()]
		var n := maxi(1, int(a.distance_to(b) / 0.25))
		for k in n:
			out.append([a.lerp(b, float(k) / n), (b - a).normalized()])
	return out


func _in_house(houses: Array, street: Array, p: Vector2, r: float) -> bool:
	if BD.on_house(houses, p.x, p.y, r) or Topo.in_house(p.x, p.y, r):
		return true
	for h: Array in street:
		var local: Vector2 = (h[0] as Transform2D).affine_inverse() * p
		if absf(local.x) < (h[1] as Vector2).x + r and absf(local.y) < (h[1] as Vector2).y + r:
			return true
	return false


func test_the_run_keeps_to_the_lane_and_the_paving() -> void:
	var houses: Array = BD.plan()
	var lanes: Array = BD.lanes(houses)
	var street: Array = BARBER.new()._street_houses()
	var bad := 0
	var hoop_bad := 0
	for s: Array in _samples(C.CHASE_SIDE):
		var at := Vector2((s[0] as Vector3).x, (s[0] as Vector3).z)
		if not _on_way(lanes, at, 0.3) or _in_house(houses, street, at, 0.3):
			bad += 1
	for s: Array in _samples():
		var p: Vector3 = s[0]
		var at := Vector2(p.x, p.z)
		if not _on_way(lanes, at, 0.3) or _in_house(houses, street, at, 0.3):
			bad += 1
		var h := C.hoop_pos(p, s[1])
		var hp := Vector2(h.x, h.z)
		if not _on_way(lanes, hp, 0.1) or _in_house(houses, street, hp, 0.1):
			hoop_bad += 1
	check(bad == 0, "%d points of the children's run are off the lane or in a house" % bad)
	check(hoop_bad == 0, "the hoop rolls off the lane or into a house at %d points" % hoop_bad)


func test_the_run_keeps_clear_of_the_barber() -> void:
	var spots := [C.CHAIR, C.barber_pos(), C.BENCH]
	for s: Array in _samples() + _samples(C.CHASE_SIDE):
		var p: Vector3 = s[0]
		for q: Vector2 in spots:
			check(Vector2(p.x, p.z).distance_to(q) > 1.5, "the children run through the barber's at %s" % q)


func test_the_run_is_level() -> void:
	var loop := C.hoop_route()
	for i in loop.size():
		var rise := absf(loop[(i + 1) % loop.size()].y - loop[i].y)
		check(rise < 0.3, "a step of %.2f m in the children's run at %s" % [rise, loop[i]])


func test_the_hoop_rolls_ahead_and_the_stick_reaches_it() -> void:
	var c: Crossroads = C.new()
	var atm := Node.new()
	atm.set_script(preload("res://tests/fake_hour.gd"))
	atm.set("t", 0.2)
	Engine.get_main_loop().root.add_child(c)
	c._atm = atm
	var boy: Npc = c.children()[0]
	var small: Npc = c.children()[1]
	var travelled := 0.0
	var rolled := 0.0
	var worst_ahead := 0.0
	var worst_stick := 0.0
	var closest := INF
	var last := c.hoop().global_position
	var last_roll := c._roll
	for f in 60 * 40:
		boy._process(1.0 / 60.0)
		small._process(1.0 / 60.0)
		c._process(1.0 / 60.0)
		var hp := c.hoop().global_position
		var step := Vector2(hp.x - last.x, hp.z - last.z).length()
		if step < 0.1:  # turning on the spot swings it round, it does not roll
			travelled += step
			rolled += absf(c._roll - last_roll)
		last = hp
		last_roll = c._roll
		var ahead := Vector2(hp.x - boy.global_position.x, hp.z - boy.global_position.z).length()
		worst_ahead = maxf(worst_ahead, absf(ahead - C.HOOP_AHEAD * C.CHILD_SCALES[0]))
		var stick := c.stick().global_transform.basis.z.length()
		worst_stick = maxf(worst_stick, stick)
		closest = minf(closest, boy.global_position.distance_to(small.global_position))
		check(absf(hp.y - Topo.surface(hp.x, hp.z) - C.HOOP_R) < 0.01, "the hoop leaves the ground at %s" % hp)
	c.free()
	atm.free()
	check(travelled > 30.0, "the boy ran only %.1f m in 40 s" % travelled)
	check(absf(rolled * C.HOOP_R - travelled) < travelled * 0.15,
			"the hoop turned through %.1f m of its rim over %.1f m of ground" % [rolled * C.HOOP_R, travelled])
	check(worst_ahead < 0.05, "the hoop strays %.2f m from its place ahead of him" % worst_ahead)
	check(worst_stick > 0.3 and worst_stick < 0.9, "the stick is %.2f m long" % worst_stick)
	check(closest > 0.4, "the small one runs into the boy (%.2f m apart)" % closest)


## The hoop rattles while it rolls at a run, and is quiet once the children
## have gone home.
func test_the_hoop_rattles_while_it_rolls() -> void:
	var c: Crossroads = C.new()
	var atm := Node.new()
	atm.set_script(preload("res://tests/fake_hour.gd"))
	atm.set("t", 0.2)
	Engine.get_main_loop().root.add_child(c)
	c._atm = atm
	var boy: Npc = c.children()[0]
	var on := 0
	var frames := 60 * 20
	for f in frames:
		boy._process(1.0 / 60.0)
		c._process(1.0 / 60.0)
		if c.rattling():
			on += 1
	atm.set("t", DayCycle.LAMPS_ON + 0.01)
	c._process(1.0 / 60.0)
	var at_night := c.rattling()
	c.free()
	atm.free()
	check(on > frames * 0.6, "the hoop rattles only %d of %d frames of running" % [on, frames])
	check(on < frames, "the hoop rattles even while he turns at the end")
	check(not at_night, "the hoop still rattles after the children went home")
	check(not C.rolling(0.0) and C.rolling(C.HOOP_SPEED), "rolling() does not tell a run from a stop")


func test_the_barber_strops_now_and_then() -> void:
	var n := 0
	var t := 0.0
	for f in 60 * 60:
		if C.strops(t, t + 1.0 / 60.0):
			n += 1
		t += 1.0 / 60.0
	var want := floori(60.0 / C.STROP_EVERY)
	check(n == want, "the barber strops %d times a minute, want %d" % [n, want])
