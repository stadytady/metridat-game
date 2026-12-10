extends "res://tests/test_case.gd"
## The barber at the crossroads (Crossroads): his hands at the man's face, and
## the whole corner on open ground - off the lane, the paving and the houses.

const C := preload("res://scripts/world/crossroads.gd")
const STREET := preload("res://scripts/world/street.gd")
const BD := preload("res://scripts/world/backdrop.gd")


func test_the_razor_is_at_his_cheek() -> void:
	var c: Crossroads = C.new()
	Engine.get_main_loop().root.add_child(c)
	var b := c.barber()
	var cl: Npc = c.get_node("BarberClient")
	Figure.apply_pose(b.joints, "shave")
	Figure.apply_pose(cl.joints, "shaved")
	var head := cl.joints["head"] as Node3D
	var face := head.global_transform * Vector3(0, 0.12, -0.09)
	var razor := c.razor_tip()
	var left := (b.joints["l_elbow"] as Node3D).global_transform * Vector3(0, -0.3, 0)
	c.free()
	check(razor.distance_to(face) < 0.2, "the razor is %.2f m from his face" % razor.distance_to(face))
	check(left.distance_to(face) < 0.2, "the left hand is %.2f m from his head" % left.distance_to(face))


## Every spot of the corner: [what, where, how much room it takes].
func _spots() -> Array:
	var bp := C.barber_pos()
	return [["stool", C.CHAIR, 0.25], ["barber", bp, 0.25], ["waiting man", Vector2(C.BENCH.x + 0.1, C.BENCH.y), 0.3],
		["bench end", C.BENCH + Vector2(0, C.BENCH_LEN / 2.0), 0.17], ["bench end", C.BENCH - Vector2(0, C.BENCH_LEN / 2.0), 0.17]]


func test_the_corner_keeps_off_the_ways() -> void:
	var houses := _street_houses()
	var lanes: Array = BD.lanes(BD.plan())
	for s: Array in _spots():
		var p: Vector2 = s[1]
		var r: float = s[2]
		check(absf(p.y - Topo.street_z(p.x)) > Topo.STREET_HALF + r, "the %s stands on the street at %s" % [s[0], p])
		for l: Array in lanes:
			var d := Geometry2D.get_closest_point_to_segment(p, l[0], l[1]).distance_to(p)
			check(d > BD.LANE_HALF + r, "the %s stands in the lane at %s" % [s[0], p])
		for h: Array in houses:
			var local: Vector2 = (h[0] as Transform2D).affine_inverse() * p
			var half: Vector2 = h[1]
			check(absf(local.x) > half.x + r or absf(local.y) > half.y + r, "the %s stands in a house at %s" % [s[0], p])


## The street's built houses as [transform from the house's middle, half size].
func _street_houses() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var out := []
	for h: Dictionary in STREET.plan(rng):
		if h.open:
			continue
		var cx: float = h.cx
		var dir := Vector2(1, Topo.street_z(cx + 0.5) - Topo.street_z(cx - 0.5)).normalized()
		var outv := Vector2(-dir.y, dir.x) * float(h.side)
		var mid := Vector2(cx, Topo.street_z(cx)) + outv * (Topo.STREET_HALF + 0.2 + float(h.d) / 2.0)
		out.append([Transform2D(dir.angle(), mid), Vector2(float(h.w) / 2.0, float(h.d) / 2.0)])
	return out


func test_they_face_the_street_and_the_lane() -> void:
	var yaw := StreetLife.face(Vector3(C.CHAIR.x, 0, C.CHAIR.y), C.chair_faces())
	var look := Vector2(-sin(yaw), -cos(yaw))
	var to_street := Vector2(0, Topo.street_z(C.CHAIR.x) - C.CHAIR.y).normalized()
	check(look.dot(to_street) > 0.95, "the man on the stool does not look out over the street")


func test_they_go_home_at_dusk() -> void:
	var c: Crossroads = C.new()
	var atm := Node.new()
	atm.set_script(preload("res://tests/fake_hour.gd"))
	atm.set("t", 0.2)
	Engine.get_main_loop().root.add_child(c)
	c._atm = atm
	c._process(0.1)
	var by_day := c.barber().visible
	var talks := c.barber().marker != null and c.barber().collision_layer == 2
	atm.set("t", DayCycle.LAMPS_ON)
	c._process(0.1)
	var at_night := false
	for p: Npc in c.people():
		at_night = at_night or p.visible
	c.free()
	atm.free()
	check(by_day, "the barber is not at work by day")
	check(talks, "the barber has no talk marker or is off the ray's layer")
	check(not at_night, "someone is still at the barber's after dusk")
