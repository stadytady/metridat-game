extends Node
## 31-second cinematic, rendered in-engine through the same PS1 pipeline.
## Started by `-- --trailer`; record with Movie Maker (tools/trailer.sh):
## --write-movie + --fixed-fps make every frame exact, however slow the GPU.
##
## Afternoon to night, as the game goes, in eight long, slow shots: a crane
## over the terraced city to the strait, low over the steppe in the wind to the
## Royal Kurgan, a storm driving rain down the street to the strait, the Street
## of Jars at work late in the day, the masked chorus in the hill theatre at
## night, the hermit by his lamp under the steppe, the dream's stair down into
## the mound, and the hill at night. A shot may also set the weather ("weather": a Weather kind); the
## storm shot sets the lightning clock so a bolt falls inside it, and the swell
## at its height, and both are given back after it. Each
## shot sets its own hour (the atmosphere snaps to it) and, after dusk, the
## lamps are lit. Camera moves are Catmull-Rom splines through three points,
## short and gently eased at both ends, with a faint handheld drift; cuts are
## one-second dissolves, so the film breathes. Letterbox and titles live inside
## the low-res viewport. Shot boundaries follow the score (night falls at
## 16.6 s, the dream at 22.2 s, the hit lands at 25.4 s).
##
## By default the film is rendered clean: full window resolution, no dither,
## vertex snapping or affine warp (the low-res textures stay). `--psx` keeps
## the game's look; the benchmark always does, it measures the real game.

const DURATION := 31.0
const DISSOLVE := 1.0
const VIEW := Vector2(640, 360)
const BAR := 46.0  # 2.39:1 inside 640x360
const TITLE_AT := 27.6
const FADE_OUT := [30.2, 30.8]
## How much of each shot's move is eased in and out (0 constant speed, 1 smoothstep).
const EASE := 0.6

## start, end, hour (0 afternoon .. 1 night), camera path, look-at path, fov from/to, caption
const SHOTS := [
	# a crane down over the terraced city, hearth smoke on the roofs, to the strait
	{"t": [0.0, 4.4], "hour": 0.0, "fov": [52.0, 48.0], "caption": "The Cimmerian Bosporus, 4th century BCE",
		"pos": [Vector3(-54, 37, 54), Vector3(-46, 34, 47), Vector3(-38, 31, 40)],
		"look": [Vector3(20, 2, 10), Vector3(30, 1.5, 7), Vector3(40, 1, 5)]},
	# low over the steppe in the wind, the feather grass bowing in waves, to the
	# Royal Kurgan's mound beyond
	{"t": [4.4, 8.2], "hour": 0.1, "fov": [46.0, 40.0], "caption": "",
		"pos": [Vector3(-134.0, 22.6, 1.0), Vector3(-136.5, 22.0, 5.5), Vector3(-139.0, 21.6, 10.0)],
		"look": [Vector3(-152.0, 26.0, 50.0), Vector3(-152.5, 25.8, 51.0), Vector3(-153.0, 25.6, 52.0)]},
	# a storm off the strait: down the street between the houses, rain slanting
	# inland, the swell heavy below, lightning over the water
	{"t": [8.2, 12.2], "hour": 0.35, "weather": 2, "fov": [54.0, 50.0], "caption": "",
		"pos": [Vector3(-14.0, 10.3, -0.4), Vector3(-10.0, 9.6, -0.5), Vector3(-6.0, 8.6, -0.8)],
		"look": [Vector3(40.0, 3.0, 2.0), Vector3(45.0, 2.5, 1.0), Vector3(50.0, 2.0, 0.0)]},
	# late afternoon up the Street of Jars: the cobbler at his last, the fig
	# seller on her step, people with sacks and jars, Phormion's jars up the hill
	{"t": [12.2, 16.6], "hour": 0.45, "fov": [50.0, 46.0], "caption": "",
		"pos": [Vector3(-15.0, 12.3, -0.9), Vector3(-17.0, 12.6, -0.7), Vector3(-19.0, 12.95, -0.5)],
		"look": [Vector3(-28.0, 12.0, 1.4), Vector3(-30.0, 12.4, 1.0), Vector3(-32.0, 12.8, 0.6)]},
	# night: the play in the hill theatre, from behind the audience on the tiers,
	# the masked chorus in the orchestra and the lit city beyond
	{"t": [16.6, 19.6], "hour": 1.0, "lamps": true, "fov": [48.0, 42.0], "caption": "",
		"pos": [Vector3(-98.6, 30.9, -1.0), Vector3(-97.8, 30.6, -0.4), Vector3(-97.0, 30.3, 0.2)],
		"look": [Vector3(-89.0, 28.9, 0.3), Vector3(-88.6, 28.8, 0.1), Vector3(-88.2, 28.7, 0.0)]},
	# under the steppe: the hermit's chamber, the old man on his stone by his
	# lamp, the only light; a slow push-in from the foot of the steps
	{"t": [19.6, 22.2], "hour": 1.0, "lamps": true, "fov": [56.0, 48.0], "caption": "",
		"pos": [Vector3(-107.6, 27.3, 72.2), Vector3(-107.1, 27.15, 71.9), Vector3(-106.6, 27.0, 71.6)],
		"look": [Vector3(-104.3, 26.5, 70.0), Vector3(-104.3, 26.45, 70.0), Vector3(-104.3, 26.4, 70.0)]},
	# the dream: down the mound's stair under the stepped vault, towards the
	# lamp in the chamber where someone sleeps
	{"t": [22.2, 25.4], "hour": 1.25, "lamps": true, "fov": [58.0, 54.0], "caption": "",
		"pos": [Vector3(0.0, 61.55, 2681.3), Vector3(0.0, 59.7, 2685.2), Vector3(0.0, 57.9, 2688.8)],
		"look": [Vector3(0.0, 56.9, 2695.0), Vector3(0.0, 56.6, 2696.0), Vector3(0.0, 56.4, 2697.0)]},
	# night on the hill: between the columns, the city and the strait below
	{"t": [25.4, 31.0], "hour": 1.0, "lamps": true, "fov": [56.0, 60.0], "caption": "",
		"pos": [Vector3(-89, 30.0, 0.4), Vector3(-86.5, 30.15, 0.2), Vector3(-83.5, 30.4, 0.0)],
		"look": [Vector3(-20, 18, 0), Vector3(-8, 15, 0), Vector3(4, 12, 0)]},
]

var _t := 0.0
## --trailer-from=S: start S seconds in, to frame one shot without the whole film.
var _from := 0.0
## --benchmark: same camera path in real time (no fixed fps), frame times recorded.
var benchmark := "--benchmark" in OS.get_cmdline_user_args()
var psx := benchmark or "--psx" in OS.get_cmdline_user_args()
## Overlay scale: layout is in 640x360 units, the viewport is larger.
var _k := 1.0
var _frame_ms := PackedFloat32Array()
var _result: Label
var _cam: Camera3D
var _fade: ColorRect
var _ghost: TextureRect
var _shot := -1
var _cut_t := -10.0
var _caption: Label
var _title: Label
var _subtitle: Label


func _ready() -> void:
	var main := get_parent()
	main.get_node("HUD").visible = false
	if not psx:
		Game.psx_effects = false  # not saved: the player's setting stays
		main.native = true
		Game.settings_changed.emit()
		main._fit()
	# layout is in 640x360 units; the viewport is larger (540 at 1080p, or the
	# whole frame for the clean film)
	_k = main.get_viewport().get_visible_rect().size.y / main.screen.stretch_shrink / VIEW.y
	var player: CharacterBody3D = main.player()
	player.set_physics_process(false)
	for n in get_tree().get_nodes_in_group(&"inspectable"):
		n.get_node("Marker").visible = false
	# nor the talk bubbles over the people: a film, not a game screen
	for n: Npc in get_tree().get_nodes_in_group(&"npc"):
		if n.marker:
			n.marker.queue_free()
			n.marker = null
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--trailer-from="):
			_from = a.trim_prefix("--trailer-from=").to_float()
	_t = _from
	# the hermit's lamp burns full in the film, as with oil from the player (not saved)
	Game.deeds["sage_oil"] = true
	Game.deed_done.emit("sage_oil")
	_cam = Camera3D.new()
	_cam.name = "TrailerCamera"
	_cam.far = 4000.0
	_cam.near = 0.1
	main.world.add_child(_cam)
	_cam.make_current()
	_build_overlay(main.viewport)
	if benchmark:
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var music := AudioStreamPlayer.new()
	music.stream = preload("res://assets/audio/trailer_theme.wav")
	music.volume_db = -3.0
	add_child(music)
	if not benchmark:
		music.play()
	_apply(_t)


func _build_overlay(vp: SubViewport) -> void:
	var layer := CanvasLayer.new()
	vp.add_child(layer)
	# Frozen last frame of the previous shot, faded out for the dissolve.
	_ghost = TextureRect.new()
	_ghost.size = VIEW * _k
	_ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ghost.modulate.a = 0.0
	layer.add_child(_ghost)
	for y: float in [0.0, VIEW.y - BAR]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.position = Vector2(0, y) * _k
		bar.size = Vector2(VIEW.x, BAR) * _k
		layer.add_child(bar)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.size = VIEW * _k
	layer.add_child(_fade)
	_caption = _label(11, Color("#e6d6b4"), Vector2(0, VIEW.y - BAR + 17))
	_title = _label(34, Color("#f2c48c"), Vector2(0, 62))
	_title.text = "PANTICAPAEUM"
	_subtitle = _label(13, Color("#e6d6b4"), Vector2(0, 104))
	_subtitle.text = "ECHOES  OF  THE  BOSPORUS"
	for l: Label in [_caption, _title, _subtitle]:
		layer.add_child(l)
	# above the fade, so the last frame can hold the title on black
	layer.move_child(_title, -1)
	layer.move_child(_subtitle, -1)


func _label(size: int, color: Color, pos: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", roundi(size * _k))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", roundi(_k))
	l.add_theme_constant_override("shadow_offset_y", roundi(_k))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos * _k
	l.size = Vector2(VIEW.x, size + 6) * _k
	l.modulate.a = 0.0
	return l


func _process(delta: float) -> void:
	_t += delta
	if benchmark and _t > 0.5:  # skip warm-up (shader compilation)
		_frame_ms.append(delta * 1000.0)
	if _t >= DURATION:
		if benchmark:
			_finish_benchmark()
		else:
			get_tree().quit()
		return
	_apply(_t)


## Reports avg FPS, 1% low and worst frame on screen and in user://benchmark.txt.
func _finish_benchmark() -> void:
	set_process(false)
	var sorted := _frame_ms.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total := 0.0
	for v in sorted:
		total += v
	var avg_ms := total / maxi(n, 1)
	var p99 := sorted[int(n * 0.99)] if n > 0 else 0.0
	var worst := sorted[n - 1] if n > 0 else 0.0
	var report := "Panticapaeum benchmark %s\n%s | %s\nframes %d  avg %.1f FPS (%.2f ms)  1%% low %.1f FPS  worst %.2f ms\n%s\n" % [
		ProjectSettings.get_setting("application/config/version"), RenderingServer.get_video_adapter_name(),
		OS.get_name(), n, 1000.0 / avg_ms, avg_ms, 1000.0 / maxf(p99, 0.001), worst,
		preload("res://scripts/ui/hud.gd").perf_text()]
	var path := "user://benchmark.txt"
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(report)
		f.close()
	print(report, "written to ", ProjectSettings.globalize_path(path))
	_fade.modulate.a = 0.85
	_title.modulate.a = 0.0
	_subtitle.modulate.a = 0.0
	_result = _label(12, Color("#e6d6b4"), Vector2(0, 120))
	_result.size.y = 120
	_result.modulate.a = 1.0
	_result.text = report + "\n" + ProjectSettings.globalize_path(path)
	_fade.get_parent().add_child(_result)
	await get_tree().create_timer(6.0).timeout
	await preload("res://scripts/core/world_audio.gd").finish_run(get_tree())


## The shot's hour, snapped (time_override); after dusk every lamp is lit.
func _set_time(shot: Dictionary) -> void:
	Game.time_override = shot.hour
	var weather: int = shot.get("weather", -1)
	Game.weather_override = weather
	if weather == Weather.STORM:
		# the lightning is a clock (Weather.flash): set it so a bolt falls a
		# second and a half into the shot, and the swell at its height
		var n := 1
		while Weather.bolt_time(n) < 0.0:
			n += 1
		Weather.clock = Weather.bolt_time(n) - 1.5
	Sea.swell = Weather.swell_at(shot.hour, Weather.now(shot.hour))
	if weather != Weather.SHOWER and weather != Weather.STORM:
		_uncover(get_tree().root)
	if shot.get("lamps", false):
		for lamp: Lamp in Game.lamps:
			lamp.interact()


## A cut is not a look away: those who took cover in the rain shot would wait
## for the camera to turn (Weather.duty) and leave the next shot empty. Send
## them back out at the cut.
static func _uncover(n: Node) -> void:
	if n.has_meta(&"cover"):
		n.set_meta(&"cover", false)
	for c in n.get_children():
		_uncover(c)


static func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## Uniform Catmull-Rom through three points, ends clamped.
static func _spline(p: Array, u: float) -> Vector3:
	var pts: Array = [p[0]] + p + [p[-1]]
	var seg := clampi(int(u * 2.0), 0, 1)
	var f := u * 2.0 - seg
	var p0: Vector3 = pts[seg]
	var p1: Vector3 = pts[seg + 1]
	var p2: Vector3 = pts[seg + 2]
	var p3: Vector3 = pts[seg + 3]
	return 0.5 * (2.0 * p1 + (p2 - p0) * f + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f * f
			+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * f * f * f)


func _apply(t: float) -> void:
	var idx := SHOTS.size() - 1
	for i in SHOTS.size():
		if t < SHOTS[i].t[1]:
			idx = i
			break
	if idx != _shot:
		if _shot >= 0:
			# The viewport still holds the outgoing shot's last frame.
			var img := get_parent().viewport.get_texture().get_image() as Image
			if img:  # null under the headless dummy renderer
				_ghost.texture = ImageTexture.create_from_image(img)
				_cut_t = t
		_shot = idx
		_set_time(SHOTS[idx])
	var shot: Dictionary = SHOTS[idx]
	var t0: float = shot.t[0]
	var t1: float = shot.t[1]
	var u := clampf((t - t0) / (t1 - t0), 0.0, 1.0)
	# Every move glides in and out; the dissolves cover the slow ends.
	u = lerpf(u, _ease(u), EASE)
	var drift := Vector3(sin(t * 0.5) * 0.025, sin(t * 0.7 + 1.0) * 0.018, cos(t * 0.4) * 0.02)
	_cam.global_position = _spline(shot.pos, u) + drift
	_cam.look_at(_spline(shot.look, u), Vector3.UP)
	_cam.rotate_object_local(Vector3.FORWARD, deg_to_rad(sin(t * 0.35) * 0.2))
	_cam.fov = lerpf(shot.fov[0], shot.fov[1], u)

	_ghost.modulate.a = 1.0 - clampf((t - _cut_t) / DISSOLVE, 0.0, 1.0)
	var fade := 1.0 - clampf(t / 1.0, 0.0, 1.0)
	fade = maxf(fade, clampf((t - FADE_OUT[0]) / (FADE_OUT[1] - FADE_OUT[0]), 0.0, 1.0))
	_fade.modulate.a = fade

	var into := t - t0
	var out := t1 - t
	_caption.text = shot.caption
	_caption.modulate.a = clampf(into / 0.5, 0.0, 1.0) * clampf((out - 0.2) / 0.4, 0.0, 1.0) if shot.caption != "" else 0.0
	_title.modulate.a = clampf((t - TITLE_AT) / 0.8, 0.0, 1.0)
	_subtitle.modulate.a = clampf((t - TITLE_AT - 0.6) / 0.6, 0.0, 1.0)
