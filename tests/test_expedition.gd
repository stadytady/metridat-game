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
