class_name UseSpot
extends Node3D
## A place to do one thing (clear the earth here, lie down in the tent): a
## collider the interaction ray hits, a prompt, and a signal when used. Off
## (`on` false) it is neither seen by the ray nor used. Layer 2 only: the ray
## finds it, the player walks through it.

signal used

## The prompt's key ([{use}] ... in strings.csv).
@export var prompt_key := ""
@export var size := Vector3(0.6, 0.6, 0.6)
var on := true:
	set(v):
		on = v
		if _shape:
			_shape.disabled = not v

var _shape: CollisionShape3D


func _ready() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	_shape.shape = box
	_shape.disabled = not on
	body.add_child(_shape)
	add_child(body)


func can_interact() -> bool:
	return on


func get_prompt() -> String:
	return tr(prompt_key)


func interact() -> void:
	if on:
		used.emit()
