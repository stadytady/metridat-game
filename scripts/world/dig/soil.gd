extends RefCounted
## Cut faces at decimetre resolution, finer loose soil under the brush.
## Each stroke removes a strip of columns. Only exposed faces go into the mesh.

const CELL := 0.03
const RADIUS := 14
const LAYER := 0.012
const STRATA := [Color("#8f755e"), Color("#a88163"), Color("#dfba8a"),
		Color("#c59468"), Color("#d9b685"), Color("#91674f")]


static func height(x: int, z: int, stroke: int, total: int) -> int:
	var distance := Vector2(x, z).length()
	var noise := posmod(hash(Vector2i(x, z)), 7)
	if distance > RADIUS - noise * 0.4 + sin(x * 0.43) + cos(z * 0.67):
		return 0
	# A broken lip stays around the cleared disc and handle.
	if distance > 10.5 + noise * 0.25:
		return 1 + noise % 2 if noise < 4 else 0
	var edge := lerpf(-3.5, 6.0, float(stroke) / total)
	if x + 0.38 * z < edge + (noise - 3) * 0.35 or stroke >= total:
		return 0
	return 2 + noise % 2 + int(distance < 7)


static func patch(stroke: int, total: int) -> ArrayMesh:
	var kit := MeshKit.new()
	for x in range(-RADIUS, RADIUS + 1):
		for z in range(-RADIUS, RADIUS + 1):
			var h := height(x, z, stroke, total)
			if h == 0:
				continue
			var skip := ["bottom"]
			for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if height(x + dir.x, z + dir.y, stroke, total) >= h:
					if dir.x != 0:
						skip.append("nx" if dir.x < 0 else "px")
					else:
						skip.append("nz" if dir.y < 0 else "pz")
			var shade := 0.88 + posmod(hash(Vector2i(x, z)), 9) * 0.027
			kit.color = Color(shade, shade, shade)
			kit.box("dig_loose", Vector3(x * CELL, h * LAYER / 2, z * CELL), Vector3(CELL, h * LAYER, CELL), skip)
	return kit.commit()


## Continuous deposits across the corners, with a thin band of stone inclusions.
static func section(half: float, depth: float) -> ArrayMesh:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5721
	var cols := roundi(half * 20)
	var rows := roundi(depth * 10)
	var width := half * 2 / cols
	var rise := depth / rows
	for side in 4:
		kit.xform = Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3.ZERO)
		for x in cols:
			var phase := TAU * (side * cols + x) / (4 * cols)
			var shift := 0.75 * sin(phase * 3) + 0.45 * cos(phase * 7)
			for y in rows:
				var level := y + shift + rng.randf_range(-0.25, 0.25)
				var band := 0
				for boundary: float in [1.4, 3.7, 4.7, 7.3, 9.0]:
					if level >= boundary:
						band += 1
				var tint: Color = STRATA[band]
				kit.color = Color(tint * rng.randf_range(1.05, 1.18), 1.0)
				var relief := rng.randi_range(1, 4) * 0.012 + (0.024 if band == 2 else 0.0)
				var at := Vector3((x + 0.5) * width - half, (y + 0.5) * rise - depth, -half)
				kit.box("dig_cut", at + Vector3.BACK * relief / 2, Vector3(width, rise, relief), ["nz"])
				if rng.randf() < (0.23 if band == 2 else 0.026):
					kit.color = Color("#c7a682")
					kit.box("plaster", at + Vector3.BACK * relief, Vector3(0.065, 0.035, 0.025), [])
	return kit.commit()
