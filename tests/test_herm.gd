extends "res://tests/test_case.gd"
## The herm at the crossroads (Crossroads): out of the ways and the houses,
## facing the crossing, its lamp on the plinth and lit with the town's lamps.

const C := preload("res://scripts/world/crossroads.gd")
const BD := preload("res://scripts/world/backdrop.gd")
const BARBER := preload("res://tests/test_barber.gd")
const HOOP := preload("res://tests/test_hoop.gd")
const STREET := preload("res://scripts/world/street.gd")


## The herm, its offerings and the heap: [what, where, room].
func _spots() -> Array:
	var xf := C.herm_frame()
	var w := C.HERM_H * 0.22 * 0.9
	var out := [["herm", C.HERM, w + 0.05]]
	for p: Vector3 in [Vector3(-0.12, 0, w + 0.12), Vector3(0.14, 0, w + 0.1), Vector3(w + C.HEAP_SIDE, 0, 0)]:
		var g := xf * p
		out.append(["offering", Vector2(g.x, g.z), 0.2])
	return out


func test_it_keeps_off_the_ways() -> void:
	var houses: Array = BD.plan()
	var lanes: Array = BD.lanes(houses)
	var street: Array = BARBER.new()._street_houses()
	var hoop := HOOP.new()
	for s: Array in _spots():
		var p: Vector2 = s[1]
		var r: float = s[2]
		check(absf(p.y - Topo.street_z(p.x)) > Topo.STREET_HALF + r, "the %s stands on the street at %s" % [s[0], p])
		for l: Array in lanes:
			var d := Geometry2D.get_closest_point_to_segment(p, l[0], l[1]).distance_to(p)
			check(d > BD.LANE_HALF + r, "the %s stands in the lane at %s" % [s[0], p])
		check(not hoop._in_house(houses, street, p, r), "the %s stands in a house at %s" % [s[0], p])
		for q: Array in hoop._samples() + hoop._samples(C.CHASE_SIDE):
			var at := Vector2((q[0] as Vector3).x, (q[0] as Vector3).z)
			check(at.distance_to(p) > r + 0.4, "the children run through the %s at %s" % [s[0], p])


func test_it_faces_the_crossing() -> void:
	var f := C.herm_frame().basis.z
	var to := Vector3(C.HERM_FACES.x - C.HERM.x, 0, C.HERM_FACES.y - C.HERM.y).normalized()
	check(f.dot(to) > 0.99, "the herm looks away from the crossing")
	var c := Vector2(STREET.CROSSING.x, Topo.street_z(STREET.CROSSING.x))
	check(C.HERM_FACES.distance_to(c) < 1.0, "the herm faces %s, not the crossing" % C.HERM_FACES)


func test_the_lamp_sits_on_the_plinth() -> void:
	var local := C.herm_frame().affine_inverse() * C.herm_lamp_pos()
	var w := C.HERM_H * 0.22
	check(absf(local.y - C.HERM_H * 0.1) < 0.01, "the lamp is %.2f m off the plinth top" % (local.y - C.HERM_H * 0.1))
	check(local.z - 0.048 > w / 2.0 and local.z + 0.048 < w * 0.9, "the lamp is not on the ledge before the pillar (%.2f)" % local.z)


func test_the_lamp_is_lit_at_dusk() -> void:
	var c: Crossroads = C.new()
	var atm := Node.new()
	atm.set_script(preload("res://tests/fake_hour.gd"))
	atm.set("t", 0.3)
	Engine.get_main_loop().root.add_child(c)
	c._atm = atm
	c._process(0.1)
	var by_day := c.herm_light().visible
	atm.set("t", DayCycle.LAMPS_ON + 0.01)
	c._process(0.1)
	var at_dusk := c.herm_light().visible
	var lamp := c.herm_lamp().global_position
	c.free()
	atm.free()
	check(not by_day, "the herm's lamp burns by day")
	check(at_dusk, "the herm's lamp is dark after the town's lamps are lit")
	check(lamp.distance_to(C.herm_lamp_pos()) < 0.01, "the lamp is not where herm_lamp_pos says")
