class_name Pickup
extends StaticBody3D
## A small thing lying in the town that the player can pick up and put in the
## bag (Goods): an amber bead on the beach, a skein of wool at the sheepfold.
## Not a find (no page, no count): it is for swapping. Once picked it stays
## picked, in this walk and in its save (Game.deeds "picked:<id>").
## On the ray's layer only, so it never stands in anyone's way.

@export var item := ""
var _mesh: Node3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.25
	cs.shape = sh
	cs.position.y = 0.1
	add_child(cs)
	Game.state_restored.connect(_sync)
	_sync()


func key() -> String:
	return "picked:" + item


func _sync() -> void:
	var gone := Game.deed(key())
	visible = not gone
	collision_layer = 0 if gone else 2


func can_interact() -> bool:
	return visible


func get_prompt() -> String:
	return tr("UI_PICK_UP") % tr(Goods.name_key(item))


func interact() -> void:
	if not visible:
		return
	Game.deeds[key()] = true
	Game.pick_up(item)
	_sync()
