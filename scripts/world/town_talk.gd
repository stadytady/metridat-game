class_name TownTalk
extends Node
## The town talks among itself: neighbours at work trade a few words when the
## player is near enough to hear, shown as a line over the key strip
## (Game.bark_requested; HUD draws it). It is text, not a sound caption, so it
## shows with captions off. Pairs are people who already work side by side;
## each has a couple of exchanges and goes through them in turn. Daytime only,
## one exchange in the town at a time, nothing while a panel or a talk is open.
## All of it is fiction, like everything people say.

## pair -> [npc_id a, npc_id b, speaker key a, speaker key b, exchanges]. An
## exchange is a list of [speaker 0/1, line key].
const PAIRS := {
	"wheel": ["potter", "turner", "NPC_POTTER_NAME", "NPC_BOY_NAME", [
		[[0, "BARK_WHEEL_1A"], [1, "BARK_WHEEL_1B"]],
		[[0, "BARK_WHEEL_2A"], [1, "BARK_WHEEL_2B"]],
	]],
	"pier": ["sailor", "splicer", "NPC_SAILOR_NAME", "BARK_WHO_SAILOR", [
		[[1, "BARK_PIER_1A"], [0, "BARK_PIER_1B"]],
		[[0, "BARK_PIER_2A"], [1, "BARK_PIER_2B"]],
	]],
	"street": ["cobbler", "fig_seller", "BARK_WHO_COBBLER", "BARK_WHO_FIGS", [
		[[1, "BARK_STREET_1A"], [0, "BARK_STREET_1B"]],
		[[0, "BARK_STREET_2A"], [1, "BARK_STREET_2B"]],
	]],
	"kurgan": ["builder", "kurgan_mason", "NPC_BUILDER_NAME", "BARK_WHO_MASON", [
		[[0, "BARK_KURGAN_1A"], [1, "BARK_KURGAN_1B"]],
		[[1, "BARK_KURGAN_2A"], [0, "BARK_KURGAN_2B"]],
	]],
	"quay": ["measurer", "porter0", "NPC_MEASURER_NAME", "BARK_WHO_PORTER", [
		[[1, "BARK_QUAY_1A"], [0, "BARK_QUAY_1B"]],
		[[0, "BARK_QUAY_2A"], [1, "BARK_QUAY_2B"]],
	]],
	"barber": ["barber", "barber_client", "NPC_BARBER_NAME", "BARK_WHO_SHAVED", [
		[[0, "BARK_BARBER_1A"], [1, "BARK_BARBER_1B"]],
		[[0, "BARK_BARBER_2A"], [1, "BARK_BARBER_2B"]],
	]],
	"hill": ["actor", "priest", "NPC_ACTOR_NAME", "NPC_PRIEST_NAME", [
		[[0, "BARK_HILL_1A"], [1, "BARK_HILL_1B"]],
		[[1, "BARK_HILL_2A"], [0, "BARK_HILL_2B"]],
	]],
}
## Heard from this far off the pair's middle (m); the two must stand this close.
const HEAR_R := 9.0
const PAIR_R := 12.0
## Seconds between lines of an exchange, between exchanges of one pair, and
## between any two exchanges in the town.
const LINE_EVERY := 3.6
const PAIR_GAP := 150.0
const TOWN_GAP := 25.0

var _clock := 0.0
var _last := {}
var _last_any := -INF
var _turn := {}
var _npcs := {}
## The exchange under way: [pair, exchange index, started at, lines shown].
var _on: Array = []
var _scan := 0.0


## Whether a pair starts talking now.
static func due(clock: float, last_pair: float, last_any: float, apart: float, hearer: float, busy: bool) -> bool:
	return not busy and apart <= PAIR_R and hearer <= HEAR_R \
			and clock - last_pair >= PAIR_GAP and clock - last_any >= TOWN_GAP


## How many lines of an exchange of `n` are out `since` seconds after it began.
static func lines_out(since: float, n: int) -> int:
	return clampi(floori(since / LINE_EVERY) + 1, 0, n)


func _process(delta: float) -> void:
	_clock += delta
	if not _on.is_empty():
		_play()
		return
	_scan -= delta
	if _scan > 0.0:
		return
	_scan = 0.25
	if _quiet():
		return
	var pl := get_tree().get_first_node_in_group(&"player") as Node3D
	if pl == null:
		return
	for pair: String in PAIRS:
		var two := _pair_nodes(pair)
		if two.is_empty():
			continue
		var a: Vector3 = two[0].global_position
		var b: Vector3 = two[1].global_position
		var mid := (a + b) / 2.0
		if due(_clock, float(_last.get(pair, -INF)), _last_any, a.distance_to(b), pl.global_position.distance_to(mid), false):
			var i := int(_turn.get(pair, 0))
			_turn[pair] = (i + 1) % (PAIRS[pair][4] as Array).size()
			_last[pair] = _clock
			_last_any = _clock
			_on = [pair, i, _clock, 0]
			_play()
			return


## Not now: a panel or a talk is up, the prologue or the dream, or the lamps
## are lit (the day's work is over).
func _quiet() -> bool:
	if Game.ui_blocking or Game.prologue or Game.dreaming:
		return true
	var atm := get_parent().get_node_or_null("Atmosphere")
	return atm != null and float(atm.t) >= DayCycle.LAMPS_ON


func _play() -> void:
	var pair: String = _on[0]
	var lines: Array = (PAIRS[pair][4] as Array)[int(_on[1])]
	var out := lines_out(_clock - float(_on[2]), lines.size())
	while int(_on[3]) < out:
		var l: Array = lines[int(_on[3])]
		Game.bark_requested.emit(String(PAIRS[pair][2 + int(l[0])]), String(l[1]))
		_on[3] = int(_on[3]) + 1
	if int(_on[3]) >= lines.size() and _clock - float(_on[2]) >= LINE_EVERY * lines.size():
		_on = []


## Both people of a pair, there and in sight (not gone under a roof or home).
func _pair_nodes(pair: String) -> Array:
	var ids: Array = [PAIRS[pair][0], PAIRS[pair][1]]
	var out := []
	for id: String in ids:
		var n: Node3D = _npcs.get(id)
		if n == null or not is_instance_valid(n):
			n = null
			for c: Node in get_tree().get_nodes_in_group(&"npc"):
				if c.get("npc_id") == id:
					n = c
			_npcs[id] = n
		if n == null or not n.is_visible_in_tree():
			return []
		out.append(n)
	return out
