extends Node
## Frames for a person to look at, started by user args after "--":
##   --shots [--out=DIR] [--only=a,b] [--lang=ru] [--time=0..1] [--lamps]   save a PNG per viewpoint of World.viewpoints()
##                                      (the final composited frame: world + post + UI)
##   --at=x,z --yaw=deg [--pitch=deg --name=x]   one frame from anywhere
##   --clip=VIEW [--seconds=N] [--lamps]  hold a viewpoint for N s (record with --write-movie)
## Director adds it next to itself; the walkthrough stays in director.gd.

var _out := "user://shots"
var _failed := false
var _only: PackedStringArray = []
## --shard=k/n: one shard of the viewpoints and the UI phases (CI renders two
## halves in parallel to halve the lavapipe time).
var _shard := ""
## --text=1.4: every UI text at that size (the accessibility setting).
## A single shot from anywhere: "--at=x,z" and "--yaw=degrees".
var _at := ""
var _at_yaw := 0.0
var _at_name := ""
var _at_pitch := 0.0
## Where the wall's relay stands in the watch shots: the fourth and fifth posts
## have their torches up (WallWatch.calls), the tower in "watch_roof" among them.
const WATCH_SHOT_CLOCK := 10.9


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",")
		elif a.begins_with("--shard="):
			_shard = a.substr(8)
		elif a.begins_with("--at="):
			# A shot from anywhere: --at=x,z looks along --yaw (degrees, 0 = -z).
			_at = a.substr(5)
		elif a.begins_with("--yaw="):
			_at_yaw = a.substr(6).to_float()
		elif a.begins_with("--name="):
			_at_name = a.substr(7)
		elif a.begins_with("--pitch="):
			# degrees below the horizon, for things on the ground close by
			_at_pitch = a.substr(8).to_float()
	if "--shots" in OS.get_cmdline_user_args():
		_shots.call_deferred()
	else:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--clip="):
				_clip.call_deferred(a.substr(7))


func _main() -> Node:
	return get_parent()


## One shard of a list: "k/n" keeps the k-th item of every n, in the order given.
## Empty when the shard is not "k/n" with 1 <= k <= n. Used by --shard and tested.
static func shard_pick(all: Array, shard: String) -> PackedStringArray:
	var out := PackedStringArray()
	var parts := shard.split("/")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return out
	var k := int(parts[0])
	var n := int(parts[1])
	if n < 1 or k < 1 or k > n:
		return out
	for i in all.size():
		if i % n == k - 1:
			out.append(String(all[i]))
	return out


func _inspectables() -> Dictionary:
	return DIRECTOR.inspectables(get_tree())


func _open_title() -> CanvasLayer:
	return DIRECTOR.open_title(_main())


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


const DIRECTOR := preload("res://scripts/core/director.gd")


func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	var player: CharacterBody3D = _main().player()
	player.set_physics_process(false)
	if "--lamps" in OS.get_cmdline_user_args():
		for lamp: Lamp in Game.lamps:
			lamp.interact()
	await _frames(10)
	# A one-off look from anywhere, so a new prop can be checked without editing
	# World.viewpoints() first: --at=x,z --yaw=deg [--name=look].
	if _at != "":
		await _shot_at(player)
		await DIRECTOR.finish_run(get_tree(), int(_failed))
		return
	var vps: Dictionary = _main().world.viewpoints()
	if _only.is_empty() and _shard != "":
		# one shard of everything the default run renders: the viewpoints and the
		# three phases after them
		var all: Array = vps.keys()
		all.append_array(["ui", "finds", "end"])
		_only = shard_pick(all, _shard)
	for name: String in vps:
		if not _only.is_empty() and name not in _only:
			continue
		var eye: Vector3 = vps[name][0]
		# the last place's name is still fading in the corner: put it out
		_main().get_node("HUD").clear_toast()
		player.global_position = eye - Vector3(0, 1.6, 0)
		player.look_at_point(vps[name][1])
		player.camera.position.y = 0.0
		if name.begins_with("watch"):
			# mid-relay, so the night shots show torches going up along the wall
			var watch: WallWatch = _main().world.find_child("WallWatch", true, false)
			if watch != null and watch.lit:
				watch.clock = WATCH_SHOT_CLOCK
		if name.begins_with("arrival"):
			# the ship coming in: mid-glide, lines going ashore, unloading
			var arr: Arrival = _main().world.find_child("Arrival", true, false)
			var c := Arrival.SAIL_IN
			var b: float = {"arrival_in": Arrival.GLIDE * 0.45, "arrival_lines": Arrival.GLIDE + 3.5}.get(name, Arrival.UNLOAD_AT + 45.0)
			arr.set_clock(c + b, c)
		await _frames(8)
		_save(name)
	if _only.is_empty() or "ui" in _only:
		await _ui_shots(player)
	if _only.is_empty() or "finds" in _only:
		await _find_shots()
	if _only.is_empty() or "end" in _only:
		await _end_shot()
	# the prologue's voyage in; only on request, it changes the hour and the game state
	if "voyage" in _only:
		await _voyage_shots()
	# the knucklebones table: bones in the air, then lying with the sums in
	if "astragal" in _only:
		await _astragal_shots()
	# the people of the back streets, one frame each from in front of them
	if "smoke" in _only:
		await _smoke_shots(player)
	if "lanefolk" in _only:
		await _lanefolk_shots(player)
	if "folk" in _only:
		await _folk_shots(player)
	_report_perf()
	await DIRECTOR.finish_run(get_tree(), int(_failed))


const BACKDROP := preload("res://scripts/world/backdrop.gd")


## Each person in the back streets (Backdrop) from a few steps in front, a
## little above, so a pose that sinks into a wall or floats over a step shows.
func _lanefolk_shots(player: CharacterBody3D) -> void:
	var bd: Node = _main().world.find_child("Backdrop", true, false)
	if bd == null:
		return
	for n: Npc in bd.find_children("*", "Npc", true, false):
		if not n.visible:
			continue
		var front := Vector3(-sin(n.rotation.y), 0, -cos(n.rotation.y))
		var houses: Array = BACKDROP.plan()
		var shot := 0
		for side: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
			if shot >= 2:
				break
			var dir := front.rotated(Vector3.UP, side)
			var eye := n.global_position + dir * 2.4 + Vector3(0, 1.3, 0)
			# not from inside a house: the walls are culled from within
			if BACKDROP.on_house(houses, eye.x, eye.z, 0.4):
				continue
			shot += 1
			player.global_position = eye - Vector3(0, 1.6, 0)
			player.look_at_point(n.global_position + Vector3(0, 0.6 * n.figure_scale, 0))
			player.camera.position.y = 0.0
			await _frames(6)
			_save("lane_%s_%d" % [n.name, shot])


## A line of passers-by on the hill's terrace, each from their own key, as
## Npc builds them: men and women, every one with traits of their own (skin,
## hair, build, hat, mantle), two rows of six facing the camera (--only=folk).
func _folk_shots(player: CharacterBody3D) -> void:
	var c := Topo.HILL_CENTER
	var top := Topo.HILL_PLATFORM_TOP
	var row := Node3D.new()
	row.name = "FolkLine"
	_main().world.add_child(row)
	for i in 12:
		var n := Npc.new()
		n.npc_id = "folk%d" % i
		n.talkable = false
		n.solid = false
		n.stops_for_player = false
		if i % 3 == 2:
			n.look = {"woman": true, "skirt": "long", "cloth": Figure.DYES[i % Figure.DYES.size()]}
		# the east half of the terrace (the actor rehearses in the west), the back
		# row staggered so each shows between two in front
		n.position = Vector3(c.x + 1.2 + (i % 6) * 1.05 + (i / 6) * 0.52, top, c.y + 1.0 + (i / 6) * 1.5)
		n.rotation.y = 0.0  # faces -z, towards the camera
		row.add_child(n)
	await _frames(4)
	player.global_position = Vector3(c.x + 4.1, top, c.y - 3.4)
	player.look_at_point(Vector3(c.x + 4.1, top + 1.0, c.y + 1.6))
	player.camera.position.y = 0.0
	await _frames(6)
	_save("folk_line")
	row.queue_free()
	await _frames(2)


## One plume of each smoke kind over the roofs, from the air beside it, so the
## three can be told apart (--only=smoke).
func _smoke_shots(player: CharacterBody3D) -> void:
	var bd: Node = _main().world.find_child("Backdrop", true, false)
	if bd == null:
		return
	var done := {}
	for s: GPUParticles3D in bd._smoke:
		var kind := String(s.get_meta(&"kind", ""))
		if done.has(kind):
			continue
		done[kind] = true
		var at := s.global_position + Vector3(0, 1.4, 0)
		var eye := at + Vector3(6.5, 1.0, 6.5)
		player.global_position = eye - Vector3(0, 1.6, 0)
		player.look_at_point(at)
		player.camera.position.y = 0.0
		await _frames(150)  # let the plume fill out
		_save("smoke_%s" % kind)


## The knucklebones table mid-throw and after the bones have come to rest.
func _astragal_shots() -> void:
	var p: CanvasLayer = load("res://scripts/ui/astragal_panel.gd").new()
	_main().add_child(p)
	p.open()
	p._armed = true
	await _frames(5)
	p._key(true, true)
	# drive the table's clock by hand: the shots run at whatever speed lavapipe manages
	p._table._t = 0.0
	for pair: Array in [[0.32, "astragal_fly"], [1.45, "astragal_children"]]:
		p._table._t = float(pair[0]) - 1.0 / 60.0
		p._table._process(1.0 / 60.0)
		p._table.set_process(false)
		await _frames(4)
		_save(pair[1])
		p._table.set_process(true)
	while p.throwing():
		p._table._process(0.05)
		await get_tree().process_frame
	await _frames(4)
	_save("astragal_done")
	p.close()


## The voyage in at a few moments of it, and the cut to the pier.
func _voyage_shots() -> void:
	var p := Prologue.new()
	p.name = "Prologue"
	_main().add_child(p)
	p.begin()
	await _frames(30)
	for t: float in [2.5, 4.5, 8.0, 13.5, 16.0, 20.0, 23.0]:
		p._voyage_t = t
		p._follow()
		await _frames(8)
		_save("voyage_%02d" % int(t))
	p.skip()
	await p.landed
	await _frames(8)
	_save("voyage_pier")
	# the night after the talk: the stern at night and at dawn, then the climb
	var panel: Node = _main().get_node("DialoguePanel")
	await _frames(30)
	panel.close()
	while p.stage != "night":
		await get_tree().process_frame
	await get_tree().create_timer(Prologue.DARK + 1.2).timeout
	_save("night_stern")
	while p.stage != "dawn":
		await get_tree().process_frame
	await get_tree().create_timer(Prologue.DARK + 1.2).timeout
	_save("night_dawn")
	while p.stage != "climb":
		await get_tree().process_frame
	for at: float in [0.03, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.88, 0.94, 0.98]:
		while p.climb_u < at and p.stage == "climb":
			await get_tree().process_frame
		_save("night_climb_%02d" % int(at * 100.0))
		print("climb %.2f at %s" % [at, p._cam.global_position])
	await p.finished
	await _frames(8)
	_save("night_hill")


## Prompt, info panel and pause menu over the agora.
## One frame from an arbitrary spot: eye at ground + 1.6 m, looking along yaw.
func _shot_at(player: CharacterBody3D) -> void:
	var bits := _at.split(",")
	var x := bits[0].to_float()
	var z := bits[1].to_float() if bits.size() > 1 else 0.0
	var eye := Vector3(x, Topo.surface(x, z) + 1.6, z)
	player.global_position = eye - Vector3(0, 1.6, 0)
	var yaw := deg_to_rad(_at_yaw)
	player.look_at_point(eye + Vector3(-sin(yaw), -tan(deg_to_rad(_at_pitch)), -cos(yaw)) * 14.0)
	player.camera.position.y = 0.0
	await _frames(10)
	var name := _at_name if _at_name != "" else "at_%d_%d" % [roundi(x), roundi(z)]
	_save(name)


func _ui_shots(player: CharacterBody3D) -> void:
	var hud: Node = _main().get_node("HUD")
	hud.set_visible_ui(false)
	var title := _open_title()
	await _frames(10)
	_save("ui_title")
	# the walks: one saved, two empty (scratch files, not the player's saves)
	var slot_files: Array = ["user://shot_slot_1.cfg", "user://shot_slot_2.cfg", "user://shot_slot_3.cfg"]
	SaveGame.write({"version": SaveGame.VERSION, "found": ["coin_stater", "sherd_kerch", "anchor_stock"],
			"saved_at": int(Time.get_unix_time_from_system())}, slot_files[0])
	title.paths = slot_files
	title.open()
	title.finish_intro()
	title.show_slots(true)
	await _frames(6)
	_save("ui_slots")
	title.show_slots(false)
	title.start()
	for f: String in slot_files:
		SaveGame.erase(f)
	SaveGame.slot = 0
	title.queue_free()
	hud.set_visible_ui(true)
	var stele: Node3D = _inspectables().get("inscription_stele")
	player.global_position = Vector3(22.0, Topo.AGORA_H, -0.9)
	player.look_at_point(stele.global_position + Vector3(0, 1.1, 0))
	player.camera.position.y = 0.0
	player.set_physics_process(true)
	player.bot_enabled = true
	await _frames(12)
	_save("ui_prompt")
	player.interactor.try_interact()
	await _frames(6)
	_save("ui_info")
	_main().get_node("InfoPanel").close()
	var potter: Npc = get_tree().get_nodes_in_group(&"npc").filter(func(n: Node) -> bool: return n.npc_id == "potter").front()
	if potter:
		player.global_position = Vector3(13.4, Topo.AGORA_H, 7.0)
		player.look_at_point(potter.global_position + Vector3(0, 0.9, 0))
		await _frames(6)
		player.interactor.try_interact()
		var dlg: Node = _main().get_node("DialoguePanel")
		dlg.advance()
		await _frames(6)
		_save("ui_dialogue")
		dlg.close()
	var jrn: Node = _main().get_node("JournalPanel")
	jrn.open()
	await _frames(6)
	_save("ui_journal")
	jrn.close()
	# the way-book's bag page, with a few things in it and a deed done
	var goals: GoalsPanel = _main().get_node("GoalsPanel")
	var was := [Game.obols, Game.bag.duplicate(), Game.deeds.duplicate()]
	Game.obols = 3
	Game.purse_changed.emit(Game.obols)
	Game.bag = {"cup": 1, "bread": 2, "amber": 1}
	Game.deeds = {"fish_supper": true}
	goals.open()
	goals._set_page(2)
	await _frames(6)
	_save("ui_bag")
	Game.bag = {}
	Game.deeds = {}
	goals._set_page(2)
	await _frames(6)
	_save("ui_bag_empty")
	for id: String in Goods.LIST:
		Game.bag[id] = 1
	for id: String in Goods.DEEDS:
		Game.deeds[id] = true
	goals._set_page(2)
	await _frames(6)
	_save("ui_bag_full")
	# Exercise both legs of a quest without changing the saved walk.
	var old_quests := Game.quests
	Game.quests = {"hook": Quests.TAKEN, "lamp": Quests.FOUND, "astragal": Quests.TAKEN}
	goals._set_page(3)
	await _frames(6)
	_save("ui_map")
	Game.quests = old_quests
	goals.close()
	Game.obols = was[0]
	Game.purse_changed.emit(Game.obols)
	Game.bag = was[1]
	Game.deeds = was[2]
	var pause: Node = _main().get_node("PauseMenu")
	pause.open()
	await _frames(6)
	_save("ui_pause")
	pause.show_keys()
	await _frames(6)
	_save("ui_controls")
	# the same page and the dialogue hint as a pad player sees them
	Game.set_pad(true)
	pause.show_keys()
	await _frames(6)
	_save("ui_controls_pad")
	Game.set_pad(false)
	pause.show_credits()
	await _frames(6)
	_save("ui_credits")
	pause.close()


## THE END over black (the dream's last screen), for a look at it.
func _end_shot() -> void:
	var end: CanvasLayer = load("res://scripts/ui/end_screen.gd").new()
	_main().add_child(end)
	end.play()
	end.skip_to_keys()
	await _frames(6)
	_save("ui_end")
	end.queue_free()


## The info panel with its viewer for every find, to look at each model large.
func _find_shots() -> void:
	var info: Node = _main().get_node("InfoPanel")
	for d: Discovery in Game.registry.values():  # all of them, the dream's too
		info.show_discovery(d)
		await _frames(12)
		_save("find_%s" % d.id)
		info.close()
		await _frames(2)


func _save(name: String) -> void:
	var path := _out.path_join("%s.png" % name)
	if not write_frame(get_viewport().get_texture().get_image(), path):
		_failed = true
		push_error("Missing or blank frame " + path)
		return
	print("shot ", path)


## Reopen the PNG: a successful capture must survive decoding and contain detail.
static func write_frame(img: Image, path: String) -> bool:
	if img == null or img.is_empty() or img.save_png(path) != OK:
		return false
	var png := Image.new()
	if png.load(path) != OK or png.get_size() != img.get_size():
		return false
	var first := png.get_pixel(0, 0)
	for y in range(0, png.get_height(), maxi(1, png.get_height() >> 6)):
		for x in range(0, png.get_width(), maxi(1, png.get_width() >> 6)):
			var c := png.get_pixel(x, y)
			if c.a > 0.0 and maxf(absf(c.r - first.r), maxf(absf(c.g - first.g), absf(c.b - first.b))) > 0.02:
				return true
	return false


func _clip(view: String) -> void:
	var seconds := 4.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seconds="):
			seconds = a.substr(10).to_float()
	var player: CharacterBody3D = _main().player()
	player.set_physics_process(false)
	_main().get_node("HUD").visible = false
	if "--lamps" in OS.get_cmdline_user_args():
		for lamp: Lamp in Game.lamps:
			lamp.interact()
	var vp: Array = _main().world.viewpoints()[view]
	player.global_position = vp[0] - Vector3(0, 1.6, 0)
	player.look_at_point(vp[1])
	player.camera.position.y = 0.0
	await get_tree().create_timer(seconds).timeout
	get_tree().quit()


func _report_perf() -> void:
	print("perf draw_calls=%d primitives=%d objects=%d video_mem_mb=%.1f" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
	])
