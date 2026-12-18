extends District
## Small signs that people live here: broken sherds on the street, a basket
## forgotten by a wall, washing drying in a yard, a chopping block with chips
## and a woodpile by the potter's kiln, stone worn pale by centuries of feet,
## and a dog asleep by the stoa. Nothing here has a collider in anyone's way.

## Out on the paving by the stoa's west end, clear of its end wall (x 12.6)
## and of the raised stylobate (z -4.7).
const DOG := Vector3(13.6, Topo.AGORA_H, -3.9)
## The well used to stand on the square and left the west lane bare; it now waits
## in the bend where the lane leaves the agora, on the grass by the wall, clear of
## the way past. The water carrier works there.
const WELL_X := 5.0
const WELL_SIDE := -1.0
const WELL_OFF := 1.1

## Two children playing knucklebones, in the open paving between the stoa and the
## statue base: clear of the route the walkthrough walks and of the folk crossing
## the square, and in sight of anyone coming onto it from the street.
const KNUCKLEBONES := Vector3(26.0, Topo.AGORA_H, -0.8)

## A yard on the other side of the same lane: a fence, hay, a water trough,
## grass, and a mule that walks it.
const YARD_X := 5.6
const YARD_OFF := 3.5
## The pen is six metres across and four and a half deep: room for a mule to walk.
const YARD_HALF := 3.0
const YARD_DEPTH := 4.6
## Tufts of grass the mule grazes, as offsets from the yard's centre.
const TUFTS: Array[Vector2] = [Vector2(-1.4, -0.6), Vector2(0.2, 0.9), Vector2(1.5, -0.4), Vector2(-0.4, -1.0),
	Vector2(1.0, 1.2), Vector2(-1.7, 0.7)]
## The gate is shut: the leaf reaches across the opening and the latch closes it.
const GATE_LEAF := 1.05
const GATE_SWING_DEG := 8.0
const NPC := preload("res://scripts/npc/npc.gd")
## The water carrier's round, offsets from the well's centre: [dx, dz, pose,
## pause s, facing yaw deg or NAN]. She draws, lifts the hydria from beside the
## curb onto her head, goes round the east side of the well-head to the storage
## jar by the bench under the stoa's end, tips it in, and brings it back empty.
const CARRIER_ROUTE := [
	[0.0, 1.0, "draw", 12.0, 0.0],
	[0.95, 1.4, "pick", 1.5, 17.0],
	[1.7, 0.4, "walk", 0.0, NAN],
	[1.7, -1.3, "walk", 0.0, NAN],
	[-1.0, -5.5, "pour", 4.5, 0.0],
	[1.7, -1.3, "walk", 0.0, NAN],
	[1.7, 0.4, "walk", 0.0, NAN],
	[0.95, 1.4, "pick", 1.2, 17.0],
]
const CARRIER_LIFT := 1
const CARRIER_POUR := 4
const CARRIER_SET_DOWN := 7
## The hydria by the curb and the storage jar she fills, from the well's centre.
const HYDRIA_AT := Vector3(0.75, 0, 0.75)
const STORE_AT := Vector3(-1.0, 0, -6.45)
## The water carrier's errand: the lamp her boy left on the grass by the well,
## on the west side of the curb, away from her round (offset from the well).
const LOST_LAMP := Vector3(-1.2, 0, -0.2)
## Where feet have worn the stone: [centre, size, yaw deg].
const WORN := [
	[Vector3(9.6, Topo.AGORA_H, 0.0), Vector2(2.6, 3.4), 0.0],  # where the street enters the agora
	[Vector3(46.0, Topo.SANCT_H + 0.16, -26.15), Vector2(1.6, 0.26), 0.0],  # the temple's bottom step, before the door
	[Vector3(-82.6, Topo.HILL_PLATFORM_TOP, 0.0), Vector2(2.2, 2.4), 0.0],  # the terrace's edge where the way down starts
]

var _cloths: Array[Node3D] = []
var _t := 0.0
var _carrier: Npc
var _rope: MeshInstance3D
var _hydria: Node3D
var _head_jar: Node3D
var _hand_jar: Node3D
## Agathe's lamp, once it is back (the errand): on the mouth of her storage
## jar by the well, lit at dusk with the town.
var _home_lamp: Node3D
var _home_light: OmniLight3D


## Stretches of the street paved as a smooth ramp (Arch.path builds stairs
## only where it is steeper than Topo.STAIR_SLOPE): things lie on the paving
## there instead of floating over a step.
static func flat_street_x() -> Array[float]:
	var out: Array[float] = []
	var x := Topo.STREET[0].x + 4.0
	while x < Topo.STREET[-1].x - 4.0:
		if absf(Topo.street_height(x + 0.8) - Topo.street_height(x - 0.8)) / 1.6 < Topo.STAIR_SLOPE * 0.8:
			out.append(x)
			x += 9.0
		else:
			x += 0.5
	return out


static func street_edge(x: float, side: float, inset: float) -> Vector3:
	var dz := Topo.street_z(x + 0.5) - Topo.street_z(x - 0.5)
	var out := Vector3(-dz, 0, 1).normalized() * side
	return Vector3(x, Topo.street_height(x), Topo.street_z(x)) + out * (Topo.STREET_HALF - inset)


## Where the well-head stands: on the grass a metre past the paving, on the ground
## it actually stands on, so the curb never hangs over a step.
static func well_pos() -> Vector3:
	var p := street_edge(WELL_X, WELL_SIDE, -WELL_OFF)
	p.y = Topo.surface(p.x, p.z)
	return p


## The yard's centre, on the other side of the lane.
static func yard_pos() -> Vector3:
	var p := street_edge(YARD_X, -WELL_SIDE, -YARD_OFF)
	p.y = Topo.surface(p.x, p.z)
	return p


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2511
	var kit := MeshKit.new()
	var flats := flat_street_x()
	for i in flats.size():
		var x: float = flats[i]
		_sherds(kit, rng, street_edge(x, 1.0 if i % 2 == 0 else -1.0, 0.45))
	_sherds(kit, rng, Vector3(10.4, Topo.AGORA_H, 2.4))
	if flats.size() > 1:
		_basket(kit, street_edge(flats[1] + 2.0, -1.0, 0.3))
	_worn(kit)
	_woodpile(kit, rng)
	add_child(kit.build("Life"))
	_washing()
	_well()
	_yard()
	var dog := Dog.new()
	dog.position = DOG
	dog.scale = Vector3.ONE * 1.3  # a big yard dog, and readable at 640x360
	dog.rotation.y = deg_to_rad(-100.0)  # along the stoa's end wall, head towards the square
	add_child(dog)
	_folk()
	_knucklebones()


## People crossing the square on their own business: a porter with a jar, a woman
## with a basket, a boy who runs. They have no colliders and no lines, so they
## never stand in the walkthrough's way - they are weather, not furniture.
const FOLK := [
	# [from, to, speed, pose, body, scale]
	[Vector3(30.0, 0, -3.4), Vector3(15.5, 0, -2.2), 0.55, "carry", "chiton_dark", 1.0],
	[Vector3(14.0, 0, 2.2), Vector3(29.0, 0, 3.6), 0.45, "stand", "chiton", 0.95],
	[Vector3(18.5, 0, 8.0), Vector3(31.0, 0, 6.4), 1.05, "stand", "chiton_dark", 0.8],
]


func _folk() -> void:
	for f: Array in FOLK:
		var n: Npc = NPC.new()
		n.talkable = false
		n.stops_for_player = false
		n.pose = f[3]
		n.body_mat = f[4]
		n.figure_scale = f[5]
		n.patrol = PackedVector3Array([f[1] - f[0], Vector3.ZERO])
		n.patrol_speed = f[2]
		n.patrol_pause = 0.6
		n.patrol_poses = PackedStringArray([f[3], f[3]])
		n.position = Vector3(f[0].x, Topo.AGORA_H, f[0].z)
		add_child(n)
		n.collision_layer = 0


## Two children throwing astragals on the square. They own their bones and their
## clock; three steps up from the paving so a bone never sinks into it.
func _knucklebones() -> void:
	var game := Knucklebones.new()
	game.name = "Knucklebones"
	game.position = KNUCKLEBONES + Vector3(0, 0.01, 0)
	add_child(game)


## A broken pot: a scatter of curved red sherds, one with a black-glazed face.
func _sherds(kit: MeshKit, rng: RandomNumberGenerator, at: Vector3) -> void:
	# big enough to read at 640x360: a hand-sized sherd is a few pixels
	for i in rng.randi_range(7, 11):
		var p := at + Vector3(rng.randf_range(-0.55, 0.55), 0.02, rng.randf_range(-0.4, 0.4))
		kit.xform = Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)), p)
		kit.box("clay" if i % 3 else "redfigure", Vector3.ZERO, Vector3(rng.randf_range(0.12, 0.24), 0.02, rng.randf_range(0.09, 0.17)), [])
	kit.xform = Transform3D.IDENTITY


func _basket(kit: MeshKit, at: Vector3) -> void:
	kit.lathe("basket", PackedVector2Array([Vector2(0.16, 0.0), Vector2(0.21, 0.22), Vector2(0.22, 0.26)]), 8, at, 2.0, true, "basket")
	kit.box("basket", at + Vector3(0, 0.36, 0), Vector3(0.36, 0.03, 0.03), [])  # handle
	for s: float in [1.0, -1.0]:
		kit.box("basket", at + Vector3(0.17 * s, 0.31, 0), Vector3(0.03, 0.1, 0.03), [])


## Stone worn smooth: pale cut-out patches a hair above the paving.
func _worn(kit: MeshKit) -> void:
	for w: Array in WORN:
		var c: Vector3 = w[0]
		var size: Vector2 = w[1]
		kit.xform = Transform3D(Basis(Vector3.UP, deg_to_rad(w[2])), c + Vector3(0, 0.012, 0))
		var hx := size.x / 2.0
		var hz := size.y / 2.0
		kit.quad("worn", Vector3(-hx, 0, hz), Vector3(hx, 0, hz), Vector3(hx, 0, -hz), Vector3(-hx, 0, -hz),
				PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))
	kit.xform = Transform3D.IDENTITY


## Firewood for the kiln: a stack of split logs, a chopping block with an axe
## mark, and pale chips and shavings scattered round it.
func _woodpile(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	var y := Topo.AGORA_H
	var block := Vector3(19.5, y, 8.1)
	kit.lathe("bark", PackedVector2Array([Vector2(0.22, 0.0), Vector2(0.21, 0.42)]), 7, block, 1.0, false, "wood", true)
	kit.add_collider(block + Vector3(0, 0.21, 0), Vector3(0.44, 0.42, 0.44))
	for i in 18:
		var a := rng.randf_range(0, TAU)
		var r := rng.randf_range(0.3, 0.9)
		var p := block + Vector3(cos(a) * r, 0.01, sin(a) * r)
		kit.xform = Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)), p)
		kit.box("wood", Vector3.ZERO, Vector3(rng.randf_range(0.05, 0.14), 0.012, rng.randf_range(0.02, 0.05)), [])
	kit.xform = Transform3D.IDENTITY
	# split logs stacked against the shed's back wall, east of the kiln
	var base := Vector3(19.6, y, 10.0)
	for row in 3:
		for i in 4 - row:
			var p := base + Vector3((i - (3 - row) / 2.0) * 0.24, 0.11 + row * 0.19, 0)
			kit.xform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), p)
			kit.lathe("bark", PackedVector2Array([Vector2(0.1, -0.45), Vector2(0.1, 0.45)]), 5, Vector3.ZERO, 1.0, false, "wood", true)
	kit.xform = Transform3D.IDENTITY
	kit.add_collider(base + Vector3(0, 0.3, 0), Vector3(1.0, 0.6, 0.9))


## Washing on a line across the second courtyard on the street, stirring a little.
func _washing() -> void:
	var street: Node = get_parent().get_node_or_null("Street")
	if street == null or street.courtyards.size() < 2:
		return
	var xf: Transform3D = street.courtyards[1]
	var line := MeshKit.new()
	line.xform = xf
	for sx: float in [-1.9, 1.9]:
		line.box("wood", Vector3(sx, 1.0, -3.2), Vector3(0.08, 2.0, 0.08), ["bottom"])
	line.box("dark", Vector3(0, 1.92, -3.2), Vector3(3.8, 0.02, 0.02), [])
	add_child(line.build("WashingLine"))
	var mats := ["chiton", "cloth", "chiton_dark"]
	for i in 3:
		var pivot := Node3D.new()
		pivot.transform = xf * Transform3D(Basis.IDENTITY, Vector3(-1.2 + i * 1.2, 1.92, -3.2))
		add_child(pivot)
		var k := MeshKit.new()
		var w := 0.45 + 0.1 * (i % 2)
		var h := 0.9 - 0.15 * i
		k.quad(mats[i], Vector3(-w, -h, 0), Vector3(w, -h, 0), Vector3(w, 0, 0), Vector3(-w, 0, 0))
		k.quad(mats[i], Vector3(w, -h, 0), Vector3(-w, -h, 0), Vector3(-w, 0, 0), Vector3(w, 0, 0))
		var mi := MeshInstance3D.new()
		mi.mesh = k.commit()
		pivot.add_child(mi)
		_cloths.append(pivot)


func _process(delta: float) -> void:
	_t += delta
	if _rope != null:
		_rope.visible = _carrier.pose_now() == "draw"
	var q := floorf(_t * 15.0) / 15.0
	var hour := Game.time_target()
	var atm := get_parent().get_node_or_null("Atmosphere")
	if atm != null:
		hour = float(atm.t)
	var out := washing_out(Weather.wet_now(hour))
	if _home_lamp != null:
		var done := Game.quest_done("lamp")
		_home_lamp.visible = done
		_home_light.visible = home_lamp_lit(done, hour)
	for i in _cloths.size():
		_cloths[i].rotation.x = sin(q * 1.3 + i * 1.7) * 0.12
		# taken in at the first drops, hung out again once the yard has dried
		Weather.settle(_cloths[i], out)


## Whether the washing hangs on the line: not while the yard is wet.
static func washing_out(wet: float) -> bool:
	return wet < 0.1


func cloths() -> Array[Node3D]:
	return _cloths


## The pen as data, so the fence can be checked without building it: posts around
## a rectangle with a gate in the middle of the lane side, and the rails between
## them. A pen is closed by definition — the gate is the only opening.
static func yard_fence() -> Dictionary:
	var c := yard_pos()
	var front := c.z - YARD_DEPTH * 0.5
	var back := c.z + YARD_DEPTH * 0.5
	var left := c.x - YARD_HALF
	var right := c.x + YARD_HALF
	var gate := 0.55
	var posts: Array[Vector2] = []
	var rails: Array[Vector2i] = []
	# the lane side: two runs with the gate between them
	var front_xs: Array[float] = [left, c.x - 1.5, c.x - gate, c.x + gate, c.x + 1.5, right]
	for x: float in front_xs:
		posts.append(Vector2(x, front))
	for i in 4:
		if i == 2:
			continue  # the gate opening
		rails.append(Vector2i(i, i + 1))
	# both sides: a post every third of the depth, so no rail is a long plank
	var left_back := -1
	var right_back := -1
	for side: float in [left, right]:
		var corner := 0 if is_equal_approx(side, left) else 5
		var first := posts.size()
		for s in range(1, 4):
			posts.append(Vector2(side, front + (back - front) * float(s) / 3.0))
		rails.append(Vector2i(corner, first))
		for s in 2:
			rails.append(Vector2i(first + s, first + s + 1))
		if is_equal_approx(side, left):
			left_back = first + 2
		else:
			right_back = first + 2
	# the back: three posts between the corners
	var first_back := posts.size()
	for s in 3:
		posts.append(Vector2(left + (right - left) * float(s + 1) / 4.0, back))
	rails.append(Vector2i(left_back, first_back))
	rails.append(Vector2i(first_back, first_back + 1))
	rails.append(Vector2i(first_back + 1, first_back + 2))
	rails.append(Vector2i(first_back + 2, right_back))
	return {"centre": c, "posts": posts, "rails": rails, "gate": Vector2i(2, 3)}

## A yard across the lane from the well: a fenced pen with a shut gate, hay in
## a manger, a water trough, tufts of grass and a mule that walks from one to
## the next, grazing, and now and then goes to drink. Every post stands on the
## ground it is actually set in and every rail runs between two posts, because the
## ground here falls a quarter of a metre across the pen.
func _yard() -> void:
	var fence := yard_fence()
	var gate: Vector2i = fence["gate"]
	var posts: Array = fence["posts"]
	var kit := MeshKit.new()
	for p: Vector2 in posts:
		_yard_post(kit, p.x, p.y)
	for r: Vector2i in fence["rails"]:
		var a: Vector2 = posts[r.x]
		var b: Vector2 = posts[r.y]
		_yard_rail(kit, a, b, 0.55)
		_yard_rail(kit, a, b, 0.95)
	# the gate itself: one leaf standing open into the pen
	var hinge: Vector2 = posts[gate.x]
	var swing := deg_to_rad(GATE_SWING_DEG)
	var tip := hinge + Vector2(cos(swing), sin(swing)) * GATE_LEAF
	_yard_rail(kit, hinge, tip, 0.5)
	_yard_rail(kit, hinge, tip, 0.9)
	# the latch: the gap between the leaf and the far gate post
	_yard_rail(kit, tip, posts[gate.y], 0.9)
	var c: Vector3 = fence["centre"]
	# manger with hay inside, by the back fence
	var m: Vector3 = c + Vector3(-1.6, 0, YARD_DEPTH * 0.5 - 0.45)
	m.y = Topo.surface(m.x, m.z)
	kit.box("wood", m + Vector3(0, 0.34, 0), Vector3(1.5, 0.5, 0.5), ["bottom"], {})
	kit.box("bread", m + Vector3(0, 0.61, 0), Vector3(1.4, 0.2, 0.42), ["bottom"], {})
	kit.add_collider(m + Vector3(0, 0.22, 0), Vector3(1.5, 0.44, 0.5))
	# a water trough by the gate: a plank box with water near the brim
	var t := trough_pos()
	kit.box("wood", t + Vector3(0, 0.05, 0), Vector3(1.2, 0.1, 0.5), ["bottom"], {})
	for sz: float in [-1.0, 1.0]:
		kit.box("wood", t + Vector3(0, 0.27, sz * 0.22), Vector3(1.2, 0.44, 0.06), ["bottom"], {})
	for sx: float in [-1.0, 1.0]:
		kit.box("wood", t + Vector3(sx * 0.57, 0.27, 0), Vector3(0.06, 0.44, 0.38), ["bottom"], {})
	kit.quad("trough_water", t + Vector3(-0.54, 0.4, 0.19), t + Vector3(0.54, 0.4, 0.19), t + Vector3(0.54, 0.4, -0.19), t + Vector3(-0.54, 0.4, -0.19))
	kit.add_collider(t + Vector3(0, 0.25, 0), Vector3(1.2, 0.5, 0.5))
	# tufts of greener grass where the mule grazes
	for g: Vector2 in TUFTS:
		var p := Vector3(c.x + g.x, 0, c.z + g.y)
		p.y = Topo.surface(p.x, p.z)
		for k in 4:
			var a := k * TAU / 4.0 + g.x
			kit.box("leaves_static", p + Vector3(cos(a) * 0.12, 0.06, sin(a) * 0.12), Vector3(0.14, 0.12 + 0.04 * (k % 2), 0.14), ["bottom"], {})
	add_child(kit.build("Yard"))
	# an olive in the back corner gives the mule shade
	var o := c + Vector3(YARD_HALF - 0.7, 0, YARD_DEPTH * 0.5 - 0.7)
	place("olive_tree", Vector3(o.x, Topo.surface(o.x, o.z), o.z), 40.0, Vector3(1.0, 0.9, 1.0))
	var mule := Mule.new()
	mule.bounds = yard_walk()
	for g: Vector2 in TUFTS:
		mule.tufts.append(Vector2(c.x + g.x, c.z + g.y))
	mule.drink_at = Vector2(t.x, t.z)
	mule.position = c + Vector3(0.3, 0, 0.2)
	mule.position.y = Topo.surface(mule.position.x, mule.position.z)
	add_child(mule)


## Where the trough stands: inside the front fence, to the right of the gate.
static func trough_pos() -> Vector3:
	var c := yard_pos()
	var t := Vector3(c.x + 1.6, 0, c.z - YARD_DEPTH * 0.5 + 0.45)
	t.y = Topo.surface(t.x, t.z)
	return t


## The ground the mule's middle may cross: inside the fence by more than half
## its length, so neither head nor tail goes through a rail.
static func yard_walk() -> Rect2:
	var c := yard_pos()
	var m := 0.85
	return Rect2(c.x - YARD_HALF + m, c.z - YARD_DEPTH * 0.5 + m, (YARD_HALF - m) * 2.0, YARD_DEPTH - m * 2.0)


## A fence post, standing on the ground where it is set.
func _yard_post(kit: MeshKit, x: float, z: float) -> void:
	var y := Topo.surface(x, z)
	kit.box("wood", Vector3(x, y + 0.55, z), Vector3(0.11, 1.15, 0.11), [], {})
	kit.add_collider(Vector3(x, y + 0.55, z), Vector3(0.11, 1.15, 0.11))


## A rail between two points on the ground, tilted to follow the slope between them.
func _yard_rail(kit: MeshKit, a: Vector2, b: Vector2, height: float) -> void:
	var pa := Vector3(a.x, Topo.surface(a.x, a.y) + height, a.y)
	var pb := Vector3(b.x, Topo.surface(b.x, b.y) + height, b.y)
	var dir := pb - pa
	var length := dir.length()
	if length < 0.02:
		return
	var x_axis := dir / length
	var z_axis := x_axis.cross(Vector3.UP).normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	kit.xform = Transform3D(Basis(x_axis, y_axis, z_axis), (pa + pb) * 0.5)
	kit.box("wood", Vector3.ZERO, Vector3(length, 0.075, 0.06), [], {})
	kit.add_collider(Vector3.ZERO, Vector3(length, 0.075, 0.06))
	kit.xform = Transform3D.IDENTITY

## A stone well-head with a wooden frame and pulley, and a woman drawing water
## hand over hand, her hydria waiting by the curb.
func _well() -> void:
	var w := well_pos()
	var kit := MeshKit.new()
	kit.lathe("limestone", PackedVector2Array([Vector2(0.6, 0.0), Vector2(0.62, 0.12), Vector2(0.54, 0.2), Vector2(0.54, 0.74),
		Vector2(0.62, 0.8), Vector2(0.6, 0.86)]), 10, w, 2.0, false, "dark", true)
	kit.add_collider(w + Vector3(0, 0.43, 0), Vector3(1.24, 0.86, 1.24))
	for sx: float in [-0.78, 0.78]:
		kit.solid_box("wood", w + Vector3(sx, 1.1, 0), Vector3(0.12, 2.2, 0.12), ["bottom"])
	kit.box("wood", w + Vector3(0, 2.15, 0), Vector3(1.8, 0.12, 0.12), [])
	kit.xform = Transform3D(Basis(Vector3.FORWARD, PI / 2.0), w + Vector3(0, 1.98, 0))
	kit.lathe("wood", PackedVector2Array([Vector2(0.14, -0.04), Vector2(0.14, 0.04)]), 8, Vector3.ZERO, 1.0, false, "wood", true)  # pulley
	kit.xform = Transform3D.IDENTITY
	kit.box("cloth", w + Vector3(0, 1.4, -0.12), Vector3(0.03, 1.2, 0.03), [])  # the rope down into the shaft
	add_child(kit.build("Well"))
	# the rope over to her hands: only while she is at it
	var rk := MeshKit.new()
	rk.xform = Transform3D(Basis(Vector3.RIGHT, -0.62), w + Vector3(0, 1.5, 0.32))
	rk.box("cloth", Vector3.ZERO, Vector3(0.03, 0.03, 0.95), [])
	_rope = MeshInstance3D.new()
	_rope.name = "RopeToHands"
	_rope.mesh = rk.commit()
	add_child(_rope)
	_hydria = place("amphora", w + HYDRIA_AT, 30.0, Vector3.ONE * 0.75)
	place("pithos", Vector3(w.x + STORE_AT.x, Topo.surface(w.x + STORE_AT.x, w.z + STORE_AT.z), w.z + STORE_AT.z), 40.0,
			Vector3.ONE * 0.7, 0.3, 0.9)
	var woman: Npc = NPC.new()
	woman.npc_id = "water_carrier"
	woman.name_key = "NPC_CARRIER_NAME"
	woman.dialogue = load("res://data/dialogues/water_carrier.dialogue") as DialogueResource
	woman.pose = "draw"
	woman.body_mat = "chiton"
	woman.position = w + Vector3(0, 0, 1.0)  # faces -z, the well
	set_carrier_round(woman, w)
	add_child(woman)  # hair, kerchief and the long chiton: Figure.LOOKS["water_carrier"]
	_carrier = woman
	# the hydria on her head, and the same jar tipped in her hands when she pours
	_head_jar = Props.instance("amphora")
	_head_jar.scale = Vector3.ONE * 0.55
	_head_jar.position = Vector3(0, 0.27, 0.02)
	_head_jar.visible = false
	(woman.joints["head"] as Node3D).add_child(_head_jar)
	_hand_jar = Props.instance("amphora")
	_hand_jar.scale = Vector3.ONE * 0.7
	_hand_jar.position = Vector3(0, 0.3, -0.3)
	_hand_jar.rotation.x = -2.2  # tipped past level: the mouth forward and down into the storage jar
	_hand_jar.visible = false
	(woman.joints["chest"] as Node3D).add_child(_hand_jar)
	woman.reached.connect(_on_carrier_reached)
	var lamp_at := well_pos() + LOST_LAMP
	lamp_at.y = Topo.surface(lamp_at.x, lamp_at.z)
	spawn_quest_item("lamp", lamp_at, 200.0)
	woman.departed.connect(_on_carrier_departed)
	_lamp_home(w)


## Where Agathe keeps the lamp once it is back: on the mouth of the storage jar
## by her door (the pithos at STORE_AT, 0.7 of its 1.3 m).
static func home_lamp_pos() -> Vector3:
	var w := well_pos()
	var s := Vector3(w.x + STORE_AT.x, 0, w.z + STORE_AT.z)
	return Vector3(s.x, Topo.surface(s.x, s.z) + 1.3 * 0.7 + 0.01, s.z)


## Whether her lamp burns: back home, and the town's own dusk.
static func home_lamp_lit(done: bool, hour: float) -> bool:
	return done and hour >= DayCycle.LAMPS_ON


func _lamp_home(_w: Vector3) -> void:
	var at := home_lamp_pos()
	var mi := MeshInstance3D.new()
	mi.name = "AgatheLamp"
	mi.mesh = Props.build("oil_lamp").commit()
	mi.position = at
	mi.rotation.y = deg_to_rad(200.0)
	mi.visible = false
	add_child(mi)
	_home_lamp = mi
	var o := OmniLight3D.new()
	o.position = at + Vector3(0, 0.12, 0)
	o.light_color = Color(1, 0.62, 0.3)
	o.omni_range = 3.5
	o.set_script(preload("res://scripts/world/flicker.gd"))
	o.base_energy = 0.9
	o.amount = 0.3
	o.visible = false
	var fk := MeshKit.new()
	fk.box("flame", Vector3.ZERO, Vector3(0.03, 0.06, 0.03), [])
	var flame := MeshInstance3D.new()
	flame.mesh = fk.commit()
	o.add_child(flame)
	add_child(o)
	_home_light = o


func home_lamp() -> Node3D:
	return _home_lamp


func home_light() -> OmniLight3D:
	return _home_light


## The water carrier's round as a patrol. Static so the test can walk it.
static func set_carrier_round(woman: Npc, well: Vector3) -> void:
	var pts := PackedVector3Array()
	var poses := PackedStringArray()
	var pauses := PackedFloat32Array()
	var faces := PackedFloat32Array()
	var home := well + Vector3(CARRIER_ROUTE[0][0], 0, CARRIER_ROUTE[0][1])
	for r: Array in CARRIER_ROUTE:
		pts.append(well + Vector3(r[0], 0, r[1]) - home)
		poses.append(r[2])
		pauses.append(r[3])
		faces.append(r[4])
	woman.patrol = pts
	woman.patrol_poses = poses
	woman.patrol_pauses = pauses
	woman.patrol_faces = faces
	woman.patrol_speed = 0.6
	woman.carry_pose = "head_carry"
	woman.follow_ground = true
	# she stops for whoever comes up: she has a lamp to ask about
	woman.stops_for_player = true


func _on_carrier_reached(i: int) -> void:
	match i:
		CARRIER_LIFT:
			_hydria.visible = false
			_head_jar.visible = true
			_carrier.carrying = true
		CARRIER_POUR:
			_head_jar.visible = false
			_hand_jar.visible = true
		CARRIER_SET_DOWN:
			_head_jar.visible = false
			_hydria.visible = true
			_carrier.carrying = false


func _on_carrier_departed(i: int) -> void:
	if i == CARRIER_POUR:
		# back onto her head, empty now
		_hand_jar.visible = false
		_head_jar.visible = true
