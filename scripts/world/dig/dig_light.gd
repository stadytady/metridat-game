extends "res://scripts/world/atmosphere.gd"
## The expedition's own sky and light: the same DayCycle as the city (so the
## late afternoon looks like the city's), but at an hour the Expedition sets,
## not the one the city's finds make. Its fog closes in nearer: the dig's
## steppe is a patch, not a city running to the horizon.

const FOG_BEGIN := 25.0
const FOG_END := 150.0

## The hour shown (DayCycle): the afternoon at the square, dusk at the tent.
var hour := 0.0


func _ready() -> void:
	super._ready()
	t = hour
	apply(t)


func _process(_delta: float) -> void:
	if not is_equal_approx(t, hour):
		t = hour
		apply(t)


func apply(h: float) -> void:
	super.apply(h)
	env.fog_depth_begin = FOG_BEGIN
	env.fog_depth_end = FOG_END
