class_name LaneFolk
extends Node3D
## The people of the back streets (built by Backdrop, which keeps the houses):
## workers at their doorsteps by day, walkers on the terrace streets, the dog and
## the hens of a crossing, and the watchman who only comes out once the lamps are
## lit. Where each one stands is a static function, read by the tests too.

const BD := preload("res://scripts/world/backdrop.gd")

## Backdrop's plan of the houses, set before the node enters the tree.
var plan: Array = []
var atm: Node
## Who works at a doorstep by day and goes in at dusk, who keeps walking, and the
## one man who only comes out once the lamps are lit.
var _porch_people: Array[Npc] = []
var _walker_people: Array[Npc] = []
var _watchman: Npc
var _night := false


func _ready() -> void:
	_walkers()
	_porches(plan)
	_animals(plan)
	_watchman_at(plan)


func _process(_delta: float) -> void:
	# Night in the back streets: the looms and the baskets are carried in, half
	# the walkers go home, and the watchman comes out with his lantern.
	var hour: float = atm.t if atm else 0.0
	var night := hour >= WallLamp.DUSK
	if night == _night:
		return
	_night = night
	for p: Npc in _porch_people:
		p.visible = not night
	for i in _walker_people.size():
		_walker_people[i].visible = not night or i % 2 == 0
	if _watchman != null:
		_watchman.visible = night


## The watchman's lantern: horn panes (size), and the cone it throws down.
const LANTERN_PANES := Vector3(0.12, 0.17, 0.12)
const LANTERN_RANGE := 5.0
const LANTERN_ANGLE := 62.0

## People going about their business on the terrace BD.streets: each walks a length
## of one street and comes back, so somebody crosses a back lane now and then and
## the eye catches movement away from the main street. The routes are cut out of
## the BD.streets' own polylines, so a walker follows the contour and never takes a
## shortcut through a house. [{"points": Array[Vector3], "key": String}]
static func walker_routes() -> Array:
	var out := []
	var runs := BD.streets()
	if runs.size() < BD.TERRACES_X.size():
		return out
	var houses := BD.plan()
	# one walker on each of the first WALKERS.size() BD.streets, alternating the
	# south and the north half of the slope, kept off the walked main street and
	# off any stretch where a house has been built across the street's line
	for k in mini(runs.size(), WALKERS.size()):
		var run: PackedVector2Array = runs[k]
		if run.size() < 30:
			continue
		var start := 4 + (k % 3) * 3 if k % 2 == 0 else run.size() - 18 - (k % 3) * 2
		var picked := -1
		for shift in range(0, 12, 3):
			var a := start + (shift if k % 2 == 0 else -shift)
			if a < 2 or a + 10 > run.size() - 2:
				continue
			var clear := true
			for i in range(a, a + 10):
				if Topo.is_reserved(run[i].x, run[i].y, 1.5) or BD.on_house(houses, run[i].x, run[i].y, 0.3):
					clear = false
					break
			if clear:
				picked = a
				break
		if picked < 0:
			continue
		var there: Array[Vector3] = []
		for i in range(picked, picked + 10):
			var p := run[i]
			there.append(Vector3(p.x, Topo.surface(p.x, p.y), p.y))
		var points: Array[Vector3] = there.duplicate()
		for i in range(there.size() - 2, -1, -1):
			points.append(there[i])
		out.append({"points": points, "key": "walker%d" % k, "kind": k})
	return out


## Who walks the terrace BD.streets: what they look like, what they carry and how
## fast they go. A street of identical grey men reads as a crowd scene; these
## are neighbours on errands. load: "" (empty hands), "hydria" or "basket" on
## the head, "amphora" in the arms.
const WALKERS := [
	{"look": {"woman": true, "kerchief": "chiton_dark", "skirt": "long", "cloth": "chiton_red"}, "load": "hydria", "speed": 0.4, "scale": 0.96},
	{"look": {"beard": 2, "hair": 1, "cloth": "chiton"}, "load": "amphora", "speed": 0.38, "scale": 1.0},
	{"look": {"woman": true, "kerchief": "cloth", "skirt": "long", "cloth": "chiton_ochre"}, "load": "basket", "speed": 0.44, "scale": 0.94},
	{"look": {"beard": 2, "hair": 2, "cloth": "chiton_dark"}, "load": "", "speed": 0.3, "scale": 0.97},
	{"look": {"beard": 0, "hair": 0, "cloth": "chiton_blue"}, "load": "", "speed": 0.62, "scale": 0.72},
	{"look": {"beard": 1, "hair": 0, "cloth": "chiton_ochre"}, "load": "", "speed": 0.5, "scale": 1.02},
	{"look": {"woman": true, "kerchief": "chiton_dark", "skirt": "long", "cloth": "chiton_blue"}, "load": "hydria", "speed": 0.42, "scale": 0.95},
	{"look": {"beard": 1, "hair": 1, "cloth": "chiton_red"}, "load": "amphora", "speed": 0.4, "scale": 0.99},
]


## The workshops that spill out of the houses into the BD.lanes: a woman at a
## warp-weighted loom, a man weaving a basket in his doorway, a child sitting on
## a step. One house here and there carries a scene, and the scene keeps to the
## wall side of the lane so there is still room to walk past.
## [{pos, kind, yaw}]
const PORCH_KINDS := ["loom", "baskets", "child", "quern", "elder", "talk"]
const PORCH_MAX := 10
## How far into the lane a scene may stand: a lane is 1.8 m across and the wall
## is 1.3 m off its centre.
const PORCH_OUT := 0.3

static func porch_scenes(houses: Array) -> Array:
	var out := []
	var walls := BD.terrace_walls(houses)
	for hs: Dictionary in houses:
		if out.size() >= PORCH_MAX:
			break
		var seed := hash(int(hs.opts.get("seed", 0)) * 23 + 7)
		if posmod(seed, 5) != 0:
			continue
		if Topo.is_reserved(hs.pos.x, hs.pos.y, 3.0):
			continue
		var dx := porch_x(hs)
		if is_nan(dx):
			continue
		var basis := Basis.from_euler(Vector3(0, hs.yaw, 0))
		var at := Vector3(hs.pos.x, 0, hs.pos.y) + basis * Vector3(dx, 0, hs.d / 2.0 + PORCH_OUT)
		if BD.terrace_wall_distance(walls, Vector2(at.x, at.z)) < PORCH_WALL_CLEAR:
			continue  # down in the trough behind a retaining wall, out of sight
		at.y = Topo.surface(at.x, at.z)
		out.append({"pos": at, "kind": PORCH_KINDS[out.size() % PORCH_KINDS.size()], "yaw": hs.yaw, "x": dx})
	return out


## The people of a porch scene, as data: where each sits or stands, which way
## they face, their pose and look, and the seat under them (0: none). Workers
## face their work at the wall; the child, the old man and the gossips face the
## lane. Heights are the ground's at each one's own spot, so a sloping lane
## neither sinks a seat nor leaves it floating.
## [{pos, faces (a point they look at), pose, look, scale, seat}]
static func porch_people(s: Dictionary) -> Array:
	var yaw := float(s.yaw)
	var out_dir := Basis.from_euler(Vector3(0, yaw, 0)) * Vector3(0, 0, 1)
	var along := Basis.from_euler(Vector3(0, yaw, 0)) * Vector3(1, 0, 0)
	var at: Vector3 = s.pos
	var people := []
	var add := func(p: Vector3, faces: Vector3, pose: String, look: Dictionary, scale: float, seat: float) -> void:
		p.y = Topo.surface(p.x, p.z)
		people.append({"pos": p, "faces": faces, "pose": pose, "look": look, "scale": scale, "seat": seat})
	match String(s.kind):
		"loom":
			add.call(at + out_dir * 0.6, at, "weave",
					{"woman": true, "kerchief": "cloth", "skirt": "long", "cloth": "chiton_blue"}, 1.0, Figure.SEAT["weave"] - 0.04)
		"baskets":
			add.call(at + out_dir * 0.4, at, "mender", {"beard": 1, "hair": 2, "cloth": "chiton"}, 1.0, Figure.SEAT["mender"] - 0.03)
		"child":
			add.call(at + out_dir * 0.1, at + out_dir * 3.0, "sit", {"beard": 0, "hair": 0, "cloth": "chiton_ochre"}, 0.62, 0.0)
		"quern":
			# kneeling over the saddle quern at the wall, pushing the rubbing stone
			add.call(at + out_dir * 0.62, at, "stoke",
					{"woman": true, "kerchief": "chiton_dark", "skirt": "long", "cloth": "chiton_ochre"}, 0.97, 0.0)
		"elder":
			add.call(at + out_dir * 0.05, at + out_dir * 3.0, "sit_think", {"beard": 2, "hair": 1, "cloth": "chiton_dark"}, 0.98,
					Figure.SEAT["sit_think"] - 0.02)
		_:
			# two neighbours by the door, turned to each other
			var a := at + out_dir * 0.35 + along * 0.45
			var b := at + out_dir * 0.35 - along * 0.45
			add.call(a, b, "stand", {"woman": true, "kerchief": "cloth", "skirt": "long", "cloth": "chiton_red"}, 0.96, 0.0)
			add.call(b, a, "think", {"woman": true, "kerchief": "chiton_dark", "skirt": "long", "cloth": "chiton_blue"}, 0.94, 0.0)
	return people


## The yaw that turns a figure (it faces -z) from p towards q.
static func face_yaw(p: Vector3, q: Vector3) -> float:
	var d := q - p
	return atan2(-d.x, -d.z)


## Where along a house front its porch scene goes: beside the door, not in
## front of it (the threshold and the steps stand out into the lane there), and
## on the other side from whatever wall_props left by that house. NAN when the
## front is too narrow for both a door and a scene.
static func porch_x(hs: Dictionary) -> float:
	var door := float(hs.opts.get("door_x", 0.0))
	var seed := hash(int(hs.opts.get("seed", 0)) * 7 + 11)
	var prop_side := 1.0 if posmod(seed >> 6, 2) == 0 else -1.0
	var room: float = float(hs.w) / 2.0 - PORCH_EDGE
	for side: float in [-prop_side, prop_side]:
		var x := door + side * PORCH_DOOR_GAP
		if absf(x) <= room:
			return x
	return NAN


## How far a scene keeps from the door's middle, and from a front's corner.
const PORCH_DOOR_GAP := 1.35
## How far a scene keeps from a terrace's retaining wall.
const PORCH_WALL_CLEAR := 1.6
const PORCH_EDGE := 0.75


## Where the watchman walks: along the terrace street at the first crossing
## herm, WATCH_HALF either way of the corner, past the herm and not through it.
## (It used to be six metres straight through the herm's own spot: he has no
## collider, so he walked through the stone, back and forth, all night.) The
## stretch stops where a house, a reserved place or a herm would be in the way.
## Empty when the town has no crossing to stand on.
const WATCH_HALF := 9.0
## How near the herm (a plinth ~0.6 m wide) his line may pass.
const WATCH_HERM_CLEAR := 1.0


static func watch_route(houses: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var herms := BD.crossing_herms(houses)
	if herms.is_empty():
		return out
	var h: Vector3 = herms[0].pos
	var hp := Vector2(h.x, h.z)
	var run := PackedVector2Array()
	var at := -1
	var best := INF
	for r: PackedVector2Array in BD.streets():
		for i in r.size():
			var d := r[i].distance_to(hp)
			if d < best:
				best = d
				run = r
				at = i
	if at < 0:
		return out
	var clear := func(p: Vector2) -> bool:
		if BD.on_house(houses, p.x, p.y, 0.4) or Topo.is_reserved(p.x, p.y, 1.0):
			return false
		for hm: Dictionary in herms:
			var q: Vector3 = hm.pos
			if p.distance_to(Vector2(q.x, q.z)) < WATCH_HERM_CLEAR:
				return false
		return true
	if not clear.call(run[at]):
		return out
	# grow the stretch from the corner both ways while the street is clear
	var reach := ceili(WATCH_HALF / BD.Z_STEP)
	var lo := at
	var hi := at
	while lo - 1 >= maxi(0, at - reach) and clear.call(run[lo - 1]):
		lo -= 1
	while hi + 1 <= mini(run.size() - 1, at + reach) and clear.call(run[hi + 1]):
		hi += 1
	for i in range(lo, hi + 1):
		out.append(Vector3(run[i].x, Topo.surface(run[i].x, run[i].y), run[i].y))
	return out


## The animals of the back BD.streets: a dog asleep by the herm at a crossing, and
## hens scratching about by the lane's well. Both spots are already known to be
## clear of houses and of the BD.lanes, because the herm and the well stand there.
## [{pos, kind}]
static func animal_spots(houses: Array) -> Array:
	var out := []
	var herms := BD.crossing_herms(houses)
	if herms.size() >= 2:
		var at: Vector3 = herms[1].pos + Vector3(1.15, 0, -0.95)
		at.y = Topo.surface(at.x, at.z)
		out.append({"pos": at, "kind": "dog", "yaw": 0.6})
	var well := BD.fountain_at(houses)
	if not well.is_empty():
		var flock_at: Vector3 = well.pos + Vector3(-1.25, 0, 1.05)
		flock_at.y = Topo.surface(flock_at.x, flock_at.z)
		out.append({"pos": flock_at, "kind": "flock", "yaw": 0.0})
	return out


## The dog and the hens. The dog keeps the habits of the one by the stoa (it
## sleeps, breathes, lifts its head); the hens roost at night on their own.
func _animals(houses: Array) -> void:
	for s: Dictionary in animal_spots(houses):
		var at: Vector3 = s.pos
		if String(s.kind) == "dog":
			var dog := Dog.new()
			dog.name = "LaneDog"
			dog.position = at
			dog.scale = Vector3.ONE * 1.1
			dog.rotation.y = float(s.yaw)
			add_child(dog)
			continue
		var birds := [["rooster", true], ["hen", false], ["hen_white", false]]
		for i in birds.size():
			var hen := Chicken.new()
			hen.name = "LaneHen%d" % i
			hen.home = at
			hen.radius = 1.4
			hen.feathers = birds[i][0]
			hen.rooster = birds[i][1]
			add_child(hen)



## The porch scenes: the prop batched into the city mesh, the person on their own
## as an Npc, because they move.
func _porches(houses: Array) -> void:
	var kit := MeshKit.new()
	var i := 0
	for s: Dictionary in porch_scenes(houses):
		var yaw := float(s.yaw)
		var out := Basis.from_euler(Vector3(0, yaw, 0)) * Vector3(0, 0, 1)
		var at: Vector3 = s.pos
		match String(s.kind):
			"loom":
				Arch.loom(kit, Arch.frame(at, out))
			"baskets":
				Arch.basket_work(kit, Arch.frame(at, out))
			"quern":
				# a saddle quern on the ground at the wall, grain heaped at one end
				kit.xform = Arch.frame(at + out * 0.2, out)
				kit.box("limestone", Vector3(0, 0.07, 0), Vector3(0.36, 0.14, 0.62), [])
				kit.box("limestone", Vector3(0, 0.17, 0.05), Vector3(0.18, 0.07, 0.3), [])
				kit.box("bread", Vector3(0, 0.15, -0.22), Vector3(0.24, 0.03, 0.12), [])
				kit.xform = Transform3D.IDENTITY
		for p: Dictionary in porch_people(s):
			if float(p.seat) > 0.0:
				_seat(kit, p.pos, float(p.seat), "wood" if String(s.kind) == "loom" else "limestone")
			_porch_people.append(_porch_npc(p.pos, face_yaw(p.pos, p.faces), String(p.pose), float(p.scale),
					"%s%d" % [String(s.kind).capitalize(), i], p.look))
			i += 1
	add_child(kit.build("Porches"))


## Something to sit on: the poses put the pelvis at a seat height, so a worker
## without one under them hovers.
func _seat(kit: MeshKit, at: Vector3, height: float, mat: String) -> void:
	kit.box(mat, at + Vector3(0, height * 0.5, 0), Vector3(0.36, height, 0.36), [])


func _porch_npc(at: Vector3, yaw: float, pose: String, scale: float, key: String, look: Dictionary = {}) -> Npc:
	var n: Npc = Npc.new()
	n.name = key
	n.npc_id = key
	n.talkable = false
	n.stops_for_player = false
	n.solid = false
	n.pose = pose
	n.look = look
	n.figure_scale = scale
	n.position = at
	n.rotation.y = yaw
	add_child(n)
	return n


## The people on the terrace BD.streets: they walk their stretch and come back, on
## the ground's own height, so a stepped lane does not leave them wading. No
## collider and no lines - they are weather, not furniture, and the scripted
## route never meets them.
func _walkers() -> void:
	# worked out once: each call walks every street against every house (~0.9 s),
	# and calling it per walker cost the web build ~8 s of a frozen splash
	var routes := walker_routes()
	for i in routes.size():
		var route: Dictionary = routes[i]
		var points: Array[Vector3] = route.points
		if points.size() < 4:
			continue
		var n: Npc = Npc.new()
		n.name = "Walker%d" % i
		n.npc_id = String(route.key)
		n.talkable = false
		n.stops_for_player = false
		n.solid = false
		n.follow_ground = true
		var kind: Dictionary = WALKERS[int(route.kind) % WALKERS.size()]
		n.look = kind.look
		n.figure_scale = float(kind.scale)
		n.patrol_speed = float(kind.speed)
		n.patrol_pause = 0.0
		n.position = points[0]
		var offsets := PackedVector3Array()
		for p: Vector3 in points:
			offsets.append(p - points[0])
		n.patrol = offsets
		# a walker walks: no pause at every sample point, only at the two ends,
		# and a plain stand there instead of the actor's declamation
		n.patrol_poses = PackedStringArray(["stand"])
		var pauses := PackedFloat32Array()
		pauses.resize(offsets.size())
		pauses[0] = 1.4
		pauses[offsets.size() - 1] = 1.4
		n.patrol_pauses = pauses
		add_child(n)
		_load(n, String(kind.load))
		_walker_people.append(n)


## What a walker carries, hung on the joint that carries it; the walk keeps the
## carrying arms (Npc.carry_pose) instead of swinging them through the load.
func _load(n: Npc, load: String) -> void:
	if load == "":
		return
	var thing: Node3D
	match load:
		"hydria":
			thing = Props.instance("amphora")
			thing.scale = Vector3.ONE * 0.55
			thing.position = Vector3(0, 0.27, 0.02)
			(n.joints["head"] as Node3D).add_child(thing)
			n.carry_pose = "head_carry"
		"basket":
			var kit := MeshKit.new()
			kit.lathe("basket", PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.2, 0.12), Vector2(0.21, 0.16)]), 8,
					Vector3.ZERO, 2.0, true, "basket")
			for k in 3:
				kit.box("bread", Vector3(-0.06 + k * 0.06, 0.15, 0.0), Vector3(0.07, 0.04, 0.1), [])
			var mi := MeshInstance3D.new()
			mi.mesh = kit.commit()
			mi.position = Vector3(0, 0.24, 0.0)
			(n.joints["head"] as Node3D).add_child(mi)
			thing = mi
			n.carry_pose = "head_carry"
		_:
			thing = Props.instance("amphora")
			thing.scale = Vector3.ONE * 0.75
			thing.position = Vector3(0, 0.05, -0.32)
			(n.joints["chest"] as Node3D).add_child(thing)
			n.carry_pose = "carry"
	thing.name = "Load"
	n.carrying = true


## A watchman with a lantern, out only after dusk: he paces the stretch of street
## by the first crossing herm. The model is an ordinary Npc; the lantern hangs on
## his right hand and throws a pool of light round his feet, so the back
## street has one moving fire in it at night.
func _watchman_at(houses: Array) -> void:
	var route := watch_route(houses)
	if route.size() < 2:
		return
	var n: Npc = Npc.new()
	n.name = "Watchman"
	n.npc_id = "watchman"
	n.talkable = false
	n.stops_for_player = false
	n.solid = false
	n.follow_ground = true
	n.look = {"beard": 1, "hair": 2, "cloth": "chiton_dark"}
	n.position = route[0]
	var offsets := PackedVector3Array()
	for p: Vector3 in route:
		offsets.append(p - route[0])
	n.patrol = offsets
	n.patrol_speed = 0.34
	n.patrol_poses = PackedStringArray(["stand"])
	var pauses := PackedFloat32Array()
	pauses.resize(offsets.size())
	pauses[0] = 3.0
	pauses[offsets.size() - 1] = 3.0
	n.patrol_pauses = pauses
	add_child(n)
	var hand: Node3D = n.joints["r_elbow"]
	hand.add_child(_lantern())
	n.visible = false
	_watchman = n


## The lantern itself: horn panes round the flame under a bronze cap, so it
## lights the stones at his feet and not the walls and the sky over him - Aeneas
## Tacticus (26) has night rounds carry their light screened that way. A spot
## pointing down, not a lamp shining every way.
func _lantern() -> Node3D:
	var root := Node3D.new()
	root.name = "Lantern"
	root.position = Vector3(0, -0.3, 0)
	var kit := MeshKit.new()
	# the ring he holds it by, the cap, the horn panes and the foot
	kit.box("bronze", Vector3(0, 0.02, 0), Vector3(0.015, 0.07, 0.015), [])
	kit.box("bronze", Vector3(0, -0.05, 0), Vector3(0.15, 0.03, 0.15), [])
	kit.box("window_glow", Vector3(0, -0.15, 0), LANTERN_PANES, [])
	kit.box("bronze", Vector3(0, -0.245, 0), Vector3(0.13, 0.02, 0.13), [])
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit()
	root.add_child(mi)
	var light := SpotLight3D.new()
	light.name = "Light"
	light.position = Vector3(0, -0.2, 0)
	light.rotation_degrees = Vector3(-90, 0, 0)  # a spot shines down its -z
	light.light_color = Color(1.0, 0.64, 0.32)
	light.spot_range = LANTERN_RANGE
	light.spot_angle = LANTERN_ANGLE
	light.shadow_enabled = false
	light.set_script(preload("res://scripts/world/flicker.gd"))
	light.base_energy = 2.4
	light.amount = 0.4
	root.add_child(light)
	return root
