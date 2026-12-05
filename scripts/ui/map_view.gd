class_name MapView
extends Control
## The way-book's map: the town drawn from above, as a traveller would sketch
## it. Shore, pier, the Street of the Jars, the squares and the Royal Kurgan
## come from Topo and the districts' own constants, so the sketch moves when
## the town does. A place is named once the walk has reached it (Game.visited,
## or a find made there), with how many of its finds are in hand; the finds
## themselves are never marked: where to look is the journal's hint, not a dot.
## North (−z) is up, the strait (+x) on the right.

const STEPPE := preload("res://scripts/world/steppe.gd")
const PARK := preload("res://scripts/world/park.gd")
## The part of the world the sketch shows (x, z).
const WORLD := Rect2(-190.0, -80.0, 300.0, 160.0)
const INK := Color("#3a2a18")
const PAPER := Color("#d8c39a")
const PAPER_DARK := Color("#b9a073")
const SEA := Color("#7d8f86")
const DONE := Color("#7a4f12")
const FAINT := Color(0.23, 0.16, 0.09, 0.45)

static var _shore: PackedVector2Array


## The named places: zone key, where its name goes (x, z).
static func places() -> Array:
	return [
		["LOC_HILL", Topo.HILL_CENTER + Vector2(4, -13)],
		["LOC_STREET", Vector2(-34.0, 10.0)],
		["LOC_AGORA", Topo.AGORA_CENTER + Vector2(0, -16)],
		["LOC_SANCTUARY", Topo.SANCT_CENTER + Vector2(0, -11)],
		["LOC_SHORE", Vector2(58.0, 30.0)],
		["LOC_KURGAN", Topo.KURGAN_CENTER],
	]


## World (x, z) to a point in a box of this size: the world fitted whole and
## centred, its proportions kept.
static func to_map(p: Vector2, box: Vector2) -> Vector2:
	var k := minf(box.x / WORLD.size.x, box.y / WORLD.size.y)
	var off := (box - WORLD.size * k) / 2.0
	return off + (p - WORLD.position) * k


## The city's finds of this place: [found, all].
static func tally(loc: String) -> Vector2i:
	var out := Vector2i.ZERO
	for d: Discovery in Game.registry.values():
		if d.epilogue or d.location != loc:
			continue
		out.y += 1
		if Game.has_found(String(d.id)):
			out.x += 1
	return out


## Reached: walked into, or something found there (a save from before the map).
static func known(loc: String) -> bool:
	return Game.visited.has(loc) or tally(loc).x > 0


## The waterline, sampled once along the shown z.
static func shore() -> PackedVector2Array:
	if _shore.is_empty():
		var z := WORLD.position.y
		while z <= WORLD.end.y:
			_shore.append(Vector2(Topo.waterline_x(z), z))
			z += 4.0
	return _shore


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()  # the player's mark follows the camera even with the book open


func _m(p: Vector2) -> Vector2:
	return to_map(p, size)


func _rect(c: Vector2, half: Vector2, fill: Color, line: Color) -> void:
	var r := Rect2(_m(c - half), _m(c + half) - _m(c - half))
	draw_rect(r, fill)
	draw_rect(r, line, false, 2.0)


func _circle(c: Vector2, r: float, fill: Color, line: Color) -> void:
	var k := (_m(Vector2(r, 0)) - _m(Vector2.ZERO)).x
	draw_circle(_m(c), k, fill)
	draw_arc(_m(c), k, 0.0, TAU, 32, line, 2.0)


func _poly(pts: Array, width: float, col: Color) -> void:
	var line := PackedVector2Array()
	for p: Vector3 in pts:
		line.append(_m(Vector2(p.x, p.z)))
	draw_polyline(line, col, width)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	# the world is fitted by its height; the paper and the strait run on to the box's sides
	var lo := Vector2.ZERO
	var hi := size
	# the strait
	var sea := PackedVector2Array()
	for p: Vector2 in shore():
		sea.append(_m(p))
	sea.append(Vector2(hi.x, sea[-1].y))
	sea.append(Vector2(hi.x, sea[0].y))
	draw_colored_polygon(sea, SEA)
	draw_polyline(sea.slice(0, shore().size()), INK, 2.0)
	var n := shore().size()
	for i in 6:
		var at := _m(shore()[int((i + 0.5) / 6.0 * n)])
		draw_line(Vector2(at.x + 18, at.y), Vector2(hi.x - 10, at.y), Color(INK, 0.25), 1.0)
	# the steppe's barrows, then the Royal Kurgan
	for k: Array in STEPPE.KURGANS:
		var c := Vector2(k[0], k[1])
		if WORLD.has_point(c):
			_circle(c, k[2] * 0.6, PAPER_DARK, FAINT)
	_circle(Topo.KURGAN_CENTER, RoyalKurgan.MOUND_R, PAPER_DARK, INK)
	# the park's walks, the street, the squares
	for side: float in [1.0, -1.0]:
		for w: Array in PARK.walks(side):
			_poly(w[0], 2.0, FAINT)
	_poly(Topo.STREET, 6.0, INK)
	_rect(Topo.HILL_CENTER, Topo.HILL_HALF, PAPER_DARK, INK)
	_rect(Topo.AGORA_CENTER, Topo.AGORA_HALF, PAPER_DARK, INK)
	_rect(Topo.HOUSE_CENTER, Topo.HOUSE_HALF, PAPER_DARK, FAINT)
	_rect(Topo.SANCT_CENTER, Topo.SANCT_HALF, PAPER_DARK, INK)
	var pier_c := Vector2((Topo.pier_x0() + Topo.pier_x1()) / 2.0, Topo.PIER_Z)
	_rect(pier_c, Vector2((Topo.pier_x1() - Topo.pier_x0()) / 2.0, Topo.PIER_HALF * 2.0), PAPER_DARK, INK)
	draw_rect(Rect2(lo, hi - lo), INK, false, 3.0)
	_names()
	_compass(Vector2(hi.x - 34, lo.y + 60))
	_you()


func _text(at: Vector2, s: String, px: int, col: Color) -> void:
	var f := get_theme_default_font()
	var fs := UiStyle.scaled(px)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at + Vector2(-w / 2.0, fs * 0.35)
	for o: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		draw_string(f, p + o * 1.5, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PAPER)
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _names() -> void:
	for pl: Array in places():
		var loc: String = pl[0]
		var at := _m(pl[1])
		if not known(loc):
			_text(at, "?", 26, FAINT)
			continue
		var t := tally(loc)
		var all_found := t.y > 0 and t.x == t.y
		_text(at, tr(loc), 20, DONE if all_found else INK)
		if t.y > 0:
			_text(at + Vector2(0, UiStyle.scaled(22)), "%d / %d" % [t.x, t.y], 17, DONE if all_found else INK)


func _compass(c: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -22), c + Vector2(7, 4), c + Vector2(-7, 4)]), INK)
	draw_line(c + Vector2(0, 4), c + Vector2(0, 18), INK, 2.0)
	_text(c + Vector2(0, -34), tr("UI_MAP_NORTH"), 16, INK)


## Where the player stands and looks: a small arrow.
func _you() -> void:
	var pl := get_tree().get_first_node_in_group(&"player") as Node3D
	if pl == null or not pl.is_inside_tree():
		return
	var p := Vector2(pl.global_position.x, pl.global_position.z)
	if not WORLD.has_point(p):
		return  # the dream or the prologue's sea
	var c := _m(p)
	var fwd := -pl.global_basis.z
	var d := Vector2(fwd.x, fwd.z).normalized()
	if d == Vector2.ZERO:
		d = Vector2.UP
	var n := Vector2(-d.y, d.x)
	var tri := PackedVector2Array([c + d * 13.0, c - d * 7.0 + n * 8.0, c - d * 3.0, c - d * 7.0 - n * 8.0])
	draw_colored_polygon(tri, Color("#9e2b1e"))
	draw_polyline(tri + PackedVector2Array([tri[0]]), INK, 1.5)
