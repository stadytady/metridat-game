extends "res://tests/test_case.gd"
## A saved walk: written and read back as it was, put back quietly (no find
## panel, no catch of a flame), a lamp known by where it stands; the title offers
## Continue and New walk only when there is one; automation never writes.

const PATH := "user://test_save.cfg"


func _keep() -> Dictionary:
	return {"found": Game.found.duplicate(), "talked": Game.talked.duplicate(), "talks": Game.talks.duplicate(), "quests": Game.quests.duplicate()}


func _back(k: Dictionary) -> void:
	Game.found = k.found
	Game.talked = k.talked
	Game.talks = k.talks
	Game.quests = k.quests


func test_a_walk_is_written_and_read_back() -> void:
	var data := {"version": SaveGame.VERSION, "found": [&"coin_stater", &"sherd_kerch"], "talked": {"potter": true},
		"talks": {"potter": 2}, "quests": {"hook": Quests.FOUND}, "lamps": ["10,52,-3"], "pos": Vector3(4.5, 5.2, -1.0), "yaw": 1.25}
	check(SaveGame.write(data, PATH) == OK, "the save is not written")
	var back := SaveGame.read(PATH)
	check((back.pos as Vector3).is_equal_approx(data.pos) and is_equal_approx(float(back.yaw), 1.25), "the place does not come back: %s" % [back])
	check(Array(back.found).size() == 2 and int((back.quests as Dictionary)["hook"]) == Quests.FOUND, "the finds or errands do not come back: %s" % [back])
	check(SaveGame.exists(PATH), "a written save does not exist")
	# another version is not read as this one
	var future := ConfigFile.new()
	future.set_value("save", "version", SaveGame.VERSION + 1)
	future.save(PATH)
	check(SaveGame.write(data, PATH) != OK, "overwrote a future save")
	check(SaveGame.read(PATH).is_empty(), "a save of another version is read")
	SaveGame.erase(PATH)
	check(not SaveGame.exists(PATH), "an erased save is still there")


## Every field snapshot() writes must pass _load_file's type checks: the two
## lists are separate, and a field that drifts would turn every autosave into
## ERR_FILE_CORRUPT (and the slot into "damaged"). State is set through the
## game's own calls, so their real types are what gets written.
func test_a_full_snapshot_round_trips() -> void:
	var kept := _keep()
	var was := {"visited": Game.visited.duplicate(), "weather": Game.weather_seed, "obols": Game.obols,
		"bag": Game.bag.duplicate(), "deeds": Game.deeds.duplicate(), "jobs": Game.jobs.duplicate(), "dreamed": Game.dreamed}
	Game.found[&"coin_stater"] = true
	Game.visited[&"LOC_STREET"] = true
	Game.talked["potter"] = true
	Game.talks["potter"] = 2
	Game.quests["hook"] = Quests.DONE
	Game.weather_seed = 7
	Game.obols = 9
	Game.bag = {}
	Game.jobs = {}
	Game.pick_up("amber_bead")
	Game.deeds["picked:amber_bead"] = true
	Game.take_job("bread_round")
	Game.deliver("bread_round")
	Game.dreamed = true
	var data := SaveGame.snapshot(Vector3(1, 2, 3), 0.5)
	SaveGame.erase(PATH)
	var err := SaveGame.write(data, PATH)
	var slot := SaveGame.inspect_slot(PATH)
	var back: Dictionary = slot.get("data", {})
	SaveGame.erase(PATH)
	_back(kept)
	Game.visited = was.visited
	Game.weather_seed = was.weather
	Game.obols = was.obols
	Game.bag = was.bag
	Game.deeds = was.deeds
	Game.jobs = was.jobs
	Game.dreamed = was.dreamed
	check(not (data.jobs as Dictionary).is_empty() and not (data.bag as Dictionary).is_empty(), "the job or the pick-up did not happen: %s" % [data])
	check(err == OK, "a full snapshot is not written: %s" % error_string(err))
	check(slot.state == SaveGame.State.VALID, "a full snapshot reads back as state %d" % slot.state)
	for k: String in data:
		check(back.has(k), "%s is lost on the way" % k)
		if k != "saved_at":
			check(var_to_str(back.get(k)) == var_to_str(data[k]) or str(back.get(k)) == str(data[k]), "%s comes back as %s, not %s" % [k, back.get(k), data[k]])


func test_recovery_and_damaged_slot() -> void:
	SaveGame.erase(PATH)
	var data := {"version": SaveGame.VERSION, "found": [], "obols": 6}
	check(SaveGame.write(data, PATH) == OK, "initial write failed")
	data.obols = 8
	check(SaveGame.write(data, PATH) == OK, "replacement failed")
	data.obols = 10
	check(SaveGame.write(data, PATH) == OK, "backup rotation failed")
	check(SaveGame.read(PATH).get("obols") == 10, "newest generation missing")
	var broken := ConfigFile.new()
	broken.set_value("save", "version", SaveGame.VERSION)
	broken.set_value("save", "found", 42)
	broken.save(PATH)
	check(SaveGame.read(PATH).get("obols") == 8, "backup not recovered")
	check(SaveGame.write(data, PATH) == OK and SaveGame.read(PATH).get("obols") == 10, "repair failed")
	SaveGame.erase(PATH)
	broken.save(PATH)
	check(SaveGame.inspect_slot(PATH).state == SaveGame.State.DAMAGED, "bad slot looks empty")
	check(SaveGame.write(data, PATH) != OK, "bad slot overwritten")
	SaveGame.erase(PATH)


func test_dream_is_local_to_a_walk() -> void:
	var before := SaveGame.snapshot(Vector3.ZERO, 0.0)
	Game.dreamed = true
	var completed := SaveGame.snapshot(Vector3.ZERO, 0.0)
	SaveGame.apply({"found": []})
	check(not Game.dreamed, "a different walk inherited the dream")
	SaveGame.apply(completed)
	check(Game.dreamed, "the dream was forgotten")
	SaveGame.apply({"found": [&"bronze_mirror"]})
	check(Game.dreamed, "an older walk with the mirror lost its dream")
	SaveGame.apply(before)


func test_broken_slot_does_not_start_a_new_walk() -> void:
	var title := _title()
	var cfg := ConfigFile.new()
	cfg.set_value("save", "version", SaveGame.VERSION + 1)
	cfg.save(SLOT_PATHS[0])
	title.open()
	title.finish_intro()
	title.start()
	check(title._listing and not title._fading, "start overwrites a future slot")
	title.choose_slot(0)
	check(not title._fading, "direct slot choice overwrites a future slot")
	title.choose_slot(1)
	check(title._fading and SaveGame.slot == 1, "an empty slot cannot be used")
	_done(title)


func test_seal_reward_is_in_completion_snapshot() -> void:
	var before := Game.quests.duplicate()
	var purse := Game.obols
	Game.quests["seal"] = Quests.FOUND
	var paid := []
	var record := func(_id: String, _state: int) -> void: paid.append(Game.obols)
	Game.quest_changed.connect(record)
	Game.complete_quest("seal")
	Game.complete_quest("seal")
	Game.quest_changed.disconnect(record)
	check(paid == [purse + 2] and Game.obols == purse + 2, "wrong reward at save time")
	Game.obols = purse
	Game.quests = before


func test_a_walk_is_put_back_quietly() -> void:
	var kept := _keep()
	var lamp: Lamp = load("res://scenes/interactables/lamp.tscn").instantiate()
	lamp.position = Vector3(1.0, 5.2, -0.3)
	Engine.get_main_loop().root.add_child(lamp)
	var panels := [0]
	var on_find := func(_d: Discovery, _n: bool) -> void: panels[0] += 1
	var lit_signals := [0]
	var on_lit := func(_l: int, _t: int) -> void: lit_signals[0] += 1
	Game.discovered.connect(on_find)
	Game.lamp_lit.connect(on_lit)
	var restored := [false]
	var on_restored := func() -> void: restored[0] = true
	Game.state_restored.connect(on_restored)
	SaveGame.apply({"found": [&"coin_stater"], "talked": {"potter": true}, "talks": {"potter": 2},
		"quests": {"hook": Quests.FOUND}, "lamps": [SaveGame.lamp_key(lamp.global_position)]})
	var ok_state: bool = Game.found.has(&"coin_stater") and Game.talked.get("potter", false) and Game.quest_state("hook") == Quests.FOUND
	var lit := lamp.lit
	var silent := not lamp.just_caught()
	Game.discovered.disconnect(on_find)
	Game.lamp_lit.disconnect(on_lit)
	Game.state_restored.disconnect(on_restored)
	lamp.free()
	_back(kept)
	check(ok_state, "the finds, talks or errands are not put back")
	check(lit and silent, "the saved lamp is not lit, or it caught with a sound")
	check(panels[0] == 0 and lit_signals[0] == 0, "putting the walk back fired %d find panels and %d lamp signals" % [panels[0], lit_signals[0]])
	check(restored[0], "nothing hears that the walk came back")


## A save naming a find this version does not have counts it for nothing.
func test_a_find_the_world_no_longer_has_does_not_count() -> void:
	var kept := _keep()
	var before := Game.found_count()
	Game.found[&"a_find_long_gone"] = true
	var after := Game.found_count()
	_back(kept)
	check(after == before, "a find the world does not have counted: %d -> %d" % [before, after])


const SLOT_PATHS := ["user://test_slot_1.cfg", "user://test_slot_2.cfg", "user://test_slot_3.cfg"]


func _title() -> CanvasLayer:
	for p: String in SLOT_PATHS:
		SaveGame.erase(p)
	var title: CanvasLayer = load("res://scripts/ui/title_screen.gd").new()
	title.paths = SLOT_PATHS.duplicate()
	Engine.get_main_loop().root.add_child(title)
	return title


func _done(title: CanvasLayer) -> void:
	title.free()
	Game.ui_blocking = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SaveGame.slot = 0
	for p: String in SLOT_PATHS:
		SaveGame.erase(p)


func test_the_title_offers_continue_only_with_a_save() -> void:
	var title := _title()
	title.open()
	var fresh: bool = title._start.get_meta(&"key") == "UI_START" and not title._new.visible
	SaveGame.write({"version": SaveGame.VERSION, "found": [], "saved_at": 100}, SLOT_PATHS[1])
	title.open()
	var saved: bool = title._start.get_meta(&"key") == "UI_CONTINUE" and title._new.visible
	var which := [""]
	title.started.connect(func() -> void: which[0] = "started")
	title.continued.connect(func() -> void: which[0] = "continued")
	title.start()
	var slot := SaveGame.slot
	_done(title)
	check(fresh, "the title offers Continue with no save")
	check(saved, "the title does not offer Continue and Walks with a save")
	check(which[0] == "continued" and slot == 1, "START on a saved walk does not continue it (%s, slot %d)" % [which[0], slot])


## START goes on with the walk saved last, whichever slot it is in.
func test_continue_takes_the_latest_walk() -> void:
	SaveGame.write({"version": SaveGame.VERSION, "found": [], "saved_at": 300}, SLOT_PATHS[0])
	SaveGame.write({"version": SaveGame.VERSION, "found": [], "saved_at": 900}, SLOT_PATHS[2])
	SaveGame.write({"version": SaveGame.VERSION, "found": [], "saved_at": 500}, SLOT_PATHS[1])
	var latest := SaveGame.latest(SLOT_PATHS)
	for p: String in SLOT_PATHS:
		SaveGame.erase(p)
	check(latest == 2, "the latest walk is slot %d" % latest)
	check(SaveGame.latest(SLOT_PATHS) == -1, "a walk is found in empty slots")
	check(SaveGame.slot_path(0) == SaveGame.PATH, "the first slot is not the old save's file")
	var paths := {}
	for i in SaveGame.SLOTS:
		paths[SaveGame.slot_path(i)] = true
	check(paths.size() == SaveGame.SLOTS, "two slots share a file")


## Arrowed onto an empty slot in the list, Enter starts a new walk there and
## leaves the saved one alone; FORGET A WALK then a slot wipes that one.
func test_a_new_walk_goes_in_an_empty_slot() -> void:
	var title := _title()
	var registry := Game.registry
	Game.registry = {}
	Game.register(load("res://data/discoveries/coin_stater.tres"))
	Game.register(load("res://data/discoveries/bronze_mirror.tres"))
	SaveGame.write({"version": SaveGame.VERSION, "found": [&"coin_stater", &"bronze_mirror", &"gone"], "saved_at": 100}, SLOT_PATHS[0])
	title.open()
	title.finish_intro()  # the first key only finishes the opening
	title.show_slots(true)
	var listed: bool = title._slots[0].visible and not title._start.visible and title._forget.visible
	var rows: Array = title._slots.map(func(b: Button) -> String: return b.text)
	title._slots[1].grab_focus()
	var which := [""]
	title.started.connect(func() -> void: which[0] = "started")
	title.continued.connect(func() -> void: which[0] = "continued")
	var ev := InputEventAction.new()
	ev.action = &"ui_accept"
	ev.pressed = true
	title._input(ev)
	var slot := SaveGame.slot
	var kept := SaveGame.exists(SLOT_PATHS[0])
	_done(title)
	Game.registry = registry
	check(listed, "Walks does not list the slots")
	check(String(rows[0]).contains("1/1"), "the saved slot's line: %s" % rows[0])
	check(String(rows[1]) == (tr("UI_SLOT_EMPTY") % 2).to_upper(), "the empty slot's line: %s" % rows[1])
	check(which[0] == "started" and slot == 1, "Enter on an empty slot did %s in slot %d" % [which[0], slot])
	check(kept, "a new walk wiped the saved one")


func test_forget_a_walk_wipes_the_chosen_slot() -> void:
	var title := _title()
	SaveGame.write({"version": SaveGame.VERSION, "found": [], "saved_at": 100}, SLOT_PATHS[2])
	title.open()
	title.finish_intro()
	title.show_slots(true)
	var which := [""]
	title.started.connect(func() -> void: which[0] = "started")
	title.continued.connect(func() -> void: which[0] = "continued")
	title._forget.pressed.emit()
	var marked: bool = title._slots[2].text.begins_with((tr("UI_SLOT_FORGET_ROW") % "").to_upper())
	title.choose_slot(2)
	var gone := not SaveGame.exists(SLOT_PATHS[2])
	var reads: String = title._start.get_meta(&"key")
	_done(title)
	check(marked, "FORGET A WALK does not mark the rows")
	check(gone, "the chosen walk was not forgotten")
	check(which[0] == "", "forgetting a walk started one (%s)" % which[0])
	check(reads == "UI_START", "with no walk left START reads %s" % reads)


func test_automation_never_writes_a_save() -> void:
	# the player's own save (if a developer has one) is left alone: only check
	# that nothing new is written
	var before := FileAccess.get_modified_time(SaveGame.PATH) if FileAccess.file_exists(SaveGame.PATH) else -1
	var main: Node = load("res://scripts/core/main.gd").new()
	main.save_now()  # not started: as in shots, walkthrough, trailer
	var after := FileAccess.get_modified_time(SaveGame.PATH) if FileAccess.file_exists(SaveGame.PATH) else -1
	main.free()
	check(after == before, "a save was written without a walk being played")


func test_impossible_progress_does_not_replace_a_good_slot() -> void:
	SaveGame.erase(PATH)
	var data := {"version": SaveGame.VERSION, "found": ["coin_stater"]}
	check(SaveGame.write(data, PATH) == OK, "base save")
	for bad: Dictionary in [{"obols": -3}, {"quests": {"hook": 99}}, {"bag": {"cup": -1}},
			{"jobs": {"bread_round": 3}}, {"talks": {"actor": -1}}, {"intro": "unknown"}]:
		check(SaveGame.write(data.merged(bad), PATH) != OK, "accepted %s" % bad)
	check(SaveGame.read(PATH) == data, "lost good progress")
	check(SaveGame.write(data.merged({"pos": Vector3(99999, 0, 99999)}), PATH) == OK, "lost finds")
	check(SaveGame.read(PATH).pos == Topo.spawn_point(), "unsafe position")
	for point: Vector3 in [Vector3(-160, 20, 0), Vector3(110, 0, 40), Vector3(0, 1, 200)]:
		check(SaveGame.write(data.merged({"pos": point}), PATH) == OK, "recovery failed")
		check(SaveGame.read(PATH).pos == Topo.spawn_point(), "beyond playable wall %s" % point)
	for point: Vector3 in [Vector3(-153, 22, 52), Vector3(Topo.pier_x1() - 0.5, Topo.PIER_H, Topo.PIER_Z)]:
		check(SaveGame.write(data.merged({"pos": point}), PATH) == OK, "valid position failed")
		var back := SaveGame.read(PATH)
		check(point.is_equal_approx(back.pos), "lost valid point %s" % point)
	SaveGame.erase(PATH)
