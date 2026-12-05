class_name SaveGame
extends RefCounted
## The walk saved between sessions: what was found, the errands, who was heard
## out, which lamps burn, and where the player stands. Settings and
## achievements keep their own files. Written by Main as things happen (a find,
## an errand, a lamp, every AUTOSAVE_SECONDS) and on quit; never in the
## prologue or the dream, which are left and entered behind their own fades.

## The first slot's file: the one save there was before slots, so it carries on.
const PATH := "user://save.cfg"
const SLOTS := 3
const VERSION := 1
const AUTOSAVE_SECONDS := 20.0


## The slot this walk is saved in: the title sets it as a walk is started or
## continued, and Main writes there.
static var slot := 0


static func slot_path(i: int) -> String:
	return PATH if i == 0 else "user://save_%d.cfg" % (i + 1)


static func current() -> String:
	return slot_path(slot)


## The most recently saved of these files (its index), or -1 when none holds a walk.
static func latest(paths: Array) -> int:
	var best := -1
	var at := -INF
	for i in paths.size():
		var d := read(String(paths[i]))
		if d.is_empty():
			continue
		var t := float(d.get("saved_at", FileAccess.get_modified_time(String(paths[i]))))
		if t > at:
			at = t
			best = i
	return best


## A lamp is known by where it stands (a decimetre grid): its index in
## Game.lamps follows the order districts enter the tree, which a new district
## would shift.
static func lamp_key(pos: Vector3) -> String:
	return "%d,%d,%d" % [roundi(pos.x * 10.0), roundi(pos.y * 10.0), roundi(pos.z * 10.0)]


## The state as plain data.
static func snapshot(player_pos: Vector3, player_yaw: float) -> Dictionary:
	var lamps: Array[String] = []
	for l: Node in Game.lamps:
		if l.lit:
			lamps.append(lamp_key((l as Node3D).global_position))
	return {
		"version": VERSION,
		"found": Game.found.keys(),
		"visited": Game.visited.keys(),
		"talked": Game.talked.duplicate(),
		"talks": Game.talks.duplicate(),
		"quests": Game.quests.duplicate(),
		"lamps": lamps,
		"weather": Game.weather_seed,
		"obols": Game.obols,
		"bag": Game.bag.duplicate(),
		"deeds": Game.deeds.duplicate(),
		"jobs": Game.jobs.duplicate(),
		"saved_at": int(Time.get_unix_time_from_system()),
		"pos": player_pos,
		"yaw": player_yaw,
	}


static func write(data: Dictionary, path := "") -> Error:
	path = path if path != "" else current()
	var cfg := ConfigFile.new()
	for k: String in data:
		cfg.set_value("save", k, data[k])
	return cfg.save(path)


## The saved state, or {} when there is none or it is from another version.
static func read(path := "") -> Dictionary:
	path = path if path != "" else current()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK or int(cfg.get_value("save", "version", 0)) != VERSION:
		return {}
	var out := {}
	for k: String in cfg.get_section_keys("save"):
		out[k] = cfg.get_value("save", k)
	return out


static func exists(path := "") -> bool:
	return not read(path).is_empty()


static func erase(path := "") -> void:
	path = path if path != "" else current()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Puts the saved state back without the fanfare of first times: no panels,
## no toasts, no catch of a flame; the world hears state_restored and redraws.
static func apply(data: Dictionary) -> void:
	Game.found.clear()
	for id: Variant in data.get("found", []):
		Game.found[StringName(id)] = true
	# a save from before the map: the places of its finds are known, the rest come back as walked
	Game.visited.clear()
	for loc: Variant in data.get("visited", []):
		Game.visited[String(loc)] = true
	Game.talked = (data.get("talked", {}) as Dictionary).duplicate()
	Game.talks = (data.get("talks", {}) as Dictionary).duplicate()
	Game.quests.clear()
	var quests: Dictionary = data.get("quests", {})
	for id: Variant in quests:
		Game.quests[String(id)] = int(quests[id])
	Game.weather_seed = int(data.get("weather", 0))
	# a save from before the purse had one: it starts as a new walk does
	Game.obols = int(data.get("obols", Goods.START_OBOLS))
	Game.bag = (data.get("bag", {}) as Dictionary).duplicate()
	Game.deeds = (data.get("deeds", {}) as Dictionary).duplicate()
	Game.jobs = (data.get("jobs", {}) as Dictionary).duplicate()
	var lit: Array = data.get("lamps", [])
	for l: Node in Game.lamps:
		if lamp_key((l as Node3D).global_position) in lit:
			l.light_quietly()
	Game.state_restored.emit()
