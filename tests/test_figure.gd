extends "res://tests/test_case.gd"
## Rigid-segment NPC rig: every joint is built, poses seat the body, motion steps at 15 fps.


func test_long_hem_follows_the_step_and_returns_to_rest() -> void:
	var root := Node3D.new()
	var rig := Figure.build(root, "chiton", {"woman": true})
	var hem := rig.pelvis.get_child(0) as MeshInstance3D
	Figure.apply_pose(rig, "walk", Figure.step_motion(0.25))
	var turn := hem.rotation.y
	check(turn > 0.0 and rig.l_hip.rotation_degrees.x < 10.0, "stride exceeds the long hem")
	Figure.apply_pose(rig, "walk", Figure.step_motion(0.75))
	check(is_equal_approx(hem.rotation.y, -turn), "asymmetric hem")
	Figure.apply_pose(rig, "stand")
	check(is_zero_approx(hem.rotation.y), "hem stuck after walking")
	root.free()


func test_distant_patrol_keeps_walking_and_refreshes_when_seen() -> void:
	var view := SubViewport.new()
	tree.root.add_child(view)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.make_current()
	var npc := Npc.new()
	npc.patrol = PackedVector3Array([Vector3.RIGHT])
	npc.stops_for_player = false
	view.add_child(npc)
	var blocked := Game.ui_blocking
	Game.ui_blocking = false
	cam.position = Vector3(150, 0, 0)
	npc._process(0.1)
	check(npc.position.x > 0.0 and not npc.marker.visible, "offscreen patrol or marker")
	cam.position = Vector3(10, 0, 0)
	npc.patrol.clear()
	npc._process(0.0)
	check(npc.marker.visible and npc._last_tick >= 0, "pose did not resume")
	npc._pose_now = "think"
	npc._process(0.0)
	check(npc._last_pose == "think", "same-tick pose change lost")
	Game.ui_blocking = blocked
	view.free()


func test_build_creates_all_joints() -> void:
	var root := Node3D.new()
	var joints := Figure.build(root)
	check(joints.size() == Figure.RIG.size(), "one joint per RIG entry")
	for name: String in Figure.RIG:
		var parent_name: String = Figure.RIG[name][0]
		var expected: Node = root if parent_name == "" else joints[parent_name]
		check((joints[name] as Node).get_parent() == expected, "%s hangs off %s" % [name, parent_name])
	root.free()


func test_poses_name_known_joints() -> void:
	for pose: String in Figure.POSES:
		check(Figure.SEAT.has(pose), "pose %s has a seat height" % pose)
		for j: String in Figure.POSES[pose]:
			check(Figure.RIG.has(j), "pose %s names unknown joint %s" % [pose, j])
	var root := Node3D.new()
	var joints := Figure.build(root)
	Figure.apply_pose(joints, "potter")
	check(is_equal_approx((joints["pelvis"] as Node3D).position.y, Figure.SEAT["potter"]), "potter sits")
	check((joints["l_hip"] as Node3D).rotation_degrees.x > 45.0, "seated thighs swing forward")
	root.free()


func test_motion_is_stepped() -> void:
	for pose: String in ["potter", "wheel", "turner", "mender", "stand"]:
		var moved := false
		for i in 45:
			var t := 1.0 + (i + 0.25) / 15.0  # mid-step: no float edge at the step boundary
			var a := Figure.motion(pose, t)
			check(a == Figure.motion(pose, t + 0.5 / 15.0), "%s: changes within one 15 fps step at %.2f" % [pose, t])
			moved = moved or a != Figure.motion(pose, t + 1.0 / 15.0)
		check(moved, "%s: never moves in 3 s" % pose)


func test_walk_stride_is_symmetric_and_loops() -> void:
	var start := Figure.step_motion(0.0)
	var back := Figure.step_motion(1.0)
	for joint: String in start:
		check(is_equal_approx(start[joint].x, back[joint].x), "%s does not come back after one stride" % joint)
	var mid := Figure.step_motion(0.25)
	check(absf(mid["l_hip"].x) > 10.0, "no stride at a quarter of the cycle")
	check(is_equal_approx(mid["l_hip"].x, -mid["r_hip"].x), "both legs swing the same way")
	check(is_equal_approx(mid["l_shoulder"].x, -mid["r_shoulder"].x), "both arms swing the same way")
	check(absf(mid["l_hip"].x) < 45.0, "stride of %.0f deg is a split" % absf(mid["l_hip"].x))
	var both_bent := 0
	for i in 20:
		var m := Figure.step_motion(i / 20.0)
		if m["l_knee"].x < -0.5 and m["r_knee"].x < -0.5:
			both_bent += 1
	check(both_bent == 0, "%d frames with both knees bent" % both_bent)


func test_shrouded_figure_hides_the_body() -> void:
	var root := Node3D.new()
	var joints := Figure.shrouded(root)
	var void_z := INF  # front-most z of the void, in the head's frame (the face looks to -z)
	var hem := INF  # lowest point of the robe, in the root's frame
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var joint := mi.get_parent() as Node3D
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(s)
			check(mat.resource_name in ["robe", "void"], "%s shows %s" % [joint.name, mat.resource_name])
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for v in verts:
				if mat.resource_name == "void" and joint == joints["head"]:
					void_z = minf(void_z, v.z)
				if joint == joints["pelvis"]:
					hem = minf(hem, joint.position.y + v.y)
	check(void_z < INF, "no void under the hood")
	# the head's face is at z = -0.105: the void covers it, inside the hood's -0.19 rim
	check(void_z < -0.105 and void_z > -0.19, "the void is not under the hood: z %.3f" % void_z)
	check(hem < 0.1, "the robe stops %.2f m above the ground" % hem)
	root.free()


func test_apparition_crumbles_away() -> void:
	check(is_equal_approx(Apparition.fade_at(0.0), 1.0) and is_equal_approx(Apparition.fade_at(0.05), 1.0), "fades before its first 15 fps step")
	check(Apparition.fade_at(Apparition.DISSOLVE) == 0.0, "still there after %.1f s" % Apparition.DISSOLVE)
	var last := 1.0
	for i in 40:
		var f := Apparition.fade_at(i * 0.05)
		check(f <= last, "comes back at %.2f s" % (i * 0.05))
		last = f
	var a := Apparition.new()
	Figure.shrouded(a)
	for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mat := (mi.material_override if mi.material_override else mi.mesh.surface_get_material(s)) as ShaderMaterial
			check(mat.shader.resource_path.ends_with("psx_ghost.gdshader"), "%s can not dissolve" % mi.get_parent().name)
	var head: GeometryInstance3D = a.find_children("Shroud", "MeshInstance3D", true, false)[0]
	a.vanish()
	a._process(Apparition.DISSOLVE / 2.0)
	var half: Variant = Mats.param_of(head, "psx_ghost.gdshader", &"fade")
	check(a.visible and half is float and half > 0.3 and half < 0.7, "half way: visible %s, fade %s" % [a.visible, half])
	a._process(Apparition.DISSOLVE)
	check(not a.visible, "still there after the dissolve")
	a.reset()
	var whole: Variant = Mats.param_of(head, "psx_ghost.gdshader", &"fade")
	check(a.visible and not a.gone and whole is float and whole == 1.0, "not whole again after reset")
	a.free()


func test_named_people_look_different() -> void:
	var seen := {}
	for id: String in Figure.LOOKS:
		var l: Dictionary = Figure.look_for(id)
		seen["%s|%s|%s|%s" % [Figure.face_of(l), l.get("hair", 0), l.get("cloth", ""), l.get("woman", false)]] = true
	check(seen.size() == Figure.LOOKS.size(), "two named people look alike: %d looks for %d people" % [seen.size(), Figure.LOOKS.size()])
	check(Figure.face_of(Figure.look_for("baker")) == "face_woman", "Myrto has a man's face")
	check(Figure.face_of(Figure.look_for("potter")) == "face_beard", "the potter lost his beard")


func test_passers_by_vary_and_keep_their_look() -> void:
	var faces := {}
	var dyes := {}
	for i in 40:
		var key := "%d,%d" % [i * 37, -i * 11]
		var l := Figure.look_for(key)
		check(l == Figure.look_for(key), "a passer-by changes look: %s" % key)
		faces[Figure.face_of(l)] = true
		dyes[l.get("cloth", "")] = true
	check(faces.size() >= 3, "passers-by have %d faces" % faces.size())
	check(dyes.size() >= 3, "passers-by wear %d colours" % dyes.size())


func test_the_face_is_painted_on_the_front() -> void:
	for look: Dictionary in [Figure.look_for("potter"), Figure.look_for("baker"), Figure.look_for("turner")]:
		var root := Node3D.new()
		var joints := Figure.build(root, "chiton", look)
		var want := Figure.face_of(look)
		var found := false
		for mi: MeshInstance3D in (joints["head"] as Node3D).find_children("*", "MeshInstance3D", false, false):
			var v := MeshKit.vertices_of(mi.mesh, want)
			found = found or not v.is_empty()
			for i in range(0, v.size(), 3):
				var n := (v[i + 2] - v[i]).cross(v[i + 1] - v[i])
				check(n.z < 0.0, "%s faces into the head" % want)
				check(v[i].z < -0.105, "%s sits inside the head at z %.3f" % [want, v[i].z])
		check(found, "no %s on the head" % want)
		# every part hangs something off its joint
		for name: String in Figure.RIG:
			check((joints[name] as Node3D).get_child_count() > 0, "%s has no mesh" % name)
		root.free()


## Every woman in the city wears her chiton to the ground and her head covered
## or her hair long, from her look alone: no box skirts stuck on the hips.
func test_women_are_dressed_by_their_look() -> void:
	for key: String in Figure.LOOKS:
		var l: Dictionary = Figure.LOOKS[key]
		if not l.get("woman", false):
			continue
		check(l.get("skirt", "long") == "long", "%s goes without a long chiton" % key)
		var root := Node3D.new()
		var joints := Figure.build(root, "chiton", l)
		var hips: Node3D = joints["pelvis"]
		check(hips.find_children("*", "MeshInstance3D", false, false).size() == 1, "%s has pieces stuck on the hips" % key)
		# the chiton reaches down past the knees, towards the feet
		var lowest := INF
		for mi: MeshInstance3D in hips.find_children("*", "MeshInstance3D", false, false):
			lowest = minf(lowest, mi.mesh.get_aabb().position.y)
		check(lowest < -0.8, "%s's chiton stops at %.2f m below the hips" % [key, lowest])
		root.free()


func test_blinks_and_idle_gestures() -> void:
	check(Figure.blink(0.07, 0) and not Figure.blink(0.25, 0), "blink duration")
	check(Figure.blink(3.5, 0) and not Figure.blink(3.5, 50), "synchronised eyes")
	var extra := {}
	Figure.idle(extra, 0.85, 3, 0.0)
	check(extra.r_elbow.x > 60 and extra.head.x < 0, "missing tunic adjustment")
	Figure.idle(extra, 9.0, 3, 0.0)
	check(absf(extra.head.y) > 25 and is_zero_approx(extra.r_elbow.x), "missing glance")
	Figure.idle(extra, 9.0, 3, 1.0)
	check(extra.head.is_zero_approx(), "glance overrides player")


func test_eye_and_nose_shapes_vary_independently() -> void:
	var pairs := {}
	for seed in range(1, 257):
		var look := Figure.traits({}, seed)
		var fixed := Figure.traits({"smile": 0, "eyes": 3}, seed)
		check(fixed.eyes == 3 and fixed.nose == look.nose, "overrides reshuffle the nose")
		pairs[Vector2i(look.eyes, look.nose)] = true
	check(pairs.size() == 16, "missing eye and nose combinations")
	var eyes := {}
	var noses := {}
	for i in 4:
		var kit := MeshKit.new()
		Figure._eyes(kit, {"eyes": i})
		var uv: PackedVector2Array = kit.commit().surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		eyes[uv[0].x] = true
		kit = MeshKit.new()
		Figure._head(kit, {"nose": i})
		noses[kit.commit().get_aabb().position.z] = true
	check(eyes.size() == 4 and noses.size() == 4, "duplicate eye tiles or nose profiles")


func test_expressions_are_stable_and_distinct() -> void:
	var seen := {}
	for seed in range(1, 64):
		var look := Figure.traits({}, seed)
		check(look.smile == Figure.traits({}, seed).smile, "expression changed on reload")
		seen[look.smile] = true
	check(seen.has(0) and seen.has(1) and seen.has(2), "missing neutral or smiling faces")
	var mouths := {}
	for smile in 3:
		var kit := MeshKit.new()
		Figure._mouth(kit, {"smile": smile})
		var uv: PackedVector2Array = kit.commit().surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		mouths[uv[0].x] = true
		for p in uv:
			check(p.y <= 5.0 / 32.0, "mouth samples the forehead")
	check(mouths.size() == 3, "the expressions use the same mouth")


## Traits are drawn from the seed, never over what the look sets by hand.
func test_traits_make_people_of_their_own() -> void:
	var base := {"beard": 1, "hair": 0, "cloth": "chiton"}
	check(str(Figure.traits(base, 7)) == str(Figure.traits(base, 7)), "the same person comes out different")
	check(Figure.traits(base, 0) == base, "seed 0 adds traits")
	var seen := {}
	for s in range(1, 41):
		var t := Figure.traits(base, s)
		seen[str([t.skin, t.get("hair_tint", "black"), t.build, t.hat, t.mantle])] = true
		check(t.beard == 1 and t.cloth == "chiton", "traits overrode the look: %s" % t)
	check(seen.size() > 30, "forty people, only %d kinds" % seen.size())
	var hats := 0
	var mantles := 0
	for s in range(1, 201):
		var t := Figure.traits(base, s)
		hats += int(t.hat != "")
		mantles += int(t.mantle != "")
		check(t.mantle != "chiton" or t.cloth != "chiton", "a mantle of the tunic's own cloth")
	check(hats > 40 and hats < 120, "%d hats in 200 men" % hats)
	check(mantles > 40 and mantles < 140, "%d mantles in 200 men" % mantles)
	for s in range(1, 60):
		check(Figure.traits({"woman": true, "skirt": "long"}, s).hat == "", "a woman in a hat")
		check(Figure.traits(Figure.LOOKS.scythian, s).hat == "", "a hat over a Scythian hood")
		check(Figure.traits({"sleeves": true}, s).mantle == "", "a mantle over a Scythian coat")
	var fixed := Figure.traits({"hat": "pilos", "skin": Color.RED, "build": 1.0}, 3)
	check(fixed.hat == "pilos" and fixed.skin == Color.RED and fixed.build == 1.0, "a trait set by hand was redrawn")


## The traits reach the figure: the skin tone in the skin's vertex colour, a
## stout frame hangs its arms wider, the hat is its own mesh and a load on the
## head takes its place.
func test_traits_reach_the_figure() -> void:
	var root := Node3D.new()
	var look := {"skin": Color(0.6, 0.5, 0.4), "build": 1.12, "hat": "petasos", "mantle": ""}
	var j := Figure.build(root, "chiton", look, 5)
	var shoulder: Node3D = j.r_shoulder
	check(shoulder.position.x > 0.23 * 1.1, "a stout frame does not widen the shoulders: %.3f" % shoulder.position.x)
	var head: Node3D = j.head
	check(head.get_node_or_null("Hat") != null, "no hat on the head")
	var arm: MeshInstance3D = (j.r_elbow as Node3D).get_child(0)
	var tinted := false
	for s in arm.mesh.get_surface_count():
		var a := arm.mesh.surface_get_arrays(s)
		var cols: PackedColorArray = a[Mesh.ARRAY_COLOR]
		# vertex colours are stored at 8 bits a channel
		if cols.size() > 0 and absf(cols[0].r - 0.6) < 0.01 and absf(cols[0].g - 0.5) < 0.01 and absf(cols[0].b - 0.4) < 0.01:
			tinted = true
	check(tinted, "the skin tone is not in the arm's colour")
	root.free()
	var n := Npc.new()
	n.look = {"beard": 1, "hat": "pilos"}
	Engine.get_main_loop().root.add_child(n)
	var hat: Node3D = (n.joints.head as Node3D).get_node("Hat")
	var before := hat.visible
	n.carry_pose = "head_carry"
	var after := hat.visible
	n.free()
	check(before and not after, "a hydria on the head goes on over the hat")


func test_emphasis_and_stride_settle() -> void:
	check(Figure.emphasis(-0.2) == 0 and Figure.emphasis(0.4) == 1 and Figure.emphasis(1.3) == 0, "gesture timing")
	var step := Figure.step_motion(0.25)
	check(step.chest.y * step.pelvis.y < 0 and step.r_elbow.x > step.l_elbow.x, "missing counter rotation")
