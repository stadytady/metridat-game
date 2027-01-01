class_name Chicken
extends Node3D
## A hen or a rooster, built like Figure from rigid parts and animated at a
## stepped 15 fps. Wanders and pecks around its home, scatters from the player
## with a squawk and a flap, roosts at night. No collider: it must never block
## the route (AGENTS.md, invariant 4). Faces -Z.

enum State { IDLE, WALK, PECK, FLEE, ROOST }

const FLEE_DIST := 2.5
const CALM_DIST := 4.0
const WALK_SPEED := 0.45
const FLEE_SPEED := 2.4
const CLUCKS := [preload("res://assets/audio/cluck_0.wav"), preload("res://assets/audio/cluck_1.wav"),
	preload("res://assets/audio/cluck_2.wav")]
const SQUAWK := preload("res://assets/audio/squawk.wav")

var home := Vector3.ZERO
var radius := 1.5
var rooster := false
var feathers := "hen"
## Off a flat floor (a pen on a slope): stand on Topo.surface instead of the
## home's height. Homes are given in world coordinates (Poultry sits at the origin).
var follow_ground := false
var state := State.IDLE
## How many times it has scattered: the walkthrough checks it.
var fled := 0

var _target := Vector3.ZERO
var _timer := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _parts := {}
var _voice: AudioStreamPlayer3D
var _cluck_in := 0.0


func _ready() -> void:
	add_to_group(&"chicken")
	_rng.seed = hash(name) ^ int(home.x * 100.0) ^ int(home.z * 100.0)
	_build()
	scale = Vector3.ONE * (1.2 if rooster else 1.0)
	position = home + Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5)) * radius
	position.y = floor_y(position)
	rotation.y = _rng.randf_range(0, TAU)
	_t = _rng.randf() * 10.0
	_timer = _rng.randf_range(0.5, 2.0)
	_cluck_in = _rng.randf_range(3.0, 12.0)
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 3.0
	_voice.max_distance = 25.0
	_voice.volume_db = -6.0
	add_child(_voice)


func _part(name: String, parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	_parts[name] = n
	return n


func _mesh(parent: Node3D, kit: MeshKit) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	if parent.name != "body":
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _build() -> void:
	var white := feathers == "hen_white"
	var coat := Color.WHITE if white else Color("de934b")
	var hackle := Color("ffae48") if rooster else coat
	var wing_color := Color("a04326") if rooster else coat.darkened(0.13)
	var body := _part("body", self, Vector3(0, 0.2, 0))
	var k := MeshKit.new()
	Plumage.oval(k, Plumage.SLATE if rooster else coat, Vector3(0, 0.016, 0), Vector3(0.106, 0.114, 0.16))
	for i in range(-2, 3):
		var base := Vector3(i * 0.012, 0.046, 0.092)
		var tip := Vector3(i * 0.025, 0.173-absf(i) * 0.024, 0.212)
		if rooster:
			tip.y += 0.076
			var tint := Plumage.TEAL if i % 2 else Plumage.SLATE
			Plumage.shaft(k, tint, base, tip, 0.036, 0.019)
			var bend := tip + Vector3(0, -0.013, 0.058)
			Plumage.shaft(k, tint, tip, bend, 0.02, 0.014)
			Plumage.shaft(k, tint, bend, bend + Vector3(0, -0.089, 0.043), 0.015, 0.002)
		else:
			Plumage.shaft(k, wing_color, base, tip, 0.038, 0.016)
	_mesh(body, k)
	for s: float in [1, -1]:
		var wing := _part("wing_l" if s < 0 else "wing_r", body, Vector3(0.084 * s, 0.064, 0))
		var wk := MeshKit.new()
		Plumage.oval(wk, wing_color, Vector3(0.009 * s, -0.038, 0.006), Vector3(0.034, 0.068, 0.12), 0.15)
		for j in 4:
			Plumage.shaft(wk, Plumage.SLATE if rooster else coat, Vector3(0.016 * s, -0.019*j, 0.01),
				Vector3(0.011 * s, -0.035 - 0.017*j, 0.147 - 0.018*j), 0.021, 0.008)
		_mesh(wing, wk)
		var leg := _part("leg_l" if s < 0 else "leg_r", self, Vector3(0.045 * s, 0.14, 0.01))
		var lk := MeshKit.new()
		lk.xform.origin.y = -0.14
		Plumage.foot(lk, Plumage.GOLD, Vector3(0, 0.14, 0), false)
		_mesh(leg, lk)
	var neck := _part("neck", body, Vector3(0, 0.074, -0.098))
	var nk := MeshKit.new()
	var head := Vector3(0, 0.127, -0.038)
	Plumage.shaft(nk, hackle, Vector3(0, -0.037, 0), head, 0.082, 0.038)
	Plumage.oval(nk, hackle, head, Vector3(0.05, 0.051, 0.059))
	Plumage.shaft(nk, Plumage.GOLD, head + Vector3(0, -0.005, -0.039), head + Vector3(0, -0.019, -0.103), 0.021, 0.002)
	Plumage.eyes(nk, head, 0.05, Plumage.GOLD)
	for i in range(-1, 3):
		var h := (0.055 if rooster else 0.028) - absf(i) * 0.007
		Plumage.oval(nk, Plumage.RED, head + Vector3(0, 0.038, i * 0.021), Vector3(0.012, h, 0.016), 0.22)
	Plumage.oval(nk, Plumage.RED, head + Vector3(0, -0.048, -0.043), Vector3(0.016, 0.035 if rooster else 0.021, 0.018))
	_mesh(neck, nk)


## Keeps a point inside the home circle (flat: y is the home floor).
static func clamp_home(p: Vector3, home_pos: Vector3, r: float) -> Vector3:
	var d := Vector2(p.x - home_pos.x, p.z - home_pos.z)
	if d.length() > r:
		d = d.normalized() * r
	return Vector3(home_pos.x + d.x, home_pos.y, home_pos.z + d.y)


## Where to run from a threat without leaving home: straight away if there is
## room, else the point on the home circle farthest from the threat.
static func flee_target(p: Vector3, threat: Vector3, home_pos: Vector3, r: float) -> Vector3:
	var away := Vector2(p.x - threat.x, p.z - threat.z)
	if away.length() < 0.01:
		away = Vector2(1, 0)
	var best := clamp_home(p + Vector3(away.x, 0, away.y).normalized() * 1.5, home_pos, r)
	var t2 := Vector2(threat.x, threat.z)
	for i in 12:
		var a := TAU * i / 12.0
		var c := home_pos + Vector3(cos(a), 0, sin(a)) * r * 0.95
		if Vector2(c.x, c.z).distance_to(t2) > Vector2(best.x, best.z).distance_to(t2) + 0.3:
			best = c
	return best


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	var threat := cam.global_position if cam else Vector3(INF, 0, INF)
	var dist := Vector2(global_position.x - threat.x, global_position.z - threat.z).length()
	if dist > 70.0:
		return  # behind the fog: no work
	_think(delta, threat, dist)
	_animate()


func _think(delta: float, threat: Vector3, dist: float) -> void:
	_timer -= delta
	var night := Game.time_target() >= 0.85
	if night and state != State.ROOST and state != State.FLEE:
		state = State.ROOST
	elif not night and state == State.ROOST:
		state = State.IDLE
	if dist < FLEE_DIST and state != State.FLEE and state != State.ROOST:
		state = State.FLEE
		fled += 1
		_target = flee_target(global_position, threat, home, radius)
		_say(SQUAWK)
	match state:
		State.IDLE:
			if _timer <= 0.0:
				if _rng.randf() < 0.45:
					_start_peck()
				else:
					state = State.WALK
					var a := _rng.randf_range(0, TAU)
					_target = clamp_home(home + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.2, radius), home, radius)
		State.WALK:
			if _move(delta, WALK_SPEED):
				_start_peck()
		State.PECK:
			if _timer <= 0.0:
				state = State.IDLE
				_timer = _rng.randf_range(0.6, 2.5)
		State.FLEE:
			var arrived := _move(delta, FLEE_SPEED)
			if arrived and dist > FLEE_DIST:
				state = State.IDLE
				_timer = _rng.randf_range(0.3, 1.0)
			elif arrived:
				_target = flee_target(global_position, threat, home, radius)
	if state != State.FLEE and state != State.ROOST:
		_cluck_in -= delta
		if _cluck_in <= 0.0 and dist < CALM_DIST * 4.0:
			_say(CLUCKS[_rng.randi() % CLUCKS.size()])
			_cluck_in = _rng.randf_range(6.0, 16.0)


func _start_peck() -> void:
	state = State.PECK
	_timer = _rng.randf_range(1.2, 3.5)


## Where its feet are at p: the home's floor, or the ground itself.
func floor_y(p: Vector3) -> float:
	return Topo.surface(p.x, p.z) if follow_ground else home.y


## Steps towards _target, turning to face it; true on arrival.
func _move(delta: float, speed: float) -> bool:
	var d := Vector3(_target.x - position.x, 0, _target.z - position.z)
	if d.length() < 0.05:
		return true
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 12.0))
	position += d.normalized() * minf(d.length(), speed * delta)
	position.y = floor_y(position)
	return false


func _say(stream: AudioStream) -> void:
	if _voice and is_inside_tree():
		_voice.stream = stream
		_voice.pitch_scale = (0.85 if rooster else 1.0) * _rng.randf_range(0.92, 1.08)
		_voice.play()


func _animate() -> void:
	var q := floorf(_t * 15.0) / 15.0  # PS1-era stepped animation
	var body: Node3D = _parts.body
	var neck: Node3D = _parts.neck
	var legs := [_parts.leg_l, _parts.leg_r]
	var wings := [_parts.wing_l, _parts.wing_r]
	var leg_x := 0.0
	var neck_x := 0.0
	var wing_z := 0.0
	var body_y := 0.2
	var body_x := 0.0
	match state:
		State.WALK:
			leg_x = sin(q * 14.0) * 30.0
			neck_x = sin(q * 14.0) * 10.0  # the head bob
		State.PECK:
			var k := fposmod(q * 2.2, 1.0)
			var dip := smoothstep(0.0, 0.27, k) - smoothstep(0.32, 0.61, k)
			neck_x = -78.0 * dip
			body_x = -30.0 * dip
			body_y -= 0.037 * dip
		State.FLEE:
			leg_x = sin(q * 30.0) * 45.0
			wing_z = 40.0 + sin(q * 40.0) * 35.0
			body_x = -10.0
		State.ROOST:
			body_y = 0.11  # settled down over its feet
			neck_x = 20.0
		_:
			neck_x = sin(q * 1.3) * 6.0
	body.position.y = body_y
	body.rotation_degrees.x = body_x
	neck.rotation_degrees.x = neck_x
	for i in 2:
		(legs[i] as Node3D).rotation_degrees.x = leg_x * (1.0 if i == 0 else -1.0)
		(legs[i] as Node3D).visible = state != State.ROOST
		(wings[i] as Node3D).rotation_degrees.z = wing_z * (-1.0 if i == 0 else 1.0)
