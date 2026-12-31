extends Node3D
## Light, sky and fog for the hour of DayCycle. Starts in the late afternoon:
## low warm sun from the west (behind the player on the hill, so the city
## faces are lit and shadows run towards the sea); every find moves the
## evening on, the last one brings the night with a cold moon from the east.

const SUN_YAW := -100.0
## Seconds for the light to catch up with a new target hour.
const TRANSITION := 12.0

## Render layer for places under the earth (the dream's tomb): sun and moon do
## not reach it, only the lamps down there. Shadows alone cannot keep them out,
## the moon casts none.
const UNDERGROUND := 1 << 10


## Puts `n` and everything under it on the UNDERGROUND layer, out of the sun's
## and the moon's reach: their shadows leak a little through rock and the moon
## casts none, so a tomb or a cave would glow. Used by the dream and the cave.
static func underground(n: Node) -> Node:
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		g.layers = UNDERGROUND
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).layers = UNDERGROUND
	return n

var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
## Current hour (0..1); eases towards Game.time_target().
var t := 0.0
var _from_hour := 0.0
var _to_hour := -1.0
var _elapsed := 0.0
## The weather and the bolt's light last drawn, to notice when they change.
var _weather := Vector2(-1, -1)
var _flash := 0.0


func _ready() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://assets/shaders/psx_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_energy = 1.0
	env.fog_density = 1.0
	env.fog_depth_begin = 30.0
	env.fog_depth_end = 560.0
	env.fog_depth_curve = 1.15
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_split_1 = 0.25
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 1.2
	sun.shadow_opacity = 0.85
	sun.light_cull_mask = 0xFFFFF & ~UNDERGROUND
	add_child(sun)

	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color("#8fa4d8")
	moon.rotation_degrees = Vector3(-38.0, 70.0, 0.0)  # high in the east, over the strait
	moon.shadow_enabled = false
	moon.light_cull_mask = 0xFFFFF & ~UNDERGROUND
	add_child(moon)

	t = Game.time_target()
	apply(t)
	# the prologue begins and ends behind a fade: the hour jumps, it does not glide
	Game.prologue_changed.connect(func(_on: bool) -> void:
		t = Game.time_target()
		apply(t))
	# a saved walk comes back at its own hour, not gliding there from noon
	Game.state_restored.connect(func() -> void:
		t = Game.time_target()
		apply(t))


## xyz is the direction of the head, w is the remaining brightness.
static func meteor(clock: float, hour: float, wet: Vector2) -> Vector4:
	if hour < 0.84 or hour > 1.0 or wet.x > 0.01:
		return Vector4.ZERO
	var index := floori(clock / 21.0)
	var age := fposmod(clock, 21.0) - 2.0 - fposmod(index * 3.17, 7.0)
	if age < 0.0 or age > 0.92:
		return Vector4.ZERO
	var yaw := index * 2.4 + (age - 0.45) * 0.62
	var height := 0.96 - age * 0.46 + 0.13 * sin(index * 1.7)
	var head := Vector3(cos(yaw), height, sin(yaw)).normalized()
	return Vector4(head.x, head.y, head.z, smoothstep(0.0, 0.14, age) * (1.0 - smoothstep(0.54, 0.92, age)))


var _meteor := Vector4.ZERO


func _process(delta: float) -> void:
	var target := Game.time_target()
	# the weather can change under a still hour (a bolt, the developer menu)
	var w := Weather.now(t)
	var streak := meteor(floorf(Weather.clock * 30.0) / 30.0, t, w)
	if _meteor != streak:
		_meteor = streak
		sky_mat.set_shader_parameter("meteor", streak)
	var f := Weather.flash(Weather.clock, w.y)
	if is_equal_approx(t, target) and w == _weather and f == _flash:
		return
	# Automation (screenshots, trailer) jumps straight to its hour.
	# Automation and the dream (entered and left behind a fade) jump straight there.
	# the prologue cuts between its hours behind a fade: they jump, never glide
	var snap := Game.time_override >= 0.0 or Game.dreaming or Game.prologue or t > 1.0
	if snap or not is_equal_approx(target, _to_hour):
		_from_hour = target if snap else t
		_to_hour = target
		_elapsed = 0.0
	_elapsed += delta
	var duration := maxf(1.6, absf(_to_hour - _from_hour) * TRANSITION)
	t = lerpf(_from_hour, target, smoothstep(0.0, duration, _elapsed))
	apply(t)


func apply(hour: float) -> void:
	# the hour's look, under cloud if this walk's shower is passing (Weather)
	var w := Weather.now(hour)
	var k := Weather.apply(DayCycle.sample(hour), w.x, w.y)
	_weather = w
	_flash = Weather.flash(Weather.clock, w.y)
	k = Weather.lit_by_bolt(k, _flash)
	sun.rotation_degrees = Vector3(-maxf(k.sun_elevation, 1.0), SUN_YAW, 0.0)
	sun.light_color = k.sun_color
	sun.light_energy = k.sun_energy
	sun.visible = k.sun_energy > 0.01
	moon.light_energy = k.moon_energy
	moon.visible = k.moon_energy > 0.01
	env.ambient_light_color = k.ambient_color
	env.ambient_light_energy = k.ambient_energy
	env.fog_light_color = k.fog_color
	env.fog_depth_begin = k.fog_begin
	env.fog_depth_end = k.fog_end
	env.fog_sky_affect = k.fog_sky  # in the dream the fog swallows the stars too
	sky_mat.set_shader_parameter("weights", k.sky_weights)
	# Shadows stop at one degree. The visible disc continues below the horizon.
	sky_mat.set_shader_parameter("sun_dir", Basis.from_euler(Vector3(
			deg_to_rad(-float(k.sun_elevation)), deg_to_rad(SUN_YAW), 0)).z)
	sky_mat.set_shader_parameter("moon_dir", moon.global_transform.basis.z)
	sky_mat.set_shader_parameter("weather", w)
	_set_sky_haze(env.fog_light_color)
	var tint: Color = k.light_tint
	RenderingServer.global_shader_parameter_set(&"psx_light_tint", Vector3(tint.r, tint.g, tint.b))
	RenderingServer.global_shader_parameter_set(&"psx_fog_color", k.fog_color)
	RenderingServer.global_shader_parameter_set(&"psx_visibility", k.fog_end)
	var key := sun if sun.visible else moon
	RenderingServer.global_shader_parameter_set(&"psx_key_dir", key.global_transform.basis.z)


func _set_sky_haze(color: Color) -> void:
	# Both renderers mix sky colours in linear space before presentation.
	var linear := color.srgb_to_linear()
	var haze := Vector3(linear.r, linear.g, linear.b)
	sky_mat.set_shader_parameter("haze", haze)
	RenderingServer.global_shader_parameter_set(&"psx_haze_linear", haze)
