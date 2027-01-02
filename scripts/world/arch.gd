class_name Arch
extends RefCounted
## Architecture modules, built into a MeshKit. Greek, not Roman: stone socles
## with plastered upper walls, low-pitched terracotta roofs, Doric order,
## no arches or domes.

const FLOOR_STEP := 0.17


## Frame at a point with local +x along `dir` (horizontal) and +y up.
static func frame(origin: Vector3, dir: Vector3) -> Transform3D:
	var x := Vector3(dir.x, 0, dir.z).normalized()
	return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), origin)


## Town house. Local frame: origin at the middle of the front wall on the floor,
## +z points out of the front (to the street), the house extends to -z.
## opts: drop (foundation depth below floor), roof ("gable"/"flat"), door (bool),
## door_x, windows (int).
static func house(kit: MeshKit, xf: Transform3D, w: float, d: float, h: float, opts: Dictionary = {}) -> void:
	var drop: float = opts.get("drop", 1.5)
	var socle := 0.75
	kit.xform = xf
	kit.color = Color(1, 1, 1)
	kit.solid_box("limestone", Vector3(0, (socle - drop) / 2.0, -d / 2.0), Vector3(w, socle + drop, d), ["bottom", "top"])
	var roof: String = opts.get("roof", "gable")
	var wall_skip := ["bottom", "top"] if roof == "gable" else ["bottom"]
	kit.solid_box("plaster", Vector3(0, socle + (h - socle) / 2.0, -d / 2.0), Vector3(w, h - socle, d), wall_skip,
			{"top": "earth"})
	if roof == "gable":
		kit.xform = xf * Transform3D(Basis.IDENTITY, Vector3(0, h, -d / 2.0))
		_tiled_roof(kit, w, d, opts)
		missing_tiles(kit, w, d, minf(d * 0.22, 1.4), 0.4, opts.get("missing_tiles", 0), opts.get("seed", 0))
		kit.xform = xf
	else:
		for e: Array in [[Vector3(0, h + 0.15, -0.12), Vector3(w, 0.3, 0.24)], [Vector3(0, h + 0.15, -d + 0.12), Vector3(w, 0.3, 0.24)],
				[Vector3(w / 2.0 - 0.12, h + 0.15, -d / 2.0), Vector3(0.24, 0.3, d)], [Vector3(-w / 2.0 + 0.12, h + 0.15, -d / 2.0), Vector3(0.24, 0.3, d)]]:
			kit.box("plaster", e[0], e[1], ["bottom"])
		if opts.has("roof_trim"):
			_parapet(opts.roof_trim, xf, w, d, h)
		# a few roof beams poking out of the wall, typical of flat mud roofs
		for bx in range(int(w / 1.2)):
			kit.box("wood", Vector3(-w / 2.0 + 0.6 + bx * 1.2, h - 0.25, 0.12), Vector3(0.14, 0.14, 0.3), ["bottom"])
	if opts.get("door", true):
		var dx: float = opts.get("door_x", 0.0)
		var style: Dictionary = opts.get("style", door_style(int(opts.get("seed", 0))))
		# door relief goes to a kit of its own when the caller hands one over
		# (Backdrop: drawn without shadows, since three centimetres of strap cast
		# nothing anyone sees); without one it goes into the house's own kit
		var rk: MeshKit = opts.get("relief", kit)
		if opts.get("ajar", false):
			# an open door sells a street: the reveal, the dark of the room and
			# a leaf standing in it, instead of a painted rectangle
			_open_door(kit, rk, dx, style)
		else:
			_closed_door(kit, rk, dx, style)
			if opts.get("recess", false):
				_door_jambs(kit, dx, 2.0)
		kit.box("limestone", Vector3(dx, 2.05, 0.06), Vector3(1.4, 0.2, 0.14), ["bottom"])
		# the lip of the lintel over the head of the door: one more stone line,
		# and the plaster above the door stops looking like a blank poster
		kit.box("limestone", Vector3(dx, 1.93, 0.07), Vector3(1.18, 0.06, 0.12), ["bottom", "top", "nz"])
		kit.box("limestone", Vector3(dx, -0.06, 0.25), Vector3(1.3, 0.12, 0.5), ["bottom"])
		# A house stands on the highest corner of its plot, so on a slope its door
		# can hang a step or two over the street: stone steps take the drop, as
		# they do in every hill town. Visual only - a step you can trip on the
		# pavement is worse than one you walk through.
		var steps: int = opts.get("steps", 0)
		for k in steps:
			kit.box("limestone", Vector3(dx, -0.12 - FLOOR_STEP * (k + 0.5), 0.5 + 0.32 * k),
					Vector3(1.34, FLOOR_STEP, 0.34), ["bottom"])
	var windows: int = opts.get("windows", 1)
	# opts.glow: a separate kit for windows lit at night (some of them, chosen
	# by the house's seed); its node is shown only after dusk
	var glow: MeshKit = opts.get("glow", null)
	for i in windows:
		var wx := (-w / 2.0 + 1.0) + i * (w - 2.0) / maxf(1.0, windows - 1.0) if windows > 1 else w / 2.0 - 1.0
		kit.quad("dark", Vector3(wx - 0.25, h - 1.1, 0.02), Vector3(wx + 0.25, h - 1.1, 0.02),
				Vector3(wx + 0.25, h - 0.7, 0.02), Vector3(wx - 0.25, h - 0.7, 0.02))
		if opts.get("frames", false):
			_window_frame(kit, wx, h - 0.7, opts.get("seed", 0) + i)
		if glow and window_lit(opts.get("seed", 0), i):
			glow.xform = xf
			glow.color = Color(1, 1, 1, lamp_phase(opts.get("seed", 0), i))
			# a touch larger than the opening: lamplight spills onto the plaster
			glow.quad("window_glow", Vector3(wx - 0.3, h - 1.15, 0.04), Vector3(wx + 0.3, h - 1.15, 0.04),
					Vector3(wx + 0.3, h - 0.65, 0.04), Vector3(wx - 0.3, h - 0.65, 0.04))
			glow.xform = Transform3D.IDENTITY
			glow.color = Color.WHITE
	kit.xform = Transform3D.IDENTITY
	if opts.has("relief"):
		(opts["relief"] as MeshKit).xform = Transform3D.IDENTITY


## A door that reads as a hole and not as a painted rectangle. The house behind
## it is a solid box - cutting a real opening would cost the wall its own faces -
## so the doorway is built on the street side of the plaster: a black panel
## between two stone reveals, and the leaf hung on one jamb, standing open out
## into the lane the way a Greek door did. What sells it is the shadow of the
## reveal and the dark beside the leaf, which is all a PS1 doorway ever had.
## A double door opens by one half, the way a double door does.
static func _open_door(kit: MeshKit, rk: MeshKit, dx: float, style: Dictionary) -> void:
	var base := kit.xform
	# the dark of the room, a hair proud of the plaster so it stays visible
	kit.quad("void", Vector3(dx - 0.5, 0, 0.045), Vector3(dx + 0.5, 0, 0.045),
			Vector3(dx + 0.5, 1.95, 0.045), Vector3(dx - 0.5, 1.95, 0.045))
	_door_jambs(kit, dx, 1.95)
	var kind := String(style.get("leaf", "plank"))
	if kind == "double":
		kind = "plank"
	# the leaf, hinged at the left jamb and swung out into the street
	var xf := base * Transform3D(Basis(Vector3.UP, deg_to_rad(DOOR_SWING)), Vector3(dx - 0.49, 0, DOOR_FACE + 0.01))
	kit.xform = xf
	rk.xform = xf
	_leaf(kit, rk, kind, String(style.get("handle", "ring")), String(style.get("metal", "iron")),
			DOOR_W - 0.02, DOOR_H - 0.05, true)
	kit.xform = base
	rk.xform = base


## The two stone reveals either side of a doorway, proud of the plaster.
static func _door_jambs(kit: MeshKit, dx: float, height: float) -> void:
	for s: float in [-1.0, 1.0]:
		kit.box("limestone", Vector3(dx + s * 0.57, height * 0.5, 0.01),
				Vector3(0.15, height, 0.2), ["bottom"])


## Doors: three leaves, three handles and two metals, all from the house's own
## seed. The leaf is geometry over the painted board, not a repaint - straps and
## rivets, a raised frame with recessed panels, two halves with a cover batten -
## so a street shows nine sorts of door and the low sun catches the relief.
## Iron is the metal of the lanes and wood is the commonest thing to put a hand
## on; bronze is a rarity - in a town of artisans it was costly and went to the
## melting pot - so only one door in twelve is hung with bronze.
const DOOR_LEAVES := ["plank", "panel", "double"]
const DOOR_HANDLES := ["ring", "knob", "bar"]
const DOOR_METALS := ["iron", "bronze"]
const DOOR_BRONZE_IN := 12
const DOOR_W := 1.0
const DOOR_H := 1.95
## The face of the leaf: a hair proud of the plaster, as the painted board was.
const DOOR_FACE := 0.045
const DOOR_THICK := 0.05
## The shutter of the leaf when it hangs open (degrees about the hinge jamb).
const DOOR_SWING := -38.0
## Where the two painted stud rows of the door texture fall, in metres up a full
## leaf (v = 12/64 and 51/64 from the top): the straps go right over them, so the
## studs read as rivets holding the straps on.
const DOOR_STUD_Y := [0.39, 1.57]
## The wood of the straps, the panels, the frame and the shadow line, and the
## fittings - all tints over the project's own textures.
const DOOR_STRAP := Color(0.56, 0.48, 0.4)
const DOOR_PANEL := Color(0.7, 0.66, 0.6)
const DOOR_FRAME := Color(1.28, 1.18, 1.0)
const DOOR_BATTEN := Color(1.22, 1.12, 0.96)
const DOOR_SHADOW := Color(0.24, 0.2, 0.16)
## Over 1 on purpose: bronze has to catch the eye from the far side of a lane,
## and the vertex colour is what brightens the wrought metal over dark boards.
const DOOR_BRONZE := Color(1.3, 1.08, 0.68)
## Iron is the rock texture tinted to a cold grey: on a door of brown boards it
## has to read as metal from the far side of a lane, so it is kept light enough
## to catch the eye in the dusk.
const DOOR_IRON := Color(0.8, 0.8, 0.86)
## A wooden knob or pull is drawn with the plain white texture of "bone", tinted
## to rubbed wood: the wood texture is dark in linear light (~0.11) and the
## vertex colour clamps at 1, so a handle on "wood" would blend into the boards.
const DOOR_WOOD_MAT := "bone"
const DOOR_WOOD_HANDLE := Color(0.72, 0.5, 0.28)


## Which leaf, which handle and which metal a house gets, from its own seed and
## nothing else: the plan must not shift by a metre because a door grew a handle.
static func door_style(seed_value: int) -> Dictionary:
	var h := hash(seed_value * 13 + 5)
	var metal := "bronze" if posmod(h >> 9, DOOR_BRONZE_IN) == 0 else "iron"
	return {"leaf": DOOR_LEAVES[posmod(h, 3)], "handle": DOOR_HANDLES[posmod(h >> 3, 3)], "metal": metal}


## The tint of the metal fittings: iron everywhere, bronze on the rare door.
static func door_metal_tint(metal: String) -> Color:
	return DOOR_BRONZE if metal == "bronze" else DOOR_IRON


## The material the metal fittings are drawn with: the bronze texture for bronze,
## the rock texture tinted cold for iron. Both are the project's own textures.
static func door_metal_mat(metal: String) -> String:
	return "bronze" if metal == "bronze" else "rock"


## The whole relief of a door is a few faces: the face of a board is a quad, and
## a strap or a frame is a box that has been stripped to the faces the street can
## see. The town's shadow budget is tight and a door is seen from two metres.
##   front only: 2 triangles; front and top: 4; front, top and bottom: 6.
static func _relief(rk: MeshKit, mat: String, center: Vector3, size: Vector3, top: bool = false, bottom: bool = false) -> void:
	var skip: Array = ["nx", "px", "nz"]
	if not top:
		skip.append("top")
	if not bottom:
		skip.append("bottom")
	rk.box(mat, center, size, skip)


## A closed door: the leaf filling the opening, hung on the left jamb.
static func _closed_door(kit: MeshKit, rk: MeshKit, dx: float, style: Dictionary) -> void:
	var base := kit.xform
	var xf := base * Transform3D(Basis.IDENTITY, Vector3(dx - DOOR_W * 0.5, 0, DOOR_FACE))
	kit.xform = xf
	rk.xform = xf
	_leaf(kit, rk, String(style.get("leaf", "plank")), String(style.get("handle", "ring")),
			String(style.get("metal", "iron")), DOOR_W, DOOR_H)
	kit.xform = base
	rk.xform = base


## One leaf in its own frame: the hinge edge at x = 0, the leaf running to +x,
## the street face at z = 0 (drawn into `kit`) and everything laid on it - straps,
## frames, rivets, hinges, the handle - drawn into `rk`, which may be a shadowless
## kit of its own: relief three centimetres proud casts no shadow anyone sees.
## The slab behind the face is drawn only when the leaf is seen from the side.
static func _leaf(kit: MeshKit, rk: MeshKit, kind: String, handle: String, metal: String,
		w: float, h: float, thick: bool = false) -> void:
	if thick:
		_slab(kit, w, h)
	match kind:
		"panel":
			_leaf_panel(kit, rk, w, h)
		"double":
			_leaf_double(kit, rk, w, h, handle, metal)
			return
		_:
			_leaf_plank(kit, rk, w, h, metal)
	# a single leaf: hinges on the hanging edge, the handle by the free one
	_hinges(rk, h, metal)
	_door_handle(rk, handle, metal, Vector3(w - 0.17, 1.05, 0.0))


## Boards and iron: the painted plank face, two dark straps laid over the stud
## rows, a third across the middle with rivets of its own.
static func _leaf_plank(kit: MeshKit, rk: MeshKit, w: float, h: float, metal: String) -> void:
	_face(kit, "door", 0.0, w, h)
	_stud_straps(rk, w, h)
	var prev := rk.color
	rk.color = DOOR_STRAP
	_relief(rk, "wood", Vector3(w * 0.5, 1.0, 0.014), Vector3(w - 0.03, 0.075, 0.032), true)
	rk.color = prev
	for i in 5:
		_rivet(rk, 0.12 + i * (w - 0.24) / 4.0, 1.0, 0.03, metal)


## The two straps that lie over the painted stud rows of the plank face, common
## to the single plank leaf and to both halves of the double one: they hide the
## gold the texture painted there, so the studs read as the straps' own rivets.
static func _stud_straps(rk: MeshKit, w: float, h: float) -> void:
	var prev := rk.color
	rk.color = DOOR_STRAP
	for y: float in DOOR_STUD_Y:
		_relief(rk, "wood", Vector3(w * 0.5, y * h / DOOR_H, 0.014), Vector3(w - 0.03, 0.085, 0.032), true)
	rk.color = prev


## A framed door: stiles and three rails raised over a plain wood face, the
## panels between them a tone darker, a shadow line where a panel meets the
## frame - with no normal map to help it, that line is what makes a recess read
## as a recess.
static func _leaf_panel(kit: MeshKit, rk: MeshKit, w: float, h: float) -> void:
	var prev := rk.color
	rk.color = DOOR_PANEL
	_face(kit, "wood", 0.0, w, h)
	rk.color = DOOR_FRAME
	var stile := 0.085
	for sx: float in [stile * 0.5, w - stile * 0.5]:
		_relief(rk, "wood", Vector3(sx, h * 0.5, 0.012), Vector3(stile, h, 0.034))
	for ry: float in [0.085, 1.0, h - 0.085]:
		_relief(rk, "wood", Vector3(w * 0.5, ry, 0.012), Vector3(w - stile * 2.0, 0.12 if ry != 1.0 else 0.11, 0.034))
	rk.color = DOOR_SHADOW
	for sx: float in [stile + 0.012, w - stile - 0.012]:
		_relief(rk, "wood", Vector3(sx, h * 0.5, 0.004), Vector3(0.024, h - 0.36, 0.012))
	for ry: float in [0.17 + 0.012, 1.0 - 0.055 - 0.012, 1.0 + 0.055 + 0.012, h - 0.17 - 0.012]:
		_relief(rk, "wood", Vector3(w * 0.5, ry, 0.004), Vector3(w - stile * 2.0 - 0.05, 0.024, 0.012))
	rk.color = prev


## Two halves meeting at the middle: the plank face split in two, a dark seam
## behind the joint, a cover batten with rivets over it, the two stud straps
## across both halves, a handle on each half and hinges on both outer edges.
static func _leaf_double(kit: MeshKit, rk: MeshKit, w: float, h: float, handle: String, metal: String) -> void:
	var half := w * 0.5 - 0.022
	_face(kit, "door", 0.0, half, h, 0.0, 0.5)
	_face(kit, "door", w - half, half, h, 0.5, 1.0)
	kit.quad("dark", Vector3(w * 0.5 - 0.03, 0, -0.002), Vector3(w * 0.5 + 0.03, 0, -0.002),
			Vector3(w * 0.5 + 0.03, h, -0.002), Vector3(w * 0.5 - 0.03, h, -0.002))
	_stud_straps(rk, w, h)
	var prev := rk.color
	rk.color = DOOR_BATTEN
	# the cover batten lies over the right half only, so a line of dark seam
	# stays open beside it: that line is what tells a double door from a single
	_relief(rk, "wood", Vector3(w * 0.5 + 0.012, h * 0.5, 0.018), Vector3(0.058, h - 0.08, 0.036), true, true)
	rk.color = prev
	for i in 5:
		_rivet(rk, w * 0.5 + 0.012, 0.3 + i * (h - 0.6) / 4.0, 0.04, metal)
	rk.color = door_metal_tint(metal)
	for sx: float in [0.035, w - 0.035]:
		var inward := 0.14 if sx < w * 0.5 else -0.14
		for y: float in [0.42, h - 0.42]:
			_relief(rk, door_metal_mat(metal), Vector3(sx, y, 0.016), Vector3(0.07, 0.15, 0.03), true)
			_relief(rk, door_metal_mat(metal), Vector3(sx + inward, y, 0.012), Vector3(0.2, 0.055, 0.026), true)
	rk.color = prev
	_door_handle(rk, handle, metal, Vector3(w * 0.5 - 0.16, 1.05, 0.0))
	_door_handle(rk, handle, metal, Vector3(w * 0.5 + 0.16, 1.05, 0.0))


## The board behind the face: squared planks seen edge-on, for a leaf that is
## seen from the side. A closed door keeps this hidden in the wall and skips it.
static func _slab(kit: MeshKit, w: float, h: float) -> void:
	kit.box("wood", Vector3(w * 0.5, h * 0.5, -DOOR_THICK * 0.5 - 0.001), Vector3(w, h, DOOR_THICK),
			["bottom", "pz", "nz"])


## The street face of the leaf, the texture once over the board: u runs along
## the face, v from the head (0) to the sill (1), as the door texture is painted.
## A half leaf takes its half of the texture so the boards run on across a seam.
static func _face(kit: MeshKit, mat: String, x: float, w: float, h: float, u0: float = 0.0, u1: float = 1.0) -> void:
	kit.quad(mat, Vector3(x, 0, 0), Vector3(x + w, 0, 0), Vector3(x + w, h, 0), Vector3(x, h, 0),
			PackedVector2Array([Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0), Vector2(u0, 0)]))


## A stud riveting a strap to the boards: the metal of its door, gold on the rare
## bronze one and dark iron scale on the rest.
static func _rivet(rk: MeshKit, x: float, y: float, z: float, metal: String) -> void:
	var prev := rk.color
	rk.color = door_metal_tint(metal)
	_relief(rk, door_metal_mat(metal), Vector3(x, y, z + 0.012), Vector3(0.03, 0.03, 0.024))
	rk.color = prev


## Two hinges on the hanging edge: a knuckle on the edge itself and the strap
## running across the boards.
static func _hinges(rk: MeshKit, h: float, metal: String) -> void:
	var prev := rk.color
	rk.color = door_metal_tint(metal)
	for y: float in [0.42, h - 0.42]:
		_relief(rk, door_metal_mat(metal), Vector3(0.035, y, 0.016), Vector3(0.07, 0.15, 0.03), true)
		_relief(rk, door_metal_mat(metal), Vector3(0.17, y, 0.012), Vector3(0.2, 0.055, 0.026), true)
	rk.color = prev


## What a hand takes hold of. Three kinds, each with something to put a hand
## through or on, and the material the lane would really have had:
##   ring  - a metal ring hanging from a pin on a round boss (iron, or bronze)
##   knob  - a turned knob, wood on most doors and bronze on the rare one
##   bar   - a vertical pull bar on two standoffs, wood or bronze
static func _door_handle(rk: MeshKit, kind: String, metal: String, at: Vector3) -> void:
	var prev := rk.color
	var bronze := metal == "bronze"
	var mat := "bronze" if bronze else DOOR_WOOD_MAT
	match kind:
		"knob":
			rk.color = DOOR_BRONZE if bronze else DOOR_WOOD_HANDLE
			_turned(rk, mat, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.07, 0.016),
					Vector2(0.04, 0.046), Vector2(0.0, 0.09)]), at)
		"bar":
			rk.color = DOOR_BRONZE if bronze else DOOR_WOOD_HANDLE
			for dy: float in [-0.13, 0.13]:
				_relief(rk, mat, Vector3(at.x, at.y + dy, at.z + 0.024), Vector3(0.06, 0.04, 0.048), true)
			_relief(rk, mat, Vector3(at.x, at.y, at.z + 0.062), Vector3(0.044, 0.34, 0.034), true, true)
		_:
			rk.color = door_metal_tint(metal)
			_turned(rk, door_metal_mat(metal), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.07, 0.016),
					Vector2(0.0, 0.026)]), at + Vector3(0, 0.04, 0))
			_relief(rk, door_metal_mat(metal), Vector3(at.x, at.y + 0.035, at.z + 0.044), Vector3(0.034, 0.04, 0.04))
			_ring(rk, door_metal_mat(metal), at + Vector3(0, -0.03, 0.05), 0.062, 0.024, 8)
	rk.color = prev


## A turned fitting: profile = (radius, depth out of the leaf). A lathe stood on
## the face of the door instead of on the ground (+Y turned to +Z).
static func _turned(rk: MeshKit, mat: String, profile: PackedVector2Array, at: Vector3) -> void:
	var base := rk.xform
	rk.xform = base * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at)
	rk.lathe(mat, profile, 6)
	rk.xform = base


## A ring on the face of the door: an annulus of flat segments, facing +z. A
## torus would cost ten times the triangles for a shape four centimetres wide.
static func _ring(rk: MeshKit, mat: String, at: Vector3, r: float, band: float, segs: int) -> void:
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		rk.quad(mat, at + d0 * (r - band * 0.5), at + d0 * (r + band * 0.5),
				at + d1 * (r + band * 0.5), at + d1 * (r - band * 0.5))


## A window with a stone sill and its shutters: one folded back against the wall,
## or both pulled to. Nothing moves - it is the shape that says the house has
## people in it, and the sill is what stops the wall reading as a blanket.
static func _window_frame(kit: MeshKit, wx: float, top: float, seed: int) -> void:
	kit.box("limestone", Vector3(wx, top + 0.03, 0.06), Vector3(0.78, 0.1, 0.2), ["bottom"])
	var shut := hash(seed * 17 + 5)
	var both_closed := posmod(shut, 3) == 0
	for s: float in [-1.0, 1.0]:
		if both_closed or s < 0.0:
			# hanging over the opening
			kit.box("door", Vector3(wx + s * 0.19, top - 0.22, 0.045), Vector3(0.36, 0.42, 0.04), [])
		else:
			# folded back flat on the plaster beside it
			kit.box("door", Vector3(wx + 0.44, top - 0.22, 0.035), Vector3(0.34, 0.42, 0.03), [])



## Whether a house's window shows a lamp at night: one in two, by its seed.
static func window_lit(seed: int, i: int) -> bool:
	return posmod(hash(seed * 31 + i), 2) == 0


## A house you can walk into. Same shell as house() from the street, but the walls
## are boxes with a doorway left in the front one, the room has its own level floor
## and a ceiling, and the roof is the same gable. Returns where the wall lantern
## goes, in the house's own frame.
const COTTAGE_DOOR := 1.15
const COTTAGE_DOOR_H := 2.05
const COTTAGE_WALL := 0.32
## The room floor stands this much above the plinth: two faces at the same height
## flicker against each other, and the earth showed through in patches.
const FLOOR_LIFT := 0.06
## A room's floor is beaten earth (mud), not the ground outside: `earth` has the
## slope's grass in it, and a cottage floor in it read as grass growing indoors.
const COTTAGE_FLOOR := "mud"

## The two pieces of the front wall either side of the doorway, as [from, to] in x.
static func cottage_front_segments(w: float) -> Array[Vector2]:
	var half := COTTAGE_DOOR * 0.5
	var out: Array[Vector2] = []
	if w * 0.5 - half > 0.05:
		out.append(Vector2(-w * 0.5, -half))
		out.append(Vector2(half, w * 0.5))
	return out


static func cottage(kit: MeshKit, xf: Transform3D, w: float, d: float, h: float,
		opts: Dictionary = {}) -> Dictionary:
	var drop: float = opts.get("drop", 1.5)
	var socle := 0.75
	var t := COTTAGE_WALL
	var wall_h := h - socle
	var mid := socle + wall_h * 0.5
	kit.xform = xf
	kit.color = Color.WHITE
	# plinth, then a level floor for the room to stand on
	kit.solid_box("limestone", Vector3(0, (socle - drop) / 2.0, -d / 2.0), Vector3(w, socle + drop, d), ["bottom"])
	# the floor keeps its top face — skipping it leaves a hole to the sea — and it
	# sits a hair above the plinth so the two surfaces cannot z-fight
	kit.solid_box("plaster", Vector3(0, socle - 0.1 + FLOOR_LIFT, -d / 2.0),
			Vector3(w - 2.0 * t + 0.08, 0.2, d - 2.0 * t + 0.08), ["bottom"], {"top": COTTAGE_FLOOR})
	# front wall with the doorway, and the lintel over it
	for seg: Vector2 in cottage_front_segments(w):
		if seg.x > 0 and opts.has("sill"):
			var x: float = opts.sill
			var y := socle + 1.03
			for span: Vector2 in [Vector2(seg.x, x - 0.52), Vector2(x + 0.52, seg.y)]:
				kit.solid_box("plaster", Vector3(span.x + span.y, 2 * mid, -t) / 2, Vector3(span.y - span.x, wall_h, t), ["bottom", "top"])
			kit.solid_box("plaster", Vector3(x, y - 0.515, -t / 2), Vector3(1.04, 1.03, t))
			kit.solid_box("plaster", Vector3(x, (y + 0.92 + h) / 2, -t / 2), Vector3(1.04, h - y - 0.92, t), ["top"])
			kit.box("limestone", Vector3(x, y - 0.045, 0.05), Vector3(1.25, 0.1, 0.86), [])
			continue
		kit.solid_box("plaster", Vector3((seg.x + seg.y) * 0.5, mid, -t * 0.5),
				Vector3(seg.y - seg.x, wall_h, t), ["bottom", "top"])
	var over := wall_h - COTTAGE_DOOR_H  # the strip of wall above the door
	if over > 0.1:
		kit.solid_box("plaster", Vector3(0, socle + COTTAGE_DOOR_H + over * 0.5, -t * 0.5),
				Vector3(COTTAGE_DOOR, over, t), ["bottom", "top"])
	# back and side walls, and a ceiling so the room reads as a room
	kit.solid_box("plaster", Vector3(0, mid, -d + t * 0.5), Vector3(w, wall_h, t), ["bottom", "top"])
	for sx: float in [-1.0, 1.0]:
		kit.solid_box("plaster", Vector3(sx * (w * 0.5 - t * 0.5), mid, -d * 0.5),
				Vector3(t, wall_h, d - 2.0 * t), ["bottom", "top"])
	kit.box("wood", Vector3(0, h - 0.14, -d * 0.5), Vector3(w - t, 0.16, d - t), ["top"], {})
	# the roof, the same gable the street uses
	kit.xform = xf * Transform3D(Basis.IDENTITY, Vector3(0, h, -d / 2.0))
	_tiled_roof(kit, w, d, opts)
	kit.xform = xf
	# steps from the sill down to the lane: the front of a house sits on the
	# highest corner of its plot, so the ground at the door may be lower
	# heights here are local to the house: a world height would lift the treads into
	# the sky by the height of the plot
	var treads: Array[float] = []
	for i in 4:
		var local := Vector3(0, 0, 0.23 + i * 0.42)
		var world := xf * local
		var ground := Topo.terrain(world.x, world.z) - xf.origin.y
		var high := socle + FLOOR_LIFT - (i + 1) * 0.26
		if high <= ground + 0.03:
			break
		kit.box("limestone", Vector3(0, (high - 0.45) / 2, local.z), Vector3(COTTAGE_DOOR + 0.45, high + 0.45, 0.46), ["bottom"])
		treads.append(high)
	# One continuous walking surface keeps the capsule clear of the next riser.
	if not treads.is_empty():
		var start := Vector3(0, socle + FLOOR_LIFT, 0)
		var end := Vector3(0, treads.back() - 0.13, treads.size() * 0.42 + 0.21)
		var axis := start.direction_to(end)
		kit.xform = xf * Transform3D(Basis(Vector3.RIGHT, axis.cross(Vector3.RIGHT), axis), (start + end) / 2)
		kit.add_collider(Vector3(0, -0.13, 0), Vector3(COTTAGE_DOOR + 0.45, 0.26, start.distance_to(end)))
		kit.xform = xf
	# a stone threshold so the step onto the floor reads as intended
	kit.solid_box("limestone", Vector3(0, socle + FLOOR_LIFT - 0.03, -t * 0.5), Vector3(COTTAGE_DOOR, 0.12, t + 0.18), ["bottom"])
	# the door: a leaf standing open against the inside wall
	kit.box("door", Vector3(-COTTAGE_DOOR * 0.5 + 0.06, socle + COTTAGE_DOOR_H * 0.5, -COTTAGE_DOOR),
			Vector3(0.08, COTTAGE_DOOR_H, COTTAGE_DOOR), ["bottom"], {})
	kit.box("limestone", Vector3(0, socle + COTTAGE_DOOR_H + 0.08, 0.06), Vector3(COTTAGE_DOOR + 0.3, 0.16, 0.16), ["bottom"], {})
	# inside: a bench, a shelf and a niche for the household lamp
	kit.box("wood", Vector3(w * 0.5 - t - 0.5, socle + 0.22, -d * 0.5), Vector3(0.9, 0.1, 2.0), ["bottom"], {})
	kit.box("wood", Vector3(-w * 0.5 + t + 0.3, socle + 0.9, -d * 0.35), Vector3(0.35, 0.08, 0.9), ["bottom"], {})
	kit.box("clay", Vector3(-w * 0.5 + t + 0.3, socle + 1.0, -d * 0.35), Vector3(0.18, 0.12, 0.18), ["bottom"], {})
	kit.xform = Transform3D.IDENTITY
	# the bracket hangs on the front wall beside the doorway, not past the corner
	# where a householder stands, on the floor and inside the walls
	var floor_y := socle + FLOOR_LIFT
	var inside := Rect2(-w * 0.5 + t, -d + t, w - 2.0 * t, d - 2.0 * t)
	return {
		"lamp": Vector3(COTTAGE_DOOR * 0.5 + 0.75, socle + 1.95, 0.02),
		"door": Vector3(0, socle, 0.0),
		"floor": floor_y,
		"woman": Vector3(inside.position.x + inside.size.x * 0.35, floor_y, inside.position.y + inside.size.y * 0.45),
		"inside": inside,
		"steps": treads,
	}


## Where a window's lamp is in its flicker (psx_lamp reads it from the vertex
## alpha), so the lamps of a street never pulse in step.
static func lamp_phase(seed: int, i: int) -> float:
	return posmod(hash(seed * 131 + i * 17), 1024) / 1024.0


## Walled courtyard with a gate on the front (local frame as house()).
static func courtyard(kit: MeshKit, xf: Transform3D, w: float, d: float, wall_h: float, drop: float) -> void:
	kit.xform = xf
	var t := 0.45
	var gate := 1.6
	var side := (w - gate) / 2.0
	var y := (wall_h - drop) / 2.0
	var hh := wall_h + drop
	kit.solid_box("limestone", Vector3(-w / 2.0 + side / 2.0, y, -t / 2.0), Vector3(side, hh, t))
	kit.solid_box("limestone", Vector3(w / 2.0 - side / 2.0, y, -t / 2.0), Vector3(side, hh, t))
	kit.solid_box("limestone", Vector3(-w / 2.0 + t / 2.0, y, -d / 2.0), Vector3(t, hh, d - 2 * t))
	kit.solid_box("limestone", Vector3(w / 2.0 - t / 2.0, y, -d / 2.0), Vector3(t, hh, d - 2 * t))
	kit.solid_box("limestone", Vector3(0, y, -d + t / 2.0), Vector3(w, hh, t))
	kit.box("wood", Vector3(0, 2.3, -t / 2.0), Vector3(gate + 0.4, 0.18, t + 0.1), [])
	# beaten-earth floor
	kit.solid_box("earth", Vector3(0, -0.15, -d / 2.0), Vector3(w - 2 * t, 0.3, d - 2 * t), ["bottom"])
	kit.xform = Transform3D.IDENTITY


## Paved path with stairs where steep. Visual treads, but a smooth ramp
## collider: CharacterBody3D does not climb steps by itself.
## The collider is wider than the paving by `margin` on each side: the terrain
## next to a path is sunk a little below it (see Topo.terrain), and without the
## margin that lip becomes a curb the player cannot get back over.
static func path(kit: MeshKit, pts: Array[Vector3], half: float, mat: String = "paving", skirt: float = 0.7,
		margin: float = 1.5) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var flat := Vector3(b.x - a.x, 0, b.z - a.z)
		var seg_len := flat.length()
		var dir := flat / seg_len
		var side := Vector3(-dir.z, 0, dir.x)
		var dh := b.y - a.y
		if absf(dh) / seg_len > Topo.STAIR_SLOPE:
			var n := ceili(absf(dh) / FLOOR_STEP)
			kit.xform = frame(a, dir)
			var bottom := minf(a.y, b.y) - a.y - skirt
			for k in n:
				var top := dh * (k + 0.5) / n
				var c := Vector3(seg_len * (k + 0.5) / n, (top + bottom) / 2.0, 0)
				kit.box("limestone", c, Vector3(seg_len / n + 0.02, top - bottom, half * 2.0), ["bottom"], {"top": mat})
			kit.xform = Transform3D.IDENTITY
		else:
			var l := Vector3(0, -skirt, 0)
			kit.quad(mat, a + side * half, b + side * half, b - side * half, a - side * half)
			kit.quad("limestone", a + side * half + l, b + side * half + l, b + side * half, a + side * half)
			kit.quad("limestone", b - side * half + l, a - side * half + l, a - side * half, b - side * half)
			# Close the riser where the adjacent tread ends below this ramp.
			if i > 0 and a.y - pts[i-1].y > Topo.STAIR_SLOPE * Vector2(a.x - pts[i-1].x, a.z - pts[i-1].z).length():
				kit.quad("limestone", a - side * half + l, a + side * half + l, a + side * half, a - side * half)
			if i + 2 < pts.size() and b.y - pts[i+2].y > Topo.STAIR_SLOPE * Vector2(b.x - pts[i+2].x, b.z - pts[i+2].z).length():
				kit.quad("limestone", b + side * half + l, b - side * half + l, b - side * half, b + side * half)
		# ramp collider whose top surface runs through a..b
		var x := (b - a).normalized()
		var y := side.cross(x)
		kit.xform = Transform3D(Basis(x, y, side), (a + b) / 2.0)
		kit.add_collider(Vector3(0, -0.2, 0), Vector3(a.distance_to(b) + 0.4, 0.4, (half + margin) * 2.0))
		kit.xform = Transform3D.IDENTITY
		# The inside overlaps already. Only the outside corner needs a stone.
		if i == 0:
			continue
		var prev := Vector3(a.x - pts[i-1].x, 0, a.z - pts[i-1].z).normalized()
		if not dir.is_equal_approx(prev):
			var turn := signf(prev.cross(dir).y)
			var old_edge := a + prev.cross(Vector3.UP) * half * turn
			var new_edge := a + side * half * turn
			var u := old_edge if turn > 0.0 else new_edge
			var v := new_edge if turn > 0.0 else old_edge
			kit.tri(mat, a, u, v, Vector2(a.x, a.z), Vector2(u.x, u.z), Vector2(v.x, v.z))
			var down := Vector3.DOWN * skirt
			kit.quad("limestone", u + down, v + down, v, u)
			if minf(pts[i-1].y, b.y) < a.y:
				kit.quad("limestone", a + down, u + down, u, a)
				kit.quad("limestone", v + down, a + down, a, v)
			kit.xform = frame(a, dir)
			# Only plugs the seam between two ramps: short along the path, or its
			# flat top stands proud of a shallower ramp and blocks walking uphill.
			kit.add_collider(Vector3(0, -0.2, 0), Vector3(0.6, 0.4, (half + margin) * 2.0))
			kit.xform = Transform3D.IDENTITY


## Paved platform with stone retaining walls down to `bottom`.
static func platform(kit: MeshKit, center: Vector2, half: Vector2, top: float, bottom: float, mat: String = "paving") -> void:
	var walls := {"px": "limestone", "nx": "limestone", "pz": "limestone", "nz": "limestone"}
	kit.solid_box(mat, Vector3(center.x, (top + bottom) / 2.0, center.y), Vector3(half.x * 2, top - bottom, half.y * 2), ["bottom"], walls)


## Stoa: a portico with a row of Doric columns in front, solid back wall,
## entablature and a single-pitch roof. Local frame: +z is the open front,
## origin at the stylobate's front-center. Returns column positions (local).
static func stoa(kit: MeshKit, xf: Transform3D, length: float, depth: float, columns: int, col_h: float) -> Array[Vector3]:
	kit.xform = xf
	var step_h := 0.32
	kit.solid_box("limestone", Vector3(0, step_h / 2.0 - 0.4, -depth / 2.0), Vector3(length + 0.6, step_h + 0.8, depth + 0.6), ["bottom"])
	var floor_y := step_h
	var top := floor_y + col_h
	var eave := top + 0.94
	var ridge := eave + 1.05
	var rear := ridge - 1.05 * 0.6 / (depth + 0.6)
	kit.solid_box("limestone", Vector3(0, (floor_y + rear) / 2.0, -depth + 0.3), Vector3(length, rear - floor_y, 0.6), ["bottom"],
			{"pz": "plaster"})
	kit.box("wood", Vector3(0, rear + (ridge - rear) * 0.5, -depth + 0.3), Vector3(length, ridge - rear, 0.6), ["bottom"])
	for sx: float in [1.0, -1.0]:
		kit.solid_box("limestone", Vector3(sx * (length / 2.0 - 0.3), (floor_y + top) / 2.0, -depth / 2.0 - 0.3),
				Vector3(0.6, col_h, depth - 1.8), ["bottom"], {"px": "plaster", "nx": "plaster"})
		# Close the sloping space above the side wall on both faces.
		for face: float in [1.0, -1.0]:
			var x := sx * (length / 2.0 - 0.3) + face * 0.3
			var z0 := -0.5 if face > 0 else -depth + 0.6
			var z1 := -depth + 0.6 if face > 0 else -0.5
			var h0 := lerpf(eave, ridge, (0.6 - z0) / (depth + 0.6))
			var h1 := lerpf(eave, ridge, (0.6 - z1) / (depth + 0.6))
			kit.quad("plaster", Vector3(x, top, z0), Vector3(x, top, z1),
					Vector3(x, h1, z1), Vector3(x, h0, z0))
		kit.box("limestone", Vector3(sx * (length / 2.0 - 0.3), top - 0.12, -0.87),
				Vector3(0.62, 0.24, 0.76), [])
	# architrave + frieze band
	kit.box("limestone", Vector3(0, top + 0.25, -0.1), Vector3(length + 0.2, 0.5, 0.9), [])
	kit.box("plaster", Vector3(0, top + 0.72, -0.1), Vector3(length + 0.2, 0.44, 0.85), ["bottom"])
	# The tile layer has a continuous timber bed and a projecting lip.
	var hl := length / 2.0 + 0.4
	var a := Vector3(-hl, eave, 0.6)
	var b := Vector3(hl, eave, 0.6)
	var c := Vector3(hl, ridge, -depth)
	var d := Vector3(-hl, ridge, -depth)
	var lift := Vector3.UP * 0.12
	kit.quad("roof", a + lift, b + lift, c + lift, d + lift)
	kit.quad("wood", b, a, d, c)
	for pair: Array in [[a, b], [b, c], [c, d], [d, a]]:
		kit.quad("roof", pair[0], pair[1], pair[1] + lift, pair[0] + lift)
	kit.box("limestone", Vector3(0, eave - 0.015, -0.05), Vector3(length + 0.54, 0.17, 1.12), [])
	for i in columns * 2 - 1:
		var x := -length / 2.0 + 0.7 + i * (length - 1.4) / (columns * 2 - 2)
		Props.beam_chain(kit, "wood", [Vector3(x, eave + 0.085, -0.45), Vector3(x, ridge - 0.17, -depth + 0.5)], 0.2)
	kit.xform = Transform3D.IDENTITY
	var cols: Array[Vector3] = []
	for i in columns:
		cols.append(Vector3(-length / 2.0 + 0.7 + i * (length - 1.4) / (columns - 1), floor_y, -0.1))
	return cols


## Small temple "in antis": cella walls with two columns between the antae,
## pediment roof. Local +z is the front. Returns the two column positions.
static func naiskos(kit: MeshKit, xf: Transform3D, w: float, d: float, col_h: float) -> Array[Vector3]:
	kit.xform = xf
	var base := 0.5
	kit.solid_box("limestone", Vector3(0, base / 2.0 - 0.3, -d / 2.0), Vector3(w + 0.8, base + 0.6, d + 0.8), ["bottom"])
	# crepidoma: two more steps around the top one, three in all
	for i in 2:
		var grow := 0.8 + 0.6 * (i + 1)
		var h := base - 0.17 * (i + 1)
		kit.solid_box("limestone", Vector3(0, h / 2.0 - 0.3, -d / 2.0), Vector3(w + grow, h + 0.6, d + grow), ["bottom"])
	var top := base + col_h
	var t := 0.45
	var porch := 1.6
	for sx: float in [1.0, -1.0]:
		kit.solid_box("limestone", Vector3(sx * (w / 2.0 - t / 2.0), (base + top) / 2.0, -d / 2.0), Vector3(t, col_h, d), ["bottom"],
				{"px": "plaster", "nx": "plaster"} if sx > 0 else {"px": "plaster", "nx": "plaster"})
	kit.solid_box("limestone", Vector3(0, (base + top) / 2.0, -d + t / 2.0), Vector3(w, col_h, t), ["bottom"])
	# front wall of the cella with a dark doorway
	var fz := -porch
	var side := (w - 1.4) / 2.0 - t
	for sx: float in [1.0, -1.0]:
		kit.solid_box("plaster", Vector3(sx * (0.7 + side / 2.0), (base + top) / 2.0, fz), Vector3(side, col_h, t), ["bottom"])
	kit.box("plaster", Vector3(0, top - 0.5, fz), Vector3(1.4, 1.0, t), ["bottom"])
	# the doors stand open, folded back against the cella's front wall inside
	for sx: float in [1.0, -1.0]:
		kit.box("door", Vector3(sx * 0.95, (base + top - 1.0) / 2.0, fz - t / 2.0 - 0.05), Vector3(0.5, top - 1.0 - base, 0.06), [])
	kit.box("limestone", Vector3(0, top + 0.22, -d / 2.0), Vector3(w + 0.2, 0.44, d + 0.2), ["bottom"])
	# painted frieze band across the front
	kit.box("redfigure", Vector3(0, top + 0.22, 0.111), Vector3(w + 0.1, 0.3, 0.02), ["bottom", "top"])
	kit.xform = xf * Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(0, top + 0.44, -d / 2.0))
	kit.gable_roof("roof", "plaster", d + 0.2, w + 0.2, 1.0, 0.35, "wood", true)
	# acroteria: a palmette at the apex and at the corners of the front gable
	kit.xform = xf
	var ridge := top + 0.44 + 1.0
	kit.box("clay", Vector3(0, ridge + 0.22, 0.12), Vector3(0.18, 0.45, 0.08), [])
	kit.box("clay", Vector3(0, ridge + 0.38, 0.12), Vector3(0.36, 0.14, 0.08), [])
	for sx: float in [1.0, -1.0]:
		kit.box("clay", Vector3(sx * (w / 2.0 + 0.2), top + 0.6, 0.12), Vector3(0.14, 0.32, 0.08), [])
	kit.xform = Transform3D.IDENTITY
	return [Vector3(-0.75, base, -0.1), Vector3(0.75, base, -0.1)] as Array[Vector3]


const RIDGE_LIFT := 0.13
const TILE_SHADES := [Color.WHITE, Color(0.82, 0.73, 0.69), Color(1.09, 1.13, 1.07),
	Color(0.94, 0.81, 0.74), Color(0.91, 0.97, 1.08)]


static func _tiled_roof(kit: MeshKit, w: float, d: float, opts: Dictionary) -> void:
	var rise := minf(d * 0.22, 1.4)
	var seed_value: int = opts.get("seed", 0)
	kit.color = TILE_SHADES[posmod(hash(seed_value), TILE_SHADES.size())]
	kit.gable_roof("house_tiles", "plaster", w, d, rise, 0.4)
	var trim: MeshKit = opts.get("roof_trim", kit)
	var keep := trim.xform
	trim.xform = kit.xform
	trim.color = kit.color
	_ridge(trim, w * 0.5 + 0.4, rise)
	trim.color = Color.WHITE
	_eaves(trim, w, d, rise)
	if opts.get("tile_ends", false) or opts.has("sill"):
		_cover_ends(trim, w, d, rise)
	trim.xform = keep
	kit.color = Color.WHITE


## Run short overlapping covers along the ridge. Their skirts sink into
## both slopes, even on the steepest house.
static func _ridge(k: MeshKit, half: float, rise: float) -> void:
	var count := roundi(half * 2 / 0.66)
	var section := [Vector2(0.158, -0.081), Vector2(0.114, 0.078), Vector2(0, RIDGE_LIFT),
		Vector2(-0.114, 0.078), Vector2(-0.158, -0.081)]
	var shade := k.color
	for i in count:
		var left := lerpf(-half, half, float(i) / count)
		var right := lerpf(-half, half, float(i + 1) / count)
		k.color = shade * (Color(0.87, 0.84, 0.79) if i % 3 == 0 else Color.WHITE)
		for j in 4:
			var a: Vector2 = section[j]
			var b: Vector2 = section[j + 1]
			var p := Vector3(left, rise + a.y, a.x)
			var q := Vector3(left, rise + b.y, b.x)
			var across := Vector3(right - left, -0.021, 0)
			k.quad("clay", p, p + across, q + across, q)
			var lip := Vector3.DOWN * 0.022
			if i > 0:
				k.quad("clay", p, q, q + lip, p + lip)
			if i == 0:
				k.tri("clay", p, q, Vector3(left, rise - 0.081, 0), Vector2.ZERO, Vector2.RIGHT, Vector2.UP)
			if i == count - 1:
				k.tri("clay", q + across, p + across, Vector3(right, rise - 0.102, 0), Vector2.ZERO, Vector2.RIGHT, Vector2.UP)
	k.color = shade


## The curved tile ends line up with the cover strips of house_tiles.
static func _cover_ends(k: MeshKit, w: float, d: float, rise: float) -> void:
	var half := w / 2 + 0.4
	var edge := d / 2 + 0.4
	var pitch := 2.0 * rise / d
	var count := MeshKit.tile_columns(w + 0.8)
	var spacing := (w + 0.8) / count
	var y := -pitch * 0.4
	for i in count:
		var x := -half + (i + 0.15625) * spacing
		var centre := Vector3(x, y - 0.016, edge + 0.041)
		var up := Vector3(0, pitch, -1) * 0.28
		for j in 3:
			var a := PI * j / 3.0
			var b := PI * (j + 1) / 3.0
			var p := centre + Vector3(0.055 * cos(a), 0.061 * sin(a), 0)
			var q := centre + Vector3(0.055 * cos(b), 0.061 * sin(b), 0)
			k.quad("clay", q, p, p + up, q + up)
			k.tri("dark", centre, p, q, Vector2.ZERO, Vector2.RIGHT, Vector2.UP)


static func _eaves(k: MeshKit, w: float, d: float, rise: float) -> void:
	var half := w / 2 + 0.4
	var edge := d / 2 + 0.4
	var y := -rise * 0.8 / d
	for side: float in [-1, 1]:
		k.box("wood", Vector3(0, y - 0.068, side * (edge - 0.062)), Vector3(half * 2, 0.135, 0.112), ["top"])
		for sx: float in [-1, 1]:
			var x := (half - 0.052) * sx
			Props.beam_chain(k, "wood", [Vector3(x, rise - 0.074, 0), Vector3(x, y - 0.074, edge * side)], 0.111)
		var beams := ceili(w / 0.97)
		for i in beams:
			k.box("wood", Vector3(w * ((i + 0.5) / beams - 0.5), y - 0.144, side * (edge - 0.24)),
				Vector3(0.116, 0.14, 0.47), ["top", "nz" if side > 0 else "pz"])


static func _parapet(k: MeshKit, xf: Transform3D, w: float, d: float, h: float) -> void:
	var keep := k.xform
	k.xform = xf
	for side: float in [-1, 1]:
		k.box("limestone", Vector3(0, h + 0.33, -d / 2 + side * (d / 2 - 0.12)), Vector3(w + 0.06, 0.085, 0.31), ["bottom"])
		k.box("limestone", Vector3(side * (w / 2 - 0.12), h + 0.33, -d / 2), Vector3(0.31, 0.085, d - 0.55), ["bottom"])
		var end := Vector3(side * (w / 2 - 0.58), h + 0.024, 0.21)
		k.box("clay", end, Vector3(0.24, 0.057, 0.48), [])
		for s: float in [-1, 1]:
			k.box("clay", end + Vector3(0.09 * s, 0.053, 0), Vector3(0.053, 0.081, 0.48), [])
	k.xform = keep


## Gaps in the street-facing slope of a gable roof where tiles have slipped:
## the battens show through. Same frame as gable_roof (ridge at y = h, z = 0,
## the slope runs down to the eave at +z). Patches lie a hair above the tiles.
static func missing_tiles(kit: MeshKit, w: float, d: float, h: float, overhang: float, count: int, seed: int) -> void:
	if count <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var hw := w / 2.0 + overhang
	var od := d / 2.0 + overhang
	var drop := -h * overhang / (d / 2.0)
	var on_slope := func(u: float, v: float) -> Vector3:
		# u across the roof (-1..1), v from the eave (0) to the ridge (1)
		var p := Vector3(u * hw, lerpf(drop, h, v), lerpf(od, 0.0, v))
		return p + Vector3(0, 0.03, 0.01)
	for i in count:
		var u := rng.randf_range(-0.7, 0.6)
		var v := rng.randf_range(0.2, 0.7)
		var du := rng.randf_range(0.35, 0.6) / hw
		var dv := rng.randf_range(0.18, 0.3)
		# the dark gap under the tiles, crossed by two pale battens
		kit.quad("dark", on_slope.call(u, v), on_slope.call(u + du, v), on_slope.call(u + du, v + dv), on_slope.call(u, v + dv))
		for b: float in [0.3, 0.7]:
			var vb := v + dv * b
			var lift := Vector3(0, 0.01, 0)
			kit.quad("wood", on_slope.call(u, vb) + lift, on_slope.call(u + du, vb) + lift,
					on_slope.call(u + du, vb + 0.035) + lift, on_slope.call(u, vb + 0.035) + lift)


## Stepped altar, fire on top. Local origin at ground center.
static func altar(kit: MeshKit, xf: Transform3D) -> void:
	kit.xform = xf
	kit.solid_box("limestone", Vector3(0, 0.1, 0), Vector3(2.6, 0.2, 1.8), ["bottom"])
	kit.solid_box("limestone", Vector3(0, 0.55, 0), Vector3(2.0, 0.7, 1.2), ["bottom"], {"pz": "plaster", "nz": "plaster"})
	kit.box("limestone", Vector3(0, 0.98, 0), Vector3(2.2, 0.16, 1.35), ["bottom"])
	for sx: float in [1.0, -1.0]:
		kit.box("limestone", Vector3(sx * 0.95, 1.12, 0), Vector3(0.3, 0.14, 1.35), ["bottom"])
	kit.box("dark", Vector3(0, 1.08, 0), Vector3(1.2, 0.03, 0.8), ["bottom"])
	kit.xform = Transform3D.IDENTITY


## Merchant stall: table on trestles and four posts. Cloth has its own local frame.
static func stall(kit: MeshKit, xf: Transform3D) -> void:
	kit.xform = xf
	kit.solid_box("wood", Vector3(0, 0.85, 0), Vector3(2.6, 0.08, 1.0), [])
	for sx: float in [1.0, -1.0]:
		kit.box("wood", Vector3(sx * 1.1, 0.42, 0), Vector3(0.1, 0.84, 0.8), [])
	for p: Vector3 in [Vector3(-1.5, 0, 0.75), Vector3(1.5, 0, 0.75), Vector3(-1.5, 0, -0.95), Vector3(1.5, 0, -0.95)]:
		var h := 2.35 if p.z > 0 else 2.75
		kit.solid_box("wood", p + Vector3(0, h / 2.0, 0), Vector3(0.12, h, 0.12), [])
	kit.xform = Transform3D.IDENTITY


## v=0 and 1 sit on the two rails. The same sheet continues over the front rail.
static func market_canopy() -> MeshInstance3D:
	var kit := MeshKit.new()
	var rows := [-0.12, 0.0, 0.25, 0.5, 0.75, 1.0, 1.16, 1.4]
	for i in 14:
		for j in rows.size() - 1:
			var pts := PackedVector3Array()
			var uv := PackedVector2Array()
			for corner: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]:
				var u := (i + corner.x) / 14.0
				var v: float = rows[j + corner.y]
				var fold := sin(PI * u * 7.0)
				var sag := sin(PI * clampf(v, 0.0, 1.0))
				var z := -0.95 + 1.7 * v
				var y := 2.3 + (1.05 - z) * 0.5 / 2.2
				y -= sag * (0.18 + 0.035 * fold + 0.05 * sin(PI * u))
				if v < 0.0:
					y -= 0.11
				elif v > 1.0:
					y -= 0.06
					if v > 1.2:
						z = 1.06 + 0.028 * fold
						y = 2.01 - 0.055 * absf(fold) + 0.025 * sin(3.0 * PI * u)
				pts.append(Vector3(3.5 * u - 1.75, y, z))
				uv.append(Vector2(u, v))
			kit.quad("banner_red", pts[0], pts[1], pts[2], pts[3], uv)
			uv.reverse()
			kit.quad("banner_red", pts[3], pts[2], pts[1], pts[0], uv)
	var cloth := MeshInstance3D.new()
	cloth.name = "MarketCanopy"
	cloth.mesh = kit.commit()
	cloth.extra_cull_margin = 0.3
	var mat := cloth.mesh.surface_get_material(0).duplicate() as ShaderMaterial
	mat.set_shader_parameter("canopy", true)
	cloth.material_override = mat
	return cloth


## A warp-weighted loom standing against a wall: two uprights, the top beam, the
## cloth beam with the woven web rolled on it, the warp hanging in front of both
## and a row of clay weights pulling it taut - the loom Greek women actually
## used, and the one the house of Myrto already has inside.
static func loom(kit: MeshKit, xf: Transform3D) -> void:
	kit.xform = xf
	for s: float in [-1.0, 1.0]:
		kit.box("wood", Vector3(s * 0.52, 1.0, 0), Vector3(0.09, 2.0, 0.09), ["bottom"])
	kit.box("wood", Vector3(0, 1.98, 0), Vector3(1.14, 0.12, 0.12), ["bottom"])   # top beam
	kit.box("wood", Vector3(0, 1.12, 0.16), Vector3(1.06, 0.09, 0.12), ["bottom"])  # cloth beam
	kit.box("wood", Vector3(0, 1.42, 0.2), Vector3(1.0, 0.06, 0.06), ["bottom"])    # heddle bar
	# the web rolled on the cloth beam
	kit.lathe("cloth", PackedVector2Array([Vector2(0.0, -0.07), Vector2(0.1, -0.03), Vector2(0.1, 0.05), Vector2(0.0, 0.09)]),
			8, Vector3(0, 1.12, 0.24), 1.0, true)
	# the warp: threads from the top beam down past the beams to the weights
	for i in 7:
		var x := -0.36 + i * 0.12
		kit.box("cloth", Vector3(x, 1.1, 0.13), Vector3(0.02, 1.7, 0.02), ["bottom"])
	# clay weights on the loose ends
	for i in 6:
		var x := -0.3 + i * 0.12
		kit.box("clay", Vector3(x, 0.22, 0.13), Vector3(0.08, 0.11, 0.05), [])
	kit.xform = Transform3D.IDENTITY


## A half-woven basket and the withies beside it: what a man sits down to do in
## the doorway.
static func basket_work(kit: MeshKit, xf: Transform3D) -> void:
	kit.xform = xf
	kit.lathe("basket", PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.2, 0.12), Vector2(0.22, 0.22)]), 8,
			Vector3(0, 0, 0), 2.0, true, "basket")
	for i in 5:
		kit.box("basket", Vector3(-0.28 + i * 0.05, 0.02, 0.22), Vector3(0.02, 0.02, 0.34), [])
	kit.xform = Transform3D.IDENTITY


## A well head on its own, for a lane that has none: stone curb, two posts, the
## cross beam and the pulley, a rope hanging into the shaft, and the stones round
## the mouth darkened by spilled water. The carrier at it is somebody else's
## business - Life owns the one with the round.
static func well_head(kit: MeshKit, at: Vector3) -> void:
	kit.lathe("limestone", PackedVector2Array([Vector2(0.6, 0.0), Vector2(0.62, 0.12), Vector2(0.54, 0.2),
			Vector2(0.54, 0.74), Vector2(0.62, 0.8), Vector2(0.6, 0.86)]), 10, at, 2.0, false, "dark", true)
	kit.solid_box("limestone", at + Vector3(0, 0.43, 0), Vector3(0.9, 0.86, 0.9), ["bottom"])
	for sx: float in [-0.78, 0.78]:
		kit.solid_box("wood", at + Vector3(sx, 1.1, 0), Vector3(0.12, 2.2, 0.12), ["bottom"])
	kit.box("wood", at + Vector3(0, 2.15, 0), Vector3(1.8, 0.12, 0.12), [])
	kit.xform = Transform3D(Basis(Vector3.FORWARD, PI / 2.0), at + Vector3(0, 1.98, 0))
	kit.lathe("wood", PackedVector2Array([Vector2(0.14, -0.04), Vector2(0.14, 0.04)]), 8, Vector3.ZERO, 1.0, false, "wood", true)
	kit.xform = Transform3D.IDENTITY
	kit.box("cloth", at + Vector3(0, 1.4, -0.12), Vector3(0.03, 1.2, 0.03), [])  # the rope down the shaft
	kit.box("dark", at + Vector3(0, 0.01, 0.75), Vector3(1.0, 0.02, 0.5), [])      # the wet stones about it


static func bench(kit: MeshKit, xf: Transform3D, length: float) -> void:
	kit.xform = xf
	kit.solid_box("limestone", Vector3(0, 0.42, 0), Vector3(length, 0.14, 0.5), ["bottom"])
	for sx: float in [1.0, -1.0]:
		kit.box("limestone", Vector3(sx * (length / 2.0 - 0.3), 0.18, 0), Vector3(0.3, 0.36, 0.42), ["bottom"])
	kit.xform = Transform3D.IDENTITY


## A garden flower in a terracotta pot: what a Greek house really had by its door
## instead of a flower bed. The pot is a clay lathe with earth showing at the
## mouth and a clump of one garden flower growing out of it.
## kind: "rose", "violet" or "lily" (Flora.COLOURS).
static func flower_pot(kit: MeshKit, at: Vector3, kind: String, rng: RandomNumberGenerator) -> void:
	var prev := kit.xform
	var pc := kit.color
	kit.xform = Transform3D.IDENTITY
	kit.color = Color(1, 1, 1)
	kit.lathe("clay", PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.085, 0.0), Vector2(0.1, 0.06),
			Vector2(0.095, 0.13), Vector2(0.125, 0.19), Vector2(0.115, 0.2), Vector2(0.1, 0.19)]), 8, at)
	kit.lathe("earth", PackedVector2Array([Vector2(0.0, 0.185), Vector2(0.1, 0.185)]), 8, at)
	kit.color = pc
	kit.xform = prev
	Flora.clump(kit, at + Vector3(0, 0.18, 0), kind, 0.62, rng)


## A bed of garden flowers in a yard: four low stone slabs for a kerb, earth
## inside and three clumps of one flower. Local frame: the bed runs along x,
## centred on the origin, standing on the ground. Not a formal parterre - the
## Greek yard's small patch. Returns the bed's length so callers can keep clear.
static func flower_bed(kit: MeshKit, xf: Transform3D, kind: String, rng: RandomNumberGenerator,
		w: float = 1.1, d: float = 0.55) -> float:
	var prev := kit.xform
	var pc := kit.color
	kit.xform = xf
	kit.color = Color(1, 1, 1)
	var kerb := 0.09
	var h := 0.16
	kit.box("limestone", Vector3(0, h * 0.5 - 0.02, d * 0.5 - kerb * 0.5), Vector3(w, h, kerb), ["bottom"])
	kit.box("limestone", Vector3(0, h * 0.5 - 0.02, -d * 0.5 + kerb * 0.5), Vector3(w, h, kerb), ["bottom"])
	kit.box("limestone", Vector3(w * 0.5 - kerb * 0.5, h * 0.5 - 0.02, 0), Vector3(kerb, h, d - kerb * 2.0), ["bottom"])
	kit.box("limestone", Vector3(-w * 0.5 + kerb * 0.5, h * 0.5 - 0.02, 0), Vector3(kerb, h, d - kerb * 2.0), ["bottom"])
	kit.box("earth", Vector3(0, 0.115, 0), Vector3(w - kerb * 2.0, 0.03, d - kerb * 2.0), ["bottom"])
	kit.color = pc
	kit.xform = Transform3D.IDENTITY
	for i in 3:
		var lx := (float(i) - 1.0) * w * 0.28 + rng.randf_range(-0.05, 0.05)
		var lz := rng.randf_range(-d * 0.16, d * 0.16)
		Flora.clump(kit, xf * Vector3(lx, 0.13, lz), kind, 0.72, rng)
	return w


## Fallen column drum lying on its side.
static func drum(kit: MeshKit, xf: Transform3D, r: float, length: float) -> void:
	kit.xform = xf * Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(length / 2.0, r * 0.92, 0))
	kit.lathe("column", PackedVector2Array([Vector2(r, 0), Vector2(r, length)]), 8, Vector3.ZERO, 1.0, false, "limestone", true)
	kit.xform = xf
	kit.add_collider(Vector3(0, r * 0.9, 0), Vector3(length, r * 1.8, r * 1.8))
	kit.xform = Transform3D.IDENTITY


## Standing stele with an inscription face on +z.
static func stele(kit: MeshKit, xf: Transform3D) -> void:
	kit.xform = xf
	kit.solid_box("limestone", Vector3(0, 0.15, 0), Vector3(1.0, 0.3, 0.6), ["bottom"])
	kit.box("limestone", Vector3(0, 1.05, 0), Vector3(0.8, 1.5, 0.22), ["bottom", "pz"])
	# Inscribed band at the top: the texture is 2:1, so the band is 0.8 x 0.4 m.
	kit.quad("limestone", Vector3(-0.4, 0.3, 0.11), Vector3(0.4, 0.3, 0.11), Vector3(0.4, 1.36, 0.11), Vector3(-0.4, 1.36, 0.11))
	kit.quad("inscription", Vector3(-0.4, 1.36, 0.11), Vector3(0.4, 1.36, 0.11), Vector3(0.4, 1.76, 0.11), Vector3(-0.4, 1.76, 0.11),
			PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))
	# small pediment crown
	kit.box("limestone", Vector3(0, 1.86, 0), Vector3(0.9, 0.12, 0.28), ["bottom"])
	kit.tri("limestone", Vector3(-0.45, 1.92, 0.14), Vector3(0.45, 1.92, 0.14), Vector3(0, 2.15, 0.14),
			Vector2(0, 0), Vector2(1, 0), Vector2(0.5, -0.3))
	kit.xform = xf
	kit.add_collider(Vector3(0, 1.0, 0), Vector3(0.8, 2.0, 0.3))
	kit.xform = Transform3D.IDENTITY


## A mantle figure on its plinth, facing +z. Greek cities stood these around their
## squares and temples: most honorific statues were bronze, the marble ones were
## the costly exception (the goddess from the acropolis of Panticapaeum was marble).
## opts: h (figure height, m), mat ("bronze"/"column"), helmet (Corinthian, bool),
## plinth (base height, m), arm ("down"/"up"/"spear").
## Returns the total height of plinth and figure, for tests and layout.
##
## Proportions are the whole job here: a head narrower than a tenth of the height
## and a straight column of a body read as a post, not as a person, at any
## distance the player sees them.
static func statue(kit: MeshKit, xf: Transform3D, opts: Dictionary = {}) -> float:
	var h: float = opts.get("h", 1.7)
	var mat: String = opts.get("mat", "bronze")
	var plinth: float = opts.get("plinth", 0.38)
	var y := plinth
	kit.xform = xf
	# plinth: a foot block under a cap, cut in two mouldings, wider than the skirt
	kit.solid_box("limestone", Vector3(0, plinth * 0.22, 0), Vector3(h * 0.46, plinth * 0.44, h * 0.46), ["bottom"])
	kit.solid_box("limestone", Vector3(0, plinth * 0.72, 0), Vector3(h * 0.38, plinth * 0.56, h * 0.38), ["bottom"])
	# the fall of the mantle: a flared skirt from the feet to the waist
	kit.lathe(mat, PackedVector2Array([
		Vector2(h * 0.20, y), Vector2(h * 0.195, y + h * 0.04),
		Vector2(h * 0.155, y + h * 0.34), Vector2(h * 0.125, y + h * 0.62)]),
		10, Vector3.ZERO, 1.0, true, mat)
	# chest, then shoulders wider than the waist: the first thing the eye reads
	kit.box(mat, Vector3(0, y + h * 0.71, 0), Vector3(h * 0.26, h * 0.19, h * 0.19), ["bottom"])
	kit.box(mat, Vector3(0, y + h * 0.815, 0), Vector3(h * 0.34, h * 0.07, h * 0.21), ["bottom"])
	# arms: one hangs, the other answers the option
	var arm := String(opts.get("arm", "down"))
	for sx: float in [-1.0, 1.0]:
		if sx > 0.0 and arm == "up":
			kit.box(mat, Vector3(h * 0.16, y + h * 0.88, 0), Vector3(h * 0.10, h * 0.30, h * 0.13), ["bottom"])
		elif sx > 0.0 and arm == "spear":
			kit.box(mat, Vector3(h * 0.16, y + h * 0.71, h * 0.03), Vector3(h * 0.10, h * 0.34, h * 0.12), ["bottom"])
		else:
			kit.box(mat, Vector3(h * 0.16 * sx, y + h * 0.68, 0), Vector3(h * 0.10, h * 0.36, h * 0.13), ["bottom"])
	# neck, head, hair: the head is a seventh of the figure, not a tenth
	kit.box(mat, Vector3(0, y + h * 0.865, 0), Vector3(h * 0.07, h * 0.04, h * 0.07), ["bottom"])
	kit.box(mat, Vector3(0, y + h * 0.935, h * 0.005), Vector3(h * 0.125, h * 0.13, h * 0.13), ["bottom"])
	kit.box(mat, Vector3(0, y + h * 0.995, -h * 0.01), Vector3(h * 0.145, h * 0.06, h * 0.145), ["bottom"])
	if bool(opts.get("helmet", false)):
		# Corinthian helmet: dome over the brow, cheek pieces, crest front to back
		kit.box(mat, Vector3(0, y + h * 1.03, 0), Vector3(h * 0.15, h * 0.05, h * 0.16), ["bottom"])
		for sx: float in [-1.0, 1.0]:
			kit.box(mat, Vector3(h * 0.06 * sx, y + h * 0.965, h * 0.02), Vector3(h * 0.03, h * 0.10, h * 0.10), ["bottom"])
		kit.box(mat, Vector3(0, y + h * 1.075, -h * 0.01), Vector3(h * 0.03, h * 0.05, h * 0.20), ["bottom"])
	if arm == "spear":
		kit.box("wood", Vector3(h * 0.21, y + h * 0.72, h * 0.03), Vector3(0.03, h * 1.0, 0.03), [])
	kit.xform = xf
	kit.add_collider(Vector3(0, (plinth + h) * 0.5, 0), Vector3(h * 0.42, plinth + h, h * 0.34))
	kit.xform = Transform3D.IDENTITY
	return plinth + h * 1.10


## Herm: a square pillar with a bearded head and stubs of shoulders, the oldest
## piece of Greek garden furniture there is. Faces +z, returns its height.
static func herm(kit: MeshKit, xf: Transform3D, h: float = 1.5) -> float:
	var w := h * 0.22
	kit.xform = xf
	kit.solid_box("limestone", Vector3(0, h * 0.05, 0), Vector3(w * 1.8, h * 0.1, w * 1.8), ["bottom"])
	kit.solid_box("column", Vector3(0, h * 0.5, 0), Vector3(w, h * 0.8, w), ["bottom"])
	kit.box("column", Vector3(0, h * 0.92, 0), Vector3(w * 1.5, h * 0.05, w * 1.1), ["bottom"])   # shoulders
	kit.box("column", Vector3(0, h * 1.03, 0), Vector3(w * 0.85, h * 0.16, w * 0.85), ["bottom"])  # head
	kit.box("column", Vector3(0, h * 0.96, w * 0.3), Vector3(w * 0.9, h * 0.12, w * 0.4), ["bottom"])  # beard
	kit.xform = xf
	kit.add_collider(Vector3(0, h * 0.5, 0), Vector3(w * 1.4, h, w * 1.4))
	kit.xform = Transform3D.IDENTITY
	return h * 1.11
