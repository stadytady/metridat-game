extends Node3D
## Scene root of the slice. Child nodes build themselves; this only places the
## player and exposes named viewpoints for tests and screenshots.

@onready var player: CharacterBody3D = $Player


const ZONE := preload("res://scripts/world/zone.gd")
var _reduced := false
var _small: Array[MeshInstance3D] = []
var _lights: Array[Light3D] = []
var _plumes: Array[GPUParticles3D] = []
var _sun: DirectionalLight3D
var _sun_range := 0.0


func _ready() -> void:
	player.global_position = Topo.spawn_point()
	player.rotation.y = deg_to_rad(-90.0)  # face east, towards the strait
	player._ready()
	player.look_at_point(Vector3(20, 6, 0))
	_zone("LOC_HILL", Topo.HILL_CENTER, Topo.HILL_HALF, Topo.HILL_PLATFORM_TOP)
	_zone("LOC_STREET", Vector2(-35, 0.5), Vector2(28, 4), 16.0, 30.0)
	_zone("LOC_AGORA", Topo.AGORA_CENTER, Topo.AGORA_HALF - Vector2(1, 1), Topo.AGORA_H)
	_zone("LOC_SANCTUARY", Topo.SANCT_CENTER, Topo.SANCT_HALF, Topo.SANCT_H)
	_zone("LOC_SHORE", Vector2(64, 0), Vector2(6, 75), 1.0, 12.0)
	_zone("LOC_KURGAN", Topo.KURGAN_CENTER, Topo.KURGAN_PAD, Topo.KURGAN_H, 14.0)
	_tune()
	var life := preload("res://scripts/world/ambient_life.gd").new()
	life.name = "AmbientLife"
	add_child(life)
	Game.settings_changed.connect(_apply_graphics)
	_apply_graphics()


## Small things are not drawn past SMALL_RANGE (a hen, a jar, a find at 200 m is
## a pixel in the haze); lamps and fires stop lighting past LIGHT_FADE (their
## flames still glow, only the light on the walls round them goes). Things that
## glow are left alone: the town's lamps at night are the view from the hill.
## Runs once the districts are built (their _ready come before the world's).
const SMALL_RANGE := 80.0
const SMALL_SIZE := 1.6
const LIGHT_FADE := 70.0
const GLOWS := ["flame", "fire", "window_glow", "wisp", "lamp_glow", "glow", "marker", "void"]


func _tune() -> void:
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.visibility_range_end > 0.0:
			continue
		if not mi.is_in_group("small_props") and (mi.get_aabb().size.length() > SMALL_SIZE or _glows(mi)):
			continue
		mi.visibility_range_end = SMALL_RANGE
		mi.visibility_range_end_margin = 4.0
		_small.append(mi)
	for l: Light3D in find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D:
			if l.name == &"Sun":
				_sun = l
				_sun_range = l.directional_shadow_max_distance
			continue
		_lights.append(l)
		l.distance_fade_enabled = true
		l.distance_fade_begin = LIGHT_FADE
		l.distance_fade_length = 20.0
		l.distance_fade_shadow = 40.0
	for p: GPUParticles3D in find_children("*", "GPUParticles3D", true, false):
		if p.has_meta(&"kind") and p.visibility_range_end == 0.0:
			_plumes.append(p)


func _apply_graphics() -> void:
	if Game.low_graphics == _reduced:
		return
	_reduced = Game.low_graphics
	for mi in _small:
		if is_instance_valid(mi):
			mi.visibility_range_end = 48.0 if _reduced else SMALL_RANGE
	for light in _lights:
		if is_instance_valid(light):
			light.distance_fade_begin = 38.0 if _reduced else LIGHT_FADE
			light.distance_fade_shadow = 26.0 if _reduced else 40.0
	if is_instance_valid(_sun):
		_sun.directional_shadow_max_distance = 70.0 if _reduced else _sun_range
	# Only rooftop smoke. Weather controls density and the day controls emission.
	for plume in _plumes:
		if is_instance_valid(plume):
			plume.visibility_range_end = 80.0 if _reduced else 0.0
			plume.fixed_fps = 10 if _reduced else 15


## No shadow from anything under `n`: grass, flowers, a sheet lying on the ground,
## rock the sun never reaches. Their shadows are specks (or nothing at all) and
## the shadow pass draws every one of their triangles again. Returns `n`.
static func shadowless(n: Node) -> Node:
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


static func _glows(mi: MeshInstance3D) -> bool:
	var mats: Array[Material] = [mi.material_override]
	for s in mi.mesh.get_surface_count():
		mats.append(mi.get_active_material(s))
	for m: Material in mats:
		if m == null:
			continue
		var n := m.resource_name
		for g: String in GLOWS:
			if n.contains(g):
				return true
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			var p := (m as ShaderMaterial).shader.resource_path
			if p.contains("lamp") or p.contains("haze") or p.contains("unlit"):
				return true
	return false


func _zone(title: String, c: Vector2, half: Vector2, y: float, h: float = 6.0) -> void:
	var a := Area3D.new()
	a.set_script(ZONE)
	a.title = title
	a.name = "Zone_" + title
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(half.x * 2, h, half.y * 2)
	cs.shape = sh
	a.position = Vector3(c.x, y + h / 2.0 - 1.0, c.y)
	a.add_child(cs)
	add_child(a)


## name -> [eye position, look-at point]
static func viewpoints() -> Dictionary:
	var sp := Topo.spawn_point()
	var roof: Vector3 = load("res://scripts/world/backdrop.gd").wall_towers()[2]  # north wall, x = -30
	return {
		"hill": [sp + Vector3(0, 1.6, 0), Vector3(20, 6, 0)],
		"hill_wide": [sp + Vector3(-2, 2.5, 6), Vector3(60, -6, -10)],
		"street": [Vector3(-44, Topo.street_height(-44) + 1.6, Topo.street_z(-44)), Vector3(-10, 8, 0)],
		"street_trades": [Vector3(-38.5, Topo.street_height(-38.5) + 1.6, Topo.street_z(-38.5)), Vector3(-46.0, Topo.street_height(-46.0) + 1.0, Topo.street_z(-46.0) - 1.4)],
		"barber": [Vector3(-46.9, Topo.street_height(-46.9) + 1.7, Topo.street_z(-46.9) - 1.0), Vector3(-49.6, Topo.terrain(-49.6, -4.9) + 1.0, -4.9)],
		"herm": [Vector3(-46.4, Topo.street_height(-46.4) + 1.5, 0.9), Vector3(-44.6, Topo.terrain(-44.6, 3.5) + 0.5, 3.5)],
		"hoop": [Vector3(-48.4, Topo.terrain(-48.4, -3.2) + 1.3, -3.2), Vector3(-45.4, Topo.terrain(-45.4, -5.6) + 0.5, -5.6)],
		"street_cobbler": [Vector3(-31.0, Topo.street_height(-31.0) + 1.7, Topo.street_z(-31.0) - 0.6), Vector3(-24.5, Topo.street_height(-24.5) + 0.8, Topo.street_z(-24.5) + 0.6)],
		"street_up": [Vector3(-12, Topo.street_height(-12) + 1.6, Topo.street_z(-12)), Vector3(-60, 22, 0)],
		"agora": [Vector3(11, Topo.AGORA_H + 1.6, 6), Vector3(30, 6, -8)],
		"agora_front": [Vector3(28, Topo.AGORA_H + 1.7, 8.7), Vector3(22, Topo.AGORA_H + 2.5, -6)],
		"agora_east": [Vector3(34, Topo.AGORA_H + 1.6, -2), Vector3(26, Topo.AGORA_H + 3, -7)],
		"agora_market": [Vector3(14, Topo.AGORA_H + 1.6, -3), Vector3(23, Topo.AGORA_H + 1, 7)],
		"market_stall": [Vector3(16.9, Topo.AGORA_H + 1.55, 2.45), Vector3(20, Topo.AGORA_H + 1.65, 6.5)],
		"knucklebones": [Vector3(27.6, Topo.AGORA_H + 1.7, 1.6), Vector3(26.0, Topo.AGORA_H + 0.35, -0.8)],
		"workshop": [Vector3(14.6, Topo.AGORA_H + 1.6, 5.6), Vector3(13.0, Topo.AGORA_H + 0.7, 9.4)],
		"potter_close": [Vector3(14.55, Topo.AGORA_H + 1.12, 7.15), Vector3(13.35, Topo.AGORA_H + 0.72, 9.05)],
		"fishing": [Vector3(61.5, Topo.terrain(61.5, 13.2) + 1.6, 13.2), Vector3(67.5, 1.2, 15.2)],
		"theatre": [Vector3(-85.0, Topo.HILL_PLATFORM_TOP + 1.6, 3.0), Vector3(-93.0, Topo.HILL_PLATFORM_TOP + 0.4, -0.5)],
		"masks": [Vector3(-86.9, Topo.HILL_PLATFORM_TOP + 1.3, 2.2), Vector3(-88.6, Topo.HILL_PLATFORM_TOP + 1.05, 3.9)],
		"park": [Vector3(-77.0, Topo.terrain(-77.0, 19.0) + 1.7, 19.0), Vector3(-98.4, Topo.terrain(-98.4, 19.0) + 1.6, 19.0)],
		"park_goddess": [Vector3(-93.5, Topo.terrain(-93.5, 19.0) + 1.6, 19.0), Vector3(-98.4, Topo.terrain(-98.4, 19.0) + 2.3, 19.0)],
		"park_south": [Vector3(-85.0, Topo.terrain(-85.0, -34.0) + 3.5, -34.0), Vector3(-85.0, Topo.terrain(-85.0, -19.0) + 0.5, -14.0)],
		# the back lanes: the corner where the -28 terrace meets the 37 lane, with
		# the herm that marks it; look along the street, not into a wall
		"side_street": [Vector3(-26.65, Topo.terrain(-26.65, 32.6) + 1.7, 32.6), Vector3(-26.65, Topo.terrain(-26.65, 38.6) + 1.0, 38.6)],
		"house_lane": [Vector3(26.0, Topo.AGORA_H + 1.6, 5.0), Vector3(26.0, Topo.AGORA_H + 1.4, 18.0)],
		"house_yard": [Vector3(25.6, Topo.HOUSE_H + 1.6, 16.0), Vector3(29.4, Topo.HOUSE_H + 0.5, 19.0)],
		"house_room": [Vector3(25.6, Topo.HOUSE_H + 1.6, 22.9), Vector3(20.6, Topo.HOUSE_H + 0.4, 25.4)],
		"house_loom": [Vector3(27.0, Topo.HOUSE_H + 1.6, 22.8), Vector3(29.2, Topo.HOUSE_H + 1.1, 26.2)],
		"pier_side": [Vector3(71.4, 2.65, 1.2), Vector3(77.0, 1.9, Topo.PIER_Z)],
		"ship_bow": [Vector3(98, 3, -20), Vector3(84, 3, -11)],
		"ship_deck": [Vector3(77, 4, -11.8), Vector3(84, 1.5, -10.9)],
		"ship_sail": [Vector3(274, 4, -68), Vector3(260, 4.8, -70)],
		"pier_cargo": [Vector3(73.6, Topo.PIER_H + 1.48, -6.4), Vector3(76.4, Topo.PIER_H + 0.1, -5.0)],
		"pier": [Vector3(Topo.pier_x0() - 2.0, Topo.terrain(Topo.pier_x0() - 2.0, Topo.PIER_Z + 3.0) + 1.6, Topo.PIER_Z + 3.0),
			Vector3(Topo.pier_x1() - 5.0, 1.6, Topo.PIER_Z - 2.0)],
		"skipper": [Vector3(Topo.pier_x1() - 8.5, Topo.PIER_H + 1.6, Topo.PIER_Z + 0.6), Vector3(Topo.pier_x1() - 5.4, Topo.PIER_H + 1.1, Topo.PIER_Z - 0.5)],
		"actor": [Vector3(-88.4, Topo.HILL_PLATFORM_TOP + 1.6, -0.8), Vector3(-90.6, Topo.HILL_PLATFORM_TOP + 1.2, 0.3)],
		"chickens": [Vector3(12.2, Topo.AGORA_H + 1.3, 3.2), Vector3(15.4, Topo.AGORA_H + 0.2, 5.8)],
		"sacred_way": [Vector3(29.0, Topo.AGORA_H + 1.6, 3.5), Vector3(35.5, 7.2, -12.0)],
		"dream": [Vector3(0, 61.6, 2601), Vector3(0, 61.2, 2620)],
		"prologue": [Prologue.arrival_point() + Vector3(0, 1.6, 0), load("res://scripts/world/harbour.gd").skipper_pos() + Vector3(0, 1.45, 0)],
		"dream_mound": [Vector3(1.0, 61.7, 2668), Vector3(0, 61.5, 2680)],
		"dream_stair": [preload("res://scripts/world/dream.gd").ORIGIN + Vector3(0, 1.6, preload("res://scripts/world/dream.gd").DOOR_Z + 0.3), preload("res://scripts/world/dream.gd").ORIGIN + Vector3(0, -preload("res://scripts/world/dream.gd").DEPTH + 0.8, preload("res://scripts/world/dream.gd").stair_end())],
		"dream_tomb": [preload("res://scripts/world/dream.gd").ORIGIN + preload("res://scripts/world/dream.gd").chamber_center() + Vector3(-0.9, 1.6, -1.7), preload("res://scripts/world/dream.gd").ORIGIN + preload("res://scripts/world/dream.gd").chamber_center() + Vector3(0, 0.6, 0.9)],
		# the night watch on the town wall: the north wall from the park's edge, and a
		# sentry on his roof (tools/shots.sh DIR --only=watch,watch_roof --time=1)
		"altar": [Vector3(-86.4, Topo.HILL_PLATFORM_TOP + 1.6, -1.6), Vector3(-83.6, Topo.HILL_PLATFORM_TOP + 0.9, -6.0)],
		"scythian": [Vector3(30.4, Topo.AGORA_H + 1.6, 5.4), Vector3(32.8, Topo.AGORA_H + 0.9, 8.4)],
		"steppe_riders": [Vector3(-97.5, Topo.HILL_PLATFORM_TOP + 1.6, 0.0), Vector3(-120.0, Topo.terrain(-120.0, 3.0) + 1.2, 3.0)],
		"symposium": [Vector3(-33.0, Topo.street_height(-33.0) + 1.6, Topo.street_z(-33.0) - 0.8), (TownDay.house_front(TownDay.SYMPOSIUM_X)[0] as Vector3) + Vector3(0, 1.2, 0)],
		"donkeys": [Vector3(-47.0, Topo.street_height(-47.0) + 1.6, Topo.street_z(-47.0) - 1.4), Vector3(-53.0, Topo.street_height(-53.0) + 1.0, Topo.street_z(-53.0) + 0.7)],
		# the Royal Kurgan on the steppe: from the slope below the park, at the
		# mouth of the dromos, inside the chamber under the dome, and the quarry
		"kurgan": [Vector3(-121.0, Topo.terrain(-121.0, 52.0) + 1.7, 52.0), Vector3(Topo.KURGAN_CENTER.x + 12.0, Topo.KURGAN_H + 3.5, Topo.KURGAN_CENTER.y)],
		"kurgan_mouth": [Vector3(Topo.KURGAN_CENTER.x + 19.5, Topo.KURGAN_H + 1.6, Topo.KURGAN_CENTER.y + 0.4), Vector3(Topo.KURGAN_CENTER.x + 12.0, Topo.KURGAN_H + 2.6, Topo.KURGAN_CENTER.y)],
		"kurgan_dromos": [Vector3(Topo.KURGAN_CENTER.x + 9.5, Topo.KURGAN_H + 1.6, Topo.KURGAN_CENTER.y + 0.3), Vector3(Topo.KURGAN_CENTER.x, Topo.KURGAN_H + 1.3, Topo.KURGAN_CENTER.y)],
		"kurgan_dome": [Vector3(Topo.KURGAN_CENTER.x + 1.0, Topo.KURGAN_H + 1.5, Topo.KURGAN_CENTER.y + 1.4), Vector3(Topo.KURGAN_CENTER.x, Topo.KURGAN_H + 8.0, Topo.KURGAN_CENTER.y)],
		"quarry": [Vector3(-128.0, Topo.terrain(-128.0, 62.5) + 1.7, 62.5), Vector3(-121.0, Topo.terrain(-121.0, 60.0) + 1.0, 60.0)],
		# the sage's cave by the quarry: the way in, down the steps, the old man by his lamp
		"sage_mouth": [Vector3(-125.0, Topo.terrain(-125.0, 67.0) + 1.7, 67.0), SageCave.mouth() + Vector3(0, 1.1, 0)],
		"sage_steps": [Vector3(-116.3, SageCave.mouth_floor() + 1.6, SageCave.MOUTH_Z), Vector3(-108.0, SageCave.chamber_floor() + 1.0, SageCave.MOUTH_Z)],
		"sage": [Vector3(SageCave.LISTEN.x - 0.6, SageCave.chamber_floor() + 1.6, SageCave.LISTEN.y - 0.4), SageCave.sage_pos() + Vector3(0, 0.9, 0)],
		"strait": [Vector3(Topo.pier_x1() - 1.0, 3.2, Topo.PIER_Z + 1.0), Vector3(102.0, 0.3, 22.0)],
		"stoa_shade": [Vector3(18.2, Topo.AGORA_H + 1.6, 0.0), Vector3(18.2, Topo.AGORA_H + 0.6, -4.8)],
		"saltery": [Vector3(63.0, Topo.terrain(63.0, 22.2) + 1.7, 22.2), Vector3(60.2, Topo.terrain(60.2, 24.6) - 0.2, 24.6)],
		"watch": [Vector3(-80.0, Topo.terrain(-80.0, 40.0) + 1.6, 40.0), Vector3(-72.2, Topo.terrain(-80.0, 40.0) + 1.0, 69.0)],
		"watch_roof": [roof + Vector3(2.6, 1.6, -2.4), roof + Vector3(0, 1.2, 1.9)],
		# the coin striker's room by the mule's pen: in at the door, and from the street
		"mint": [Mint.frame() * Vector3(1.2, 2.3, -0.9), Mint.frame() * Vector3(-0.5, 1.2, -3.3)],
		"mint_street": [Vector3(-3.5, Topo.street_height(-3.5) + 1.6, -1.2), Vector3(1.5, Topo.street_height(1.5) + 1.8, 7.5)],
		"sanctuary": [Vector3(40, Topo.SANCT_H + 1.6, -22), Vector3(50, 10, -31)],
		"surf": [Vector3(Topo.waterline_x(12) - 4.0, Topo.terrain(Topo.waterline_x(12) - 4.0, 12) + 1.6, 12),
				Vector3(Topo.waterline_x(12) + 40.0, 0.0, -18)],
		"shore": [Vector3(54, Topo.terrain(54, 18) + 1.6, 18), Vector3(400, 2, 60)],
		"grain_quay": [Vector3(60.2, Topo.terrain(60.2, -5.6) + 1.9, -5.6), Vector3(64.0, Topo.terrain(64.0, -9.0) + 0.3, -9.2)],
		"arrival_in": [Vector3(66.5, Topo.terrain(66.5, -1.0) + 1.6, -1.0), Vector3(105.0, 2.5, -1.0)],
		"arrival_lines": [Vector3(80.0, Topo.PIER_H + 1.6, -5.6), Vector3(88.0, 2.0, -2.2)],
		"arrival_moored": [Vector3(70.0, Topo.PIER_H + 1.7, -6.0), Vector3(84.0, 2.6, -4.0)],
		"grain_pier": [Vector3(66.8, Topo.PIER_H + 1.6, -5.1), Vector3(72.0, Topo.PIER_H + 0.4, -6.9)],
		"theatre_seats": [Vector3(-97.0, Topo.HILL_PLATFORM_TOP + 2.2, 0.6), Vector3(-89.0, Topo.HILL_PLATFORM_TOP + 0.8, 0.0)],
	}
