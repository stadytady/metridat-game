extends Node3D
## Wind everywhere, surf along the shore, gulls now and then over the water, the
## market at the square, and the cicadas in the dry grass of the hill — they sing
## while the afternoon is hot and go quiet as the lamps come on.
## All sounds are synthesized by tools/gen_assets.py; loops are set on import.

const GULLS := [preload("res://assets/audio/gull_0.wav"), preload("res://assets/audio/gull_1.wav"), preload("res://assets/audio/gull_2.wav")]
const CICADA := preload("res://assets/audio/cicada.wav")
const PARK := preload("res://scripts/world/park.gd")
const SURF := [preload("res://assets/audio/lapping.wav"), preload("res://assets/audio/waves.wav"),
		preload("res://assets/audio/breakers.wav")]
const SURF_DB := Vector3(-10, -4, -2)
var _surf: Array[AudioStreamPlayer3D] = []
var _sea := 0.0
var _stones: Array[AudioStreamPlayer3D] = []
var _market: AudioStreamPlayer3D
var _leaves: AudioStreamPlayer
var _night: AudioStreamPlayer
var _trees := PackedVector2Array()
var _weather: Weather
var _near := 0.0
var _tree_at := Vector2.INF
var _day := 1.0

## Where the cicadas sit: on the hill and along the dry slope below it, so the
## bed belongs to the hill and thins out by the time you are down in the street.
const CICADA_AT: Array[Vector2] = [
	Vector2(-92.0, 7.0), Vector2(-99.0, -8.0), Vector2(-104.0, 16.0),
]
## Their level in the mix, and the hours between which they thin out (DayCycle:
## 0 is late afternoon, 0.78 dusk with the lamps, 1 night).
const CICADA_DB := -18.0
const CICADA_FROM := 0.42
const CICADA_TO := 0.80

var gulls_played := 0
## How loud the cicadas are right now, 1 = the heat of the afternoon, 0 = silent.
var heat := 1.0
var _gull: AudioStreamPlayer3D
var _cicadas: Array[AudioStreamPlayer3D] = []
var _atm: Node
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 8
	var wind := AudioStreamPlayer.new()
	wind.name = "Wind"
	wind.stream = preload("res://assets/audio/wind.wav")
	wind.volume_db = -14.0
	wind.autoplay = true
	add_child(wind)
	for z: float in [-60.0, -20.0, 20.0, 60.0]:
		for i in SURF.size():
			var surf := AudioStreamPlayer3D.new()
			surf.name = "Surf%d" % _surf.size()
			surf.stream = SURF[i]
			surf.position = Vector3(64.0 + Topo.coast_shift(z), 0.5, z)
			surf.unit_size = 22.0
			surf.max_distance = 220.0
			surf.volume_db = SURF_DB[i] if i == 1 else -80.0
			add_child(surf)
			_surf.append(surf)
			surf.play(_rng.randf_range(0.0, 10.0))
	for z: float in [-55, -23, 12, 34, 41]:
		var stones := AudioStreamPlayer3D.new()
		stones.stream = preload("res://assets/audio/backwash.wav")
		stones.position = Vector3(Sea.shore_x(z) - 0.6, 0.22, z)
		stones.unit_size = 3.5
		stones.max_distance = 15
		add_child(stones)
		_stones.append(stones)
	_weather = get_parent().get_node_or_null("Weather")
	_leaves = _bed("Leaves", preload("res://assets/audio/leaves.wav"))
	_night = _bed("Crickets", preload("res://assets/audio/crickets.wav"))
	_trees.append_array(PARK.tree_spots())
	_trees.append_array(PARK.cypress_spots())
	for tree: Node3D in get_tree().get_nodes_in_group(&"rustling_trees"):
		_trees.append(Vector2(tree.global_position.x, tree.global_position.z))
	_gull = AudioStreamPlayer3D.new()
	_gull.name = "Gull"
	_gull.unit_size = 30.0
	_gull.max_distance = 300.0
	_gull.volume_db = -8.0
	add_child(_gull)
	var timer := Timer.new()
	timer.wait_time = 7.0
	timer.autostart = true
	timer.timeout.connect(func() -> void:
		timer.wait_time = _rng.randf_range(6.0, 16.0)
		if _day < 0.25:
			return
		_gull.position = Vector3(_rng.randf_range(30, 90), _rng.randf_range(12, 25), _rng.randf_range(-50, 50))
		_gull.stream = GULLS[_rng.randi() % GULLS.size()]
		_gull.pitch_scale = _rng.randf_range(0.92, 1.08)
		_gull.play()
		gulls_played += 1)
	add_child(timer)
	# The market's murmur lives at the square and falls off with the distance.
	var market := AudioStreamPlayer3D.new()
	_market = market
	market.name = "Market"
	market.stream = preload("res://assets/audio/market.wav")
	market.position = Vector3(Topo.AGORA_CENTER.x, Topo.AGORA_H + 1.6, Topo.AGORA_CENTER.y)
	market.volume_db = WeatherTown.MARKET_DB
	market.unit_size = 9.0
	market.max_distance = 42.0
	market.autoplay = true
	add_child(market)
	# Now and then someone shouts across the square.
	var cry := AudioStreamPlayer3D.new()
	cry.name = "Cry"
	cry.stream = preload("res://assets/audio/market_cry.wav")
	cry.unit_size = 12.0
	cry.max_distance = 60.0
	cry.volume_db = -15.0
	add_child(cry)
	var cry_timer := Timer.new()
	cry_timer.wait_time = 11.0
	cry_timer.autostart = true
	cry_timer.timeout.connect(func() -> void:
		cry_timer.wait_time = _rng.randf_range(9.0, 24.0)
		if _day < 0.5:
			return
		cry.position = Vector3(Topo.AGORA_CENTER.x + _rng.randf_range(-6, 6), Topo.AGORA_H + 1.6,
				Topo.AGORA_CENTER.y + _rng.randf_range(-5, 5))
		cry.pitch_scale = _rng.randf_range(0.9, 1.12)
		cry.play())
	add_child(cry_timer)
	_cicadas_at()
	# The city's sounds go quiet in the dream (footsteps remain).
	Game.dream_changed.connect(func(on: bool) -> void:
		# All other beds mix the dream attenuation each frame.
		for p: Node in [wind, _gull, cry]:
			var base: float = p.get_meta(&"base_db", p.volume_db)
			p.set_meta(&"base_db", base)
			p.volume_db = base - (40.0 if on else 0.0)
		timer.paused = on
		cry_timer.paused = on)


## Three cicadas in the grass of the hill, each on its own place in the loop so
## they never beat in step. Their beds are short in reach: heard on the hill and
## down the slope, gone once the street's own noise takes over.
func _cicadas_at() -> void:
	_atm = get_parent().get_node_or_null("Atmosphere")
	for i in CICADA_AT.size():
		var at: Vector2 = CICADA_AT[i]
		var c := AudioStreamPlayer3D.new()
		c.name = "Cicadas%d" % i
		c.stream = CICADA
		c.position = Vector3(at.x, Topo.terrain(at.x, at.y) + 1.1, at.y)
		c.unit_size = 14.0
		c.max_distance = 70.0
		c.volume_db = CICADA_DB
		add_child(c)
		_cicadas.append(c)
		c.play(_rng.randf_range(0.0, 12.0))


## The hour decides how much of the afternoon is left in the air: the cicadas
## thin out through the evening and are gone by the time the lamps are lit.
func _process(delta: float) -> void:
	var hour: float = _atm.t if _atm != null else 0.0
	_mix(hour, delta)
	var want := 0.0 if Game.dreaming else 1.0 - smoothstep(CICADA_FROM, CICADA_TO, hour)
	heat = move_toward(heat, want, delta * 0.4)
	var db := CICADA_DB + linear_to_db(maxf(heat, 0.001))
	for c: AudioStreamPlayer3D in _cicadas:
		c.volume_db = db
		if heat > 0.001 and not c.playing:
			c.play(_rng.randf_range(0.0, 12.0))
		elif heat <= 0.001 and c.playing:
			c.stop()


func _bed(id: String, stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = id
	player.stream = stream
	player.volume_db = -80.0
	add_child(player)
	player.play()
	return player


static func shore_gains(state: float) -> Vector3:
	return Vector3(maxf(-state, 0), 1.0 - absf(state), maxf(state, 0)).normalized()


func _mix(hour: float, delta: float) -> void:
	var hush := -40.0 if Game.dreaming else 0.0
	_sea = move_toward(_sea, Sea.sea_state(Sea.swell), delta * 0.45)
	var gains := shore_gains(_sea)
	for i in _surf.size():
		var layer := i % 3
		_surf[i].volume_db = SURF_DB[layer] + linear_to_db(maxf(gains[layer], 0.0001)) + hush
	_day = move_toward(_day, 1.0 - smoothstep(0.55, DayCycle.LAMPS_ON, hour), delta * 0.5)
	_market.volume_db = WeatherTown.market_db(Weather.now(hour).x) - 20.0 * (1.0 - _day) + hush
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := Vector2(camera.global_position.x, camera.global_position.z)
	for stone in _stones:
		var z := stone.position.z
		if at.distance_squared_to(Vector2(stone.position.x, z)) > 225:
			continue
		if Sea.runup(z, Sea.clock - delta, 1.0) > 0.13 and Sea.runup(z, Sea.clock, 1.0) <= 0.13:
			stone.volume_db = -14.0 + linear_to_db(maxf(0.02, Sea.swell)) + hush
			stone.pitch_scale = 0.92 + 0.12 * sin(Sea.clock + z)
			stone.play()
	# The park is one mesh. Sample the canopy only after moving half a metre.
	if at.distance_squared_to(_tree_at) > 0.25:
		_tree_at = at
		var nearest := 18.0 * 18.0
		for tree in _trees:
			nearest = minf(nearest, tree.distance_squared_to(at))
		_near = 1.0 - smoothstep(3.0, 18.0, sqrt(nearest))
	var wind := _weather.wind_now if _weather != null else 1.0
	var rustle := _near * clampf((wind - 0.65) * 1.5, 0.08, 1.5)
	_leaves.volume_db = -13.0 + linear_to_db(maxf(0.001, rustle)) + hush
	_night.volume_db = -18.0 + linear_to_db(maxf(0.001, _near * (1.0 - _day))) + hush

