extends Node
## Root. The world renders into a SubViewport at a low internal resolution
## (1280x720 for a 16:9 window), which the container scales up with a 15-bit
## dither pass and "sharp bilinear" sampling (psx_post): every low-res pixel
## stays one flat colour and only the one screen pixel on a seam is blended, so
## a scale of 1.5 does not turn into columns 1, 2, 1, 2 screen pixels wide. UI
## layers are drawn at native resolution on top.

## Height of the low-res image. The window's canvas is 1080 units tall
## (canvas_items stretch), so this is a scale of 1.5 on the canvas: 1.5 screen
## pixels per low-res pixel at 1080p, exactly 2 at 1440p and 3 at 4K.
const INTERNAL_HEIGHT := 720.0

## True once a played walk has started: automation never writes a save.
var _saving := false
var _intro := ""
var _quit_dialog: ConfirmationDialog
var _quitting := false

## Render the world at the window's full resolution (the trailer without PS1 effects).
var native := false

@onready var screen: SubViewportContainer = $Screen
@onready var viewport: SubViewport = $Screen/Viewport
@onready var world: Node3D = $Screen/Viewport/World


func _ready() -> void:
	var mix := preload("res://scripts/core/world_audio.gd").new()
	mix.name = "WorldAudio"
	add_child(mix)
	get_viewport().size_changed.connect(_fit)
	Game.settings_changed.connect(_apply_settings)
	if "--low-graphics" in OS.get_cmdline_user_args():
		Game.low_graphics = true
		Game.settings_changed.emit()
	else:
		_apply_settings()
	$HUD.bind_interactor(player().interactor)
	# The way-book on Tab: quests and achievements. It sits above the other panels.
	var goals := GoalsPanel.new()
	goals.name = "GoalsPanel"
	add_child(goals)
	# Developer menu on the tilde key: the hour, and a jump to any viewpoint.
	var admin := AdminPanel.new()
	admin.name = "AdminPanel"
	add_child(admin)
	$PauseMenu.closed.connect(func() -> void: capture_mouse(true))
	$PauseMenu.quit_requested.connect(_request_quit)
	get_tree().auto_accept_quit = false
	# Panels with a free cursor (info, journal) hand the mouse back on close.
	# On the web, pointer lock needs a click, which the HUD asks for.
	Game.inspect_closed.connect(func() -> void:
		if not OS.has_feature("web"):
			capture_mouse(true))
	if "--trailer" in OS.get_cmdline_user_args() or "--benchmark" in OS.get_cmdline_user_args():
		var trailer: Node = load("res://scripts/core/trailer.gd").new()
		trailer.name = "Trailer"
		add_child(trailer)
	elif Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--qa=")):
		# a QA scenario (tests/qa): not exported, so only a source checkout has it
		var qa_script: GDScript = load("res://tests/qa/qa_runner.gd")
		if qa_script == null or not qa_script.can_instantiate():
			print("SCENARIO runner does not load")
			get_tree().quit(1)
			return
		var qa: Node = qa_script.new()
		qa.name = "QaRunner"
		add_child(qa)
	elif "--shots" in OS.get_cmdline_user_args() or "--walkthrough" in OS.get_cmdline_user_args() \
			or Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--clip=")):
		var director: Node = load("res://scripts/core/director.gd").new()
		director.name = "Director"
		add_child(director)
	else:
		# Start screen first; START captures the mouse from inside the click,
		# which is also what browsers need for pointer lock.
		var title: CanvasLayer = load("res://scripts/ui/title_screen.gd").new()
		title.name = "TitleScreen"
		add_child(title)
		$HUD.set_visible_ui(false)
		# the music lives only in the live game: automation and the trailer go without
		var music := Music.new()
		music.name = "Music"
		add_child(music)
		music.title(true)
		title.started.connect(music.title.bind(false))
		title.continued.connect(music.title.bind(false))
		title.quit_requested.connect(_request_quit)
		title.credits_requested.connect($PauseMenu.open_credits)
		$PauseMenu.credits_closed.connect(title.back_from_credits)
		title.started.connect(func() -> void:
			$HUD.set_visible_ui(true)
			Game.weather_seed = randi_range(1, 999999)
			_start_saving("new")
			_start_intro("pick"))
		title.continued.connect(func() -> void:
			$HUD.set_visible_ui(true)
			var data := SaveGame.read()
			_restore(data)
			_start_saving("continued")
			if data.has("intro"):
				_start_intro(data.intro))
		title.open()


func _checkpoint(step: String) -> void:
	_intro = step
	save_now()


func _start_intro(step: String) -> void:
	_intro = step
	if step in SaveGame.CAMP:
		var expedition := Expedition.new()
		expedition.name = "Expedition"
		add_child(expedition)
		expedition.checkpoint.connect(_checkpoint)
		expedition.begin(step)
		await expedition.finished
	var prologue := Prologue.new()
	prologue.name = "Prologue"
	add_child(prologue)
	prologue.checkpoint.connect(_checkpoint)
	prologue.finished.connect(_checkpoint.bind(""))
	prologue.begin(_intro)


## How big the world's image is for a window (canvas) of this size, and the
## scale it is drawn at: never upscaled past the window, never below 1.
static func render_scale(window: Vector2, full: bool, reduced := false) -> float:
	return 1.0 if full else maxf(1.0, window.y / (540.0 if reduced else INTERNAL_HEIGHT))


static func render_size(window: Vector2, full: bool, reduced := false) -> Vector2i:
	var s := render_scale(window, full, reduced)
	return Vector2i(ceili(window.x / s - 0.001), ceili(window.y / s - 0.001))


func _fit() -> void:
	var win := get_viewport().get_visible_rect().size
	var s := render_scale(win, native, Game.low_graphics)
	# The container draws the viewport at its own size, scaled by s: a
	# non-integer stretch_shrink is not possible, a scale is.
	screen.stretch = false
	viewport.size = render_size(win, native, Game.low_graphics)
	screen.scale = Vector2(s, s)
	var grid := Vector2(viewport.size) if Game.psx_effects else Vector2(4096, 4096)
	RenderingServer.global_shader_parameter_set(&"psx_resolution", grid)


func _apply_settings() -> void:
	_fit()
	(screen.material as ShaderMaterial).set_shader_parameter(&"enabled", Game.psx_effects)
	RenderingServer.global_shader_parameter_set(&"psx_affine", 1.0 if Game.psx_effects else 0.0)


func capture_mouse(on: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


## The one walking about: the digger while the Expedition lasts, else the city's.
var actor: CharacterBody3D


func player() -> CharacterBody3D:
	if is_instance_valid(actor):
		return actor
	return world.get_node("Player")


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player().add_look(event.screen_relative)
	elif event is InputEventMouseButton and event.pressed and not Game.ui_blocking \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		capture_mouse(true)


## Puts a saved walk back: the state first (Game, lamps, markers), then the
## player where they stood.
func _restore(data: Dictionary) -> void:
	if data.is_empty():
		return
	SaveGame.apply(data)
	var p := player()
	p.global_position = data.get("pos", p.global_position)
	p.set_view(float(data.get("yaw", p.rotation.y)), float(data.get("pitch", p.head.rotation.x)))


## From the first step of a played walk on (never in automation): save on every
## find, errand and lamp, every SaveGame.AUTOSAVE_SECONDS, and on quit; and keep
## the session log.
func _start_saving(how := "new") -> void:
	_saving = true
	# and a log of the walk for playtests (SessionLog), where a file can be kept
	if SessionLog.supported():
		var log := SessionLog.new()
		log.name = "SessionLog"
		add_child(log)
		log.begin(how, player())
	Game.discovered.connect(func(_d: Discovery, _new: bool) -> void: save_now())
	Game.quest_changed.connect(func(_id: String, _s: int) -> void: save_now())
	Game.lamp_lit.connect(func(_l: int, _t: int) -> void: save_now())
	Game.save_requested.connect(save_now)
	var timer := Timer.new()
	timer.wait_time = SaveGame.AUTOSAVE_SECONDS
	timer.autostart = true
	timer.timeout.connect(save_now)
	add_child(timer)


## The camp and the dream have their own coordinates. Always resume in city space.
func walk_snapshot() -> Dictionary:
	if Game.dreaming:
		return world.get_node("Dream").city_snapshot()
	var p: CharacterBody3D = world.get_node("Player")
	var data := SaveGame.snapshot(p.global_position, p.rotation.y, p.head.rotation.x)
	if _intro != "":
		data.intro = _intro
	return data


func save_now() -> Error:
	if not _saving:
		return OK
	var err := SaveGame.write(walk_snapshot())
	if err != OK:
		push_warning("Save failed: " + error_string(err))
		$HUD.show_toast("UI_SAVE_FAILED")
	return err


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_request_quit()


func _finish_quit() -> void:
	_quitting = true
	await preload("res://scripts/core/world_audio.gd").finish_run(get_tree())


func _request_quit() -> void:
	if _quitting or (is_instance_valid(_quit_dialog) and _quit_dialog.visible):
		return
	if save_now() == OK:
		_finish_quit()
		return
	var paused := get_tree().paused
	var mouse := Input.mouse_mode
	get_tree().paused = true
	capture_mouse(false)
	_quit_dialog = ConfirmationDialog.new()
	_quit_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	_quit_dialog.title = tr("UI_SAVE_FAILED")
	_quit_dialog.dialog_text = tr("UI_QUIT_UNSAVED")
	_quit_dialog.ok_button_text = tr("UI_QUIT")
	_quit_dialog.cancel_button_text = tr("UI_BACK")
	_quit_dialog.confirmed.connect(_finish_quit)
	_quit_dialog.canceled.connect(func() -> void:
		get_tree().paused = paused
		Input.mouse_mode = mouse
		_quit_dialog.queue_free())
	add_child(_quit_dialog)
	_quit_dialog.popup_centered()
	_quit_dialog.get_cancel_button().grab_focus()
