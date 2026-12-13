extends Light3D
## Fire light flicker: layered sines, cheap and deterministic.

@export var base_energy := 2.2
@export var amount := 0.6
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	if not is_visible_in_tree():
		return
	if distance_fade_enabled:
		var cam := get_viewport().get_camera_3d()
		if cam and global_position.distance_squared_to(cam.global_position) > (distance_fade_begin + distance_fade_length) ** 2:
			return
	var f := sin(_t * 13.0) * 0.5 + sin(_t * 7.3 + 1.0) * 0.3 + sin(_t * 23.0 + 2.0) * 0.2
	light_energy = base_energy + f * amount
