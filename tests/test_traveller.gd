extends "res://tests/test_case.gd"
## The traveller at the crossroads herm (Crossroads): his way keeps to the
## paving and open ground, he stands before the herm facing it, the stone is in
## his hand only from the paving to the heap, and his right hand rises to the god.

const C := preload("res://scripts/world/crossroads.gd")
const BD := preload("res://scripts/world/backdrop.gd")
const BARBER := preload("res://tests/test_barber.gd")
const HOOP := preload("res://tests/test_hoop.gd")


func test_his_way_keeps_out_of_the_houses_and_the_herm() -> void:
	var houses: Array = BD.plan()
	var street: Array = BARBER.new()._street_houses()
	var hoop := HOOP.new()
	var route := C.travel_route()
	var heap: Vector3 = C.herm_frame() * Vector3(C.HERM_H * 0.22 * 0.9 + C.HEAP_SIDE, 0, 0)
	for i in route.size():
		var a: Vector2 = route[i][0]
		var b: Vector2 = route[(i + 1) % route.size()][0]
		for k in 10:
			var p := a.lerp(b, k / 10.0)
			check(not hoop._in_house(houses, street, p, 0.3), "the traveller walks through a house at %s" % p)
			check(p.distance_to(C.HERM) > C.HERM_H * 0.22 * 0.9 + 0.3, "the traveller walks into the herm at %s" % p)
			check(p.distance_to(Vector2(heap.x, heap.z)) > 0.5, "the traveller walks over the stone heap at %s" % p)
			check(p.distance_to(C.CHAIR) > 1.2 and p.distance_to(C.barber_pos()) > 1.2, "the traveller walks through the barber's at %s" % p)


func test_he_stands_before_the_herm_and_faces_it() -> void:
	var c: Crossroads = C.new()
	Engine.get_main_loop().root.add_child(c)
	var t: Npc = c.traveller()
	var f := C.herm_facing()
	var want := atan2(f.x, f.z)
	var stops := 0
	for i in t.patrol.size():
		var yaw := t.face_at(i)
		if is_nan(yaw):
			continue
		stops += 1
		var p := t.patrol[i] + t.position
		var to := Vector2(C.HERM.x - p.x, C.HERM.y - p.z)
		var look := Vector2(-sin(yaw), -cos(yaw))
		check(look.dot(to.normalized()) > 0.98, "at stop %d he does not face the herm" % i)
		check(absf(yaw - want) < 0.01, "his facing at stop %d is not the herm's" % i)
	c.free()
	check(stops == 2, "he stops %d times at the herm, want 2 (bend, then greet)" % stops)
	check(C.at_herm().distance_to(C.HERM) < 1.4, "he stands %.2f m from the herm" % C.at_herm().distance_to(C.HERM))


func test_the_stone_goes_from_his_hand_to_the_heap() -> void:
	var c: Crossroads = C.new()
	var atm := Node.new()
	atm.set_script(preload("res://tests/fake_hour.gd"))
	atm.set("t", 0.2)
	Engine.get_main_loop().root.add_child(c)
	c._atm = atm
	var t: Npc = c.traveller()
	var carried_at_herm := false
	var carried_after := false
	var bent := false
	var greeted := false
	var hand_up := false
	for f in 60 * 60:
		t._process(1.0 / 60.0)
		var pose := t.pose_now()
		var near := Vector2(t.global_position.x, t.global_position.z).distance_to(C.at_herm()) < 0.2
		if pose == "pick" and near:
			bent = true
			carried_at_herm = carried_at_herm or c.stone().visible
		if pose == "adore" and near:
			greeted = true
			carried_after = carried_after or c.stone().visible
			var hand := (t.joints["r_elbow"] as Node3D).global_transform * Vector3(0, -0.3, 0)
			var head := (t.joints["head"] as Node3D).global_position
			hand_up = hand_up or hand.y > head.y
	c.free()
	atm.free()
	check(bent and greeted, "in a minute he never bent (%s) and greeted (%s) at the herm" % [bent, greeted])
	check(carried_at_herm, "he comes to the herm without a stone")
	check(not carried_after, "the stone stays in his hand after he laid it down")
	check(hand_up, "his right hand does not rise above his head to the god")
