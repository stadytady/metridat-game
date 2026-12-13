class_name DigSite
extends Node3D
## The excavation in our own day, where the walk begins: a square opened in a
## slope of dry steppe above the strait, strung out in metre squares, a sun
## awning over it on poles, the spoil heap with a barrow and buckets, and the
## expedition's camp a little way off - two tents, a table of finds trays.
## A world of its own (Expedition puts it in its own SubViewport), so nothing
## here is in the city's Topo: its ground is DigSite.ground() and only that.
## The excavation is modern and the people in it are the game's invention.

## The square: centre, half-size and depth. Cells of the ground mesh are CELL
## metres and the square's edges lie on them, so the hole is whole cells.
const CELL := 2.0
const PIT_HALF := 2.0
const PIT_DEPTH := 1.1
## The ground is level this far round the square, then rises into low swells.
const FLAT_R := 12.0
## Fine cells out to REACH; beyond, coarse ones (FAR_CELL) out to FAR, laid
## under the fine ones where they overlap so no crack shows between the two.
const REACH := 40.0
const FAR := 170.0
const FAR_CELL := 8.0
const FAR_SINK := 0.12
## Where the player can walk: the expedition's own patch of steppe.
const BOUND := 34.0
## Steps cut down into the square at its south-west corner (+z), 3 of them.
const STEPS := 3
const STEP_W := 1.0
## Where the mirror lies: on the floor of the square by its north wall.
const MIRROR := Vector3(0.7, -PIT_DEPTH, -1.25)
## The spoil heap east of the square, the camp to the west.
const HEAP := Vector3(6.0, 0.0, 0.5)
const HEAP_R := 2.2
const HEAP_H := 1.1
const Gear := preload("res://scripts/world/dig/field_kit.gd")
const Camp := preload("res://scripts/world/dig/camp_kit.gd")
const BARROW := Vector2(3.63, -0.84)
const SIEVE := Vector2(4.14, -2.95)
const LEVEL := Vector2(-2.95, -0.77)
const CASE := Vector2(0.61, 2.73)
## The tents: centre, yaw (deg; the door looks along +x turned by yaw), and
## whether it is the player's own.
const TENTS := [[Vector3(-13.0, 0.0, 5.5), 0.0, true], [Vector3(-14.5, 0.0, -2.5), 12.0, false]]
const TENT_SIZE := Vector3(2.4, 1.5, 2.0)  # length along the ridge, height, width
const TABLE := Vector3(-9.0, 0.0, 1.5)
## The tents' slopes in the wind: cells along the ridge and down the
## slope, the most a slope's middle swells out (m), the step (15 a second,
## like the figures) and how strong the wind is (Expedition sets it: a breeze
## by day, more in the morning after).
const CANVAS_U := 6
const CANVAS_V := 4
const BILLOW := 0.09
const BILLOW_FPS := 15.0
## Where the day starts (by the square, looking into it) and where the evening
## does (before the tent's door).
const START := Vector3(-1.65, 0.0, 3.32)
const EVENING := Vector3(-10.4, 0.0, 5.5)


## The height of the ground. Level round the square and the camp, then low
## swells of steppe that hide the far edge of the patch.
static func ground(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var k := smoothstep(FLAT_R, FLAT_R + 22.0, r)
	# Level just the camp and its pegs, preserving the surrounding hills.
	k *= smoothstep(0.0, 4.0, maxf(absf(x + 14.0) - 4.0, absf(z - 2.0) - 8.0))
	return k * (0.04 * (r - FLAT_R) + 0.8 * sin(x * 0.11 + 0.6) * cos(z * 0.09 - 0.3))


## How far the canvas at (u along the ridge, v from the ridge down to the
## hem, both 0..1) stands out from its slope at second t, `wind` 0..1: tied at
## the ridge, the hem and the poles, so nothing there moves; the middle swells
## and falls back in slow gusts with a quicker shiver over them.
static func billow(u: float, v: float, t: float, wind: float) -> float:
	t = floorf(t * BILLOW_FPS) / BILLOW_FPS
	var tied := sin(PI * clampf(u, 0.0, 1.0)) * sin(PI * clampf(v, 0.0, 1.0))
	var gust := 0.55 + 0.45 * sin(t * 1.1 + u * 1.7)
	var shiver := 0.75 + 0.25 * sin(t * 6.3 + u * 5.0 + v * 3.0)
	return BILLOW * wind * tied * gust * shiver


## Whether (x, z) is inside the open square.
static func in_pit(x: float, z: float) -> bool:
	return absf(x) < PIT_HALF and absf(z) < PIT_HALF


## Top of the i-th step (0 the highest) and its centre: a stair against the
## square's south wall, at its west end, going down northwards.
static func step(i: int) -> Array:
	var depth := PIT_DEPTH / float(STEPS + 1)
	var top := -depth * float(i + 1)
	var run := 0.45
	var z := PIT_HALF - run * (float(i) + 0.5)
	return [top, Vector3(-PIT_HALF + STEP_W / 2.0, (top - PIT_DEPTH) / 2.0, z), Vector3(STEP_W, top + PIT_DEPTH, run)]


## The tent's door, in the world: a metre in front of the opening.
static func tent_door(i: int) -> Vector3:
	var t: Array = TENTS[i]
	var yaw := deg_to_rad(float(t[1]))
	var out := Vector3(cos(yaw), 0, -sin(yaw))
	var p: Vector3 = (t[0] as Vector3) + out * (TENT_SIZE.x / 2.0 + 0.9)
	return Vector3(p.x, ground(p.x, p.z), p.z)


## The player's own tent.
static func own_tent() -> int:
	for i in TENTS.size():
		if TENTS[i][2]:
			return i
	return 0


const Soil := preload("res://scripts/world/dig/soil.gd")
var mirror: Node3D
var chief: Npc
var blocks: Array[Node3D] = []
var brush_tool: Node3D
var loose := MeshInstance3D.new()
var crew := Node3D.new()
## The lantern hung at the tent's door, lit for the evening (`evening()`).
var lantern: Node3D
## The finale watches the player's roof from inside.
var canvas: MeshInstance3D
var roofs: Array[MeshInstance3D] = []
var shade := MeshInstance3D.new()
var wind := 0.6
var _t := 0.0
var _step := -1


func _ready() -> void:
	add_child(crew)
	_ground()
	_pit()
	_awning()
	_heap()
	_camp()
	_bounds()
	_lantern()


## A camping lantern on a peg by the player's tent door: dark by day, lit at dusk.
func _lantern() -> void:
	var door := tent_door(own_tent())
	var t: Array = TENTS[own_tent()]
	var yaw := deg_to_rad(float(t[1]))
	var side := Vector3(sin(yaw), 0, cos(yaw))
	var at := door + side * 0.69 - Vector3.RIGHT * 0.65
	at.y = ground(at.x, at.z)
	var kit := MeshKit.new()
	kit.box("wood", at + Vector3(0, 0.6, 0), Vector3(0.04, 1.2, 0.04), [])
	kit.box("wood", at + Vector3(0, 1.18, -0.07), Vector3(0.03, 0.03, 0.2), [])
	add_child(kit.build("LanternPeg", &"dirt"))
	lantern = Node3D.new()
	lantern.name = "Lantern"
	lantern.position = at + Vector3(0, 0.98, -0.14)
	var lk := MeshKit.new()
	Props.beam_chain(lk, "dark", [Vector3(0,0.12,-0.05), Vector3(0,0.2,0), Vector3(0,0.12,0.05)], 0.012)
	for s: float in [-1.0, 1.0]:
		lk.box("lead", Vector3(0,0.03,0.055*s), Vector3(0.014,0.19,0.014), [])
	lk.box("lead", Vector3(0, 0.13, 0), Vector3(0.12, 0.03, 0.12), [])
	lk.box("flame", Vector3(0, 0.03, 0), Vector3(0.08, 0.16, 0.08), [])
	lk.box("lead", Vector3(0, -0.06, 0), Vector3(0.12, 0.03, 0.12), [])
	var glass := MeshInstance3D.new()
	glass.mesh = lk.commit()
	lantern.add_child(glass)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color("#ffc27a")
	light.omni_range = 6.0
	light.shadow_enabled = false
	light.set_script(preload("res://scripts/world/flicker.gd"))
	light.set("base_energy", 1.6)
	light.set("amount", 0.15)
	lantern.add_child(light)
	lantern.visible = false
	add_child(lantern)


## The camp at dusk: the lantern lit.
func evening() -> void:
	lantern.visible = true
	# The evening toast places the cleaned mirror in the middle finds tray.
	mirror.position = TABLE + Vector3(-0.125, ground(TABLE.x, TABLE.z) + 0.816, 0.05)
	mirror.rotation.y = PI / 2
	crew.queue_free()


func start_work(strokes: int) -> void:
	clear_soil(0, strokes)
	mirror.hide()
	loose.hide()
	for side: float in [1.0, -1.0]:
		var k := MeshKit.new()
		var h := 0.17 + side * 0.023
		k.frustum("dig_cut", Vector3.ZERO, Vector2(0.45, 0.9), Vector2(0.43, 0.86), h)
		for i in 3:
			for j in 6:
				var lift := 0.02 + posmod(hash(Vector2i(i, j)), 5) * 0.012
				k.box("dig_loose", Vector3((i - 1) * 0.14, h + lift / 2, (j - 2.5) * 0.14),
						Vector3(0.14, lift, 0.14), ["bottom"])
		var block := k.build("Earth")
		block.position = MIRROR + Vector3(side * 0.225, 0, 0)
		add_child(block)
		blocks.append(block)
	brush_tool = Gear.soft_brush()
	brush_tool.transform = placement(CASE, -22) * Gear.BRUSH_SLOT
	add_child(brush_tool)
	var digger := _worker("Excavator", Vector3(1.43, -PIT_DEPTH, 0.37), 95, "brush", "chiton_blue")
	var brush := MeshKit.new()
	brush.box("wood", Vector3(0, -0.37, 0), Vector3(0.026, 0.32, 0.026), [])
	brush.box("lead", Vector3(0, -0.52, 0), Vector3(0.081, 0.045, 0.025), [])
	brush.box("basket", Vector3(0, -0.57, 0), Vector3(0.086, 0.065, 0.03), [])
	digger.joints.r_elbow.add_child(brush.build("Brush"))
	chief = _worker("Chief", Vector3(-0.2, 0, -2.94), 157, "record", "chiton_ochre")
	chief.name_key = "NPC_DIG_CHIEF_NAME"
	var pad := MeshKit.new()
	pad.box("belt", Vector3(0.12, -0.3, 0), Vector3(0.31, 0.22, 0.018), [])
	pad.box("fleece", Vector3(0.12, -0.3, -0.014), Vector3(0.28, 0.2, 0.012), [])
	chief.joints.l_elbow.add_child(pad.build("Notebook"))
	var pencil := MeshKit.new()
	pencil.box("wood", Vector3(0, -0.29, 0), Vector3(0.014, 0.014, 0.17), [])
	chief.joints.r_elbow.add_child(pencil.build("Pencil"))
	_worker("Cataloguer", TABLE + Vector3(0.7, 0, 0.85), 0, "potter", "chiton_red")


func _worker(id: String, at: Vector3, yaw: float, pose: String, shirt: String) -> Npc:
	var person := Npc.new()
	person.name = id
	person.npc_id = "dig_" + id.to_lower()
	person.pose = pose
	person.position = at + Vector3.UP * ground(at.x, at.z)
	person.rotation_degrees.y = yaw
	person.talkable = false
	person.solid = false
	person.look = {"cloth": shirt, "trousers": "chiton_dark", "skirt": "none", "sleeves": true,
			"hat": "petasos" if pose == "record" else "", "woman": pose == "potter", "beard": 1 if pose != "potter" else 0}
	crew.add_child(person)
	return person


func clear_soil(stroke: int, total: int) -> void:
	loose.mesh = Soil.patch(stroke, total)


## Signed distance to the trampled areas around the trench and tents.
static func trail_x(z: float) -> float:
	return -6.8 + 1.65 * sin((z - 4.0) * 0.26) - 0.14 * (z - 4.0)


static func clearing(p: Vector2) -> float:
	var edge := minf(p.length() - 6.5, p.distance_to(Vector2(TABLE.x, TABLE.z)) - 6.0)
	for tent: Array in TENTS:
		var centre: Vector3 = tent[0]
		edge = minf(edge, p.distance_to(Vector2(centre.x, centre.z)) - 2.85)
	if p.y > 3.0:
		edge = minf(edge, absf(p.x - trail_x(p.y)) - 1.08 - 0.13 * sin(p.y * 1.6))
	return edge


## Match the straight edges of adjacent coarse triangles on the rolling hills.
static func _verge_vertex(x: float, z: float, i: int, j: int) -> Vector3:
	var u := i / 10.0
	var v := j / 10.0
	var px := x + CELL * u
	var pz := z + CELL * v
	var y := ground(px, pz)
	if i == 0 or i == 10:
		y = lerpf(ground(px, z), ground(px, z + CELL), v)
	elif j == 0 or j == 10:
		y = lerpf(ground(x, pz), ground(x + CELL, pz), u)
	return Vector3(px, y, pz)


## Break up the two-metre grid only along the transition to the grass.
func _verge(kit: MeshKit, tufts: MeshKit, x: float, z: float, rng: RandomNumberGenerator) -> void:
	var w := CELL / 10.0
	for i in 10:
		for j in 10:
			var u := x + w * i
			var v := z + w * j
			var p := Vector2(u + w / 2, v + w / 2)
			var edge := clearing(p) + 0.28 * sin(p.x * 4 + p.y) + rng.randf_range(-0.38, 0.38)
			var fade := smoothstep(-1.45, 0.8, edge)
			kit.color = Color.WHITE.lerp(Color("#807657"), fade) if edge < 0 else Color.WHITE
			kit.quad("dig_dust" if edge < 0 else "steppe",
					_verge_vertex(x, z, i, j + 1), _verge_vertex(x, z, i + 1, j + 1),
					_verge_vertex(x, z, i + 1, j), _verge_vertex(x, z, i, j))
			if absf(edge) < 0.8 and rng.randf() < 0.15:
				Props.tuft(tufts, Vector3(p.x, ground(p.x, p.y), p.y), 0.08 + fade * 0.23,
						rng.randf() * TAU, 0.87, "steppe_sway")
	kit.color = Color.WHITE


## Ground cells, all of them but the square's: it is cut out and lined below.
func _ground() -> void:
	var kit := MeshKit.new()
	var tufts := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5700
	var verge_rng := RandomNumberGenerator.new()
	verge_rng.seed = 5724
	var n := int(REACH / CELL)
	for i in range(-n, n):
		for j in range(-n, n):
			var x0 := i * CELL
			var z0 := j * CELL
			var cx := x0 + CELL / 2.0
			var cz := z0 + CELL / 2.0
			if in_pit(cx, cz):
				continue
			var a := Vector3(x0, ground(x0, z0 + CELL), z0 + CELL)
			var b := Vector3(x0 + CELL, ground(x0 + CELL, z0 + CELL), z0 + CELL)
			var c := Vector3(x0 + CELL, ground(x0 + CELL, z0), z0)
			var d := Vector3(x0, ground(x0, z0), z0)
			# trodden earth round the square and the camp, steppe beyond
			var distance := clearing(Vector2(cx, cz))
			var bare := distance < 0
			if (cz > 4 and absf(cx - trail_x(cz)) < 3.5) or (absf(distance) < 2.0 and (Vector2(cx, cz).length() < FLAT_R - CELL or
					(cx >= -17 and cx <= -11 and absf(cz - 2) <= 7))):
				_verge(kit, tufts, x0, z0, verge_rng)
			else:
				kit.quad("dig_dust" if bare else "steppe", a, b, c, d)
			if not bare and Vector2(cx, cz).length() < 44.0:
				for t in 3:
					var p := Vector3(cx + rng.randf_range(-0.95, 0.95), 0, cz + rng.randf_range(-0.95, 0.95))
					p.y = ground(p.x, p.z)
					if p.z > 3 and absf(p.x - trail_x(p.z)) < 1.2:
						continue
					Props.tuft(tufts, p, rng.randf_range(0.55, 0.93), rng.randf() * TAU, rng.randf_range(0.75, 1.0), "steppe_sway")
	_wildflowers(tufts)
	# the far steppe, coarse, under the fine ground where the two overlap
	var m := int(FAR / FAR_CELL)
	var inner := int((REACH - FAR_CELL) / FAR_CELL)
	for i in range(-m, m):
		for j in range(-m, m):
			if i >= -inner and i < inner and j >= -inner and j < inner:
				continue
			var x0 := i * FAR_CELL
			var z0 := j * FAR_CELL
			var f := func(x: float, z: float) -> Vector3: return Vector3(x, ground(x, z) - FAR_SINK, z)
			kit.quad("steppe", f.call(x0, z0 + FAR_CELL), f.call(x0 + FAR_CELL, z0 + FAR_CELL), f.call(x0 + FAR_CELL, z0), f.call(x0, z0))
	var mesh := kit.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	add_child(mi)
	var body := District.trimesh_body(mesh, &"dirt")
	body.name = "GroundBody"
	add_child(body)
	var grass := MeshInstance3D.new()
	grass.name = "Grass"
	grass.mesh = tufts.commit()
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grass)


static func _wildflowers(kit: MeshKit) -> void:
	var kinds := ["sage", "bedstraw", "dropwort"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5725
	for i in 145:
		var x := rng.randf_range(-24, 21)
		var z := rng.randf_range(-21, 26)
		if i < 16:
			z = 8.5 + i * 1.36
			x = trail_x(z) + (2.65 if i % 2 else -2.65)
		if clearing(Vector2(x, z)) < 1.3 or Vector2(x, z).distance_to(Vector2(HEAP.x, HEAP.z)) < HEAP_R + 1.5:
			continue
		Flora.flowers(kit, Vector3(x, ground(x, z), z), kinds[i % 3], rng.randf_range(1.15, 1.55), rng, ground)


## The square: four walls of cut earth, a floor, steps down, the string grid
## on its pegs, and the mirror's rim just showing in the floor.
func _pit() -> void:
	var kit := MeshKit.new()
	var h := PIT_HALF
	var lo := -PIT_DEPTH
	# walls face inwards (counter-clockwise seen from inside the square)
	kit.quad("dig_cut", Vector3(-h, lo, h), Vector3(-h, lo, -h), Vector3(-h, 0, -h), Vector3(-h, 0, h))
	kit.quad("dig_cut", Vector3(h, lo, -h), Vector3(h, lo, h), Vector3(h, 0, h), Vector3(h, 0, -h))
	kit.quad("dig_cut", Vector3(-h, lo, -h), Vector3(h, lo, -h), Vector3(h, 0, -h), Vector3(-h, 0, -h))
	kit.quad("dig_cut", Vector3(h, lo, h), Vector3(-h, lo, h), Vector3(-h, 0, h), Vector3(h, 0, h))
	kit.quad("dig_floor", Vector3(-h, lo, h), Vector3(h, lo, h), Vector3(h, lo, -h), Vector3(-h, lo, -h))
	var mesh := kit.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Square"
	mi.mesh = mesh
	add_child(mi)
	var body := District.trimesh_body(mesh, &"dirt")
	body.name = "SquareBody"
	add_child(body)
	var layers := MeshInstance3D.new()
	layers.name = "Strata"
	layers.mesh = Soil.section(h, PIT_DEPTH)
	add_child(layers)
	loose.name = "LooseSoil"
	loose.position = MIRROR
	add_child(loose)
	# steps and the grid: boxes, the steps with colliders
	var s := MeshKit.new()
	# A half-metre photographic scale beside the find, in alternating 5 cm strips.
	for i in 10:
		s.box("fleece" if i % 2 == 0 else "dark", MIRROR + Vector3(-0.49, 0.006, -0.225 + i * 0.05),
				Vector3(0.055, 0.012, 0.05))
	# Sherds in the adjacent square, under the excavator's brush.
	for i in 5:
		s.xform = Transform3D(Basis(Vector3.UP, i * 1.7), Vector3(0.8 + 0.12 * sin(i * 3.7), lo, 0.44 + i * 0.07))
		s.box("clay", Vector3.ZERO, Vector3(0.08, 0.036, 0.055))
	s.xform = Transform3D.IDENTITY
	for i in STEPS:
		var st := step(i)
		s.solid_box("dig_dust", st[1], st[2], ["bottom"])
	# pegs every metre round the rim and the strings between them, a hand over the ground
	var peg_y := 0.18
	for k in range(-2, 3):
		for p: Vector2 in [Vector2(k, -h), Vector2(k, h), Vector2(-h, k), Vector2(h, k)]:
			s.box("wood", Vector3(p.x, peg_y / 2.0, p.y), Vector3(0.04, peg_y + 0.04, 0.04), [])
	for z: float in [-h, h]:
		s.box("fleece", Vector3(0, peg_y, z), Vector3(h * 2.0, 0.008, 0.008), [])
	for x: float in [-h, h]:
		s.box("fleece", Vector3(x, peg_y, 0), Vector3(0.008, 0.008, h * 2.0), [])
	# the metre lines strung across the open square
	for k in range(-1, 2):
		s.box("fleece", Vector3(k, peg_y, 0), Vector3(0.006, 0.006, h * 2.0), [])
		s.box("fleece", Vector3(0, peg_y, k), Vector3(h * 2.0, 0.006, 0.006), [])
	# a board on the rim with the brush, the trowel and a labelled finds bag
	s.box("wood", Vector3(-1.0, 0.03, -h - 0.45), Vector3(1.1, 0.04, 0.35), [])
	s.box("wood", Vector3(-1.3, 0.06, -h - 0.42), Vector3(0.05, 0.03, 0.22), [])
	s.box("lead", Vector3(-1.05, 0.06, -h - 0.48), Vector3(0.09, 0.01, 0.16), [])
	s.box("fleece", Vector3(-0.7, 0.08, -h - 0.45), Vector3(0.16, 0.1, 0.12), [])
	var props := s.build("SquareProps", &"dirt")
	add_child(props)
	# the mirror, sunk in the floor with only its rim showing until it is cleared
	var mk := MeshKit.new()
	Props.mirror(mk)
	mirror = MeshInstance3D.new()
	mirror.name = "Mirror"
	(mirror as MeshInstance3D).mesh = mk.commit()
	mirror.position = MIRROR + Vector3(0, -0.018, 0)
	mirror.rotation.y = deg_to_rad(-30.0)
	add_child(mirror)


const SHADE_R := PIT_HALF + 0.6
const SHADE_H := 2.67


func _awning() -> void:
	var kit := MeshKit.new()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var foot := Vector3(sx * SHADE_R, 0, sz * SHADE_R)
			foot.y = ground(foot.x, foot.z)
			var tip := foot + Vector3.UP * SHADE_H
			kit.solid_box("wood", foot.lerp(tip, 0.5), Vector3(0.102, SHADE_H, 0.102), ["bottom"])
			kit.box("lead", foot + Vector3.UP * 0.13, Vector3(0.119, 0.26, 0.119), [])
			kit.box("wood", tip + Vector3.UP * 0.055, Vector3(0.085, 0.14, 0.085), [])
			var stake := foot + Vector3(sx * 0.67, 0, sz * 1.36)
			stake.y = ground(stake.x, stake.z)
			var head := stake + Vector3(sx * 0.06, 0.36, sz * 0.1)
			Props.beam_chain(kit, "wood", [stake - Vector3.UP * 0.04, head], 0.088)
			var knot := stake.lerp(head, 0.74)
			Props.beam_chain(kit, "fleece", [knot, tip], 0.024)
			Props.beam_chain(kit, "belt", [knot.lerp(tip, 0.23), knot.lerp(tip, 0.29)], 0.054)
			for end: Vector3 in [tip, knot]:
				kit.box("belt", end, Vector3(0.14, 0.105, 0.14), [])
				kit.box("fleece", end, Vector3(0.146, 0.028, 0.146), [])
	add_child(kit.build("Awning", &"stone"))
	shade.name = "Sunshade"
	add_child(shade)


static func shade_point(u: float, v: float, t: float, w: float) -> Vector3:
	var x := sin(PI * u)
	var z := sin(PI * v)
	var sag := 0.21 * (x + z)
	var wave := w * (0.055 * (x + z) * sin(3.1 * t + u * 7.0 + v * 3.0) + billow(u, v, t, 1.0))
	wave += 0.043 * (x + z) * sin(PI * (7 * u + 2 * v) + w * sin(t * 3.5 + u * 6))
	return Vector3((2 * u - 1) * (SHADE_R - z * 0.17), SHADE_H - sag + wave, (2 * v - 1) * (SHADE_R - x * 0.17))


static func shade_mesh(t: float, w: float) -> ArrayMesh:
	var kit := MeshKit.new()
	const N := 10
	var points := PackedVector3Array()
	for i in N + 1:
		for j in N + 1:
			points.append(shade_point(float(i) / N, float(j) / N, t, w))
	for i in N:
		for j in N:
			var idx := i * (N + 1) + j
			var a := points[idx]
			var b := points[idx + 1]
			var c := points[idx + N + 2]
			var d := points[idx + N + 1]
			var uv := PackedVector2Array([Vector2(i,j), Vector2(i,j+1), Vector2(i+1,j+1), Vector2(i+1,j)])
			for k in 4:
				uv[k] *= 0.32
			kit.color = Color("#e8cca2") if i % 3 == 0 else Color("#fff1d2")
			kit.quad("chiton", a, b, c, d, uv)
			uv.reverse()
			kit.quad("chiton", d, c, b, a, uv)
			if i == 0 or i == N - 1:
				_hem(kit, a if i == 0 else d, b if i == 0 else c, Vector3.RIGHT, t, w)
			if j == 0 or j == N - 1:
				_hem(kit, a if j == 0 else b, d if j == 0 else c, Vector3.BACK, t, w)
	return kit.commit()


## A loose skirt beneath the tensioned cloth. Each fold shares its ends with the next.
static func _hem(kit: MeshKit, a: Vector3, b: Vector3, axis: Vector3, t: float, w: float) -> void:
	var prev := a
	var last := a
	for i in 5:
		var p := a.lerp(b, i / 4.0)
		var along := p.z if axis.x != 0 else p.x
		var free := clampf((SHADE_R - absf(along)) * 1.8, 0, 1)
		var phase := along * 7.2 + p.x * 2.0
		var flap := sin(t * 4.3 + along * 3.0) * w
		var fold := sin(phase + flap) * 0.056 + 0.09 * flap
		var bottom := p + free * (axis * fold - Vector3.UP * (0.24 + 0.046 * cos(phase) - 0.042 * flap))
		if i > 0:
			kit.color = Color("#dcb789")
			var uv := PackedVector2Array([Vector2(0,0), Vector2(0.12,0), Vector2(0.12,0.22), Vector2(0,0.22)])
			kit.quad("chiton", prev, p, bottom, last, uv)
			uv.reverse()
			kit.quad("chiton", last, bottom, p, prev, uv)
		prev = p
		last = bottom


static func placement(p: Vector2, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(p.x, ground(p.x, p.y), p.y))


## The spoil heap, a barrow and buckets, a shovel stuck in the earth.
func _heap() -> void:
	var kit := MeshKit.new()
	var base := Vector3(HEAP.x, ground(HEAP.x, HEAP.z), HEAP.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5723
	for x in range(-10, 11):
		for z in range(-8, 9):
			var radius := Vector2(x / 10.0, z / 8.0).length()
			var height := HEAP_H * (1.0 - pow(radius, 1.4)) + rng.randf_range(-0.09, 0.09)
			if height < 0.035:
				continue
			kit.color = Color(Color("#fff3e4") * rng.randf_range(0.8, 1.06), 1.0)
			kit.frustum("dig_loose", base + Vector3(x * 0.21, 0, z * 0.21), Vector2(0.34, 0.34),
					Vector2(0.16, 0.16), snappedf(height, 0.035), ["bottom"])
	kit.color = Color.WHITE
	kit.add_collider(base + Vector3(0, HEAP_H * 0.35, 0), Vector3(HEAP_R * 1.5, HEAP_H * 0.7, HEAP_R * 1.1))
	kit.xform = Props.align_y(base + Vector3(-0.3, 0.8, 0.2), base + Vector3(-0.55, 2, 0.45))
	kit.box("wood", Vector3(0, 0.55, 0), Vector3(0.04, 1.1, 0.04), [])
	kit.box("lead", Vector3(0, 0.13, 0), Vector3(0.22, 0.32, 0.025), [])
	for side: float in [-1.0, 1.0]:
		Props.beam_chain(kit, "dark", [Vector3(0, 1.04, 0), Vector3(side * 0.09, 1.19, 0)], 0.027)
	kit.box("dark", Vector3(0, 1.19, 0), Vector3(0.2, 0.035, 0.035), [])
	kit.xform = placement(BARROW, -29)
	Gear.barrow(kit)
	kit.xform = placement(SIEVE, -15)
	Gear.sieve(kit)
	kit.xform = placement(LEVEL, 20)
	Gear.level(kit)
	kit.xform = placement(CASE, -22)
	Gear.case_with_tools(kit)
	kit.xform = placement(Vector2(2.94, 1.34), 37)
	Gear.pail(kit, true)
	kit.xform = placement(Vector2(3.38, 1.63), -15)
	Gear.pail(kit, false)
	kit.xform = placement(Vector2(1.34, 2.54), 25)
	Gear.pail(kit, false)
	add_child(kit.build("Heap", &"dirt"))


## The camp: two canvas tents, the long table with finds trays and two
## folding chairs, a water barrel.
func _camp() -> void:
	var kit := MeshKit.new()
	for i in TENTS.size():
		var t: Array = TENTS[i]
		var c: Vector3 = t[0]
		c.y = ground(c.x, c.z)
		kit.xform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(t[1]))), c)
		_tent(kit, "chiton_blue" if t[2] else "chiton_red", t[2])
		var roof := MeshInstance3D.new()
		roof.name = "Canvas" if t[2] else "Canvas%d" % i
		roof.transform = kit.xform
		roofs.append(roof)
		add_child(roof)
		if t[2]:
			canvas = roof
	kit.xform = placement(Vector2(-11.44, 4.26), -12)
	Camp.tea(kit)
	kit.xform = placement(Vector2(-11.32, 6.72), 75)
	Camp.water(kit)
	kit.xform = placement(Vector2(-12.72, -3.88), 17)
	Camp.chest(kit, Vector3.ZERO)
	kit.xform = placement(Vector2(-12.4, -1.93), 55)
	Camp.water(kit)
	kit.xform = Transform3D.IDENTITY
	var line_start := Vector3(-14.55, 1.65, 3.42)
	var line_end := Vector3(-14.55, 1.65, -0.5)
	for post: Vector3 in [line_start, line_end]:
		kit.box("wood", post * Vector3(1, 0.5, 1), Vector3(0.048, 1.65, 0.048), [])
	var previous := line_start
	for i in range(1, 13):
		var u := i / 12.0
		var point := line_start.lerp(line_end, u) - Vector3.UP * 0.19 * sin(PI * u)
		Props.beam_chain(kit, "fleece", [previous, point], 0.012)
		if i in [3, 5, 6, 9]:
			var drop := 0.53 if i == 3 else (0.73 if i == 9 else 0.88)
			var fall := Vector3(0.06, -drop, 0)
			var mat := "chiton_blue" if i == 3 else ("chiton_red" if i == 9 else "fleece")
			kit.quad(mat, previous, point, point + fall, previous + fall)
			kit.quad(mat, previous + fall, point + fall, point, previous)
			for fraction: float in [0.09, 0.91]:
				kit.box("wood", previous.lerp(point, fraction), Vector3(0.032, 0.086, 0.024), [])
		previous = point
	_canvas_build()
	var tb := Vector3(TABLE.x, ground(TABLE.x, TABLE.z), TABLE.z)
	kit.box("wood", tb + Vector3(0, 0.74, 0), Vector3(2.2, 0.05, 0.8), [])
	for lx: float in [-1.0, 1.0]:
		for lz: float in [-0.34, 0.34]:
			kit.box("lead", tb + Vector3(lx, 0.36, lz), Vector3(0.04, 0.72, 0.04), [])
	kit.add_collider(tb + Vector3(0, 0.38, 0), Vector3(2.2, 0.76, 0.8))
	# the finds trays: shallow, with sherds sorted in rows
	for k in 3:
		var p := tb + Vector3(-0.65 + k * 0.62, 0.79, 0.05)
		kit.box("wood", p, Vector3(0.5, 0.05, 0.36), ["bottom"])
		if k == 1:
			continue
		for s in 4:
			kit.box("clay", p + Vector3(-0.15 + s * 0.1, 0.03, -0.06 + (s % 2) * 0.1), Vector3(0.06, 0.012, 0.05), [])
	for cx: float in [-0.7, 0.7]:
		Camp.chair(kit, tb + Vector3(cx, 0, 0.85))
	var barrel := tb + Vector3(1.8, 0, -0.9)
	kit.lathe("lead", PackedVector2Array([Vector2(0.28, 0.0), Vector2(0.3, 0.45), Vector2(0.28, 0.9)]), 8,
			barrel, 1.0, true, "dark", true)
	kit.add_collider(barrel + Vector3(0, 0.45, 0), Vector3(0.6, 0.9, 0.6))
	add_child(kit.build("Camp", &"dirt"))


## An A-frame tent in the kit's frame: the ridge along x, the door at +x.
func _tent(kit: MeshKit, cloth: String, own: bool) -> void:
	var l := TENT_SIZE.x / 2.0
	var h := TENT_SIZE.y
	var w := TENT_SIZE.z / 2.0
	# the back wall closed, the door's flaps tied back
	kit.tri(cloth, Vector3(-l, 0, w), Vector3(-l, h, 0), Vector3(-l, 0, -w), Vector2(1, 1), Vector2(0.5, 0), Vector2(0, 1))
	kit.tri(cloth, Vector3(-l, 0, -w), Vector3(-l, h, 0), Vector3(-l, 0, w), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))
	Camp.frame(kit, Vector3(l, h, w), cloth)
	kit.box("dark", Vector3(0, 0.01, 0), Vector3(l * 2.0, 0.02, w * 2.0), ["bottom"])
	if own:
		Camp.bedding(kit)
	else:
		Camp.supplies(kit)
	# the slopes stop a walker; the door is open
	kit.add_collider(Vector3(-0.2, h / 2.0, w * 0.8), Vector3(l * 2.0, h, 0.2))
	kit.add_collider(Vector3(-0.2, h / 2.0, -w * 0.8), Vector3(l * 2.0, h, 0.2))
	kit.add_collider(Vector3(-l, h / 2.0, 0), Vector3(0.1, h, w * 2.0))


## Gusts reach the two tents at different times.
func _canvas_build() -> void:
	shade.mesh = shade_mesh(_t, wind)
	for i in roofs.size():
		roofs[i].mesh = canvas_mesh(_t + i * 1.2, wind, roofs[i] == canvas)


## The two slopes at second t in the tent's own frame (ridge along x, door at +x).
static func canvas_mesh(t: float, w: float, own := true) -> ArrayMesh:
	var kit := MeshKit.new()
	var cloth := "chiton_blue" if own else "chiton_red"
	var fabric := Color("#6787ac") if own else Color.WHITE
	var hem := Color("#405979") if own else Color("#bc8d72")
	var l := TENT_SIZE.x / 2.0
	var h := TENT_SIZE.y
	var hw := TENT_SIZE.z / 2.0
	for s: float in [-1.0, 1.0]:
		var n := Vector3(0, hw, s * h).normalized()
		var at := func(i: int, j: int) -> Vector3:
			var u := float(i) / CANVAS_U
			var v := float(j) / CANVAS_V
			var p := Vector3(lerpf(-l, l, u), lerpf(h, 0.0, v), lerpf(0.0, s * hw, v))
			return p + n * billow(u, v, t + (0.0 if s > 0 else 1.7), w)
		for i in CANVAS_U:
			for j in CANVAS_V:
				var a: Vector3 = at.call(i, j + 1)
				var b: Vector3 = at.call(i + 1, j + 1)
				var c: Vector3 = at.call(i + 1, j)
				var d: Vector3 = at.call(i, j)
				# Anchor the weave to the cloth as the wind moves the vertices.
				var uv := PackedVector2Array([Vector2(i,j+1), Vector2(i+1,j+1), Vector2(i+1,j), Vector2(i,j)])
				for v in 4:
					uv[v] *= 0.42
				kit.color = fabric if j < CANVAS_V - 1 else hem
				kit.quad(cloth, a, b, c, d, uv)
				uv.reverse()
				kit.quad(cloth, d, c, b, a, uv)
				if i == 2 or i == 4:
					Props.beam_chain(kit, "belt", [a, d], 0.013)
	return kit.commit()


func _process(delta: float) -> void:
	_t += delta
	var k := int(floorf(_t * BILLOW_FPS))
	if k != _step and is_visible_in_tree():
		_step = k
		_canvas_build()


## Invisible walls at the edge of the expedition's patch.
func _bounds() -> void:
	var body := StaticBody3D.new()
	body.name = "Bounds"
	for k: Vector3 in [Vector3(BOUND, 0, 0), Vector3(-BOUND, 0, 0), Vector3(0, 0, BOUND), Vector3(0, 0, -BOUND)]:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.0 if k.x != 0 else BOUND * 2.0, 40.0, 1.0 if k.z != 0 else BOUND * 2.0)
		cs.shape = shape
		cs.position = k + Vector3(0, 10, 0)
		body.add_child(cs)
	add_child(body)
