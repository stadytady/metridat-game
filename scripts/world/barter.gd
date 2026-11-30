class_name Barter
extends District
## The small trade of the town in the world (Goods has the rules, Game the purse,
## the bag and the deeds): the two things lying about to be picked up and
## swapped, the place on Hecate's ledge where a lamp can be set, and the scenes
## the deeds start, each where it happens and kept with the save:
##   fish_supper  - a fish on a clay plate at Myrto's hearth;
##   hecate_lamp  - the player's lamp on the votive ledge, burning from dusk;
##   oil_offering - a flask by Apollo's altar, and the fire flaring once as the
##                  priest pours (relit for it if the morning's fire is out);
##   damon_cup    - a cup in Damon's hand on the pier.
## Selling and swapping are the people's own talk (their .dialogue files).

const ALTAR := preload("res://scripts/world/altar.gd")
const HOUSE := preload("res://scripts/world/house.gd")
const KURGAN := preload("res://scripts/world/royal_kurgan.gd")

## The amber bead on the beach, south of the fisherman's camp where the
## cormorants dry their wings; the skein of wool caught on the kurgan terrace,
## on the side away from the cut.
const AMBER := Vector2(66.4, 37.6)
const WOOL := Vector2(-15.0, 17.0)  # from Topo.KURGAN_CENTER: off the mound, on the terrace
## The ledge spot: the south end of the votive ledge, short of the first figurine.
const LEDGE := Vector3(53.05, Topo.SANCT_H + 0.9, -31.7)
## How long the altar fire flares when the oil goes on.
const FLARE := 6.0

var _ledge_lamp: Node3D
var _ledge_light: OmniLight3D
var _ledge_spot: StaticBody3D
var _plate: Node3D
var _flask: Node3D
var _cup: Node3D
var _flare := 0.0
var _atm: Node


static func wool_pos() -> Vector3:
	var p := Topo.KURGAN_CENTER + WOOL
	return Vector3(p.x, Topo.terrain(p.x, p.y), p.y)


static func amber_pos() -> Vector3:
	return Vector3(AMBER.x, Topo.terrain(AMBER.x, AMBER.y), AMBER.y)


## Where Myrto lays the cooked fish: on a plate at the hearth's edge, room side.
static func plate_pos() -> Vector3:
	return Vector3(HOUSE.HEARTH.x + 0.45, Topo.HOUSE_H + 0.02, HOUSE.HEARTH.y - 0.45)


static func flask_pos() -> Vector3:
	var a := ALTAR.SPOT
	return Vector3(a.x + ALTAR.SIZE.x / 2.0 + 0.25, Topo.terrain(a.x + ALTAR.SIZE.x / 2.0 + 0.25, a.y), a.y + 0.2)


func _ready() -> void:
	add_to_group(&"barter")
	_atm = get_parent().get_node_or_null("Atmosphere")
	_pickup("amber", amber_pos())
	_pickup("wool", wool_pos())
	_ledge()
	_plate = _thing("Plate", plate_pos(), func(k: MeshKit) -> void:
		k.lathe("clay", PackedVector2Array([Vector2(0.16, 0.0), Vector2(0.19, 0.03)]), 8, Vector3.ZERO, 1.0, true, "clay", true)
		k.color = Color(0.75, 0.6, 0.45, 1.0)  # browned on the fire
		k.blob("fish", Vector3(0, 0.05, 0), Vector3(0.13, 0.03, 0.045), 0.15, RandomNumberGenerator.new())
		k.color = Color.WHITE)
	_flask = _thing("Flask", flask_pos(), func(k: MeshKit) -> void:
		k.lathe("clay", PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.08, 0.08), Vector2(0.03, 0.18), Vector2(0.025, 0.22)]), 7,
				Vector3.ZERO, 1.0, true, "dark", true))
	Game.deed_done.connect(_on_deed)
	Game.state_restored.connect(_sync)
	# Damon is built before this node, but wait a frame for every npc to be in
	_sync.call_deferred()


func _pickup(item: String, at: Vector3) -> void:
	var p := Pickup.new()
	p.name = "Pickup_" + item
	p.item = item
	p.position = at
	add_child(p)
	var k := MeshKit.new()
	if item == "amber":
		k.color = Color(1.0, 0.75, 0.3, 1.0)
		k.blob("gold", Vector3(0, 0.03, 0), Vector3(0.035, 0.03, 0.035), 0.2, RandomNumberGenerator.new())
	else:
		k.blob("fleece", Vector3(0, 0.06, 0), Vector3(0.12, 0.06, 0.1), 0.25, RandomNumberGenerator.new())
	k.color = Color.WHITE
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit()
	p.add_child(mi)


func _thing(n: String, at: Vector3, build: Callable) -> Node3D:
	var k := MeshKit.new()
	build.call(k)
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = k.commit()
	mi.position = at
	mi.visible = false
	add_child(mi)
	return mi


## The lamp's place on the ledge: a spot the ray finds while the player carries
## a lamp, and the lamp itself once set, lit from dusk.
func _ledge() -> void:
	_ledge_spot = StaticBody3D.new()
	_ledge_spot.name = "LedgeSpot"
	_ledge_spot.set_script(preload("res://scripts/interaction/ledge_spot.gd"))
	_ledge_spot.position = LEDGE
	add_child(_ledge_spot)
	_ledge_lamp = MeshInstance3D.new()
	(_ledge_lamp as MeshInstance3D).mesh = Props.build("oil_lamp").commit()
	_ledge_lamp.position = LEDGE
	_ledge_lamp.rotation.y = deg_to_rad(-90.0)
	_ledge_lamp.visible = false
	add_child(_ledge_lamp)
	_ledge_light = OmniLight3D.new()
	_ledge_light.position = LEDGE + Vector3(0.1, 0.14, 0)
	_ledge_light.light_color = Color(1, 0.62, 0.3)
	_ledge_light.omni_range = 3.0
	_ledge_light.set_script(preload("res://scripts/world/flicker.gd"))
	_ledge_light.base_energy = 0.8
	_ledge_light.amount = 0.3
	_ledge_light.visible = false
	var fk := MeshKit.new()
	fk.box("flame", Vector3.ZERO, Vector3(0.03, 0.06, 0.03), [])
	var flame := MeshInstance3D.new()
	flame.mesh = fk.commit()
	_ledge_light.add_child(flame)
	add_child(_ledge_light)


func _on_deed(id: String) -> void:
	if id == "oil_offering":
		_flare = FLARE
	_sync()


func _sync() -> void:
	_plate.visible = Game.deed("fish_supper")
	_ledge_lamp.visible = Game.deed("hecate_lamp")
	_flask.visible = Game.deed("oil_offering")
	if Game.deed("damon_cup") and _cup == null:
		_give_damon_cup()
	elif not Game.deed("damon_cup") and _cup != null:
		_cup.queue_free()
		_cup = null


func _give_damon_cup() -> void:
	for n in get_tree().get_nodes_in_group(&"npc"):
		if n.npc_id == "sailor":
			var k := MeshKit.new()
			k.lathe("redfigure", PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.06, 0.05), Vector2(0.065, 0.06)]), 7, Vector3.ZERO, 1.0, true, "dark", false)
			var mi := MeshInstance3D.new()
			mi.name = "DamonCup"
			mi.mesh = k.commit()
			mi.position = Vector3(0, -0.42, -0.04)
			(n.joints["r_elbow"] as Node3D).add_child(mi)
			_cup = mi
			return


func _hour() -> float:
	return float(_atm.t) if _atm != null else Game.time_target()


func _process(delta: float) -> void:
	_ledge_light.visible = Game.deed("hecate_lamp") and _hour() >= DayCycle.LAMPS_ON
	if _flare > 0.0:
		_flare = maxf(0.0, _flare - delta)
		var altar := get_parent().get_node_or_null("Altar")
		if altar != null and altar.has_method("flare"):
			altar.flare(_flare / FLARE)


func ledge_lamp() -> Node3D:
	return _ledge_lamp


func ledge_light() -> OmniLight3D:
	return _ledge_light


func plate() -> Node3D:
	return _plate


func flask() -> Node3D:
	return _flask


func damon_cup() -> Node3D:
	return _cup


func flaring() -> bool:
	return _flare > 0.0
