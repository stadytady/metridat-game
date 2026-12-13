extends CanvasLayer
## The city's stater turns until loading finishes and the inscription opens.

const MAIN := "res://scenes/main.tscn"
const TURN := 8.0
const SIDES := 48
const SIZE := 128

var _coin: MeshInstance3D
var _view: SubViewport
var _image: TextureRect
var _black: ColorRect
var _elapsed := 0.0
var _skip := false


static func automated(args: PackedStringArray) -> bool:
	for arg in args:
		if arg in ["--walkthrough", "--shots", "--trailer", "--benchmark"] or arg.begins_with("--qa=") or arg.begins_with("--clip="):
			return true
	return false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if automated(args) or DisplayServer.get_name() == "headless":
		set_process(false)
		set_process_input(false)
		get_tree().change_scene_to_file.call_deferred(MAIN)
		return
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_black)
	_view = SubViewport.new()
	_view.size = Vector2i(SIZE, SIZE)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.1
	camera.position.z = 4.0
	_view.add_child(camera)
	_coin = MeshInstance3D.new()
	_coin.mesh = stater()
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/shaders/psx_stater.gdshader")
	material.set_shader_parameter("dies", preload("res://assets/textures/stater.png"))
	_coin.material_override = material
	_view.add_child(_coin)
	_image = TextureRect.new()
	_image.texture = _view.get_texture()
	_image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_black.add_child(_image)
	_start.call_deferred()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"pause") or (event is InputEventMouseButton and event.pressed):
		_skip = true
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_elapsed += minf(delta, 0.05)
	_coin.rotation.y = TAU * _elapsed / TURN
	var window := get_viewport().get_visible_rect().size
	var start := SIZE / get_viewport().get_final_transform().get_scale().x
	var side := lerpf(start, minf(window.x, window.y) * 0.24, smoothstep(0.0, 0.9, _elapsed))
	_image.size = Vector2.ONE * side
	_image.position = (window - _image.size) * 0.5


func _start() -> void:
	await RenderingServer.frame_post_draw
	if OS.has_feature("editor") and "--bake-boot" in OS.get_cmdline_user_args():
		_coin.rotation.y = 0.0
		set_process(false)
		await RenderingServer.frame_post_draw
		get_tree().quit(_view.get_texture().get_image().save_png("res://assets/boot.png"))
		return
	var threaded := OS.has_feature("threads") or not OS.has_feature("web")
	if threaded:
		threaded = ResourceLoader.load_threaded_request(MAIN) == OK
	while threaded and ResourceLoader.load_threaded_get_status(MAIN) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var scene := (ResourceLoader.load_threaded_get(MAIN) if threaded else load(MAIN)) as PackedScene
	if not scene:
		push_error("Cannot load " + MAIN)
		get_tree().quit(1)
		return
	while not _skip and _elapsed < TURN * 0.5:
		await get_tree().process_frame
	set_process(false)
	# Keep the last die on screen while the districts run their synchronous _ready.
	await RenderingServer.frame_post_draw
	var main := scene.instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	set_process_input(false)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var reveal := create_tween()
	reveal.tween_property(_image, "modulate:a", 0.0, 0.1 if _skip else 0.24)
	reveal.tween_property(_black, "modulate:a", 0.0, 0.45)
	reveal.tween_callback(queue_free)


## Both dies share the existing atlas. Mirror the reverse UVs around the axle.
static func stater() -> ArrayMesh:
	var kit := MeshKit.new()
	for i in SIDES:
		var a := Vector3(cos(TAU * i / SIDES), sin(TAU * i / SIDES), 0)
		var b := Vector3(cos(TAU * (i + 1) / SIDES), sin(TAU * (i + 1) / SIDES), 0)
		var lip := Vector3.BACK * 0.065
		var edge := Vector3.BACK * 0.04
		for sign_z: float in [1.0, -1.0]:
			var c := Vector2(0.75 if sign_z > 0 else 0.25, 0.5)
			var u := a if sign_z > 0 else b
			var v := b if sign_z > 0 else a
			var offset := lip * sign_z
			var scale_uv := Vector2(sign_z * 0.234375, -0.46875)
			kit.tri("stater", offset, u * 0.96 + offset, v * 0.96 + offset, c,
					c + Vector2(u.x, u.y) * scale_uv, c + Vector2(v.x, v.y) * scale_uv)
			kit.quad("gold", u * 0.96 + offset, u + edge * sign_z, v + edge * sign_z, v * 0.96 + offset)
		kit.quad("gold", a - edge, b - edge, b + edge, a + edge)
	return kit.commit()
