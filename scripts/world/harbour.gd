extends District
## A wooden pier out into the strait north of the fisherman's camp, with a
## merchant ship moored alongside and her crew: the skipper, who talks, a
## sailor carrying an amphora up the gangway and another sitting on the edge
## of the deck splicing a rope. Amphorae and sacks wait on the planks. A
## lantern is hung at the pier's end at dusk, as on the ships at anchor.

const NPC := preload("res://scripts/npc/npc.gd")

## The ship lies along the pier's north side (-z), bow out to sea.
const SHIP_GAP := 3.7  # the hull is 2.4 m either side of the keel, the yard about 3.5
## The hull rides low, like a laden merchantman: keel under the sea, rail well
## above it. The model's own floor is its bottom, so a laid deck goes over it at
## DECK_Y: the boat sits in the water and still stays dry inside.
## The model's keel is at its origin (Props.hull: keel at y = 0); the hull
## rides this deep, so its bottom is in the sea and not lying on top of it.
const WATERLINE := -0.5
const DECK_Y := 0.9
## The mooring lines hang slack: this much below the straight line at the middle.
const MOORING_SAG := 0.45
const MOORING_SEGMENTS := 10
## The model's keel, from its mesh bounds: the test keeps it under the sea.
## The keel. -0.67 (the model's lowest point) is the steering oar's blade, not
## the hull: measured by it, ships sat on the water with the whole hull above it.
const HULL_BOTTOM := 0.0
const LANTERN_FROM := DayCycle.LAMPS_ON
## The carrier's round: [x, z, pose, pause s, facing yaw deg or NAN]. He takes
## an amphora from the cargo, goes along the pier behind the skipper (on the
## Swallow's side: the south side is the arriving ship's dockers' lane), up the
## gangway, hands it over the ship's rail, and comes back for the next.
const CARRIER_ROUTE := [
	[81.0, -6.3, "pick", 2.0, 180.0],
	[84.4, -6.35, "walk", 0.0, NAN],
	[85.3, -6.95, "walk", 0.0, NAN],
	[87.86, -6.95, "walk", 0.0, NAN],
	[87.86, -8.7, "pick", 1.6, 0.0],
	[87.86, -6.95, "walk", 0.0, NAN],
	[85.3, -6.95, "walk", 0.0, NAN],
	[84.4, -6.35, "walk", 0.0, NAN],
]
const CARRIER_TAKE := 0
const CARRIER_HAND := 4

var _carrier: Npc
var _carrier_jar: Node3D
## The splicer on the edge, and the same man up at the stern bollard minding the
## line while a storm blows (Weather.storm_on).
var _splicer: Npc
var _minder: Npc
var _storm := 0.0

## Where the anchor stock lies (a find): on the planks by the pier's north edge.
const ANCHOR_FIND := Vector2(76.0, -6.95)

var _ship: Node3D
var _lines: MeshInstance3D
var _line_step := -1
var _gangway_node: Node3D
## While the prologue sails her in, she is out at sea: [position, yaw in radians].
var _under_way: Array = []
var _lantern: OmniLight3D
var _flame: MeshInstance3D
var _atm: Node
var _t := 0.0


static func ship_pos() -> Vector3:
	return Vector3(Topo.pier_x1() - 9.0, WATERLINE, Topo.PIER_Z - Topo.PIER_HALF - SHIP_GAP)


## Where the skipper stands: by the gangway, facing the land.
static func skipper_pos() -> Vector3:
	return Vector3(ship_pos().x + 3.6, Topo.PIER_H, Topo.PIER_Z - 0.3)


func _ready() -> void:
	add_to_group(&"harbour")
	_atm = get_parent().get_node_or_null("Atmosphere")
	var kit := MeshKit.new()
	_pier(kit)
	_cargo(kit)
	add_child(kit.build("Pier"))
	_ship = place("ship", ship_pos(), 0.0)
	for g: GeometryInstance3D in _ship.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	laid_ship_deck(_ship)
	set_furl(_ship, 1.0)  # moored until the prologue sends her out
	_lines = MeshInstance3D.new()
	_lines.name = "MooringLines"
	_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lines)
	_gangway()
	_crew()
	_end_lantern()
	# the lead stock of an anchor on the planks by the north edge, clear of the way along
	spawn_inspectable("anchor_stock", Vector3(ANCHOR_FIND.x, Topo.PIER_H, ANCHOR_FIND.y), 0.0)



func _pier(kit: MeshKit) -> void:
	var x0 := Topo.pier_x0()
	var x1 := Topo.pier_x1()
	var z := Topo.PIER_Z
	var h := Topo.PIER_HALF
	var y := Topo.PIER_H
	kit.solid_box("wood", Vector3((x0 + x1) / 2.0, y - 0.1, z), Vector3(x1 - x0, 0.2, h * 2.0), [])
	# stringers along the sides, a little proud of the planks
	for s: float in [-1.0, 1.0]:
		kit.box("bark", Vector3((x0 + x1) / 2.0, y - 0.15, z + s * (h - 0.05)), Vector3(x1 - x0, 0.22, 0.14), [])
	# piles every 2.5 m, driven into the sand or the sea bed
	var x := x0 + 0.4
	while x < x1:
		for s: float in [-1.0, 1.0]:
			var bottom := minf(Topo.terrain(x, z + s * h), -0.5) - 1.5
			kit.lathe("bark", PackedVector2Array([Vector2(0.13, bottom - y), Vector2(0.12, 0.05)]), 6,
					Vector3(x, y, z + s * (h + 0.05)), 1.0, false, "wood", true)
		x += 2.5
	# bollards at the end, for the ship's lines
	for bx: float in [ship_pos().x - 5.5, ship_pos().x + 6.0]:
		kit.lathe("wood", PackedVector2Array([Vector2(0.14, 0.0), Vector2(0.12, 0.35), Vector2(0.17, 0.42)]), 7,
				Vector3(bx, y, z - h + 0.25), 1.0, false, "wood", true)
		kit.add_collider(Vector3(bx, y + 0.2, z - h + 0.25), Vector3(0.34, 0.4, 0.34))
		# the line made fast: a few turns round the bollard's head
		kit.lathe("basket", PackedVector2Array([Vector2(0.15, 0.24), Vector2(0.155, 0.33)]), 7,
				Vector3(bx, y, z - h + 0.25), 1.0, false, "basket", true)


## Cargo waiting on the planks: a rack of amphorae, sacks of grain, a coil of rope.
func _cargo(kit: MeshKit) -> void:
	var y := Topo.PIER_H
	var z := Topo.PIER_Z
	var base := ship_pos().x - 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 520
	for i in 4:
		var p := Vector3(base - 1.2 - i * 0.5, y, z + Topo.PIER_HALF - 0.45)
		kit.blob("cloth", p + Vector3(0, 0.2, 0), Vector3(0.28, 0.22, 0.24), 0.2, rng)  # sacks
	kit.add_collider(Vector3(base - 1.95, y + 0.2, z + Topo.PIER_HALF - 0.45), Vector3(2.2, 0.4, 0.55))
	# the coil and the two jars ready to go aboard keep to the south edge, out of
	# the lane the dockers of the arriving ship walk (Arrival.DOCKER_ROUTE)
	var coil := Vector3(base - 5.7, y, z + Topo.PIER_HALF - 0.35)
	for i in 3:
		kit.lathe("basket", PackedVector2Array([Vector2(0.3 - i * 0.05, i * 0.05), Vector2(0.3 - i * 0.05, i * 0.05 + 0.05)]), 9,
				coil, 3.0, false, "dark", i == 2)
	for i in 5:
		var a := Vector3(base + 0.4 * i - 0.6, y, z + Topo.PIER_HALF - 0.4)
		place("amphora", a, rng.randf_range(0, 360), Vector3.ONE * 0.9)
	kit.add_collider(Vector3(base + 0.2, y + 0.4, z + Topo.PIER_HALF - 0.4), Vector3(2.2, 0.8, 0.5))
	# two laid on their sides along the south edge, ready to go aboard
	for i in 2:
		var lying := place("amphora", Vector3(base + 1.95 + i * 0.9, y + 0.18, z + Topo.PIER_HALF - 0.32), 0.0, Vector3.ONE * 0.9)
		lying.rotate_object_local(Vector3.BACK, PI / 2.0)


## A plank from the pier's edge to the ship's foredeck.
func _gangway() -> void:
	var a := Vector3(ship_pos().x + 5.4, Topo.PIER_H + 0.02, Topo.PIER_Z - Topo.PIER_HALF + 0.3)
	var b := Vector3(ship_pos().x + 5.4, ship_pos().y + 2.27, ship_pos().z + 0.4)
	var kit := MeshKit.new()
	kit.xform = Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) / 2.0)
	kit.box("wood", Vector3.ZERO, Vector3(0.55, 0.06, a.distance_to(b) + 0.2), [])
	for i in 4:
		kit.box("bark", Vector3(0, 0.04, -a.distance_to(b) / 2.0 + 0.3 + i * 0.45), Vector3(0.55, 0.03, 0.05), [])  # cleats
	kit.xform = Transform3D.IDENTITY
	_gangway_node = kit.build("Gangway")
	add_child(_gangway_node)


func _crew() -> void:
	var skipper: Npc = NPC.new()
	skipper.npc_id = "sailor"
	skipper.name_key = "NPC_SAILOR_NAME"
	skipper.dialogue = load("res://data/dialogues/sailor.dialogue") as DialogueResource
	skipper.body_mat = "cloth"
	skipper.position = skipper_pos()
	skipper.rotation.y = deg_to_rad(90.0)  # faces -x, the land
	add_child(skipper)
	# a felt cap
	var cap := MeshKit.new()
	cap.box("bark", Vector3(0, 0.25, 0), Vector3(0.22, 0.08, 0.24), [])
	cap.box("bark", Vector3(0, 0.31, 0), Vector3(0.15, 0.06, 0.17), [])
	var cm := MeshInstance3D.new()
	cm.mesh = cap.commit()
	(skipper.joints["head"] as Node3D).add_child(cm)
	# carrying amphorae aboard, one at a time
	var carrier: Npc = NPC.new()
	carrier.npc_id = "carrier"
	carrier.name_key = "NPC_SAILOR_NAME"
	carrier.pose = "pick"
	carrier.body_mat = "chiton_dark"
	carrier.talkable = false
	carrier.solid = false
	carrier.position = Vector3(CARRIER_ROUTE[0][0], Topo.PIER_H, CARRIER_ROUTE[0][1])
	carrier.rotation.y = PI  # faces +z, the cargo
	set_carrier_round(carrier)
	add_child(carrier)
	var jar := Props.instance("amphora")
	jar.position = Vector3(0, 0.05, -0.32)
	jar.scale = Vector3.ONE * 0.75
	jar.visible = false
	(carrier.joints["chest"] as Node3D).add_child(jar)
	_carrier = carrier
	_carrier_jar = jar
	carrier.reached.connect(func(i: int) -> void:
		if i == CARRIER_TAKE:
			_carrier_jar.visible = true
			_carrier.carrying = true
		elif i == CARRIER_HAND:
			# over the rail into the hold
			_carrier_jar.visible = false
			_carrier.carrying = false)
	# sitting on the edge, legs over the water, splicing a rope
	var splicer: Npc = NPC.new()
	splicer.npc_id = "splicer"
	splicer.name_key = "NPC_SAILOR_NAME"
	splicer.pose = "mender"
	splicer.body_mat = "chiton"
	splicer.talkable = false
	splicer.position = Vector3(ship_pos().x + 1.5, Topo.PIER_H - Figure.SEAT["mender"] + 0.05, Topo.PIER_Z + Topo.PIER_HALF - 0.1)
	splicer.rotation.y = PI  # faces +z, the open water
	add_child(splicer)
	_splicer = splicer
	var minder: Npc = NPC.new()
	minder.npc_id = "minder"
	minder.name_key = "NPC_SAILOR_NAME"
	minder.pose = "pick"
	minder.body_mat = "chiton"
	minder.look = Figure.look_for("splicer")
	minder.talkable = false
	minder.solid = false
	var mp := minder_pos()
	minder.position = mp
	minder.rotation.y = 0.0  # faces -z, the Swallow and her line
	minder.visible = false
	add_child(minder)
	_minder = minder


## Where the man minding the stern line stands in a storm: by its bollard,
## clear of the carrier's lane and the skipper.
static func minder_pos() -> Vector3:
	return Vector3(ship_pos().x + 6.0, Topo.PIER_H, Topo.PIER_Z - Topo.PIER_HALF + 0.75)


## How far the lines sag: hauled in hard while a storm works her against them.
static func line_sag(storm: float) -> float:
	return lerpf(MOORING_SAG, 0.12, clampf(storm, 0.0, 1.0))


## The carrier's round as a patrol. Static so the test can walk it.
static func set_carrier_round(c: Npc) -> void:
	var home := Vector3(CARRIER_ROUTE[0][0], 0, CARRIER_ROUTE[0][1])
	var pts := PackedVector3Array()
	var poses := PackedStringArray()
	var pauses := PackedFloat32Array()
	var faces := PackedFloat32Array()
	for r: Array in CARRIER_ROUTE:
		pts.append(Vector3(r[0], 0, r[1]) - home)
		poses.append(r[2])
		pauses.append(r[3])
		faces.append(r[4])
	c.patrol = pts
	c.patrol_poses = poses
	c.patrol_pauses = pauses
	c.patrol_faces = faces
	c.patrol_speed = 0.7
	c.stops_for_player = false


func _end_lantern() -> void:
	var p := Vector3(Topo.pier_x1() - 0.3, Topo.PIER_H, Topo.PIER_Z + Topo.PIER_HALF - 0.2)
	var kit := MeshKit.new()
	kit.solid_box("wood", p + Vector3(0, 0.9, 0), Vector3(0.12, 1.8, 0.12), ["bottom"])
	kit.box("wood", p + Vector3(-0.25, 1.75, 0), Vector3(0.5, 0.06, 0.06), [])
	Props.beam_chain(kit, "wood", [p + Vector3(0, 1.46, 0), p + Vector3(-0.26, 1.75, 0)], 0.046)
	kit.box("bronze", p + Vector3(0, 1.68, 0), Vector3(0.135, 0.045, 0.135), [])
	var centre := p + Vector3(-0.45, 1.49, 0)
	kit.xform = Transform3D(Basis.IDENTITY, centre)
	Props.lantern_frame(kit, "bronze", 0.18, 0.20, 0.26)
	kit.box("bronze", Vector3.UP * 0.055, Vector3(0.194, 0.012, 0.194), [])
	kit.box("dark", Vector3.ZERO, Vector3(0.17, 0.2, 0.17), ["top", "bottom"])
	add_child(kit.build("LanternPost"))
	_lantern = OmniLight3D.new()
	_lantern.position = centre
	_lantern.light_color = Color(1, 0.62, 0.3)
	_lantern.omni_range = 8.0
	_lantern.set_script(preload("res://scripts/world/flicker.gd"))
	_lantern.base_energy = 1.3
	_lantern.amount = 0.3
	add_child(_lantern)
	var fk := MeshKit.new()
	# The hood shades the upper strip. Keep the two panes on one surface.
	fk.box("flame", Vector3.DOWN * 0.0225, Vector3(0.18, 0.155, 0.18), ["top", "bottom"])
	fk.color = Color(0.86, 0.58, 0.35)
	fk.box("flame", Vector3.UP * 0.0775, Vector3(0.18, 0.045, 0.18), ["top", "bottom"])
	_flame = MeshInstance3D.new()
	_flame.mesh = fk.commit()
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern.add_child(_flame)


## The Swallow out at sea, for the prologue's voyage in: the same ship that lies
## at the pier, so there are never two of her. The gangway waits ashore.
func sail(pos: Vector3, yaw: float) -> void:
	_under_way = [pos, yaw]
	_gangway_node.visible = false
	set_furl(_ship, 0.0)


func moor() -> void:
	_under_way = []
	_ship.position = ship_pos()
	_gangway_node.visible = true
	# alongside the pier her canvas is gathered up on the yard
	set_furl(_ship, 1.0)


func ship() -> Node3D:
	return _ship


## Where each mooring line is made fast: [on the bollard (world), on the ship's
## rail (in the ship's own frame)]. The ship end rides with her on the swell.
static func mooring_ends() -> Array:
	var y := Topo.PIER_H
	var z := Topo.PIER_Z
	var h := Topo.PIER_HALF
	var out := []
	for bx: float in [ship_pos().x - 5.5, ship_pos().x + 6.0]:
		var a := Vector3(bx, y + 0.3, z - h + 0.25)
		# on the rail at her pier side, a little in from where the hull narrows
		var lx := bx - ship_pos().x + (0.8 if bx > ship_pos().x else -0.8)
		var rail := Vector3(lx, 2.25, ship_hull_half_beam(lx) - 0.05)
		out.append([a, rail])
	return out


## A line hanging between two points: a parabola that sags by `sag` at its
## middle, in `n` segments. Close enough to a catenary for a slack hawser.
static func mooring_line(a: Vector3, b: Vector3, sag := MOORING_SAG, n := MOORING_SEGMENTS) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		pts.append(a.lerp(b, t) - Vector3(0, 4.0 * sag * t * (1.0 - t), 0))
	return pts


## Re-lays both lines between the bollards and the rail as she moves, on the
## 15 fps clock the rest of the harbour keeps.
func _lay_lines() -> void:
	var kit := MeshKit.new()
	for e: Array in mooring_ends():
		var b: Vector3 = _ship.global_transform * (e[1] as Vector3)
		var pts := mooring_line(e[0], b, line_sag(_storm))
		for i in pts.size() - 1:
			var p := pts[i]
			var q := pts[i + 1]
			kit.xform = Transform3D(Basis.looking_at(q - p, Vector3.UP), (p + q) / 2.0)
			kit.box("basket", Vector3.ZERO, Vector3(0.035, 0.035, p.distance_to(q) + 0.02), [])
	kit.xform = Transform3D.IDENTITY
	_lines.mesh = kit.commit()


func splicer() -> Npc:
	return _splicer


func minder() -> Npc:
	return _minder


func carrier() -> Npc:
	return _carrier


func _process(delta: float) -> void:
	_t += delta
	if not _under_way.is_empty():
		# under sail she rolls freely with the sea
		var p: Vector3 = _under_way[0]
		var yaw: float = _under_way[1]
		var u := Sea.float_pose(p, yaw, 7.0, 2.2)
		_ship.position = Vector3(p.x, WATERLINE + u.x, p.z)
		_ship.rotation = Vector3(u.y, yaw, u.z)
	else:
		# moored, she still rides the swell: heave in full, her lines check the rolling
		var f := Sea.float_pose(ship_pos(), 0.0, 7.0, 2.2)
		_ship.position.y = WATERLINE + f.x
		_ship.rotation = Vector3(f.y * 0.5, 0.0, f.z * 0.5)
	# the lines only while she lies alongside, and only re-laid on a new frame
	_lines.visible = _under_way.is_empty()
	var step := floori(_t * 15.0)
	if _lines.visible and step != _line_step:
		_line_step = step
		_lay_lines()
	var hour: float = _atm.t if _atm else 0.0
	_lantern.visible = hour >= LANTERN_FROM
	# a storm: the carrier stops carrying, the splicer gets up to mind the line
	var w := Weather.now(hour)
	_storm = w.y
	var storm := Weather.storm_on(w)
	Weather.duty(_carrier, true, storm)
	var minding := Weather.duty(_splicer, true, storm)
	_minder.visible = minding
