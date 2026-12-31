class_name StreetLife
extends District
## The Street of Jars by day: trades at the house doors on its level stretches
## and people going up and down it with loads.
##
## At the doors (TRADES), against the house fronts and clear of the street's
## lamps and the way down its middle: Phormion the wine seller among his jars,
## who talks; a cobbler on a stool with sandals on a board, tapping; a woman
## selling figs from a basket. Up and down (WALKERS), on lanes of the street's
## north half (the donkeys keep the south half): a porter with a sack on his
## shoulder, a woman with a water jar on her head; they keep to Topo.surface on
## the stairs and pause only at the ends.
##
## Nobody here has a body (the street is the walkthrough's way); Phormion keeps
## the ray's layer so he can be talked to. Everyone goes home at the town's dusk
## (DayCycle.LAMPS_ON) and under cover from rain (Weather.duty: only while the
## player is not looking).

const NPC := preload("res://scripts/npc/npc.gd")
const LIFE := preload("res://scripts/world/life.gd")

## [kind, x along the street, side (+1 south, -1 north)]. On the level
## stretches (-50..-42, -28..-20), between the street's lamps.
const TRADES := [
	["wine", -42.5, -1.0],
	["cobbler", -24.0, 1.0],
	["figs", -26.8, -1.0],
]
## How far in from the paving's edge they stand or sit.
const INSET := 0.45
## [x from, x to, lane (offset from the centre line, north is -), speed, look, load].
const WALKERS := [
	[-58.0, -6.0, -0.45, 0.62, {"beard": 1, "hair": 2, "cloth": "chiton_dark"}, "sack"],
	[-50.0, 2.0, -1.2, 0.5, {"woman": true, "kerchief": "cloth", "skirt": "long", "cloth": "chiton_ochre"}, "jar"],
]
## A route point every this many metres along the street.
const STEP := 2.5
## The cobbler's taps: a little run of them every this many seconds.
const TAP_EVERY := 4.0

var _people: Array[Npc] = []
var _phormion: Npc
var _cobbler: Npc
var _stock: Array[Node3D] = []
var _tap: AudioStreamPlayer3D
var _atm: Node
var _t := 0.0


## Where a trade stands: on the paving's edge at x, on its side, facing across.
static func trade_pos(t: Array) -> Vector3:
	return LIFE.street_edge(float(t[1]), float(t[2]), INSET)


## The yaw that turns a figure (looking along its local -z) from `p` to `at`.
static func face(p: Vector3, at: Vector3) -> float:
	var d := p - at
	return atan2(d.x, d.z)


## A walker's route: the street's centre line shifted onto its lane, a point
## every STEP metres from one end to the other (the patrol walks it back).
static func walker_points(w: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var a := float(w[0])
	var b := float(w[1])
	var lane := float(w[2])
	var n := maxi(2, ceili((b - a) / STEP))
	for i in n + 1:
		var x := lerpf(a, b, float(i) / n)
		var dz := Topo.street_z(x + 0.5) - Topo.street_z(x - 0.5)
		var out_dir := Vector3(-dz, 0, 1).normalized()
		var p := Vector3(x, 0, Topo.street_z(x)) + out_dir * lane
		p.y = Topo.surface(p.x, p.z)
		out.append(p)
	return out


static func at_work(hour: float) -> bool:
	return hour < DayCycle.LAMPS_ON


func _ready() -> void:
	add_to_group(&"street_life")
	_atm = get_parent().get_node_or_null("Atmosphere")
	var kit := MeshKit.new()
	var goods := MeshKit.new()
	for t: Array in TRADES:
		match String(t[0]):
			"wine":
				_wine(kit, goods, t)
			"cobbler":
				_cobbler_at(kit, t)
			"figs":
				_figs(kit, goods, t)
	add_child(kit.build("StreetTrades"))
	var wares := goods.build("StreetWares")
	add_child(wares)
	_stock.append(wares)
	for i in WALKERS.size():
		_walker(i)
	_tap = AudioStreamPlayer3D.new()
	_tap.stream = preload("res://assets/audio/cobbler.wav")
	_tap.unit_size = 2.5
	_tap.max_distance = 18.0
	_tap.volume_db = -10.0
	_tap.position = trade_pos(TRADES[1]) + Vector3(0, 0.6, 0)
	add_child(_tap)


## The street's centre at x, where the trades look.
static func _across(x: float) -> Vector3:
	return Vector3(x, Topo.street_height(x), Topo.street_z(x))


func _person(t: Array, id: String, pose: String, look: Dictionary) -> Npc:
	var p := trade_pos(t)
	var n: Npc = NPC.new()
	n.name = id.capitalize().replace(" ", "")
	n.npc_id = id
	n.name_key = "NPC_SAILOR_NAME"
	n.pose = pose
	n.look = look
	n.talkable = false
	n.solid = false
	n.position = p
	n.rotation.y = face(p, _across(float(t[1])))
	return n


## Phormion among his jars: four along the wall at his back, a jug and cups on
## a little table at his side. He talks.
func _wine(kit: MeshKit, goods: MeshKit, t: Array) -> void:
	var n := _person(t, "wine_seller", "stand", {"beard": 2, "hair": 1, "cloth": "chiton_red"})
	n.name_key = "NPC_WINE_NAME"
	n.talkable = true
	n.dialogue = load("res://data/dialogues/wine_seller.dialogue") as DialogueResource
	add_child(n)
	_phormion = n
	_people.append(n)
	var p := trade_pos(t)
	var basis := Basis(Vector3.UP, n.rotation.y)
	var back := basis * Vector3(0, 0, 0.45)  # towards the wall behind him
	var along := basis * Vector3(1, 0, 0)
	for i in 4:
		var a := p + back + along * (0.55 + i * 0.36)
		_stock.append(place("amphora", Vector3(a.x, Topo.street_height(a.x), a.z), 20.0 + i * 37.0, Vector3.ONE * 0.85))
	var tb := p + along * -0.75 + back * 0.1
	tb.y = Topo.street_height(tb.x)
	kit.box("wood", tb + Vector3(0, 0.33, 0), Vector3(0.5, 0.06, 0.4), [])
	for lx: float in [-0.2, 0.2]:
		kit.box("wood", tb + along * lx + Vector3(0, 0.15, 0), Vector3(0.05, 0.3, 0.3), ["bottom"])
	_stock.append(place("krater", tb + Vector3(0, 0.36, 0), 0.0, Vector3.ONE * 0.45))
	for c: float in [-0.14, 0.15]:
		goods.lathe("clay", PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.05, 0.05)]), 6, tb + along * c + back * -0.12 + Vector3(0, 0.36, 0),
				1.0, true, "dark", true)


## The cobbler on a low stool, a sole on his knee, finished sandals on a board.
func _cobbler_at(kit: MeshKit, t: Array) -> void:
	var n := _person(t, "cobbler", "mender", {"beard": 1, "hair": 0, "cloth": "chiton_ochre"})
	add_child(n)
	_cobbler = n
	_people.append(n)
	var p := trade_pos(t)
	n.position.y = p.y  # mender's hips are at SEAT; the stool below takes them
	kit.box("wood", p + Vector3(0, 0.19, 0), Vector3(0.36, 0.38, 0.32), ["bottom"])
	var basis := Basis(Vector3.UP, n.rotation.y)
	var side := basis * Vector3(0.65, 0, 0.1)
	var board := p + side
	kit.box("wood", board + Vector3(0, 0.12, 0), Vector3(0.55, 0.04, 0.3), [])
	kit.box("wood", board + Vector3(0, 0.05, 0), Vector3(0.5, 0.1, 0.06), ["bottom"])
	for i in 3:
		kit.box("fur", board + basis * Vector3(-0.18 + i * 0.18, 0.155, 0), Vector3(0.09, 0.03, 0.22), [])  # soles
		kit.box("belt", board + basis * Vector3(-0.18 + i * 0.18, 0.18, -0.02), Vector3(0.1, 0.012, 0.03), [])  # the straps


## The fig seller sitting on the step of her door, the basket before her.
func _figs(kit: MeshKit, goods: MeshKit, t: Array) -> void:
	var n := _person(t, "fig_seller", "sit", {"woman": true, "kerchief": "chiton_dark", "skirt": "long", "cloth": "chiton_blue"})
	add_child(n)
	_people.append(n)
	var p := trade_pos(t)
	var basis := Basis(Vector3.UP, n.rotation.y)
	var back := basis * Vector3(0, 0, 0.12)
	kit.box("limestone", p + back + Vector3(0, 0.14, 0), Vector3(0.6, 0.28, 0.4), ["bottom"])  # her step
	var b := p + basis * Vector3(0, 0, -0.55)
	b.y = Topo.street_height(b.x)
	goods.lathe("basket", PackedVector2Array([Vector2(0.16, 0.0), Vector2(0.22, 0.2)]), 8, b, 2.0, true, "dark", true)
	goods.color = Color(0.45, 0.3, 0.42, 1.0)  # ripe figs, purple-brown
	var rng := RandomNumberGenerator.new()
	rng.seed = 5600
	for i in 7:
		var a := TAU * i / 7.0
		goods.blob("clay", b + Vector3(cos(a) * 0.1, 0.21 + 0.02 * (i % 2), sin(a) * 0.1), Vector3(0.035, 0.03, 0.035), 0.2, rng)
	goods.color = Color.WHITE


func _walker(i: int) -> void:
	var w: Array = WALKERS[i]
	var pts := walker_points(w)
	var n: Npc = NPC.new()
	n.name = "StreetWalker%d" % i
	n.talkable = false
	n.solid = false
	n.follow_ground = true
	n.look = w[4]
	n.pose = "stand"
	n.position = pts[0]
	var rel := PackedVector3Array()
	var pauses := PackedFloat32Array()
	# there and back: the points out, then the same back without the far end twice
	var round_trip: Array[Vector3] = pts.duplicate()
	for k in range(pts.size() - 2, 0, -1):
		round_trip.append(pts[k])
	for k in round_trip.size():
		rel.append(Vector3(round_trip[k].x, 0, round_trip[k].z) - Vector3(pts[0].x, 0, pts[0].z))
		pauses.append(4.0 if k == 0 or k == pts.size() - 1 else 0.0)
	n.patrol = rel
	n.patrol_pauses = pauses
	n.patrol_poses = PackedStringArray(["stand"])
	n.patrol_speed = float(w[3])
	n.stops_for_player = false
	n.carrying = true
	add_child(n)
	if String(w[5]) == "jar":
		n.carry_pose = "head_carry"
		var jar := Props.instance("amphora")
		jar.scale = Vector3.ONE * 0.55
		jar.position = Vector3(0, 0.27, 0.02)
		(n.joints["head"] as Node3D).add_child(jar)
	else:
		n.carry_pose = "carry"
		var sk := MeshKit.new()
		sk.blob("sail", Vector3.ZERO, Vector3(0.24, 0.17, 0.2), 0.15, RandomNumberGenerator.new())
		var sack := MeshInstance3D.new()
		sack.mesh = sk.commit()
		sack.position = Vector3(0, 0.05, -0.3)
		(n.joints["chest"] as Node3D).add_child(sack)
	_people.append(n)


func _hour() -> float:
	return float(_atm.t) if _atm != null else Game.time_target()


func _process(delta: float) -> void:
	_t += delta
	var hour := _hour()
	var work := at_work(hour)
	for item in _stock:
		item.visible = work
	var cover := Weather.sheltering(Weather.now(hour))
	for p: Npc in _people:
		Weather.duty(p, work, cover)
	# the cobbler's hammer, a short run of taps now and then while he sits there
	if _cobbler.visible and floori(_t / TAP_EVERY) != floori((_t - delta) / TAP_EVERY):
		_tap.pitch_scale = 0.92 + 0.16 * fposmod(_t * 0.61, 1.0)
		_tap.play()
		Game.caption("CAP_COBBLER", _tap.global_position, 12.0)


func people() -> Array[Npc]:
	return _people


func phormion() -> Npc:
	return _phormion


func cobbler() -> Npc:
	return _cobbler
