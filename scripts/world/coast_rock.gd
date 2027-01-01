class_name CoastRock
extends RefCounted

const MAT := "coastal_rock"
const SIDES := 8


## Keep the twelve draws of the old blob so all later shore sites stay put.
static func build(kit: MeshKit, center: Vector3, size: Vector3, rng: RandomNumberGenerator, perch := false) -> void:
	var turn := rng.randf() * TAU
	var slope := rng.randf_range(0.08, 0.26)
	var crown := rng.randf_range(0.38, 0.76)
	var shoulder := rng.randf_range(0.32, 0.62)
	if perch:
		slope = 0.0
		crown = 0.82
	var rings: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in SIDES:
		var angle := turn + TAU * i / SIDES
		var reach := rng.randf_range(0.8, 1.08)
		var lean := slope * cos(angle - turn)
		var ray := Vector3(cos(angle), 0, sin(angle)) * reach
		rings[0].append(center + size * (ray * 0.91 + Vector3.DOWN))
		rings[1].append(center + size * (ray + Vector3.UP * (0.06 + lean)))
		rings[2].append(center + size * (ray * (0.58 + 0.36 * reach) + Vector3.UP * (shoulder + lean)))
		rings[3].append(center + size * (ray * crown + Vector3.UP * (1.0 - slope + lean)))
	var tint := kit.color
	var u := turn
	for i in SIDES:
		var j := (i + 1) % SIDES
		var v := u + rings[1][i].distance_to(rings[1][j])
		for layer in 3:
			var a := rings[layer][i]
			var b := rings[layer + 1][i]
			var c := rings[layer + 1][j]
			var d := rings[layer][j]
			var k: float = [0.67, 0.89, 1.03][layer]
			kit.color = tint * Color(k, k, k)
			kit.quad(MAT, a, b, c, d, PackedVector2Array([
				Vector2(u, -a.y), Vector2(u, -b.y), Vector2(v, -c.y), Vector2(v, -d.y)]))
		u = v
		kit.color = tint
		var peak := center + Vector3.UP * size.y
		var p := rings[3][j]
		var q := rings[3][i]
		kit.tri(MAT, peak, p, q, Vector2(peak.x, peak.z), Vector2(p.x, p.z), Vector2(q.x, q.z))
