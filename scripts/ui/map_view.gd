class_name MapView
extends Control
## The way-book's map: the town cut into a slab of limestone and touched with
## pigment, the way a mason would set it in a stoa wall. Shore, pier, the
## streets and houses, the town wall, the squares, the theatre, the grove and
## the kurgans come from Topo and the districts' own plans, so the slab changes
## when the town does. Mark errands, never undiscovered finds. North is up.
##
## The slab is drawn once per size (it is ~2k strokes); only the
## player's arrow, a child of its own, is redrawn every frame.

const STEPPE := preload("res://scripts/world/steppe.gd")
const PARK := preload("res://scripts/world/park.gd")
const BACKDROP := preload("res://scripts/world/backdrop.gd")
const THEATRE := preload("res://scripts/world/theatre.gd")
const STONE := preload("res://assets/textures/plaster.png")
## The part of the world the slab shows (x, z).
const WORLD := Rect2(-190.0, -88.0, 300.0, 176.0)
## The slab's grain: one texel of the plaster is this many screen pixels.
const GRAIN := 4.0
## Height of the contour lines (m): the hill reads as a hill, not a box.
const CONTOUR_STEP := 6.0
const CONTOUR_CELL := 4.0

## The stone, its grooves and its pigments.
const BEHIND := Color("#1d1610")
const STONE_TINT := Color(1.08, 1.02, 0.92)
const CUT := Color(0.24, 0.17, 0.10, 0.85)
const CUT_FAINT := Color(0.24, 0.17, 0.10, 0.4)
const LIT := Color(1.0, 0.96, 0.84, 0.75)
const OCHRE := Color(0.73, 0.38, 0.12, 0.63)
const RED := Color(0.58, 0.19, 0.10)
const SEA_WASH := Color(0.055, 0.30, 0.34, 0.84)
const OLIVE := Color(0.33, 0.40, 0.18, 0.8)
const CYPRESS := Color(0.16, 0.24, 0.12, 0.85)
const STAIN := Color(0.30, 0.22, 0.12, 0.07)
## Dressed stone: the towers' tops, the kurgan's cut.
const FACED := Color(0.80, 0.72, 0.58)
## The stoa's colonnade runs along this z on the agora's north side (Agora).
const STOA_FRONT := -5.0

static var _shore: PackedVector2Array
static var _contours: Array = []  # [level, PackedVector2Array of segment ends], world x, z
static var _houses: Array = []  # PackedVector2Array of four corners, world x, z

var _you: Control


## World (x, z) to a point in a box of this size: the world fitted whole and
## centred, its proportions kept.
static func to_map(p: Vector2, box: Vector2) -> Vector2:
	var k := minf(box.x / WORLD.size.x, box.y / WORLD.size.y)
	var off := (box - WORLD.size * k) / 2.0
	return off + (p - WORLD.position) * k


## The waterline, sampled once along the shown z.
static func shore() -> PackedVector2Array:
	if _shore.is_empty():
		var z := WORLD.position.y
		while z <= WORLD.end.y:
			_shore.append(Vector2(Topo.waterline_x(z), z))
			z += 4.0
	return _shore


## The land's contour lines by marching squares over Topo.terrain: pairs of
## segment ends (x, z), per level. Worked out once.
static func contours() -> Array:
	if not _contours.is_empty():
		return _contours
	var nx := int(WORLD.size.x / CONTOUR_CELL) + 1
	var nz := int(WORLD.size.y / CONTOUR_CELL) + 1
	var h := PackedFloat32Array()
	h.resize(nx * nz)
	var top := 0.0
	for j in nz:
		for i in nx:
			var v := Topo.terrain(WORLD.position.x + i * CONTOUR_CELL, WORLD.position.y + j * CONTOUR_CELL)
			h[j * nx + i] = v
			top = maxf(top, v)
	var level := CONTOUR_STEP
	while level < top:
		var segs := PackedVector2Array()
		for j in nz - 1:
			for i in nx - 1:
				var c := [h[j * nx + i], h[j * nx + i + 1], h[(j + 1) * nx + i + 1], h[(j + 1) * nx + i]]
				var at := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
				var cross := PackedVector2Array()
				for e in 4:
					var a: float = c[e]
					var b: float = c[(e + 1) % 4]
					if (a < level) != (b < level):
						var p: Vector2 = (at[e] as Vector2).lerp(at[(e + 1) % 4], (level - a) / (b - a))
						cross.append(WORLD.position + p * CONTOUR_CELL)
				if cross.size() >= 2:
					segs.append(cross[0])
					segs.append(cross[1])
				if cross.size() == 4:
					segs.append(cross[2])
					segs.append(cross[3])
		_contours.append([level, segs])
		level += CONTOUR_STEP
	return _contours


## The back streets' houses as footprints (four corners, x, z).
static func houses() -> Array:
	if not _houses.is_empty():
		return _houses
	for hs: Dictionary in BACKDROP.plan():
		var yaw: float = hs.yaw
		var ax := Vector2(cos(yaw), -sin(yaw)) * float(hs.w) / 2.0
		var az := Vector2(sin(yaw), cos(yaw)) * float(hs.d) / 2.0
		var c := Vector2(hs.pos.x, hs.pos.y)
		_houses.append(PackedVector2Array([c - ax - az, c + ax - az, c + ax + az, c - ax + az]))
	return _houses


## A steady 0..1 from a point: the slab's chips, wobbles and tufts land in the
## same places every time it is drawn.
static func grain(x: float, y: float) -> float:
	return fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	resized.connect(queue_redraw)
	_you = Control.new()
	_you.name = "You"
	_you.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_you.set_anchors_preset(Control.PRESET_FULL_RECT)
	_you.draw.connect(_draw_you)
	add_child(_you)


func _process(_d: float) -> void:
	if is_visible_in_tree():
		_you.queue_redraw()  # the player's arrow follows the camera even with the book open


func _m(p: Vector2) -> Vector2:
	return to_map(p, size)


func _k() -> float:
	return minf(size.x / WORLD.size.x, size.y / WORLD.size.y)


# --- carving -----------------------------------------------------------------

## A line cut into the stone: the far wall of the groove catches the light (from
## the upper left), the groove itself is in shadow. Points in screen space.
func _cut(pts: PackedVector2Array, w: float, col := CUT) -> void:
	if pts.size() < 2:
		return
	var lit := LIT
	lit.a *= col.a / CUT.a
	var off := PackedVector2Array()
	for p: Vector2 in pts:
		off.append(p + Vector2(w, w) * 0.45)
	draw_polyline(off, lit, maxf(w * 0.7, 1.0))
	draw_polyline(pts, col, w)


## World polyline (x, z) to screen, resampled and wobbled a little: a chisel,
## not a ruler.
func _hand(world: PackedVector2Array, wobble := 0.7, step := 7.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	if world.is_empty():
		return out
	var prev := _m(world[0])
	out.append(prev)
	for i in range(1, world.size()):
		var nxt := _m(world[i])
		var n := maxi(1, int(prev.distance_to(nxt) / step))
		var d := (nxt - prev).normalized()
		var side := Vector2(-d.y, d.x)
		for s in range(1, n + 1):
			var p := prev.lerp(nxt, float(s) / n)
			var j := (grain(world[i].x + s, world[i].y - s) - 0.5) * 2.0 * wobble if s < n else 0.0
			out.append(p + side * j)
		prev = nxt
	return out


func _ring(c: Vector2, r: float, n := 28, wobble := 0.06) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var a := TAU * (i % n) / n
		var rr := r * (1.0 + (grain(c.x + i % n, c.y) - 0.5) * wobble)
		out.append(c + Vector2.from_angle(a) * rr)
	return out


## A rectangle (world centre, half size) cut into the stone, optionally washed.
func _block(c: Vector2, half: Vector2, wash: Color, w := 2.0) -> void:
	var pts := PackedVector2Array([c - half, Vector2(c.x + half.x, c.y - half.y), c + half,
		Vector2(c.x - half.x, c.y + half.y), c - half])
	var hand := _hand(pts, 0.5)
	if wash.a > 0.0:
		draw_colored_polygon(hand.slice(0, hand.size() - 1), wash)
	_cut(hand, w)


# --- the slab ----------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BEHIND)
	var slab := _slab_edge()
	var uvs := PackedVector2Array()
	for p: Vector2 in slab:
		uvs.append(p / (STONE.get_width() * GRAIN))
	draw_colored_polygon(slab, STONE_TINT, uvs, STONE)
	_stains()
	_sea()
	_land()
	_town()
	_kurgans()
	_cracks()
	draw_polyline(slab + PackedVector2Array([slab[0]]), Color(0.12, 0.08, 0.05, 0.9), 2.0)
	_border()
	_compass(Vector2(size.x - 92.0, 92.0))
	_errands(_landmarks())


const LABELS := {
	"LOC_HILL": Vector2(-104, -29), "LOC_STREET": Vector2(-37, 31),
	"LOC_AGORA": Vector2(17, -23), "LOC_SHORE": Vector2(77, 42),
	"LOC_KURGAN": Vector2(-143, 29), "LOC_SANCTUARY": Vector2(40, -54),
}


func _landmarks() -> Array[Rect2]:
	var bounds: Array[Rect2] = []
	var font := get_theme_default_font()
	var px := mini(UiStyle.scaled(25), 29)
	for key: String in LABELS:
		var caption := tr(key)
		var w := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := _m(LABELS[key])
		at.x = clampf(at.x, w * 0.5 + 24, size.x - w * 0.5 - 24)
		var box := Rect2(at - Vector2(w / 2 + 11, 19), Vector2(w + 22, 38))
		bounds.append(box.grow(24))
		draw_rect(box, Color("#32261e"))
		draw_rect(box, UiStyle.GOLD, false, 2)
		draw_string(font, at + Vector2(-w / 2, px * 0.34), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#fff1cc"))
	return bounds


static func active_ids(states: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for id: String in Quests.LIST:
		if states.get(id, Quests.NONE) in [Quests.TAKEN, Quests.FOUND]:
			ids.append(id)
	return ids


func _errands(bounds: Array[Rect2]) -> void:
	var ids := active_ids(Game.quests)
	var used: Array[Vector2] = []
	for i in ids.size():
		var id := ids[i]
		var returning := Game.quest_ready(id)
		for node: Node3D in get_tree().get_nodes_in_group(&"npc" if returning else &"quest_item"):
			if returning:
				if (node as Npc).npc_id != Quests.LIST[id].giver:
					continue
			elif (node as QuestItem).quest != id:
				continue
			var p := node.global_position
			var target := _m(Vector2(p.x, p.z))
			var pin := target
			for turn in 8:
				var candidate := target + Vector2.UP.rotated(turn * PI / 4) * 47
				if not Rect2(Vector2.ZERO, size).grow(-28).has_point(candidate):
					continue
				var clear := true
				for box in bounds:
					clear = clear and not box.has_point(candidate)
				for other in used:
					clear = clear and candidate.distance_to(other) > 42
				if clear:
					pin = candidate
					break
			used.append(pin)
			draw_line(target, pin, BEHIND, 5)
			draw_circle(target, 6, BEHIND)
			draw_circle(pin, 21, BEHIND)
			draw_circle(pin, 18, UiStyle.GOLD)
			draw_string(get_theme_default_font(), pin + Vector2(-16, 9), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 32, 26, BEHIND)
			break


## The slab's outline: straight sawn sides with chips knocked out of them.
func _slab_edge() -> PackedVector2Array:
	var r := Rect2(Vector2(5, 5), size - Vector2(10, 10))
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var out := PackedVector2Array()
	for e in 4:
		var a: Vector2 = corners[e]
		var b: Vector2 = corners[(e + 1) % 4]
		var inward := (b - a).normalized().rotated(PI / 2.0)
		var n := maxi(2, int(a.distance_to(b) / 22.0))
		for s in n:
			var g := grain(e * 31.0 + s, s * 7.0)
			var bite := 5.0 * g * g * g + (4.0 if g > 0.93 else 0.0)  # mostly true, now and then a chip
			out.append(a.lerp(b, float(s) / n) + inward * bite)
	return out


func _stains() -> void:
	for i in 7:
		var c := Vector2(grain(i, 1.0) * size.x, grain(i, 2.0) * size.y)
		var r := 40.0 + grain(i, 3.0) * 90.0
		draw_colored_polygon(_ring(c, r, 18, 0.5).slice(0, 18), STAIN)


func _cracks() -> void:
	for i in 2:
		var from := Vector2(size.x * (0.2 + 0.55 * i), size.y if i == 0 else 0.0)
		var pts := PackedVector2Array([from])
		var p := from
		var dir := Vector2(0.35 - 0.7 * i, -1.0 if i == 0 else 1.0).normalized()
		for s in 9:
			p += dir.rotated((grain(i, s) - 0.5) * 1.2) * 11.0
			pts.append(p)
		_cut(pts, 1.0, CUT_FAINT)


func _border() -> void:
	var r := Rect2(Vector2(16, 16), size - Vector2(32, 32))
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
	_cut(pts, 2.0, CUT)
	draw_rect(r.grow(-6), LIT, false, 1.5)
	for p: Vector2 in pts.slice(0, 4):
		draw_circle(p, 6, CUT)
		draw_circle(p, 3, LIT)


# --- the strait --------------------------------------------------------------

func _sea() -> void:
	var line := _hand(shore(), 1.2)
	# the shore runs north to south; the wash goes on to the slab's edges
	var sea := PackedVector2Array([Vector2(line[0].x, 0.0)]) + line
	sea.append(Vector2(line[-1].x, size.y))
	sea.append(size)
	sea.append(Vector2(size.x, 0.0))
	draw_colored_polygon(_unique(sea), SEA_WASH)
	for inset: float in [7.0, 15.0]:
		var surf := PackedVector2Array()
		for p: Vector2 in line:
			surf.append(p + Vector2(inset, 0))
		draw_polyline(surf, Color(LIT, 0.55 if inset < 10 else 0.25), 2.0)
	_cut(line, 3.0)
	# rows of wave marks, the old way of drawing water
	var k := _k()
	var row := 0
	var y := 24.0
	while y < size.y - 20.0:
		var z := WORLD.position.y + (y - to_map(WORLD.position, size).y) / k
		var x := _m(Vector2(Topo.waterline_x(z), z)).x + 20.0 + (12.0 if row % 2 == 1 else 0.0)
		while x < size.x - 26.0:
			if not _near_pier(Vector2(x, y)):
				_wave(Vector2(x, y))
			x += 42.0
		y += 28.0
		row += 1
	_pier()
	_ship(_m(Vector2(Topo.pier_x1() - 4.0, Topo.PIER_Z - 4.5)), 1.0)
	_ship(_m(Vector2(Topo.pier_x1() + 22.0, Topo.PIER_Z + 26.0)), 0.8)
	_boat(_m(Topo.CAMP_CENTER + Vector2(6.0, 3.0)))


static func _unique(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		if out.is_empty() or not out[-1].is_equal_approx(p):
			out.append(p)
	if out.size() > 1 and out[0].is_equal_approx(out[-1]):
		out.remove_at(out.size() - 1)
	return out


func _near_pier(p: Vector2) -> bool:
	var a := _m(Vector2(Topo.pier_x0(), Topo.PIER_Z))
	var b := _m(Vector2(Topo.pier_x1() + 34.0, Topo.PIER_Z))
	return p.x > a.x - 10.0 and p.x < b.x and absf(p.y - a.y) < 26.0


func _wave(at: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in 6:
		var t := i / 5.0
		pts.append(at + Vector2((t - 0.5) * 14.0, -sin(t * TAU) * 2.2))
	_cut(pts, 1.2, CUT_FAINT)


func _pier() -> void:
	var x0 := Topo.pier_x0()
	var x1 := Topo.pier_x1()
	var half := Topo.PIER_HALF * 2.0
	var c := Vector2((x0 + x1) / 2.0, Topo.PIER_Z)
	_block(c, Vector2((x1 - x0) / 2.0, half), Color(STONE_TINT, 0.0))
	var x := x0 + 2.0
	while x < x1:
		_cut(PackedVector2Array([_m(Vector2(x, Topo.PIER_Z - half)), _m(Vector2(x, Topo.PIER_Z + half))]), 1.0, CUT_FAINT)
		x += 2.5


## A merchant ship from above, bow to the shore (west), her sail as a bar.
func _ship(c: Vector2, s: float) -> void:
	var hull := PackedVector2Array()
	for i in 13:
		var a := TAU * i / 12.0
		hull.append(c + Vector2(cos(a) * 22.0, sin(a) * 6.5 * (1.0 - 0.35 * cos(a))) * s)
	draw_colored_polygon(hull.slice(0, 12), OCHRE)
	_cut(hull, 2.0)
	_cut(PackedVector2Array([c + Vector2(2, -11) * s, c + Vector2(2, 11) * s]), 2.5)


func _boat(c: Vector2) -> void:
	var hull := PackedVector2Array()
	for i in 11:
		var a := TAU * i / 10.0
		hull.append(c + Vector2(cos(a) * 9.0, sin(a) * 3.0))
	_cut(hull, 1.5)


# --- the land ----------------------------------------------------------------

func _land() -> void:
	# contour lines: fainter low down, the hill's crown cut deeper
	for c: Array in contours():
		var level: float = c[0]
		var segs: PackedVector2Array = c[1]
		var col := Color(CUT_FAINT, 0.18 + minf(level / 60.0, 0.25))
		var pts := PackedVector2Array()
		for p: Vector2 in segs:
			pts.append(_m(p))
		draw_multiline(pts, col, 1.0)
	_steppe()
	_grove()


## The world the whole box shows: WORLD and the margins either side of it.
func _seen() -> Rect2:
	var k := _k()
	var lo := WORLD.position - to_map(WORLD.position, size) / k
	return Rect2(lo, size / k)


func _steppe() -> void:
	var step := 9.0
	var seen := _seen()
	var z := seen.position.y + 4.0
	while z < seen.end.y - 4.0:
		var x := seen.position.x + 4.0
		while x < -100.0:
			var p := Vector2(x + grain(x, z) * 6.0, z + grain(z, x) * 6.0)
			if _open_steppe(p):
				_tuft(_m(p), grain(p.x, p.y))
			x += step
		z += step


static func _open_steppe(p: Vector2) -> bool:
	if p.distance_to(Topo.KURGAN_CENTER) < RoyalKurgan.MOUND_R + 10.0:
		return false
	for k: Array in STEPPE.KURGANS:
		if p.distance_to(Vector2(k[0], k[1])) < float(k[2]) + 3.0:
			return false
	return true


func _tuft(at: Vector2, g: float) -> void:
	var lean := (g - 0.5) * 2.0
	for dx: float in [-2.5, 0.0, 2.5]:
		_cut(PackedVector2Array([at + Vector2(dx * 0.4, 0), at + Vector2(dx + lean, -5.0 + absf(dx) * 0.4)]), 1.0, CUT_FAINT)


func _grove() -> void:
	var k := _k()
	for side: float in [1.0, -1.0]:
		for w: Array in PARK.walks(side):
			var pts := PackedVector2Array()
			for p: Vector3 in w[0]:
				pts.append(Vector2(p.x, p.z))
			_cut(_hand(pts, 0.4), 1.2, CUT_FAINT)
	for p: Vector2 in PARK.tree_spots():
		var c := _m(p)
		draw_circle(c, maxf(1.5 * k, 2.5), OLIVE)
		draw_arc(c + Vector2(0.6, 0.6), maxf(1.5 * k, 2.5), 0.0, TAU, 10, LIT, 1.0)
		draw_arc(c, maxf(1.5 * k, 2.5), 0.0, TAU, 10, CUT, 1.0)
	for p: Vector2 in PARK.cypress_spots():
		draw_circle(_m(p), maxf(0.8 * k, 2.0), CYPRESS)


func _kurgans() -> void:
	for kg: Array in STEPPE.KURGANS:
		var c := Vector2(kg[0], kg[1])
		if _seen().grow(-float(kg[2]) * 0.5).has_point(c):
			_mound(c, float(kg[2]) * 0.8, 14)
	_mound(Topo.KURGAN_CENTER, RoyalKurgan.MOUND_R, 30)
	# the royal one's cut from the east, its stone face and the chamber within
	var c := Topo.KURGAN_CENTER
	var face := c.x + RoyalKurgan.FACADE_X
	var cut := RoyalKurgan.CUT_HALF
	draw_colored_polygon(PackedVector2Array([_m(Vector2(face, c.y - cut)), _m(Vector2(c.x + RoyalKurgan.MOUND_R + 2.0, c.y - cut)),
		_m(Vector2(c.x + RoyalKurgan.MOUND_R + 2.0, c.y + cut)), _m(Vector2(face, c.y + cut))]), FACED)
	for s: float in [-1.0, 1.0]:
		_cut(_hand(PackedVector2Array([Vector2(face, c.y + s * cut), Vector2(c.x + RoyalKurgan.MOUND_R + 2.0, c.y + s * cut)]), 0.3), 1.5)
	_cut(PackedVector2Array([_m(Vector2(face, c.y - RoyalKurgan.FACADE_HALF)), _m(Vector2(face, c.y + RoyalKurgan.FACADE_HALF))]), 3.0)
	var ch := RoyalKurgan.CHAMBER_HALF
	_block(c, Vector2(ch, ch), Color(RED, 0.35), 1.5)
	var dromos := PackedVector2Array([_m(Vector2(c.x + ch, c.y)), _m(Vector2(face, c.y))])
	_cut(dromos, 2.0)


## A barrow: its foot, and hachures running down from the crown.
func _mound(c: Vector2, r: float, ticks: int) -> void:
	var cs := _m(c)
	var rs := r * _k()
	draw_colored_polygon(_ring(cs, rs, 28).slice(0, 28), Color(OCHRE, 0.25))
	_cut(_ring(cs, rs, 28), 1.5)
	for i in ticks:
		var a := TAU * (i + 0.5) / ticks
		var dir := Vector2.from_angle(a)
		var long := 0.38 if i % 2 == 0 else 0.25
		_cut(PackedVector2Array([cs + dir * rs * 0.96, cs + dir * rs * (0.96 - long)]), 1.0, CUT_FAINT)


# --- the town ----------------------------------------------------------------

func _town() -> void:
	# the back streets and their stair lanes, faint: the houses tell where they run
	for run: PackedVector2Array in BACKDROP.streets():
		_cut(_hand(run, 0.4, 9.0), 1.6, Color(CUT, 0.58))
	for run: PackedVector2Array in BACKDROP.stairs():
		var pts := _hand(run, 0.3, 9.0)
		for i in range(0, pts.size() - 1, 2):
			_cut(PackedVector2Array([pts[i], pts[i + 1]]), 1.0, CUT_FAINT)
	for h: PackedVector2Array in houses():
		var pts := PackedVector2Array()
		for p: Vector2 in h:
			pts.append(_m(p))
		draw_colored_polygon(pts, Color(RED, 0.28))
		pts.append(pts[0])
		_cut(pts, 1.0)
	_walls()
	_street()
	# the hill's terrace and the theatre cut into it
	_block(Topo.HILL_CENTER, Topo.HILL_HALF, Color(OCHRE, 0.3))
	_theatre()
	# the agora, its stoa along the north
	var ac := Topo.AGORA_CENTER
	var ah := Topo.AGORA_HALF
	_block(ac, ah, Color(OCHRE, 0.22))
	var stoa_back := ac.y - ah.y
	_block(Vector2(ac.x, (stoa_back + STOA_FRONT) / 2.0), Vector2(10.0, (STOA_FRONT - stoa_back) / 2.0), Color(RED, 0.25), 1.5)
	for i in 6:
		_column(Vector2(ac.x - 10.0 + 4.0 * i, STOA_FRONT - 0.6))
	# Myrto's house
	_block(Topo.HOUSE_CENTER, Topo.HOUSE_HALF, Color(RED, 0.3), 1.5)
	# the sanctuary on its height: a peristyle round a cella, the stair up to it
	var sc := Topo.SANCT_CENTER
	var sh := Topo.SANCT_HALF
	_block(sc, sh, Color(OCHRE, 0.25))
	_block(sc, sh * 0.45, Color(RED, 0.35), 1.5)
	var x := sc.x - sh.x + 1.2
	while x <= sc.x + sh.x - 1.1:
		_column(Vector2(x, sc.y - sh.y + 1.2))
		_column(Vector2(x, sc.y + sh.y - 1.2))
		x += 2.3
	_stair(Topo.SANCT_STAIR[0], Topo.SANCT_STAIR[1], Topo.SANCT_STAIR_HALF)


func _column(p: Vector2) -> void:
	var c := _m(p)
	var r := maxf(0.55 * _k(), 2.0)
	draw_circle(c + Vector2(0.7, 0.7), r, LIT)
	draw_circle(c, r, CUT)


func _stair(a3: Vector3, b3: Vector3, half: float) -> void:
	var a := Vector2(a3.x, a3.z)
	var b := Vector2(b3.x, b3.z)
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x) * half
	for s: float in [-1.0, 1.0]:
		_cut(PackedVector2Array([_m(a + n * s), _m(b + n * s)]), 1.2)
	var run := a.distance_to(b)
	var t := 1.0
	while t < run:
		_cut(PackedVector2Array([_m(a + d * t - n), _m(a + d * t + n)]), 1.0, CUT_FAINT)
		t += 1.4


func _street() -> void:
	var mid := PackedVector2Array()
	for p: Vector3 in Topo.STREET:
		mid.append(Vector2(p.x, p.z))
	draw_polyline(_hand(mid, 0.3), Color("#f6db9d"), 2.0 * Topo.STREET_HALF * _k())
	for s: float in [-1.0, 1.0]:
		var edge := PackedVector2Array()
		for i in mid.size():
			var a := mid[maxi(i - 1, 0)]
			var b := mid[mini(i + 1, mid.size() - 1)]
			var d := (b - a).normalized()
			edge.append(mid[i] + Vector2(-d.y, d.x) * Topo.STREET_HALF * s)
		_cut(_hand(edge, 0.4), 2.2)


func _walls() -> void:
	var to := BACKDROP.WALL_X0
	while to < BACKDROP.WALL_X1:
		to += BACKDROP.WALL_SEG
	for side: float in [1.0, -1.0]:
		var z := side * BACKDROP.WALL_Z
		var a := _m(Vector2(BACKDROP.WALL_X0 - 5.0, z))
		var b := _m(Vector2(to - 5.0, z))
		draw_line(a, b, Color(OCHRE, 0.5), maxf(1.8 * _k(), 4.0))
		for o: float in [-0.9, 0.9]:
			_cut(_hand(PackedVector2Array([Vector2(BACKDROP.WALL_X0 - 5.0, z + o), Vector2(to - 5.0, z + o)]), 0.3), 1.2)
	var half := BACKDROP.TOWER_SIZE / 2.0
	for t: Vector3 in BACKDROP.wall_towers():
		_block(Vector2(t.x, t.z), Vector2(half, half), FACED, 1.5)


func _theatre() -> void:
	var c := THEATRE.CENTER
	for i in THEATRE.TIERS + 1:
		var r := THEATRE.INNER_R + i * THEATRE.TIER_DEPTH
		var pts := PackedVector2Array()
		var a := THEATRE.ARC_FROM
		while a <= THEATRE.ARC_TO + 0.01:
			pts.append(_m(c + Vector2.from_angle(deg_to_rad(a)) * r))
			a += 10.0
		_cut(pts, 1.0 if i > 0 else 1.5)
	draw_arc(_m(c), THEATRE.ORCHESTRA_R * _k(), 0.0, TAU, 20, CUT, 1.0)


# --- compass ----------------------------------------------------------------

## A carved star, its north point painted.
func _compass(c: Vector2) -> void:
	var ink := Color("#123138")
	var brass := Color("#eac282")
	draw_circle(c, 57, ink)
	for radius: float in [56.0, 43.0, 29.0]:
		draw_arc(c, radius, 0, TAU, 64, brass, 1.6)
	for i in 48:
		var ray := Vector2.UP.rotated(TAU * i / 48)
		draw_line(c + ray * 46, c + ray * (54 if i % 3 == 0 else 50), brass, 1.6)
	for i in 8:
		var d := Vector2.UP.rotated(TAU * i / 8)
		var tip := c + d * (65 if i % 2 == 0 else 39)
		var side := d.orthogonal() * 9
		var root := c + d * 10
		draw_colored_polygon([c, root + side, tip], Color("#fff1c8"))
		draw_colored_polygon([c, tip, root - side], Color("#dc5737") if i == 0 else brass)
		draw_polyline([root + side, tip, root - side], ink, 1.5)
	draw_circle(c, 8, ink)
	draw_circle(c, 5, brass)


## Where the player stands and looks: an arrow painted in red ochre.
func _draw_you() -> void:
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
	var tri := PackedVector2Array([c + d * 22, c - d * 13 + n * 14, c - d * 6, c - d * 13 - n * 14])
	var edge := tri + PackedVector2Array([tri[0]])
	_you.draw_arc(c, 27, 0, TAU, 48, Color("#602313"), 3)
	_you.draw_arc(c, 25, 0, TAU, 48, Color("#ffedb4"), 2)
	_you.draw_polyline(edge, Color("#421812"), 7)
	_you.draw_colored_polygon(tri, Color("#e33719"))
	_you.draw_polyline(edge, Color("#fff6d5"), 2.5)
