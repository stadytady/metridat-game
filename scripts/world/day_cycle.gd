class_name DayCycle
extends RefCounted
## The hour as one number: 0 = late afternoon (where the game starts),
## ~0.5 sunset, 1 = night. Pure keyframe interpolation, so the look of any
## moment is testable without a renderer.

## t, sun elevation (deg), sun colour, sun energy, ambient colour, ambient
## energy, fog colour, sky weights (day, dusk, night), light tint for unlit
## surfaces (sea, far shore), moon energy, fog begin and end (m), how much
## the fog hides the sky (0..1).
## Past night (t > 1) lies the dream: thick dark fog close around (still
## night, not grey day), a bright moon.
## The excavation precedes the city's afternoon. City progress still starts at zero.
const FIELD_MORNING := -0.5
const KEYS := [
	[FIELD_MORNING, 38.0, Color("#ffe4bb"), 1.65, Color("#a5bdd6"), 0.88, Color("#c4dcec"), Vector3(1, 0, 0), Color.WHITE, 0.0, 30.0, 560.0, 0.0],
	[0.00, 20.0, Color("#ffbd7a"), 1.9, Color("#8d8078"), 0.70, Color("#d9a774"), Vector3(1, 0, 0), Color(1, 1, 1), 0.0, 30.0, 560.0, 0.0],
	[0.45, 8.0, Color("#ff9a5a"), 1.5, Color("#7a6268"), 0.62, Color("#c98a62"), Vector3(0.3, 0.7, 0), Color(0.9, 0.8, 0.75), 0.0, 30.0, 560.0, 0.0],
	[0.70, 0.5, Color("#ff6a3a"), 0.6, Color("#4e4a62"), 0.52, Color("#7a5a5e"), Vector3(0, 0.75, 0.25), Color(0.6, 0.55, 0.6), 0.1, 30.0, 560.0, 0.0],
	[0.85, -6.0, Color("#000000"), 0.0, Color("#2c3450"), 0.45, Color("#2c3348"), Vector3(0, 0.2, 0.8), Color(0.35, 0.38, 0.5), 0.25, 30.0, 560.0, 0.0],
	[1.00, -12.0, Color("#000000"), 0.0, Color("#1f2740"), 0.42, Color("#1c2336"), Vector3(0, 0, 1), Color(0.28, 0.32, 0.45), 0.35, 30.0, 560.0, 0.0],
	[1.25, -12.0, Color("#000000"), 0.0, Color("#232c44"), 0.4, Color("#1e2638"), Vector3(0, 0, 1), Color(0.3, 0.34, 0.48), 0.75, 1.5, 24.0, 0.85],
]


## The hour of the dream (see the last key).
const DREAM := 1.25
## The prologue's hour: dusk the day before, the sun just down, lamps coming on.
const PROLOGUE := 0.82
## The town's own lights (door lamps, braziers, lit windows, the pier's lantern)
## come on from this hour: with seventeen finds, at the twelfth (12/17 = 0.71),
## when it is already getting dark; not at the eleventh (0.647). Ships keep their own.
## The dusk is a fraction of the evening, not a counter, so a find can be added
## without moving it to a different part of the evening; the test reads it back.
const LAMPS_ON := 0.65
const LAMPS_ON_AT_FIND := 13


static func sample(t: float) -> Dictionary:
	t = clampf(t, FIELD_MORNING, DREAM)
	var i := 0
	while i < KEYS.size() - 2 and t > KEYS[i + 1][0]:
		i += 1
	var a: Array = KEYS[i]
	var b: Array = KEYS[i + 1]
	var k := smoothstep(0.0, 1.0, (t - a[0]) / (b[0] - a[0]))
	return {
		"sun_elevation": lerpf(a[1], b[1], k),
		"sun_color": (a[2] as Color).lerp(b[2], k),
		"sun_energy": lerpf(a[3], b[3], k),
		"ambient_color": (a[4] as Color).lerp(b[4], k),
		"ambient_energy": lerpf(a[5], b[5], k),
		"fog_color": (a[6] as Color).lerp(b[6], k),
		"sky_weights": (a[7] as Vector3).lerp(b[7], k),
		"light_tint": (a[8] as Color).lerp(b[8], k),
		"moon_energy": lerpf(a[9], b[9], k),
		"fog_begin": lerpf(a[10], b[10], k),
		"fog_end": lerpf(a[11], b[11], k),
		"fog_sky": lerpf(a[12], b[12], k),
	}


## Evening follows the player: each find moves the sun lower, the last one
## brings the night.
static func target_for(found: int, total: int) -> float:
	if total <= 0:
		return 0.0
	return clampf(float(found) / float(total), 0.0, 1.0)
