extends "res://tests/test_case.gd"
## The way-book's map (MapView): the slab fits its box, is cut from the town's
## own plans, carries no writing, and the places reached outlive a save.


## Fitted whole, proportions kept, centred: the corners land in the box, a
## square stays square.
func test_the_world_fits_the_box() -> void:
	for box: Vector2 in [Vector2(1100, 420), Vector2(600, 600), Vector2(400, 900)]:
		var a := MapView.to_map(MapView.WORLD.position, box)
		var b := MapView.to_map(MapView.WORLD.end, box)
		check(a.x >= -0.01 and a.y >= -0.01 and b.x <= box.x + 0.01 and b.y <= box.y + 0.01,
			"the world spills out of %s: %s .. %s" % [box, a, b])
		check(absf(a.x - (box.x - b.x)) < 0.01 and absf(a.y - (box.y - b.y)) < 0.01, "the world is not centred in %s" % box)
		var o := MapView.to_map(Vector2.ZERO, box)
		var dx := MapView.to_map(Vector2(10, 0), box) - o
		var dz := MapView.to_map(Vector2(0, 10), box) - o
		check(is_equal_approx(dx.x, dz.y) and is_zero_approx(dx.y) and is_zero_approx(dz.x), "the map is stretched in %s" % box)
		# north up, the strait on the right
		check(MapView.to_map(Vector2(60, 0), box).x > MapView.to_map(Topo.HILL_CENTER, box).x, "the strait is not on the right")
		check(MapView.to_map(Vector2(0, -20), box).y < o.y, "north is not up")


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


## The slab is cut from the town's own plan, worked out once: opening the map
## must not stall a second on the back streets' houses.
func test_the_slab_is_cut_from_the_town() -> void:
	var bd := preload("res://scripts/world/backdrop.gd")
	check(is_same(bd.plan(), bd.plan()), "the house plan is worked out again on every call")
	check(MapView.houses().size() == bd.plan().size(), "the map shows %d houses of %d" % [MapView.houses().size(), bd.plan().size()])
	var park := preload("res://scripts/world/park.gd")
	check(is_same(park.tree_spots(), park.tree_spots()), "the grove is planted again on every call")
	# the contours ring the hill: its highest line runs close round the terrace
	var c: Array = MapView.contours()
	check(c.size() >= 2, "the land has %d contour levels" % c.size())
	# the hill reads as a hill: some contour runs round its terrace
	var near := false
	for lv: Array in c:
		for p: Vector2 in lv[1]:
			near = near or p.distance_to(Topo.HILL_CENTER) < 25.0
	check(near, "no contour line runs round the hill")


func test_map_labels_and_live_errands() -> void:
	for key: String in MapView.LABELS:
		check(tr(key) != key and MapView.WORLD.has_point(MapView.LABELS[key]), "invalid caption " + key)
	var states := {"hook": Quests.FOUND, "seal": Quests.DONE, "lamp": Quests.TAKEN}
	check(MapView.active_ids(states) == ["lamp", "hook"], "map legend must follow catalogue order")
