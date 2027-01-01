extends District
## Small agora: paved square, stoa with six Doric columns along the north,
## a merchant stall, benches, a statue base and stacked architectural pieces.

const COL_H := 3.6
## The cloth between two columns: how far it stops short of each shaft, how far
## it hangs, and how far in front of the colonnade its top edge is tied.
## The potter's boy's errand: a knucklebone left on the stoa's step after a game.
const LOST_ASTRAGAL := Vector2(14.5, -4.85)
const STOA_STEP := 0.32
const BANNER_INSET := 0.35
const BANNER_DROP := 1.25
const BANNER_OUT := 0.42
## Braziers at the corners and lamps by the columns light with the town's lamps.
const DUSK := DayCycle.LAMPS_ON

## Cloth and flies move on their own clock; everything here is stepped to 15 fps.
var _sway: Array[Node3D] = []
var _flies_nodes: Array[MeshInstance3D] = []
var _fly_centre := Vector3.ZERO
var _t := 0.0
var _night_fires: Array[CornerFire] = []
var _night_on := false
var _atm: Node
## The cloth between the columns, on its own copy of the banner material so the
## storm can blow it harder; and the cover thrown over the stall's goods in rain.
var _banner_mat: ShaderMaterial
var _stall_cover: Node3D
var _wares: Array[Node3D] = []
var _screen: Node3D
var _steam_source: GPUParticles3D
var _storm := -1.0


func _ready() -> void:
	_atm = get_parent().get_node_or_null("Atmosphere")
	var c := Topo.AGORA_CENTER
	var h := Topo.AGORA_HALF
	var y := Topo.AGORA_H
	var kit := MeshKit.new()
	Arch.platform(kit, c, h, y, District.min_terrain(c, h) - 1.0)
	# stoa on the north edge, open to the south
	var stoa_xf := Arch.frame(Vector3(c.x, y, -5.0), Vector3.RIGHT)
	var cols := Arch.stoa(kit, stoa_xf, 20.0, 5.5, 6, COL_H)
	var trim := MeshKit.new()
	_stoa_paint(trim, stoa_xf, cols)
	# parapet on the east edge, where the square stands above the slope
	kit.solid_box("limestone", Vector3(c.x + h.x - 0.3, y + 0.45, 3.0), Vector3(0.5, 0.9, h.y * 2 - 6.0), ["bottom"])
	# south parapet, with a gap where the footpath leaves for the courtyard house
	var gap0 := Topo.LANE[0].x - Topo.LANE_HALF - 0.2
	var gap1 := Topo.LANE[0].x + Topo.LANE_HALF + 0.2
	for seg: Vector2 in [Vector2(c.x - 3.0, gap0), Vector2(gap1, c.x + 13.0)]:
		kit.solid_box("limestone", Vector3((seg.x + seg.y) / 2.0, y + 0.45, c.y + h.y - 0.3), Vector3(seg.y - seg.x, 0.9, 0.5), ["bottom"])
	for gx: float in [gap0 - 0.25, gap1 + 0.25]:
		kit.solid_box("limestone", Vector3(gx, y + 0.65, c.y + h.y - 0.3), Vector3(0.6, 1.3, 0.6), ["bottom"])  # gate posts
	# stall on the south side, facing the stoa, under red and cream cloth
	var stall_pos := Vector3(c.x - 2.0, y, 6.5)
	_market_trim(trim, stall_pos)
	var details := MeshInstance3D.new()
	details.name = "AgoraDetails"
	details.mesh = trim.commit()
	details.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(details)
	var stall_frame := Arch.frame(stall_pos, Vector3.LEFT)
	Arch.stall(kit, stall_frame)
	var canopy := Arch.market_canopy()
	canopy.transform = stall_frame
	add_child(canopy)
	for b: Array in [[Vector3(c.x - h.x + 0.6, y, -6.0), Vector3.BACK, 3.0], [Vector3(c.x - h.x + 0.6, y, 5.5), Vector3.BACK, 2.5],
			[Vector3(c.x + 6.0, y, -2.0), Vector3.RIGHT, 2.8]]:
		Arch.bench(kit, Arch.frame(b[0], b[1]), b[2])
	# statue base (the bronze is gone) and architectural pieces
	kit.solid_box("limestone", Vector3(c.x + 1.0, y + 0.6, 0.5), Vector3(1.4, 1.2, 1.4), ["bottom"])
	kit.box("limestone", Vector3(c.x + 1.0, y + 1.27, 0.5), Vector3(1.6, 0.14, 1.6), ["bottom"])
	var plinth := Vector3(c.x + 1.0, y, 0.5)
	kit.box("limestone", plinth + Vector3.UP * 0.09, Vector3(1.7, 0.18, 1.7))
	kit.box("limestone", plinth + Vector3.UP * 0.23, Vector3(1.53, 0.1, 1.53))
	kit.box("limestone", plinth + Vector3.UP * 1.15, Vector3(1.49, 0.11, 1.49), [])
	for dx: float in [-0.24, 0.24]:
		kit.box("bronze", plinth + Vector3(dx, 1.36, dx * 0.55), Vector3(0.13, 0.04, 0.25))
	Arch.drum(kit, Arch.frame(Vector3(c.x + 8.5, y, 7.5), Vector3(1, 0, 0.3)), 0.3, 1.0)
	Arch.drum(kit, Arch.frame(Vector3(c.x + 9.8, y, 6.2), Vector3(0.2, 0, 1)), 0.3, 0.8)
	for i in 3:
		# east side: the south-west corner belongs to the potter's workshop
		kit.solid_box("limestone", Vector3(c.x + 11.6, y + 0.25 + i * 0.5, 9.0 - i * 0.1), Vector3(1.2 - i * 0.2, 0.5, 0.8), ["bottom"])
	_forecourt(kit)
	add_child(kit.build("Agora"))
	for p: Vector3 in cols:
		var wp := stoa_xf * p
		place("column_doric", wp, 0.0, Vector3.ONE, 0.3, COL_H)
	# capital set on the ground among the pieces
	place("column_doric", Vector3(c.x + 7.2, y - 3.2, 8.3), 15.0, Vector3.ONE)
	_stall_goods(stall_pos)
	_ribbons(cols, stoa_xf)
	_night_fires_at(c, h, y, cols, stoa_xf)
	_steam_pot(stall_pos + Vector3(1.3, 0, 0.7))
	_flies(stall_pos + Vector3(0, 1.5, 0))
	spawn_inspectable("inscription_stele", Vector3(c.x, y, -2.6), 0.0)
	spawn_inspectable("coin_stater", stall_pos + Vector3(0.4, 0.89, -0.1), 180.0)
	spawn_inspectable("grain_pithos", Vector3(c.x + 2.3, y, 7.6), 200.0)
	spawn_quest_item("astragal", Vector3(LOST_ASTRAGAL.x, y + STOA_STEP, LOST_ASTRAGAL.y), 15.0)


## Painted timber and plaster share the shadows of the structure underneath.
static func _stoa_paint(kit: MeshKit, xf: Transform3D, cols: Array[Vector3]) -> void:
	kit.xform = xf
	var top := cols[0].y + COL_H
	var span := cols[1].x - cols[0].x
	kit.box("clay", Vector3(0, top + 0.49, 0.35), Vector3(20.24, 0.07, 0.09), [])
	for i in cols.size() * 2 - 1:
		var x := cols[0].x + i * span * 0.5
		for j in range(-1, 2):
			kit.box("chiton_blue", Vector3(x + j * 0.118, top + 0.69, 0.35), Vector3(0.095, 0.33, 0.06), [])
		kit.box("limestone", Vector3(x, top + 0.42, 0.385), Vector3(0.43, 0.085, 0.105), [])
	# A dado and narrow ochre line break up the plaster in the shade.
	kit.box("clay", Vector3(0, 0.84, -4.89), Vector3(18.8, 1.04, 0.04))
	kit.box("limestone", Vector3(0, 0.46, -4.85), Vector3(18.8, 0.28, 0.14))
	kit.box("clay", Vector3(0, 1.47, -4.89), Vector3(18.8, 0.055, 0.04))
	var beam_y := top + 1.64
	kit.box("wood", Vector3(0, beam_y, -4.78), Vector3(18.8, 0.22, 0.25), [])
	for i in range(1, cols.size() - 1):
		var x := cols[i].x
		var cap := beam_y - 0.11
		kit.box("limestone", Vector3(x, (cap + STOA_STEP) * 0.5, -4.8), Vector3(0.32, cap - STOA_STEP, 0.23))
		kit.box("limestone", Vector3(x, cap - 0.09, -4.77), Vector3(0.52, 0.18, 0.29), [])
	kit.xform = Transform3D.IDENTITY


static func _market_trim(kit: MeshKit, p: Vector3) -> void:
	kit.xform = Arch.frame(p, Vector3.LEFT)
	for z: float in [0.75, -0.95]:
		var h := 2.3 + (1.05 - z) * 0.5 / 2.2
		kit.box("wood", Vector3(0, h - 0.07, z), Vector3(3.42, 0.115, 0.12), [])
		for s: float in [-1.0, 1.0]:
			kit.box("basket", Vector3(s * 1.5, h - 0.17, z), Vector3(0.16, 0.11, 0.16), [])
			Props.beam_chain(kit, "wood", [Vector3(s * 1.5, h - 0.53, z), Vector3(s * 1.05, h - 0.08, z)], 0.08)
	# Leave the coin and its interaction ray clear on the other half.
	kit.box("awning_red", Vector3(0.66, 0.899, 0), Vector3(1.05, 0.015, 1.04))
	kit.box("awning_red", Vector3(0.66, 0.68, 0.514), Vector3(1.05, 0.44, 0.02), [])
	for h: float in [0.51, 0.57]:
		kit.box("awning_cream", Vector3(0.66, h, 0.53), Vector3(1.05, 0.026, 0.01))
	kit.xform = Transform3D.IDENTITY


## The forecourt before the agora (Topo.FORECOURTS): paving at the street's
## height in one-metre strips along x (the street falls 0.4 m over the six), a
## kerb down to the earth on the open sides, a collider a little wider than the
## stone so its edge is no trap. The street's own band is left to the street:
## two pavements at one height would flicker.
func _forecourt(kit: MeshKit) -> void:
	var band := Topo.STREET_HALF
	for r: Rect2 in Topo.FORECOURTS:
		# the part of the rect off the street, north or south of it
		var z0 := r.position.y
		var z1 := r.end.y
		if z0 < 0.0 and z1 > -band:
			z1 = -band
		if z0 < band and z1 > 0.0:
			z0 = band
		var x := r.position.x
		while x < r.end.x - 0.001:
			var x1 := minf(x + 1.0, r.end.x)
			var h0 := Topo.forecourt_height(x)
			var h1 := Topo.forecourt_height(x1)
			kit.quad("paving", Vector3(x, h0, z1), Vector3(x1, h1, z1), Vector3(x1, h1, z0), Vector3(x, h0, z0))
			var hm := (h0 + h1) / 2.0
			kit.add_collider(Vector3((x + x1) / 2.0, hm - 0.15, (z0 + z1) / 2.0), Vector3(x1 - x, 0.3, z1 - z0 + 0.6))
			# kerbs where the stone meets the earth: the far edge, and the west end
			var far := z0 if z0 < 0.0 else z1
			var drop := 0.45
			# counter-clockwise from outside: north faces -z, south faces +z
			if z0 < 0.0:
				kit.quad("limestone", Vector3(x, h0, far), Vector3(x1, h1, far), Vector3(x1, h1 - drop, far), Vector3(x, h0 - drop, far))
			else:
				kit.quad("limestone", Vector3(x1, h1, far), Vector3(x, h0, far), Vector3(x, h0 - drop, far), Vector3(x1, h1 - drop, far))
			x = x1
		var w := r.position.x
		var hw := Topo.forecourt_height(w)
		kit.quad("limestone", Vector3(w, hw, z1), Vector3(w, hw, z0), Vector3(w, hw - 0.45, z0), Vector3(w, hw - 0.45, z1))  # faces -x
		kit.add_collider(Vector3(w - 0.3, hw - 0.15, (z0 + z1) / 2.0), Vector3(0.6, 0.3, z1 - z0))
	# a stone bench under the stoa's west end
	var by := Topo.forecourt_height(6.0)
	Arch.bench(kit, Arch.frame(Vector3(6.0, by, -9.6), Vector3.BACK), 2.6)
	kit.xform = Transform3D.IDENTITY


## Ribbons off the column capitals and a cloth hung between two of them: the
## square is never quite still, even when nobody is walking across it.
func _ribbons(cols: Array, xf: Transform3D) -> void:
	var palette := ["ribbon", "awning_blue", "awning_cream"]
	for i in cols.size():
		var p: Vector3 = xf * (cols[i] as Vector3)
		for k in 2:
			var pivot := Node3D.new()
			# clear of the shaft: the column is a 0.3 m radius of stone
			pivot.position = p + Vector3(0, COL_H - 0.15, 0.40 + k * 0.10)
			var kit := MeshKit.new()
			kit.box(palette[(i + k) % palette.size()], Vector3(0, -0.45, 0), Vector3(0.07, 0.90, 0.02), [])
			pivot.add_child(kit.build("Ribbon"))
			add_child(pivot)
			_sway.append(pivot)
	for i in cols.size() - 1:
		var b := banner(xf * (cols[i] as Vector3), xf * (cols[i + 1] as Vector3))
		b.scale.y = [0.84, 0.54, 1.0, 0.54, 0.84][i]
		_hang(b)
	var y := Topo.AGORA_H
	# Short valances on the shed beam leave the entrance and shelves clear.
	for i in 3:
		var cloth := banner(Vector3.ZERO, Vector3(2.1, 0, 0))
		cloth.position = Vector3(11.35 + i * 2.1, y + 2.45, 7.09)
		cloth.rotation.y = PI
		cloth.scale = Vector3(1.38, 0.34 if i == 1 else 0.47, 0.55)
		_hang(cloth)


func _hang(cloth: MeshInstance3D) -> void:
	if _banner_mat == null:
		_banner_mat = (cloth.mesh.surface_get_material(0) as ShaderMaterial).duplicate()
	cloth.material_override = _banner_mat
	cloth.get_node("Pole").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cloth)


## The cloth between two columns: tied along its top edge, just in front of the
## shafts, and left to the wind below. It no longer swings as a stiff board on a
## pivot (its corners went into the columns); the psx_banner material moves the
## hem, so the mesh is cut fine enough to bend. UV x runs along the top, y from
## the tied edge (0) to the hem (1), on both faces alike.
static func banner(a: Vector3, b: Vector3) -> MeshInstance3D:
	var mid := (a + b) / 2.0
	var half := a.distance_to(b) / 2.0 - BANNER_INSET
	var kit := MeshKit.new()
	kit.max_edge = 0.3
	var front := PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	var back := PackedVector2Array([Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)])
	kit.quad("banner_red", Vector3(-half, -BANNER_DROP, 0), Vector3(half, -BANNER_DROP, 0), Vector3(half, 0, 0), Vector3(-half, 0, 0), front)
	kit.quad("banner_red", Vector3(half, -BANNER_DROP, 0), Vector3(-half, -BANNER_DROP, 0), Vector3(-half, 0, 0), Vector3(half, 0, 0), back)
	var mi := MeshInstance3D.new()
	mi.name = "Cloth"
	mi.mesh = kit.commit()
	mi.position = Vector3(mid.x, mid.y + COL_H - 0.15, mid.z + BANNER_OUT)
	# the hem blows out by up to swell + ripple: let it, without culling it away
	mi.extra_cull_margin = 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the pole it is tied to, from shaft to shaft (a column is 0.3 m of stone)
	var pole := MeshKit.new()
	var reach := a.distance_to(b) / 2.0 - 0.28
	pole.box("wood", Vector3(0, 0.025, 0), Vector3(reach * 2.0, 0.05, 0.05), [])
	var pm := MeshInstance3D.new()
	pm.name = "Pole"
	pm.mesh = pole.commit()
	mi.add_child(pm)
	return mi


## The hem's offset out of the cloth's plane (metres, along its local z) at a
## point (uv) and time; the psx_banner shader computes the same.
static func banner_offset(uv: Vector2, t: float, swell := 0.32, ripple := 0.04, speed := 1.3) -> float:
	var hang := pow(clampf(uv.y, 0.0, 1.0), 1.3)
	var gust := 0.6 + 0.4 * sin(t * speed + uv.x * 2.5)
	return hang * (swell * gust + ripple * sin(uv.x * 8.0 + t * speed * 2.1))


## How hard the storm blows the cloth: its swell and pace (banner_offset's
## swell and speed) at this much storm. The hem still never reaches 0.5 m out.
static func banner_wind(storm: float) -> Vector2:
	return Vector2(lerpf(0.32, 0.42, storm), lerpf(1.3, 2.6, storm))


## A pot of something hot by the stall, with steam coming off it.
func _steam_pot(pos: Vector3) -> void:
	place("pithos", pos, 0.0, Vector3.ONE * 0.45)
	_steam_source = _steam(pos + Vector3(0, 0.55, 0))
	add_child(_steam_source)


func _steam(pos: Vector3) -> GPUParticles3D:
	var grad := Gradient.new()
	grad.set_color(0, Color(0.92, 0.9, 0.86, 0.45))
	grad.set_color(1, Color(0.92, 0.9, 0.86, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	ramp.width = 8
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 8.0
	pm.initial_velocity_min = 0.18
	pm.initial_velocity_max = 0.32
	pm.gravity = Vector3(0, 0.12, 0)
	pm.color_ramp = ramp
	pm.scale_min = 0.5
	pm.scale_max = 1.4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	quad.material = mat
	var p := GPUParticles3D.new()
	p.amount = 8
	p.lifetime = 2.0
	p.fixed_fps = 15
	p.process_material = pm
	p.draw_pass_1 = quad
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos
	return p


## Flies over the wares: three specks that never settle.
func _flies(centre: Vector3) -> void:
	_fly_centre = centre
	for i in 4:
		var kit := MeshKit.new()
		kit.box("dark", Vector3.ZERO, Vector3(0.035, 0.035, 0.035), [])
		var m := MeshInstance3D.new()
		m.mesh = kit.commit()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_flies_nodes.append(m)


## Braziers at the four corners of the paving and a lamp beside each column: they
## wait for dusk, then take fire together, the way the theatre answers its lamps.
func _night_fires_at(c: Vector2, h: Vector2, y: float, cols: Array, xf: Transform3D) -> void:
	for p: Vector2 in corner_fires(c, h):
		_fire(Vector3(p.x, y, p.y), "torch_post", false)
	for i in cols.size():
		var p: Vector3 = xf * (cols[i] as Vector3)
		_fire(p + Vector3(0, 0, 0.55), "lampstand", true)


## The braziers at the paving's corners. The south-east one fell on the foot of
## the sanctuary stair, in the middle of the way up: such a corner slides along
## the east edge, into the square, until it is clear of the way.
static func corner_fires(c: Vector2, h: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Vector2 in [Vector2(c.x - h.x + 1.4, c.y - h.y + 1.4), Vector2(c.x + h.x - 1.4, c.y - h.y + 1.4),
			Vector2(c.x - h.x + 1.4, c.y + h.y - 1.4), Vector2(c.x + h.x - 1.4, c.y + h.y - 1.4)]:
		var q := p
		var step := Vector2(0, 0.5 if q.y < c.y else -0.5)
		while Topo.sanct_way_distance(q.x, q.y) < Topo.SANCT_WAY_CLEAR + 0.3 and absf(q.y - c.y) > 0.5:
			q += step
		out.append(q)
	return out


func _fire(pos: Vector3, kind: String, quiet: bool) -> void:
	var f := CornerFire.new()
	f.kind = kind
	f.quiet = quiet
	f.position = pos
	add_child(f)
	f.add_to_group(&"night_fire")
	_night_fires.append(f)


## Wind and flies at 15 fps, the clock the rest of the city moves on.
func _process(delta: float) -> void:
	_t += delta
	var q := floorf(_t * 15.0) / 15.0
	var hour: float = _atm.t if _atm != null else Game.time_target()
	var w := Weather.now(hour)
	# the ribbons fly and the cloth blows harder in a storm
	var k := 1.0 + 1.5 * w.y
	for i in _sway.size():
		var n := _sway[i]
		n.rotation.z = sin(q * 1.7 * k + i * 1.3) * 0.10 * k
		n.rotation.x = sin(q * 1.1 * k + i * 0.7) * 0.05 * k
	if not is_equal_approx(w.y, _storm) and _banner_mat != null:
		_storm = w.y
		var bw := banner_wind(w.y)
		_banner_mat.set_shader_parameter("swell", bw.x)
		_banner_mat.set_shader_parameter("speed", bw.y)
	var closed := hour >= DayCycle.LAMPS_ON
	_screen.scale.y = move_toward(_screen.scale.y, 1.0 if closed else 0.035, delta * 0.58)
	for item in _wares:
		item.visible = _screen.scale.y < 0.84
	_steam_source.emitting = not closed
	if closed:
		_stall_cover.hide()
	else:
		Weather.settle(_stall_cover, Weather.sheltering(w))
	for i in _flies_nodes.size():
		var a := q * 2.4 + i * 2.1
		_flies_nodes[i].visible = not closed
		_flies_nodes[i].position = _fly_centre + Vector3(cos(a) * 0.45, sin(q * 5.0 + i) * 0.1 + i * 0.04, sin(a) * 0.35)
	var on: bool = _atm != null and _atm.t >= DUSK
	if on != _night_on:
		_night_on = on
		for f in _night_fires:
			f.set_lit(on)


## The rain cloth rests on the rims and falls in folds around the jars.
static func _drape(kit: MeshKit, base: Vector3, size: Vector3) -> void:
	var peak := base + Vector3.UP * size.y
	var last: Array[Vector3] = []
	for i in 25:
		var angle := TAU * i / 24.0
		var x := cos(angle)
		var z := sin(angle)
		var edge := Vector3(x * size.x, 0, z * size.z) * 0.5 / pow(pow(x, 6) + pow(z, 6), 1.0 / 6.0)
		var fold := cos(angle * 9.0)
		var row: Array[Vector3] = [
			base + edge * (1.05 + 0.045 * fold) + Vector3.UP * (0.035 + 0.025 * sin(7 * angle)),
			peak + edge * (0.91 + 0.025 * fold) - Vector3.UP * size.y * 0.32,
			peak + edge * 0.69 - Vector3.UP * (0.04 + 0.02 * fold)]
		if i > 0:
			for j in 2:
				kit.quad("awning_red", last[j], last[j + 1], row[j + 1], row[j])
			kit.tri("awning_red", last[2], peak, row[2], Vector2.ZERO, Vector2.UP, Vector2.RIGHT)
		last = row


func _stall_goods(p: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_wares.append(place("krater", p + Vector3(-0.8, 0.89, 0.0), 30.0, Vector3.ONE * 0.8))
	_wares.append(place("krater", p + Vector3(-0.3, 0.89, 0.15), 80.0, Vector3.ONE * 0.6))
	# Keep the coin on the right half of the counter reachable at night.
	var cloth := MeshKit.new()
	for i in 12:
		var x := i * 0.125
		var z := 0.045 if i % 2 == 0 else -0.045
		cloth.xform = Transform3D(Basis(Vector3.UP, atan2(z * 2, 0.125)), Vector3(x + 0.0625, 0, 0))
		cloth.box("awning_red", Vector3(0, -0.68, 0), Vector3(0.154, 1.36, 0.012), [])
		cloth.box("cloth", Vector3(0, -1.29, 0), Vector3(0.154, 0.055, 0.018), [])
	_screen = cloth.build("StallBlind")
	_screen.position = p + Vector3(-1.48, 2.25, -0.59)
	_screen.scale.y = 0.035
	add_child(_screen)
	for i in 4:
		place("amphora", p + Vector3(-1.9 + i * 0.3, 0, -0.9 + (i % 2) * 0.2), rng.randf_range(0, 360), Vector3.ONE, 0.17, 0.8)
	# a cloth thrown over the kraters on the counter and the jars below when it
	# rains (clear of the coin at the counter's other end)
	var cover := MeshKit.new()
	_drape(cover, p + Vector3(-0.75, 0.85, 0.05), Vector3(1.4, 0.53, 0.84))
	_drape(cover, p + Vector3(-1.45, 0, -0.8), Vector3(1.5, 0.91, 0.72))
	_stall_cover = cover.build("StallCover")
	_stall_cover.get_node("Mesh").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stall_cover.set_meta(&"focus", p)
	_stall_cover.visible = false
	add_child(_stall_cover)
	var kit := MeshKit.new()
	for b: Vector3 in [p + Vector3(1.9, 0, -0.4), p + Vector3(2.3, 0, 0.2), p + Vector3(-1.2, 0.89, 0.1)]:
		var r := 0.22 if b.y < p.y + 0.5 else 0.14
		kit.lathe("basket", PackedVector2Array([Vector2(r * 0.7, b.y - p.y), Vector2(r, b.y - p.y + r * 1.1)]), 7,
				Vector3(b.x, p.y, b.z), 2.0, true, "dark", true)
	var baskets := kit.build("Baskets")
	add_child(baskets)
	_wares.append(baskets)
