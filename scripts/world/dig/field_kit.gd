extends RefCounted
## Local origins sit on the ground. Small fittings share the parent's mesh.
const WHEEL := 0.21
const SIDES := [-1.0, 1.0]
const BRUSH_SLOT := Transform3D(Basis(Vector3.RIGHT, -0.38), Vector3(0, 0.2, -0.23)) * Transform3D(Basis.IDENTITY, Vector3(0.055, 0.16, 0.05))


static func soft_brush() -> Node3D:
	var k := MeshKit.new()
	k.box("wood", Vector3.ZERO, Vector3(0.032, 0.19, 0.03), [])
	k.box("lead", Vector3(0, 0.11, 0), Vector3(0.084, 0.05, 0.032), [])
	k.box("basket", Vector3(0, 0.169, 0), Vector3(0.089, 0.068, 0.03), [])
	return k.build("SoftBrush")


static func pick() -> Node3D:
	var k := MeshKit.new()
	k.box("wood", Vector3.ZERO, Vector3(0.034, 0.54, 0.034), [])
	k.box("belt", Vector3(0, -0.16, 0), Vector3(0.039, 0.19, 0.039), [])
	k.box("lead", Vector3(0, 0.22, 0), Vector3(0.096, 0.058, 0.06), [])
	for side: float in SIDES:
		k.xform = Transform3D(Basis(Vector3.BACK, -side * 1.82), Vector3(side * 0.04, 0.22, 0))
		k.frustum("lead", Vector3.ZERO, Vector2(0.05, 0.05), Vector2(0.009, 0.01 if side < 0 else 0.085), 0.16)
	return k.build("Pick")


static func barrow(k: MeshKit) -> void:
	var base := k.xform
	var hub := Vector3(0.55, WHEEL, 0)
	k.xform = base * Transform3D(Basis(Vector3.RIGHT, PI / 2), hub)
	k.lathe("dark", [Vector2(0.123, -0.052), Vector2(0.18, -0.052), Vector2(WHEEL, -0.032),
			Vector2(WHEEL, 0.032), Vector2(0.18, 0.052), Vector2(0.123, 0.052)], 20, Vector3.ZERO, 1, true, "lead", true)
	k.lathe("awning_red", [Vector2(0.124, -0.058), Vector2(0.124, 0.058)], 20, Vector3.ZERO, 1, true, "", true)
	k.lathe("lead", [Vector2(0.048, -0.085), Vector2(0.048, 0.085)], 10, Vector3.ZERO, 1, true, "", true)
	k.lathe("dark", [Vector2(0.024, -0.15), Vector2(0.024, 0.15)], 8, Vector3.ZERO, 1, true, "", true)
	for i in 16:
		k.xform = base * Transform3D(Basis(Vector3.BACK, TAU * i / 16), hub)
		k.box("dark", Vector3(0, WHEEL - 0.005, 0), Vector3(0.035, 0.01, 0.087), [])
		if i % 2 == 0:
			for side: float in SIDES:
				k.box("lead", Vector3(0, 0.084, side * 0.06), Vector3(0.018, 0.018, 0.012), [])
	k.xform = base
	for s: float in SIDES:
		var rail := Vector3(-0.54, 0.44, s * 0.24)
		var grip := Vector3(-1.04, 0.57, s * 0.285)
		Props.beam_chain(k, "awning_red", [hub + Vector3.BACK * s * 0.105, Vector3(0.22, 0.38, s * 0.19),
				rail, grip], 0.048)
		Props.beam_chain(k, "dark", [grip, Vector3(-0.82, 0.513, s * 0.265)], 0.061)
		Props.beam_chain(k, "awning_red", [rail, Vector3(-0.48, 0.02, s * 0.26),
				Vector3(-0.31, 0.02, s * 0.26), Vector3(-0.07, 0.42, s * 0.22)], 0.04)
		Props.beam_chain(k, "lead", [Vector3(0.55, 0.21, s * 0.105), Vector3(0.55, 0.71, s * 0.24)], 0.024)
		for x: float in [-0.32, -0.1, 0.12]:
			Props.beam_chain(k, "lead", [Vector3(x, 0.46, 0.253 * s), Vector3(x, 0.69, 0.353 * s)], 0.022)
			k.box("dark", Vector3(x, 0.49, 0.276 * s), Vector3(0.024, 0.024, 0.018), [])
	k.box("lead", Vector3(-0.43, 0.17, 0), Vector3(0.03, 0.035, 0.5), [])
	# Folded galvanised tray, flared at the tipping end.
	var rim := [Vector3(-0.52, 0.73, 0.37), Vector3(0.3, 0.73, 0.37), Vector3(0.63, 0.78, 0.26),
			Vector3(0.63, 0.78, -0.26), Vector3(0.3, 0.73, -0.37), Vector3(-0.52, 0.73, -0.37)]
	var foot := [Vector3(-0.4, 0.43, 0.24), Vector3(0.15, 0.43, 0.24), Vector3(0.27, 0.43, 0.18),
			Vector3(0.27, 0.43, -0.18), Vector3(0.15, 0.43, -0.24), Vector3(-0.4, 0.43, -0.24)]
	for i in rim.size():
		var j := (i + 1) % rim.size()
		k.quad("lead", foot[i], foot[j], rim[j], rim[i])
		k.quad("lead", rim[i], rim[j], foot[j], foot[i])
		k.tri("lead", Vector3(0, 0.43, 0), foot[j], foot[i], Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN)
		k.color = Color(1.35, 1.35, 1.35)
		Props.beam_chain(k, "lead", [rim[i], rim[j]], 0.025)
		k.color = Color.WHITE
	k.frustum("dig_loose", Vector3(-0.065, 0.44, 0), Vector2(0.61, 0.38), Vector2(0.82, 0.61), 0.22)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5722
	for i in 45:
		var x := rng.randf_range(-0.38, 0.26)
		var z := rng.randf_range(-0.22, 0.22)
		var h := 0.045 + 0.14 * maxf(0, 1 - Vector2(x, z).length() * 2.8)
		k.color = Color("#e0caba") if i % 4 else Color.WHITE
		k.frustum("dig_loose", Vector3(x, 0.65, z), Vector2(0.16, 0.15), Vector2(0.07, 0.06), h)
	k.color = Color.WHITE
	k.add_collider(Vector3(-0.14, 0.37, 0), Vector3(1.59, 0.74, 0.66))


static func pail(k: MeshKit, full: bool) -> void:
	k.lathe("dark", [Vector2(0.122, 0), Vector2(0.159, 0.28), Vector2(0.17, 0.29),
			Vector2(0.17, 0.305), Vector2(0.15, 0.305), Vector2(0.114, 0.016), Vector2(0, 0.016)], 14, Vector3.ZERO, 1, false)
	var arc := []
	for i in 11:
		arc.append(Vector3(0.165 * cos(i * PI / 10), 0.245 + 0.19 * sin(i * PI / 10), 0))
	Props.beam_chain(k, "lead", arc, 0.012)
	k.box("wood", Vector3(0, 0.43, 0), Vector3(0.12, 0.024, 0.026), [])
	if full:
		k.lathe("dig_loose", [Vector2(0.15, 0.25), Vector2(0.06, 0.295)], 12, Vector3.ZERO, 1, true, "", true)


static func sieve(k: MeshKit) -> void:
	for s: float in SIDES:
		for t: float in SIDES:
			Props.beam_chain(k, "wood", [Vector3(0.47 * s, 0.02, 0.36 * t),
					Vector3(0.42 * s, 0.8, -0.265 * t)], 0.05)
		k.box("wood", Vector3(0, 0.84, 0.31 * s), Vector3(1.17, 0.16, 0.046), [])
		k.box("wood", Vector3(0.56 * s, 0.84, 0), Vector3(0.045, 0.16, 0.58), [])
		k.box("wood", Vector3(0, 0.25, 0.16 * s), Vector3(0.94, 0.044, 0.04), [])
		for t: float in SIDES:
			k.box("lead", Vector3(0.52 * t, 0.84, 0.337 * s), Vector3(0.074, 0.16, 0.012), [])
	for i in range(-13, 14):
		k.box("lead", Vector3(i * 0.04, 0.795, 0), Vector3(0.007, 0.008, 0.59))
	for i in range(-7, 8):
		k.box("lead", Vector3(0, 0.8, i * 0.04), Vector3(1.09, 0.007, 0.007))
	for i in 19:
		k.frustum("clay" if i % 4 == 0 else "dig_loose", Vector3(0.27 * sin(i * 1.7), 0.804, 0.15 * cos(i * 2.7)),
				Vector2(0.082, 0.075), Vector2(0.056, 0.034), 0.025 + 0.01 * (i % 3))
	k.add_collider(Vector3(0, 0.45, 0), Vector3(1.13, 0.9, 0.61))


static func level(k: MeshKit) -> void:
	for i in 3:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3)
		var toe := dir * 0.64 + Vector3.UP * 0.015
		var top := dir * 0.085 + Vector3.UP * 1.37
		Props.beam_chain(k, "lead", [toe, top], 0.035)
		for s: float in SIDES:
			var off := dir.cross(Vector3.UP) * s * 0.031
			Props.beam_chain(k, "chiton_ochre", [toe.lerp(top, 0.33) + off, top + off], 0.03)
		k.box("dark", toe.lerp(top, 0.33), Vector3(0.092, 0.06, 0.092), [])
	k.lathe("lead", [Vector2(0.15, 1.35), Vector2(0.14, 1.41), Vector2(0.07, 1.45)], 10, Vector3.ZERO, 1, true, "", true)
	k.box("chiton_ochre", Vector3(0, 1.53, 0), Vector3(0.27, 0.16, 0.16), [])
	k.box("dark", Vector3(0.14, 1.53, 0), Vector3(0.12, 0.12, 0.12), [])
	k.box("dark", Vector3(-0.17, 1.53, 0), Vector3(0.08, 0.07, 0.07), [])
	k.box("lead", Vector3(0, 1.53, 0.09), Vector3(0.065, 0.065, 0.04), [])
	k.add_collider(Vector3(0, 0.7, 0), Vector3(0.48, 1.4, 0.48))


static func case_with_tools(k: MeshKit) -> void:
	k.box("wood", Vector3(0, 0.03, 0), Vector3(0.83, 0.06, 0.46))
	for s: float in SIDES:
		k.box("wood", Vector3(0, 0.1, s * 0.23), Vector3(0.86, 0.2, 0.03), [])
		k.box("wood", Vector3(s * 0.415, 0.1, 0), Vector3(0.03, 0.2, 0.46), [])
		k.box("lead", Vector3(s * 0.29, 0.17, 0.25), Vector3(0.05, 0.08, 0.015), [])
		k.box("wood", Vector3(s * 0.13, 0.12, 0), Vector3(0.018, 0.12, 0.45), [])
	var base := k.xform
	k.xform = base * Transform3D(Basis(Vector3.RIGHT, -0.38), Vector3(0, 0.2, -0.23))
	k.box("wood", Vector3(0, 0.225, 0), Vector3(0.86, 0.45, 0.035), [])
	k.box("awning_blue", Vector3(0, 0.22, 0.02), Vector3(0.79, 0.38, 0.012), [])
	for i in 3:
		var x := -0.29 + i * 0.115
		k.box("wood", Vector3(x, 0.162, 0.05), Vector3(0.026, 0.19, 0.027), [])
		k.box("lead", Vector3(x, 0.27, 0.05), Vector3(0.036 + i * 0.012, 0.05, 0.032), [])
		k.box("basket", Vector3(x, 0.328, 0.05), Vector3(0.039 + i * 0.012, 0.067, 0.027), [])
	k.box("belt", Vector3(-0.115, 0.17, 0.071), Vector3(0.5, 0.044, 0.015), [])
	k.box("wood", Vector3(0.26, 0.135, 0.05), Vector3(0.04, 0.14, 0.04), [])
	k.frustum("lead", Vector3(0.26, 0.205, 0.05), Vector2(0.14, 0.02), Vector2(0.01, 0.02), 0.19)
	k.xform = base
	for i in 3:
		k.box("fleece", Vector3(-0.27, 0.085 + i * 0.047, i * 0.028), Vector3(0.2, 0.044, 0.28), [])
	for i in 5:
		k.lathe("basket", [Vector2(0.094, 0), Vector2(0.094, 0.026)], 12, Vector3(0, 0.06 + i * 0.028, 0), 1, true, "", true)
	for i in 2:
		k.lathe("chiton_ochre", [Vector2(0.073, 0), Vector2(0.073, 0.13)], 12,
				Vector3(0.26, 0.06, 0.1 - i * 0.2), 1, true, "dark", true)
	k.add_collider(Vector3(0, 0.1, 0), Vector3(0.85, 0.2, 0.48))
