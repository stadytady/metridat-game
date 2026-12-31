class_name SaveGame
extends RefCounted
## The walk saved between sessions: what was found, the errands, who was heard
## out, which lamps burn, and where the player stands. Settings and
## achievements keep their own files. Written by Main as things happen (a find,
## an errand, a lamp, every AUTOSAVE_SECONDS) and on quit. Never store
## another world's coordinates. Optional intro checkpoints resume at a safe stage.

## The first slot's file: the one save there was before slots, so it carries on.
const PATH := "user://save.cfg"
const SLOTS := 3
const VERSION := 1
const CAMP := ["pick", "chipped", "fetch", "brush", "brush_1", "brush_2", "found", "evening"]
const VOYAGE := ["voyage", "pier", "climb"]
const AUTOSAVE_SECONDS := 20.0
enum State { EMPTY, VALID, DAMAGED, INCOMPATIBLE }


## The slot this walk is saved in: the title sets it as a walk is started or
## continued, and Main writes there.
static var slot := 0
static var _walls: Array = []


## Cast east across the same shoreline, pier and kurgan pocket that stop the player.
static func _inside_city(pos: Vector3) -> bool:
	if pos.y < -15 or pos.y > 100:
		return false
	if _walls.is_empty():
		_walls = preload("res://scripts/world/nature.gd").boundary_walls()
	var inside := false
	for wall: Array in _walls:
		var a: Vector3 = wall[0]
		var b: Vector3 = wall[1]
		if (a.z > pos.z) == (b.z > pos.z):
			continue
		if pos.x < lerpf(a.x, b.x, inverse_lerp(a.z, b.z, pos.z)):
			inside = not inside
	return inside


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
static func snapshot(player_pos: Vector3, player_yaw: float, pitch := 0.0) -> Dictionary:
	var lamps: Array[String] = []
	for l: Node in Game.lamps:
		if l.lit:
			lamps.append(lamp_key((l as Node3D).global_position))
	return {
		"version": VERSION,
		"dreamed": Game.dreamed,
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
		"pitch": pitch,
	}


static func write(data: Dictionary, path := "") -> Error:
	path = path if path != "" else current()
	var previous := inspect_slot(path)
	if previous.state == State.INCOMPATIBLE or previous.state == State.DAMAGED:
		return ERR_INVALID_DATA
	var cfg := ConfigFile.new()
	# Detect truncation even at a valid key boundary. Older saves have no header.
	cfg.set_value("integrity", "fields", data.size())
	for k: String in data:
		cfg.set_value("save", k, data[k])
	var tmp := path + ".tmp"
	var err := cfg.save(tmp)
	if err != OK:
		return err
	if FileAccess.get_file_as_string(tmp) != cfg.encode_to_text() or _load_file(tmp).state != State.VALID:
		return ERR_FILE_CORRUPT
	# Keep the last good generation throughout replacement, including on Windows.
	if previous.state == State.VALID and not previous.get("recovered", false):
		err = DirAccess.rename_absolute(path, path + ".bak")
		if err != OK:
			return err
	return DirAccess.rename_absolute(tmp, path)


## The saved state, or {} when there is none or it is from another version.
static func read(path := "") -> Dictionary:
	return inspect_slot(path if path != "" else current()).get("data", {})


static func inspect_slot(path: String) -> Dictionary:
	var primary := _load_file(path)
	if primary.state in [State.VALID, State.INCOMPATIBLE]:
		return primary
	var backup := _load_file(path + ".bak")
	if backup.state == State.VALID:
		backup.recovered = true
		return backup
	return primary if primary.state != State.EMPTY else backup


static func _load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"state": State.EMPTY}
	var cfg := ConfigFile.new()
	var damaged := {"state": State.DAMAGED}
	if cfg.load(path) != OK or not cfg.has_section_key("save", "version"):
		return damaged
	if not cfg.get_value("save", "version") is int:
		return damaged
	if cfg.get_value("save", "version") != VERSION:
		return {"state": State.INCOMPATIBLE}
	var out := {}
	for k: String in cfg.get_section_keys("save"):
		out[k] = cfg.get_value("save", k)
	if cfg.get_value("integrity", "fields", out.size()) != out.size() or not out.get("found") is Array:
		return damaged
	for key in ["found", "visited", "lamps"]:
		if not out.get(key, []) is Array:
			return damaged
		for value: Variant in out.get(key, []):
			if typeof(value) not in [TYPE_STRING, TYPE_STRING_NAME]:
				return damaged
	for key in ["talked", "talks", "quests", "bag", "deeds", "jobs"]:
		if not out.get(key, {}) is Dictionary:
			return damaged
		var entries: Dictionary = out.get(key, {})
		var expected := TYPE_BOOL if key in ["talked", "deeds"] else TYPE_INT
		for id: Variant in entries:
			if typeof(id) not in [TYPE_STRING, TYPE_STRING_NAME] or typeof(entries[id]) != expected:
				return damaged
			if expected == TYPE_INT:
				var count: int = entries[id]
				if count < 0 or (key == "quests" and Quests.LIST.has(id) and count > Quests.DONE):
					return damaged
				if key == "jobs" and Goods.JOBS.has(id) and count > int(Goods.JOBS[id][4]):
					return damaged
	for key in ["weather", "obols", "saved_at"]:
		if not out.get(key, 0) is int:
			return damaged
	if out.get("obols", 0) < 0 or not out.get("pos", Vector3.ZERO) is Vector3:
		return damaged
	if out.has("intro") and out.intro not in CAMP and out.intro not in VOYAGE:
		return damaged
	var pos: Vector3 = out.get("pos", Vector3.ZERO)
	if not pos.is_finite():
		return damaged
	# Keep progress when the player was saved beyond the terrain or while falling.
	if not _inside_city(pos):
		out.pos = Topo.spawn_point()
	for axis in ["yaw", "pitch"]:
		if typeof(out.get(axis, 0)) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(out.get(axis, 0))):
			return damaged
	if not out.get("dreamed", false) is bool:
		return damaged
	return {"state": State.VALID, "data": out}


static func exists(path := "") -> bool:
	return not read(path).is_empty()


static func erase(path := "") -> void:
	path = path if path != "" else current()
	for file: String in [path + ".tmp", path + ".bak", path]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))


## Puts the saved state back without the fanfare of first times: no panels,
## no toasts, no catch of a flame; the world hears state_restored and redraws.
static func apply(data: Dictionary) -> void:
	Game.found.clear()
	Game.dreamed = data.get("dreamed", &"bronze_mirror" in data.get("found", []))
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
