extends "res://tests/test_case.gd"
## The music (Music): little of it, on cues, on its own bus under its own level.

const PATH := "user://test_music_settings.cfg"


func _samples(s: AudioStreamWAV) -> PackedFloat32Array:
	var b := s.data
	var out := PackedFloat32Array()
	out.resize(b.size() / 2)
	for i in out.size():
		out[i] = b.decode_s16(i * 2) / 32000.0
	return out


## The title's tune loops; the cues do not. The loop has no seam to hear.
func test_the_tracks_are_there_and_the_title_loops() -> void:
	for key: String in Music.TRACKS:
		var s: AudioStreamWAV = Music.TRACKS[key]
		check(s != null and s.get_length() > 1.0, "%s is missing or empty" % key)
		var loops := s.loop_mode != AudioStreamWAV.LOOP_DISABLED
		check(loops == (key == "title"), "%s loops: %s" % [key, loops])
	var title: AudioStreamWAV = Music.TRACKS["title"]
	check(title.get_length() > 30.0, "the title's tune is %.1f s" % title.get_length())
	var x := _samples(title)
	check(absf(x[0] - x[x.size() - 1]) < 0.06, "the title's loop jumps %.3f at the seam" % absf(x[0] - x[x.size() - 1]))
	var find: AudioStreamWAV = Music.TRACKS["find"]
	check(find.get_length() < 4.0, "a find's run lasts %.1f s" % find.get_length())


## Dusk's tune once a walk, as the hour passes the lamps; never for a walk
## that starts after them.
func test_dusk_plays_once_as_the_lamps_come_on() -> void:
	var l := DayCycle.LAMPS_ON
	check(Music.dusk_due(l - 0.01, l + 0.001, false), "dusk does not play as the hour crosses the lamps")
	check(not Music.dusk_due(l - 0.01, l + 0.001, true), "dusk plays a second time")
	check(not Music.dusk_due(l + 0.01, l + 0.02, false), "dusk plays without the hour crossing the lamps")
	check(not Music.dusk_due(l - 0.05, l - 0.01, false), "dusk plays before the lamps")


## A phrase by day: not over other music, not at once, not too often, not at night.
func test_day_phrases_are_rare() -> void:
	var day := DayCycle.LAMPS_ON - 0.2
	var t := Music.FIRST_PHRASE + 1.0
	check(Music.phrase_due(t, -INF, day, false), "no phrase on reaching a place by day")
	check(not Music.phrase_due(Music.FIRST_PHRASE - 1.0, -INF, day, false), "a phrase as the walk begins")
	check(not Music.phrase_due(t, t - Music.PHRASE_GAP + 5.0, day, false), "phrases come closer than PHRASE_GAP")
	check(Music.phrase_due(t + Music.PHRASE_GAP, t, day, false), "no phrase after PHRASE_GAP")
	check(not Music.phrase_due(t, -INF, day, true), "a phrase over other music")
	check(not Music.phrase_due(t, -INF, DayCycle.LAMPS_ON + 0.01, false), "a day phrase at night")


## The bus exists under Master, takes the level and mutes at zero; the level
## is saved and has its slider in the pause menu.
func test_the_music_has_its_bus_and_level() -> void:
	var was := [Game.settings_path, Game.music_volume]
	Game.settings_path = PATH
	var bus := Game.music_bus()
	check(bus > 0 and AudioServer.get_bus_send(bus) == &"Master", "the Music bus does not go to Master")
	var n := AudioServer.bus_count
	check(Game.music_bus() == bus and AudioServer.bus_count == n, "asking again made a second Music bus")
	Game.set_music_volume(0.5)
	check(is_equal_approx(AudioServer.get_bus_volume_db(bus), Game.volume_db(0.5)) and not AudioServer.is_bus_mute(bus),
		"half the music does not reach its bus")
	Game.set_music_volume(0.0)
	check(AudioServer.is_bus_mute(bus), "music at zero still plays")
	Game.set_music_volume(0.3)
	Game.music_volume = 1.0
	Game.load_settings()
	check(is_equal_approx(Game.music_volume, 0.3), "the music's level is not saved (%.2f)" % Game.music_volume)
	var menu: CanvasLayer = load("res://scripts/ui/pause_menu.gd").new()
	Engine.get_main_loop().root.add_child(menu)
	menu.open()
	check(is_equal_approx(menu._music.value, 0.3), "the pause menu's slider shows %.2f" % menu._music.value)
	check(menu._music_label.text.contains("30"), "the slider's label reads %s" % menu._music_label.text)
	menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.free()
	Game.settings_path = was[0]
	Game.music_volume = was[1]
	Game.load_settings()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


## Cues: a new find of the city plays the run (a dream's find does not), the
## title's tune goes when the walk starts, the dream brings its strings.
func test_cues_play_their_tunes() -> void:
	var m := Music.new()
	Engine.get_main_loop().root.add_child(m)
	check(m._main_player.bus == Game.MUSIC_BUS and m._sting.bus == Game.MUSIC_BUS, "the music plays off its bus")
	m.title(true)
	check(m.playing() == "title", "the title's tune does not play (%s)" % m.playing())
	var city := Discovery.new()
	Game.discovered.emit(city, true)
	check(m._sting.playing and m._sting.stream == Music.TRACKS["find"], "a find plays no run")
	check(m._duck != null, "the title's tune does not sink under the run")
	m._sting.stop()
	var dream := Discovery.new()
	dream.epilogue = true
	Game.discovered.emit(dream, true)
	check(not m._sting.playing, "the dream's find plays the city's run")
	Game.discovered.emit(city, false)
	check(not m._sting.playing, "seeing a find again plays the run")
	m.title(false)
	check(m._fade != null and m._fade.is_running(), "the title's tune does not fade as the walk starts")
	Game.dream_changed.emit(true)
	check(m.playing() == "dream", "the dream brings no music (%s)" % m.playing())
	Game.dream_changed.emit(false)
	m.free()
