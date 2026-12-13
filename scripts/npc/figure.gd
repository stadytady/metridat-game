class_name Figure
extends RefCounted
## Rigid-segment low-poly person, the way PS1 games built characters: one mesh
## per body part hanging off a joint (Node3D), animated by rotating the joints.
## The parts are tapered (six-sided limbs, a torso wider at the shoulders),
## with hands, sandalled feet, a painted face and a look (LOOKS) of its own. Faces -Z. A positive X rotation swings a hanging limb forward, but
## tips an upright segment (chest, head) backwards: lean forward is negative X.

## joint name -> [parent, offset from parent, segment size, segment material, segment centre offset]
const RIG := {
	"pelvis": ["", Vector3(0, 0.92, 0), Vector3(0.32, 0.16, 0.2), "chiton", Vector3(0, 0, 0)],
	"chest": ["pelvis", Vector3(0, 0.08, 0), Vector3(0.36, 0.5, 0.21), "chiton", Vector3(0, 0.25, 0)],
	"head": ["chest", Vector3(0, 0.52, 0), Vector3(0.19, 0.23, 0.21), "skin", Vector3(0, 0.13, 0)],
	"l_shoulder": ["chest", Vector3(-0.23, 0.46, 0), Vector3(0.09, 0.3, 0.09), "skin", Vector3(0, -0.15, 0)],
	"l_elbow": ["l_shoulder", Vector3(0, -0.3, 0), Vector3(0.08, 0.28, 0.08), "skin", Vector3(0, -0.14, 0)],
	"r_shoulder": ["chest", Vector3(0.23, 0.46, 0), Vector3(0.09, 0.3, 0.09), "skin", Vector3(0, -0.15, 0)],
	"r_elbow": ["r_shoulder", Vector3(0, -0.3, 0), Vector3(0.08, 0.28, 0.08), "skin", Vector3(0, -0.14, 0)],
	"l_hip": ["pelvis", Vector3(-0.09, -0.06, 0), Vector3(0.13, 0.44, 0.14), "chiton", Vector3(0, -0.22, 0)],
	"l_knee": ["l_hip", Vector3(0, -0.44, 0), Vector3(0.1, 0.44, 0.1), "skin", Vector3(0, -0.22, 0)],
	"r_hip": ["pelvis", Vector3(0.09, -0.06, 0), Vector3(0.13, 0.44, 0.14), "chiton", Vector3(0, -0.22, 0)],
	"r_knee": ["r_hip", Vector3(0, -0.44, 0), Vector3(0.1, 0.44, 0.1), "skin", Vector3(0, -0.22, 0)],
}

## Pose angles in degrees, Vector3(x, y, z) per joint; missing joints stay 0.
const POSES := {
	"brush": {"chest": Vector3(-54, 0, 0), "head": Vector3(-4, 0, 0),
		"l_hip": Vector3(90, 0, 12), "l_knee": Vector3(-90, 0, 0), "r_knee": Vector3(-90, 0, 0),
		"l_shoulder": Vector3(27, 0, 0), "l_elbow": Vector3(39, 0, 0),
		"r_shoulder": Vector3(51, 0, -6), "r_elbow": Vector3(12, 0, 0)},
	"record": {"chest": Vector3(-8, 0, 0), "head": Vector3(-29, 0, 0),
		"l_shoulder": Vector3(18, 0, 10), "l_elbow": Vector3(85, 0, 0),
		"r_shoulder": Vector3(27, 0, -28), "r_elbow": Vector3(87, 0, 0)},
	"stand": {},
	# on a low stool, leaning over the wheel, hands forward on the clay
	# on a stool at the anvil: the left fist holds the punch upright on the die,
	# the right swings the hammer (Mint.hammer_lift adds the swing on top)
	"strike": {"chest": Vector3(-16, 0, 0), "head": Vector3(-24, 0, 0),
		"l_shoulder": Vector3(60, 0, 25), "l_elbow": Vector3(20, 0, 0), "r_shoulder": Vector3(10, 0, -40), "r_elbow": Vector3(48, 0, 0),
		"l_hip": Vector3(90, 0, 6), "r_hip": Vector3(90, 0, -6), "l_knee": Vector3(-95, 0, 0), "r_knee": Vector3(-95, 0, 0)},
	"potter": {"pelvis": Vector3(0, 0, 0), "chest": Vector3(-22, 0, 0), "head": Vector3(-12, 0, 0),
		"l_shoulder": Vector3(55, 0, 8), "r_shoulder": Vector3(55, 0, -8), "l_elbow": Vector3(35, 0, 0), "r_elbow": Vector3(35, 0, 0),
		"l_hip": Vector3(90, 0, 4), "r_hip": Vector3(90, 0, -4), "l_knee": Vector3(-95, 0, 0), "r_knee": Vector3(-95, 0, 0)},
	# squatting by the wheel, one arm on its rim
	"turner": {"chest": Vector3(-30, 0, 0), "head": Vector3(15, 0, 0),
		"r_shoulder": Vector3(70, 0, -10), "r_elbow": Vector3(20, 0, 0), "l_shoulder": Vector3(25, 0, 10), "l_elbow": Vector3(60, 0, 0),
		"l_hip": Vector3(115, 0, 10), "r_hip": Vector3(115, 0, -10), "l_knee": Vector3(-140, 0, 0), "r_knee": Vector3(-140, 0, 0)},
	# on a stone, mending the net spread over his knees
	# lying on the back on a fleece, the body tipped over the pelvis, arms by the sides
	"sleep": {"pelvis": Vector3(90, 0, 0), "head": Vector3(-12, 0, 0), "l_shoulder": Vector3(0, 0, 6), "r_shoulder": Vector3(0, 0, -6),
		"l_knee": Vector3(-8, 0, 0), "r_knee": Vector3(-8, 0, 0)},
	# kneeling by the bread oven, leaning in, one hand at the oven's mouth
	"baker": {"chest": Vector3(-30, 0, 0), "head": Vector3(-18, 0, 0),
		"r_shoulder": Vector3(70, 0, -6), "r_elbow": Vector3(15, 0, 0), "l_shoulder": Vector3(40, 0, 10), "l_elbow": Vector3(55, 0, 0),
		"l_hip": Vector3(25, 0, 6), "r_hip": Vector3(25, 0, -6), "l_knee": Vector3(-115, 0, 0), "r_knee": Vector3(-115, 0, 0)},
	# hugging an amphora against the chest
	"carry": {"chest": Vector3(4, 0, 0), "l_shoulder": Vector3(50, 0, 24), "r_shoulder": Vector3(50, 0, -14),
		"l_elbow": Vector3(70, 0, 0), "r_elbow": Vector3(70, 0, 0)},
	# running behind a hoop, the stick held out low in the right hand
	"hoop": {"chest": Vector3(-8, 0, 0), "head": Vector3(-6, 0, 0), "r_shoulder": Vector3(55, 0, -8), "r_elbow": Vector3(15, 0, 0),
		"l_shoulder": Vector3(-18, 0, 10), "l_elbow": Vector3(30, 0, 0)},
	# greeting a god: the right hand raised, palm out, the head lifted (votive reliefs)
	"adore": {"head": Vector3(10, 0, 0), "r_shoulder": Vector3(125, 0, -12), "r_elbow": Vector3(35, 0, 0),
		"l_shoulder": Vector3(8, 0, 6), "l_elbow": Vector3(12, 0, 0)},
	# an actor declaiming: one arm thrown out to the seats, a mask in the other hand
	"declaim": {"head": Vector3(8, 0, 0), "r_shoulder": Vector3(115, 0, -25), "r_elbow": Vector3(10, 0, 0),
		"l_shoulder": Vector3(40, 0, 12), "l_elbow": Vector3(75, 0, 0), "r_hip": Vector3(-10, 0, 0), "l_hip": Vector3(12, 0, 0)},
	# at a well, leaning over the curb, both hands on the rope
	"draw": {"chest": Vector3(-18, 0, 0), "head": Vector3(-10, 0, 0),
		"l_shoulder": Vector3(75, 0, 10), "r_shoulder": Vector3(75, 0, -10), "l_elbow": Vector3(35, 0, 0), "r_elbow": Vector3(35, 0, 0)},
	"mender": {"chest": Vector3(-28, 0, 0), "head": Vector3(-22, 0, 0),
		"l_shoulder": Vector3(20, 0, 10), "r_shoulder": Vector3(20, 0, -10), "l_elbow": Vector3(45, 0, 0), "r_elbow": Vector3(45, 0, 0),
		"l_hip": Vector3(80, 0, 10), "r_hip": Vector3(80, 0, -10), "l_knee": Vector3(-60, 0, 0), "r_knee": Vector3(-60, 0, 0)},
	# sitting on a stone gutting a fish on a board before the knees: bent over
	# it, the left hand pinning the fish, the right with the knife
	"gut": {"chest": Vector3(-36, 0, 0), "head": Vector3(-24, 0, 0),
		"l_shoulder": Vector3(40, 0, 12), "l_elbow": Vector3(42, 0, 0), "r_shoulder": Vector3(36, 0, -14), "r_elbow": Vector3(54, 0, 0),
		"l_hip": Vector3(80, 0, 10), "r_hip": Vector3(80, 0, -10), "l_knee": Vector3(-70, 0, 0), "r_knee": Vector3(-70, 0, 0)},
	# walking upright: the stride itself comes from step_motion()
	"walk": {"chest": Vector3(-4, 0, 0), "head": Vector3(-8, 0, 0)},
	# spinning standing: the distaff in the crook of the left arm, wool up by the
	# shoulder; the right hand before the belly, twirling the thread
	"spin": {"head": Vector3(-12, 0, 0), "l_shoulder": Vector3(30, 0, 12), "l_elbow": Vector3(100, 0, 0),
		"r_shoulder": Vector3(28, 0, -10), "r_elbow": Vector3(45, 0, 0)},
	# bent over the woodpile, gathering an armful of split logs
	"pick": {"chest": Vector3(-55, 0, 0), "head": Vector3(10, 0, 0),
		"l_shoulder": Vector3(70, 0, 8), "r_shoulder": Vector3(70, 0, -8), "l_elbow": Vector3(10, 0, 0), "r_elbow": Vector3(10, 0, 0),
		"l_hip": Vector3(25, 0, 0), "r_hip": Vector3(25, 0, 0), "l_knee": Vector3(-30, 0, 0), "r_knee": Vector3(-30, 0, 0)},
	# kneeling at the kiln's stoking mouth, pushing the logs in with both hands
	"stoke": {"chest": Vector3(-35, 0, 0), "head": Vector3(-10, 0, 0),
		"l_shoulder": Vector3(80, 0, 6), "r_shoulder": Vector3(80, 0, -6), "l_elbow": Vector3(15, 0, 0), "r_elbow": Vector3(15, 0, 0),
		"l_hip": Vector3(25, 0, 6), "r_hip": Vector3(25, 0, -6), "l_knee": Vector3(-115, 0, 0), "r_knee": Vector3(-115, 0, 0)},
	# sitting on the edge of a low seat, chin on one hand, the other forearm on
	# the knee: the thigh rises 110 deg to a knee above the seat, the shin drops
	# forward to the floor
	"sit_think": {"chest": Vector3(-22, 0, 0), "head": Vector3(-8, 0, 0),
		"r_shoulder": Vector3(75, 0, -8), "r_elbow": Vector3(115, 0, 0), "l_shoulder": Vector3(40, 0, 8), "l_elbow": Vector3(35, 0, 0),
		"l_hip": Vector3(110, 0, 6), "r_hip": Vector3(110, 0, -6), "l_knee": Vector3(-80, 0, 0), "r_knee": Vector3(-80, 0, 0)},
	# walking with a hydria on the head, steadied by the raised left hand, as on
	# the fountain-house vases
	"head_carry": {"head": Vector3(-2, 0, 0), "l_shoulder": Vector3(165, 0, -14), "l_elbow": Vector3(35, 0, 0),
		"r_shoulder": Vector3(4, 0, -4)},
	# tipping the hydria into a storage jar, both hands on it, leaning over
	"pour": {"chest": Vector3(-25, 0, 0), "head": Vector3(-15, 0, 0),
		"l_shoulder": Vector3(60, 0, 10), "r_shoulder": Vector3(60, 0, -10), "l_elbow": Vector3(40, 0, 0), "r_elbow": Vector3(40, 0, 0)},
	# stopped and thinking about the part: chin on the hand, eyes on the stones
	"think": {"chest": Vector3(-6, 0, 0), "head": Vector3(-14, 0, 0),
		"r_shoulder": Vector3(42, 0, -12), "r_elbow": Vector3(105, 0, 0), "l_shoulder": Vector3(8, 0, 6)},
	# sitting on the ground with the knees up and splayed, hands free in the lap:
	# the children in the square, and anyone else who sits down to play
	"sit": {"chest": Vector3(-10, 0, 0), "head": Vector3(-14, 0, 0),
		"l_hip": Vector3(78, 0, 20), "r_hip": Vector3(78, 0, -20), "l_knee": Vector3(-104, 0, 0), "r_knee": Vector3(-104, 0, 0),
		"l_shoulder": Vector3(26, 0, 12), "r_shoulder": Vector3(26, 0, -12), "l_elbow": Vector3(58, 0, 0), "r_elbow": Vector3(58, 0, 0)},
	# on a low stool at a warp-weighted loom: back straight, both hands up at the
	# warp, the knees tucked in under the cloth beam
	# astride a horse: thighs forward and wide round the barrel, shins hanging
	# down its flanks, hands low before the chest on the reins
	"ride": {"chest": Vector3(-6, 0, 0), "head": Vector3(-4, 0, 0),
		"l_shoulder": Vector3(38, 0, 8), "r_shoulder": Vector3(38, 0, -8),
		"l_elbow": Vector3(52, 0, 0), "r_elbow": Vector3(52, 0, 0),
		"l_hip": Vector3(62, 0, 32), "r_hip": Vector3(62, 0, -32), "l_knee": Vector3(-78, 0, 0), "r_knee": Vector3(-78, 0, 0)},
	# a barber standing over a seated man: the left hand on his head, the right
	# with the razor at his cheek (Crossroads strokes it on top of the pose)
	"shave": {"chest": Vector3(-20, 0, 0), "head": Vector3(-22, 0, 0),
		"l_shoulder": Vector3(50, 0, 24), "l_elbow": Vector3(55, 0, 0),
		"r_shoulder": Vector3(40, 0, -22), "r_elbow": Vector3(60, 0, 0)},
	# on a stool being shaved: back straight, the head tipped back to bare the
	# throat, hands on the knees
	"shaved": {"chest": Vector3(4, 0, 0), "head": Vector3(20, 0, 0),
		"l_shoulder": Vector3(22, 0, 8), "r_shoulder": Vector3(22, 0, -8), "l_elbow": Vector3(50, 0, 0), "r_elbow": Vector3(50, 0, 0),
		"l_hip": Vector3(88, 0, 6), "r_hip": Vector3(88, 0, -6), "l_knee": Vector3(-90, 0, 0), "r_knee": Vector3(-90, 0, 0)},
	"weave": {"chest": Vector3(-8, 0, 0), "head": Vector3(-10, 0, 0),
		"l_shoulder": Vector3(74, 0, 12), "r_shoulder": Vector3(74, 0, -12),
		"l_elbow": Vector3(34, 0, 0), "r_elbow": Vector3(34, 0, 0),
		"l_hip": Vector3(84, 0, 10), "r_hip": Vector3(84, 0, -10), "l_knee": Vector3(-88, 0, 0), "r_knee": Vector3(-88, 0, 0)},
}

## Pelvis height for a pose (seated figures sit on something low).
## (The rider's "ride" sits on a horse: Rider puts the pelvis on its back.)
const SEAT := {"stand": 0.92, "potter": 0.46, "turner": 0.32, "mender": 0.4, "sleep": 0.12, "baker": 0.5, "carry": 0.92, "hoop": 0.92, "adore": 0.92, "declaim": 0.92, "draw": 0.92,
	"walk": 0.92, "think": 0.92, "spin": 0.92, "pick": 0.86, "stoke": 0.5, "sit_think": 0.34,
	"head_carry": 0.92, "pour": 0.92, "sit": 0.3, "weave": 0.54, "gut": 0.4, "strike": 0.46, "ride": 0.92,
	"shave": 0.92, "shaved": 0.46, "brush": 0.51, "record": 0.92}


## How a person looks: "woman", "beard" (0 none, 1 short, 2 full), "hair"
## (0 cropped, 1 curly, 2 thinning), "cloth" (dyed tunic, only where the caller
## left the plain "chiton"), "kerchief" (its cloth), "skirt" ("short" tunic, "long" to the
## ankles, "none" when the caller dresses the legs itself), "shroud" (no face
## parts: a hood goes over the head).
## Scythian dress, as Herodotus (7.64) and the Kul-Oba electrum vessel show it:
## "trousers" (their cloth: legs covered to soft "boots"), "sleeves" (a coat with
## long sleeves to the wrist, belted over a short skirt) and "hood" (a pointed
## cap, its cloth). Long hair falls from under the hood.
const LOOKS := {
	"potter": {"beard": 2, "hair": 1, "cloth": "chiton_ochre"},
	"turner": {"beard": 0, "hair": 0},
	"fisher": {"beard": 1, "hair": 2},
	"sailor": {"beard": 2, "hair": 0},
	"carrier": {"beard": 1, "hair": 1},
	"splicer": {"beard": 0, "hair": 1},
	"actor": {"beard": 0, "hair": 1, "cloth": "chiton_red"},
	"baker": {"woman": true, "kerchief": "cloth", "skirt": "long", "cloth": "chiton_dark"},
	"water_carrier": {"woman": true, "kerchief": "chiton_dark", "skirt": "long", "cloth": "chiton_blue"},
	"cottage_woman": {"woman": true, "kerchief": "chiton_dark", "skirt": "long", "cloth": "chiton_red"},
	"scythian": {"beard": 2, "hair": 1, "cloth": "chiton_red", "trousers": "chiton_blue", "sleeves": true, "hood": "fleece"},
	"scythian_rider": {"beard": 2, "hair": 1, "cloth": "chiton_dark", "trousers": "chiton_ochre", "sleeves": true, "hood": "fur"},
}
const DYES := ["chiton", "chiton_red", "chiton_blue", "chiton_ochre"]
const FACES := ["face_bare", "face_short", "face_beard", "face_woman"]

## What makes two people with the same LOOKS entry two people (traits(), from
## a seed): a skin tone (a multiplier on the skin texture: from those who keep
## indoors to those who work in the sun), a hair colour, a build, how fresh
## their dye is, and for some a hat or a mantle.
const SKINS := [Color(1.0, 0.97, 0.94), Color(0.94, 0.86, 0.78), Color(0.85, 0.74, 0.64), Color(0.75, 0.62, 0.52), Color(0.64, 0.51, 0.42)]
## Hair: "hair" (near black) as it is, or "hair_pale" (fleece) tinted to these:
## dark brown, chestnut, light brown; and the old: grey, white.
const HAIR_PALE := [Color(0.42, 0.3, 0.2), Color(0.55, 0.33, 0.18), Color(0.68, 0.52, 0.33)]
const HAIR_OLD := [Color(0.58, 0.56, 0.54), Color(0.88, 0.87, 0.84)]
## How a dye has worn: as dyed, unbleached, sun-faded, warm, dulled.
const SHADES := [Color(1, 1, 1), Color(0.9, 0.86, 0.78), Color(0.86, 0.9, 1.0), Color(1.0, 0.9, 0.8), Color(0.74, 0.72, 0.7)]
## Width of the body (chest, pelvis and where the limbs hang from): slim, usual, stout.
const BUILDS := [0.9, 1.0, 1.0, 1.12]
## The mantle's cloth: a second garment, not the tunic's colour again.
const MANTLES := ["chiton", "chiton_red", "chiton_blue", "chiton_ochre", "chiton_dark"]


## The look with the person's own traits added from `seed` (0: none, as given).
## Only keys the look does not set are drawn, so a named person keeps what
## LOOKS says; every draw is made whatever the look, so one key set by hand
## does not reshuffle the rest.
## Keys: "skin" (Color), "hair_mat" ("hair"/"hair_pale"), "hair_tint" (Color),
## "old" (grey or white hair), "build" (width), "shade" (Color on the tunic),
## "hat" ("", "pilos" felt cap, "petasos" straw brim), "mantle" (its cloth, or "").
static func traits(look: Dictionary, seed: int) -> Dictionary:
	var l := look.duplicate()
	if seed == 0:
		return l
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var woman: bool = l.get("woman", false)
	var r_skin := rng.randi()
	var r_old := rng.randf()
	var r_hair := rng.randi()
	var r_build := rng.randi()
	var r_shade := rng.randi()
	var r_hat := rng.randf()
	var r_mantle := rng.randf()
	var r_cut := rng.randf()
	var r_mcloth := rng.randi()
	if not l.has("skin"):
		# women keep more to the house: the lighter half of the tones
		l["skin"] = SKINS[posmod(r_skin, 3)] if woman else SKINS[posmod(r_skin, SKINS.size())]
	if not l.has("old"):
		l["old"] = int(l.get("hair", 0)) == 2 or r_old < 0.16
	if not l.has("hair_mat"):
		if l.old:
			l["hair_mat"] = "hair_pale"
			l["hair_tint"] = HAIR_OLD[posmod(r_hair, HAIR_OLD.size())]
		elif posmod(r_hair, 5) < 2:
			l["hair_mat"] = "hair"
		else:
			l["hair_mat"] = "hair_pale"
			l["hair_tint"] = HAIR_PALE[posmod(r_hair >> 3, HAIR_PALE.size())]
	if not l.has("build"):
		l["build"] = BUILDS[posmod(r_build, BUILDS.size())]
	if not l.has("shade"):
		l["shade"] = SHADES[posmod(r_shade, SHADES.size())]
	var covered: bool = l.has("hood") or l.has("kerchief") or woman
	if not l.has("hat"):
		l["hat"] = "" if covered else ("pilos" if r_hat < 0.22 else ("petasos" if r_hat < 0.38 else ""))
	if not l.has("mantle"):
		var p := 0.4 if woman else (0.6 if l.old else 0.38)
		var tunic: String = l.get("cloth", "chiton")
		var m: String = MANTLES[posmod(r_mcloth, MANTLES.size())]
		if m == tunic:
			m = MANTLES[posmod(r_mcloth + 1, MANTLES.size())]
		l["mantle"] = m if r_mantle < p and not l.has("sleeves") else ""
	if not woman and not l.has("hood") and int(l.get("hair", 0)) == 2 and r_cut < 0.4:
		l["hair"] = 3  # the thinning gone bald on top, a fringe round the back
	if woman and not l.has("kerchief") and not l.has("bun"):
		l["bun"] = r_cut < 0.5
	return l


## A look for anyone: the named ones from LOOKS, the rest picked by a hash of
## their key, so the same person looks the same every time and two passers-by
## are not twins.
static func look_for(key: String) -> Dictionary:
	if LOOKS.has(key):
		return LOOKS[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var cloths := DYES + ["chiton_dark", "chiton"]
	return {"beard": rng.randi_range(0, 2), "hair": [0, 1, 2, 4][rng.randi_range(0, 3)], "cloth": cloths[rng.randi_range(0, cloths.size() - 1)]}


static func face_of(look: Dictionary) -> String:
	return FACES[3] if look.get("woman", false) else FACES[clampi(int(look.get("beard", 0)), 0, 2)]


## Builds the joints under `root`; returns {joint name: Node3D}. `seed` gives the
## person traits of their own (traits(); 0 builds the look exactly as given).
static func build(root: Node3D, body_mat: String = "chiton", look: Dictionary = {}, seed: int = 0) -> Dictionary:
	look = traits(look, seed)
	var cloth: String = look.get("cloth", body_mat) if body_mat == "chiton" else body_mat
	var tints := {}
	if look.has("skin"):
		tints["skin"] = look.skin
	if look.has("hair_tint"):
		tints[String(look.get("hair_mat", "hair"))] = look.hair_tint
	if look.has("shade"):
		tints[cloth] = look.shade
	var bw: float = look.get("build", 1.0)
	var joints := {}
	for name: String in RIG:
		var spec: Array = RIG[name]
		var j := Node3D.new()
		j.name = name
		j.position = spec[1]
		# a broader or narrower frame: the arms and legs hang from its edges
		if name in ["l_shoulder", "r_shoulder", "l_hip", "r_hip"]:
			j.position.x *= bw
		var parent: Node3D = root if spec[0] == "" else joints[spec[0]]
		parent.add_child(j)
		joints[name] = j
		var kit := MeshKit.new()
		kit.tints = tints
		kit.atlas = true
		_segment(kit, name, cloth, look)
		var mi := MeshInstance3D.new()
		mi.mesh = kit.commit()
		_lod(mi, name)
		if name in ["chest", "pelvis"]:
			mi.scale = Vector3(bw, 1.0, lerpf(1.0, bw, 0.6))
		elif name != "head":
			mi.scale = Vector3(lerpf(1.0, bw, 0.5), 1.0, lerpf(1.0, bw, 0.5))
		j.add_child(mi)
		if name == "head" and String(look.get("hat", "")) != "":
			# its own mesh, so a load carried on the head can take its place (Npc)
			var hk := MeshKit.new()
			hk.atlas = true
			_hat(hk, String(look.hat))
			var hat := MeshInstance3D.new()
			hat.name = "Hat"
			hat.mesh = hk.commit()
			_lod(hat, "hat")
			j.add_child(hat)
	return joints


## Past this a person is a few pixels in the haze and is not drawn at all; a
## figure is ~12 draw calls (the atlas, MeshKit.atlas), and the hill saw every
## one in town (docs/AUDIT.md).
const DRAW_RANGE := 90.0
## Which parts cast a shadow: the body and the legs ground a figure; the arms'
## and the hat's shadows are a few pixels and cost a pass each.
const SHADOW_PARTS := ["pelvis", "chest", "head", "l_hip", "r_hip", "l_knee", "r_knee"]


static func _lod(mi: MeshInstance3D, part: String) -> void:
	mi.visibility_range_end = DRAW_RANGE
	mi.visibility_range_end_margin = 4.0
	if not part in SHADOW_PARTS:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A hat on the head (in the head's frame): the pilos, a felt cap rising to a
## blunt cone (craftsmen, sailors), or the petasos, a broad straw brim with a
## low crown (travellers, field hands, against the sun).
static func _hat(kit: MeshKit, kind: String) -> void:
	match kind:
		"pilos":
			kit.lathe("belt", PackedVector2Array([Vector2(0.118, 0.19), Vector2(0.112, 0.27), Vector2(0.07, 0.35),
					Vector2(0.02, 0.385), Vector2(0.0, 0.39)]), 7, Vector3(0, 0, 0.01), 1.0, true, "", false)
		"petasos":
			kit.lathe("basket", PackedVector2Array([Vector2(0.25, 0.225), Vector2(0.25, 0.245)]), 9, Vector3(0, 0, 0.01), 1.0, true, "", true)
			kit.lathe("basket", PackedVector2Array([Vector2(0.11, 0.245), Vector2(0.095, 0.3), Vector2(0.0, 0.315)]), 8,
					Vector3(0, 0, 0.01), 1.0, true, "", false)


## One body part, in its joint's frame (limbs hang down -y, the face looks -z).
static func _segment(kit: MeshKit, name: String, cloth: String, look: Dictionary) -> void:
	var woman: bool = look.get("woman", false)
	match name:
		"pelvis":
			kit.frustum(cloth, Vector3(0, -0.08, 0), Vector2(0.36 if woman else 0.31, 0.21), Vector2(0.32, 0.2), 0.16)
			kit.box("belt", Vector3(0, 0.07, 0), Vector3(0.33, 0.04, 0.215), [])
			var skirt: String = look.get("skirt", "long" if woman else "short")
			if skirt == "short":
				# the tunic's hem flares over the thighs, a madder border at its edge
				kit.frustum(cloth, Vector3(0, -0.32, 0), Vector2(0.42, 0.3), Vector2(0.32, 0.21), 0.26, ["top", "bottom"], 4)
				kit.frustum("hem", Vector3(0, -0.34, 0), Vector2(0.425, 0.305), Vector2(0.42, 0.3), 0.03, ["top", "bottom"])
			elif skirt == "long":
				kit.frustum(cloth, Vector3(0, -0.84, 0), Vector2(0.46, 0.36), Vector2(0.34, 0.22), 0.8, ["top", "bottom"], 5)
				kit.frustum("hem", Vector3(0, -0.86, 0), Vector2(0.465, 0.365), Vector2(0.46, 0.36), 0.03, ["top", "bottom"])
		"chest":
			var waist := Vector2(0.29 if woman else 0.31, 0.2)
			var shoulders := Vector2(0.36 if woman else 0.4, 0.22)
			kit.frustum(cloth, Vector3.ZERO, waist, shoulders, 0.44, ["bottom"], 3)
			# shoulders sloping to the neck, then the neck itself
			kit.frustum(cloth, Vector3(0, 0.44, 0), shoulders, Vector2(0.24, 0.17), 0.08, ["bottom"])
			kit.lathe("skin", PackedVector2Array([Vector2(0.045, 0.5), Vector2(0.045, 0.57)]), 6, Vector3.ZERO, 1.0, true, "", true)
			_mantle(kit, look)
		"head":
			kit.box("skin", Vector3(0, 0.13, 0), Vector3(0.19, 0.23, 0.21), [])
			if look.get("shroud", false):
				return
			# the face: a painted quad just proud of the front, uv 0..1 so the
			# whole 32 px face lands on it, mirrored as seen from the front
			var z := -0.1065
			var x := 0.095
			kit.quad(face_of(look), Vector3(x, 0.015, z), Vector3(-x, 0.015, z), Vector3(-x, 0.245, z), Vector3(x, 0.245, z),
					PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))
			kit.box("skin", Vector3(0, 0.12, -0.118), Vector3(0.035, 0.05, 0.025), [])  # nose
			_hair(kit, look)
		"l_shoulder", "r_shoulder":
			if look.get("sleeves", false):
				# a coat sleeve to the elbow and on, a little fuller than the arm
				kit.lathe(cloth, PackedVector2Array([Vector2(0.05, -0.3), Vector2(0.06, 0.03)]), 6, Vector3.ZERO, 1.0, true, "", true)
			else:
				kit.lathe("skin", PackedVector2Array([Vector2(0.038, -0.3), Vector2(0.046, 0.0)]), 6, Vector3.ZERO, 1.0, true, "", true)
				# a short sleeve of the tunic over the top of the arm
				kit.lathe(cloth, PackedVector2Array([Vector2(0.058, -0.13), Vector2(0.06, 0.03)]), 6, Vector3.ZERO, 1.0, true, "", true)
		"l_elbow", "r_elbow":
			kit.lathe(cloth if look.get("sleeves", false) else "skin",
					PackedVector2Array([Vector2(0.034 if look.get("sleeves", false) else 0.03, -0.24), Vector2(0.042 if look.get("sleeves", false) else 0.038, 0.0)]),
					6, Vector3.ZERO, 1.0, true, "", true)
			kit.box("skin", Vector3(0, -0.285, -0.005), Vector3(0.05, 0.085, 0.03), [])  # hand
		"l_hip", "r_hip":
			var leg: String = look.get("trousers", "skin")
			kit.lathe(leg, PackedVector2Array([Vector2(0.06 if leg != "skin" else 0.052, -0.44), Vector2(0.072 if leg != "skin" else 0.068, 0.0)]),
					6, Vector3.ZERO, 1.0, true, "", true)
		"l_knee", "r_knee":
			var shin: String = look.get("trousers", "skin")
			kit.lathe(shin, PackedVector2Array([Vector2(0.044 if shin != "skin" else 0.036, -0.4), Vector2(0.054 if shin != "skin" else 0.05, 0.0)]),
					6, Vector3.ZERO, 1.0, true, "", true)
			if look.has("trousers"):
				# soft boots over the trouser legs, to mid-shin
				kit.lathe("belt", PackedVector2Array([Vector2(0.05, -0.4), Vector2(0.052, -0.22)]), 6, Vector3.ZERO, 1.0, true, "", false)
				kit.box("belt", Vector3(0, -0.415, -0.05), Vector3(0.085, 0.06, 0.21), [])
			else:
				kit.box("belt", Vector3(0, -0.415, -0.045), Vector3(0.075, 0.05, 0.2), [])  # a sandalled foot


static func _hair(kit: MeshKit, look: Dictionary) -> void:
	var hm: String = look.get("hair_mat", "hair")
	if look.get("woman", false):
		var kerchief: String = look.get("kerchief", "")
		if kerchief.is_empty():
			# hair parted over the crown and falling down the back to the shoulders
			kit.box(hm, Vector3(0, 0.25, 0.015), Vector3(0.205, 0.06, 0.225), [])
			if look.get("bun", false):
				# gathered up into a knot at the back of the head
				kit.box(hm, Vector3(0, 0.15, 0.11), Vector3(0.19, 0.16, 0.04), [])
				kit.box(hm, Vector3(0, 0.22, 0.15), Vector3(0.1, 0.09, 0.07), [])
			else:
				kit.box(hm, Vector3(0, 0.08, 0.112), Vector3(0.19, 0.3, 0.05), [])
			return
		# A kerchief tied close over the head, as on the vases: a cap just over the
		# skull from the hairline back, a fold hanging over the nape, and the hair
		# showing below it. Kept to the head's own width, so it reads as cloth on
		# a head and not as a box sat on top of one.
		kit.box(kerchief, Vector3(0, 0.235, 0.012), Vector3(0.2, 0.075, 0.22), [])
		kit.box(kerchief, Vector3(0, 0.16, 0.108), Vector3(0.198, 0.13, 0.04), [])
		kit.box(hm, Vector3(0, 0.03, 0.11), Vector3(0.15, 0.13, 0.045), [])
		return
	if look.has("hood"):
		# the pointed cap: tight round the skull, rising to a soft point bent
		# forward, side flaps over the ears; long hair down the back below it
		var hood: String = look.hood
		kit.box(hood, Vector3(0, 0.235, 0.012), Vector3(0.215, 0.09, 0.235), [])
		kit.lathe(hood, PackedVector2Array([Vector2(0.1, 0.27), Vector2(0.06, 0.36), Vector2(0.015, 0.43)]), 6,
				Vector3(0, 0.0, -0.01), 1.0, true, "", false)
		for sx: float in [-1.0, 1.0]:
			kit.box(hood, Vector3(sx * 0.105, 0.11, 0.02), Vector3(0.02, 0.2, 0.12), [])
		kit.box(hm, Vector3(0, 0.07, 0.112), Vector3(0.17, 0.26, 0.05), [])
	else:
		_hair_style(kit, look)
	match int(look.get("beard", 0)):
		1:
			kit.box(hm, Vector3(0, 0.02, -0.085), Vector3(0.16, 0.06, 0.05), [])
		2:
			kit.box(hm, Vector3(0, 0.0, -0.08), Vector3(0.19, 0.11, 0.07), [])


## A mantle (himation) over the tunic: for a man, a band of cloth from the left
## shoulder down across the chest to the right hip, its end hanging down the back;
## for a woman, a shawl round the shoulders. Its own cloth (`mantle`), or none.
static func _mantle(kit: MeshKit, look: Dictionary) -> void:
	var m: String = look.get("mantle", "")
	if m == "":
		return
	if look.get("woman", false):
		kit.frustum(m, Vector3(0, 0.3, 0), Vector2(0.4, 0.25), Vector2(0.43, 0.26), 0.16, ["bottom"], 3)
		return
	var was := kit.xform
	kit.xform = was * Transform3D(Basis(Vector3(0, 0, 1), -0.62), Vector3(0.0, 0.26, 0.0))
	kit.box(m, Vector3.ZERO, Vector3(0.13, 0.62, 0.245), [])
	kit.xform = was
	kit.box(m, Vector3(-0.15, 0.24, 0.115), Vector3(0.13, 0.46, 0.035), [])  # the end down the back
	kit.box(m, Vector3(-0.17, 0.46, 0.0), Vector3(0.1, 0.06, 0.25), [])  # over the shoulder


static func _hair_style(kit: MeshKit, look: Dictionary) -> void:
	var hm: String = look.get("hair_mat", "hair")
	match int(look.get("hair", 0)):
		1:  # curly: fuller on top and over the ears
			kit.box(hm, Vector3(0, 0.26, 0.02), Vector3(0.23, 0.09, 0.25), [])
			kit.box(hm, Vector3(0, 0.15, 0.1), Vector3(0.23, 0.18, 0.07), [])
		2:  # thinning: a fringe of grey-dark at the back and sides
			kit.box(hm, Vector3(0, 0.255, 0.05), Vector3(0.2, 0.035, 0.15), [])
			kit.box(hm, Vector3(0, 0.15, 0.1), Vector3(0.21, 0.14, 0.05), [])
		3:  # bald on top: only a fringe round the back and over the ears
			kit.box(hm, Vector3(0, 0.15, 0.1), Vector3(0.21, 0.12, 0.05), [])
			for sx: float in [-1.0, 1.0]:
				kit.box(hm, Vector3(sx * 0.1, 0.15, 0.04), Vector3(0.025, 0.1, 0.1), [])
		4:  # long, tied back at the nape
			kit.box(hm, Vector3(0, 0.25, 0.02), Vector3(0.21, 0.07, 0.23), [])
			kit.box(hm, Vector3(0, 0.12, 0.1), Vector3(0.2, 0.22, 0.05), [])
			kit.box(hm, Vector3(0, 0.0, 0.13), Vector3(0.06, 0.16, 0.05), [])
		_:  # cropped
			kit.box(hm, Vector3(0, 0.25, 0.02), Vector3(0.21, 0.07, 0.23), [])
			kit.box(hm, Vector3(0, 0.15, 0.1), Vector3(0.21, 0.16, 0.05), [])


## The mysterious figure (the night street, the dream path): a standing body
## wrapped in a black robe to the ground, a mantle over the shoulders, wide
## sleeves over the hands and a deep hood. Under the hood there is no face,
## only black (`void`), the same from every angle and in any light. Both
## materials use psx_ghost, so an Apparition can dissolve it.
static func shrouded(root: Node3D) -> Dictionary:
	var joints := build(root, "robe", {"shroud": true, "skirt": "none"})
	apply_pose(joints, "stand")
	var robe: Material = Mats.get_mat("robe")
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = robe  # skin and hair too: nothing of the body shows
	var pelvis := MeshKit.new()
	# flared to the ground, a little short of it so it never sinks into a slope
	pelvis.lathe("robe", PackedVector2Array([Vector2(0.36, -0.9), Vector2(0.27, -0.45), Vector2(0.2, 0.12)]), 7)
	_attach(joints["pelvis"], pelvis)
	var chest := MeshKit.new()
	chest.box("robe", Vector3(0, 0.26, 0), Vector3(0.42, 0.56, 0.27), [])
	chest.box("robe", Vector3(0, 0.45, 0.01), Vector3(0.58, 0.14, 0.33), [])  # mantle over the shoulders
	_attach(joints["chest"], chest)
	for side: String in ["l", "r"]:
		var upper := MeshKit.new()
		upper.box("robe", Vector3(0, -0.15, 0), Vector3(0.15, 0.32, 0.15), [])
		_attach(joints[side + "_shoulder"], upper)
		var sleeve := MeshKit.new()
		sleeve.box("robe", Vector3(0, -0.17, 0), Vector3(0.19, 0.36, 0.19), [])  # wide, swallowing the hand
		_attach(joints[side + "_elbow"], sleeve)
	var hood := MeshKit.new()
	hood.box("robe", Vector3(0, 0.34, -0.01), Vector3(0.31, 0.07, 0.36), [])  # crown, peaked forward
	for sx: float in [-1.0, 1.0]:
		hood.box("robe", Vector3(sx * 0.13, 0.13, -0.01), Vector3(0.05, 0.38, 0.36), [])
	hood.box("robe", Vector3(0, 0.13, 0.15), Vector3(0.31, 0.38, 0.06), [])  # back
	hood.box("robe", Vector3(0, -0.03, 0.12), Vector3(0.36, 0.14, 0.14), [])  # falling onto the mantle
	hood.box("void", Vector3(0, 0.13, -0.12), Vector3(0.21, 0.27, 0.02), [])  # where the face should be
	_attach(joints["head"], hood)
	return joints


static func _attach(joint: Node3D, kit: MeshKit) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Shroud"
	mi.mesh = kit.commit()
	joint.add_child(mi)


static func apply_pose(joints: Dictionary, pose: String, extra: Dictionary = {}) -> void:
	var p: Dictionary = POSES.get(pose, {})
	for name: String in joints:
		var deg: Vector3 = p.get(name, Vector3.ZERO) + extra.get(name, Vector3.ZERO)
		(joints[name] as Node3D).rotation_degrees = deg
	(joints["pelvis"] as Node3D).position.y = SEAT.get(pose, 0.92)


## Small working motions on top of a pose. Time is quantised to 15 fps:
## PS1-era animation stepped visibly.
static func motion(pose: String, t: float) -> Dictionary:
	var q := floorf(t * 15.0) / 15.0
	match pose:
		"brush":
			var sweep := sin(q * 5.0)
			return {"r_shoulder": Vector3(0, 0, sweep * 9), "head": Vector3(0, sweep * 5, 0),
				"r_elbow": Vector3(4 + cos(q * 5.0) * 4, 0, 0)}
		"record":
			var glance := maxf(0, sin(q * 1.1))
			return {"head": Vector3(glance * 22, glance * 13, 0),
				"r_elbow": Vector3(sin(q * 9) * 2, sin(q * 3) * 6, 0)}
		"shave":
			# short strokes down the cheek, then the blade lifted and wiped
			var k := fposmod(q * 0.3, 1.0)
			if k < 0.8:
				var s := sin(q * 7.0)
				return {"r_shoulder": Vector3(s * 4, 0, 0), "r_elbow": Vector3(-s * 9, 0, 0), "head": Vector3(0, sin(q * 0.5) * 4, 0)}
			var lift := sin((k - 0.8) / 0.2 * PI)
			return {"r_shoulder": Vector3(-lift * 18, 0, lift * 12), "r_elbow": Vector3(lift * 20, 0, 0)}
		"potter":
			var s := sin(q * 2.4)
			return {"l_shoulder": Vector3(s * 7, 0, 0), "r_shoulder": Vector3(-s * 7, 0, 0),
				"l_elbow": Vector3(s * 10, 0, 0), "r_elbow": Vector3(-s * 10, 0, 0), "chest": Vector3(sin(q * 0.7) * 3, 0, 0)}
		"turner":
			return {"r_shoulder": Vector3(sin(q * 6.0) * 18, cos(q * 6.0) * 15, 0), "r_elbow": Vector3(cos(q * 6.0) * 12, 0, 0),
				"chest": Vector3(sin(q * 6.0) * 4, 0, 0)}
		"baker":
			# pat the dough flat between the hands, then reach in and slap it on the oven wall
			var k := fposmod(q * 0.35, 1.0)
			if k < 0.6:
				var pat := absf(sin(q * 9.0))
				return {"l_elbow": Vector3(pat * 18, 0, 0), "r_shoulder": Vector3(-25, 0, 10), "r_elbow": Vector3(50 - pat * 18, 0, 0)}
			var reach := sin((k - 0.6) / 0.4 * PI)
			return {"r_shoulder": Vector3(reach * 25, 0, 0), "r_elbow": Vector3(-reach * 15, 0, 0), "chest": Vector3(-reach * 10, 0, 0)}
		"draw":
			# hand over hand on the rope: one arm reaches up while the other pulls down
			var k := sin(q * 3.2)
			return {"l_shoulder": Vector3(k * 28, 0, 0), "r_shoulder": Vector3(-k * 28, 0, 0),
				"l_elbow": Vector3(-k * 20, 0, 0), "r_elbow": Vector3(k * 20, 0, 0), "chest": Vector3(absf(k) * 6, 0, 0)}
		"carry":
			# shifting the weight of the jar
			return {"chest": Vector3(sin(q * 1.6) * 3, sin(q * 0.8) * 4, 0)}
		"declaim":
			# the free arm sweeps across the seats, the head follows
			var sweep := sin(q * 0.9)
			return {"r_shoulder": Vector3(sweep * 12, sweep * 25, 0), "head": Vector3(0, sweep * 15, 0), "chest": Vector3(0, sweep * 6, 0)}
		"spin":
			# the fingers twirl the thread; now and then she glances down at the spindle
			return {"r_elbow": Vector3(sin(q * 6.0) * 6.0, 0, 0), "r_shoulder": Vector3(0, sin(q * 6.0) * 4.0, 0),
				"head": Vector3(sin(q * 0.4) * 5.0, sin(q * 0.25) * 8.0, 0)}
		"stoke":
			# push the logs in, sit back, push again
			var push := maxf(0.0, sin(q * 2.2))
			return {"l_shoulder": Vector3(push * 12, 0, 0), "r_shoulder": Vector3(push * 12, 0, 0), "chest": Vector3(-push * 8, 0, 0)}
		"pick":
			# reach down, straighten a little with each log
			var lift := absf(sin(q * 1.8))
			return {"chest": Vector3(lift * 10, 0, 0), "l_elbow": Vector3(lift * 25, 0, 0), "r_elbow": Vector3(lift * 25, 0, 0)}
		"sit_think":
			# slow breathing; now and then the head lifts to the empty orchestra
			var look := maxf(0.0, sin(q * 0.35))
			return {"chest": Vector3(sin(q * 1.2) * 1.5, 0, 0), "head": Vector3(look * 12, sin(q * 0.2) * 10, 0)}
		"sleep":
			# slow breathing
			return {"chest": Vector3(sin(q * 1.4) * 2.0, 0, 0)}
		"gut":
			# short strokes along the belly, then a flick of the knife to throw
			# the guts aside for the gulls
			var k := fposmod(q * 0.4, 1.0)
			if k < 0.75:
				var s := sin(q * 9.0)
				return {"r_shoulder": Vector3(s * 6, s * 8, 0), "r_elbow": Vector3(-s * 10, 0, 0), "head": Vector3(0, s * 3, 0)}
			var flick := sin((k - 0.75) / 0.25 * PI)
			return {"r_shoulder": Vector3(flick * 20, 0, -flick * 35), "r_elbow": Vector3(-flick * 30, 0, 0), "chest": Vector3(flick * 5, 0, 0)}
		"mender":
			# the needle goes through, the arm pulls the twine out and up
			var k := fposmod(q * 0.8, 1.0)
			var pull := k * 4.0 if k < 0.25 else maxf(0.0, 1.0 - (k - 0.25) * 2.0)
			return {"r_shoulder": Vector3(-pull * 30, 0, -pull * 25), "r_elbow": Vector3(-pull * 35, 0, 0),
				"head": Vector3(0, pull * 8, 0)}
		"weave":
			# beat the weft home with both hands, then run the shuttle across
			var k := fposmod(q * 0.55, 1.0)
			var beat := sin(k * 2.0 * PI) if k < 0.5 else 0.0
			var run := sin((k - 0.5) * 2.0 * PI) if k >= 0.5 else 0.0
			return {"l_shoulder": Vector3(-beat * 14, 0, 0), "r_shoulder": Vector3(-beat * 14 + run * 10, 0, -run * 10),
				"l_elbow": Vector3(beat * 16, 0, 0), "r_elbow": Vector3(beat * 16 - run * 22, 0, 0),
				"chest": Vector3(-beat * 3, 0, 0), "head": Vector3(0, run * 7, 0)}
		_:
			return {"chest": Vector3(sin(q * 1.1) * 2, 0, 0)}


## One stride of a walking figure, driven by the distance covered (phase in
## cycles, 1.0 = both legs back where they started). Legs and arms swing in
## opposition and the knees only bend backwards, the way a knee does.
static func step_motion(phase: float) -> Dictionary:
	var s := sin(phase * TAU)
	var swing := s * 24.0
	return {
		"l_hip": Vector3(swing, 0, 0),
		"r_hip": Vector3(-swing, 0, 0),
		"l_knee": Vector3(-maxf(0.0, -s) * 26.0, 0, 0),
		"r_knee": Vector3(-maxf(0.0, s) * 26.0, 0, 0),
		"l_shoulder": Vector3(-swing * 0.55, 0, 0),
		"r_shoulder": Vector3(swing * 0.55, 0, 0),
	}
