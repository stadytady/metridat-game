extends "res://tests/test_case.gd"
## The dig in our own day (DigSite, Expedition) and the name over the strait
## (Prologue): the square is cut into level ground with steps down, the mirror
## lies on its floor, the places the player is put are clear of the pit, the
## tents and the heap, and the name is cut, held and gone within the voyage.

const DS := preload("res://scripts/world/dig/dig_site.gd")
const PR := preload("res://scripts/core/prologue.gd")


func test_the_square_is_cut_in_level_ground() -> void:
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := c * DS.PIT_HALF
		check(is_zero_approx(DS.ground(p.x, p.y)), "the square's rim is not level at %s" % p)
	# its edges on the ground's cells, or the cut-out leaves ground over the hole
	check(is_zero_approx(fmod(DS.PIT_HALF, DS.CELL)), "the square's edge is not on a cell edge")
	check(DS.in_pit(DS.MIRROR.x, DS.MIRROR.z) and is_equal_approx(DS.MIRROR.y, -DS.PIT_DEPTH), "the mirror is not on the square's floor")


func test_the_steps_go_down_a_step_at_a_time() -> void:
	var was := 0.0
	for i in DS.STEPS:
		var s: Array = DS.step(i)
		var top: float = s[0]
		var c: Vector3 = s[1]
		var size: Vector3 = s[2]
		check(was - top > 0.1 and was - top <= 0.4, "step %d is %.2f m down" % [i, was - top])
		check(DS.in_pit(c.x - size.x / 2.0 + 0.01, c.z + size.z / 2.0 - 0.01) and DS.in_pit(c.x + size.x / 2.0 - 0.01, c.z - size.z / 2.0 + 0.01),
				"step %d sticks out of the square" % i)
		check(is_equal_approx(c.y - size.y / 2.0, -DS.PIT_DEPTH) and is_equal_approx(c.y + size.y / 2.0, top), "step %d does not stand on the floor" % i)
		was = top
	check(was - -DS.PIT_DEPTH <= 0.4, "the last step is too high over the floor")


func test_the_player_is_put_down_in_the_clear() -> void:
	for p: Vector3 in [DS.START, DS.EVENING]:
		check(not DS.in_pit(p.x, p.z), "the player starts in the square at %s" % p)
		check(Vector2(p.x - DS.HEAP.x, p.z - DS.HEAP.z).length() > DS.HEAP_R + 0.6, "the player starts in the heap at %s" % p)
		check(Vector2(p.x - DS.TABLE.x, p.z - DS.TABLE.z).length() > 1.6, "the player starts in the table at %s" % p)
		for t: Array in DS.TENTS:
			var c: Vector3 = t[0]
			check(Vector2(p.x - c.x, p.z - c.z).length() > DS.TENT_SIZE.x / 2.0 + 0.4, "the player starts in a tent at %s" % p)
	# the evening finds them before their own tent's door, close enough to use it
	var door := DS.tent_door(DS.own_tent())
	var tent: Vector3 = DS.TENTS[DS.own_tent()][0]
	check(Vector2(DS.EVENING.x - door.x, DS.EVENING.z - door.z).length() < 1.0, "the evening is not at the tent's door")
	# the bed fills the tent: from the door it is within the ray (2.6 m)
	check(Vector2(DS.EVENING.x - tent.x, DS.EVENING.z - tent.z).length() - DS.TENT_SIZE.x / 2.0 < 2.0, "the bed is out of reach from the door")


func test_the_name_is_cut_held_and_gone() -> void:
	check(PR.title_alpha(0.0) == 0.0 and PR.title_alpha(PR.TITLE_TO + 0.1) == 0.0, "the name shows outside its time")
	check(is_equal_approx(PR.title_alpha((PR.TITLE_FROM + PR.TITLE_TO) / 2.0), 1.0), "the name is not fully up in the middle")
	check(PR.title_reveal(PR.TITLE_FROM) == 0.0 and PR.title_reveal(PR.TITLE_FROM + PR.TITLE_CUT) == 1.0, "the letters are not cut in their time")
	check(PR.TITLE_FROM + PR.TITLE_CUT < PR.TITLE_TO - PR.TITLE_FADE, "the name fades before it is all cut")
	check(PR.TITLE_TO < PR.BOW_FROM, "the name is still up when the camera goes to the bow")


func test_the_canvas_is_tied_and_billows_between() -> void:
	for t: float in [0.0, 1.3, 7.7]:
		for k in 5:
			var x := k / 4.0
			check(is_zero_approx(DS.billow(x, 0.0, t, 1.0)) and is_zero_approx(DS.billow(x, 1.0, t, 1.0)),
					"the canvas moves at the ridge or the hem (u %.2f, t %.1f)" % [x, t])
			check(is_zero_approx(DS.billow(0.0, x, t, 1.0)) and is_zero_approx(DS.billow(1.0, x, t, 1.0)),
					"the canvas moves at a pole (v %.2f, t %.1f)" % [x, t])
	var seen := []
	for i in 60:
		var b := DS.billow(0.5, 0.5, i * 0.2, 1.0)
		check(b > 0.0 and b <= DS.BILLOW, "the middle of the slope stands out %.3f m" % b)
		seen.append(snappedf(b, 0.001))
	check(seen.max() - seen.min() > DS.BILLOW * 0.3, "the canvas hardly moves in the wind")
	check(DS.billow(0.5, 0.5, 2.0, 0.0) == 0.0, "the canvas moves with no wind")
	# 15 steps a second, like the figures: within a step it holds still
	check(DS.billow(0.4, 0.6, 3.001, 1.0) == DS.billow(0.4, 0.6, 3.06, 1.0), "the canvas is not stepped at 15 a second")


func test_the_morning_eye_lies_inside_the_tent() -> void:
	var EX := preload("res://scripts/core/expedition.gd")
	var l := DS.TENT_SIZE.x / 2.0
	var hw := DS.TENT_SIZE.z / 2.0
	var e: Vector3 = EX.LYING_EYE
	check(absf(e.x) < l - 0.1 and e.y > 0.15 and e.y < 0.6, "the eye is not lying on the bag: %s" % e)
	# under the slope at its place across the tent
	check(absf(e.z) < hw * (1.0 - e.y / DS.TENT_SIZE.y) - 0.1, "the eye is in the canvas: %s" % e)
	var d: Vector3 = EX.LYING_LOOK - e
	check(d.y > 0.0 and d.x > 0.0, "the eye does not look up towards the door: %s" % d)
