class_name Plumage
extends RefCounted
## A single feather surface per moving part, including markings and bill.

const INK := Color("181929")
const GOLD := Color("ffb237")
const SLATE := Color("40576c")
const TEAL := Color("327974")
const CREAM := Color("fff3db")
const RED := Color("ef3926")


## Ellipsoid with local semi-axes, or a tapered shaft between two points.
static func oval(k: MeshKit, tint: Color, at: Vector3, radii: Vector3, pitch := 0.0) -> void:
	var xf := k.xform
	k.xform = xf * Transform3D(Basis(Vector3.RIGHT, pitch) * Basis.from_scale(radii), at)
	k.color = tint.srgb_to_linear()
	k.lathe("hen_white", PackedVector2Array([Vector2(0, -1), Vector2(0.82, -0.58), Vector2(1, 0),
		Vector2(0.82, 0.58), Vector2(0, 1)]), 8)
	k.xform = xf


static func shaft(k: MeshKit, tint: Color, a: Vector3, b: Vector3, base: float, tip: float, flat := 1.0) -> void:
	var xf := k.xform
	var axis := b - a
	var frame := Basis(Quaternion(Vector3.UP, axis.normalized()))
	k.xform = xf * Transform3D(frame * Basis.from_scale(Vector3(1, 1, flat)), a)
	k.color = tint.srgb_to_linear()
	k.lathe("hen_white", PackedVector2Array([Vector2(base, 0), Vector2(tip, axis.length())]), 6,
		Vector3.ZERO, 1, true, "hen_white", true)
	k.xform = xf


static func eyes(k: MeshKit, head: Vector3, width: float, iris: Color) -> void:
	for s: float in [-1, 1]:
		var p := head + Vector3(width * 0.91 * s, width * 0.13, -width * 0.34)
		oval(k, iris, p, Vector3(0.11, 0.23, 0.23) * width)
		oval(k, INK, p + Vector3.RIGHT * s * width * 0.08, Vector3(0.08, 0.15, 0.15) * width)


static func foot(k: MeshKit, tint: Color, ankle: Vector3, webbed: bool) -> void:
	var heel := Vector3(ankle.x, 0.009, ankle.z)
	shaft(k, tint, ankle, heel, 0.013, 0.009)
	for i in range(-1, 2):
		var toe := Vector3(i * 0.034, -0.003, -0.078 + 0.019 * absf(i))
		shaft(k, tint, heel, heel + toe, 0.009, 0.004)
	if webbed:
		oval(k, tint, heel + Vector3(0, 0, -0.044), Vector3(0.032, 0.006, 0.029))
