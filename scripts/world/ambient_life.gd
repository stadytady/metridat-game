extends MultiMeshInstance3D
## A single batch of small, opaque facets. World positions come from the same
## sites as the flowers, shrubs and rocks, including in an exported world.

const LIMIT := 224
const RANGE := 13.0
const CELL := 12.0
enum Kind { BUTTERFLY, BEE, GRASS, SPRAY, LEAF, PETAL }

var _cells := {}
var _rooms: Array[Dictionary] = []
var _sky: Node
var _wind := 1.0
var _tick := -1
var _used := 0
var _cap := LIMIT
var _sources: Array[Node3D] = []
var smoke_count := 0
var spark_count := 0
var moth_count := 0
var _prints: Array[Dictionary] = []
var _sand: Array[Dictionary] = []
var _crabs: Array[Vector3] = []
var _burrows: Array[Vector3] = []
var _shells: MultiMeshInstance3D
var _soles: MultiMeshInstance3D
const TRACK_LIMIT := 24


func _ready() -> void:
	add_to_group(&"foot_dust")
	_soles = MultiMeshInstance3D.new()
	_soles.name = "SandalTracks"
	_soles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sole := MeshKit.new()
	sole.color = Color(0.34, 0.29, 0.24)
	sole.box("sand", Vector3(0, 0, -0.053), Vector3(0.105, 0.007, 0.132))
	sole.box("sand", Vector3(0, 0, 0.068), Vector3(0.081, 0.007, 0.094))
	_soles.multimesh = MultiMesh.new()
	_soles.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_soles.multimesh.mesh = sole.commit()
	_soles.multimesh.instance_count = TRACK_LIMIT
	_soles.multimesh.visible_instance_count = 0
	add_child(_soles)
	var world := get_parent()
	_sky = world.get_node("Atmosphere")
	for z: float in [-48, -30, -15, 8, 19, 25, 30, 34, 37, 46, 57]:
		var x := Sea.shore_x(z) - 2.45
		var point := Vector3(x, Topo.mesh_height(Vector2(x, z)), z)
		_crabs.append(point)
		_burrows.append(point)
	_shells = MultiMeshInstance3D.new()
	_shells.name = "ShoreCrabs"
	_shells.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shell := MeshKit.new()
	shell.color = Color(1.0, 0.62, 0.44)
	shell.lathe("clay", [Vector2(0.055, -0.024), Vector2(0.092, 0.012), Vector2(0.066, 0.048)], 7, Vector3.ZERO, 1, true, "clay", true)
	for side: float in [-1, 1]:
		shell.box("dark", Vector3(0.06, 0.047, side * 0.04), Vector3.ONE * 0.023)
		for j in 3:
			var x := j * 0.046 - 0.06
			Props.beam_chain(shell, "clay", [Vector3(x, 0, side * 0.037), Vector3(x, 0.018, side * 0.098), Vector3(x - 0.018, -0.042, side * 0.133)], 0.014)
		shell.box("clay", Vector3(0.088, 0.017, side * 0.073), Vector3(0.078, 0.048, 0.044), [])
	_shells.multimesh = MultiMesh.new()
	_shells.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_shells.multimesh.mesh = shell.commit()
	_shells.multimesh.instance_count = _burrows.size()
	_shells.multimesh.visible_instance_count = 0
	add_child(_shells)
	var nature := world.get_node("Nature")
	for group: StringName in [&"embers", &"oil_flame"]:
		for source: Node3D in get_tree().get_nodes_in_group(group):
			if world.is_ancestor_of(source):
				_sources.append(source)
	for p: Vector3 in nature.butterfly_sites:
		_site(p, Kind.BUTTERFLY)
	for p: Vector3 in nature.bee_sites:
		_site(p, Kind.BEE)
	for p: Vector3 in nature.surf_sites:
		_site(p, Kind.SPRAY)
	for tree: Vector2 in preload("res://scripts/world/park.gd").tree_spots():
		_site(Vector3(tree.x, Topo.mesh_height(tree), tree.y), Kind.LEAF)
	var streets := preload("res://scripts/world/backdrop.gd")
	for pot: Dictionary in streets.flower_pots(streets.plan()):
		_site(pot.pos, Kind.PETAL)
	var flora := Flora.spots()
	for key: String in flora:
		var species := key.trim_prefix("park_")
		if species == "wormwood":
			continue
		for v: Vector4 in flora[key]:
			var p := Vector3(v.x, v.y + 0.38 * v.w, v.z)
			if species == "stipa":
				_site(p, Kind.GRASS)
			elif species == "rose":
				_site(p + Vector3.UP * 0.3, Kind.BEE)
			else:
				_site(p, Kind.BUTTERFLY)
	for room: Node in world.get_children():
		if room.has_meta(&"room_frame"):
			_rooms.append({"inv": room.get_meta(&"room_frame"), "box": room.get_meta(&"room"), "floor": 0.75})
		for annex in room.get_children():
			if annex.has_meta(&"room_frame"):
				_rooms.append({"inv": annex.get_meta(&"room_frame"), "box": annex.get_meta(&"room"), "floor": 0.75})
	var house := preload("res://scripts/world/house.gd")
	for x: float in house.ROOM_DOORS:
		var door := Transform3D(Basis(Vector3.UP, PI), Vector3(x, Topo.HOUSE_H, house.RANGE_Z))
		_rooms.append({"inv": door.affine_inverse(), "box": AABB(Vector3(-2.8, 0, -4.6), Vector3(5.6, house.FRONT_H, 4.6)), "floor": 0.0})
	var kit := MeshKit.new()
	kit.lathe("wisp", PackedVector2Array([Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)]), 4, Vector3.ZERO)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = kit.commit()
	batch.instance_count = LIMIT
	batch.visible_instance_count = 0
	multimesh = batch
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _site(p: Vector3, kind: Kind) -> void:
	var cell := Vector2i((Vector2(p.x, p.z) / CELL).floor())
	if not _cells.has(cell):
		_cells[cell] = []
	_cells[cell].append(Vector4(p.x, p.y, p.z, kind))


func _facet(p: Vector3, axes: Basis, size: Vector3, color: Color) -> void:
	if _used >= _cap:
		return
	multimesh.set_instance_transform(_used, Transform3D(axes * Basis.from_scale(size), p))
	multimesh.set_instance_color(_used, color)
	_used += 1


func _dot(p: Vector3, radius: float, color: Color) -> void:
	if radius > 0.001:
		_facet(p, Basis.IDENTITY, Vector3.ONE * radius, color)


static func insects(hour: float, rain: float) -> bool:
	return hour < DayCycle.LAMPS_ON and rain < 0.12


static func glow(hour: float, rain: float) -> bool:
	return hour >= DayCycle.LAMPS_ON and hour <= 1.0 and rain < 0.12


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var tick := floori(Weather.clock * 15.0)
	if not camera or tick == _tick:
		return
	_tick = tick
	_used = 0
	_cap = LIMIT / 2 if Game.low_graphics else LIMIT
	var t := tick / 15.0
	var eye := camera.global_position
	var hour: float = _sky.t
	var wet := Weather.now(hour)
	_wind = Weather.grass_wind(wet, Weather.gust(t))
	var day := insects(hour, wet.x)
	var night := glow(hour, wet.x)
	_shells.multimesh.visible_instance_count = 0
	if day and eye.x > 45:
		_beach_life(eye, t)
	_trails()
	_sand_tracks(wet.x)
	_lights(eye, t, night, wet.y)
	if day and _sky.sun.visible:
		_dust(eye, t, _sky.sun.global_basis.z)
	var lo := Vector2i(((Vector2(eye.x, eye.z) - Vector2.ONE * RANGE) / CELL).floor())
	var hi := Vector2i(((Vector2(eye.x, eye.z) + Vector2.ONE * RANGE) / CELL).floor())
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var cell := Vector2i(x, z)
			if not _cells.has(cell):
				continue
			for site: Vector4 in _cells[cell]:
				if _used >= _cap:
					break
				var p := Vector3(site.x, site.y, site.z)
				var dist := eye.distance_squared_to(p)
				if dist > RANGE * RANGE or camera.is_position_behind(p):
					continue
				var phase := p.x * 2.71 + p.z * 1.23
				if site.w == Kind.LEAF or site.w == Kind.PETAL:
					if day and dist < 85:
						_fall(p, t, phase, site.w == Kind.PETAL)
				elif site.w == Kind.SPRAY:
					_spray(p, Sea.clock, phase)
				elif night:
					_fireflies(p, t, phase)
				elif day and site.w != Kind.GRASS and dist < 64.0:
					_fly(p, t, phase, site.w == Kind.BEE)
	multimesh.visible_instance_count = _used


func kick_dust(p: Vector3, strength: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam or p.distance_squared_to(cam.global_position) > RANGE * RANGE or Weather.wet_now(_sky.t) > 0.1:
		return
	if _prints.size() >= 10:
		_prints.pop_front()
	_prints.append({"at": p + Vector3.UP * 0.02, "time": Weather.clock, "strength": strength})


func _trails() -> void:
	for i in range(_prints.size() - 1, -1, -1):
		var mark := _prints[i]
		var age := fposmod(Weather.clock - mark.time, 3600.0)
		if age >= 0.55:
			_prints.remove_at(i)
			continue
		var p: Vector3 = mark.at
		for j in 7:
			var a: float = j * 2.4 + mark.time
			var drift := Vector3(cos(a), 0.45 + 0.18 * (j % 4), sin(a))
			var size := (0.021 + 0.005 * (j % 3)) * (1.0 - age / 0.55)
			var shade := 0.7 + 0.12 * (j % 4)
			var dust := Color(0.54 * shade, 0.21 * shade, 0.065 * shade)
			_dot(p + drift * (0.04 + age * 0.48), size * mark.strength, dust)


func _fly(p: Vector3, t: float, phase: float, bee: bool) -> void:
	if _used + 4 > _cap:
		return
	var q := t * (2.9 if bee else 1.5) + phase
	var reach := 0.18 if bee else 0.43
	p += Vector3(reach * sin(q), 0.17 + 0.14 * sin(q * 1.7), reach * 0.62 * cos(q * 1.4))
	var turn := Basis(Vector3.UP, atan2(-cos(q), 0.868 * sin(q * 1.4)))
	var flap := 0.46 + 0.84 * sin(t * (36.0 if bee else 24.0) + phase)
	var shade := Color(0.94, 0.52, 0.055) if sin(phase) > 0.0 else Color(1, 0.96, 0.68)
	var span := 0.021 if bee else 0.049
	_facet(p, turn, Vector3(0.012, 0.012, 0.037), Color(0.08, 0.036, 0.02))
	if bee:
		_facet(p, turn, Vector3(0.015, 0.015, 0.012), Color(1, 0.62, 0.04))
		shade = Color(0.86, 0.88, 0.74)
	for s: float in [-1.0, 1.0]:
		var wing := turn * Basis(Vector3.BACK, s * flap)
		_facet(p + wing.x * span * s, wing, Vector3(span, 0.006, span * 0.88), shade)


func _lights(eye: Vector3, t: float, night: bool, storm: float) -> void:
	smoke_count = 0
	spark_count = 0
	moth_count = 0
	for source in _sources:
		if not is_instance_valid(source) or not source.is_visible_in_tree():
			continue
		var p := source.global_position
		var d := eye.distance_squared_to(p)
		if d > RANGE * RANGE or _used >= _cap:
			continue
		var phase := p.x * 2.71 + p.z * 1.23
		if source.has_meta(&"ignited"):
			var age := fposmod(Weather.clock - float(source.get_meta(&"ignited")), 3600.0)
			if age < 1.35:
				_smoke(p, age, phase)
			else:
				source.remove_meta(&"ignited")
		if source.is_in_group(&"embers"):
			for i in 12:
				var q := phase + i * 2.4
				var a := fposmod(t * (0.85 + 0.24 * sin(q)) + q, 1.52)
				if a > 0.94:
					continue
				var lift := a * (0.87 + 0.3 * cos(q) - 0.24 * a)
				var drift := Vector3(0.095 * sin(q + a * 4.0) - a * a * (0.22 + storm), lift, 0.12 * cos(q + a))
				_facet(p + drift, Basis.IDENTITY, Vector3(0.014, 0.029, 0.014) * (1.0 - a * 0.72),
						Color(1.0, 0.68 - a * 0.54, 0.025))
				spark_count += 1
		if night and d < 49.0 and _used + 4 <= _cap:
			for i in 2:
				var q := t * (2.6 + i) + phase + PI * i
				var pos := p + Vector3(0.32 * cos(q), 0.19 + 0.18 * sin(q * 1.63), 0.27 * sin(q))
				var turn := Basis(Vector3.UP, -q)
				for s: float in [-1.0, 1.0]:
					var wing := turn * Basis(Vector3.BACK, s * (0.59 + 0.74 * sin(31.0 * t + q)))
					_facet(pos + wing.x * 0.02 * s, wing, Vector3(0.022, 0.005, 0.018), Color(1, 0.74, 0.34))
				moth_count += 1


func _smoke(p: Vector3, age: float, phase: float) -> void:
	for i in 10:
		var a := age - i * 0.045
		if a < 0.0 or a > 0.92:
			continue
		var drift := Vector3(sin(phase + a * 8.0) * 0.065 - a * a * 0.18, 0.08 + a * 0.72, cos(phase + a * 5.0) * 0.05)
		var size := 0.045 * sin(PI * a / 0.92)
		_dot(p + drift, size, Color(0.39, 0.34, 0.28))
		smoke_count += 1


func _fireflies(p: Vector3, t: float, phase: float) -> void:
	for i in 2:
		var q := t * 0.79 + phase + i * 2.6
		var pulse := smoothstep(0.08, 0.98, sin(q * 2.1 + sin(phase)))
		var pos := p + Vector3(0.68 * cos(q), 0.33 + 0.26 * sin(q * 1.3), 0.62 * sin(q))
		_dot(pos, 0.035 * pulse, Color(1, 0.92, 0.16))


func _dust(eye: Vector3, t: float, sunlight: Vector3) -> void:
	for room: Dictionary in _rooms:
		var inv: Transform3D = room.inv
		var box: AABB = room.box
		if not box.grow(1.0).has_point(inv * eye):
			continue
		var xf := inv.affine_inverse()
		var ray := inv.basis * -sunlight
		if ray.z >= -0.01:
			continue
		# The doorway scatters some sunlight inward even at a grazing angle.
		ray = (ray + Vector3.FORWARD * 0.42).normalized()
		for i in 44:
			var q := i * 2.4 + t * 0.58
			var depth := 0.3 + 1.85 * fposmod(i * 0.618 + 0.05 * sin(q), 1.0)
			var origin := Vector3(0.38 * sin(q), room.floor + 1.28 + 0.54 * cos(q * 1.73), -Arch.COTTAGE_WALL)
			var local := origin + ray * depth
			if local.z < -Arch.COTTAGE_WALL and local.y > room.floor + 0.06 and box.has_point(local):
				_dot(xf * local, 0.008 + 0.004 * sin(q), Color(1, 0.79, 0.34))


func _spray(p: Vector3, t: float, phase: float) -> void:
	var age := fposmod(t + phase, 1.6)
	if age > 0.74 or Sea.swell < 0.5:
		return
	var start := Sea.height_at(p.x, p.z, t - age)
	if start < 0.02:
		return
	p.y += start
	for i in 11:
		var q := phase + i * 2.4
		var speed := (2.15 + 0.65 * cos(q)) * sqrt(Sea.swell)
		var h := age * (speed - 4.9 * age)
		if h > 0.0:
			_dot(p + Vector3(-age * 0.85, h, sin(q) * (age + 0.38)), 0.026 + 0.012 * sin(q), Color.WHITE)


func _fall(p: Vector3, t: float, phase: float, petal: bool) -> void:
	var age := fposmod(t + phase, 4.5 if petal else 7.5)
	var u := age / (1.55 if petal else 3.8)
	if u >= 1.0:
		return
	var angle := phase + age * 4.4
	var drift := Vector3(-0.55 * _wind * u, 0, sin(angle) * 0.19)
	var at := p + drift + Vector3(cos(angle) * 0.11, (0.8 if petal else 3.2) * (1.0 - u), 0)
	var scale := (0.026 if petal else 0.047) * sin(PI * u)
	_facet(at, Basis.from_euler(Vector3(angle, phase, angle * 0.6)), Vector3(1, 0.16, 0.53) * scale,
			Color("#e49075") if petal else Color("#99883c"))


func sand_step(p: Vector3, normal: Vector3, forward: Vector3) -> void:
	if normal.y < 0.8 or p.y < 0.1 or Topo.on_pier(p.x, p.z, 0.0) or absf(Topo.mesh_height(Vector2(p.x, p.z)) - p.y) > 0.18:
		return
	if _sand.size() >= TRACK_LIMIT:
		_sand.pop_front()
	p.y = Topo.mesh_height(Vector2(p.x, p.z))
	var right := forward.cross(normal).normalized()
	var axes := Basis(right, normal, right.cross(normal))
	_sand.append({"xf": Transform3D(axes, p + normal * 0.022), "time": Weather.clock})


func _sand_tracks(rain: float) -> void:
	for i in range(_sand.size() - 1, -1, -1):
		var mark := _sand[i]
		var xf: Transform3D = mark.xf
		var age := fposmod(Weather.clock - mark.time, 3600.0) / lerpf(23.0, 4.0, rain)
		if age >= 1.0 or Sea.height_at(xf.origin.x, xf.origin.z, Sea.clock) > xf.origin.y:
			_sand.remove_at(i)
	for i in _sand.size():
		var xf: Transform3D = _sand[i].xf
		var age := fposmod(Weather.clock - _sand[i].time, 3600.0) / lerpf(23.0, 4.0, rain)
		xf.basis = xf.basis.scaled(Vector3.ONE * (1.0 - smoothstep(0.65, 1.0, age)))
		_soles.multimesh.set_instance_transform(i, xf)
	_soles.multimesh.visible_instance_count = _sand.size()


func _beach_life(eye: Vector3, t: float) -> void:
	var count := 0
	for i in _burrows.size():
		var home := _burrows[i]
		if eye.distance_squared_to(home) > 64:
			continue
		var p := _crabs[i]
		var danger := Vector2(p.x - eye.x, p.z - eye.z).length() < 2.3
		var target := home.z + (signf(p.z - eye.z + 0.001) * 1.65 if danger else sin(t * 0.66 + i) * 0.49)
		p.z = move_toward(p.z, target, 0.085 if danger else 0.013)
		p.y = Topo.mesh_height(Vector2(p.x, p.z)) + 0.038
		_crabs[i] = p
		var rock := sin(t * 16.0 + i) * (0.17 if danger else 0.035)
		var slope := atan2(Topo.mesh_height(Vector2(p.x + 0.1, p.z)) - p.y + 0.038, 0.1)
		var pose := Basis(Vector3.BACK, slope) * Basis(Vector3.RIGHT, rock)
		_shells.multimesh.set_instance_transform(count, Transform3D(pose, p))
		count += 1
	_shells.multimesh.visible_instance_count = count
