extends District
## Fisherman's camp on the beach below the agora: a small boat hauled up the
## shingle, a net drying on two poles, baskets of the morning catch, a stone
## to sit on and a driftwood fire. Glaukos sits on his stone gutting the catch
## on a board, a fish at a time for about seventy seconds (FISHER_ROUTE), then
## gets up, takes another from the baskets by the boat and sits down again.

const NPC := preload("res://scripts/npc/npc.gd")

const SEAT := Vector2(65.6, 14.6)
const BOAT := Vector2(69.6, 16.4)
const RACK := [Vector2(63.6, 11.0), Vector2(66.6, 11.0)]
const FIRE := Vector2(64.4, 17.0)
const SINKERS := Vector2(65.7, 13.6)
## The morning catch in two baskets by the boat.
const CATCH := [Vector2(67.4, 13.2), Vector2(67.9, 14.0)]
## The gutting board on a flat stone before his knees, the knife side to his
## right; the gutted fish go into a flat basket at his left.
const BOARD := Vector2(64.98, 14.6)
const BOARD_TOP := 0.3
const GUTTED := Vector2(65.55, 15.35)
const GUTTED_MAX := 5
## His round: [x, z, pose, pause s, facing yaw deg]. Seventy seconds at the
## board facing west up the beach, then a few steps to the first catch basket,
## bent over it a moment (facing it), and back.
const FISHER_ROUTE := [
	[65.6, 14.6, "gut", 70.0, 90.0],
	[66.85, 13.75, "pick", 2.5, -45.0],
]
const FISHER_BOARD := 0
const FISHER_CATCH := 1
## With his hook back (the errand) he rigs the long line for the night's
## fishing: between catches he goes to the boat's landward side and works the
## line over her gunwale, and the coiled line, hooks baited, waits in a basket
## by her bow. Appended after FISHER_ROUTE, so the fish's waypoints stay put.
const RIG_ROUTE := [
	[68.2, 14.2, "walk", 0.0, NAN],
	[69.2, 15.0, "pick", 18.0, 180.0],
	[68.2, 14.2, "walk", 0.0, NAN],
]
const FISHER_RIG := 3
const LONGLINE := Vector2(70.9, 15.0)
## Cormorants on the beach some fifty metres south of the Swallow, above the
## surf: a patch of sand they walk, and two rocks they dry their wings on.
## Glaukos's errand: a hook dropped behind his boat, on the sea side of the
## hull, where nobody standing at the camp can see it.
const LOST_HOOK := Vector2(70.0, 17.36)
const CORMORANT_SAND := Vector2(65.0, 40.2)
const CORMORANT_SAND_R := 2.2
const CORMORANT_ROCKS := [Vector3(66.9, 0.0, 38.9), Vector3(67.4, 0.0, 41.6)]
const CORMORANTS_ON_SAND := 3
## The salting place south of the camp: two shallow plastered troughs dug into
## the shingle, a heap of salt, and a woman laying the catch down in it. Small
## and by the boats - the game's guess at salting before the great vats of
## Tyritake and Myrmekion, which came centuries later (see the salt_fish find).
## Each trough: centre (x, z); all are TROUGH_SIZE (x by z), walls TROUGH_WALL.
const TROUGHS := [Vector2(60.4, 24.0), Vector2(60.4, 25.6)]
const TROUGH_SIZE := Vector2(2.2, 1.2)
const TROUGH_WALL := 0.12
## The rim stands this far above the mean ground under a trough: dug into the
## slope, so the uphill side is nearly flush and the downhill one shows a little
## wall, as a pit lined with plaster would, not a box set on the beach.
const TROUGH_RIM := 0.28
const SALT_HEAP := Vector2(58.4, 22.5)
const SALT_JAR := Vector2(62.15, 25.7)
## The salter's round: [x, z, pose, pause s, facing yaw deg]: a scoop at the
## heap, then bent over the near trough laying fish and salt in it.
const SALTER_ROUTE := [
	[58.95, 22.95, "pick", 4.0, 51.0],
	[60.4, 22.85, "pick", 7.0, 180.0],
]
## The beach's own boulders keep this far off the colony (built into a scratch
## kit, as on the camp, so the rng and every other rock stay where they were).
const CORMORANT_CLEAR := 6.0


static func ground(p: Vector2) -> float:
	return Topo.terrain(p.x, p.y)


## Corner of a quad lying on the slope, lifted a little so it does not z-fight.
static func on_ground(x: float, z: float, lift: float = 0.03) -> Vector3:
	return Vector3(x, Topo.terrain(x, z) + lift, z)


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 57
	var kit := MeshKit.new()
	_rack(kit)
	_seat_and_nets(kit, rng)
	_baskets(kit, rng)
	_fire_ring(kit, rng)
	_cormorant_rocks(kit, rng)
	_saltery(kit)  # after every rng draw: the rocks stay where they were
	add_child(kit.build("Camp", &"dirt"))
	_cormorants()
	spawn_quest_item("hook", Vector3(LOST_HOOK.x, ground(LOST_HOOK) + 0.01, LOST_HOOK.y), 60.0)
	_boat()
	_fire()
	_fisherman()
	spawn_inspectable("net_sinkers", Vector3(SINKERS.x, ground(SINKERS) + 0.36, SINKERS.y), 20.0)
	spawn_inspectable("salt_fish", Vector3(SALT_JAR.x, ground(SALT_JAR), SALT_JAR.y), -60.0)
	_salter()
	_unload()
	_repair()
	_casting()


## The drying rack: two poles and a bar, and a net thrown over the bar. It
## hangs down both sides a metre or so, its foot sagging between the poles and
## splayed a little, so it reads as cloth over a pole and not as a fence.
func _rack(kit: MeshKit) -> void:
	var top := 1.85
	var a: Vector2 = RACK[0]
	var b: Vector2 = RACK[1]
	var bar_y := rack_bar_y()
	for p: Vector2 in RACK:
		# every pole up to the bar, whatever the shingle does under it
		var g := ground(p)
		var h := bar_y + 0.12 - g
		kit.solid_box("wood", Vector3(p.x, g + h / 2.0, p.y), Vector3(0.1, h, 0.1), ["bottom"])
	kit.box("wood", Vector3((a.x + b.x) / 2.0, bar_y, a.y), Vector3(b.x - a.x + 0.3, 0.07, 0.07), [])
	# the net itself is its own node: a storm has it taken in (WeatherTown)
	var nk := MeshKit.new()
	var n := NET_COLUMNS
	for side: float in [-1.0, 1.0]:
		for i in n:
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var x0 := lerpf(a.x + 0.08, b.x - 0.08, u0)
			var x1 := lerpf(a.x + 0.08, b.x - 0.08, u1)
			var t0 := Vector3(x0, bar_y, a.y + side * 0.03)
			var t1 := Vector3(x1, bar_y, a.y + side * 0.03)
			var f0 := Vector3(x0, bar_y - net_drop(u0), a.y + side * NET_SPLAY)
			var f1 := Vector3(x1, bar_y - net_drop(u1), a.y + side * NET_SPLAY)
			# the outer face of each side, wound outwards (cutout, seen from both)
			if side > 0.0:
				nk.quad("net", f0, f1, t1, t0)
			else:
				nk.quad("net", f1, f0, t0, t1)
	_net = nk.build("DryingNet")
	_net.set_meta(&"focus", Vector3((a.x + b.x) / 2.0, bar_y - 1.0, a.y))
	add_child(_net)
	kit.add_collider(Vector3((a.x + b.x) / 2.0, bar_y - NET_HANG / 2.0, a.y), Vector3(b.x - a.x, NET_HANG, 0.1 + NET_SPLAY * 2.0))


const NET_COLUMNS := 8
## How far the net hangs below the bar at the poles, and how much more it sags
## in the middle; how far its foot stands out from the bar on each side.
const NET_HANG := 0.95
const NET_SAG := 0.3
const NET_SPLAY := 0.12


## The bar's height: the poles stand on different shingle, the bar is level.
static func rack_bar_y() -> float:
	return maxf(ground(RACK[0]), ground(RACK[1])) + 1.77


## How far below the bar the net's foot hangs, u along the bar (0..1).
static func net_drop(u: float) -> float:
	return NET_HANG + NET_SAG * 4.0 * u * (1.0 - u)


func _seat_and_nets(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	var g := ground(SEAT)
	kit.blob("rock", Vector3(SEAT.x + 0.05, g + 0.16, SEAT.y), Vector3(0.32, 0.26, 0.3), 0.15, rng)
	kit.add_collider(Vector3(SEAT.x, g + 0.2, SEAT.y), Vector3(0.6, 0.4, 0.6))
	# The net he is not mending today lies heaped on the shingle west of him,
	# out of the way of the board.
	var x0 := SEAT.x - 0.9
	kit.quad("net", on_ground(x0, SEAT.y - 0.55), on_ground(x0 - 1.1, SEAT.y - 0.75),
			on_ground(x0 - 1.0, SEAT.y + 0.8), on_ground(x0, SEAT.y + 0.55))
	kit.quad("net", on_ground(x0 - 0.25, SEAT.y - 0.35, 0.06), on_ground(x0 - 0.85, SEAT.y - 0.45, 0.05),
			on_ground(x0 - 0.8, SEAT.y + 0.5, 0.05), on_ground(x0 - 0.2, SEAT.y + 0.35, 0.07))
	# the gutting board on a flat stone (boxes, no rng: the rocks after it stay put)
	var bg := ground(BOARD)
	kit.box("rock", Vector3(BOARD.x, bg + (BOARD_TOP - 0.05) / 2.0, BOARD.y), Vector3(0.4, BOARD_TOP - 0.05, 0.36), ["bottom"])
	kit.box("wood", Vector3(BOARD.x, bg + BOARD_TOP - 0.025, BOARD.y), Vector3(0.36, 0.05, 0.56), ["bottom"])
	# the flat basket for the gutted fish
	var gb := Vector3(GUTTED.x, ground(GUTTED), GUTTED.y)
	kit.lathe("basket", PackedVector2Array([Vector2(0.26, 0.0), Vector2(0.3, 0.12), Vector2(0.31, 0.14)]), 8, gb, 2.0, true, "basket")


func _baskets(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	# Two baskets of the catch by the boat, and an upturned one by his side
	# (the sinkers lie on it).
	for p: Vector2 in CATCH:
		var c := Vector3(p.x, ground(p), p.y)
		kit.lathe("basket", PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.3, 0.3), Vector2(0.32, 0.36)]), 8, c, 2.0,
				true, "basket")
		kit.add_collider(c + Vector3(0, 0.18, 0), Vector3(0.6, 0.36, 0.6))
		for i in 6:
			var f := c + Vector3(rng.randf_range(-0.15, 0.15), 0.33 + i * 0.012, rng.randf_range(-0.15, 0.15))
			kit.xform = Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)), f)
			kit.box("fish", Vector3.ZERO, Vector3(0.3, 0.05, 0.07), ["bottom"])
			kit.box("fish", Vector3(-0.17, 0, 0), Vector3(0.05, 0.04, 0.09), ["bottom"])  # tail
			kit.xform = Transform3D.IDENTITY
	var s := Vector3(SINKERS.x, ground(SINKERS), SINKERS.y)
	kit.lathe("basket", PackedVector2Array([Vector2(0.27, 0.0), Vector2(0.22, 0.34), Vector2(0.0, 0.36)]), 8, s, 2.0, true, "basket")
	kit.add_collider(s + Vector3(0, 0.17, 0), Vector3(0.5, 0.34, 0.5))


func _fire_ring(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	var c := Vector3(FIRE.x, ground(FIRE), FIRE.y)
	for i in 7:
		var ang := TAU * i / 7.0
		kit.blob("rock", c + Vector3(cos(ang) * 0.42, 0.06, sin(ang) * 0.42), Vector3(0.12, 0.09, 0.1), 0.2, rng)
	for i in 3:
		kit.xform = Transform3D(Basis.from_euler(Vector3(0, TAU * i / 3.0, 0.25)), c + Vector3(0, 0.08, 0))
		kit.box("bark", Vector3.ZERO, Vector3(0.6, 0.07, 0.07), [])
	kit.xform = Transform3D.IDENTITY
	kit.quad("dark", on_ground(FIRE.x - 0.35, FIRE.y + 0.35, 0.02), on_ground(FIRE.x + 0.35, FIRE.y + 0.35, 0.02),
			on_ground(FIRE.x + 0.35, FIRE.y - 0.35, 0.02), on_ground(FIRE.x - 0.35, FIRE.y - 0.35, 0.02))


func _boat() -> void:
	# Stern to the land, bow down the shingle into the surf, keel along the slope,
	# heeled a little onto one side.
	var half := 2.3
	var hs := Topo.terrain(BOAT.x - half, BOAT.y)
	var hb := Topo.terrain(BOAT.x + half, BOAT.y)
	var pitch := atan2(hb - hs, half * 2.0)
	var basis := Basis(Vector3.UP, deg_to_rad(-8.0)) * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, 0.06)
	var xf := Transform3D(basis, Vector3(BOAT.x, (hs + hb) / 2.0 - 0.04, BOAT.y))
	var model := Props.build("boat").build("Boat")
	model.transform = xf
	add_child(model)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(4.4, 0.7, 1.3)
	cs.shape = sh
	cs.transform = Transform3D(basis, xf * Vector3(0, 0.35, 0))
	props_body().add_child(cs)


func _fire() -> void:
	var c := Vector3(FIRE.x, ground(FIRE), FIRE.y)
	var flame := Lamp._make_flame(0.22)
	flame.add_to_group(&"embers")
	flame.position = c + Vector3(0, 0.12, 0)
	flame.emitting = true
	flame.visible = true
	add_child(flame)
	var glow := OmniLight3D.new()
	glow.position = c + Vector3(0, 0.5, 0)
	glow.light_color = Color(1, 0.55, 0.25)
	glow.omni_range = 5.0
	glow.set_script(preload("res://scripts/world/flicker.gd"))
	glow.base_energy = 0.8
	glow.amount = 0.35
	add_child(glow)


var _fisher: Npc
var _net: Node3D
var _board_fish: MeshInstance3D
var _hand_fish: MeshInstance3D
var _gutted: Array[MeshInstance3D] = []


static func _fish_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box("fish", Vector3.ZERO, Vector3(0.3, 0.05, 0.07), [])
	kit.box("fish", Vector3(-0.17, 0, 0), Vector3(0.05, 0.04, 0.09), [])  # tail
	return kit.commit()


## A trough's rim height: level, over the mean of its four corners.
static func trough_rim(c: Vector2) -> float:
	var sum := 0.0
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			sum += Topo.terrain(c.x + sx * TROUGH_SIZE.x, c.y + sz * TROUGH_SIZE.y)
	return sum / 4.0 + TROUGH_RIM


## The troughs, level on the sloping shingle (their walls run down into it), the
## near one full of fish laid head to tail on salt, the far one under planks;
## and the salt heap beside them. No rng: the camp's rocks keep their draws.
func _saltery(kit: MeshKit) -> void:
	for i in TROUGHS.size():
		var c: Vector2 = TROUGHS[i]
		var rim := trough_rim(c)
		var foot := Topo.lowest_ground(c.x, c.y, maxf(TROUGH_SIZE.x, TROUGH_SIZE.y) * 0.6) - 0.15
		var h := rim - foot
		var hx := TROUGH_SIZE.x / 2.0
		var hz := TROUGH_SIZE.y / 2.0
		var w := TROUGH_WALL
		for sz: float in [-1.0, 1.0]:
			kit.box("plaster", Vector3(c.x, foot + h / 2.0, c.y + sz * (hz - w / 2.0)), Vector3(TROUGH_SIZE.x, h, w))
		for sx: float in [-1.0, 1.0]:
			kit.box("plaster", Vector3(c.x + sx * (hx - w / 2.0), foot + h / 2.0, c.y), Vector3(w, h, TROUGH_SIZE.y - w * 2.0))
		# the salt inside, a hand below the rim
		var fill := rim - 0.1
		kit.box("plaster", Vector3(c.x, (foot + fill) / 2.0, c.y), Vector3(TROUGH_SIZE.x - w * 2.0, fill - foot, TROUGH_SIZE.y - w * 2.0), ["bottom"])
		if i == 0:
			# the top layer: fish side by side, head to tail, in four rows
			for row in 4:
				for k in 7:
					var x := c.x - hx + w + 0.16 + float(k) * 0.27
					var z := c.y - hz + w + 0.14 + float(row) * 0.26
					kit.box("fish", Vector3(x, fill + 0.02, z + (0.03 if k % 2 == 0 else -0.03)), Vector3(0.24, 0.04, 0.07), ["bottom"])
		else:
			# covered: planks laid across, the last one left off
			for k in 5:
				var x := c.x - hx + 0.22 + float(k) * 0.4
				kit.box("wood", Vector3(x, rim + 0.02, c.y), Vector3(0.34, 0.04, TROUGH_SIZE.y + 0.06))
	# the salt heap, grey-white and lumpy
	var hb := Vector3(SALT_HEAP.x, Topo.lowest_ground(SALT_HEAP.x, SALT_HEAP.y, 0.6) - 0.05, SALT_HEAP.y)
	kit.lathe("plaster", PackedVector2Array([Vector2(0.62, 0.0), Vector2(0.45, 0.28), Vector2(0.2, 0.5), Vector2(0.04, 0.58)]),
			7, hb, 1.0, false, "", true)


## The woman at the troughs: a scoop of salt from the heap, then bent over the
## near trough laying it on the fish. Not talkable, and no collider: she works
## off the paths, and the shingle is the player's to cross.
func _salter() -> void:
	var n: Npc = NPC.new()
	n.name = "Salter"
	n.npc_id = "salter"
	n.talkable = false
	n.solid = false
	n.follow_ground = true
	n.stops_for_player = false
	n.look = {"woman": true, "kerchief": "cloth", "skirt": "long", "cloth": "chiton_ochre"}
	var home := Vector3(SALTER_ROUTE[0][0], 0, SALTER_ROUTE[0][1])
	n.position = Vector3(home.x, Topo.terrain(home.x, home.z), home.z)
	var pts := PackedVector3Array()
	var poses := PackedStringArray()
	var pauses := PackedFloat32Array()
	var faces := PackedFloat32Array()
	for r: Array in SALTER_ROUTE:
		pts.append(Vector3(r[0], 0, r[1]) - home)
		poses.append(r[2])
		pauses.append(r[3])
		faces.append(r[4])
	n.patrol = pts
	n.patrol_poses = poses
	n.patrol_pauses = pauses
	n.patrol_faces = faces
	n.patrol_speed = 0.45
	n.pose = "pick"
	add_child(n)


## His round as Npc patrol data, home at the stone.
static func fisher_route(rigging: bool) -> Array:
	return FISHER_ROUTE + RIG_ROUTE if rigging else FISHER_ROUTE


static func set_fisher_round(f: Npc, rigging := false) -> void:
	var home := Vector3(FISHER_ROUTE[0][0], 0, FISHER_ROUTE[0][1])
	var pts := PackedVector3Array()
	var poses := PackedStringArray()
	var pauses := PackedFloat32Array()
	var faces := PackedFloat32Array()
	for r: Array in fisher_route(rigging):
		pts.append(Vector3(r[0], 0, r[1]) - home)
		poses.append(r[2])
		pauses.append(r[3])
		faces.append(r[4])
	f.patrol = pts
	f.patrol_poses = poses
	f.patrol_pauses = pauses
	f.patrol_faces = faces
	f.patrol_speed = 0.5
	# he keeps at the work while watched; a talk holds the world anyway
	f.stops_for_player = false


func _fisherman() -> void:
	var f: Npc = NPC.new()
	f.npc_id = "fisher"
	f.name_key = "NPC_FISHER_NAME"
	f.dialogue = load("res://data/dialogues/fisher.dialogue") as DialogueResource
	f.pose = "gut"
	f.body_mat = "chiton_dark"
	f.position = Vector3(SEAT.x, ground(SEAT), SEAT.y)
	f.rotation.y = deg_to_rad(90.0)  # faces west, up the beach towards the city
	# no body to bump into once he walks to the boat; talkable on the ray's layer
	f.solid = false
	set_fisher_round(f)
	add_child(f)
	_fisher = f
	var mesh := _fish_mesh()
	# the knife in his right hand, the blade on past the fist
	var knife := MeshInstance3D.new()
	var kk := MeshKit.new()
	kk.box("bronze", Vector3(0, -0.36, 0.0), Vector3(0.02, 0.13, 0.008), [])
	kk.box("wood", Vector3(0, -0.28, 0.0), Vector3(0.03, 0.06, 0.03), [])
	knife.mesh = kk.commit()
	(f.joints["r_elbow"] as Node3D).add_child(knife)
	# the fish on the board, across it, head to his left
	_board_fish = MeshInstance3D.new()
	_board_fish.mesh = mesh
	_board_fish.position = Vector3(BOARD.x, ground(BOARD) + BOARD_TOP + 0.03, BOARD.y)
	_board_fish.rotation.y = deg_to_rad(90.0)
	add_child(_board_fish)
	# a fresh one by the gills, carried back from the basket, hanging from the hand
	_hand_fish = MeshInstance3D.new()
	_hand_fish.mesh = mesh
	_hand_fish.position = Vector3(0, -0.44, 0)
	_hand_fish.rotation.z = deg_to_rad(90.0)
	_hand_fish.visible = false
	(f.joints["l_elbow"] as Node3D).add_child(_hand_fish)
	# the gutted ones laid in the flat basket, side by side
	for i in GUTTED_MAX:
		var g := MeshInstance3D.new()
		g.mesh = mesh
		g.position = Vector3(GUTTED.x - 0.16 + i * 0.08, ground(GUTTED) + 0.09 + (i % 2) * 0.01, GUTTED.y)
		g.rotation.y = deg_to_rad(90.0 + (i % 3 - 1) * 8.0)
		g.visible = false
		add_child(g)
		_gutted.append(g)
	f.departed.connect(_on_fisher_departed)
	f.reached.connect(_on_fisher_reached)


func _on_fisher_departed(i: int) -> void:
	if i == FISHER_BOARD:
		# done with this one: into the basket with the others
		_board_fish.visible = false
		for g in _gutted:
			if not g.visible:
				g.visible = true
				break
	elif i == FISHER_CATCH:
		_hand_fish.visible = true


func _on_fisher_reached(i: int) -> void:
	if i == FISHER_BOARD:
		_hand_fish.visible = false
		_board_fish.visible = true


## How many gutted fish lie in the basket (for the tests).
func gutted_count() -> int:
	return _gutted.filter(func(g: MeshInstance3D) -> bool: return g.visible).size()


func fisher() -> Npc:
	return _fisher


## The rocks the cormorants stand on: their tops, on the beach's own height.
static func cormorant_rock_tops() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for r: Vector3 in CORMORANT_ROCKS:
		out.append(Vector3(r.x, Topo.terrain(r.x, r.z) + 0.42, r.z))
	return out


func _cormorant_rocks(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	for top: Vector3 in cormorant_rock_tops():
		CoastRock.build(kit, top - Vector3.UP * 0.46, Vector3(0.8, 0.46, 0.65), rng, true)


func _cormorants() -> void:
	var tops := cormorant_rock_tops()
	for i in tops.size():
		var b := Cormorant.new()
		b.name = "CormorantRock%d" % i
		b.home = tops[i]
		b.on_rock = true
		add_child(b)
	for i in CORMORANTS_ON_SAND:
		var b := Cormorant.new()
		b.name = "CormorantSand%d" % i
		b.home = Vector3(CORMORANT_SAND.x, Topo.terrain(CORMORANT_SAND.x, CORMORANT_SAND.y), CORMORANT_SAND.y)
		b.radius = CORMORANT_SAND_R
		add_child(b)


## The net on the drying rack (WeatherTown takes it in for a storm).
func net() -> Node3D:
	return _net


var _rigging := false
var _longline: Node3D


## The coiled long line in its basket by the boat's bow, once he rigs it.
func _make_longline() -> void:
	var k := MeshKit.new()
	var b := Vector3(LONGLINE.x, ground(LONGLINE), LONGLINE.y)
	k.lathe("basket", PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.26, 0.22)]), 8, b, 2.0, true, "dark", true)
	for i in 3:
		k.lathe("cloth", PackedVector2Array([Vector2(0.18 - i * 0.04, 0.2 + i * 0.03), Vector2(0.18 - i * 0.04, 0.23 + i * 0.03)]), 8,
				b, 3.0, false, "dark", i == 2)
	_longline = k.build("Longline")
	_longline.set_meta(&"focus", b)
	_longline.visible = false
	add_child(_longline)


var _runner: Npc
var _load_basket: Node3D
var _delivery: Node3D


func _unload() -> void:
	_runner = NPC.new()
	_runner.name = "CatchRunner"
	_runner.npc_id = "catch_runner"
	_runner.name_key = "BARK_WHO_PORTER"
	_runner.look = {"cloth": "chiton_blue", "beard": 1}
	_runner.solid = false
	_runner.talkable = false
	_runner.stops_for_player = false
	_runner.follow_ground = true
	_runner.position = on_ground(69.25, 17.65, 0)
	_runner.patrol = PackedVector3Array([Vector3.ZERO, Vector3(-2.2, 0, 1.05), Vector3(-5.4, 0, 4.7), Vector3(-2.2, 0, 1.05)])
	_runner.patrol_poses = PackedStringArray(["pick", "stand", "pick", "stand"])
	_runner.patrol_pauses = PackedFloat32Array([2.4, 0, 1.6, 0])
	_runner.patrol_faces = PackedFloat32Array([0, NAN, 180])
	_runner.patrol_speed = 1.05
	add_child(_runner)
	var kit := MeshKit.new()
	kit.lathe("basket", [Vector2(0.16, 0), Vector2(0.22, 0.21), Vector2(0.23, 0.24)], 10, Vector3.ZERO, 2, true, "basket")
	for i in 4:
		kit.box("fish", Vector3(0, 0.25, -0.12 + i * 0.08), Vector3(0.27, 0.05, 0.066))
		kit.box("fish", Vector3(-0.15, 0.25, -0.12 + i * 0.08), Vector3(0.05, 0.03, 0.085))
	for side: float in [-1, 1]:
		Props.beam_chain(kit, "basket", [Vector3(side * 0.21, 0.21, -0.08), Vector3(side * 0.25, 0.26, 0), Vector3(side * 0.21, 0.21, 0.08)], 0.034)
	_load_basket = kit.build("FreshCatch")
	_runner.joints.chest.add_child(_load_basket)
	_load_basket.position = Vector3(0, 0.17, -0.39)
	_delivery = _load_basket.duplicate()
	_delivery.position = on_ground(69.25, 17.25)
	add_child(_delivery)
	_load_basket.hide()
	_runner.departed.connect(func(i: int) -> void:
		if i == 0:
			_runner.carrying = true
			_load_basket.show()
			_delivery.hide())
	_runner.reached.connect(func(i: int) -> void:
		if i == 0 or i == 2:
			_runner.carrying = false
			_load_basket.hide()
			_delivery.position = on_ground(69.25, 17.25) if i == 0 else on_ground(63.85, 22.85)
			_delivery.show())


var _wright: Npc
const REPAIR := Vector2(69.25, 11.6)


func _repair() -> void:
	var bench := MeshKit.new()
	var y := Topo.mesh_height(REPAIR)
	var at := Vector3(REPAIR.x, y, REPAIR.y)
	var bare := MeshKit.new()
	Props.boat(bare, Props.BoatUse.REPAIR, true)
	var boat := bare.build("UpturnedBoat")
	boat.transform = Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * 0.73), at + Vector3.UP * 0.95)
	add_child(boat)
	var shade := Arch.market_canopy()
	shade.name = "Sailcloth"
	shade.position = at
	shade.scale = Vector3(1.14, 0.94, 1.24)
	var fabric := shade.material_override as ShaderMaterial
	fabric.set_shader_parameter("albedo_tex", (Mats.get_mat("sail") as ShaderMaterial).get_shader_parameter("albedo_tex"))
	fabric.set_shader_parameter("tint", Color("#769999"))
	add_child(shade)
	for side: float in [-1, 1]:
		for z: float in [-0.95, 0.75]:
			var p := at + Vector3(side * 1.71, 0, z * 1.24)
			var roof := y + (2.3 + (1.05 - z) * 0.5 / 2.2) * 0.94
			var foot := Topo.mesh_height(Vector2(p.x, p.z)) - 0.08
			bench.box("wood", Vector3(p.x, (foot + roof) * 0.5, p.z), Vector3(0.086, roof - foot + 0.16, 0.086), [])
			bench.box("basket", Vector3(p.x, roof - 0.09, p.z), Vector3(0.106, 0.15, 0.106), [])
		var support := at + Vector3(side * 1.01, 0.456, 0)
		bench.box("wood", support, Vector3(0.16, 0.1, 1.58), [])
		for z: float in [-0.62, 0.62]:
			var top := support + Vector3(0, 0, z)
			var foot := Topo.mesh_height(Vector2(top.x, top.z)) - 0.05
			bench.box("wood", Vector3(top.x, (foot + top.y) * 0.5, top.z), Vector3(0.12, top.y - foot, 0.15))
		# Two ruts continue from the trestles down to the sea.
		for i in 12:
			var p := Vector2(at.x + 1.45 + i * 0.26, at.z + side * 0.36)
			var q := p + Vector2(0.26, 0)
			bench.color = Color(0.57, 0.51, 0.44)
			Props.beam_chain(bench, "sand", [Vector3(p.x, Topo.mesh_height(p) - 0.023, p.y), Vector3(q.x, Topo.mesh_height(q) - 0.023, q.y)], 0.076)
		bench.color = Color.WHITE
	bench.add_collider(at + Vector3.UP * 0.61, Vector3(3.12, 0.68, 1.08))
	var seat := at + Vector3(0, 0, 0.95)
	seat.y = Topo.mesh_height(Vector2(seat.x, seat.z))
	bench.box("wood", seat + Vector3.UP * 0.19, Vector3(0.36, 0.38, 0.32))
	add_child(bench.build("Slipway"))
	_wright = NPC.new()
	_wright.name = "Boatwright"
	_wright.npc_id = "boatwright"
	_wright.talkable = false
	_wright.solid = false
	_wright.look = {"cloth": "chiton_ochre", "beard": 2, "hair": 1}
	_wright.position = seat
	_wright.pose = "strike"
	add_child(_wright)
	var mallet := MeshKit.new()
	mallet.box("wood", Vector3(0, -0.28, -0.14), Vector3(0.035, 0.035, 0.32), [])
	mallet.box("hull", Vector3(0, -0.28, -0.29), Vector3(0.092, 0.15, 0.083), [])
	_wright.joints.r_elbow.add_child(mallet.build("Mallet"))
	process_priority = 1


func _process(_delta: float) -> void:
	var atm := get_parent().get_node_or_null("Atmosphere")
	var hour: float = atm.t if atm else Game.time_target()
	Weather.duty(_wright, hour < DayCycle.LAMPS_ON, Weather.storm_on(Weather.now(hour)))
	if _wright.visible:
		var sw := Mint.swing(Mint.hammer_lift(Sea.clock * 0.83) * 0.63)
		for joint: String in sw:
			(_wright.joints[joint] as Node3D).rotation_degrees = Figure.POSES.strike[joint] + sw[joint]
	_cast_round(hour)
	Weather.duty(_runner, hour < DayCycle.LAMPS_ON, Weather.storm_on(Weather.now(hour)))
	var rigging := Game.quest_done("hook")
	if rigging == _rigging:
		return
	_rigging = rigging
	if _longline == null:
		_make_longline()
	set_fisher_round(_fisher, rigging)
	_longline.visible = rigging


func longline() -> Node3D:
	return _longline


var _caster: Npc
var _cast_net: Node3D
var _cast_line: Node3D


func _casting() -> void:
	var z := 22.0
	var x := Sea.shore_x(z) - 1.48
	_caster = NPC.new()
	_caster.name = "NetFisher"
	_caster.npc_id = "net_fisher"
	_caster.solid = false
	_caster.talkable = false
	_caster.look = {"cloth": "chiton_dark", "beard": 1, "hair": 1}
	_caster.position = Vector3(x, Topo.mesh_height(Vector2(x, z)), z)
	_caster.rotation.y = -PI / 2
	_caster.pose = "carry"
	add_child(_caster)
	var net := MeshKit.new()
	var centre := Vector3(0, 0.19, 0)
	for i in 16:
		var a := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 16)
		var b := Vector3.RIGHT.rotated(Vector3.UP, (i + 1) * TAU / 16)
		net.tri("net", centre, a, b, Vector2.ZERO, Vector2(a.x, a.z), Vector2(b.x, b.z))
		net.tri("net", centre, b, a, Vector2.ZERO, Vector2(b.x, b.z), Vector2(a.x, a.z))
		net.box("lead", a, Vector3(0.055, 0.05, 0.055))
		Props.beam_chain(net, "basket", [a, b], 0.024)
	_cast_net = net.build("CastNet")
	add_child(_cast_net)
	var line := MeshKit.new()
	line.box("basket", Vector3.UP * 0.5, Vector3(0.016, 1, 0.016))
	_cast_line = line.build("HandLine")
	add_child(_cast_line)


func _cast_round(hour: float) -> void:
	Weather.duty(_caster, hour < DayCycle.LAMPS_ON, Weather.storm_on(Weather.now(hour)))
	var t := fposmod(Sea.clock, 13.0)
	var camera := get_viewport().get_camera_3d()
	var nearby := not camera or camera.global_position.distance_squared_to(_caster.position) < 3600
	_cast_net.visible = _caster.visible and nearby and t < 10.0
	_cast_line.visible = _cast_net.visible
	if not _cast_net.visible:
		return
	var launch := clampf(t / 1.1, 0, 1)
	var haul := smoothstep(5.2, 10.0, t)
	var u := launch * (1.0 - haul)
	var reach := sin(launch * PI) * 24.0 + sin(t * 7.0) * haul * 12.0
	for arm: String in ["l_shoulder", "r_shoulder"]:
		var joint: Node3D = _caster.joints[arm]
		joint.rotation_degrees.x = Figure.POSES.carry[arm].x + reach
	var start: Vector3 = _caster.joints.l_elbow.global_transform * Vector3(0, -0.3, 0)
	var target := _caster.position + Vector3.RIGHT * 4.65
	var at := start.lerp(target, u)
	var surface := Sea.height_at(at.x, at.z)
	at.y = maxf(surface - 0.08, lerpf(start.y, surface - 0.08, u)) + launch * (1.0 - launch) * 4.8
	_cast_net.position = at
	_cast_net.scale = Vector3.ONE * (0.08 + 1.25 * u * (1.0 - 0.64 * smoothstep(2, 7, t)))
	var tip := at + Vector3.UP * _cast_net.scale.y * 0.19
	_cast_line.transform = Props.align_y(start, tip)
	_cast_line.scale.y = maxf(0.001, start.distance_to(tip))
