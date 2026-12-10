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

var _people: Array[Npc] = []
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


func _process(_delta: float) -> void:
	var hour := _hour()
	var work := StreetLife.at_work(hour)
	var cover := Weather.sheltering(Weather.now(hour))
	for p: Npc in _people:
		Weather.duty(p, work, cover)
