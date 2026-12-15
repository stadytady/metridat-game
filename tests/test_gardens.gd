extends "res://tests/test_case.gd"
## Flowers in the yards: terracotta pots by the doorsteps of the lanes and a bed
## of garden flowers in the walled courtyards of the Street of Jars. What a Greek
## house really had - a pot or a small patch - not a formal flower bed.

const B := preload("res://scripts/world/backdrop.gd")
const Street := preload("res://scripts/world/street.gd")


## The pots stand beside doors, on the ground, out of the walls, and are spread
## over the lanes: not one flower sort and not three pots.
func test_pots_stand_beside_a_door_on_the_ground() -> void:
	var houses: Array = B.plan()
	var pots: Array = B.flower_pots(houses)
	check(pots.size() >= 10, "only %d houses have flowers in pots" % pots.size())
	var kinds := {}
	for p: Dictionary in pots:
		var at: Vector3 = p.pos
		check(absf(at.y - Topo.terrain(at.x, at.z)) < 0.01, "a pot stands off the ground at %s" % at)
		check(not B.on_house(houses, at.x, at.z, 0.2), "a pot stands inside a house at %s" % at)
		check(String(p.kind) in B.POT_KINDS, "unknown pot flower %s" % p.kind)
		check(int(p.count) >= 1 and int(p.count) <= 2, "a pot count of %d" % int(p.count))
		check(p.dir is Vector3 and (p.dir as Vector3).length() > 0.9, "a pot has no wall direction")
		kinds[p.kind] = true
	check(kinds.size() >= 2, "the pots carry only one kind of flower")


## A flower pot never stands where a wall prop is, and a door gets one or the
## other: the pots pick the side of the door the props left free.
func test_pots_keep_clear_of_the_wall_props() -> void:
	var houses: Array = B.plan()
	var props: Array = B.wall_props(houses)
	for p: Dictionary in B.flower_pots(houses):
		for pr: Dictionary in props:
			check((p.pos as Vector3).distance_to(pr.pos as Vector3) > 0.5,
					"a flower pot stands in a wall prop at %s" % p.pos)


## The smallest yard still holds the bed: walls 0.45 m thick, w 6 m and up,
## d 5 m and up, the gate in the middle of the front.
func test_a_bed_fits_the_smallest_yard() -> void:
	var at: Vector3 = Street.BED_LOCAL
	var w := 6.0
	var d := 5.0
	var t := 0.45
	var eps := 0.01
	check(at.x - 0.55 >= -w / 2.0 + t + 0.05 - eps, "the bed pushes through the west wall")
	check(at.z - 0.275 >= -d + t + 0.05 - eps, "the bed pushes through the back wall")
	check(at.z + 0.275 <= -t - 0.05 + eps, "the bed stands across the gate")
	check(at.x + 0.55 <= -0.8, "the bed stands across the amphora")


## A pot and a bed are built out of what makes a garden: clay, earth, grass and
## petals - the project's own textures, no new assets.
func test_a_pot_and_a_bed_are_built_with_flowers() -> void:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	Arch.flower_pot(kit, Vector3.ZERO, "rose", rng)
	Arch.flower_bed(kit, Transform3D.IDENTITY, "violet", rng)
	var mesh: ArrayMesh = kit.commit()
	var mats: PackedStringArray = MeshKit.materials_of(mesh)
	for want: String in ["clay", "earth", "grass", "fleece"]:
		check(mats.find(want) != -1, "the garden has no %s in it" % want)
	check(MeshKit.vertices_of(mesh, "clay").size() > 0, "the pot is not clay")
	check(MeshKit.vertices_of(mesh, "fleece").size() > 0, "no petals on the flowers")
