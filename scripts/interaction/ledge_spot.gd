extends StaticBody3D
## The place on Hecate's votive ledge where the player can set a lamp of their
## own (Goods deed "hecate_lamp"). Only the ray sees it, and only while there is
## a lamp in the bag and none set yet.


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.6, 0.4, 0.6)
	cs.shape = sh
	cs.position.y = 0.15
	add_child(cs)


func can_interact() -> bool:
	return Game.can_give("hecate_lamp")


func get_prompt() -> String:
	return tr("UI_SET_LAMP")


func interact() -> void:
	Game.give("hecate_lamp")
