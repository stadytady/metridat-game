extends "res://tests/test_case.gd"
## The way-book's map (MapView): every place a find can be in is on it, the
## sketch fits its box, a place is named once reached, the count is of finds in
## hand, and the places reached outlive a save.

const DIR := "res://data/discoveries/"


## The finds as the world registers them (tests run without the world).
func _finds() -> Array[Discovery]:
	var out: Array[Discovery] = []
	for f: String in DirAccess.get_files_at(DIR):
		if f.ends_with(".tres"):
			out.append(load(DIR + f) as Discovery)
	return out


func _with_registry(body: Callable) -> void:
	var kept := [Game.registry.duplicate(), Game.found.duplicate(), Game.visited.duplicate()]
	Game.registry.clear()
	for d: Discovery in _finds():
		Game.registry[d.id] = d
	Game.found.clear()
	Game.visited.clear()
	body.call()
	Game.registry = kept[0]
	Game.found = kept[1]
	Game.visited = kept[2]


func test_every_place_of_a_find_is_on_the_map() -> void:
	var keys: Array[String] = []
	for p: Array in MapView.places():
		keys.append(p[0])
		check(MapView.WORLD.has_point(p[1]), "%s is named off the map at %s" % [p[0], p[1]])
	for d: Discovery in _finds():
		if not d.epilogue:
			check(d.location in keys, "%s is in %s, which the map does not show" % [d.id, d.location])


## Fitted whole, proportions kept, centred: the corners land in the box, a
## square stays square.
func test_the_world_fits_the_box() -> void:
	for box: Vector2 in [Vector2(1100, 420), Vector2(600, 600), Vector2(400, 900)]:
		var a := MapView.to_map(MapView.WORLD.position, box)
		var b := MapView.to_map(MapView.WORLD.end, box)
		check(a.x >= -0.01 and a.y >= -0.01 and b.x <= box.x + 0.01 and b.y <= box.y + 0.01,
			"the world spills out of %s: %s .. %s" % [box, a, b])
		check(is_equal_approx(a.x, box.x - b.x) and is_equal_approx(a.y, box.y - b.y), "the world is not centred in %s" % box)
		var o := MapView.to_map(Vector2.ZERO, box)
		var dx := MapView.to_map(Vector2(10, 0), box) - o
		var dz := MapView.to_map(Vector2(0, 10), box) - o
		check(is_equal_approx(dx.x, dz.y) and is_zero_approx(dx.y) and is_zero_approx(dz.x), "the map is stretched in %s" % box)
		# north up, the strait on the right
		check(MapView.to_map(Vector2(60, 0), box).x > MapView.to_map(Topo.HILL_CENTER, box).x, "the strait is not on the right")
		check(MapView.to_map(Vector2(0, -20), box).y < o.y, "north is not up")


func test_a_place_is_named_once_reached() -> void:
	_with_registry(func() -> void:
		check(not MapView.known("LOC_AGORA"), "the agora is named before the walk reached it")
		Game.location_entered.emit("LOC_AGORA")
		check(Game.visited.has("LOC_AGORA") and MapView.known("LOC_AGORA"), "walking into the agora does not name it")
		check(not MapView.known("LOC_SHORE"), "the shore is named with the agora")
		# a save from before the map knows a place by a find made there
		var shore: Discovery = null
		for d: Discovery in Game.registry.values():
			if d.location == "LOC_SHORE":
				shore = d
		Game.found[shore.id] = true
		check(MapView.known("LOC_SHORE"), "a find on the shore does not name it"))


func test_the_count_is_of_finds_in_hand() -> void:
	_with_registry(func() -> void:
		var all := 0
		for p: Array in MapView.places():
			var t := MapView.tally(p[0])
			check(t.x == 0, "%s counts %d found before any" % [p[0], t.x])
			all += t.y
		check(all == Game.total(), "the places hold %d finds, the city %d" % [all, Game.total()])
		var one: Discovery = Game.registry.values().filter(func(d: Discovery) -> bool: return d.location == "LOC_AGORA")[0]
		Game.found[one.id] = true
		check(MapView.tally("LOC_AGORA") == Vector2i(1, MapView.tally("LOC_AGORA").y), "a find on the agora is not counted"))


func test_the_places_reached_are_saved() -> void:
	var before := SaveGame.snapshot(Vector3.ZERO, 0.0)
	Game.visited = {"LOC_HILL": true, "LOC_KURGAN": true}
	var data := SaveGame.snapshot(Vector3.ZERO, 0.0)
	Game.visited = {}
	SaveGame.apply(data)
	check(Game.visited.has("LOC_HILL") and Game.visited.has("LOC_KURGAN") and Game.visited.size() == 2,
		"the places reached do not come back: %s" % [Game.visited])
	SaveGame.apply({})
	check(Game.visited.is_empty(), "a save without places keeps the last walk's")
	SaveGame.apply(before)


func test_the_way_book_has_the_map_page() -> void:
	var g: GoalsPanel = load("res://scripts/ui/goals_panel.gd").new()
	Engine.get_main_loop().root.add_child(g)
	check(g._tab_buttons.size() == 4, "the way-book has %d pages" % g._tab_buttons.size())
	g._set_page(3)
	var map := g._body.get_node_or_null("Map")
	check(map is MapView, "the last page has no map")
	check(g._tab_buttons[3].text == tr("UI_GOALS_TAB_MAP"), "the map's tab reads %s" % g._tab_buttons[3].text)
	g.free()
