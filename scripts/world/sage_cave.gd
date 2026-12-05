class_name SageCave
extends District
## The sage's cave: a narrow way in at the foot of a rock face by the old quarry
## below the Royal Kurgan, a passage that goes down in steps under the steppe,
## and a low round chamber where an old man sits by his lamp.
##
## The rock is a shelf that juts from the slope, and the cave is in it and under
## it: the terrain leaves a hole over RECT (terrain.gd skips those triangles), and
## the shelf fills it to the edge, a column of rock per CELL. A column is solid
## rock, or the passage/chamber with a floor and a ceiling block. The edge of the
## hole is a grid line of the terrain, and the shelf's sides stand on it and rise
## over the ground, so nothing shows through the seam.
##
## The dark inside is not a light of its own: like the kurgan's dromos it is the
## share of ambient light in the vertex alpha (ambient_at), daylight at the mouth,
## almost none in the chamber; the sage's lamp cuts it with its own light. The
## outer skin of the shelf (its top cap and the edge columns) keeps full ambient,
## so the rock does not go dark under the open sky.
##
## The sage, his cave and what he says are the game's fiction: nobody is known to
## have lived in the quarries of Panticapaeum.

const NPC := preload("res://scripts/npc/npc.gd")
const ATM := preload("res://scripts/world/atmosphere.gd")
const FLICKER := preload("res://scripts/world/flicker.gd")
const DRIPS := preload("res://assets/audio/drips.wav")

## The hole in the terrain and the shelf over it: x, z on the terrain's 3 m grid
## lines (terrain.gd), so the hole is whole cells.
const RECT := Rect2(-117.0, 63.0, 15.0, 12.0)
const CELL := 0.5
## The way in: in the shelf's west face, facing the quarry.
const MOUTH_Z := 69.0
const MOUTH_HALF := 0.5
const MOUTH_H := 2.0
## The passage: a landing inside the mouth, then STEPS steps down of RISE each,
## one per cell, GALLERY_HALF to either side of MOUTH_Z.
const LANDING := 1.5
const STEPS := 12
const RISE := 0.2
const GALLERY_HALF := 1.0
const GALLERY_H := 2.5
## The chamber: a rough oval, its floor at the foot of the steps; the ceiling
## is a low dome, CHAMBER_H at the edge and CHAMBER_DOME more in the middle.
const CHAMBER := Vector2(-106.3, 69.0)
const CHAMBER_R := Vector2(3.0, 4.0)
const CHAMBER_H := 2.4
const CHAMBER_DOME := 0.8
## The shelf's top over the mouth, over the ground everywhere else, and its
## outer skin of full ambient.
const LINTEL := 0.9
const OVER_GROUND := 0.35
const CAP := 0.6
## How fast the face over the mouth falls away eastward (m per m).
const FACE_FALL := 0.3
## Ambient share: at the mouth, at the foot of the steps, in the chamber.
const AMBIENT_MOUTH := 0.55
const AMBIENT_DEEP := 0.05
const AMBIENT_CHAMBER := 0.035

## The sage on a stone, turned to the way in; his lamp on a flat stone by him.
const SAGE := Vector2(-104.2, 69.8)
const SAGE_FACES := Vector2(-107.6, 69.0)
const LAMP := Vector2(-104.4, 70.8)
## The water jar and the heap of sherds.
const JAR := Vector2(-104.2, 67.6)
const SHERDS := Vector2(-105.0, 71.4)
## Where a player stands to speak to him (the walkthrough stops here).
const LISTEN := Vector2(-106.2, 69.2)
## His lamp, low, and with oil from the player (Goods deed "sage_oil") full.
const LAMP_LOW := 0.6
const LAMP_FULL := 1.4

var _lamp: OmniLight3D


static func x0() -> float:
	return RECT.position.x


static func cols() -> int:
	return int(round(RECT.size.x / CELL))


static func rows() -> int:
	return int(round(RECT.size.y / CELL))


## The floor at the mouth: the ground on the shelf's west edge, where the
## terrain's last row of cells meets it.
static func mouth_floor() -> float:
	return Topo.terrain(x0(), MOUTH_Z)


static func chamber_floor() -> float:
	return mouth_floor() - STEPS * RISE


## The bottom of every column: under the lowest floor.
static func base() -> float:
	return chamber_floor() - 0.8


## Whether (x, z) is over the hole in the terrain (terrain.gd leaves it out).
static func hole(x: float, z: float) -> bool:
	return RECT.has_point(Vector2(x, z))


## Whether (x, z) is on the shelf: no grass or straw there (steppe.gd).
static func covers(x: float, z: float) -> bool:
	return RECT.grow(0.3).has_point(Vector2(x, z))


static func _edge(i: int, j: int) -> bool:
	return i == 0 or j == 0 or i == cols() - 1 or j == rows() - 1


static func _chamber_r(x: float, z: float) -> float:
	var d := Vector2((x - CHAMBER.x) / CHAMBER_R.x, (z - CHAMBER.y) / CHAMBER_R.y)
	var a := atan2(d.y, d.x)
	# rough, not a drawn oval: the wall comes in and goes out round the chamber
	return d.length() / (1.0 + 0.1 * sin(3.0 * a + 1.0) + 0.06 * sin(5.0 * a))


## The open space at cell (i, j): Vector2(floor, ceiling), or Vector2.INF where
## it is rock. The edge ring is rock but for the mouth.
static func space(i: int, j: int) -> Vector2:
	var x := x0() + (i + 0.5) * CELL
	var z := RECT.position.y + (j + 0.5) * CELL
	var g0 := mouth_floor()
	if i == 0:
		if absf(z - MOUTH_Z) < MOUTH_HALF:
			return Vector2(g0, g0 + MOUTH_H)
		return Vector2.INF
	if _edge(i, j):
		return Vector2.INF
	var r := _chamber_r(x, z)
	if r <= 1.0:
		var g1 := chamber_floor()
		return Vector2(g1, g1 + CHAMBER_H + CHAMBER_DOME * (1.0 - r * r))
	if absf(z - MOUTH_Z) < GALLERY_HALF and x < CHAMBER.x:
		var f := g0 - step_at(x) * RISE
		return Vector2(f, f + GALLERY_H)
	return Vector2.INF


## How many steps down the passage has come by x.
static func step_at(x: float) -> int:
	var t := x - (x0() + LANDING)
	if t < 0.0:
		return 0
	return mini(int(t / CELL) + 1, STEPS)


## The top of the shelf at cell (i, j): a face over the mouth that falls away
## eastward and to the sides, over the ground everywhere, always thick enough
## over the passage and the chamber; uneven in blocks of three cells.
static func top(i: int, j: int) -> float:
	var x := x0() + (i + 0.5) * CELL
	var z := RECT.position.y + (j + 0.5) * CELL
	var side := mini(j, rows() - 1 - j)
	var face := mouth_floor() + MOUTH_H + LINTEL - (x - x0()) * FACE_FALL - maxf(0.0, 3.0 - side) * 0.35
	var need := -INF
	for di in range(-1, 2):
		for dj in range(-1, 2):
			var sp := space(clampi(i + di, 0, cols() - 1), clampi(j + dj, 0, rows() - 1))
			if sp != Vector2.INF:
				need = maxf(need, sp.y + CAP + 0.15)
	var g := maxf(maxf(face, Topo.terrain(x, z) + OVER_GROUND), need)
	var h := hash(Vector2i(floori(i / 3.0), floori(j / 3.0))) % 6
	return snappedf(g + h * 0.1, 0.1)


## Ambient share by depth (x): daylight in the mouth, falling down the steps.
static func ambient_at(x: float) -> float:
	var a := x0() + CELL
	var b := x0() + LANDING + STEPS * CELL
	if x < a:
		return 1.0
	if x > b:
		return AMBIENT_CHAMBER
	return lerpf(AMBIENT_MOUTH, AMBIENT_DEEP, smoothstep(a, b, x))


## Inside the cave (the rain stays out, the tests walk it).
static func inside(x: float, z: float) -> bool:
	if not RECT.has_point(Vector2(x, z)):
		return false
	var i := int((x - x0()) / CELL)
	var j := int((z - RECT.position.y) / CELL)
	return space(i, j) != Vector2.INF


## Whether p (a camera, a player) is in the cave, under its rock, and not on
## top of the shelf.
static func under(p: Vector3) -> bool:
	if not RECT.has_point(Vector2(p.x, p.z)):
		return false
	var sp := space(int((p.x - x0()) / CELL), int((p.z - RECT.position.y) / CELL))
	return sp != Vector2.INF and p.y < sp.y + 0.3


static func sage_pos() -> Vector3:
	return Vector3(SAGE.x, chamber_floor(), SAGE.y)


static func mouth() -> Vector3:
	return Vector3(x0(), mouth_floor(), MOUTH_Z)


func _ready() -> void:
	var outer := MeshKit.new()
	var inner := MeshKit.new()
	_rock(outer, inner)
	_furnish(inner)
	add_child(outer.build("SageRock"))
	var deep: Node3D = preload("res://scripts/world/world.gd").shadowless(inner.build("SageCave"))
	add_child(deep)
	_underground(deep)
	_sage()
	_light()
	var drip := AudioStreamPlayer3D.new()
	drip.name = "Drips"
	drip.stream = DRIPS
	drip.volume_db = -14.0
	drip.unit_size = 3.0
	drip.max_distance = 12.0
	drip.position = Vector3(CHAMBER.x - 1.0, chamber_floor() + 2.0, CHAMBER.y - 2.0)
	drip.autoplay = true
	add_child(drip)
	Game.deed_done.connect(func(_id: String) -> void: _refuel())
	Game.state_restored.connect(_refuel)
	_refuel()


## The rock: per column, runs of equal cells along z merged into one box each.
## The skin (the caps on top, the edge columns, the mouth) goes in `outer`, in
## the sun; what is only seen from inside goes in `inner`, out of its reach.
func _rock(outer: MeshKit, inner: MeshKit) -> void:
	var b := base()
	for i in cols():
		var x := x0() + (i + 0.5) * CELL
		var amb := ambient_at(x)
		var j := 0
		while j < rows():
			var sp := space(i, j)
			var t := top(i, j)
			var edge := _edge(i, j)
			var k := j + 1
			while k < rows() and space(i, k) == sp and is_equal_approx(top(i, k), t) and _edge(i, k) == edge:
				k += 1
			var z0 := RECT.position.y + j * CELL
			var z1 := RECT.position.y + k * CELL
			var kit := outer if edge else inner
			var a := 1.0 if edge else amb
			if sp == Vector2.INF:
				_slab(kit, x, z0, z1, b, t - CAP, a)
			else:
				_slab(kit, x, z0, z1, b, sp.x, a)
				if t - CAP > sp.y:
					_slab(kit, x, z0, z1, sp.y, t - CAP, a)
			_slab(outer, x, z0, z1, t - CAP, t, 1.0)
			j = k
	outer.color = Color.WHITE
	inner.color = Color.WHITE


func _slab(kit: MeshKit, x: float, z0: float, z1: float, lo: float, hi: float, amb: float) -> void:
	if hi - lo < 0.01:
		return
	kit.color = Color(1, 1, 1, amb)
	kit.solid_box("rock", Vector3(x, (lo + hi) / 2.0, (z0 + z1) / 2.0), Vector3(CELL, hi - lo, z1 - z0), ["bottom"])


## What the sage keeps: the stone he sits on, the flat stone with his lamp, a
## water jar, a reed mat, a heap of sherds he writes on. All without bodies,
## off the way in, in the chamber's dark ambient.
func _furnish(kit: MeshKit) -> void:
	var g := chamber_floor()
	kit.color = Color(0.8, 0.8, 0.8, AMBIENT_CHAMBER)
	kit.box("rock", Vector3(SAGE.x + 0.1, g + 0.16, SAGE.y), Vector3(0.55, 0.32, 0.5), ["bottom"])
	kit.box("rock", Vector3(LAMP.x, g + 0.17, LAMP.y), Vector3(0.5, 0.34, 0.42), ["bottom"])
	kit.box("dark", Vector3(SAGE.x - 0.6, g + 0.01, SAGE.y + 0.1), Vector3(0.7, 0.02, 1.3), ["bottom"])
	kit.xform = Transform3D(Basis.from_scale(Vector3.ONE * 1.1), Vector3(JAR.x, g, JAR.y))
	Props.amphora(kit)
	kit.xform = Transform3D(Basis.IDENTITY, Vector3(SHERDS.x, g + 0.02, SHERDS.y))
	Props.sherds(kit)
	kit.xform = Transform3D(Basis.from_scale(Vector3.ONE * 2.0), Vector3(LAMP.x, g + 0.34, LAMP.y))
	Props.oil_lamp(kit)
	kit.xform = Transform3D.IDENTITY


func _sage() -> void:
	var n: Npc = NPC.new()
	n.name = "Sage"
	n.npc_id = "sage"
	n.name_key = "NPC_SAGE_NAME"
	n.dialogue = load("res://data/dialogues/sage.dialogue") as DialogueResource
	n.look = {"beard": 2, "hair": 2, "cloth": "chiton_dark"}
	n.pose = "sit_think"
	n.position = sage_pos()
	# a figure faces its local -z: d runs from what he faces back to him
	var d := SAGE - SAGE_FACES
	n.rotation.y = atan2(d.x, d.y)
	add_child(n)
	_underground(n)


## Out of the sun's and the moon's reach: their shadows leak a little through
## rock and the moon casts none, and the chamber would glow (ATM.UNDERGROUND).
static func _underground(n: Node) -> void:
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		g.layers = ATM.UNDERGROUND


func _light() -> void:
	_lamp = OmniLight3D.new()
	_lamp.name = "SageLamp"
	_lamp.set_script(FLICKER)
	_lamp.base_energy = LAMP_LOW
	_lamp.amount = 0.35
	_lamp.light_color = Color(1.0, 0.72, 0.42)
	_lamp.omni_range = 4.2
	_lamp.shadow_enabled = false
	_lamp.position = Vector3(LAMP.x, chamber_floor() + 0.6, LAMP.y)
	add_child(_lamp)


## Oil from the player: the lamp burns full and reaches the walls.
func _refuel() -> void:
	if _lamp == null:
		return
	var full := Game.deed("sage_oil")
	_lamp.base_energy = LAMP_FULL if full else LAMP_LOW
	_lamp.omni_range = 6.5 if full else 4.2


func lamp() -> OmniLight3D:
	return _lamp
