extends "res://tests/test_case.gd"
## The place-name toast can be put out at once: the shots jump between places
## faster than it fades, and a frame carried the name of the place before.


func test_the_toast_goes_out_at_once() -> void:
	var hud: CanvasLayer = load("res://scenes/ui/hud.tscn").instantiate()
	Engine.get_main_loop().root.add_child(hud)
	hud.show_toast("LOC_HILL")
	await Engine.get_main_loop().process_frame
	await Engine.get_main_loop().create_timer(0.6).timeout
	var shown: float = hud._toast.modulate.a
	hud.clear_toast()
	await Engine.get_main_loop().create_timer(0.6).timeout
	var after: float = hud._toast.modulate.a
	var key: String = hud._toast_key
	hud.free()
	check(shown > 0.5, "the toast did not come up (%.2f)" % shown)
	check(after == 0.0 and key == "", "the toast is still up after clear_toast (%.2f, '%s')" % [after, key])



## Panels centre on the real canvas: taller on 16:10 (Steam Deck), wider on
## 21:9. A literal 1920x1080 put the find panel left of centre on an
## ultrawide and the dialogue in the middle of a Deck's screen, so no UI script
## may lay out against those numbers outside a comment: UiStyle.screen() is
## the size.
func test_no_panel_lays_out_on_a_literal_1080p() -> void:
	var re := RegEx.create_from_string("\\b(1920|1080)\\b")
	for f: String in DirAccess.get_files_at("res://scripts/ui"):
		if not f.ends_with(".gd") or f == "ui_style.gd":
			continue
		var n := 0
		for line: String in FileAccess.get_file_as_string("res://scripts/ui/" + f).split("\n"):
			n += 1
			var code := line.split("#")[0]
			if re.search(code) != null:
				check(false, "%s:%d lays out on a literal 1080p canvas: %s" % [f, n, line.strip_edges()])


## The purse is on the screen, not in a menu: the coin's number is the purse,
## and it follows a purchase at once.
func test_the_purse_is_in_the_corner() -> void:
	var was := [Game.obols, Game.bag.duplicate()]
	Game.obols = 4
	Game.bag = {}
	var hud: CanvasLayer = load("res://scenes/ui/hud.tscn").instantiate()
	Engine.get_main_loop().root.add_child(hud)
	await Engine.get_main_loop().process_frame
	var badge: PurseBadge = hud.purse
	var before := badge.count_text()
	Game.buy("bread")
	var after := badge.count_text()
	var rect := badge.get_global_rect()
	var screen := UiStyle.screen(badge)
	hud.free()
	Game.obols = was[0]
	Game.bag = was[1]
	check(before == "4", "the coin does not show the purse: '%s'" % before)
	check(after == "3", "the coin does not follow a purchase: '%s'" % after)
	check(rect.end.x > screen.x - 60.0 and rect.position.y < 140.0, "the purse is not in the top right corner: %s" % rect)


## The finds and lamps lines are not kept on screen: each comes up with its own
## event (a new find, a lamp lit) and goes again.
func test_the_counts_come_up_only_with_a_find_or_a_lamp() -> void:
	var hud: CanvasLayer = load("res://scenes/ui/hud.tscn").instantiate()
	Engine.get_main_loop().root.add_child(hud)
	await Engine.get_main_loop().process_frame
	var at_start: bool = hud.counter_shown() or hud.lamps_shown()
	hud._on_discovered(null, false)
	var on_old: bool = hud.counter_shown()
	hud._on_discovered(null, true)
	var on_find: bool = hud.counter_shown()
	var lamps_on_find: bool = hud.lamps_shown()
	hud._on_lamp_lit(1, 9)
	var on_lamp: bool = hud.lamps_shown()
	hud._counter_tween.custom_step(99.0)
	hud._lamps_tween.custom_step(99.0)
	var gone: bool = not hud.counter_shown() and not hud.lamps_shown()
	hud.free()
	check(not at_start, "the counts are up before anything was found or lit")
	check(not on_old, "a find seen again brings the counter up")
	check(on_find and not lamps_on_find, "a find does not bring up the counter alone")
	check(on_lamp, "a lamp lit does not bring up the lamps line")
	check(gone, "the counts stay up")
