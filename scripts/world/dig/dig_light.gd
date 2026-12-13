extends "res://scripts/world/atmosphere.gd"
## The expedition's own sky and light: the same DayCycle as the city (so the
## late afternoon looks like the city's), but at an hour the Expedition sets,
## not the one the city's finds make. Its fog closes in nearer: the dig's
## steppe is a patch, not a city running to the horizon.

const FOG_BEGIN := 25.0
const FOG_END := 150.0

## The hour shown (DayCycle): the afternoon at the square, dusk at the tent.
var hour := 0.0
## The morning after the dream (the finale). DayCycle has no dawn (the city's
## day starts in the afternoon), so the dawn is drawn over its dusk: the sky's
## sunset band, the sun just up in the east (DAWN_ELEV, DAWN_YAW: from +x, the
## side the strait is on), pink-gold and low, a cool blue ambient under it.
var dawn := false
const DAWN_ELEV := 6.0
const DAWN_YAW := 90.0
const DAWN_SUN := Color("#ffb48a")
const DAWN_SUN_ENERGY := 1.5
const DAWN_AMBIENT := Color("#7d8aa8")
const DAWN_AMBIENT_ENERGY := 0.55
const DAWN_FOG := Color("#d6a7a0")
const DAWN_SKY := Vector3(0.35, 0.65, 0.0)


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
	if dawn:
		sun.rotation_degrees = Vector3(-DAWN_ELEV, DAWN_YAW, 0.0)
		sun.light_color = DAWN_SUN
		sun.light_energy = DAWN_SUN_ENERGY
		sun.visible = true
		moon.visible = false
		env.ambient_light_color = DAWN_AMBIENT
		env.ambient_light_energy = DAWN_AMBIENT_ENERGY
		env.fog_light_color = DAWN_FOG
		sky_mat.set_shader_parameter("weights", DAWN_SKY)
		RenderingServer.global_shader_parameter_set(&"psx_fog_color", DAWN_FOG)
		RenderingServer.global_shader_parameter_set(&"psx_key_dir", sun.global_transform.basis.z)
