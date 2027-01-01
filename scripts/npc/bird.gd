class_name Bird
extends Node3D
## A gull soaring in circles over the water, or a pigeon pecking on the agora
## that bursts up into a loop over the square when someone comes close and
## settles again. Wings beat at a stepped 15 fps.
## No collider (AGENTS.md, invariant 4). Both are gone by night. Faces -Z.

enum Kind { GULL, PIGEON }

const FLIGHT_TIME := 7.0
const SCARE_DIST := 3.0
## Scared pigeons sit on a roof this long (seconds) before coming back down.
const ROOF_WAIT := Vector2(120.0, 180.0)

var kind := Kind.GULL
var feeding := false
## Gull: centre of its circle (y is the height). Pigeon: the patch it feeds on.
var home := Vector3.ZERO
var radius := 10.0
## Gull: rad/s round the circle, sign is the direction.
var speed := 0.25
## Pigeon: times it has taken off (the walkthrough checks it).
var took_off := 0
var flying := false
## Pigeon: a spot on a roof to flee to (ZERO: just a loop over the square).
var roost := Vector3.ZERO
var on_roof := false
## Times it has settled on its roof (the walkthrough checks it).
var roofed := 0

var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _parts := {}
var _from := Vector3.ZERO
var _land := Vector3.ZERO
var _flight := 0.0
var _peck_in := 0.0
var _roof_wait := 0.0


func _ready() -> void:
	add_to_group(&"bird")
	add_to_group(&"gull" if kind == Kind.GULL else &"pigeon")
	_rng.seed = hash(name)
	_t = _rng.randf() * 20.0
	_build()
	if kind == Kind.GULL:
		scale = Vector3.ONE * (1.0 if feeding else 1.4)  # a few pixels against the sky must still read
		position = soar_at(home, radius, speed, _t)
	else:
		scale = Vector3.ONE * 0.68
		position = _spot()
		rotation.y = _rng.randf_range(0, TAU)
		flying = false


func _part(n: String, parent: Node3D, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position = pos
	parent.add_child(p)
	_parts[n] = p
	return p


func _mesh(parent: Node3D, kit: MeshKit) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _build() -> void:
	var gull := kind == Kind.GULL
	var plumage := Color.WHITE if gull else Color("afbbcf")
	var mantle := Color("bdcddd") if gull else Color("8997b3")
	var feet := _part("feet", self, Vector3.ZERO)
	var legs := MeshKit.new()
	for s: float in [-1, 1]:
		Plumage.foot(legs, Plumage.GOLD if gull else Color("ed8678"), Vector3(0.038 * s, 0.139, 0), gull)
	_mesh(feet, legs)
	var body := _part("body", self, Vector3(0, 0.168, 0))
	var bk := MeshKit.new()
	Plumage.oval(bk, plumage, Vector3.ZERO, Vector3(0.094, 0.099, 0.202), 0.08)
	Plumage.oval(bk, mantle, Vector3(0, 0.041, 0.02), Vector3(0.088, 0.068, 0.17))
	for i in range(-2, 3):
		Plumage.shaft(bk, plumage if gull else Plumage.SLATE, Vector3(0, 0.027, 0.11),
			Vector3(0.032 * i, 0.03, 0.32 - 0.012 * absf(i)), 0.031, 0.019, 0.36)
	_mesh(body, bk)
	var neck := _part("neck", body, Vector3(0, 0.021, -0.116))
	var n := MeshKit.new()
	var head := Vector3(0, 0.102, -0.084) if gull else Vector3(0, 0.139, -0.049)
	Plumage.shaft(n, plumage if gull else Plumage.TEAL, Vector3.ZERO, head, 0.076, 0.044)
	Plumage.oval(n, plumage if gull else Plumage.SLATE, head, Vector3(0.063, 0.061, 0.074))
	Plumage.shaft(n, Plumage.GOLD if gull else Plumage.INK, head + Vector3(0, -0.01, -0.049),
		head + Vector3(0, -0.02, -0.148 if gull else -0.115), 0.023, 0.006)
	if gull:
		Plumage.oval(n, Plumage.RED, head + Vector3(0, -0.028, -0.125), Vector3(0.01, 0.008, 0.012))
	else:
		Plumage.oval(n, Plumage.CREAM, head + Vector3(0, 0, -0.074), Vector3(0.017, 0.012, 0.017))
	Plumage.eyes(n, head, 0.063, Plumage.GOLD)
	_mesh(neck, n)
	var folded := _part("folded", body, Vector3.ZERO)
	var rest := MeshKit.new()
	for s: float in [-1, 1]:
		Plumage.oval(rest, mantle, Vector3(0.074 * s, 0.016, 0.026), Vector3(0.033, 0.074, 0.163), -0.08)
		for i in 3:
			Plumage.shaft(rest, Plumage.INK if gull else Plumage.SLATE, Vector3(0.085 * s, 0.04 - i * 0.025, 0.078),
				Vector3(0.055 * s, 0.063 - i * 0.018, 0.302 - i * 0.038), 0.021, 0.009)
		if not gull:
			for z: float in [0.048, 0.092]:
				Plumage.shaft(rest, Plumage.INK, Vector3(0.095 * s, 0.072, z), Vector3(0.097 * s, -0.022, z-0.031), 0.012, 0.014)
		var wing := _part("wing_l" if s < 0 else "wing_r", body, Vector3(0.055 * s, 0.049, -0.047))
		var w := MeshKit.new()
		Plumage.oval(w, mantle, Vector3(0.143 * s, 0.02, 0), Vector3(0.195, 0.029, 0.108))
		for i in 7:
			var u := i / 6.0
			var root := Vector3((0.28 - 0.17 * u) * s, 0.017, -0.06 + 0.137 * u)
			var tip := Vector3((0.605 - 0.394 * u) * s, -0.04 + 0.045 * u, 0.07 + 0.095 * u+0.058 * sin(PI*u))
			Plumage.shaft(w, Plumage.INK if i < 3 else mantle, root, tip, 0.043, 0.012, 0.44)
		_mesh(wing, w)
	_mesh(folded, rest)
	_wings(0.0, not gull or feeding)


## Wing angle in degrees at a stepped 15 fps: a full beat when flapping, a
## shallow dihedral when gliding.
static func wing_angle(t: float, flapping: bool) -> float:
	var q := floorf(t * 15.0) / 15.0
	return sin(q * 14.0) * 50.0 if flapping else 8.0


## Gulls glide most of the time and beat their wings for a second or so now and then.
static func gull_flapping(t: float) -> bool:
	return fposmod(t, 7.0) < 1.2


## A point on the gull's circle; the height wobbles a little.
static func soar_at(centre: Vector3, r: float, w: float, t: float) -> Vector3:
	var a := t * w
	return centre + Vector3(cos(a) * r, sin(t * 0.4) * 1.5, sin(a) * r)


## A pigeon's flight from where it took off to where it lands, s in 0..1:
## up into a wide loop over the square and down again.
static func flight_at(from: Vector3, land: Vector3, s: float) -> Vector3:
	s = clampf(s, 0.0, 1.0)
	var lift := sin(PI * s)
	var a := s * TAU
	return from.lerp(land, s) + Vector3(sin(a) * 5.0 * lift, 6.0 * lift, (1.0 - cos(a)) * 2.0 * lift)


func _spot() -> Vector3:
	var a := _rng.randf_range(0, TAU)
	var r := _rng.randf_range(0.0, radius)
	return home + Vector3(cos(a) * r, 0, sin(a) * r)


func _process(delta: float) -> void:
	_t += delta
	visible = Game.time_target() < 0.85
	if not visible:
		return
	if kind == Kind.GULL:
		if feeding:
			_feed()
		else:
			_soar()
	else:
		_pigeon(delta)


func _soar() -> void:
	var p := soar_at(home, radius, speed, _t)
	var ahead := soar_at(home, radius, speed, _t + 0.2)
	position = p
	_face(ahead - p)
	rotation.z = -0.35 * signf(speed)  # banked into the turn
	_wings(wing_angle(_t, gull_flapping(_t + float(hash(name) % 7))))


func _pigeon(delta: float) -> void:
	if flying:
		_flight += delta / FLIGHT_TIME
		var p := flight_at(_from, _land, _flight)
		_face(flight_at(_from, _land, _flight + 0.02) - p)
		position = p
		_wings(wing_angle(_t, _flight < 0.85))
		(_parts.body as Node3D).rotation.x = 0.0
		if _flight >= 1.0:
			flying = false
			_wings(0.0, true)
			position = _land
			_peck_in = _rng.randf_range(0.5, 2.0)
			# landed on the roof: wait there a couple of minutes, then come back down
			on_roof = roost != Vector3.ZERO and _land == roost
			if on_roof:
				roofed += 1
				_roof_wait = _rng.randf_range(ROOF_WAIT.x, ROOF_WAIT.y)
		return
	if on_roof:
		_roof_wait -= delta
		_wings(0.0, true)
		if _roof_wait <= 0.0:
			on_roof = false
			_take_off(_spot())
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		var c := cam.global_position
		if Vector2(c.x - global_position.x, c.z - global_position.z).length() < SCARE_DIST and absf(c.y - global_position.y) < 3.0:
			took_off += 1
			_take_off(roost if roost != Vector3.ZERO else _spot())
			return
	_wings(0.0, true)  # folded against the body
	_peck_in -= delta
	var peck := _peck_in < 0.3
	if _peck_in <= 0.0:
		_peck_in = _rng.randf_range(0.8, 3.0)
		rotation.y += _rng.randf_range(-1.0, 1.0)
	_peck(1.0 if peck and floori(_t * 15.0) % 4 < 2 else 0.0)


func _take_off(to: Vector3) -> void:
	flying = true
	_flight = 0.0
	_from = position
	_land = to


func _face(d: Vector3) -> void:
	if Vector2(d.x, d.z).length() > 0.001:
		rotation.y = atan2(-d.x, -d.z)


func _wings(deg: float, folded := false) -> void:
	_parts.feet.visible = folded
	_parts.folded.visible = folded
	var q := floorf(_t * 15.0) / 15.0
	_parts.neck.rotation = Vector3(0.0, 0.33 * sin(q * 1.85), 0.0) if folded else Vector3(-0.74, 0, 0)
	for n: String in ["wing_r", "wing_l"]:
		var w := _parts[n] as Node3D
		w.rotation_degrees.z = deg if n == "wing_r" else -deg
		w.visible = not folded


func _feed() -> void:
	var t := fposmod(_t, 18)
	var flight := clampf((t - 9.0) / 9.0, 0, 1)
	var angle := flight * TAU
	position = home + Vector3(sin(angle) * 3.0, sin(PI * flight) * 3.7, 2.8 * (1.0 - cos(angle)))
	rotation.y = atan2(-3.0 * cos(angle), -2.8 * sin(angle))
	if t < 9:
		_wings(0, true)
		_peck(maxf(0, sin(floorf(t * 15.0) * 0.4)))
	else:
		_parts.body.rotation.x = 0.0
		_wings(wing_angle(t, true))


func _peck(amount: float) -> void:
	_parts.body.rotation.x = -0.38 * amount
	_parts.neck.rotation.x = (-0.52 if kind == Kind.GULL else -0.90) * amount
