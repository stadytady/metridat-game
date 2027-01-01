extends Node
## Only the world goes through these buses. Music and menus keep their own levels.
const DREAM := preload("res://scripts/world/dream.gd")
const OUTSIDE := &"Outside"
const LOCAL := &"LocalSounds"
const CAMP := &"Camp"
var _outside: int
var _local: int
var _camp: int
var _filter := AudioEffectLowPassFilter.new()
var _echo := AudioEffectReverb.new()
var _rooms: Array[Node] = []
var _duck := 0.0
var _inside := 0.0
var _rock := 0.0
@onready var _world: Node = get_parent().world
@onready var _panel: Node = get_node("../DialoguePanel")


func _bus(id: StringName) -> int:
	var i := AudioServer.bus_count
	AudioServer.add_bus(i)
	AudioServer.set_bus_name(i, id)
	AudioServer.set_bus_send(i, &"Master")
	return i


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_outside = _bus(OUTSIDE)
	_local = _bus(LOCAL)
	_camp = _bus(CAMP)
	_filter.cutoff_hz = 20000.0
	_filter.resonance = 0.1
	AudioServer.add_bus_effect(_outside, _filter)
	_echo.room_size = 0.72
	_echo.predelay_msec = 52.0
	_echo.damping = 0.48
	_echo.dry = 1.0
	_echo.wet = 0.0
	AudioServer.add_bus_effect(_local, _echo)
	for district: Node in _world.get_children():
		if district.has_meta(&"room"):
			_rooms.append(district)
		for room in district.get_children():
			if room.has_meta(&"room"):
				_rooms.append(room)
	for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for source: Node in _world.find_children("*", kind, true, false):
			_route(source)
	get_tree().node_added.connect(_route)


func _route(source: Node) -> void:
	if not (source is AudioStreamPlayer3D or source is AudioStreamPlayer):
		return
	if not _world.is_ancestor_of(source) or source.bus != &"Master":
		return
	var local := source.name in [&"Footsteps", &"Drips", &"DoorCreak"]
	for room: Node in _rooms:
		if room.is_ancestor_of(source) and room.name == &"Mint":
			local = true
	source.bus = LOCAL if local else OUTSIDE


static func underground(p: Vector3) -> bool:
	var q := p - DREAM.ORIGIN
	if q.z < DREAM.DOOR_Z:
		return Weather.under_rock(p)
	var end := DREAM.chamber_center().z + DREAM.CHAMBER_HALF
	return q.z <= end and absf(q.x) <= DREAM.CHAMBER_HALF and q.y < DREAM.tomb_floor(q.z) + 2.8


func in_room(p: Vector3) -> bool:
	for room: Node in _rooms:
		var frame: Transform3D = room.get_meta(&"room_frame")
		var box: AABB = room.get_meta(&"room")
		if box.has_point(frame * p):
			return true
	return false


func _process(delta: float) -> void:
	var p: Vector3 = _world.player.global_position + Vector3.UP
	var city := not Game.expedition
	var talk: bool = _panel.is_open()
	_duck = move_toward(_duck, float(talk), delta * (5.0 if talk else 1.8))
	_inside = move_toward(_inside, float(city and in_room(p)), delta * 2.5)
	_rock = move_toward(_rock, float(city and underground(p)), delta * 2.0)
	var hush := -9.0 * _duck
	AudioServer.set_bus_volume_db(_camp, hush)
	AudioServer.set_bus_volume_db(_outside, hush - 13.0 * _inside - 16.0 * _rock)
	AudioServer.set_bus_volume_db(_local, hush)
	AudioServer.set_bus_mute(_outside, not city)
	AudioServer.set_bus_mute(_local, not city)
	var cover := maxf(_inside, _rock)
	_filter.cutoff_hz = 20000.0 * pow(0.083, cover)
	_echo.wet = 0.36 * _rock
	AudioServer.set_bus_effect_enabled(_outside, 0, cover > 0.0)
	AudioServer.set_bus_effect_enabled(_local, 0, _rock > 0.0)


func _exit_tree() -> void:
	for i in [_camp, _local, _outside]:
		if i > 0:
			AudioServer.remove_bus(i)


## Let the audio thread release its last mix before tearing down resources.
static func finish_run(tree: SceneTree, code := 0) -> void:
	tree.paused = true
	for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
		for player: Node in tree.root.find_children("*", kind, true, false):
			player.call("stop")
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		OS.delay_msec(5)
		await tree.process_frame
	tree.quit(code)
