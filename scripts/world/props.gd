class_name Props
extends RefCounted
## Low-poly prop geometry. Baked to assets/models/*.glb by tools/bake_models.gd;
## the game loads the GLBs (see instance()). Units are meters, origin at the base.

## Baked to GLB. EXTRA kinds are small one-off models built at runtime.
const MODELS := ["amphora", "pithos", "krater", "column_doric", "olive_tree", "cypress", "ship", "tripod", "figurine"]
const EXTRA := ["coins", "sherds", "stele", "grain", "votive", "lampstand", "torch_post", "mould", "boat", "sinkers", "hekataion", "mirror", "marble_head", "loom_weights", "oil_lamp", "anchor_stock", "loom_weight", "fish_hook", "astragal", "seal_ring", "loan_contract", "mason_block", "amphora_thasian", "goddess_terracotta", "goddess_worn", "corbel_block", "earth_basket"]


static func build(name: String) -> MeshKit:
	var kit := MeshKit.new()
	match name:
		"amphora":
			amphora(kit)
		"pithos":
			kit.lathe("clay", PackedVector2Array([
				Vector2(0.18, 0), Vector2(0.38, 0.2), Vector2(0.5, 0.6), Vector2(0.46, 1.0),
				Vector2(0.3, 1.2), Vector2(0.33, 1.3)]), 8, Vector3.ZERO, 2.0, true, "dark", true)
		"krater":
			kit.lathe("redfigure", PackedVector2Array([
				Vector2(0.11, 0), Vector2(0.13, 0.05), Vector2(0.08, 0.1), Vector2(0.17, 0.2),
				Vector2(0.23, 0.42), Vector2(0.26, 0.5)]), 8, Vector3.ZERO, 2.0, true, "dark", true)
		"column_doric":
			column_doric(kit, 3.6)
		"olive_tree":
			olive_tree(kit, 3)
		"cypress":
			cypress(kit)
		"ship":
			ship(kit)
		"tripod":
			tripod(kit)
		"figurine":
			figurine(kit)
		"coins":
			coins(kit)
		"sherds":
			sherds(kit)
		"stele":
			Arch.stele(kit, Transform3D.IDENTITY)
		"grain":
			grain(kit)
		"mould":
			mould(kit)
		"goddess_terracotta":
			goddess_figurine(kit)
		"goddess_worn":
			goddess_figurine(kit, true)
		"boat":
			boat(kit)
		"sinkers":
			sinkers(kit)
		"salt_fish":
			salt_fish(kit)
		"gold_plaques":
			gold_plaques(kit)
		"hekataion":
			hekataion(kit)
		"mirror":
			mirror(kit)
		"marble_head":
			marble_head(kit)
		"loom_weights":
			loom_weights(kit)
		"oil_lamp":
			oil_lamp(kit)
		"anchor_stock":
			anchor_stock(kit)
		"loom_weight":
			kit.xform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.032, 0))  # fallen on its side
			kit.frustum("clay", Vector3.ZERO, Vector2(0.064, 0.064), Vector2(0.028, 0.028), 0.1, ["bottom"])
			kit.box("dark", Vector3(0, 0.078, -0.02), Vector3(0.012, 0.012, 0.004), [])
			kit.xform = Transform3D.IDENTITY
		"fish_hook":
			fish_hook(kit)
		"loan_contract":
			loan_contract(kit)
		"amphora_thasian":
			amphora_thasian(kit)
		"mason_block":
			mason_block(kit)
		"corbel_block":
			corbel_block(kit)
		"earth_basket":
			earth_basket(kit)
		"seal_ring":
			seal_ring(kit)
		"astragal":
			astragal(kit)
		"lampstand":
			lampstand(kit)
		"torch_post":
			torch_post(kit)
		"votive":
			kit.xform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.3), Vector3.ZERO)
			figurine(kit)
			kit.xform = Transform3D.IDENTITY
			kit.lathe("bronze", PackedVector2Array([Vector2(0.02, 0.0), Vector2(0.09, 0.02), Vector2(0.1, 0.035)]), 8,
					Vector3(0.18, 0, 0.05), 1.0, true, "bronze", true)
		_:
			push_error("unknown prop " + name)
	return kit


## Transport amphora (~0.8 m): pointed toe, ovoid body, narrow neck, two handles.
static func amphora(kit: MeshKit) -> void:
	kit.lathe("clay", PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.035, 0.03), Vector2(0.07, 0.1), Vector2(0.15, 0.3),
		Vector2(0.17, 0.46), Vector2(0.14, 0.58), Vector2(0.07, 0.64), Vector2(0.055, 0.74),
		Vector2(0.07, 0.78)]), 8, Vector3.ZERO, 2.0, true, "dark", true)
	for s: float in [1.0, -1.0]:
		kit.box("clay", Vector3(0.1 * s, 0.73, 0), Vector3(0.05, 0.03, 0.035), [])
		kit.box("clay", Vector3(0.12 * s, 0.67, 0), Vector3(0.03, 0.12, 0.035), [])


## Doric column: entasis shaft (8 flutes in the texture), echinus, abacus.
static func column_doric(kit: MeshKit, h: float) -> void:
	var shaft := h - 0.36
	kit.lathe("column", PackedVector2Array([
		Vector2(0.3, 0.0), Vector2(0.3, shaft * 0.35), Vector2(0.27, shaft * 0.8), Vector2(0.25, shaft)]),
		8, Vector3.ZERO, 1.0, false)
	kit.lathe("limestone", PackedVector2Array([
		Vector2(0.25, shaft), Vector2(0.24, shaft + 0.06), Vector2(0.36, shaft + 0.2)]), 8)
	kit.box("limestone", Vector3(0, h - 0.08, 0), Vector3(0.8, 0.16, 0.8), [])


## Olive at the origin, written into the kit. `xf` places (and scales) it, so a
## whole grove can go into one mesh instead of a node per tree.
static func olive_tree(kit: MeshKit, seed: int, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var spin := rng.randf() * TAU
	var lean := Vector3(cos(spin), 0, sin(spin))
	var fork := Vector3.UP * rng.randf_range(1.13, 1.44) - lean * 0.06
	kit.xform = xf
	# Shared rings keep the crooked trunk closed where it turns.
	var rings: Array[Vector3] = [Vector3.DOWN * 0.19, lean * 0.07 + Vector3.UP * 0.25,
		lean * 0.18 + Vector3.UP * 0.76, fork]
	_tree_rings(kit, "tree_bark", rings, [0.37, 0.225, 0.15, 0.14], 5, rng)
	for i in 3:
		var angle := spin + i * TAU / 3 + rng.randf_range(-0.19, 0.19)
		var out := Vector3(cos(angle), 0, sin(angle))
		var limb := fork + out * rng.randf_range(0.7, 0.98) + Vector3.UP * rng.randf_range(0.64, 1.03)
		var start := fork - Vector3.UP * 0.095
		kit.color = Color.WHITE
		kit.xform = xf * align_y(start, limb)
		kit.lathe("tree_bark", [Vector2(0.121, 0), Vector2(0.059, start.distance_to(limb))], 4, Vector3.ZERO, 1.0, false)
		kit.xform = xf
		var shade := rng.randf_range(0.69, 0.98)
		kit.color = Color(shade, shade, shade * 0.96)
		kit.blob("foliage", limb, Vector3(0.86, 0.49, 0.8), 0.18, rng)
		_sprays(kit, limb, angle, rng)
	kit.color = Color(1.0, 1.0, 0.99)
	var top := fork + lean * 0.22 + Vector3.UP * 1.32
	kit.xform = xf * align_y(fork, top)
	kit.lathe("tree_bark", [Vector2(0.14, 0), Vector2(0.052, fork.distance_to(top))], 4)
	kit.xform = xf
	kit.blob("foliage", top, Vector3(0.97, 0.59, 0.93), 0.19, rng)
	_sprays(kit, top, spin, rng)
	kit.color = Color.WHITE
	kit.xform = Transform3D.IDENTITY


## Leaf sprays break the silhouette with cutouts angled away from each bough.
static func _sprays(kit: MeshKit, centre: Vector3, spin: float, rng: RandomNumberGenerator) -> void:
	for i in 5:
		var a := spin + i * TAU / 5
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3.UP.cross(out) * rng.randf_range(0.47, 0.69)
		var p := centre + out * 0.655 + Vector3.UP * rng.randf_range(-0.25, 0.31)
		var up := Vector3.UP * 0.48 - out * rng.randf_range(0.12, 0.39)
		kit.quad("olive_spray", p - side - up, p + side - up, p + side + up, p - side + up,
			PackedVector2Array([Vector2.DOWN, Vector2.ONE, Vector2.RIGHT, Vector2.ZERO]))


## Vary each ring independently, with a continuous seam up the tree.
static func _tree_rings(k: MeshKit, mat: String, centres: Array[Vector3], radii: Array,
		sides: int, rng: RandomNumberGenerator) -> void:
	var prev := PackedVector3Array()
	var needle := mat == "cypress"
	for j in centres.size():
		var ring := PackedVector3Array()
		for i in sides:
			var a := TAU * (i + 0.13 * (j % 2)) / sides
			var r: float = radii[j] * rng.randf_range(0.82, 1.18)
			var lift := rng.randf_range(-0.16, 0.16) if needle and r > 0 else 0.0
			ring.append(centres[j] + Vector3(r * cos(a), lift, r * sin(a)))
		if j > 0:
			var light := lerpf(0.56, 1.0, float(j) / (centres.size() - 1))
			k.color = Color(light, light, light)
			for i in sides:
				var next := (i + 1) % sides
				var step := (2.0 if needle else 1.0) / sides
				k.quad(mat, prev[i], ring[i], ring[next], prev[next], PackedVector2Array([
					Vector2(step * i, -prev[i].y), Vector2(step * i, -ring[i].y),
					Vector2(step * (i + 1), -ring[next].y), Vector2(step * (i + 1), -prev[next].y)]))
		prev = ring
	k.color = Color.WHITE


static func cypress(kit: MeshKit, seed_value := 732) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	kit.lathe("tree_bark", [Vector2(0.15, -0.18), Vector2(0.095, 0.89)], 5)
	var lean := rng.randf_range(-0.2, 0.2)
	var centres: Array[Vector3] = []
	for h: float in [0.46, 1.09, 1.77, 2.26, 2.99, 3.65, 4.37, 5.26, 6.2]:
		centres.append(Vector3(lean * h / 6, h, sin(h * 1.7) * 0.052))
	_tree_rings(kit, "cypress", centres, [0.0, 0.54, 0.57, 0.49, 0.55, 0.41, 0.39, 0.23, 0.0], 5, rng)
	# Short upright tips interrupt the long outline without another solid shell.
	for i in 7:
		var y := 1.18 + i * 0.61
		var angle := i * 2.4 + lean
		var out := Vector3(cos(angle), 0, sin(angle))
		var side := Vector3.UP.cross(out) * (0.32 - i * 0.023)
		var base := Vector3(lean * y / 6, y - 0.31, 0) + out * (0.32 - i * 0.025)
		var tip := base + Vector3.UP * 0.97 + out * 0.19
		kit.color = Color(0.44, 0.59, 0.51)
		kit.quad("olive_spray", base - side, base + side, tip + side, tip - side,
			PackedVector2Array([Vector2.DOWN, Vector2.ONE, Vector2.RIGHT, Vector2.ZERO]))
	kit.color = Color.WHITE


## Merchant ship silhouette (~16 m): lofted hull, raised stern, mast, square sail.
## Plank hull, bow along +x, keel at y = 0. Each section is keel, bilge and
## sheer: two bands of quads per side, so the hull has a rounded belly and not
## a V. The sheer rises towards both ends. `inner` != "" adds the inside skin
## (open boats, the hold). Returns the sections [x, half-beam, bilge y, sheer y]
## for decks and fittings.
static func hull(kit: MeshKit, length: float, beam: float, depth: float, sheer_mid: float, sheer_end: float,
		n: int, low: String, high: String, inner: String = "", rail: float = 0.0) -> Array:
	var sec := []
	for i in n:
		var t := float(i) / (n - 1)
		var e := absf(t * 2.0 - 1.0)  # 0 amidships, 1 at the ends
		# zero beam at the very ends: the planks close on the stem and stern posts
		var w := beam * pow(maxf(sin(PI * t), 0.0), 0.55)
		if w < 1e-3:
			w = 0.0  # sin(PI) is not exactly 0: keep the bow edge shared by both sides
		sec.append([lerpf(-length / 2.0, length / 2.0, t), w, depth * (0.55 + 0.25 * e), depth + sheer_mid + sheer_end * pow(e, 2.4)])
	for i in n - 1:
		var a: Array = sec[i]
		var b: Array = sec[i + 1]
		for s: float in [1.0, -1.0]:
			var ka := Vector3(a[0], 0.0, 0.0)
			var kb := Vector3(b[0], 0.0, 0.0)
			var ba := Vector3(a[0], a[2], a[1] * 0.82 * s)
			var bb := Vector3(b[0], b[2], b[1] * 0.82 * s)
			var ta := Vector3(a[0], a[3], a[1] * s)
			var tb := Vector3(b[0], b[3], b[1] * s)
			# Both sides and both skins split each quad on the same diagonal, the
			# one leaving the zero-beam end section; the other diagonal would make
			# a flat fin in the centre plane where the hull closes.
			var outer_low := [ka, kb, bb, ba] if s > 0 else [ka, ba, bb, kb]
			var outer_high := [ba, bb, tb, ta] if s > 0 else [ba, ta, tb, bb]
			if b[0] > 0.0:  # bow half: start the cycle at b's keel
				outer_low = [kb, bb, ba, ka] if s > 0 else [kb, ka, ba, bb]
				outer_high = [bb, tb, ta, ba] if s > 0 else [bb, ba, ta, tb]
			kit.quad(low, outer_low[0], outer_low[1], outer_low[2], outer_low[3])
			kit.quad(high, outer_high[0], outer_high[1], outer_high[2], outer_high[3])
			if inner != "":
				# reversed winding: [a, d, c, b] keeps the same a-c diagonal
				kit.quad(inner, outer_low[0], outer_low[3], outer_low[2], outer_low[1])
				kit.quad(inner, outer_high[0], outer_high[3], outer_high[2], outer_high[1])
	if rail > 0.0:  # gunwale: gives the sheer strake a visible thickness
		for s: float in [1.0, -1.0]:
			var pts := []
			for a: Array in sec:
				pts.append(Vector3(a[0], a[3], a[1] * s))
			beam_chain(kit, high, pts, rail)
	return sec


## A chain of boxes through `pts` (stem posts, the curling stern, rigging).
static func beam_chain(kit: MeshKit, mat: String, pts: Array, thick: float) -> void:
	var keep := kit.xform
	for i in pts.size() - 1:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var d := p0.distance_to(p1)
		kit.xform = keep * align_y(p0, p1)
		kit.box(mat, Vector3(0, d / 2.0, 0), Vector3(thick, d + thick * 0.5, thick), [])
	kit.xform = keep


## Half-beam of a hull at x, from the sections hull() returned.
static func hull_width(sec: Array, x: float) -> Vector2:
	for i in sec.size() - 1:
		var a: Array = sec[i]
		var b: Array = sec[i + 1]
		if x <= b[0]:
			var f := clampf((x - a[0]) / (b[0] - a[0]), 0.0, 1.0)
			return Vector2(lerpf(a[1], b[1], f), lerpf(a[3], b[3], f))
	return Vector2(sec[-1][1], sec[-1][3])


## Merchant ship (holkas) of the 4th century BCE: round hull pitched black below
## the wale, short decks fore and aft with an open hold of amphorae, a stem post,
## the stern curling up and forward (aphlaston), two steering oars, a mast with a
## yard and a square sail bellied by the wind from astern, fore- and backstay.
## Keel at y = 0; it floats with the waterline at about y = 1.
static func ship(kit: MeshKit) -> void:
	var L := 16.0
	var sec := hull(kit, L, 2.4, 1.3, 0.9, 1.3, 13, "dark", "hull", "wood", 0.16)
	var deck := func(x0: float, x1: float, y: float) -> void:
		var w0 := hull_width(sec, x0).x * 0.95
		var w1 := hull_width(sec, x1).x * 0.95
		kit.quad("wood", Vector3(x0, y, w0), Vector3(x1, y, w1), Vector3(x1, y, -w1), Vector3(x0, y, -w0))
	deck.call(-7.0, -4.2, 2.25)
	deck.call(4.6, 7.0, 2.25)
	# wale: a painted strake along the sheer
	for i in sec.size() - 1:
		var a: Array = sec[i]
		var b: Array = sec[i + 1]
		for s: float in [1.0, -1.0]:
			var pa := Vector3(a[0], a[3] - 0.3, a[1] * s * 1.01)
			var pb := Vector3(b[0], b[3] - 0.3, b[1] * s * 1.01)
			var qa := pa + Vector3(0, 0.18, 0)
			var qb := pb + Vector3(0, 0.18, 0)
			if s > 0:
				kit.quad("clay", pa, pb, qb, qa)
			else:
				kit.quad("clay", pb, pa, qa, qb)
			var trim := Vector3(0, -0.085, 0)
			beam_chain(kit, "fleece", [pa + trim, pb + trim], 0.065)
			beam_chain(kit, "chiton_blue", [pa + trim * 2.4, pb + trim * 2.4], 0.15)
			if i > 0:
				beam_chain(kit, "hull", [Vector3(a[0], 0.86, a[1] * s * 0.8),
						Vector3(a[0], a[3] - 0.06, (a[1] - 0.07) * s)], 0.12)
	var bow: Array = sec[-1]
	var stern: Array = sec[0]
	beam_chain(kit, "hull", [Vector3(bow[0] - 0.4, 0.0, 0), Vector3(bow[0], 1.6, 0), Vector3(bow[0] + 0.09, bow[3] + 0.5, 0)], 0.3)
	kit.box("basket", Vector3(8.09, 3.84, 0), Vector3(0.35, 0.23, 0.35), [])
	for end: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			var post := ship_bitt(end)
			post.z *= side
			kit.box("hull", post - Vector3.UP * 0.42, Vector3(0.17, 1.16, 0.17), [])
			kit.box("basket", post, Vector3(0.22, 0.13, 0.22), [])
	beam_chain(kit, "hull", [Vector3(stern[0] + 0.4, 0.0, 0), Vector3(stern[0] - 0.3, 1.8, 0), Vector3(stern[0] - 0.4, stern[3] + 0.6, 0),
		Vector3(stern[0] - 0.1, stern[3] + 1.5, 0), Vector3(stern[0] + 0.5, stern[3] + 1.9, 0), Vector3(stern[0] + 0.9, stern[3] + 1.6, 0)], 0.28)
	for s: float in [1.0, -1.0]:
		_bow_eye(kit, sec, s)
		beam_chain(kit, "hull", [Vector3(-5.8, 2.25, 1.24 * s), Vector3(-5.8, 2.45, 2.12 * s)], 0.2)
		kit.box("basket", Vector3(-5.8, 2.45, 2.09 * s), Vector3(0.27, 0.28, 0.26), [])
		beam_chain(kit, "wood", [Vector3(-5.6, 3.0, 2.0 * s), Vector3(-6.9, -0.6, 2.6 * s)], 0.14)
		kit.xform = align_y(Vector3(-6.9, -0.6, 2.6 * s), Vector3(-5.6, 3.0, 2.0 * s))
		kit.box("wood", Vector3(0, 0.6, 0), Vector3(0.06, 1.2, 0.4), [])
		kit.xform = Transform3D.IDENTITY
	# Keep the mast step clear between the two cargo racks.
	for x: float in [-3.35, -1.92, 1.32, 2.75]:
		kit.xform = Transform3D.IDENTITY
		for offset: float in [0.27, 0.73]:
			kit.box("hull", Vector3(x + offset, 0.94, 0), Vector3(0.12, 0.16, 2.05), [])
		for iz in 3:
			kit.xform = Transform3D(Basis(Vector3.FORWARD, PI / 2.0) * Basis().scaled(Vector3.ONE * 1.3), Vector3(x, 1.16, (iz - 1) * 0.68))
			amphora(kit)
	kit.xform = Transform3D.IDENTITY
	kit.box("hull", Vector3(0.6, 1.0, 0), Vector3(0.73, 0.28, 0.8), [])
	kit.box("wood", Vector3(0.6, 1.24, 0), Vector3(0.42, 0.22, 0.45), [])
	for h: float in [1.42, 1.54, 9.94, 10.36, 10.75]:
		kit.lathe("basket", PackedVector2Array([Vector2(0.16, h), Vector2(0.16, h + 0.1)]), 8, Vector3(0.6, 0, 0))
	for edge: float in [-4.2, 4.6]:
		kit.box("hull", Vector3(edge, 2.16, 0), Vector3(0.15, 0.18, 3.5), [])
		for z: float in [-1.25, 1.25]:
			kit.box("wood", Vector3(edge, 1.52, z), Vector3(0.16, 1.32, 0.16), [])
		for j in 5:
			kit.box("wood", Vector3(edge - signf(edge) * (5 - j) * 0.14, 1.04 + j * 0.24, 0),
					Vector3(0.22, 0.1, 0.8), [])
		for z: float in [-0.36, 0.36]:
			beam_chain(kit, "hull", [Vector3(edge, 2.18, z), Vector3(edge - signf(edge) * 0.75, 0.86, z)], 0.1)
	# mast, yard, sail (both faces), stays
	kit.lathe("hull", PackedVector2Array([Vector2(0.13, 0.4), Vector2(0.09, 11.0)]), 5, Vector3(0.6, 0, 0))
	var yard := 10.2
	kit.box("hull", Vector3(0.75, yard, 0), Vector3(0.16, 0.16, 9.4), [])
	_square_sail(kit)
	var peak := Vector3(0.6, 10.84, 0)
	beam_chain(kit, "dark", [Vector3(-8.38, 4.04, 0), peak, Vector3(8.09, 3.84, 0)], 0.055)
	for s: float in [1.0, -1.0]:
		var tip := Vector3(0.75, yard, 4.55 * s)
		beam_chain(kit, "basket", [peak, tip], 0.046)
		var head := Vector3(0.6, 10.4, 0)
		var left := Vector3(-1.33, 2.22, 2.35 * s)
		var right := Vector3(0, 2.2, 2.4 * s)
		for foot: Vector3 in [left, right]:
			kit.box("basket", foot, Vector3(0.2, 0.23, 0.22), [])
			beam_chain(kit, "dark", [foot, head], 0.055)
		for j in range(1, 13):
			var t := j * 0.052
			beam_chain(kit, "basket", [left.lerp(head, t), right.lerp(head, t)], 0.037)


## Local attachment on the pier-facing side of either merchantman.
static func ship_bitt(end: float) -> Vector3:
	return Vector3(signf(end) * 6.9, 3.24, 0.92)


static func _bow_eye(kit: MeshKit, sec: Array, side: float) -> void:
	# Keep all three painted layers on the same pair of frames.
	for layer in 3:
		var rx: float = [0.64, 0.54, 0.16][layer]
		var ry: float = [0.34, 0.26, 0.18][layer]
		var rim := PackedVector3Array()
		for j in 8:
			var angle := side * j * TAU / 8.0
			var x := 6.0 + rx * cos(angle)
			var frame := hull_width(sec, x)
			var y := 1.94 + ry * sin(angle) + 0.2 * (x - 6.0)
			var z := frame.x - 0.13 * (frame.y - y) + 0.06 + layer * 0.025
			rim.append(Vector3(x, y, side * z))
		for j in range(1, 7):
			kit.tri("fleece" if layer == 1 else "dark", rim[0], rim[j], rim[j + 1],
					Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN)


static func _square_sail(kit: MeshKit) -> void:
	for i in 16:
		for j in 6:
			var uv := PackedVector2Array()
			var p := PackedVector3Array()
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var u := (i + corner.x) / 16.0
				var v := (j + corner.y) / 6.0
				uv.append(Vector2(u, v))
				p.append(Vector3(0.82 + 0.58 * v + 0.5 * sin(PI * v), 10.15 - 5.95 * v,
						(u - 0.5) * lerpf(8.8, 8.0, v)))
			kit.quad("sail", p[0], p[1], p[2], p[3], uv)
			uv.reverse()
			kit.quad("sail", p[3], p[2], p[1], p[0], uv)


## Bronze tripod with a cauldron: a classic dedication in Greek sanctuaries.
static func tripod(kit: MeshKit) -> void:
	for i in 3:
		var ang := TAU * i / 3.0
		var foot := Vector3(cos(ang) * 0.38, 0, sin(ang) * 0.38)
		var top := Vector3(cos(ang) * 0.24, 1.0, sin(ang) * 0.24)
		kit.xform = align_y(foot, top)
		kit.box("bronze", Vector3(0, foot.distance_to(top) / 2.0, 0), Vector3(0.05, foot.distance_to(top), 0.05), [])
	kit.xform = Transform3D.IDENTITY
	kit.lathe("bronze", PackedVector2Array([Vector2(0.05, 0.85), Vector2(0.28, 0.95), Vector2(0.33, 1.15), Vector2(0.3, 1.2)]),
			8, Vector3.ZERO, 1.0, true, "dark", true)
	for s: float in [1.0, -1.0]:
		kit.box("bronze", Vector3(0.2 * s, 1.32, 0), Vector3(0.03, 0.22, 0.18), [])


## Seated terracotta goddess figurine (~25 cm).
static func figurine(kit: MeshKit) -> void:
	kit.box("figurine", Vector3(0, 0.04, 0), Vector3(0.12, 0.08, 0.1), [])
	kit.box("figurine", Vector3(0, 0.12, 0.0), Vector3(0.1, 0.1, 0.09), [])
	kit.lathe("figurine", PackedVector2Array([Vector2(0.05, 0.16), Vector2(0.045, 0.22), Vector2(0.025, 0.24)]), 6)
	kit.lathe("figurine", PackedVector2Array([Vector2(0.018, 0.24), Vector2(0.025, 0.27), Vector2(0.0, 0.3)]), 6)
	kit.box("figurine", Vector3(0, 0.28, 0), Vector3(0.06, 0.025, 0.05), [])


## Transform whose local +Y runs from `from` to `to` (for lathing along a segment).
static func align_y(from: Vector3, to: Vector3) -> Transform3D:
	var y := (to - from).normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), from)


## Two gold staters of Panticapaeum on a scrap of dark cloth, one face up,
## one turned to show the other: the bearded satyr in an ivy wreath, and the
## horned griffin holding a spear on an ear of wheat, PAN above (the c. 340-310
## BCE type; about 9.1 g, some 20 mm across - drawn here a little larger, so the
## dies read). The faces come from the `stater` texture, obverse in its left half.
static func coins(kit: MeshKit) -> void:
	kit.box("dark", Vector3(0, 0.003, 0), Vector3(0.22, 0.006, 0.16), [])
	stater(kit, Vector3(-0.045, 0.006, 0.01), 0.042, true, 0.3)
	stater(kit, Vector3(0.05, 0.006, -0.012), 0.042, false, -0.5)


## One stater at `c` (on its lower face), radius r: a gold edge and a struck
## face from the `stater` texture - the obverse or the reverse - turned by yaw.
static func stater(kit: MeshKit, c: Vector3, r: float, obverse: bool, yaw: float) -> void:
	var h := 0.006
	var n := 16
	kit.lathe("gold", PackedVector2Array([Vector2(r, 0.0), Vector2(r, h)]), n, c, 2.0, true, "gold", false)
	# the die's circle fills 30/64 of each half of the texture
	var uc := Vector2(0.25 if obverse else 0.75, 0.5)
	var ur := Vector2(30.0 / 128.0, 30.0 / 64.0)
	var top := c + Vector3(0, h, 0)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := top + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := top + Vector3(cos(a1) * r, 0, sin(a1) * r)
		# the picture turns with the coin: sample it at the angle less the yaw
		var t0 := uc + Vector2(cos(a0 - yaw) * ur.x, sin(a0 - yaw) * ur.y)
		var t1 := uc + Vector2(cos(a1 - yaw) * ur.x, sin(a1 - yaw) * ur.y)
		kit.tri("stater", top, p1, p0, uc, t1, t0)


## Three sherds of a Kerch-style pelike (the last Attic red-figure, c. 375-330
## BCE, named for the finds at Kerch): black glaze, a griffin painted in added
## white with its mane gilt - an eagle's head with the beak open, a lion's paw -
## an Arimasp's spear coming in, and the band below. Each piece shows its own part
## of the `kerch_sherd` picture, with the clay's edge showing round it.
static func sherds(kit: MeshKit) -> void:
	# [centre, yaw, outline in the piece's frame, where the outline sits on the picture (uv of its first point), uv scale]
	var pieces := [
		[Vector3(-0.02, 0.0, 0.0), 0.1, [Vector2(-0.1, -0.08), Vector2(0.06, -0.1), Vector2(0.11, 0.0), Vector2(0.05, 0.09), Vector2(-0.09, 0.07)], Vector2(0.05, 0.12)],
		[Vector3(0.15, 0.0, 0.05), -0.5, [Vector2(-0.06, -0.07), Vector2(0.07, -0.05), Vector2(0.06, 0.06), Vector2(-0.07, 0.05)], Vector2(0.5, 0.15)],
		[Vector3(-0.08, 0.0, 0.14), 0.9, [Vector2(-0.07, -0.03), Vector2(0.08, -0.04), Vector2(0.07, 0.04), Vector2(-0.08, 0.03)], Vector2(0.1, 0.8)],
	]
	var th := 0.012
	for pc: Array in pieces:
		var o: Vector3 = pc[0]
		kit.xform = Transform3D(Basis(Vector3.UP, pc[1]).rotated(Vector3.RIGHT, 0.04), o)
		var outline: Array = pc[2]
		var base: Vector2 = pc[3]
		var lo: Vector2 = outline[0]
		var uv_of := func(q: Vector2) -> Vector2:
			return base + (q - lo) * 2.4  # 2.4 picture-widths per metre: a sherd shows a part
		var cen := Vector2.ZERO
		for q: Vector2 in outline:
			cen += q
		cen /= outline.size()
		var c3 := Vector3(cen.x, th, cen.y)
		for i in outline.size():
			var a: Vector2 = outline[i]
			var b: Vector2 = outline[(i + 1) % outline.size()]
			var pa := Vector3(a.x, th, a.y)
			var pb := Vector3(b.x, th, b.y)
			# outline runs clockwise seen from above (+x right, +z down): centre, b, a is up
			kit.tri("kerch_sherd", c3, pb, pa, uv_of.call(cen), uv_of.call(b), uv_of.call(a))
			kit.quad("clay", Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), pb, pa)
	kit.xform = Transform3D.IDENTITY


## A storage pithos of coarse clay, waist-high, with the raised cordons that
## strengthened such jars and a stone for its lid, the wheat heaped in its mouth;
## sacks of hard wheat stacked beside it, waiting to go down to the harbour.
static func grain(kit: MeshKit) -> void:
	kit.lathe("clay", PackedVector2Array([
		Vector2(0.18, 0), Vector2(0.38, 0.2), Vector2(0.5, 0.6), Vector2(0.46, 1.0),
		Vector2(0.3, 1.2), Vector2(0.33, 1.3)]), 10, Vector3.ZERO, 2.0, true, "dark", true)
	# applied cordons round the body, as on real pithoi
	for y: float in [0.45, 0.75, 1.05]:
		var r := 0.5 if y < 0.7 else (0.48 if y < 0.9 else 0.42)
		kit.lathe("clay", PackedVector2Array([Vector2(r - 0.01, y - 0.025), Vector2(r + 0.025, y), Vector2(r - 0.01, y + 0.025)]), 10, Vector3.ZERO, 1.0, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for s: Vector3 in [Vector3(0.75, 0.3, 0.1), Vector3(0.6, 0.3, -0.5), Vector3(0.7, 0.75, -0.2)]:
		kit.blob("sail", s, Vector3(0.32, 0.3, 0.26), 0.15, rng)
	kit.color = Color(1.0, 0.85, 0.55)
	kit.blob("basket", Vector3(-0.15, 1.33, 0), Vector3(0.24, 0.08, 0.24), 0.2, rng)
	kit.color = Color.WHITE
	# the lid: a flat stone laid aside against the jar
	kit.xform = Transform3D(Basis(Vector3.FORWARD, 1.2), Vector3(-0.52, 0.2, 0.2))
	kit.lathe("rock", PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.2, 0.05)]), 8, Vector3.ZERO, 1.0, true, "rock", true)
	kit.xform = Transform3D.IDENTITY


## A mould-made terracotta of a seated goddess as the Bosporan workshops made
## them: tall polos, veil, hands laid on the knees, feet on a footstool, on a
## throne, the front from the mould (`terracotta_goddess`, with what is left of
## its white slip and red paint) and the back plain. About 24 cm here. The front
## is cut to the figure's outline in blocks - polos, shoulders and veil, throne
## and lap, base - each showing its own part of the picture, so it does not read
## as a tile from the side. `worn`: one arm broken away and the base chipped, as
## an offering left out in the weather. Faces +z, origin on the ground.
static func goddess_figurine(kit: MeshKit, worn := false) -> void:
	var px := 0.00375  # one texel of the 32x64 picture, in metres (0.12 x 0.24)
	# [texel rect x0, y0, x1, y1, depth]
	var blocks := [[0, 60, 32, 64, 0.07], [0, 28, 32, 60, 0.06], [5, 9, 27, 28, 0.045], [10, 1, 22, 9, 0.035]]
	for b: Array in blocks:
		var x0: float = (float(b[0]) - 16.0) * px
		var x1: float = (float(b[2]) - 16.0) * px
		var y0: float = (64.0 - float(b[3])) * px
		var y1: float = (64.0 - float(b[1])) * px
		var dz: float = b[4]
		var cut: bool = worn and int(b[1]) == 60
		if cut:
			x0 += 6.0 * px  # a corner of the base knocked off
		kit.box("figurine", Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, -dz / 2.0 + 0.035), Vector3(x1 - x0, y1 - y0, dz), [])
		var z := 0.0352
		var u0: float = (float(b[0]) + (6.0 if cut else 0.0)) / 32.0
		var u1: float = float(b[2]) / 32.0
		var v0: float = float(b[1]) / 64.0
		var v1: float = float(b[3]) / 64.0
		kit.quad("terracotta_goddess", Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z),
				PackedVector2Array([Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0)]))
	if worn:
		# where her left arm and hand were: the broken surface, plain clay
		var bx0 := (18.0 - 16.0) * px
		var bx1 := (26.0 - 16.0) * px
		kit.quad("figurine", Vector3(bx0, (64.0 - 42.0) * px, 0.0356), Vector3(bx1, (64.0 - 42.0) * px, 0.0356),
				Vector3(bx1, (64.0 - 24.0) * px, 0.0356), Vector3(bx0, (64.0 - 24.0) * px, 0.0356))


## The two halves of a figurine mould, opened: the front half lying face up
## shows the hollow of the seated goddess (the same picture, darkened: the
## negative of the figure), the back half beside it, and a fresh figurine still
## soft, set to dry. Moulds were taken from a model, so one figure could be
## pressed again and again.
static func mould(kit: MeshKit) -> void:
	kit.box("clay", Vector3(-0.08, 0.04, 0), Vector3(0.15, 0.08, 0.27), ["top"])
	# the hollow, picture lying head to -z
	var y := 0.0802
	kit.quad("mould_hollow", Vector3(-0.14, y, -0.12), Vector3(-0.14, y, 0.12), Vector3(-0.02, y, 0.12), Vector3(-0.02, y, -0.12),
			PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]))
	kit.box("clay", Vector3(0.1, 0.04, -0.03), Vector3(0.15, 0.08, 0.27), [])
	kit.box("dark", Vector3(0.1, 0.0805, -0.03), Vector3(0.03, 0.001, 0.03), ["bottom"])  # the vent hole's key
	# the fresh one, half size, drying beside them
	kit.xform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.5), Vector3(0.22, 0.0, 0.12))
	goddess_figurine(kit)
	kit.xform = Transform3D.IDENTITY


## The fishing boats share a frame, but loose gear stays ashore during repairs.
enum BoatUse { LANDED, REPAIR, ROWING }
const THOLE := Vector3(-0.15, 0.63, 0.81)
const ROW_SEAT := Vector3(0.27, 0.48, 0)


static func boat(kit: MeshKit, use := BoatUse.LANDED, blue := false) -> void:
	var sec := hull(kit, 4.6, 0.82, 0.42, 0.14, 0.32, 11, "hull", "wood", "wood", 0.062)
	var paint := Color("#2a7791") if blue else Color("#c94327")
	var detail := use != BoatUse.ROWING
	kit.box("hull", Vector3(0, 0.008, 0), Vector3(4.54, 0.083, 0.092), [])
	for side: float in [-1, 1]:
		var end := Vector3(side * 2.3, 0, 0)
		beam_chain(kit, "hull", [end - Vector3.RIGHT * side * 0.1, end + Vector3(side * 0.08, 0.48, 0),
				end + Vector3(side * 0.14, 0.88, 0), end + Vector3(side * 0.095, 0.99, 0)], 0.105)
		kit.color = paint
		kit.box("fleece", end + Vector3(side * 0.12, 0.91, 0), Vector3(0.128, 0.09, 0.125), [])
		kit.color = Color.WHITE
		kit.box("basket", end + Vector3(side * 0.13, 0.815, 0), Vector3(0.126, 0.065, 0.12), [])
		# The stem knees bridge the rising post and the last frame.
		for flank: float in [-1, 1]:
			beam_chain(kit, "wood", [end + Vector3(side * 0.11, 0.74, 0),
					end + Vector3(-side * 0.13, 0.79, flank * 0.12)], 0.069)
		for i in sec.size() - 1:
			var a: Array = sec[i]
			var b: Array = sec[i + 1]
			var lower := Vector3(a[0], a[2], side * a[1] * 0.82)
			var upper := Vector3(a[0], a[3], side * a[1])
			var next_low := Vector3(b[0], b[2], side * b[1] * 0.82)
			var next_top := Vector3(b[0], b[3], side * b[1])
			var out := Vector3(0, 0, side * 0.023)
			# Strakes follow the changing flare of each frame.
			for band in (3 if detail else 2):
				var u: float = [0.64, 0.54, 0.24][band]
				var v: float = [0.91, 0.61, 0.29][band]
				kit.color = [paint, Color("#ffde99"), Color("#593726")][band]
				var p := lower.lerp(upper, u) + out
				var q := next_low.lerp(next_top, u) + out
				var r := next_low.lerp(next_top, v) + out
				var s := lower.lerp(upper, v) + out
				if side > 0:
					kit.quad("fleece", p, q, r, s)
				else:
					kit.quad("fleece", q, p, s, r)
			kit.color = Color.WHITE
			if i > 0 and detail:
				beam_chain(kit, "hull", [Vector3(a[0], 0.052, 0), lower - out, upper - out * 2], 0.045)
				kit.box("basket", upper - Vector3.UP * 0.014, Vector3(0.058, 0.077, 0.085), [])
		# Painted eye on the broad forward plank, tucked below the colour band.
		if use != BoatUse.REPAIR:
			for layer in 3:
				var rim := PackedVector3Array()
				var radius: Vector2 = [Vector2(0.176, 0.094), Vector2(0.152, 0.073), Vector2(0.062, 0.062)][layer]
				for j in 10:
					var a := side * j * TAU / 10
					var x := 1.65 + radius.x * cos(a)
					var w := hull_width(sec, x)
					var y := 0.465 + radius.y * sin(a) + 0.14 * (x - 1.65)
					var z := w.x * (1.0 - 0.18 * (w.y - y) / (w.y - 0.31))
					rim.append(Vector3(x, y, side * (z + 0.025 + layer * 0.009)))
				kit.color = Color("#ffdf9a") if layer == 1 else Color("#321e1c")
				for j in range(1, 9):
					kit.tri("fleece", rim[0], rim[j], rim[j + 1], Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN)
			kit.color = Color.WHITE
			var peg := Vector3(THOLE.x, 0.605, THOLE.z * side)
			kit.box("wood", peg, Vector3(0.05, 0.19, 0.048), [])
			kit.box("basket", peg - Vector3.UP * 0.018, Vector3(0.067, 0.05, 0.074), [])
	if use == BoatUse.REPAIR:
		# A fresh scarf on the exposed keel, fixed with two pairs of pegs.
		kit.box("wood", Vector3(-0.25, -0.035, 0), Vector3(0.83, 0.054, 0.15), [])
		for x: float in [-0.55, 0.05]:
			for side: float in [-1, 1]:
				kit.box("hull", Vector3(x, -0.063, side * 0.044), Vector3(0.029, 0.012, 0.029), [])
		return
	# Raised floorboards keep the bilge below the fisherman's feet.
	for i in range(-3, 4):
		var length := 3.5 - 0.095 * i * i
		kit.color = Color.WHITE if i % 2 == 0 else Color(0.80, 0.76, 0.69)
		kit.box("wood", Vector3(0, 0.205, i * 0.131), Vector3(length, 0.041, 0.126), [])
	kit.color = Color.WHITE
	for x: float in [-0.96, ROW_SEAT.x, 1.24]:
		var w := hull_width(sec, x)
		kit.box("wood", Vector3(x, ROW_SEAT.y - 0.03, 0), Vector3(0.245, 0.06, w.x * 1.88), [])
		if detail:
			kit.box("basket", Vector3(x, ROW_SEAT.y - 0.023, 0), Vector3(0.052, 0.055, w.x * 1.76), [])
		for side: float in [-1, 1]:
			kit.box("hull", Vector3(x, 0.482, (w.x - 0.13) * side), Vector3(0.04, 0.04, 0.04), [])
	if detail:
		_shipped_gear(kit)


static func _shipped_gear(kit: MeshKit) -> void:
	var frame := kit.xform
	for side: float in [-1, 1]:
		kit.xform = frame * Transform3D(Basis(Vector3.UP, side * 0.045), Vector3(-0.37, 0.51, side * 0.36))
		boat_oar(kit)
	kit.xform = frame
	# A loop of hemp on the forward thwart and a folded net in the stern.
	var coil := []
	for i in 31:
		var r := 0.062 + i * 0.0034
		var a := i * TAU / 10
		coil.append(Vector3(1.24 + cos(a) * r * 0.72, 0.496 + 0.005 * sin(a * 2), 0.04 + r * sin(a)))
	beam_chain(kit, "basket", coil, 0.019)
	for j in 5:
		var z := (j - 2.5) * 0.117
		var y := 0.335 + 0.06 * cos(j * 2.7)
		var a := Vector3(-1.54, y, z)
		var b := Vector3(-1.05, 0.555 + 0.06 * cos(j * 2.7), z)
		var c := Vector3(-1.05, 0.555 + 0.06 * cos((j + 1) * 2.7), z + 0.117)
		var d := Vector3(-1.54, c.y - 0.22, z + 0.117)
		kit.quad("net", a, d, c, b)
		beam_chain(kit, "basket", [b, c], 0.018)
		kit.box("fleece" if j % 2 == 0 else "basket", b, Vector3(0.072, 0.054, 0.06), [])
	kit.lathe("basket", [Vector2(0.136, 0), Vector2(0.19, 0.23), Vector2(0.198, 0.26)], 9,
			Vector3(-0.46, 0.226, 0), 2, true, "hull", true)
	beam_chain(kit, "basket", [Vector3(-0.46, 0.47, -0.19), Vector3(-0.46, 0.64, -0.105),
			Vector3(-0.46, 0.64, 0.105), Vector3(-0.46, 0.47, 0.19)], 0.024)
	for i in 3:
		var s := 1.0 if i % 2 == 0 else -1.0
		var p := Vector3(-0.46, 0.498 + i * 0.006, (i - 1) * 0.077)
		kit.box("fish", p, Vector3(0.24, 0.04, 0.063), [])
		kit.box("fish", p + Vector3(0.137 * s, 0, 0), Vector3(0.043, 0.024, 0.083), [])
		kit.box("hull", p - Vector3(0.091 * s, -0.022, 0), Vector3(0.016, 0.01, 0.016), [])


## Local +X points outboard. The origin sits against the thole pin.
static func boat_oar(kit: MeshKit) -> void:
	kit.box("wood", Vector3(0.37, 0, 0), Vector3(2.22, 0.049, 0.049), [])
	kit.box("basket", Vector3(-0.62, 0, 0), Vector3(0.23, 0.055, 0.055), [])
	kit.box("hull", Vector3.ZERO, Vector3(0.16, 0.059, 0.06), [])
	kit.box("wood", Vector3(1.58, 0, 0), Vector3(0.51, 0.035, 0.15), [])
	kit.box("wood", Vector3(1.48, 0, 0), Vector3(0.39, 0.05, 0.044), [])
	kit.color = Color("#c54d24")
	kit.box("fleece", Vector3(1.708, 0, 0), Vector3(0.063, 0.041, 0.154), [])
	kit.color = Color.WHITE
	kit.box("hull", Vector3(1.78, 0, 0), Vector3(0.045, 0.042, 0.156), [])


## Net weights: pierced clay discs cut from broken pots, and two pyramidal
## loom-weight-like sinkers, lying on a scrap of net.
static func sinkers(kit: MeshKit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	kit.quad("net", Vector3(-0.2, 0.004, 0.16), Vector3(0.2, 0.004, 0.16), Vector3(0.2, 0.004, -0.16), Vector3(-0.2, 0.004, -0.16))
	for i in 5:
		var p := Vector3(-0.13 + i * 0.065, 0.0, rng.randf_range(-0.08, 0.08))
		# discs cut from broken pots: two from black-glazed ware, the glaze still on top
		kit.lathe("clay", PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.03, 0.014)]), 6, p, 1.0, true, "dark" if i % 3 == 1 else "clay", true)
		kit.box("dark", p + Vector3(0, 0.0145, 0), Vector3(0.008, 0.001, 0.008), ["bottom"])
	for x: float in [-0.08, 0.1]:
		var p := Vector3(x, 0.0, 0.11 * signf(x))
		kit.lathe("clay", PackedVector2Array([Vector2(0.035, 0.0), Vector2(0.015, 0.07)]), 4, p, 1.0, true, "clay", true)


## A squat jar of salted fish: coarse salt to the brim and the tails of small
## fish standing out of it in rows, heads down, as they were packed. Origin on
## the ground, about 0.4 m tall.
static func salt_fish(kit: MeshKit) -> void:
	kit.lathe("clay", PackedVector2Array([
		Vector2(0.09, 0.0), Vector2(0.16, 0.08), Vector2(0.18, 0.2), Vector2(0.15, 0.32),
		Vector2(0.12, 0.36), Vector2(0.13, 0.38)]), 8, Vector3.ZERO, 1.0, true, "clay", false)
	# the salt, a little below the lip, and heaped in the middle
	kit.lathe("plaster", PackedVector2Array([Vector2(0.12, 0.35), Vector2(0.06, 0.375), Vector2(0.0, 0.385)]),
			8, Vector3.ZERO, 1.0, false, "plaster", false)
	for row in 3:
		for k in 3:
			var x := -0.06 + 0.06 * float(k)
			var z := -0.05 + 0.05 * float(row)
			# the tail out of the salt: two thin fins in a V
			for side: float in [-1.0, 1.0]:
				kit.box("fish", Vector3(x + side * 0.008, 0.405, z), Vector3(0.008, 0.04, 0.026), [])
	# a pinch of salt spilt at its foot
	kit.box("plaster", Vector3(0.17, 0.004, 0.08), Vector3(0.07, 0.008, 0.05), ["bottom"])


## A handful of gold plaques for sewing on a coat, on a scrap of fur: each a
## stag lying with its legs folded under it and its antlers swept back over its
## body - the recumbent stag of the steppe's animal style, best known from the
## great gold stag from Kul-Oba - in a raised rim, a hole at each corner for the
## thread. Two lie turned over, plain. Origin on the ground, flat.
static func gold_plaques(kit: MeshKit) -> void:
	kit.box("fur", Vector3(0, 0.005, 0), Vector3(0.28, 0.01, 0.22), ["bottom"])
	var spots := [[Vector2(-0.075, -0.055), 0.2, true], [Vector2(0.0, -0.06), -0.15, true], [Vector2(0.075, -0.045), 0.1, false],
			[Vector2(-0.065, 0.045), -0.3, true], [Vector2(0.015, 0.035), 0.25, true], [Vector2(0.085, 0.06), -0.1, false]]
	var s := 0.026  # half a plaque's side
	for sp: Array in spots:
		var p: Vector2 = sp[0]
		kit.xform = Transform3D(Basis(Vector3.UP, sp[1]), Vector3(p.x, 0.0105, p.y))
		kit.box("gold", Vector3(0, 0.001, 0), Vector3(s * 2.0, 0.002, s * 2.0), ["top", "bottom"])
		var mat := "stag_plaque" if sp[2] else "gold"
		# counter-clockwise seen from above (x right, z towards the viewer): faces up
		kit.quad(mat, Vector3(-s, 0.002, -s), Vector3(-s, 0.002, s), Vector3(s, 0.002, s), Vector3(s, 0.002, -s),
				PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]))
	kit.xform = Transform3D.IDENTITY


## A bronze fish hook on a scrap of line, lying on the ground.
static func fish_hook(kit: MeshKit) -> void:
	kit.box("bronze", Vector3(0, 0.006, 0), Vector3(0.008, 0.008, 0.06), [])  # shank
	kit.box("bronze", Vector3(0, 0.006, 0.033), Vector3(0.03, 0.008, 0.008), [])  # the bend
	kit.box("bronze", Vector3(0.014, 0.006, 0.022), Vector3(0.008, 0.008, 0.02), [])  # point
	kit.box("cloth", Vector3(0, 0.004, -0.09), Vector3(0.004, 0.004, 0.13), [])  # the line


## A Thasian wine amphora of the 4th century BCE: tall and slender, a long neck
## with a thickened rim, handles from the neck to the shoulder, a body tapering
## to a spiked toe. On the top of one handle, the stamp (`amphora_stamp`):
## THASION, the eponymous magistrate's name, and an emblem - the club; Thasian
## stamps name the city, the year's magistrate and, by the 330s, an emblem
## instead of the potter, which is how they are dated.
static func amphora_thasian(kit: MeshKit) -> void:
	kit.lathe("clay", PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.022, 0.02), Vector2(0.026, 0.07), Vector2(0.05, 0.12), Vector2(0.13, 0.3),
		Vector2(0.15, 0.45), Vector2(0.13, 0.56), Vector2(0.07, 0.62), Vector2(0.05, 0.66), Vector2(0.048, 0.8),
		Vector2(0.058, 0.82), Vector2(0.06, 0.845), Vector2(0.046, 0.85)]), 10, Vector3.ZERO, 2.0, true, "dark", true)
	# the handles stand front and back (+z, -z), so the stamped one faces whoever looks
	for sz: float in [1.0, -1.0]:
		kit.box("clay", Vector3(0, 0.78, 0.075 * sz), Vector3(0.045, 0.03, 0.06), [])     # from the neck
		kit.box("clay", Vector3(0, 0.68, 0.11 * sz), Vector3(0.064, 0.2, 0.035), [])      # down to the shoulder
	# the stamp on the outer face of the front handle's upper part, facing +z
	var z := 0.1285
	kit.quad("amphora_stamp", Vector3(-0.03, 0.765, z), Vector3(-0.03, 0.735, z), Vector3(0.03, 0.735, z), Vector3(0.03, 0.765, z),
			PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]))

## Two wooden writing tablets bound face to face, the cord crossed over them and
## knotted under a lump of clay with a seal pressed in; a beach stone on top
## against the wind. Origin on the ground, flat.
static func loan_contract(kit: MeshKit) -> void:
	kit.box("wood", Vector3(0, 0.012, 0), Vector3(0.2, 0.024, 0.14), [])
	kit.box("bark", Vector3(0, 0.0245, 0), Vector3(0.21, 0.001, 0.145), ["bottom"])  # the seam
	kit.box("wood", Vector3(0, 0.037, 0), Vector3(0.2, 0.024, 0.14), [])
	kit.box("cloth", Vector3(0, 0.025, 0), Vector3(0.212, 0.052, 0.008), [])  # cord, across
	kit.box("cloth", Vector3(0.03, 0.025, 0), Vector3(0.008, 0.052, 0.152), [])  # and along
	kit.box("clay", Vector3(0.03, 0.052, 0), Vector3(0.036, 0.012, 0.03), [])  # the sealing
	kit.box("dark", Vector3(0.03, 0.0585, 0), Vector3(0.016, 0.001, 0.014), [])  # the seal pressed in
	kit.blob("rock", Vector3(-0.05, 0.065, 0.02), Vector3(0.045, 0.022, 0.035), 0.2, RandomNumberGenerator.new())


## A cut limestone block lying on its side, as the mason left it: the long
## faces only rough-dressed (the edges knocked about), and on the top face at one
## corner the mark the gang cut in, a stroke and a hook. Origin on the ground.
static func mason_block(kit: MeshKit) -> void:
	var l := 0.9
	var h := 0.42
	var d := 0.5
	kit.box("limestone", Vector3(0, h / 2.0, 0), Vector3(l, h, d), [])
	# rough dressing: a few knocks off the edges, a lip left proud on one face
	kit.box("limestone", Vector3(-0.2, h + 0.012, 0.05), Vector3(0.34, 0.025, 0.3), ["bottom"])
	kit.box("limestone", Vector3(0.28, h + 0.01, -0.1), Vector3(0.22, 0.02, 0.2), ["bottom"])
	kit.box("limestone", Vector3(0.05, 0.22, d / 2.0 + 0.012), Vector3(0.5, 0.18, 0.025), [])
	# the mark, cut into the top at the corner: a stroke, and a hook off its end
	var c := Vector3(l / 2.0 - 0.12, h + 0.001, d / 2.0 - 0.1)
	kit.box("dark", c, Vector3(0.012, 0.002, 0.12), ["bottom"])
	kit.box("dark", c + Vector3(-0.025, 0, -0.055), Vector3(0.05, 0.002, 0.012), ["bottom"])
	kit.box("dark", c + Vector3(-0.05, 0, -0.04), Vector3(0.012, 0.002, 0.035), ["bottom"])


## A block for the corbel vault of the Royal Kurgan: dressed square, one long face
## cut back at a slant so that, set in its course, its top edge reaches out over
## the course below and the stepped vault reads as a line; a red ochre mark across
## the top for the next course. Origin on the ground, the slanted face to +z.
static func corbel_block(kit: MeshKit) -> void:
	var l := 0.9
	var h := 0.42
	var d := 0.5
	var lip := 0.12
	var z0 := d / 2.0 - lip
	var z1 := d / 2.0
	var L := l / 2.0
	kit.box("limestone", Vector3(0, h / 2.0, (z0 - d / 2.0) / 2.0), Vector3(l, h, z0 + d / 2.0), [])
	# the overhanging lip: a wedge whose underside is the slanted face
	var a := Vector3(-L, 0, z0)
	var b := Vector3(L, 0, z0)
	var c := Vector3(L, h, z1)
	var dd := Vector3(-L, h, z1)
	var e := Vector3(-L, h, z0)
	var f := Vector3(L, h, z0)
	kit.quad("limestone", a, b, c, dd)
	kit.quad("limestone", e, dd, c, f)
	kit.tri("limestone", a, dd, e, Vector2(0, 0), Vector2(0.2, 1), Vector2(0, 1))
	kit.tri("limestone", b, f, c, Vector2(0, 0), Vector2(0, 1), Vector2(0.2, 1))
	# the setting-out line in red ochre, across the top
	kit.box("chiton_red", Vector3(0.18, h + 0.002, -0.02), Vector3(0.025, 0.004, d - 0.06), ["bottom"])


## A digger's basket, deep and wicker, with rope handles, heaped with earth: the
## mound of the kurgan rises a load at a time. Origin on the ground.
static func earth_basket(kit: MeshKit) -> void:
	kit.lathe("basket", PackedVector2Array([Vector2(0.13, 0.0), Vector2(0.17, 0.06), Vector2(0.2, 0.2), Vector2(0.21, 0.3)]),
			12, Vector3.ZERO, 2.0, false, "basket", false)
	# the load: dug earth, brown (the "earth" ground texture reads as turf)
	kit.lathe("mud", PackedVector2Array([Vector2(0.205, 0.29), Vector2(0.16, 0.33), Vector2(0.08, 0.36), Vector2(0.0, 0.37)]),
			12, Vector3.ZERO, 1.0, false)
	# rope handles: a loop over the rim on each side
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.box("bark", Vector3(sx * 0.21, 0.35, sz * 0.055), Vector3(0.022, 0.11, 0.022), [])
		kit.box("bark", Vector3(sx * 0.21, 0.405, 0), Vector3(0.022, 0.022, 0.132), [])


## A tuft of dry grass: three narrow pointed blades fanned round, each leaning
## a little, drawn from both sides (square cards read as dark boxes up close).
## `shade` darkens the straw (0.7 .. 1) so a meadow is not one colour.
## `mat` "steppe_sway" lets the wind move it (psx_sway reads the blade's height
## from UV.y: 1 at the root, 0 at the tip).
static func tuft(kit: MeshKit, p: Vector3, s: float, yaw: float, shade: float, mat := "steppe") -> void:
	kit.color = Color(shade, shade, shade * 0.92)
	for k in 3:
		var a := yaw + k * PI / 3.0
		var side := Vector3(cos(a), 0, sin(a)) * s * 0.16
		var out := Vector3(-sin(a), 0, cos(a)) * s * (0.15 + 0.12 * k)
		var tip := p + Vector3(0, s * (0.8 + 0.1 * k), 0) + out
		var uva := Vector2(0, 1)
		var uvb := Vector2(0.3, 1)
		var uvt := Vector2(0.15, 0)
		kit.tri(mat, p - side, p + side, tip, uva, uvb, uvt)
		kit.tri(mat, p + side, p - side, tip, uvb, uva, uvt)
	kit.color = Color.WHITE


## A stone woman on a steppe mound: the carved stelae that stand on kurgans,
## a figure cut from one block - head, shoulders, the arms brought round to
## the belly holding a horn, a belt below. Weathered limestone, about 1.7 m.
## `yaw` turns her face (local -z) where she looks.
static func stone_woman(kit: MeshKit, base: Vector3, yaw: float) -> void:
	var was := kit.xform
	kit.xform = Transform3D(Basis(Vector3.UP, yaw), base)
	kit.color = Color(0.86, 0.84, 0.78)
	kit.frustum("limestone", Vector3.ZERO, Vector2(0.46, 0.34), Vector2(0.4, 0.3), 1.2, ["bottom"])  # the body
	kit.box("limestone", Vector3(0, 1.28, 0), Vector3(0.44, 0.16, 0.3), [])  # shoulders
	kit.box("limestone", Vector3(0, 1.5, 0), Vector3(0.28, 0.32, 0.27), [])  # the head
	kit.box("limestone", Vector3(0, 1.36, 0), Vector3(0.16, 0.08, 0.16), [])  # the neck
	# the face, cut flat: brows, nose
	kit.box("dark", Vector3(0, 1.55, -0.137), Vector3(0.18, 0.025, 0.006), [])
	kit.box("limestone", Vector3(0, 1.48, -0.15), Vector3(0.05, 0.1, 0.04), [])
	# the arms in relief, down the sides and round to the belly, the horn held across
	for sx: float in [-1.0, 1.0]:
		kit.box("limestone", Vector3(sx * 0.2, 1.0, -0.13), Vector3(0.07, 0.42, 0.06), [])
	kit.box("limestone", Vector3(0, 0.78, -0.16), Vector3(0.34, 0.07, 0.06), [])
	kit.xform = was * Transform3D(Basis(Vector3.UP, yaw), base) * Transform3D(Basis(Vector3.BACK, 0.5), Vector3(0.02, 0.86, -0.19))
	kit.frustum("limestone", Vector3.ZERO, Vector2(0.03, 0.03), Vector2(0.075, 0.075), 0.28, [])  # the horn
	kit.xform = Transform3D(Basis(Vector3.UP, yaw), base)
	kit.box("dark", Vector3(0, 0.62, -0.16), Vector3(0.38, 0.04, 0.012), [])  # the belt
	kit.color = Color.WHITE
	kit.xform = was


## A bronze seal ring dropped on the shingle: the hoop and a flat bezel with an
## ear of wheat cut into it.
static func seal_ring(kit: MeshKit) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		kit.box("bronze", Vector3(cos(a) * 0.009, 0.003, sin(a) * 0.009), Vector3(0.006, 0.006, 0.006), [])
	kit.box("bronze", Vector3(0.012, 0.004, 0), Vector3(0.01, 0.008, 0.012), [])  # the bezel
	kit.box("dark", Vector3(0.012, 0.0085, 0), Vector3(0.002, 0.001, 0.008), [])  # the ear of wheat


## A knucklebone (astragalos) for the game of fives: a knobbly little bone.
static func astragal(kit: MeshKit) -> void:
	kit.box("column", Vector3(0, 0.014, 0), Vector3(0.03, 0.026, 0.045), [])
	kit.box("column", Vector3(0, 0.016, 0.026), Vector3(0.022, 0.02, 0.012), [])
	kit.box("dark", Vector3(0, 0.0275, 0), Vector3(0.012, 0.001, 0.02), [])  # the hollow on top


## The marble head of the goddess from the acropolis of Panticapaeum, mid-4th
## century BCE: larger than life, broken at the neck, a calm face (`marble_face`)
## with the hair drawn back at the temples; on top, the stone Corinthian helmet
## that replaced her metal headdress when she was made Athena - worn pushed up
## off the face, so its eye openings and nose guard sit over the brow and the
## cheek pieces frame the forehead; the crest knocked off. On straw. Faces +z,
## origin on the ground.
static func marble_head(kit: MeshKit) -> void:
	kit.box("steppe", Vector3(0, 0.015, 0), Vector3(0.62, 0.03, 0.5), [])  # the straw
	kit.lathe("column", PackedVector2Array([Vector2(0.075, 0.03), Vector2(0.07, 0.11)]), 8, Vector3.ZERO, 1.0, false, "column", true)  # neck, broken flat
	kit.box("column", Vector3(0, 0.25, -0.01), Vector3(0.22, 0.3, 0.23), [])  # head
	# the face: a slab carved forward of the skull, its front the marble_face picture
	kit.box("column", Vector3(0, 0.24, 0.115), Vector3(0.18, 0.26, 0.03), ["pz"])
	kit.quad("marble_face", Vector3(-0.09, 0.11, 0.1305), Vector3(0.09, 0.11, 0.1305), Vector3(0.09, 0.37, 0.1305), Vector3(-0.09, 0.37, 0.1305),
			PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))
	kit.box("column", Vector3(0, 0.215, 0.142), Vector3(0.03, 0.07, 0.024), [])  # the nose stands out of it
	kit.box("column", Vector3(0, 0.27, -0.1), Vector3(0.2, 0.22, 0.08), [])  # hair drawn back into a knot
	# the helmet, pushed up: bowl, the face-plate tipped over the brow with its
	# eye openings and nose guard, cheek pieces down at the temples
	kit.lathe("column", PackedVector2Array([Vector2(0.135, 0.37), Vector2(0.13, 0.43), Vector2(0.09, 0.48), Vector2(0.0, 0.5)]), 10,
			Vector3(0, 0, -0.01), 1.0, true, "column", false)
	kit.box("column", Vector3(0, 0.395, 0.135), Vector3(0.25, 0.06, 0.05), [])          # face-plate over the brow
	for sx: float in [-1.0, 1.0]:
		kit.box("dark", Vector3(0.055 * sx, 0.4, 0.161), Vector3(0.06, 0.025, 0.004), [])  # its eye openings
		kit.box("column", Vector3(0.12 * sx, 0.33, 0.09), Vector3(0.03, 0.1, 0.08), [])   # cheek piece
	kit.box("column", Vector3(0, 0.375, 0.163), Vector3(0.022, 0.04, 0.012), [])        # nose guard
	kit.box("column", Vector3(0, 0.505, -0.01), Vector3(0.05, 0.03, 0.12), [])          # stump of the crest


## Pyramidal clay loom weights, pierced near the top, a dozen heaped by the
## loom: some standing, some on their sides, one with a stamp.
static func loom_weights(kit: MeshKit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 12:
		var a := TAU * i / 12.0 + rng.randf_range(-0.2, 0.2)
		var r := 0.06 + 0.07 * float(i % 3)
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var lying := i % 4 == 3
		kit.xform = Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)) * (Basis(Vector3.RIGHT, PI / 2.0) if lying else Basis.IDENTITY),
				p + Vector3(0, 0.032 if lying else 0.0, 0))
		kit.frustum("clay", Vector3.ZERO, Vector2(0.064, 0.064), Vector2(0.028, 0.028), 0.1, ["bottom"])
		for sz: float in [-1.0, 1.0]:
			kit.box("dark", Vector3(0, 0.078, 0.02 * sz), Vector3(0.012, 0.012, 0.004), [])  # the hole for the string, right through
		if i == 4 or i == 9:
			# a stamp on the top: an oval seal impression, as some weights carry
			kit.lathe("dark", PackedVector2Array([Vector2(0.011, 0.1003), Vector2(0.0, 0.1006)]), 8, Vector3.ZERO, 1.0, true, "dark", false)
	kit.xform = Transform3D.IDENTITY


## A wheel-made Attic black-glazed lamp of the 4th century BCE (the kind Howland
## sorts in The Athenian Agora IV): a low round body on a ring foot, the shoulder
## curving in to a raised rim round the filling hole, a long nozzle with a
## rounded tip and the wick hole sooted, and a small lug on one side. Glazed all
## over but the underside of the foot. Nozzle along -z, origin on the ground.
static func oil_lamp(kit: MeshKit) -> void:
	kit.lathe("clay", PackedVector2Array([Vector2(0.026, 0.0), Vector2(0.028, 0.004)]), 12, Vector3.ZERO, 1.0, true, "clay", false)  # the reserved foot
	kit.lathe("dark", PackedVector2Array([Vector2(0.028, 0.004), Vector2(0.044, 0.01), Vector2(0.048, 0.02),
			Vector2(0.042, 0.03), Vector2(0.026, 0.036), Vector2(0.016, 0.037)]), 12, Vector3.ZERO, 1.0, true, "dark", false)
	kit.lathe("dark", PackedVector2Array([Vector2(0.016, 0.037), Vector2(0.017, 0.042), Vector2(0.012, 0.042)]), 12, Vector3.ZERO, 1.0, true, "dark", false)  # rim
	kit.lathe("clay", PackedVector2Array([Vector2(0.012, 0.042), Vector2(0.0, 0.032)]), 12, Vector3.ZERO, 1.0, true, "clay", false)  # the hole, clay inside
	# the nozzle: a tapering box run out along -z (frustum builds up +y, turned onto -z)
	kit.xform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0.018, -0.03))
	kit.frustum("dark", Vector3.ZERO, Vector2(0.03, 0.022), Vector2(0.022, 0.018), 0.062, [])
	kit.xform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0.018, -0.092))
	kit.lathe("dark", PackedVector2Array([Vector2(0.011, 0.0), Vector2(0.011, 0.006), Vector2(0.006, 0.01)]), 8, Vector3.ZERO, 1.0, true, "dark", true)  # its rounded tip
	kit.xform = Transform3D.IDENTITY
	kit.box("hair", Vector3(0, 0.0245, -0.097), Vector3(0.012, 0.002, 0.012), ["bottom"])  # wick hole, black with soot
	kit.box("dark", Vector3(0.05, 0.022, 0.0), Vector3(0.012, 0.01, 0.014), [])  # the side lug


## The lead stock of an anchor: a bar tapering to both ends, a slot through
## its thick middle where the wooden shank went. Along x, origin on the ground.
static func anchor_stock(kit: MeshKit) -> void:
	for sx: float in [-1.0, 1.0]:
		kit.xform = Transform3D(Basis(Vector3.FORWARD, -sx * PI / 2.0), Vector3(0.06 * sx, 0.055, 0))
		kit.frustum("lead", Vector3.ZERO, Vector2(0.11, 0.1), Vector2(0.05, 0.05), 0.5, ["bottom"])
	kit.xform = Transform3D.IDENTITY
	kit.box("lead", Vector3(0, 0.055, 0), Vector3(0.14, 0.11, 0.1), ["bottom"])
	kit.box("dark", Vector3(0, 0.111, 0), Vector3(0.07, 0.002, 0.05), ["bottom"])  # the slot for the shank


## Hekataion: Hecate in triple form, three standing maidens back to back
## around a pillar, each in a long peplos and a tall polos, holding a torch,
## on a stepped base. Marble. About 1.9 m, origin at the foot of the base.
static func hekataion(kit: MeshKit) -> void:
	kit.box("column", Vector3(0, 0.12, 0), Vector3(0.95, 0.24, 0.95), ["bottom"])
	kit.box("column", Vector3(0, 0.33, 0), Vector3(0.75, 0.18, 0.75), ["bottom"])
	kit.lathe("column", PackedVector2Array([Vector2(0.11, 0.42), Vector2(0.1, 1.75)]), 6, Vector3.ZERO, 1.0, true, "column", true)
	for i in 3:
		var ang := TAU * i / 3.0
		kit.xform = Transform3D(Basis(Vector3.UP, ang), Vector3.ZERO)
		var z := 0.2  # each maiden stands against the pillar, facing out
		# long peplos, flaring to the feet
		kit.lathe("column", PackedVector2Array([Vector2(0.17, 0.42), Vector2(0.14, 0.8), Vector2(0.11, 1.15), Vector2(0.12, 1.32)]), 6,
				Vector3(0, 0, z), 1.0, true, "column", false)
		kit.box("column", Vector3(0, 1.4, z), Vector3(0.24, 0.16, 0.14), [])  # shoulders
		kit.box("column", Vector3(0, 1.55, z + 0.01), Vector3(0.12, 0.15, 0.13), [])  # head
		kit.lathe("column", PackedVector2Array([Vector2(0.07, 1.62), Vector2(0.09, 1.76)]), 6, Vector3(0, 0, z + 0.01), 1.0, true, "column", true)  # polos
		# a torch held upright in front
		kit.box("column", Vector3(0.1, 1.22, z + 0.12), Vector3(0.06, 0.06, 0.14), [])
		kit.box("bronze", Vector3(0.1, 1.33, z + 0.17), Vector3(0.04, 0.42, 0.04), [])
		kit.box("fire", Vector3(0.1, 1.57, z + 0.17), Vector3(0.07, 0.08, 0.07), [])
	kit.xform = Transform3D.IDENTITY


## A Greek hand mirror: a disc of bronze, its face polished (still warm in the
## light) and its back turned with fine concentric rings, greened at the rim; a
## cast handle with a moulded collar, a shaft and a knob, lying flat.
static func mirror(kit: MeshKit) -> void:
	kit.lathe("bronze", PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.11, 0.004), Vector2(0.13, 0.012), Vector2(0.13, 0.02)]), 16,
			Vector3.ZERO, 1.0, true, "gold", true)
	kit.lathe("bronze", PackedVector2Array([Vector2(0.13, 0.02), Vector2(0.135, 0.026), Vector2(0.125, 0.026)]), 16)
	# the turned rings on the back (the disc lies face up: they show at the edge)
	for r: float in [0.04, 0.075, 0.105]:
		kit.lathe("bronze_old", PackedVector2Array([Vector2(r, 0.0205), Vector2(r + 0.006, 0.0215), Vector2(r + 0.012, 0.0205)]), 16)
	kit.box("bronze", Vector3(0, 0.012, 0.15), Vector3(0.05, 0.02, 0.05), [])
	kit.box("bronze_old", Vector3(0, 0.016, 0.178), Vector3(0.045, 0.028, 0.014), [])  # the collar
	kit.box("bronze", Vector3(0, 0.014, 0.205), Vector3(0.032, 0.024, 0.04), [])
	kit.box("bronze", Vector3(0, 0.012, 0.26), Vector3(0.024, 0.02, 0.08), [])
	kit.box("bronze_old", Vector3(0, 0.016, 0.31), Vector3(0.04, 0.028, 0.03), [])     # the knob


## Pane centre is the origin. Keep the cage separate from the light at the pier.
static func lantern_frame(kit: MeshKit, metal: String, width: float, height: float, hook: float) -> void:
	var y := height * 0.5
	var rib := width * 0.105
	var brim := Vector2.ONE * (width + rib * 3.0)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			kit.box(metal, Vector3(x * width, 0, z * width), Vector3(rib, height, rib), ["top", "bottom"])
	kit.frustum(metal, Vector3(0, -y - rib * 2, 0), brim * 0.66, brim, rib * 2)
	kit.box(metal, Vector3(0, y + rib * 0.5, 0), Vector3(brim.x, rib, brim.y), ["top"])
	var peak := y + rib * 3
	kit.frustum(metal, Vector3(0, y + rib, 0), brim, brim * 0.42, rib * 2, ["bottom"])
	beam_chain(kit, metal, [Vector3(-width * 0.22, peak, 0), Vector3(0, hook, 0),
			Vector3(width * 0.22, peak, 0)], rib * 0.8)


## Clay reservoir with a rolled lip and a short wick reaching the particle emitter.
static func lamp_bowl(kit: MeshKit, at: Vector3) -> void:
	kit.lathe("clay", PackedVector2Array([Vector2(0.048, 0), Vector2(0.096, 0.032),
			Vector2(0.076, 0.058), Vector2(0.084, 0.07), Vector2(0.061, 0.07)]), 8,
			at, 1.0, true, "dark", true)
	kit.box("dark", at + Vector3(0, 0.084, 0), Vector3(0.019, 0.032, 0.019), ["bottom"])


## Bronze lampstand with a clay oil lamp on top (flame at FLAME_Y["lampstand"]).
static func lampstand(kit: MeshKit) -> void:
	for i in 3:
		var ang := TAU * i / 3.0
		kit.xform = align_y(Vector3(cos(ang) * 0.22, 0, sin(ang) * 0.22), Vector3(0, 0.18, 0))
		kit.box("bronze", Vector3(0, 0.13, 0), Vector3(0.04, 0.26, 0.04), [])
	kit.xform = Transform3D.IDENTITY
	kit.lathe("bronze", PackedVector2Array([Vector2(0.055, 0.15), Vector2(0.055, 0.2),
			Vector2(0.031, 0.23), Vector2(0.025, 1.19), Vector2(0.048, 1.21),
			Vector2(0.036, 1.24), Vector2(0.115, 1.28), Vector2(0.115, 1.3)]), 6,
			Vector3.ZERO, 1.0, true, "bronze", true)
	lamp_bowl(kit, Vector3.UP * 1.3)


## Wooden post with a bronze torch cup (flame at FLAME_Y["torch_post"]).
static func torch_post(kit: MeshKit) -> void:
	kit.box("wood", Vector3(0, 0.9, 0), Vector3(0.11, 1.8, 0.11), ["bottom"])
	for y: float in [1.61, 1.765]:
		kit.box("bronze", Vector3.UP * y, Vector3(0.129, 0.035, 0.129), [])
	kit.lathe("bronze", PackedVector2Array([Vector2(0.063, 1.78), Vector2(0.12, 1.89),
			Vector2(0.135, 1.895), Vector2(0.135, 1.92), Vector2(0.104, 1.92)]), 8,
			Vector3.ZERO, 1.0, true, "dark", true)


const FLAME_Y := {"lampstand": 1.4, "torch_post": 1.96}


static var _scenes := {}


## Loads the baked GLB (imported as a scene) and assigns the project's PSX materials.
static func instance(name: String) -> Node3D:
	var ps: PackedScene = _scenes.get(name)
	if ps == null:
		ps = load("res://assets/models/%s.glb" % name)
		_scenes[name] = ps
	var node: Node3D = ps.instantiate()
	Mats.apply_to(node)
	return node


static func clear() -> void:
	_scenes.clear()
