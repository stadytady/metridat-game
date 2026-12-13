extends RefCounted
## Tent space: the open gable faces +X. Keep the centre clear for the dawn camera.
const SIDES := [-1.0, 1.0]


static func chair(k: MeshKit, p: Vector3) -> void:
	for side: float in SIDES:
		var hip := p + Vector3(side * 0.223, 0, 0)
		for end: float in SIDES:
			var foot := hip + Vector3(side * end * 0.014, 0.018, end * 0.232)
			var rail := hip + Vector3(side * end * 0.014, 0.45, -end * 0.196)
			Props.beam_chain(k, "lead", [foot, rail], 0.026)
			k.box("dark", foot, Vector3(0.041, 0.036, 0.055), [])
		k.box("belt", hip + Vector3(0, 0.252, 0), Vector3(0.074, 0.043, 0.043), [])
		Props.beam_chain(k, "lead", [hip + Vector3(0, 0.42, 0.17), hip + Vector3(0, 0.89, 0.26)], 0.027)
		k.box("lead", p + Vector3(0, 0.45, side * 0.196), Vector3(0.464, 0.025, 0.025), [])
	var base := k.xform
	for side: float in SIDES:
		k.xform = base * Transform3D(Basis(Vector3.RIGHT, -side * 0.12), p + Vector3(0, 0.442, side * 0.1))
		k.box("awning_blue", Vector3.ZERO, Vector3(0.413, 0.018, 0.205), [])
	k.xform = base * Transform3D(Basis(Vector3.RIGHT, 0.19), p + Vector3(0, 0.78, 0.24))
	k.box("awning_blue", Vector3.ZERO, Vector3(0.478, 0.215, 0.034), [])
	for side: float in SIDES:
		k.box("belt", Vector3(0, side * 0.1, 0), Vector3(0.48, 0.017, 0.038), [])
	k.xform = base


static func frame(k: MeshKit, half: Vector3, cloth: String) -> void:
	var l := half.x
	var h := half.y
	var w := half.z
	k.box("wood", Vector3(0, h - 0.035, 0), Vector3(2 * l + 0.19, 0.05, 0.05), [])
	for s: float in SIDES:
		k.box("belt", Vector3(0, 0.035, s * (w - 0.02)), Vector3(2 * l, 0.07, 0.048), [])
		for end: float in SIDES:
			var foot := Vector3(end * l, 0, s * (w - 0.055))
			var peak := Vector3(end * l, h - 0.025, 0)
			Props.beam_chain(k, "wood", [foot, peak], 0.038)
			for t: float in [0.09, 0.56, 0.92]:
				Props.beam_chain(k, "belt", [foot.lerp(peak, t), foot.lerp(peak, t + 0.044)], 0.055)
			var stake := Vector3(end * (l + 0.48), 0.04, s * (w + 0.68))
			k.box("lead", stake, Vector3(0.026, 0.2, 0.026), [])
			Props.beam_chain(k, "fleece", [foot.lerp(peak, 0.56), stake], 0.012)
		# Two pleats, gathered at a webbing strap halfway up the opening.
		var knot := Vector3(l + 0.063, h * 0.39, s * w * 0.59)
		var top := Vector3(l + 0.025, h, 0)
		var hem := Vector3(l + 0.12, 0.02, w * s)
		for i in 4:
			var a := i / 4.0
			var b := (i + 1) / 4.0
			var points: Array[Vector3] = []
			for u: float in [a, b]:
				var fold := 0.042 * (int(u * 4) % 2)
				points.append(hem + Vector3(fold, 0, -s * u * 0.36))
				points.append(knot + Vector3(fold, 0, -s * u * 0.105))
				points.append(top + Vector3(fold, -u * 0.28, 0))
			k.color = Color.WHITE if i % 2 else Color("#abb8c0")
			for j in 2:
				k.quad(cloth, points[j], points[j+3], points[j+4], points[j+1])
				k.quad(cloth, points[j+1], points[j+4], points[j+3], points[j])
		k.color = Color.WHITE
		k.box("basket", knot + Vector3(0.02, 0, -s * 0.046), Vector3(0.115, 0.055, 0.16), [])
		Props.beam_chain(k, "fleece", [knot, Vector3(l+0.07, h-0.18, 0)], 0.012)


static func bedding(k: MeshKit) -> void:
	var base := k.xform
	k.box("chiton_dark", Vector3(-0.1, 0.058, 0.18), Vector3(2.07, 0.068, 0.74))
	k.frustum("fleece", Vector3(-0.81, 0.096, 0.18), Vector2(0.45, 0.63), Vector2(0.35, 0.56), 0.13)
	# Quilted baffles, with a folded lining and a zip along the side.
	for i in 10:
		var width := 0.69 - maxf(0, i - 5) * 0.047
		var p := Vector3(-0.58 + i * 0.147, 0.091, 0.18)
		k.color = Color("#ffcaa8") if i % 2 else Color.WHITE
		k.frustum("chiton_red", p, Vector2(0.15, width), Vector2(0.121, width - 0.09), 0.085 + 0.015 * sin(i))
		k.box("belt", p + Vector3(0, 0.04, -width * 0.5 + 0.016), Vector3(0.149, 0.017, 0.02), [])
	k.color = Color.WHITE
	k.frustum("fleece", Vector3(-0.5, 0.17, 0.18), Vector2(0.24, 0.66), Vector2(0.18, 0.61), 0.041)
	k.xform = base * Transform3D(Basis(Vector3.UP, -0.22), Vector3(0.5, 0.025, -0.39))
	k.box("belt", Vector3(0, 0.017, 0), Vector3(0.25, 0.032, 0.33), [])
	k.box("fleece", Vector3(0, 0.041, 0), Vector3(0.23, 0.02, 0.31), [])
	k.box("chiton_ochre", Vector3(0, 0.059, 0), Vector3(0.18, 0.014, 0.013), [])
	k.xform = base
	pack(k, Vector3(-0.49, 0.025, -0.37))
	mug(k, Vector3(0.82, 0.025, -0.35))
	for s: float in SIDES:
		var boot := Vector3(1.04, 0.022, -0.52 + s * 0.079)
		k.box("dark", boot + Vector3.UP * 0.019, Vector3(0.274, 0.038, 0.124), [])
		k.frustum("belt", boot + Vector3.UP * 0.037, Vector2(0.26, 0.12), Vector2(0.215, 0.11), 0.073)
		k.lathe("belt", [Vector2(0.068, 0.088), Vector2(0.061, 0.194)], 8,
				boot + Vector3.LEFT * 0.067, 1, true, "dark", true)
		for i in 3:
			k.box("basket", boot + Vector3(i*0.026, 0.112, 0), Vector3(0.011, 0.008, 0.087), [])


static func pack(k: MeshKit, p: Vector3) -> void:
	k.frustum("chiton_dark", p, Vector2(0.31, 0.39), Vector2(0.25, 0.33), 0.43)
	k.box("chiton_ochre", p + Vector3(0.14, 0.17, 0), Vector3(0.116, 0.25, 0.31), [])
	k.box("chiton_blue", p + Vector3(0.012, 0.43, 0), Vector3(0.32, 0.11, 0.37), [])
	for s: float in SIDES:
		k.box("belt", p + Vector3(0.203, 0.18, s*0.095), Vector3(0.015, 0.25, 0.029), [])
		k.box("lead", p + Vector3(0.214, 0.21, s*0.095), Vector3(0.014, 0.04, 0.041), [])
		k.box("belt", p + Vector3(0, 0.49, s*0.095), Vector3(0.31, 0.016, 0.032), [])


static func mug(k: MeshKit, p: Vector3) -> void:
	k.lathe("fleece", [Vector2(0.053, 0), Vector2(0.057, 0.099)], 12, p, 1, true, "dark", true)
	k.lathe("awning_blue", [Vector2(0.06, 0.093), Vector2(0.06, 0.102)], 12, p, 1, true, "dark", true)
	Props.beam_chain(k, "fleece", [p + Vector3(0,0.08,0.05), p + Vector3(0,0.08,0.1),
			p + Vector3(0,0.02,0.1), p + Vector3(0,0.02,0.05)], 0.013)


static func chest(k: MeshKit, p: Vector3) -> void:
	for i in 4:
		k.box("wood", p + Vector3.UP * (0.052 + i*0.104), Vector3(0.56, 0.101, 0.75), [])
	k.box("wood", p + Vector3.UP * 0.435, Vector3(0.59, 0.04, 0.78), [])
	for s: float in SIDES:
		k.box("belt", p + Vector3(0, 0.456, 0.264*s), Vector3(0.59, 0.012, 0.04), [])
		for t: float in SIDES:
			k.box("belt", p + Vector3(t*0.284, 0.21, s*0.264), Vector3(0.019, 0.42, 0.045), [])
			k.box("lead", p + Vector3(t*0.298, 0.37, s*0.264), Vector3(0.016, 0.085, 0.057), [])
	k.add_collider(p + Vector3.UP * 0.227, Vector3(0.56, 0.454, 0.75))


static func supplies(k: MeshKit) -> void:
	chest(k, Vector3(-0.78, 0.024, 0))
	chest(k, Vector3(-0.18, 0.024, 0.16))
	pack(k, Vector3(0.53, 0.024, -0.38))
	var base := k.xform
	for i in 3:
		k.xform = base * Transform3D(Basis(Vector3.BACK, -PI/2), Vector3(0.3, 0.14 + 0.18 * (i / 2), 0.14 + 0.23 * (i % 2) + 0.11 * (i / 2)))
		k.lathe("chiton_blue" if i else "chiton_ochre", [Vector2(0.115, 0), Vector2(0.115, 0.71)], 12, Vector3.ZERO, 1, true, "basket", true)
		for t: float in [0.13, 0.56]:
			k.lathe("belt", [Vector2(0.12, t), Vector2(0.12, t+0.04)], 12)
	k.xform = base


static func tea(k: MeshKit) -> void:
	chest(k, Vector3.ZERO)
	mug(k, Vector3(0.13, 0.46, 0.12))
	mug(k, Vector3(-0.09, 0.46, 0.12))
	var p := Vector3(0, 0.46, -0.105)
	k.lathe("lead", [Vector2(0.12, 0), Vector2(0.144, 0.045), Vector2(0.13, 0.155),
			Vector2(0.087, 0.196), Vector2(0.09, 0.205), Vector2(0.03, 0.225)], 14, p, 1, true, "dark", true)
	k.box("dark", p + Vector3.UP*0.24, Vector3(0.05, 0.03, 0.05), [])
	Props.beam_chain(k, "lead", [p + Vector3(0, 0.08,-0.1), p + Vector3(0,0.12,-0.19),
			p + Vector3(0,0.21,-0.23)], 0.048)
	var arc := []
	for i in 11:
		arc.append(p + Vector3(0.145*cos(i*PI/10), 0.14 + 0.2*sin(i*PI/10), 0))
	Props.beam_chain(k, "dark", arc, 0.018)


static func water(k: MeshKit) -> void:
	for i in 2:
		var p := Vector3(0, 0, 0.36*i)
		k.frustum("chiton_ochre" if i else "chiton_blue", p, Vector2(0.38,0.22), Vector2(0.36,0.22), 0.42)
		Props.beam_chain(k, "dark", [p+Vector3(-0.14,0.42,0), p+Vector3(-0.11,0.49,0),
				p+Vector3(0.02,0.49,0), p+Vector3(0.045,0.42,0)], 0.035)
		k.lathe("dark", [Vector2(0.045,0.42), Vector2(0.045,0.464)], 8, p+Vector3.RIGHT*0.13, 1, true, "", true)
		for s: float in SIDES:
			Props.beam_chain(k, "belt", [p+Vector3(-0.14,0.21+s*0.14,0.11), p+Vector3(0.14,0.21-s*0.14,0.11)], 0.013)
	k.add_collider(Vector3(0,0.21,0.18), Vector3(0.38,0.42,0.58))
