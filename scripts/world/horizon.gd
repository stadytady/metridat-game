class_name Horizon
extends Node3D
## The far view west from the hill: the steppe of the peninsula does not end in
## a flat line but rolls away in low ridges, one behind another, each paler and
## bluer in the haze than the one before it (aerial perspective), with barrows
## standing on the near crests. All past the fog's end, drawn like the shore
## across the strait (psx_haze: unlit, blended towards the fog colour by hand),
## so it follows the hour and the weather with everything else.

## Ridge bands: [distance from the hill (m), height of the crest at its lowest
## and how much more it rises, haze (0 land colour, 1 fog colour), land colour].
## Further bands stand higher, so each shows over the one before it.
const LAYERS := [
	[700.0, 16.0, 26.0, 0.22, Color("#544c3a")],
	[1050.0, 36.0, 40.0, 0.34, Color("#4f4c3c")],
	[1500.0, 62.0, 58.0, 0.46, Color("#4b4c46")],
	[2150.0, 98.0, 82.0, 0.58, Color("#4a4e52")],
]
## The arc they span, either side of due west (deg), and the step along it.
const ARC := 82.0
const STEP := 2.0
## Barrows on the crests: [band, bearing (deg from west, + north), half width
## (deg), height (m)].
const BARROWS := [
	[0, -34.0, 1.4, 7.0], [0, -9.0, 1.1, 5.0], [0, 22.0, 1.6, 8.0], [0, 51.0, 1.2, 5.5],
	[1, -58.0, 1.0, 7.0], [1, 4.0, 1.3, 9.0], [1, 37.0, 0.9, 6.0],
]
## The foot of every band: under the far terrain, so no gap shows below it.
const FOOT := -4.0


static func _noise(seed: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.045
	n.fractal_octaves = 2
	return n


## The crest of band `layer`: points from the south end of the arc to the north
## (bearing -ARC to +ARC), each at the top of the ridge.
static func crest(layer: int) -> PackedVector3Array:
	var l: Array = LAYERS[layer]
	var n := _noise(7300 + layer)
	var out := PackedVector3Array()
	var b := -ARC
	while b <= ARC + 0.01:
		var r: float = l[0] * (1.0 + 0.06 * n.get_noise_1d(b * 3.0 + 50.0))
		var u := 0.5 + 0.5 * n.get_noise_1d(b)
		var h: float = l[1] + l[2] * pow(u, 1.3)
		for k: Array in BARROWS:
			if int(k[0]) == layer:
				var d := (b - float(k[1])) / float(k[2])
				if absf(d) < 1.0:
					h += float(k[3]) * sqrt(1.0 - d * d)
		var a := deg_to_rad(b)
		out.append(Vector3(Topo.HILL_CENTER.x - cos(a) * r, h, Topo.HILL_CENTER.y + sin(a) * r))
		b += STEP
	return out


func _ready() -> void:
	for i in LAYERS.size():
		add_child(_band(i))


func _band(i: int) -> MeshInstance3D:
	var kit := MeshKit.new()
	kit.max_edge = INF  # past the fog, affine warp is invisible
	var c := crest(i)
	for j in c.size() - 1:
		var a := c[j]
		var b := c[j + 1]
		# facing the hill: counter-clockwise as seen from it (b lies to the left)
		kit.quad("distant_land", Vector3(b.x, FOOT, b.z), Vector3(a.x, FOOT, a.z), a, b)
	var mesh := kit.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/psx_haze.gdshader")
	mat.set_shader_parameter("land_color", LAYERS[i][4])
	mat.set_shader_parameter("haze", LAYERS[i][3])
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Ridge%d" % i
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
