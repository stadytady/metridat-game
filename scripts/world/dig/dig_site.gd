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
## The tents: centre, yaw (deg; the door looks along +x turned by yaw), and
## whether it is the player's own.
const TENTS := [[Vector3(-13.0, 0.0, 5.5), 0.0, true], [Vector3(-14.5, 0.0, -2.5), 12.0, false]]
const TENT_SIZE := Vector3(2.4, 1.5, 2.0)  # length along the ridge, height, width
const TABLE := Vector3(-9.0, 0.0, 1.5)
## The player's tent's slopes in the wind: cells along the ridge and down the
## slope, the most a slope's middle swells out (m), the step (15 a second,
## like the figures) and how strong the wind is (Expedition sets it: a breeze
## by day, more in the morning after).
const CANVAS_U := 6
const CANVAS_V := 4
const BILLOW := 0.09
const BILLOW_FPS := 15.0
## Where the day starts (by the square, looking into it) and where the evening
## does (before the tent's door).
const START := Vector3(-3.6, 0.0, 3.2)
const EVENING := Vector3(-10.4, 0.0, 5.5)


## The height of the ground. Level round the square and the camp, then low
## swells of steppe that hide the far edge of the patch.
static func ground(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var k := smoothstep(FLAT_R, FLAT_R + 22.0, r)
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


var mirror: Node3D
## The lantern hung at the tent's door, lit for the evening (`evening()`).
var lantern: Node3D
## The player's tent's two slopes, rebuilt as the wind moves them.
var canvas: MeshInstance3D
var wind := 0.6
var _t := 0.0
var _step := -1


func _ready() -> void:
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
	var at := door + side * 0.9
	var kit := MeshKit.new()
	kit.box("wood", at + Vector3(0, 0.6, 0), Vector3(0.04, 1.2, 0.04), [])
	kit.box("wood", at + Vector3(0, 1.18, 0.1), Vector3(0.03, 0.03, 0.22), [])
	add_child(kit.build("LanternPeg", &"dirt"))
	lantern = Node3D.new()
	lantern.name = "Lantern"
	lantern.position = at + Vector3(0, 0.98, 0.2)
	var lk := MeshKit.new()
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


## Ground cells, all of them but the square's: it is cut out and lined below.
func _ground() -> void:
	var kit := MeshKit.new()
	var tufts := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5700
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
			var bare := Vector2(cx, cz).length() < 6.5 or Vector2(cx - TABLE.x, cz - TABLE.z).length() < 6.0
			kit.quad("earth" if bare else "steppe", a, b, c, d)
			if not bare and Vector2(cx, cz).length() < 44.0:
				for t in 3:
					var p := Vector3(cx + rng.randf_range(-0.95, 0.95), 0, cz + rng.randf_range(-0.95, 0.95))
					p.y = ground(p.x, p.z)
					Props.tuft(tufts, p, rng.randf_range(0.3, 0.55), rng.randf() * TAU, rng.randf_range(0.75, 1.0), "steppe_sway")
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


## The square: four walls of cut earth, a floor, steps down, the string grid
## on its pegs, and the mirror's rim just showing in the floor.
func _pit() -> void:
	var kit := MeshKit.new()
	var h := PIT_HALF
	var lo := -PIT_DEPTH
	# walls face inwards (counter-clockwise seen from inside the square)
	kit.quad("earth", Vector3(-h, lo, h), Vector3(-h, lo, -h), Vector3(-h, 0, -h), Vector3(-h, 0, h))
	kit.quad("earth", Vector3(h, lo, -h), Vector3(h, lo, h), Vector3(h, 0, h), Vector3(h, 0, -h))
	kit.quad("earth", Vector3(-h, lo, -h), Vector3(h, lo, -h), Vector3(h, 0, -h), Vector3(-h, 0, -h))
	kit.quad("earth", Vector3(h, lo, h), Vector3(-h, lo, h), Vector3(-h, 0, h), Vector3(h, 0, h))
	kit.quad("mud", Vector3(-h, lo, h), Vector3(h, lo, h), Vector3(h, lo, -h), Vector3(-h, lo, -h))
	var mesh := kit.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Square"
	mi.mesh = mesh
	add_child(mi)
	var body := District.trimesh_body(mesh, &"dirt")
	body.name = "SquareBody"
	add_child(body)
	# steps and the grid: boxes, the steps with colliders
	var s := MeshKit.new()
	for i in STEPS:
		var st := step(i)
		s.solid_box("earth", st[1], st[2], ["bottom"])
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


## The sun awning over the square: four poles, a cream cloth, guy lines.
func _awning() -> void:
	var kit := MeshKit.new()
	var r := PIT_HALF + 0.6
	var top := 2.5
	for c: Vector2 in [Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)]:
		kit.solid_box("wood", Vector3(c.x, top / 2.0, c.y), Vector3(0.07, top, 0.07), ["bottom"])
		var out := c.normalized() * 1.1
		kit.xform = Props.align_y(Vector3(c.x + out.x, 0, c.y + out.y), Vector3(c.x, top, c.y))
		kit.box("fleece", Vector3(0, 0, 0), Vector3(0.01, 0.01, 0.01), [])
		kit.xform = Transform3D.IDENTITY
	# the cloth sags a little to the middle: four panels meeting a lower centre
	var m := Vector3(0, top - 0.18, 0)
	var corners := [Vector3(-r, top, -r), Vector3(r, top, -r), Vector3(r, top, r), Vector3(-r, top, r)]
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		kit.tri("awning_cream", a, m, b, Vector2(0, 0), Vector2(0.5, 1), Vector2(1, 0))
		kit.tri("awning_cream", b, m, a, Vector2(1, 0), Vector2(0.5, 1), Vector2(0, 0))
	add_child(kit.build("Awning", &"stone"))


## The spoil heap, a barrow and buckets, a shovel stuck in the earth.
func _heap() -> void:
	var kit := MeshKit.new()
	var base := Vector3(HEAP.x, ground(HEAP.x, HEAP.z), HEAP.z)
	kit.frustum("earth", base, Vector2(HEAP_R * 2.0, HEAP_R * 1.6), Vector2(HEAP_R * 0.7, HEAP_R * 0.5), HEAP_H, ["bottom"], 1)
	kit.add_collider(base + Vector3(0, HEAP_H * 0.35, 0), Vector3(HEAP_R * 1.5, HEAP_H * 0.7, HEAP_R * 1.1))
	# the shovel, leaning in
	kit.xform = Props.align_y(base + Vector3(-0.3, HEAP_H * 0.8, 0.2), base + Vector3(-0.55, HEAP_H * 0.8 + 1.2, 0.45))
	kit.box("wood", Vector3(0, 0.55, 0), Vector3(0.04, 1.1, 0.04), [])
	kit.box("lead", Vector3(0, -0.05, 0), Vector3(0.2, 0.25, 0.02), [])
	kit.xform = Transform3D.IDENTITY
	# the barrow by the square, its handles towards it
	var w := Vector3(3.6, 0, -1.6)
	kit.frustum("lead", w + Vector3(0, 0.35, 0), Vector2(0.7, 0.55), Vector2(0.95, 0.7), 0.3, [], 1)
	kit.box("wood", w + Vector3(-0.55, 0.45, 0.2), Vector3(0.9, 0.04, 0.04), [])
	kit.box("wood", w + Vector3(-0.55, 0.45, -0.2), Vector3(0.9, 0.04, 0.04), [])
	kit.box("dark", w + Vector3(0.45, 0.18, 0), Vector3(0.36, 0.36, 0.08), [])
	kit.add_collider(w + Vector3(0, 0.4, 0), Vector3(1.4, 0.8, 0.7))
	# buckets, black rubber, one tipped over
	for b: Vector3 in [Vector3(3.0, 0, 1.4), Vector3(3.5, 0, 1.9)]:
		kit.frustum("dark", b, Vector2(0.26, 0.26), Vector2(0.32, 0.32), 0.3, ["top"], 1)
	kit.xform = Transform3D(Basis(Vector3.FORWARD, PI / 2.0), Vector3(4.1, 0.15, 1.2))
	kit.frustum("dark", Vector3.ZERO, Vector2(0.26, 0.26), Vector2(0.32, 0.32), 0.3, ["top"], 1)
	kit.xform = Transform3D.IDENTITY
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
		_tent(kit, "awning_blue" if t[2] else "awning_red", not t[2])
	kit.xform = Transform3D.IDENTITY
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
		for s in 4:
			kit.box("clay", p + Vector3(-0.15 + s * 0.1, 0.03, -0.06 + (s % 2) * 0.1), Vector3(0.06, 0.012, 0.05), [])
	for cx: float in [-0.7, 0.7]:
		var ch := tb + Vector3(cx, 0, 0.85)
		kit.box("awning_blue", ch + Vector3(0, 0.45, 0), Vector3(0.42, 0.03, 0.4), [])
		kit.box("awning_blue", ch + Vector3(0, 0.72, 0.2), Vector3(0.42, 0.5, 0.03), [])
		for lx: float in [-0.19, 0.19]:
			kit.box("lead", ch + Vector3(lx, 0.22, 0), Vector3(0.025, 0.45, 0.4), [])
	var barrel := tb + Vector3(1.8, 0, -0.9)
	kit.lathe("lead", PackedVector2Array([Vector2(0.28, 0.0), Vector2(0.3, 0.45), Vector2(0.28, 0.9)]), 8,
			barrel, 1.0, true, "dark", true)
	kit.add_collider(barrel + Vector3(0, 0.45, 0), Vector3(0.6, 0.9, 0.6))
	add_child(kit.build("Camp", &"dirt"))


## An A-frame tent in the kit's frame: the ridge along x, the door at +x.
func _tent(kit: MeshKit, cloth: String, slopes := true) -> void:
	var l := TENT_SIZE.x / 2.0
	var h := TENT_SIZE.y
	var w := TENT_SIZE.z / 2.0
	# the two slopes, outside and inside (the player's own billow: Canvas)
	for s: float in ([-1.0, 1.0] if slopes else []):
		var a := Vector3(-l, 0, w * s)
		var b := Vector3(l, 0, w * s)
		var c := Vector3(l, h, 0)
		var d := Vector3(-l, h, 0)
		if s > 0:
			kit.quad(cloth, a, b, c, d)
			kit.quad(cloth, d, c, b, a)
		else:
			kit.quad(cloth, b, a, d, c)
			kit.quad(cloth, c, d, a, b)
	# the back wall closed, the door's flaps tied back
	kit.tri(cloth, Vector3(-l, 0, w), Vector3(-l, h, 0), Vector3(-l, 0, -w), Vector2(1, 1), Vector2(0.5, 0), Vector2(0, 1))
	kit.tri(cloth, Vector3(-l, 0, -w), Vector3(-l, h, 0), Vector3(-l, 0, w), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))
	for s: float in [-1.0, 1.0]:
		kit.tri(cloth, Vector3(l, 0, w * s), Vector3(l + 0.25, 0, w * s * 1.15), Vector3(l, h * 0.55, w * s * 0.45),
				Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0))
		kit.tri(cloth, Vector3(l, h * 0.55, w * s * 0.45), Vector3(l + 0.25, 0, w * s * 1.15), Vector3(l, 0, w * s),
				Vector2(0.5, 0), Vector2(1, 1), Vector2(0, 1))
	# the groundsheet and the sleeping bag, rolled out along the ridge
	kit.box("dark", Vector3(0, 0.01, 0), Vector3(l * 2.0, 0.02, w * 2.0), ["bottom"])
	kit.box("awning_red" if cloth == "awning_blue" else "awning_blue", Vector3(-0.2, 0.06, 0.2), Vector3(1.8, 0.1, 0.7), ["bottom"])
	# the ridge pole and the guys
	kit.box("lead", Vector3(l, h / 2.0, 0), Vector3(0.03, h, 0.03), [])
	kit.box("lead", Vector3(-l, h / 2.0, 0), Vector3(0.03, h, 0.03), [])
	# the slopes stop a walker; the door is open
	kit.add_collider(Vector3(-0.2, h / 2.0, w * 0.8), Vector3(l * 2.0, h, 0.2))
	kit.add_collider(Vector3(-0.2, h / 2.0, -w * 0.8), Vector3(l * 2.0, h, 0.2))
	kit.add_collider(Vector3(-l, h / 2.0, 0), Vector3(0.1, h, w * 2.0))


## The player's tent's slopes: a grid of cells pushed out along each slope's
## normal by billow(), drawn from both sides (the morning looks up at them).
func _canvas_build() -> void:
	if canvas == null:
		canvas = MeshInstance3D.new()
		canvas.name = "Canvas"
		var t: Array = TENTS[own_tent()]
		var c: Vector3 = t[0]
		canvas.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(t[1]))), Vector3(c.x, ground(c.x, c.z), c.z))
		add_child(canvas)
	canvas.mesh = canvas_mesh(_t, wind)


## The two slopes at second t in the tent's own frame (ridge along x, door at +x).
static func canvas_mesh(t: float, w: float) -> ArrayMesh:
	var kit := MeshKit.new()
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
				if s > 0:
					kit.quad("awning_blue", a, b, c, d)
					kit.quad("awning_blue", d, c, b, a)
				else:
					kit.quad("awning_blue", b, a, d, c)
					kit.quad("awning_blue", c, d, a, b)
	return kit.commit()


func _process(delta: float) -> void:
	_t += delta
	var k := int(floorf(_t * BILLOW_FPS))
	if k != _step and canvas != null and canvas.is_visible_in_tree():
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
