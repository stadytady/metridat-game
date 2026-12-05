class_name Music
extends Node
## The game's music, on its own bus (Game.music_bus, level Game.music_volume).
## Little of it, and only on cues, so the town's own sounds stay in front:
## a tune on the title screen, a short run on the lyre for a find, the aulos
## once when the lamps are lit, a phrase now and then by day when a new place
## is reached, and low strings as the dream begins. Tunes and instruments come
## from tools/gen_assets.py (music_*). Only the live game has it (Main adds it
## with the title screen); automation and the trailer play without.

const TRACKS := {
	"title": preload("res://assets/audio/music_title.wav"),
	"dusk": preload("res://assets/audio/music_dusk.wav"),
	"dream": preload("res://assets/audio/music_dream.wav"),
	"find": preload("res://assets/audio/music_find.wav"),
	"day_0": preload("res://assets/audio/music_day_0.wav"),
	"day_1": preload("res://assets/audio/music_day_1.wav"),
	"day_2": preload("res://assets/audio/music_day_2.wav"),
}
const DAY_PHRASES := ["day_0", "day_1", "day_2"]
## By day a phrase at most this often (s of play), and not in the first minute
## and a half: the walk starts with the town, not with a tune.
const PHRASE_GAP := 240.0
const FIRST_PHRASE := 90.0
## How far the playing tune sinks under a find's run (dB), and how long fades take.
const DUCK_DB := -10.0
const FADE := 2.0

var _main_player: AudioStreamPlayer
var _sting: AudioStreamPlayer
var _playing := ""
var _clock := 0.0
var _last_phrase := -INF
var _phrases := 0
var _dusk_played := false
var _hour_was := -1.0
var _fade: Tween
var _duck: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the title screen holds the tree
	Game.music_bus()
	_main_player = _player("Tune")
	_sting = _player("Sting")
	Game.discovered.connect(func(d: Discovery, is_new: bool) -> void:
		if is_new and not d.epilogue:
			find())
	Game.location_entered.connect(func(_title: String) -> void:
		if phrase_due(_clock, _last_phrase, _hour(), _busy()):
			_last_phrase = _clock
			play(DAY_PHRASES[_phrases % DAY_PHRASES.size()])
			_phrases += 1)
	Game.dream_changed.connect(func(on: bool) -> void:
		if on:
			play("dream")
		else:
			stop())


func _player(n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = n
	p.bus = Game.MUSIC_BUS
	add_child(p)
	return p


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_clock += delta
	var h := _hour()
	if h < 0.0:
		return
	if _hour_was >= 0.0 and not Game.prologue and not Game.dreaming \
			and dusk_due(_hour_was, h, _dusk_played):
		_dusk_played = true
		play("dusk")
	_hour_was = h


## Once a walk, when the hour passes the town's lamps (DayCycle.LAMPS_ON):
## not for a walk restored after dusk, which never sees the hour cross it.
static func dusk_due(was: float, now: float, played: bool) -> bool:
	return not played and was < DayCycle.LAMPS_ON and now >= DayCycle.LAMPS_ON


## A day phrase on reaching a place: by day only, not over other music, not
## in the first minute and a half, and no more often than PHRASE_GAP.
static func phrase_due(clock: float, last: float, hour: float, busy: bool) -> bool:
	return not busy and hour >= 0.0 and hour < DayCycle.LAMPS_ON \
			and clock >= FIRST_PHRASE and clock - last >= PHRASE_GAP


func _busy() -> bool:
	return Game.prologue or Game.dreaming or _main_player.playing


func _hour() -> float:
	var world: Node = get_parent().get("world") if get_parent() else null
	var atm: Node = world.get_node_or_null("Atmosphere") if world else null
	return float(atm.t) if atm else -1.0


## What the tune player has on (empty when quiet).
func playing() -> String:
	return _playing if _main_player.playing else ""


func play(track: String) -> void:
	if _fade:
		_fade.kill()
	_main_player.stream = TRACKS[track]
	_main_player.volume_db = 0.0
	_main_player.play()
	_playing = track


func stop(fade: float = FADE) -> void:
	if not _main_player.playing:
		return
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_main_player, "volume_db", -40.0, fade)
	_fade.tween_callback(_main_player.stop)


## The title's tune while the start screen is up, faded out as the walk begins.
func title(on: bool) -> void:
	if on:
		play("title")
	elif _playing == "title":
		stop()


## The lyre's run for a find, over whatever plays, which sinks under it.
func find() -> void:
	_sting.stream = TRACKS["find"]
	_sting.play()
	if not _main_player.playing:
		return
	if _duck:
		_duck.kill()
	var base := _main_player.volume_db
	_duck = create_tween()
	_duck.tween_property(_main_player, "volume_db", base + DUCK_DB, 0.25)
	_duck.tween_interval((TRACKS["find"] as AudioStream).get_length() - 0.5)
	_duck.tween_property(_main_player, "volume_db", base, 1.0)
