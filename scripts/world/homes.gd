class_name Homes
extends Node3D

const PLOTS := {141830: "BreadHouse", 170159: "SupperHouse"}
const SILL_Y := 1.785
var _leaves: Array[Node3D] = []
var _tails: Array[Node3D] = []
var _heads: Array[Node3D] = []
var _smoke: GPUParticles3D
var _fire: Node3D
var _cook: Npc
var _ladle: Node3D
var _pot: Vector3
var _hand: Node3D
var _atm: Node
var _clock := 0.0
var _last_tick := -1
var _open := 0.0


func furnish(h: Dictionary, info: Dictionary, x: float, smoke: GPUParticles3D) -> WallLamp:
	_atm = get_node_or_null("../../Atmosphere")
	var bread := name == &"BreadHouse"
	set_meta(&"room", AABB(Vector3(-h.w / 2, 0, -h.d), Vector3(h.w, h.h, h.d)))
	set_meta(&"room_frame", transform.affine_inverse())
	var lamp := WallLamp.new()
	lamp.position = Vector3(-1.04, 2.45, 0.02)
	add_child(lamp)
	var k := MeshKit.new()
	var floor_y: float = info.floor
	var ridge: float = h.h + minf(h.d * 0.22, 1.4)
	var vent := Vector3(-1.4, ridge, -h.d / 2)
	k.lathe("clay", [Vector2(0.25, -0.22), Vector2(0.16, 0.22), Vector2(0.19, 0.3)], 8, vent, 1, true, "dark", true)
	_smoke = smoke
	_smoke.position = vent + Vector3.UP * 0.3
	_smoke.local_coords = false
	add_child(_smoke)
	_window(k, x)
	_cat(Vector3(x, SILL_Y, 0.24), PI + 0.34, bread)
	_cat(Vector3(0.92, ridge + Arch.RIDGE_LIFT - 0.01, -h.d / 2), PI - 0.65, not bread)
	_room(k, h.w, h.d, floor_y, bread)
	_hearth(k, Vector3(-1.4, floor_y, -h.d + 1.18), bread)
	add_child(_detail(k, "Furnishings"))
	return lamp


static func _detail(k: MeshKit, label: String) -> Node3D:
	var n := k.build(label)
	n.get_node("Mesh").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _window(k: MeshKit, x: float) -> void:
	k.box("wood", Vector3(x, 2.72, -0.14), Vector3(1.3, 0.1, 0.42), [])
	for side: float in [-1, 1]:
		k.box("wood", Vector3(x + side * 0.515, 2.24, -0.16), Vector3(0.066, 0.94, 0.37), [])
		var leaf := MeshKit.new()
		for i in 4:
			leaf.color = Color(1, 0.88, 0.67).lerp(Color.WHITE, i / 4.0)
			leaf.box("door", Vector3(-side * (0.06 + i * 0.12), 0, 0), Vector3(0.117, 0.84, 0.04), [])
		leaf.color = Color.WHITE
		for y: float in [-0.29, 0.29]:
			leaf.box("wood", Vector3(-side * 0.24, y, 0), Vector3(0.47, 0.064, 0.081), [])
			leaf.box("bronze", Vector3(-side * 0.067, y, 0), Vector3(0.14, 0.045, 0.094), [])
		var node := _detail(leaf, "Shutter")
		# Hinges on the room side keep the sill clear for the cat.
		node.position = Vector3(x + side * 0.48, 2.24, -0.37)
		add_child(node)
		_leaves.append(node)


static func shutter_target(hour: float, weather: Vector2) -> float:
	if hour >= DayCycle.LAMPS_ON or Weather.sheltering(weather):
		return 0.0
	return smoothstep(0.015, 0.085, hour)


func _process(delta: float) -> void:
	if not _atm or not _fire:
		return
	var hour: float = _atm.t
	_open = move_toward(_open, shutter_target(hour, Weather.now(hour)), delta * 0.56)
	_leaves[0].rotation.y = _open * 2.72
	_leaves[1].rotation.y = -_open * 2.65
	var cooking := hour < DayCycle.LAMPS_ON
	_fire.visible = cooking
	if _smoke.emitting != cooking:
		_smoke.emitting = cooking
	Weather.settle(_cook, cooking)
	_clock += delta
	var tick := floori(_clock * 15)
	if tick == _last_tick:
		return
	_last_tick = tick
	var t := tick / 15.0
	if _ladle:
		_ladle.visible = _cook.visible
		var grip := to_local(_hand.global_position)
		var dip := _pot + Vector3(0.135 * cos(2.8 * t), 0, 0.135 * sin(2.8 * t))
		_ladle.transform = Props.align_y(dip, grip).scaled_local(Vector3(1, dip.distance_to(grip) + 0.06, 1))
	for i in _tails.size():
		var phase := t + 3.2 * i + position.z
		_tails[i].rotation.y = sin(phase * 2.2) * (0.22 + 0.18 * cos(phase))
		_heads[i].rotation.y = sin(phase * 0.81) * 0.53
		_heads[i].rotation.x = -0.09 + sin(phase * 1.43) * 0.12


func _room(k: MeshKit, w: float, d: float, y: float, bread: bool) -> void:
	var dye := "awning_red" if bread else "chiton_blue"
	var wall := w * 0.5 - Arch.COTTAGE_WALL
	k.box(dye, Vector3(0, y + 1.26, -d + 0.33), Vector3(w - 0.65, 0.16, 0.04), [])
	for side: float in [-1, 1]:
		k.box(dye, Vector3(side * (wall - 0.012), y + 1.26, -d / 2), Vector3(0.04, 0.16, d - 0.66), [])
		for dz: float in [-0.78, 0.78]:
			k.box("wood", Vector3(wall - 0.48 + side * 0.29, y + 0.08, -d * 0.5 + dz), Vector3(0.1, 0.17, 0.1))
	for i in 4:
		k.box("wood", Vector3(0, get_meta("room").size.y - 0.28, -0.74 - i * (d - 1.48) / 3), Vector3(w - 0.5, 0.14, 0.16), [])
	k.box(dye, Vector3(0.1, y + 0.012, -2.35), Vector3(1.45, 0.015, 2.1), [])
	for z: float in [-3.28, -1.42]:
		k.box("cloth", Vector3(0.1, y + 0.023, z), Vector3(1.44, 0.009, 0.056), [])
	if not bread:
		var bed := Vector3(wall - 0.51, y + 0.265, -d * 0.5)
		k.box("cloth", bed, Vector3(0.87, 0.11, 1.94), [])
		k.box("chiton_blue", bed + Vector3(0, 0.07, 0.41), Vector3(0.88, 0.045, 1.08), [])
		k.box("cloth", bed + Vector3(0, 0.12, -0.72), Vector3(0.65, 0.15, 0.36), [])
		k.add_collider(bed, Vector3(0.9, 0.35, 2))
	else:
		var sack := Vector3(-wall + 0.51, y, -d + 0.88)
		k.lathe("basket", [Vector2(0.29, 0), Vector2(0.37, 0.63), Vector2(0.36, 0.72)], 10, sack, 2, true, "steppe", true)
		k.add_collider(sack + Vector3.UP * 0.35, Vector3(0.65, 0.7, 0.65))
		for j in 17:
			var start := sack + Vector3(0.25 * sin(j * 3), 0.43, 0.23 * cos(j * 2))
			Props.beam_chain(k, "steppe", [start, start + Vector3(0.12 * sin(j), 0.69 + 0.12 * cos(j), 0.04)], 0.028)
	var table: Vector3 = Vector3(1.14, y, -d + 1.08)
	k.solid_box("wood", table + Vector3.UP * 0.71, Vector3(1.82, 0.1, 0.85), [])
	for s: float in [-1, 1]:
		k.box("wood", table + Vector3(s * 0.71, 0.34, 0), Vector3(0.13, 0.68, 0.62))
	k.box(dye, table + Vector3(0.36, 0.77, 0), Vector3(0.58, 0.016, 0.87), [])
	k.box(dye, table + Vector3(0.36, 0.61, 0.432), Vector3(0.58, 0.33, 0.02), [])
	k.box("wood", table + Vector3(0, 1.52, -0.56), Vector3(1.8, 0.08, 0.4), [])
	for i in 4:
		var jar := table + Vector3(-0.65 + i * 0.42, 1.56, -0.56)
		k.lathe("clay" if i % 2 else "bronze", [Vector2(0.08, 0), Vector2(0.15, 0.17), Vector2(0.066, 0.32), Vector2(0.082, 0.38)], 8, jar, 1, true, "dark", true)
	for i in 3:
		var dish: Vector3 = table + Vector3(-0.52 + i * 0.51, 0.78, sin(i * 3.6) * 0.15)
		k.lathe("clay", [Vector2(0.12, 0), Vector2(0.21, 0.065)], 9, dish, 1, true, "dark", true)
		for j in (1 if bread else 5):
			var p: Vector3 = dish + Vector3(cos(j * 2.5), 0, sin(j * 2.5)) * (0 if bread else 0.092)
			Plumage.oval(k, Color("f0b355") if bread else Color("be5532").lerp(Color("879642"), j / 5.0),
				p + Vector3.UP * 0.105, Vector3(0.18, 0.063, 0.13) if bread else Vector3.ONE * 0.062)
	k.color = Color.WHITE


func _hearth(k: MeshKit, at: Vector3, bread: bool) -> void:
	k.lathe("limestone", [Vector2(0.65, 0), Vector2(0.62, 0.28)], 10, at, 2, true, "rock", true)
	k.add_collider(at + Vector3.UP * 0.39, Vector3(1.16, 0.78, 1.16))
	var hot := MeshKit.new()
	var steam: GPUParticles3D
	if bread:
		k.lathe("clay", [Vector2(0.6, 0.28), Vector2(0.54, 0.76), Vector2(0.32, 1.02), Vector2(0.09, 1.1)], 12, at, 2, true, "clay", true)
		k.box("dark", at + Vector3(0, 0.52, 0.55), Vector3(0.58, 0.46, 0.11), [])
		for i in 9:
			var a := PI * i / 8.0
			k.xform = Transform3D(Basis(Vector3.BACK, a), at + Vector3(cos(a) * 0.33, 0.49 + sin(a) * 0.33, 0.55))
			k.box("limestone", Vector3.ZERO, Vector3(0.12, 0.132, 0.19), [])
		k.xform = Transform3D.IDENTITY
		hot.box("flame", at + Vector3(0, 0.384, 0.612), Vector3(0.49, 0.112, 0.025), [])
	else:
		for i in 3:
			var a := TAU * i / 3
			k.box("bronze", at + Vector3(cos(a) * 0.26, 0.45, sin(a) * 0.26), Vector3(0.06, 0.36, 0.06))
		k.lathe("bronze", [Vector2(0.24, 0.52), Vector2(0.39, 0.73), Vector2(0.34, 0.87), Vector2(0.37, 0.91)], 12, at, 2, true, "clay", true)
		_pot = at + Vector3.UP * 0.89
		var spoon := MeshKit.new()
		spoon.box("wood", Vector3(0, 0.5, 0), Vector3(0.034, 1, 0.034), [])
		_ladle = _detail(spoon, "Ladle")
		add_child(_ladle)
		for i in 5:
			hot.box("flame", at + Vector3(0.14 * cos(i * 2), 0.38, 0.14 * sin(i * 2)), Vector3(0.11, 0.21, 0.12), [])
		steam = _smoke.duplicate() as GPUParticles3D
		var puff := QuadMesh.new()
		puff.size = Vector2(0.29, 0.29)
		puff.material = _smoke.draw_pass_1.surface_get_material(0)
		steam.draw_pass_1 = puff
		steam.process_material = _smoke.process_material.duplicate()
		var pm := steam.process_material as ParticleProcessMaterial
		pm.gravity = Vector3(0, 0.08, 0)
		pm.scale_min = 0.19
		pm.scale_max = 0.49
		pm.spread = 12.0
		var ramp := GradientTexture1D.new()
		ramp.gradient = Gradient.new()
		ramp.gradient.colors = PackedColorArray([Color(0.46, 0.41, 0.35), Color(0.23, 0.2, 0.18)])
		pm.color_ramp = ramp
		steam.amount = 7
		steam.lifetime = 1.05
		steam.explosiveness = 0
		steam.position = at + Vector3.UP * 0.96
		steam.name = "Steam"
	_fire = _detail(hot, "Cooking")
	add_child(_fire)
	if steam:
		_fire.add_child(steam)
	var glow := OmniLight3D.new()
	glow.position = at + Vector3(0, 0.83, 0.85)
	glow.light_color = Color("ffaf6c")
	glow.omni_range = 4.5
	glow.set_script(preload("res://scripts/world/flicker.gd"))
	glow.base_energy = 1.55
	glow.amount = 0.22
	_fire.add_child(glow)
	_cook = Npc.new()
	_cook.talkable = false
	_cook.solid = false
	_cook.stops_for_player = false
	_cook.pose = "baker" if bread else "stir"
	_cook.look = Figure.look_for("baker").duplicate()
	_cook.look.cloth = "awning_red" if bread else "chiton_blue"
	_cook.position = at + Vector3(-0.33, 0, 1.06)
	_cook.rotation.y = -0.31 if bread else -0.09
	add_child(_cook)
	# The roof already masks the entire figure from direct sun.
	preload("res://scripts/world/world.gd").shadowless(_cook)
	if not bread:
		_hand = Spindle.right_hand(_cook.joints)


func _cat(at: Vector3, yaw: float, ginger: bool) -> void:
	var coat := Color("e19755") if ginger else Color("78777a")
	var stripe := Color("8c492a") if ginger else Color("393846")
	var k := MeshKit.new()
	Plumage.oval(k, coat, Vector3(0, 0.124, 0.033), Vector3(0.122, 0.154, 0.158))
	Plumage.oval(k, coat, Vector3(0, 0.227, -0.05), Vector3(0.099, 0.16, 0.106), -0.29)
	Plumage.oval(k, Plumage.CREAM, Vector3(0, 0.236, -0.129), Vector3(0.061, 0.102, 0.044))
	for s: float in [-1, 1]:
		Plumage.shaft(k, coat, Vector3(0.05 * s, 0.22, -0.083), Vector3(0.05 * s, 0.025, -0.133), 0.041, 0.027)
		Plumage.oval(k, Plumage.CREAM, Vector3(0.05 * s, 0.023, -0.158), Vector3(0.036, 0.023, 0.047))
	var cat := _detail(k, "Cat")
	cat.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	cat.name = "SillCat" if _tails.is_empty() else "RoofCat"
	add_child(cat)
	var face := MeshKit.new()
	Plumage.oval(face, coat, Vector3.ZERO, Vector3(0.104, 0.091, 0.098))
	for s: float in [-1, 1]:
		Plumage.shaft(face, stripe, Vector3(0.059 * s, 0.046, 0.007), Vector3(0.087 * s, 0.148, 0.017), 0.048, 0.002)
		Plumage.oval(face, Color("c5dc68"), Vector3(0.042 * s, 0.013, -0.086), Vector3(0.021, 0.016, 0.01))
		Plumage.oval(face, Plumage.INK, Vector3(0.042 * s, 0.013, -0.094), Vector3(0.007, 0.014, 0.005))
		Plumage.oval(face, Plumage.CREAM, Vector3(0.02 * s, -0.031, -0.086), Vector3(0.03, 0.026, 0.03))
	Plumage.oval(face, stripe, Vector3(0, -0.015, -0.116), Vector3(0.014, 0.009, 0.009))
	var head := _detail(face, "Head")
	head.position = Vector3(0, 0.373, -0.11)
	cat.add_child(head)
	_heads.append(head)
	var fur := MeshKit.new()
	var prev := Vector3.ZERO
	for i in 6:
		var a := (i + 1) * 0.44
		var point := Vector3(0.15 * (1 - cos(a)), 0.03 * sin(a), 0.104 * sin(a))
		Plumage.shaft(fur, stripe if i % 2 else coat, prev, point, 0.027, 0.024)
		prev = point
	var tail := _detail(fur, "Tail")
	tail.position = Vector3(0, 0.055, 0.125)
	cat.add_child(tail)
	_tails.append(tail)


static func pergolas(street: Node3D, yards: Array[Transform3D]) -> void:
	var wood := MeshKit.new()
	var vine := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 36728
	for xf: Transform3D in yards:
		wood.xform = xf
		vine.xform = xf
		for side: float in [-1, 1]:
			var x := 1.21 * side
			for z: float in [-0.52, -2.95]:
				wood.solid_box("wood", Vector3(x, 1.29, z), Vector3(0.104, 2.58, 0.104))
				vine.box("limestone", Vector3(x, 0.14, z), Vector3(0.19, 0.28, 0.19))
				Props.beam_chain(vine, "wood", [Vector3(x, 2.08, z), Vector3(x-side*0.43, 2.56, z)], 0.079)
				var trunk := []
				for j in 10:
					trunk.append(Vector3(x+0.086 * cos(j * 1.6), j * 0.304, z+0.083 * sin(j * 1.6)))
				Props.beam_chain(vine, "bark", trunk, 0.045)
			wood.box("wood", Vector3(x, 2.57, -1.73), Vector3(0.14, 0.126, 2.89), [])
		for i in 7:
			var z := -0.46 - 0.424 * i
			wood.box("wood", Vector3(0, 2.68, z), Vector3(2.94, 0.106, 0.086), [])
			var branch := []
			for j in 11:
				var p := Vector3((j - 5) * 0.265, 2.71 - 0.18 * sin(j * 0.88 + i), z+rng.randf_range(-0.15, 0.15))
				branch.append(p)
				vine.color = Color(0.65, 0.78, 0.46).lerp(Color.WHITE, rng.randf())
				vine.blob("leaves_static", p, Vector3(0.255, 0.103, 0.262), 0.32, rng)
				if j in [1, 9] and i % 2 == 0:
					vine.color = Color.WHITE
					Props.beam_chain(vine, "bark", [p, p-Vector3.UP*0.21], 0.017)
					for n in 10:
						var r := 0.062 * (1.0 - n / 11.0)
						var grape := p + Vector3(r*cos(n*2.4), -0.195-n*0.021, r*sin(n*2.4))
						vine.color = Color(0.24, 0.095, 0.27).lerp(Color(0.41, 0.26, 0.56), rng.randf())
						vine.blob("hen_white", grape, Vector3.ONE*0.045, 0.1, rng)
			vine.color = Color.WHITE
			Props.beam_chain(vine, "bark", branch, 0.025)
	street.add_child(wood.build("Pergolas"))
	street.add_child(_detail(vine, "Grapevines"))
