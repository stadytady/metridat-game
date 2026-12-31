class_name Crossroads
extends District
## The crossroads by Phormion's door (Street.CROSSING), where a terrace lane goes
## through the Street of Jars: the life that gathers where two ways meet.
##
## The barber, in the gap the crossing left on the north side, against the side
## wall of the next house up the street: a man on a stool facing the street
## (people get shaved where they can watch who goes by), Simias standing behind
## him with the razor, another waiting his turn on a bench by the wall. Simias
## talks; nobody here has a body (the ground by the lane stays open). They go
## home at the town's dusk (DayCycle.LAMPS_ON) and under cover from rain
## (Weather.duty: only while the player is not looking).
##
## Children drive a hoop up and down the lane, right across the street: a boy
## running behind it with his stick, a smaller one chasing him. The hoop (the
## Greek trochos, a bronze ring driven with a stick, on many vase paintings)
## rolls ahead of him by the distance it covers; nobody has a body here either.
##
## A herm stands on the south corner, between the lane and the house to the
## east, facing the crossing: Hermes of the ways, with what passers-by leave
## him - a bowl with figs and a cake at his feet, a heap of stones beside him
## that grows by one stone from each traveller, and a clay lamp on the plinth
## that is lit with the town's own lamps (DayCycle.LAMPS_ON).
##
## A traveller comes up the street now and then, a stone picked up on the way
## in his hand: at the herm he bends to lay it on the heap, lifts his right hand
## to the god, and goes on west; on the way back he passes without stopping.

const NPC := preload("res://scripts/npc/npc.gd")

## The stool of the man being shaved, in the open ground west of the lane.
const CHAIR := Vector2(-49.4, -4.6)
## How far behind the stool the barber stands, so his hands are at the man's head.
const BEHIND := 0.55
## The waiting man's bench, along the side wall of the house to the west
## (its wall at x -50.88), and how he faces: east, towards the lane.
const BENCH := Vector2(-50.5, -6.3)
const BENCH_LEN := 1.2
## Stool and bench heights: the hips of "shaved" and "sit_think" (Figure.SEAT).
const STOOL_H := 0.44
const BENCH_H := 0.32

## The children's run, down the lane from the north, over the paving at the
## crossing and on down the lane to the south: points on the lane's middle
## (Backdrop.lanes), the paving crossed straight.
const HOOP_RUN := Topo.CROSSING_RUN
## A point every STEP m along it, so they follow the lane's bend.
const HOOP_STEP := 1.0
## How fast they run, and how long they stop to turn at either end.
const HOOP_SPEED := 1.5
const HOOP_TURN := 1.2
## The hoop: its radius, and how far ahead of the boy it rolls.
const HOOP_R := 0.3
const HOOP_AHEAD := 1.05
## How far behind the boy the small one starts, in route points, and how far
## to the side of him he runs (to the right going south): there and back, they
## pass each other at the turn, side by side.
const CHASE := 2
const CHASE_SIDE := 0.45
const CHILD_SCALES := [0.7, 0.6]

## The herm: where it stands, the point it faces (the middle of the crossing),
## its height, and the stone heap at its side (local x of the herm).
const HERM := Vector2(-44.6, 3.5)
const HERM_FACES := Vector2(-46.9, 0.4)
const HERM_H := 1.35
const HEAP_SIDE := 0.55
## The traveller's way: [x, z, pose, pause s, faces the herm]. Along the south
## edge of the paving (TRAVEL_LANE m off its middle) from the east, up to the
## herm's front, on west and back; the stone goes in his hand as he leaves the
## paving (STONE_UP) and onto the heap after he bends (STONE_DOWN).
const TRAVEL_LANE := 1.5
const TRAVEL_EAST := -38.0
const TRAVEL_WEST := -52.5
const STONE_UP := 1
const STONE_DOWN := 2
## How far before the herm's plinth he stands.
const BEFORE_HERM := 0.75
## Simias strops his razor every this many seconds while he works.
const STROP_EVERY := 11.0

var _people: Array[Npc] = []
var _traveller: Npc
var _stone: Node3D
var _herm_lamp: Node3D
var _herm_light: OmniLight3D
var _race_left := 0.0
var _kids: Array[Npc] = []
var _hoop: Node3D
var _stick: Node3D
var _roll := 0.0
var _hoop_at := Vector3.INF
var _rolling := false
var _rattle: AudioStreamPlayer3D
var _strop: AudioStreamPlayer3D
var _t := 0.0
var _barber: Npc
var _atm: Node


## Where the man being shaved looks: out over the street.
static func chair_faces() -> Vector3:
	return Vector3(CHAIR.x, 0, CHAIR.y + 5.0)


static func _ground(p: Vector2) -> float:
	return Topo.terrain(p.x, p.y)


## The barber's place: straight behind the stool, as the man faces.
static func barber_pos() -> Vector2:
	var to := Vector2(chair_faces().x, chair_faces().z) - CHAIR
	return CHAIR - to.normalized() * BEHIND


func _ready() -> void:
	add_to_group(&"crossroads")
	_atm = get_parent().get_node_or_null("Atmosphere")
	var kit := MeshKit.new()
	_barbers(kit)
	_children()
	_herm(kit)
	_travellers()
	var mesh := kit.build("Crossroads")
	mesh.set_meta(&"focus", Vector3(CHAIR.x, _ground(CHAIR), CHAIR.y))
	add_child(mesh)


## A person of the corner; `talk` names their dialogue if they talk (set before
## they enter the tree: Npc._ready puts up the marker and the ray's layer).
func _person(id: String, at: Vector2, y: float, faces: Vector3, pose: String, look: Dictionary, talk := "") -> Npc:
	var n: Npc = NPC.new()
	n.name = id.capitalize().replace(" ", "")
	n.npc_id = id
	n.name_key = "NPC_SAILOR_NAME"
	n.pose = pose
	n.look = look
	n.talkable = talk != ""
	if n.talkable:
		n.name_key = "NPC_%s_NAME" % id.to_upper()
		n.dialogue = load("res://data/dialogues/%s.dialogue" % talk) as DialogueResource
		n.stops_for_player = false
	n.solid = false
	n.position = Vector3(at.x, y, at.y)
	n.rotation.y = StreetLife.face(n.position, faces)
	add_child(n)
	_people.append(n)
	return n


func _barbers(kit: MeshKit) -> void:
	var g := _ground(CHAIR)
	var faces := chair_faces()
	# the stool and the man on it, a cloth over his chest
	kit.box("wood", Vector3(CHAIR.x, g + STOOL_H / 2.0, CHAIR.y), Vector3(0.38, STOOL_H, 0.34), ["bottom"])
	var client := _person("barber_client", CHAIR, g, faces, "shaved", {"beard": 2, "hair": 1, "cloth": "chiton_ochre"})
	var cloth := MeshInstance3D.new()
	var ck := MeshKit.new()
	ck.box("sail", Vector3(0, -0.08, -0.13), Vector3(0.4, 0.32, 0.03), [])
	cloth.mesh = ck.commit()
	(client.joints["chest"] as Node3D).add_child(cloth)
	# Simias behind him, the razor in his right hand
	var bp := barber_pos()
	var n := _person("barber", bp, _ground(bp), faces, "shave", {"beard": 1, "hair": 2, "cloth": "chiton_blue"}, "barber")
	_barber = n
	_strop = AudioStreamPlayer3D.new()
	_strop.name = "Strop"
	_strop.stream = preload("res://assets/audio/strop.wav")
	_strop.unit_size = 2.0
	_strop.max_distance = 14.0
	_strop.volume_db = -12.0
	_strop.position = Vector3(bp.x, _ground(bp) + 1.1, bp.y)
	add_child(_strop)
	var razor := MeshInstance3D.new()
	var rk := MeshKit.new()
	rk.box("bronze", Vector3(0, 0, -0.06), Vector3(0.012, 0.035, 0.1), [])
	razor.mesh = rk.commit()
	razor.name = "Razor"
	razor.position = Vector3(0, -0.3, 0)
	(n.joints["r_elbow"] as Node3D).add_child(razor)
	# the basin on a three-legged stand at his side, water for the blade
	var side := Vector3(faces.x - CHAIR.x, 0, faces.z - CHAIR.y).normalized().cross(Vector3.UP)
	var stand := Vector3(bp.x, 0, bp.y) - side * 0.55
	stand.y = _ground(Vector2(stand.x, stand.z))
	for i in 3:
		var a := TAU * i / 3.0
		kit.box("wood", stand + Vector3(cos(a) * 0.1, 0.32, sin(a) * 0.1), Vector3(0.03, 0.64, 0.03), ["bottom"])
	kit.lathe("bronze", PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.17, 0.08)]), 10, stand + Vector3(0, 0.64, 0), 1.0, true, "dark", true)
	# his turn next: a bench along the wall, a man on it
	var bg := _ground(BENCH)
	kit.box("wood", Vector3(BENCH.x, bg + BENCH_H - 0.03, BENCH.y), Vector3(0.34, 0.06, BENCH_LEN), [])
	for dz: float in [-0.45, 0.45]:
		kit.box("limestone", Vector3(BENCH.x, bg + (BENCH_H - 0.06) / 2.0, BENCH.y + dz), Vector3(0.28, BENCH_H - 0.06, 0.14), ["bottom"])
	var seat := Vector2(BENCH.x + 0.1, BENCH.y)
	_person("barber_waiting", seat, bg, Vector3(seat.x + 5.0, 0, seat.y), "sit_think", {"beard": 2, "hair": 1, "old": true, "cloth": "chiton_dark"})


## The children's run there and back as one loop of points (the far end once,
## the near end once), each point a step apart; `side` m to the right of the
## lane's middle, as one runs south.
static func hoop_route(side := 0.0) -> PackedVector3Array:
	var flat := PackedVector2Array()
	for i in HOOP_RUN.size() - 1:
		var a: Vector2 = HOOP_RUN[i]
		var b: Vector2 = HOOP_RUN[i + 1]
		var n := maxi(1, roundi(a.distance_to(b) / HOOP_STEP))
		for k in n:
			flat.append(a.lerp(b, float(k) / n))
	flat.append(HOOP_RUN[-1])
	var down := PackedVector3Array()
	for i in flat.size():
		var dir := (flat[mini(i + 1, flat.size() - 1)] - flat[maxi(i - 1, 0)]).normalized()
		var p := flat[i] + Vector2(-dir.y, dir.x) * side
		down.append(Vector3(p.x, Topo.surface(p.x, p.y), p.y))
	var loop := down.duplicate()
	for i in range(down.size() - 2, 0, -1):
		loop.append(down[i])
	return loop


## The index in hoop_route() of the far (south) end, where they turn back.
static func hoop_far() -> int:
	return (hoop_route().size() + 2) / 2 - 1


## Where the hoop rolls for a boy standing at `at` and running along `fwd`.
static func hoop_pos(at: Vector3, fwd: Vector3) -> Vector3:
	var flat := Vector3(fwd.x, 0, fwd.z).normalized() * HOOP_AHEAD * float(CHILD_SCALES[0])
	var c := at + flat
	c.y = Topo.surface(c.x, c.z) + HOOP_R
	return c


func _children() -> void:
	var far := hoop_far()
	for i in 2:
		var loop := hoop_route(CHASE_SIDE * i)
		var start := posmod(CHASE - i * CHASE, loop.size())  # the boy ahead, the small one behind
		var pts := PackedVector3Array()
		var pauses := PackedFloat32Array()
		var home := loop[start]
		for k in loop.size():
			var j := (start + k) % loop.size()
			pts.append(loop[j] - home)
			pauses.append(HOOP_TURN if j == 0 or j == far else 0.0)
		var n: Npc = NPC.new()
		n.name = "HoopChild%d" % i
		n.npc_id = "hoop_child_%d" % i
		n.name_key = "NPC_SAILOR_NAME"
		n.look = [{"beard": 0, "hair": 0, "cloth": "chiton"}, {"beard": 0, "hair": 1, "cloth": "chiton_blue"}][i]
		n.figure_scale = CHILD_SCALES[i]
		n.solid = false
		n.talkable = false
		n.stops_for_player = false
		n.patrol = pts
		n.patrol_pauses = pauses
		n.patrol_poses = PackedStringArray(["stand"])
		n.patrol_speed = HOOP_SPEED
		n.follow_ground = true
		n.position = home
		if i == 0:
			n.carrying = true
			n.carry_pose = "hoop"
			n.pose = "hoop"
		var next := loop[(start + 1) % loop.size()]
		n.rotation.y = StreetLife.face(home, next)
		add_child(n)
		_people.append(n)
		_kids.append(n)
	# the hoop, a ring of short bronze staves round its axle (local x)
	var hk := MeshKit.new()
	var segs := 12
	for k in segs:
		var a := TAU * (k + 0.5) / segs
		var c := Vector3(0, sin(a), cos(a)) * HOOP_R
		hk.xform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - a), c)  # each stave along the rim
		hk.box("bronze", Vector3.ZERO, Vector3(0.02, 0.025, TAU * HOOP_R / segs + 0.01), [])
	_hoop = MeshInstance3D.new()
	_hoop.name = "Hoop"
	(_hoop as MeshInstance3D).mesh = hk.commit()
	add_child(_hoop)
	var sk := MeshKit.new()
	sk.box("wood", Vector3(0, 0, -0.5), Vector3(0.025, 0.025, 1.0), [])
	_stick = MeshInstance3D.new()
	_stick.name = "HoopStick"
	(_stick as MeshInstance3D).mesh = sk.commit()
	add_child(_stick)
	_rattle = AudioStreamPlayer3D.new()
	_rattle.name = "Rattle"
	_rattle.stream = preload("res://assets/audio/hoop.wav")
	_rattle.unit_size = 2.0
	_rattle.max_distance = 16.0
	_rattle.volume_db = -14.0
	_hoop.add_child(_rattle)
	_drive(0.0)


## The boy's hand, at the end of his right forearm.
func _hand() -> Vector3:
	return (_kids[0].joints["r_elbow"] as Node3D).global_transform * Vector3(0, -0.3, 0)


## Keep the hoop rolling ahead of the boy and the stick from his hand to its
## back: turned by the distance it covers, as a wheel is.
func _drive(delta: float) -> void:
	var boy := _kids[0]
	_hoop.visible = boy.visible
	_stick.visible = boy.visible
	if not boy.visible:
		_rolls(false)
		return
	var fwd := -boy.global_transform.basis.z
	var at := hoop_pos(boy.global_position, fwd)
	if _hoop_at != Vector3.INF:
		var moved := at - _hoop_at
		_roll += moved.dot(Vector3(fwd.x, 0, fwd.z).normalized()) / HOOP_R
		if delta > 0.0:
			_rolls(rolling(Vector2(moved.x, moved.z).length() / delta))
	_hoop_at = at
	var yaw := atan2(-fwd.x, -fwd.z)
	_hoop.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -_roll), at)
	# the stick touches the back of the hoop, a little below its middle
	var touch := at - Vector3(fwd.x, 0, fwd.z).normalized() * HOOP_R * 0.85 + Vector3(0, -0.05, 0)
	var hand := _hand()
	var span := hand.distance_to(touch)
	if span > 0.05:
		var b := Basis.looking_at(touch - hand, Vector3.UP)
		b.z *= span  # the 1 m stick drawn out along its own length
		_stick.global_transform = Transform3D(b, hand)


## Whether the hoop rattles: rolling at a run, not swung round at the turn.
static func rolling(speed: float) -> bool:
	return speed > HOOP_SPEED * 0.5


## Whether a stropping falls between two moments of the barber's clock.
static func strops(t0: float, t1: float) -> bool:
	return floori(t1 / STROP_EVERY) != floori(t0 / STROP_EVERY)


func _rolls(on: bool) -> void:
	if on == _rolling:
		return
	_rolling = on
	if on:
		_rattle.play(randf() * 1.5)
		Game.caption("CAP_HOOP", _hoop.global_position, 12.0)
	else:
		_rattle.stop()


func rattling() -> bool:
	return _rolling


func strop_player() -> AudioStreamPlayer3D:
	return _strop


func hoop() -> Node3D:
	return _hoop


func stick() -> Node3D:
	return _stick


func children() -> Array[Npc]:
	return _kids


## Which way the herm faces (+z of its frame), and its frame.
static func herm_facing() -> Vector3:
	return Vector3(HERM_FACES.x - HERM.x, 0, HERM_FACES.y - HERM.y).normalized()


static func herm_frame() -> Transform3D:
	var at := Vector3(HERM.x, Topo.terrain(HERM.x, HERM.y), HERM.y)
	return Arch.frame(at, Vector3.UP.cross(herm_facing()))


## Where the lamp sits: on the plinth's front ledge, before the pillar.
static func herm_lamp_pos() -> Vector3:
	return herm_frame() * Vector3(0, HERM_H * 0.1, HERM_H * 0.22 * 0.72)


## Whether it burns: with the town's lamps.
static func herm_lamp_lit(hour: float) -> bool:
	return hour >= DayCycle.LAMPS_ON


func _herm(kit: MeshKit) -> void:
	var xf := herm_frame()
	Arch.herm(kit, xf, HERM_H)
	var foot := HERM_H * 0.22 * 0.9 + 0.12  # just in front of the plinth
	# a bowl on the ground with figs and a round cake in it
	kit.xform = xf
	kit.lathe("clay", PackedVector2Array([Vector2(0.04, 0.0), Vector2(0.11, 0.05), Vector2(0.12, 0.06)]), 10,
			Vector3(-0.12, 0, foot), 1.0, true, "clay", true)
	for f: Vector3 in [Vector3(-0.16, 0.06, foot), Vector3(-0.1, 0.06, foot + 0.04), Vector3(-0.11, 0.065, foot - 0.04)]:
		kit.box("dark", f, Vector3(0.04, 0.04, 0.04), [])  # ripe figs
	kit.lathe("bread", PackedVector2Array([Vector2(0.07, 0.0), Vector2(0.07, 0.02), Vector2(0.0, 0.03)]), 10,
			Vector3(0.14, 0, foot - 0.02), 1.0, true, "bread", false)
	# the stone heap beside him: each traveller adds one
	var rng := RandomNumberGenerator.new()
	rng.seed = 5600
	for i in 14:
		var r := 0.32 * (1.0 - i / 15.0)
		var a := rng.randf() * TAU
		var size := Vector3(0.17, 0.12, 0.14) * rng.randf_range(0.75, 1.15)
		var c := Vector3(HERM_H * 0.22 * 0.9 + HEAP_SIDE + cos(a) * r, i * 0.025 + size.y * 0.4, sin(a) * r)
		kit.xform = xf * Transform3D(Basis(Vector3.UP, rng.randf() * TAU), c)
		kit.box("rock", Vector3.ZERO, size, [])
	kit.xform = xf
	kit.xform = Transform3D.IDENTITY
	# the lamp, its nozzle along the ledge (out over the edge it would overhang)
	var at := herm_lamp_pos()
	var mi := MeshInstance3D.new()
	mi.name = "HermLamp"
	mi.mesh = Props.build("oil_lamp").commit()
	mi.transform = Transform3D(xf.basis * Basis(Vector3.UP, -PI / 2.0), at)
	add_child(mi)
	_herm_lamp = mi
	var o := OmniLight3D.new()
	o.name = "HermLight"
	o.position = mi.transform * Vector3(0, 0.05, -0.097)
	o.light_color = Color(1, 0.62, 0.3)
	o.omni_range = 3.5
	o.set_script(preload("res://scripts/world/flicker.gd"))
	o.base_energy = 0.8
	o.amount = 0.3
	o.visible = false
	var fk := MeshKit.new()
	fk.box("flame", Vector3.ZERO, Vector3(0.025, 0.05, 0.025), [])
	var flame := MeshInstance3D.new()
	flame.mesh = fk.commit()
	o.add_child(flame)
	add_child(o)
	_herm_light = o


## Where the traveller stands at the herm: before its plinth, facing it.
static func at_herm() -> Vector2:
	var f := herm_facing()
	return HERM + Vector2(f.x, f.z) * (HERM_H * 0.22 * 0.9 + BEFORE_HERM)


## The traveller's way, as [point, pose, pause, faces-the-herm].
static func travel_route() -> Array:
	var east := Vector2(TRAVEL_EAST, Topo.street_z(TRAVEL_EAST) + TRAVEL_LANE)
	var by := Vector2(at_herm().x + 0.3, Topo.street_z(at_herm().x + 0.3) + TRAVEL_LANE)
	var h := at_herm()
	var on := Vector2(-47.8, Topo.street_z(-47.8) + TRAVEL_LANE)
	var west := Vector2(TRAVEL_WEST, Topo.street_z(TRAVEL_WEST) + TRAVEL_LANE)
	return [
		[east, "stand", 6.0, false],
		[by, "walk", 0.0, false],
		[h, "pick", 2.2, true],
		[h + Vector2(0.02, 0.02), "adore", 3.0, true],
		[on, "walk", 0.0, false],
		[west, "stand", 7.0, false],
		[on, "walk", 0.0, false],
		[by, "walk", 0.0, false],
	]


func _travellers() -> void:
	var route := travel_route()
	var home: Vector2 = route[0][0]
	var y := Topo.surface(home.x, home.y)
	var pts := PackedVector3Array()
	var poses := PackedStringArray()
	var pauses := PackedFloat32Array()
	var faces := PackedFloat32Array()
	var f := herm_facing()
	var to_herm := rad_to_deg(atan2(f.x, f.z))  # facing -f: atan2(-(-f.x), -(-f.z))
	for r: Array in route:
		var p: Vector2 = r[0]
		pts.append(Vector3(p.x - home.x, 0, p.y - home.y))
		poses.append(r[1])
		pauses.append(r[2])
		faces.append(to_herm if r[3] else NAN)
	var n: Npc = NPC.new()
	n.name = "Traveller"
	n.npc_id = "herm_traveller"
	n.name_key = "NPC_SAILOR_NAME"
	n.look = {"beard": 2, "hair": 1, "cloth": "chiton_dark"}
	n.solid = false
	n.talkable = false
	n.stops_for_player = false
	n.patrol = pts
	n.patrol_poses = poses
	n.patrol_pauses = pauses
	n.patrol_faces = faces
	n.patrol_speed = 0.75
	n.follow_ground = true
	n.position = Vector3(home.x, y, home.y)
	n.rotation.y = -PI / 2.0  # facing west, up the street
	add_child(n)
	_people.append(n)
	_traveller = n
	var sk := MeshKit.new()
	sk.box("rock", Vector3.ZERO, Vector3(0.08, 0.06, 0.07), [])
	_stone = MeshInstance3D.new()
	_stone.name = "Stone"
	(_stone as MeshInstance3D).mesh = sk.commit()
	_stone.position = Vector3(0, -0.32, -0.03)
	_stone.visible = false
	(n.joints["r_elbow"] as Node3D).add_child(_stone)
	n.departed.connect(_on_traveller_departed)


func _on_traveller_departed(i: int) -> void:
	if i == STONE_UP:
		_stone.visible = true
	elif i == STONE_DOWN:
		_stone.visible = false


func traveller() -> Npc:
	return _traveller


func stone() -> Node3D:
	return _stone


func herm_light() -> OmniLight3D:
	return _herm_light


func herm_lamp() -> Node3D:
	return _herm_lamp


## The tip of the razor, at the man's cheek.
func razor_tip() -> Vector3:
	var razor: Node3D = (_barber.joints["r_elbow"] as Node3D).get_node("Razor")
	return razor.global_transform * Vector3(0, 0, -0.11)


func barber() -> Npc:
	return _barber


func people() -> Array[Npc]:
	return _people


func _hour() -> float:
	return float(_atm.t) if _atm != null else Game.time_target()


func race() -> void:
	_race_left = 4.0
	for child in _kids:
		child.patrol_speed = HOOP_SPEED * 1.45


func _process(delta: float) -> void:
	if _race_left > 0.0:
		_race_left -= delta
		if _race_left <= 0.0:
			for child in _kids:
				child.patrol_speed = HOOP_SPEED
	var hour := _hour()
	var work := StreetLife.at_work(hour)
	var cover := Weather.sheltering(Weather.now(hour))
	for p: Npc in _people:
		Weather.duty(p, work, cover)
	_drive(delta)
	var t0 := _t
	_t += delta
	# the barber turns from the man's face to his strap now and then
	if _barber.visible and strops(t0, _t):
		_strop.play()
		Game.caption("CAP_STROP", _strop.global_position, 10.0)
	_herm_light.visible = herm_lamp_lit(hour)
