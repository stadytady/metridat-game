class_name Expedition
extends Node
## Where a new walk begins: an excavation in our own day (DigSite). The player
## is one of the diggers; in their square, under the awning, the brush finds
## the rim of a bronze mirror in the floor and a few strokes clear it. Then the
## day's end: dusk at the camp, the tent, and sleep - and the night becomes the
## voyage into the strait two and a half thousand years back (Prologue).
##
## The dig is a world of its own in its own SubViewport, drawn over the city's
## (the city's view stops drawing and its world stops processing meanwhile),
## with its own player; Main.player() answers with that one while it lasts and
## the city's player leaves the "player" group, so NPC and HUD code that look
## for "the player" find the one walking about. Nothing here is saved: a walk
## saved later resumes in the city. Only the live game starts here (Main, on a
## new walk); automation never does.

signal finished

const DIG_LIGHT := preload("res://scripts/world/dig/dig_light.gd")
const PLAYER := preload("res://scenes/player/player.tscn")
## The hours (DayCycle): the afternoon at the square, the sun going down at the camp.
const DAY_HOUR := 0.08
const EVENING_HOUR := 0.62
const FADE := 1.2
## Strokes of the brush to clear the mirror; how far it sits sunk until then.
const STROKES := 3
const SUNK := 0.03
## Seconds to look at the mirror in the floor before the day ends.
const LOOK := 3.5

## "dig" (clearing the square), "found", "evening" (at the camp), "sleep", "".
var stage := ""
var site: DigSite
var actor: CharacterBody3D
var light: Node
var viewport: SubViewport
var dig_spot: UseSpot
var bed: UseSpot
var strokes := 0

var _main: Node
var _fade: ColorRect


## Opens the dig and runs it to sleep; `finished` when the screen is black and
## the city is the world again.
func begin() -> void:
	_main = get_parent()
	_build_overlay()
	_fade.modulate.a = 1.0
	Game.expedition = true
	_open_world()
	_main.get_node("HUD").clear_bark()
	stage = "dig"
	# teleported, not walked in: no zone fires, so name the place here
	Game.location_entered.emit("LOC_DIG")
	await _tween(0.0, FADE)
	_main.get_node("HUD").show_toast("UI_DIG_TASK")


## The dig world in its own viewport, over the city's; the city stops.
func _open_world() -> void:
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
	_main.get_viewport().size_changed.connect(_sync_size)
	city_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	city_view.audio_listener_enable_3d = false
	_main.world.process_mode = Node.PROCESS_MODE_DISABLED
	(_main.world.get_node("Player") as Node).remove_from_group(&"player")

	light = DIG_LIGHT.new()
	light.name = "Light"
	light.hour = DAY_HOUR
	viewport.add_child(light)
	site = DigSite.new()
	site.name = "DigSite"
	viewport.add_child(site)
	actor = PLAYER.instantiate()
	actor.name = "Digger"
	actor.position = DigSite.START + Vector3(0, 0.05, 0)
	viewport.add_child(actor)
	actor.look_at_point(DigSite.MIRROR + Vector3(0, 0.3, 0))
	_main.actor = actor
	_main.get_node("HUD").bind_interactor(actor.interactor)

	dig_spot = UseSpot.new()
	dig_spot.name = "DigSpot"
	dig_spot.prompt_key = "UI_DIG_CLEAR"
	dig_spot.size = Vector3(0.9, 0.3, 0.9)
	dig_spot.position = DigSite.MIRROR + Vector3(0, 0.15, 0)
	dig_spot.used.connect(_brush)
	site.add_child(dig_spot)
	site.mirror.position.y = DigSite.MIRROR.y - SUNK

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


func _sync_size() -> void:
	if is_instance_valid(viewport):
		viewport.size = _main.viewport.size


## One stroke of the brush: the mirror comes up out of the floor a little; the
## last one clears it.
func _brush() -> void:
	if stage != "dig":
		return
	strokes += 1
	site.mirror.position.y = DigSite.MIRROR.y - SUNK * (1.0 - float(strokes) / STROKES)
	if strokes < STROKES:
		return
	stage = "found"
	dig_spot.on = false
	_main.get_node("HUD").show_toast("UI_DIG_FOUND")
	await get_tree().create_timer(LOOK).timeout
	await _evening()


## Behind a fade: dusk, and the player by the tent.
func _evening() -> void:
	await _tween(1.0, FADE)
	light.hour = EVENING_HOUR
	site.evening()
	actor.global_position = DigSite.EVENING + Vector3(0, DigSite.ground(DigSite.EVENING.x, DigSite.EVENING.z) + 0.05, 0)
	actor.velocity = Vector3.ZERO
	var tent: Array = DigSite.TENTS[DigSite.own_tent()]
	actor.look_at_point((tent[0] as Vector3) + Vector3(0, 0.5, 0))
	stage = "evening"
	bed.on = true
	await _tween(0.0, FADE)
	_main.get_node("HUD").show_toast("UI_DIG_EVENING")


## Lying down: dark, and the city takes over.
func _sleep() -> void:
	if stage != "evening":
		return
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
	(_main.world.get_node("Player") as Node).add_to_group(&"player")
	_main.actor = null
	if _main.get_viewport().size_changed.is_connected(_sync_size):
		_main.get_viewport().size_changed.disconnect(_sync_size)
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
