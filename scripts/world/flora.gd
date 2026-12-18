class_name Flora
extends Node3D
## What grows on the Kerch steppe in early summer, and in the park: the plants
## the botanists list for the peninsula's wormwood-and-feather-grass steppe and
## its gullies (plantarium.ru, Kerch Peninsula landscapes) - feather grass
## (Stipa) with silver plumes, grey wormwood (Artemisia) in low cushions, the
## violet spikes of steppe sage (Salvia nemorosa, S. tesquicola), yellow lady's
## bedstraw (Galium verum), cream dropwort (Filipendula vulgaris); dog rose
## (Rosa) in flower and small Crimean hawthorns (Crataegus taurica) where the
## ground breaks.
##
## No bodies: the steppe is walked through, and the walkthrough goes this way.
## Each kind has its own rng seed, so adding one moves none of the others; where
## they may grow is Steppe._open() (not on the terrace, the park, the mounds,
## the Royal Kurgan, the sage's shelf) and, in the park, away from its walks,
## figures, benches, trees and finds (park_ok()).

const Park := preload("res://scripts/world/park.gd")
const Steppe := preload("res://scripts/world/steppe.gd")

## [kind, how many, seed]. Counts are tries: a spot that is not open is skipped.
const STEPPE_KINDS := [
	["stipa", 900, 5490],
	["wormwood", 420, 5491],
	["sage", 380, 5492],
	["bedstraw", 300, 5493],
	["dropwort", 160, 5494],
	["rose", 46, 5495],
]
const PARK_KINDS := [
	["sage", 140, 5496],
	["bedstraw", 110, 5497],
	["dropwort", 60, 5498],
]
## The steppe band they grow in (as Steppe's near band) and the park's ground.
const STEPPE_FROM := -100.0
const STEPPE_TO := -172.0
const STEPPE_Z := 78.0
const PARK_X := Vector2(-97.0, -71.0)
const PARK_Z := Vector2(10.5, 40.0)
## How far from a walk's edge, a figure, a bench, a tree, a find.
const PARK_WALK_CLEAR := 0.6
const PARK_THING_CLEAR := 1.4
const PARK_TREE_CLEAR := 0.7
## The small hawthorns, by hand: on the bank where the steppe breaks down to the
## kurgan's terrace and in the folds beyond it. [x, z, height]
const HAWTHORNS := [
	[-127.2, 38.0, 2.6], [-128.4, 31.5, 2.2], [-131.5, 68.5, 2.8], [-120.5, 76.0, 2.4],
	[-112.0, 49.0, 2.1], [-140.0, 18.0, 2.5], [-158.0, -24.0, 2.7], [-118.0, -40.0, 2.3],
]
## Flower colours (vertex tint on a pale surface).
## The surface is fleece (a warm cream), so the tints lean cold to come out true.
const COLOURS := {
	"sage": Color(0.5, 0.34, 1.0),
	"bedstraw": Color(1.0, 0.9, 0.25),
	"dropwort": Color(1.0, 1.0, 1.0),
	"rose": Color(1.0, 0.55, 0.75),
	# the two garden flowers of a Greek yard, in a pot or a bed by the door
	"violet": Color(0.58, 0.36, 0.95),
	"lily": Color(1.0, 0.98, 0.88),
}
const PETALS := "fleece"
## A flower spot is a patch of clumps this wide (m), with this many clumps.
const PATCH_R := 0.8
const PATCH_N := Vector2i(2, 4)


## Where each kind grows: kind -> Array of Vector4(x, y, z, size). Pure and
## deterministic: the tests read exactly what the node builds.
## spots() worked out once: it is pure and the same every time, and the park's
## checks are dear (every olive, walk and figure for each candidate), so a world
## load paid ~25 s for it, every scenario and the walkthrough again.
static var _spots: Dictionary = {}


static func spots() -> Dictionary:
	if not _spots.is_empty():
		return _spots
	var park := park_context()
	var out := {}
	for k: Array in STEPPE_KINDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = k[2]
		var list: Array[Vector4] = []
		for i in int(k[1]):
			var x := rng.randf_range(STEPPE_TO, STEPPE_FROM)
			var z := rng.randf_range(-STEPPE_Z, STEPPE_Z)
			var s := rng.randf_range(0.7, 1.3)
			if Steppe._open(x, z):
				list.append(Vector4(x, Topo.terrain(x, z), z, s))
		out[String(k[0])] = list
	for k: Array in PARK_KINDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = k[2]
		var list: Array[Vector4] = []
		for i in int(k[1]):
			var x := rng.randf_range(PARK_X.x, PARK_X.y)
			var z := rng.randf_range(PARK_Z.x, PARK_Z.y) * (1.0 if i % 2 == 0 else -1.0)
			var s := rng.randf_range(0.7, 1.1)
			if park_ok(Vector2(x, z), park):
				list.append(Vector4(x, _park_ground(x, z), z, s))
		out["park_" + String(k[0])] = list
	_spots = out
	return out


## What a park flower keeps clear of, gathered once: {"things": figures,
## benches and finds, "trees": olives and cypresses}.
static func park_context() -> Dictionary:
	var things: Array[Vector2] = []
	for f: Vector3 in Park.figure_spots():
		things.append(Vector2(f.x, f.z))
	for b: Array in Park.BENCHES:
		things.append(Vector2(b[0], b[1]))
		things.append(Vector2(b[0], -float(b[1])))
	things.append(Park.HEAD_FIND)
	things.append(Park.VOTIVE_FIND)
	var trees: Array[Vector2] = Park.tree_spots() + Park.cypress_spots()
	return {"things": things, "trees": trees}


## Whether a flower may grow at p in the park: off the walks, clear of the
## figures, benches, olives and cypresses, and of the finds lying there.
## Pass park_context() when testing many spots.
static func park_ok(p: Vector2, ctx: Dictionary = {}) -> bool:
	if Topo.in_rect(p.x, p.y, Topo.HILL_CENTER, Topo.HILL_HALF, 1.0):
		return false
	var c := ctx if not ctx.is_empty() else park_context()
	for q: Vector2 in c.things:
		if p.distance_to(q) < PARK_THING_CLEAR:
			return false
	for t: Vector2 in c.trees:
		if p.distance_to(t) < PARK_TREE_CLEAR:
			return false
	return Park.walk_clearance(p) >= PARK_WALK_CLEAR


func _ready() -> void:
	# one mesh from constants and seeds: ready-made in an exported build (Baked)
	Baked.into(self, "flora", _build)


static func _park_ground(x: float, z: float) -> float:
	return Topo.mesh_height(Vector2(x, z))


func _build() -> Node3D:
	var root := Node3D.new()
	var kit := MeshKit.new()
	var all := spots()
	for kind: String in all:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(kind)
		var base := kind.trim_prefix("park_")
		for v: Vector4 in all[kind]:
			var p := Vector3(v.x, v.y, v.z)
			match base:
				"stipa":
					stipa(kit, p, v.w, rng.randf() * TAU)
				"wormwood":
					wormwood(kit, p, v.w, rng)
				"rose":
					dog_rose(kit, p, v.w, rng)
				_:
					flowers(kit, p, base, v.w, rng, _park_ground if kind.begins_with("park_") else Topo.terrain)
	var trng := RandomNumberGenerator.new()
	trng.seed = 5499
	for h: Array in HAWTHORNS:
		hawthorn(kit, Vector3(h[0], Topo.lowest_ground(h[0], h[1], 0.4), h[1]), h[2], trng)
	kit.color = Color.WHITE
	root.add_child(preload("res://scripts/world/world.gd").shadowless(kit.build("Flora", &"dirt")))
	return root


## A blade both ways round (no back faces), from a to the tip, w wide at the foot.
## `foot`/`tip` are the uv.y at either end: on a swaying material (psx_sway) they
## are how high up the plant each end is, 1 at the root and 0 at the top.
static func _blade(kit: MeshKit, mat: String, a: Vector3, tip: Vector3, side: Vector3, foot := 1.0, top := 0.0) -> void:
	kit.tri(mat, a - side, a + side, tip, Vector2(0, foot), Vector2(0.3, foot), Vector2(0.15, top))
	kit.tri(mat, a + side, a - side, tip, Vector2(0.3, foot), Vector2(0, foot), Vector2(0.15, top))


## A small upright card both ways round: a flower head, a petal cluster.
static func _card(kit: MeshKit, mat: String, c: Vector3, w: float, h: float, a: float) -> void:
	var d := Vector3(cos(a), 0, sin(a)) * w * 0.5
	var lo := c - Vector3.UP * h * 0.5
	var hi := c + Vector3.UP * h * 0.5
	var left := c - d
	var right := c + d
	if h > w:
		# A narrow spike with a broad base.
		left -= Vector3.UP * h * 0.24
		right -= Vector3.UP * h * 0.18
		hi += d * 0.28
	else:
		# Branching sprays spread at the top of the stalk.
		left += Vector3.UP * h * 0.17
		right += Vector3.UP * h * 0.25
		hi -= d * 0.22
	var uv := PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	kit.quad(mat, lo, right, hi, left, uv)
	kit.quad(mat, lo, left, hi, right, uv)


## Feather grass: a fan of narrow blades, and the long silver awns that make the
## steppe shine, all leaning the way the wind blows (Sea.ONSHORE).
static func stipa(kit: MeshKit, p: Vector3, s: float, yaw: float) -> void:
	var wind := Vector3(Sea.ONSHORE.x, 0.0, Sea.ONSHORE.y).normalized()
	kit.color = Color(0.78, 0.78, 0.62)
	for k in 3:
		var a := yaw + k * PI / 3.0
		var side := Vector3(cos(a), 0, sin(a)) * 0.03 * s
		var out := Vector3(-sin(a), 0, cos(a)) * 0.08 * s
		_blade(kit, "steppe_sway", p, p + Vector3(0, 0.45 * s, 0) + out, side, 1.0, 0.4)
	# the awns: long, thin, pale, arching over with the wind
	kit.color = Color(0.95, 0.93, 0.85)
	var side := Vector3(-wind.z, 0, wind.x) * 0.014 * s
	for k in 3:
		var a := yaw + k * TAU / 3.0
		var foot := p + Vector3(cos(a), 0, sin(a)) * 0.05 + Vector3(0, 0.3 * s, 0)
		var mid := foot + Vector3(0, 0.22 * s, 0) + wind * (0.08 + 0.03 * k) * s
		var tip := mid + Vector3(0, 0.02 * s, 0) + wind * (0.2 + 0.04 * k) * s
		# the awns go on up from the leaves: the wind takes them most
		_blade(kit, "steppe_sway", foot, mid, side, 0.45, 0.2)
		_blade(kit, "steppe_sway", mid, tip, side * 0.6, 0.2, 0.0)
	kit.color = Color.WHITE


## Wormwood: a low grey-green cushion, wider than high.
static func wormwood(kit: MeshKit, p: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	var r := 0.22 * s
	kit.color = Color(0.78, 0.82, 0.74)
	kit.blob("leaves_static", p + Vector3(0, r * 0.25, 0), Vector3(r, r * 0.45, r), 0.3, rng)
	kit.color = Color.WHITE


## A clump of flowers of one kind: a few stems, each with its head. Sage is a
## violet spike, bedstraw a loose yellow froth, dropwort a flat cream cluster.
static func flowers(kit: MeshKit, p: Vector3, kind: String, s: float, rng: RandomNumberGenerator,
		surface: Callable = Topo.terrain) -> void:
	var clumps := rng.randi_range(PATCH_N.x, PATCH_N.y)
	for c in clumps:
		var a := rng.randf() * TAU
		var q := p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, PATCH_R) * s
		q.y = surface.call(q.x, q.z)
		clump(kit, q, kind, s, rng)
	kit.color = Color.WHITE


static func clump(kit: MeshKit, p: Vector3, kind: String, s: float, rng: RandomNumberGenerator) -> void:
	var n := 2 + rng.randi() % 2
	for i in n:
		var a := rng.randf() * TAU
		var foot := p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.14) * s
		var h := rng.randf_range(0.25, 0.45) * s
		var top := foot + Vector3(rng.randf_range(-0.04, 0.04), h, rng.randf_range(-0.04, 0.04))
		kit.color = Color(0.55, 0.68, 0.4)
		_blade(kit, "grass", foot, top, Vector3(cos(a + 1.6), 0, sin(a + 1.6)) * 0.015)
		kit.color = COLOURS[kind]
		match kind:
			"sage":
				_card(kit, PETALS, top + Vector3(0, 0.08 * s, 0), 0.07 * s, 0.18 * s, a)
			"bedstraw":
				_card(kit, PETALS, top, 0.16 * s, 0.09 * s, a)
			"lily":
				_card(kit, PETALS, top + Vector3(0, 0.06 * s, 0), 0.1 * s, 0.17 * s, a)
			_:
				_card(kit, PETALS, top + Vector3(0, 0.02, 0), 0.14 * s, 0.05 * s, a)


## Dog rose: a rounded dark bush with pink flowers dotted over it.
static func dog_rose(kit: MeshKit, p: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	var r := 0.55 * s
	var c := p + Vector3(0, r * 0.7, 0)
	kit.color = Color(0.5, 0.6, 0.42)
	kit.blob("leaves_static", c, Vector3(r, r * 0.75, r), 0.25, rng)
	kit.color = COLOURS["rose"]
	for i in 14:
		var a := rng.randf() * TAU
		var e := rng.randf_range(-0.2, 0.9)
		var d := Vector3(cos(a) * cos(e), sin(e) * 0.75, sin(a) * cos(e))
		_card(kit, PETALS, c + d * r * 1.02, 0.08, 0.07, a + PI * 0.5)
	kit.color = Color.WHITE


## A small Crimean hawthorn: a crooked trunk and a few dark crowns.
static func hawthorn(kit: MeshKit, p: Vector3, h: float, rng: RandomNumberGenerator) -> void:
	kit.color = Color(0.7, 0.62, 0.52)
	var lean := Vector3(rng.randf_range(-0.3, 0.3), 1.0, rng.randf_range(-0.3, 0.3)).normalized()
	var top := p + lean * h * 0.5
	kit.blob("bark", (p + top) * 0.5, Vector3(0.09, h * 0.27, 0.09), 0.1, rng)
	kit.color = Color(0.48, 0.56, 0.4)
	for i in 3:
		var a := TAU * i / 3.0 + rng.randf() * 0.6
		var o := Vector3(cos(a), 0, sin(a)) * h * 0.18
		var r := h * rng.randf_range(0.2, 0.28)
		kit.blob("foliage", top + o + Vector3(0, h * 0.15, 0), Vector3(r, r * 0.8, r), 0.3, rng)
	kit.color = Color.WHITE
