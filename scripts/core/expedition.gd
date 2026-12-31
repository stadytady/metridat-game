class_name Expedition
extends Node
## Where a new walk begins: an excavation in our own day (DigSite). The player
## breaks the crust with a pick, fetches a soft brush and uncovers a bronze
## mirror. The crew leader speaks before the
## day's end: dusk at the camp, the tent, and sleep - and the night becomes the
## voyage into the strait two and a half thousand years back (Prologue).
## And where it ends: after the dream, the same tent in the morning, lying on
## the sleeping bag under the canvas the wind is moving, while the credits run
## (begin_morning, from Dream.the_end).
##
## The dig is a world of its own in its own SubViewport, drawn over the city's
## (the city's view stops drawing and its world stops processing meanwhile),
## with its own player; Main.player() answers with that one while it lasts and
## the city's player leaves the "player" group, so NPC and HUD code that look
## for "the player" find the one walking about. Resume at stable work stages,
## never in the middle of a swing or a camera transition.

signal finished
signal checkpoint(step: String)

const DIG_LIGHT := preload("res://scripts/world/dig/dig_light.gd")
const PLAYER := preload("res://scenes/player/player.tscn")
## Morning at the square, the sun going down at the camp.
const DAY_HOUR := DayCycle.FIELD_MORNING
const EVENING_HOUR := 0.62
## The morning after the dream (the finale): low early light, a fresh wind on
## the canvas, and the eye of one lying on the sleeping bag looking up at the
## ridge and out of the door (both in the tent's own frame).
const MORNING_HOUR := 0.02
const MORNING_WIND := 1.0
## The head is propped a little on the bag, the eyes down the tent and out of
## its door: the canvas overhead, the camp and the steppe in the opening.
const LYING_EYE := Vector3(-0.3, 0.45, 0.16)
const LYING_LOOK := Vector3(3.2, 1.0, -0.05)
const LYING_FOV := 78.0
const WIND_DB := -14.0
const FADE := 1.2
## Strokes of the brush to clear the mirror; how far it sits sunk until then.
const STROKES := 3
const PICKS := [preload("res://assets/audio/pick_0.wav"), preload("res://assets/audio/pick_1.wav"),
		preload("res://assets/audio/pick_2.wav")]
const BRUSHES := [preload("res://assets/audio/brush_0.wav"), preload("res://assets/audio/brush_1.wav"),
		preload("res://assets/audio/brush_2.wav")]
const SUNK := 0.012
## Seconds to look at the mirror in the floor before the day ends.
const LOOK := 3.5

## pick → fetch → dig → found → talk → evening → sleep
var stage := ""
var _hits := 0
var brush_spot: UseSpot
var tool: Node3D
var _warned := false
var site: DigSite
var actor: CharacterBody3D
var light: Node
var viewport: SubViewport
var dig_spot: UseSpot
var bed: UseSpot
var strokes := 0
## The camera of the morning (no player then: only looking).
var lying: Camera3D
var _hid_hud := false

var _main: Node
var _fade: ColorRect


## Opens the dig and runs it to sleep; `finished` when the screen is black and
## the city is the world again.
func begin(step := "pick") -> void:
	_main = get_parent()
	_build_overlay()
	_fade.modulate.a = 1.0
	Game.expedition = true
	stage = "pick"
	_open_world()
	_main.get_node("HUD").clear_bark()
	_main.get_node("HUD").set_city_controls(false)
	# teleported, not walked in: no zone fires, so name the place here
	Game.location_entered.emit("LOC_DIG")
	_resume_work(step)
	await _tween(0.0, FADE)
	var hints := {"pick": "UI_DIG_TASK", "fetch": "UI_DIG_FETCH", "dig": "UI_DIG_RETURN", "evening": "UI_DIG_EVENING"}
	if hints.has(stage):
		_main.get_node("HUD").show_toast(hints[stage])


func _resume_work(step: String) -> void:
	if step == "pick":
		return
	_hits = 1 if step == "chipped" else site.blocks.size()
	for i in _hits:
		site.blocks.pop_back().queue_free()
	if not site.blocks.is_empty():
		return
	tool.queue_free()
	site.mirror.show()
	site.loose.show()
	dig_spot.on = false
	if step == "fetch":
		stage = "fetch"
		brush_spot.on = true
		return
	site.remove_child(site.brush_tool)
	if step in ["found", "evening"]:
		site.brush_tool.free()
		strokes = STROKES
		_clear_soil()
		if step == "found":
			_report()
		else:
			_set_evening()
		return
	stage = "dig"
	strokes = ["brush", "brush_1", "brush_2"].find(step)
	_clear_soil()
	_equip_brush()


## The finale: the morning after, lying in the tent with the canvas moving in
## the wind. Opens behind whatever fade the caller holds; close() ends it.
func begin_morning() -> void:
	_main = get_parent()
	Game.expedition = true
	_open_world(false, MORNING_HOUR)
	stage = "morning"
	site.wind = MORNING_WIND
	var hud: Node = _main.get_node("HUD")
	_hid_hud = hud.visible
	hud.set_visible_ui(false)
	var t: Array = DigSite.TENTS[DigSite.own_tent()]
	var c: Vector3 = t[0]
	var frame := Transform3D(Basis(Vector3.UP, deg_to_rad(float(t[1]))), Vector3(c.x, DigSite.ground(c.x, c.z), c.z))
	lying = Camera3D.new()
	lying.name = "Lying"
	lying.fov = LYING_FOV
	lying.near = 0.05
	viewport.add_child(lying)
	lying.global_position = frame * LYING_EYE
	lying.look_at(frame * LYING_LOOK, Vector3.UP)
	lying.make_current()


func _wind() -> void:
	var wind := AudioStreamPlayer.new()
	wind.bus = &"Camp"
	wind.name = "Wind"
	wind.stream = preload("res://assets/audio/wind.wav")
	wind.volume_db = WIND_DB
	viewport.add_child(wind)
	wind.play()


## The dig world in its own viewport, over the city's; the city stops. With
## `walker`, the digger and the things to do; without, only the place.
func _open_world(walker := true, hour := DAY_HOUR) -> void:
	var city_view: SubViewport = _main.viewport
	viewport = SubViewport.new()
	viewport.name = "DigView"
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	viewport.gui_disable_input = true
	viewport.audio_listener_enable_3d = true
	viewport.positional_shadow_atlas_size = 1024
	viewport.size = city_view.size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_main.screen.add_child(viewport)
	city_view.size_changed.connect(_sync_size)
	city_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	city_view.audio_listener_enable_3d = false
	_main.world.process_mode = Node.PROCESS_MODE_DISABLED

	light = DIG_LIGHT.new()
	light.name = "Light"
	light.hour = hour
	light.dawn = not walker
	viewport.add_child(light)
	site = DigSite.new()
	site.name = "DigSite"
	viewport.add_child(site)
	_wind()
	if not walker:
		return
	site.start_work(STROKES)
	(_main.world.get_node("Player") as Node).remove_from_group(&"player")
	actor = PLAYER.instantiate()
	actor.name = "Digger"
	actor.position = DigSite.START + Vector3(0, 0.05, 0)
	viewport.add_child(actor)
	actor.look_at_point(DigSite.MIRROR + Vector3(0, 0.3, 0))
	_main.actor = actor
	_main.get_node("HUD").bind_interactor(actor.interactor)

	dig_spot = UseSpot.new()
	dig_spot.name = "DigSpot"
	dig_spot.prompt_key = "UI_DIG_PICK"
	dig_spot.size = Vector3(0.9, 0.3, 0.9)
	dig_spot.position = DigSite.MIRROR + Vector3(0, 0.15, 0)
	dig_spot.used.connect(_work)
	site.add_child(dig_spot)
	site.mirror.position.y = DigSite.MIRROR.y - SUNK
	_hold(DigSite.Gear.pick())
	brush_spot = UseSpot.new()
	brush_spot.prompt_key = "UI_DIG_TAKE_BRUSH"
	brush_spot.size = Vector3(0.94, 0.68, 0.82)
	brush_spot.position = DigSite.placement(DigSite.CASE, -22) * Vector3(0, 0.35, -0.06)
	brush_spot.on = false
	brush_spot.used.connect(_take_brush)
	site.add_child(brush_spot)

	var tent: Array = DigSite.TENTS[DigSite.own_tent()]
	bed = UseSpot.new()
	bed.name = "Bed"
	bed.prompt_key = "UI_DIG_SLEEP"
	bed.size = Vector3(DigSite.TENT_SIZE.x, 1.2, DigSite.TENT_SIZE.z * 0.8)
	bed.position = (tent[0] as Vector3) + Vector3(0, 0.6, 0)
	bed.rotation.y = deg_to_rad(float(tent[1]))
	bed.on = false
	bed.used.connect(_sleep)
	site.add_child(bed)


func _physics_process(_delta: float) -> void:
	if stage not in ["pick", "fetch", "dig", "evening"] or Game.ui_blocking:
		return
	var p: Vector3 = actor.position
	if p.z < 7.0:
		_warned = false
	if not _warned and p.z > 10.0 and actor.velocity.z > 0.0 and absf(p.x - DigSite.trail_x(p.z)) < 1.65:
		_warned = true
		_main.get_node("HUD").show_bark("UI_DIG_SELF", "UI_DIG_EARLY")


func _sync_size() -> void:
	if is_instance_valid(viewport):
		viewport.size = _main.viewport.size


func _hold(item: Node3D) -> void:
	tool = item
	actor.camera.add_child(tool)
	tool.position = Vector3(0.46, -0.42, -0.72) if stage == "pick" else Vector3(0.21, -0.21, -0.35)
	tool.rotation = Vector3(-0.3, -0.55, 0.39)
	if stage == "pick":
		tool.rotation = Vector3(-0.34, -0.78, 0.22)


func _take_brush() -> void:
	if stage != "fetch":
		return
	stage = "dig"
	brush_spot.on = false
	site.remove_child(site.brush_tool)
	_equip_brush()
	checkpoint.emit("brush")
	_main.get_node("HUD").show_toast("UI_DIG_RETURN")


func _equip_brush() -> void:
	_hold(site.brush_tool)
	dig_spot.prompt_key = "UI_DIG_CLEAR"
	dig_spot.on = true


func _work() -> void:
	if not dig_spot.on or stage not in ["pick", "dig"]:
		return
	dig_spot.on = false
	var rest := tool.position
	var angle := tool.rotation
	var picking := stage == "pick"
	var swing := create_tween()
	if picking:
		swing.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		swing.tween_property(tool, "position", rest + Vector3(0.035, 0.13, 0.06), 0.16)
		swing.parallel().tween_property(tool, "rotation", Vector3(0.12, -0.9, 0.06), 0.16)
		swing.set_ease(Tween.EASE_IN)
		swing.tween_property(tool, "position", Vector3(0.105, -0.11, -0.85), 0.13)
		swing.parallel().tween_property(tool, "rotation", Vector3(-1.28, -0.21, 0.22), 0.13)
	else:
		swing.tween_property(tool, "position", Vector3(0.04, -0.13, -0.51), 0.16)
		swing.parallel().tween_property(tool, "rotation:x", -1.12, 0.16)
	await swing.finished
	if stage == "pick":
		_contact(PICKS[_hits % PICKS.size()], -5.0)
		_hits += 1
		site.blocks.pop_back().queue_free()
		if site.blocks.is_empty():
			stage = "fetch"
			site.mirror.show()
			site.loose.show()
			_main.get_node("HUD").show_toast("UI_DIG_FETCH")
		checkpoint.emit("fetch" if stage == "fetch" else "chipped")
	else:
		_contact(BRUSHES[strokes % BRUSHES.size()], -8.0)
		_brush()
	var recover := create_tween()
	if picking:
		recover.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		recover.tween_property(tool, "rotation:x", -1.12, 0.065)
		recover.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var duration := 0.27 if picking else 0.2
	recover.tween_property(tool, "position", rest, duration)
	recover.parallel().tween_property(tool, "rotation", angle, duration)
	await recover.finished
	if stage in ["pick", "dig"]:
		dig_spot.on = true
	else:
		tool.queue_free()
		brush_spot.on = stage == "fetch"


func _contact(stream: AudioStream, db: float) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.bus = &"Camp"
	sound.stream = stream
	sound.volume_db = db
	sound.unit_size = 2.0
	sound.max_distance = 8.0
	dig_spot.add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()


func _brush() -> void:
	if stage != "dig":
		return
	strokes += 1
	_clear_soil()
	if strokes < STROKES:
		checkpoint.emit("brush_%d" % strokes)
		return
	checkpoint.emit("found")
	_report()


func _clear_soil() -> void:
	site.clear_soil(strokes, STROKES)
	site.mirror.position.y = DigSite.MIRROR.y - SUNK * (1.0 - float(strokes) / STROKES)


func _report() -> void:
	stage = "found"
	Game.ui_blocking = true
	dig_spot.on = false
	_main.get_node("HUD").show_toast("UI_DIG_FOUND")
	await get_tree().create_timer(LOOK).timeout
	stage = "talk"
	_main.get_node("HUD").clear_toast()
	actor.look_at_point(site.chief.global_position + Vector3.UP * 1.38)
	var panel := _main.get_node("DialoguePanel")
	panel.open(site.chief, preload("res://data/dialogues/dig_chief.dialogue"), "start", false)
	await panel.closed
	checkpoint.emit("evening")
	await _evening()


## Behind a fade: dusk, and the player by the tent.
func _evening() -> void:
	await _tween(1.0, FADE)
	_set_evening()
	await _tween(0.0, FADE)
	_main.get_node("HUD").show_toast("UI_DIG_EVENING")


func _set_evening() -> void:
	light.hour = EVENING_HOUR
	site.evening()
	actor.global_position = DigSite.EVENING + Vector3(0, DigSite.ground(DigSite.EVENING.x, DigSite.EVENING.z) + 0.05, 0)
	actor.velocity = Vector3.ZERO
	var tent: Array = DigSite.TENTS[DigSite.own_tent()]
	actor.look_at_point((tent[0] as Vector3) + Vector3(0, 0.5, 0))
	stage = "evening"
	bed.on = true


## Lying down: dark, and the city takes over.
func _sleep() -> void:
	if stage != "evening":
		return
	checkpoint.emit("voyage")
	stage = "sleep"
	bed.on = false
	Game.ui_blocking = true
	await _tween(1.0, FADE * 1.5)
	close()
	Game.ui_blocking = false
	finished.emit()
	queue_free()


## Gives the city back its view, its world and its player.
func close() -> void:
	if not is_instance_valid(viewport):
		return
	var city_view: SubViewport = _main.viewport
	city_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	city_view.audio_listener_enable_3d = true
	_main.world.process_mode = Node.PROCESS_MODE_INHERIT
	if is_instance_valid(actor):
		(_main.world.get_node("Player") as Node).add_to_group(&"player")
		_main.get_node("HUD").set_city_controls(true)
	_main.actor = null
	if _hid_hud:
		_main.get_node("HUD").set_visible_ui(true)
		_hid_hud = false
	if city_view.size_changed.is_connected(_sync_size):
		city_view.size_changed.disconnect(_sync_size)
	viewport.queue_free()
	viewport = null
	Game.expedition = false


func _exit_tree() -> void:
	close()


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)


func _tween(to: float, seconds: float) -> void:
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", to, seconds)
	await t.finished
