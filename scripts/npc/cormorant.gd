class_name Cormorant
extends Node3D
## A cormorant on the beach: black, upright, a long neck and a hooked bill.
## It stands, waddles about its patch of sand, preens, and above all stands with
## its wings held out to the sides to dry them, as cormorants do after fishing,
## now and then giving them a shake. Built from rigid parts like Chicken and
## stepped at 15 fps. No collider: never in anyone's way. Faces -Z.

enum State { STAND, WALK, DRY, PREEN }

const WALK_SPEED := 0.3
## How far the wings open when it dries them, degrees about its own vertical.
const DRY_SPREAD := 82.0
## A bird that keeps away from people: it waddles off when they come closer.
const SHY_DIST := 3.0

var home := Vector3.ZERO
var radius := 2.0
## On a rock it stays put; on the sand it walks, on the sand's own height.
var on_rock := false
var diving := false
var state := State.STAND
## What it has done: the test reads these.
var dried := 0.0
var walked := 0.0

var _target := Vector3.ZERO
var _timer := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _parts := {}
var _spread := 0.0


func _ready() -> void:
	add_to_group(&"cormorant")
	_rng.seed = hash(name) ^ int(home.x * 100.0) ^ int(home.z * 100.0)
	_build()
	position = home
	if not on_rock:
		position += Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5)) * radius
		position.y = ground(position)
	rotation.y = _rng.randf_range(0, TAU)
	_t = _rng.randf() * 10.0
	_choose()


## The sand under a point; a rock-sitter keeps the height it was put at.
func ground(p: Vector3) -> float:
	return home.y if on_rock else Topo.terrain(p.x, p.z)


## Wing angles (degrees about the vertical, right wing; the left mirrors it)
## for a state at time t: folded along the body, or held out to dry with now
## and then a shake.
static func wing_spread(s: State, t: float) -> float:
	var q := floorf(t * 15.0) / 15.0
	if s != State.DRY:
		return 0.0
	var shake := 8.0 * sin(q * 22.0) if fposmod(q, 6.0) < 0.6 else 0.0
	return DRY_SPREAD + shake


func _part(n: String, parent: Node3D, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = n
	node.position = pos
	parent.add_child(node)
	_parts[n] = node
	return node


func _mesh(parent: Node3D, kit: MeshKit) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _build() -> void:
	var ink := Color("2b3348")
	var back := Color("455f74")
	var feet := _part("feet", self, Vector3.ZERO)
	for s: float in [-1, 1]:
		var k := MeshKit.new()
		Plumage.foot(k, ink, Vector3(0, 0.15, 0), true)
		_mesh(_part("leg_l" if s < 0 else "leg_r", feet, Vector3(s * 0.051, 0, 0)), k)
	var body := _part("body", self, Vector3(0, 0.1, 0))
	var b := MeshKit.new()
	Plumage.oval(b, ink, Vector3(0, 0.17, 0), Vector3(0.106, 0.205, 0.117), -0.26)
	Plumage.oval(b, back, Vector3(0, 0.235, -0.062), Vector3(0.086, 0.144, 0.078), -0.2)
	for i in range(-2, 3):
		Plumage.shaft(b, ink, Vector3(0, 0.12, 0.04), Vector3(i * 0.029, -0.075, 0.31-absf(i) * 0.024), 0.032, 0.017, 0.45)
	_mesh(body, b)
	body.rotation_degrees.x = -12.0
	var neck := _part("neck", body, Vector3(0, 0.31, -0.055))
	var n := MeshKit.new()
	var head := Vector3(0, 0.263, -0.038)
	Plumage.shaft(n, back, Vector3.ZERO, Vector3(0, 0.13, -0.032), 0.068, 0.042)
	Plumage.shaft(n, back, Vector3(0, 0.12, -0.032), Vector3(0, 0.245, 0), 0.043, 0.034)
	Plumage.oval(n, ink, head, Vector3(0.055, 0.052, 0.08))
	Plumage.oval(n, Plumage.CREAM, head + Vector3(0, -0.027, -0.021), Vector3(0.05, 0.028, 0.052))
	Plumage.oval(n, Plumage.GOLD, head + Vector3(0, -0.026, -0.059), Vector3(0.04, 0.024, 0.048))
	var hook := head + Vector3(0, 0, -0.17)
	Plumage.shaft(n, Color("e4c990"), head + Vector3(0, -0.005, -0.05), hook, 0.023, 0.011)
	Plumage.shaft(n, Plumage.GOLD, hook, hook + Vector3(0, -0.026, -0.004), 0.012, 0.002)
	Plumage.eyes(n, head, 0.055, Color("63ead2"))
	_mesh(neck, n)
	for s: float in [-1, 1]:
		var wing := _part("wing_l" if s < 0 else "wing_r", body, Vector3(0.089 * s, 0.31, -0.046))
		var w := MeshKit.new()
		Plumage.oval(w, back, Vector3(0, -0.088, 0.106), Vector3(0.037, 0.115, 0.18), 0.58)
		for i in 8:
			var u := i / 7.0
			var root := Vector3(0, -0.15 + u * 0.146, 0.042 + u * 0.115)
			var end := Vector3(0, -0.305 + 0.142 * u, 0.134 + 0.385 * u - 0.095*pow(u, 6))
			Plumage.shaft(w, ink if i % 2 else Color("31384d"), root, end, 0.039, 0.017)
			Plumage.shaft(w, back if i % 2 else Color("435868"), root, root.lerp(end, 0.53), 0.041, 0.023)
		_mesh(wing, w)


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	if cam != null and Vector2(global_position.x - cam.global_position.x, global_position.z - cam.global_position.z).length() > 80.0:
		return  # out in the haze: no work
	if diving:
		_swim()
		return
	step(delta, cam.global_position if cam else Vector3(INF, 0, INF))


## One tick of its life; public so a test can run a bird without a camera.
func step(delta: float, threat: Vector3) -> void:
	_timer -= delta
	var near := Vector2(position.x - threat.x, position.z - threat.z).length() < SHY_DIST
	if near and not on_rock and state != State.WALK:
		state = State.WALK
		_target = Chicken.flee_target(position, threat, home, radius)
		_timer = 4.0
	match state:
		State.WALK:
			if _move(delta) or _timer <= 0.0:
				_choose()
		State.DRY:
			dried += delta
			if _timer <= 0.0:
				_choose()
		_:
			if _timer <= 0.0:
				_choose()
	_spread = move_toward(_spread, wing_spread(state, _t), delta * 145.0)
	_animate()


func _choose() -> void:
	var r := _rng.randf()
	if r < 0.45:
		state = State.DRY
		_timer = _rng.randf_range(8.0, 16.0)
	elif r < 0.65 or on_rock:
		state = State.PREEN if r < 0.8 else State.STAND
		_timer = _rng.randf_range(2.5, 5.0)
	else:
		state = State.WALK
		var a := _rng.randf_range(0, TAU)
		_target = Chicken.clamp_home(home + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.3, 1.0) * radius, home, radius)
		_timer = 8.0


func _move(delta: float) -> bool:
	var d := Vector3(_target.x - position.x, 0, _target.z - position.z)
	if d.length() < 0.05:
		return true
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 8.0))
	var s := minf(d.length(), WALK_SPEED * delta)
	position += d.normalized() * s
	position = Chicken.clamp_home(position, home, radius)
	position.y = ground(position)
	walked += s
	return false


func _animate() -> void:
	var q := floorf(_t * 15.0) / 15.0
	var body: Node3D = _parts["body"]
	var neck: Node3D = _parts["neck"]
	var stride := sin(q * 9.0) if state == State.WALK else 0.0
	_parts.leg_l.position = Vector3(-0.051, maxf(0, stride) * 0.028, -stride * 0.048)
	_parts.leg_r.position = Vector3(0.051, maxf(0, -stride) * 0.028, stride * 0.048)
	var spread := snappedf(_spread, 2.0)
	var extension := clampf(spread / DRY_SPREAD, 0.0, 1.0)
	for wing: Node3D in [_parts.wing_l, _parts.wing_r]:
		wing.scale = Vector3(1, 0.78, 0.57).lerp(Vector3.ONE, extension)
	# the right wing swings out to +x about its shoulder, the left to -x
	(_parts["wing_r"] as Node3D).rotation_degrees = Vector3(-spread * 0.26, spread, spread * 0.12)
	(_parts["wing_l"] as Node3D).rotation_degrees = Vector3(-spread * 0.26, -spread, -spread * 0.12)
	match state:
		State.WALK:
			# a heavy waddle, rolling from foot to foot
			body.rotation_degrees = Vector3(-18.0, 0, sin(q * 9.0) * 9.0)
			neck.rotation_degrees = Vector3(-10.0 + sin(q * 9.0) * 4.0, 0, 0)
		State.DRY:
			# wings out, breast to the sun, the head turning slowly
			body.rotation_degrees = Vector3(-6.0, 0, 0)
			neck.rotation_degrees = Vector3(4.0, sin(q * 0.5) * 35.0, 0)
		State.PREEN:
			body.rotation_degrees = Vector3(-12.0, 0, 0)
			neck.rotation_degrees = Vector3(-115.0 + sin(q * 4.0) * 10.0, sin(q * 1.3) * 30.0, 0)
		_:
			body.rotation_degrees = Vector3(-12.0, 0, 0)
			neck.rotation_degrees = Vector3(0, sin(q * 0.8) * 50.0, 0)


func _swim() -> void:
	var q := floorf(_t * 15) / 15.0
	var cycle := fposmod(q, 9.0)
	var depth := smoothstep(3.0, 3.9, cycle) - smoothstep(6.7, 7.65, cycle)
	var angle := q * 0.41
	position = home + Vector3(cos(angle) * 0.54, 0, sin(angle) * 1.55)
	position.y = Sea.nearshore_height(position.x, position.z) - 0.205 - depth * 1.1
	rotation.y = atan2(0.54 * sin(angle), -1.55 * cos(angle))
	_parts.feet.visible = false
	_parts.wing_l.scale = Vector3(1, 0.78, 0.57)
	_parts.wing_r.scale = Vector3(1, 0.78, 0.57)
	_parts.body.rotation_degrees.x = -54.0 - 68.0 * depth
	_parts.neck.rotation_degrees.x = 47.0 - 33.0 * depth
	visible = Sea.swell < 1.45 and Game.time_target() < DayCycle.LAMPS_ON
