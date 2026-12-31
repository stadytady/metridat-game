extends Node
## Autoload: input map, settings and discovery state. UI and world talk
## through its signals instead of holding references to each other.

signal discovered(discovery: Discovery, is_new: bool)
signal inspect_closed
signal location_entered(title: String)
signal settings_changed
## A saved walk was put back (SaveGame.apply): redraw from Game's state, quietly.
signal state_restored
## Save now (the pause menu's Quit asks before the tree goes away).
signal save_requested
signal conversation_finished
## Sosias agreed to let the player strike a coin (striker.dialogue): Mint opens
## the panel once the talk has closed.
signal mint_requested
## The player finished a coin at his anvil: "crisp", "fair" or "smudged".
signal coin_struck(quality: String)
## The player put down the mouse for the pad or back: legends and texts redraw.
signal device_changed

## Where the settings live (tests point it elsewhere, not to overwrite the player's).
var settings_path := "user://settings.cfg"

var mouse_sensitivity := 1.0
## Field of view in degrees (running widens it by RUN_FOV more).
var fov := 72.0
const FOV_MIN := 60.0
const FOV_MAX := 100.0
## action -> physical key, only for keys the player moved (Keys.DEFAULT_KEYS otherwise).
var key_binds := {}
## True while the last thing touched was the gamepad.
var pad := false
var invert_y := false
## Master volume, 0 (mute) .. 1; set_volume() applies it to the Master bus.
var master_volume := 1.0
## The music's own level under the master, 0 (off) .. 1, on the Music bus.
var music_volume := 0.7
const MUSIC_BUS := &"Music"
var psx_effects := true
## Camera sway: the head bob and the widening when running. Off for anyone who
## gets sick from it; the view then moves only where the player moves it.
var head_bob := true
## Short lines for sounds heard off screen (a dog, the loom, the chorus, rain).
var captions := false
var low_graphics := false
## Every UI text is drawn at its size times this (UiStyle).
var text_scale := 1.0
const TEXT_MIN := 1.0
const TEXT_MAX := 1.4
## A sound asks for its caption (HUD draws it): a translation key.
signal caption_requested(key: String)
## Townspeople talk among themselves (TownTalk): who (a name key) and the line.
signal bark_requested(who: String, line: String)
## The same caption is not repeated sooner than this (ms, wall clock).
const CAPTION_GAP_MS := 7000
var _caption_at := {}
## "en" or "ru". Empty until settings load: then the system language decides.
var language := ""
const LANGUAGES := ["en", "ru"]

## id -> Discovery, filled by inspectables as they enter the tree.
var registry := {}
var found := {}
## Places the walk has reached (LOC_* keys of the zones), for the way-book's map.
var visited := {}
## The walk's weather (Weather.rain_at): drawn at a new walk, kept in the save;
## 0 is a dry walk, which is what automation always gets.
var weather_seed := 0
## The developer menu's weather (Weather.DRY / SHOWER / STORM) over the walk's
## own; -1 follows the seed. Not saved: it is a tool, not part of the walk.
var weather_override := -1
## Overrides the hour for automation (screenshots); negative = follow progress.
var time_override := -1.0
## Lamps along the route: registered as they enter the tree.
var lamps: Array[Node] = []
signal lamp_lit(lit: int, total: int)
signal dialogue_requested(npc: Node)
## npc_id -> true once the whole conversation was heard.
var talked := {}
## How many times each Npc has been talked to: the second visit has its own line.
var talks := {}
## Errands (Quests): id -> Quests.NONE / TAKEN / FOUND / DONE.
var quests := {}
signal quest_changed(id: String, state: int)
## The purse (obols), the bag (thing id -> count) and the deeds done (Goods):
## all saved with the walk. bag_changed carries the thing and how many came (+)
## or went (-); deed_done starts a scene where it happens.
var obols := Goods.START_OBOLS
var bag := {}
var deeds := {}
## Odd jobs done this walk: id -> times (Goods.JOBS).
var jobs := {}
signal job_done(id: String)
signal bag_changed(id: String, delta: int)
signal purse_changed(obols: int)
signal deed_done(id: String)
## The ship coming in to the pier (Arrival): 0 not yet sighted, 1 on the
## strait or coming alongside, 2 alongside. Arrival keeps it; dialogue reads it.
var harbour_ship := 0
## True from lying down in the abaton until waking: the hour is DayCycle.DREAM.
var dreaming := false
## True while the walk's first scene lasts, the dig in our own day (Expedition):
## the city waits while the camp records work checkpoints.
var expedition := false
var dreamed := false
## The arrival at the pier the evening before, until the morning on the hill.
var prologue := false
## The prologue's own hour: dusk on the pier, then the night aboard and the
## dawn before the hill (Prologue.morning sets it, behind a fade).
var prologue_hour := DayCycle.PROLOGUE
signal prologue_changed(on: bool)
signal dream_requested
signal dream_changed(on: bool)

## True while the info panel or pause menu owns the input.
var ui_blocking := false
## Frame a UI layer closed on: the same Esc must not reopen another layer.
var ui_closed_frame := -1
## Time a UI layer closed: E is ignored for REARM_MS after it, or the press
## that closed a panel (or the next one right after) opens the find again
## and the player gets stuck on it.
var ui_closed_msec := -100000
const REARM_MS := 400


func _ready() -> void:
	# the pad is noticed in the pause menu too
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_settings()
	location_entered.connect(func(title: String) -> void: visited[title] = true)


func _exit_tree() -> void:
	# Static caches would otherwise outlive the resource system at shutdown.
	Mats.clear()
	Props.clear()


func _setup_input() -> void:
	Keys.setup(key_binds)


## The pad was touched (a button, a stick past the dead zone) or the keyboard
## and mouse were: the texts follow whichever is in the hands.
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		set_pad(true)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		set_pad(true)
	elif (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed):
		set_pad(false)
	elif event is InputEventMouseMotion and event.relative.length() > 6.0:
		set_pad(false)


func set_pad(on: bool) -> void:
	if on != pad:
		pad = on
		device_changed.emit()


## Moves an action to key k (swapping with whoever had it) and keeps it.
func bind_key(action: StringName, k: Key) -> void:
	key_binds = Keys.rebind(key_binds, action, k)
	Keys.setup(key_binds)
	save_settings()


func reset_keys() -> void:
	key_binds = {}
	Keys.setup(key_binds)
	save_settings()


func key_for(action: StringName) -> Key:
	return key_binds.get(action, Keys.DEFAULT_KEYS[action])


func set_fov(v: float) -> void:
	fov = clampf(v, FOV_MIN, FOV_MAX)
	save_settings()


func time_target() -> float:
	if time_override >= 0.0:
		return time_override
	if dreaming:
		return DayCycle.DREAM
	if prologue:
		return prologue_hour
	var counts := _city_progress()
	return DayCycle.target_for(counts.x, counts.y)


## From the striker's dialogue: "may I strike one?" - "go on".
func request_mint() -> void:
	mint_requested.emit()


## The potter's boy, his knucklebone back (the errand), asks for a game:
## Knucklebones opens the table once the talk has closed.
signal astragal_requested


func request_astragal() -> void:
	astragal_requested.emit()


func quest_state(id: String) -> int:
	return int(quests.get(id, Quests.NONE))


## For the dialogues: may the giver ask, has the player found it.
func quest_offered(id: String) -> bool:
	return quest_state(id) == Quests.NONE


func quest_ready(id: String) -> bool:
	return quest_state(id) == Quests.FOUND


## Buying, swapping and giving, for the dialogues (Goods has the rules).
func can_buy(id: String) -> bool:
	return Goods.can_buy(id, obols, bag)


func buy(id: String) -> void:
	if not can_buy(id):
		return
	var after: Array = Goods.after_buy(id, obols, bag)
	obols = after[0]
	bag = after[1]
	purse_changed.emit(obols)
	if Goods.NEEDS.has(id):
		bag_changed.emit(String(Goods.NEEDS[id]), -1)
	bag_changed.emit(id, 1)
	save_requested.emit()


func can_swap(swap: String) -> bool:
	return Goods.can_swap(swap, bag)


func swap(swap_id: String) -> void:
	if not can_swap(swap_id):
		return
	bag = Goods.after_swap(swap_id, bag)
	bag_changed.emit(String(Goods.SWAPS[swap_id][0]), -1)
	bag_changed.emit(String(Goods.SWAPS[swap_id][1]), 1)
	save_requested.emit()


func can_give(deed: String) -> bool:
	return Goods.can_give(deed, bag, deeds)


func give(deed: String) -> void:
	if not can_give(deed):
		return
	bag = Goods.after_give(deed, bag)
	deeds[deed] = true
	bag_changed.emit(String(Goods.DEEDS[deed][0]), -1)
	deed_done.emit(deed)
	save_requested.emit()


func has_item(id: String) -> bool:
	return int(bag.get(id, 0)) > 0


func deed(id: String) -> bool:
	return deeds.get(id, false)


func can_take_job(job: String) -> bool:
	return Goods.can_take_job(job, bag, jobs)


func take_job(job: String) -> void:
	if not can_take_job(job):
		return
	bag = Goods.after_take_job(job, bag)
	bag_changed.emit(String(Goods.JOBS[job][1]), 1)
	save_requested.emit()


func can_deliver(job: String) -> bool:
	return Goods.can_deliver(job, bag)


func deliver(job: String) -> void:
	if not can_deliver(job):
		return
	var after: Array = Goods.after_deliver(job, obols, bag, jobs)
	obols = after[0]
	bag = after[1]
	jobs = after[2]
	bag_changed.emit(String(Goods.JOBS[job][1]), -1)
	purse_changed.emit(obols)
	job_done.emit(job)
	save_requested.emit()


## A thing picked up in the town (Pickup).
func pick_up(id: String) -> void:
	bag[id] = int(bag.get(id, 0)) + 1
	bag_changed.emit(id, 1)
	save_requested.emit()


## Paid for something (Nikon, for his seal ring).
func pay(n: int) -> void:
	obols += n
	purse_changed.emit(obols)


## The errand is done: the giver's life goes on differently (their round, a
## thing in its place, a word in the talk). Saved with the quests, so it
## comes back with a restored walk and is gone on a new one.
func quest_done(id: String) -> bool:
	return quest_state(id) == Quests.DONE


func take_quest(id: String) -> void:
	_quest_step(id, "take")


func pick_quest_item(id: String) -> void:
	_quest_step(id, "pick")


func complete_quest(id: String) -> void:
	_quest_step(id, "give")


func _quest_step(id: String, step: String) -> void:
	var was := quest_state(id)
	var now: int = Quests.next_state(was, step)
	if now != was:
		quests[id] = now
		if now == Quests.DONE:
			var reward := int(Quests.LIST.get(id, {}).get("reward", 0))
			if reward > 0:
				pay(reward)
		quest_changed.emit(id, now)


func lamps_lit() -> int:
	return lamps.filter(func(l: Node) -> bool: return l.lit).size()


func register(d: Discovery) -> void:
	assert(not registry.has(d.id) or registry[d.id] == d, "duplicate discovery id " + d.id)
	registry[d.id] = d


## Many animals ask for the hour every frame. Count both values in one pass
## without allocating key lists, filters or a second set of found IDs.
func _city_progress() -> Vector2i:
	var counts := Vector2i.ZERO
	for id: Variant in registry:
		if registry[id].epilogue:
			continue
		counts.y += 1
		if found.has(id):
			counts.x += 1
	return counts


## The city's finds; the epilogue's do not count.
func total() -> int:
	return _city_progress().y


## Only finds the world still has: a saved walk can name one a later version
## took out, and it must not count (or crash the count).
func found_count() -> int:
	return _city_progress().x


func count_city_finds(ids: Array) -> int:
	var seen := {}
	for id: Variant in ids:
		var key := StringName(id)
		if registry.has(key) and not registry[key].epilogue:
			seen[key] = true
	return seen.size()


## Whether the player has found this (dialogues ask it: people remark on what
## the player found elsewhere in the town).
## A sail on the strait coming in, not yet alongside (sailor.dialogue).
func ship_coming() -> bool:
	return harbour_ship == 1


## The arrived ship lies alongside the pier (sailor, measurer dialogues).
func ship_in() -> bool:
	return harbour_ship == 2


func has_found(id: String) -> bool:
	return found.has(StringName(id))


func mark_found(d: Discovery) -> void:
	var is_new := not found.has(d.id)
	found[d.id] = true
	discovered.emit(d, is_new)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		mouse_sensitivity = clampf(float(cfg.get_value("input", "mouse_sensitivity", 1.0)), 0.1, 4.0)
		invert_y = bool(cfg.get_value("input", "invert_y", false))
		master_volume = clampf(float(cfg.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
		music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.7)), 0.0, 1.0)
		psx_effects = bool(cfg.get_value("video", "psx_effects", true))
		language = String(cfg.get_value("ui", "language", ""))
		fov = clampf(float(cfg.get_value("video", "fov", 72.0)), FOV_MIN, FOV_MAX)
		head_bob = bool(cfg.get_value("video", "head_bob", true))
		captions = bool(cfg.get_value("ui", "captions", false))
		low_graphics = bool(cfg.get_value("video", "low_graphics", false))
		text_scale = clampf(float(cfg.get_value("ui", "text_scale", 1.0)), TEXT_MIN, TEXT_MAX)
		key_binds = {}
		for a: StringName in Keys.DEFAULT_KEYS:
			var k := int(cfg.get_value("keys", String(a), -1))
			if k > 0 and not Keys.reserved(k as Key):
				key_binds = Keys.rebind(key_binds, a, k as Key)
		Keys.setup(key_binds)
	if language not in LANGUAGES:
		language = "ru" if OS.get_locale_language() == "ru" else "en"
	TranslationServer.set_locale(language)
	apply_volume()
	settings_changed.emit()


## The Master bus level for a volume of 0..1: silence at 0, else decibels.
static func volume_db(v: float) -> float:
	return linear_to_db(clampf(v, 0.0001, 1.0))


func apply_volume() -> void:
	var bus := AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_mute(bus, master_volume <= 0.0)
	AudioServer.set_bus_volume_db(bus, volume_db(master_volume))
	var m := music_bus()
	AudioServer.set_bus_mute(m, music_volume <= 0.0)
	AudioServer.set_bus_volume_db(m, volume_db(music_volume))


## The Music bus, made on first use and sent to Master: the project has no bus
## layout file, and the music wants a level of its own.
static func music_bus() -> int:
	var i := AudioServer.get_bus_index(MUSIC_BUS)
	if i < 0:
		i = AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, MUSIC_BUS)
		AudioServer.set_bus_send(i, &"Master")
	return i


func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	apply_volume()
	save_settings()


func set_volume(v: float) -> void:
	master_volume = clampf(v, 0.0, 1.0)
	apply_volume()
	save_settings()


## Redraws every UI text at the new size, at once (UiStyle keeps each one's base).
func set_text_scale(v: float) -> void:
	text_scale = clampf(v, TEXT_MIN, TEXT_MAX)
	UiStyle.rescale(get_tree().root)
	save_settings()
	settings_changed.emit()


## A sound at `pos` asks for its caption: shown only with captions on, within
## `reach` of the listener (the player, unless one is given) and not again
## within `gap_ms` of the last time.
func caption(key: String, pos: Vector3, reach: float, gap_ms := CAPTION_GAP_MS, listener := Vector3.INF) -> bool:
	if not captions:
		return false
	if listener == Vector3.INF:
		var p := get_tree().get_first_node_in_group(&"player") as Node3D
		if p == null:
			return false
		listener = p.global_position
	if listener.distance_to(pos) > reach:
		return false
	var now := Time.get_ticks_msec()
	if now - int(_caption_at.get(key, -1000000)) < gap_ms:
		return false
	_caption_at[key] = now
	caption_requested.emit(key)
	return true


## Switches the UI and all texts; Labels holding translation keys update
## themselves, formatted ones listen for NOTIFICATION_TRANSLATION_CHANGED.
func set_language(lang: String) -> void:
	assert(lang in LANGUAGES)
	language = lang
	TranslationServer.set_locale(lang)
	save_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("input", "invert_y", invert_y)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("video", "psx_effects", psx_effects)
	cfg.set_value("ui", "language", language)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("video", "head_bob", head_bob)
	cfg.set_value("ui", "captions", captions)
	cfg.set_value("video", "low_graphics", low_graphics)
	cfg.set_value("ui", "text_scale", text_scale)
	for a: StringName in key_binds:
		cfg.set_value("keys", String(a), int(key_binds[a]))
	var err := cfg.save(settings_path)
	if err != OK:
		push_warning("settings not saved: %s" % error_string(err))
	settings_changed.emit()


## Every panel calls this when it closes.
func mark_ui_closed() -> void:
	ui_closed_frame = Engine.get_process_frames()
	ui_closed_msec = Time.get_ticks_msec()


## E may act on the world again: no panel open and none closed just now.
func can_interact_now() -> bool:
	return not ui_blocking and Time.get_ticks_msec() - ui_closed_msec >= REARM_MS
