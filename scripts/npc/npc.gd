class_name Npc
extends StaticBody3D
## A person in the city. Talk with E: the DialoguePanel walks `dialogue`, so a
## conversation can branch. A talkable Npc carries a speech bubble over the
## head, and the head turns to the player when they come close.
##
## With `patrol` set, the same person paces between local points instead of
## standing still, and stops to face whoever comes up to them.

## How close the player has to be for a pacing Npc to stop and turn.
const ATTENTION := 6.0
## Distance covered by one stride, so the step matches the walk speed.
const STRIDE := 1.1

@export var npc_id := ""
@export var name_key := ""
## A Dialogue Manager resource; every talkable NPC needs one.
@export var dialogue: DialogueResource
@export var dialogue_start := "start"
@export var pose := "stand"
@export var body_mat := "chiton"
## Overrides Figure.look_for(npc_id) when set.
@export var look := {}
@export var figure_scale := 1.0
@export var talkable := true
## Without a body to bump into: for someone working right beside the way people
## walk (the carrier on the pier), who would otherwise shove the player aside.
@export var solid := true

## Local offsets from the spawn that this person walks between, in order.
@export var patrol := PackedVector3Array()
@export var patrol_speed := 0.55
@export var patrol_pause := 2.6
## Pose taken at each waypoint, cycled: the actor thinks, then rehearses.
@export var patrol_poses := PackedStringArray(["think", "declaim"])
## Seconds at each waypoint, in order; missing entries take patrol_pause. A
## zero walks straight on: a corner to turn on the way somewhere.
@export var patrol_pauses := PackedFloat32Array()
## Which way to face at each waypoint (yaw in degrees, as rotation.y); NAN or a
## missing entry keeps the heading he arrived with. Sitting down needs it.
@export var patrol_faces := PackedFloat32Array()
## Background folk keep walking past the player instead of stopping to face them.
@export var stops_for_player := true

## Emitted on arriving at a waypoint, before its pause: the scene hangs props
## on it (an armful of logs picked up here, put down there).
signal reached(index: int)
## Emitted when the pause at a waypoint runs out and he sets off again (at
## once for a zero pause): the bread comes off the oven wall here.
signal departed(index: int)

var joints := {}
## Walking with the arms full: the arms stay in the carry pose, only the legs stride.
var carrying := false
## The pose the arms keep while carrying: hugging a load, or a jar on the head.
@export var carry_pose := "carry":
	set(v):
		carry_pose = v
		_sync_hat()
## Walk on the ground's own height (Topo.surface) instead of the spawn's: for a
## round over paving that falls with the street.
@export var follow_ground := false
var marker: TalkMarker
var _t := 0.0
var _head_yaw := 0.0
var _head_pitch := 0.0
var _face_seed: int
var _gesture_start := -10.0
var _gesture_side := "r"
var _eyes: ShaderMaterial
var _expression := Vector2.ZERO
var _last_tick := -1
var _last_pose := ""
var _marker_y := 0.0

var _home := Vector3.ZERO
var _waypoint := 0
var _pause_left := 0.0
var _stride := 0.0
var _stride_length := STRIDE
var _face := 0.0
var _pose_now := ""
var _step: AudioStreamPlayer3D


func gesture(left: bool = false, delay: float = 0.0) -> void:
	_gesture_start = _t + delay
	_gesture_side = "l" if left else "r"


func _ready() -> void:
	collision_layer = 3
	add_to_group(&"npc")
	var body := Node3D.new()
	body.name = "Body"
	body.scale = Vector3.ONE * figure_scale
	add_child(body)
	# a look of their own: named people from Figure.LOOKS, passers-by by place
	var key := npc_id if not npc_id.is_empty() else "%d,%d" % [roundi(position.x * 10.0), roundi(position.z * 10.0)]
	# and traits of their own from the same key: skin, hair, build, a hat or mantle
	_face_seed = hash(key)
	joints = Figure.build(body, body_mat, look if not look.is_empty() else Figure.look_for(key), _face_seed | 1)
	var head := joints.head.get_child(0) as MeshInstance3D
	_eyes = head.get_active_material(0).duplicate() as ShaderMaterial
	head.set_surface_override_material(0, _eyes)
	# A long tunic limits leg swing, so take shorter steps at the same patrol speed.
	if joints.pelvis.get_meta(&"skirt") == "long":
		_stride_length = 0.48
	_sync_hat()
	Figure.apply_pose(joints, pose)
	if not solid:
		# no body to bump into; a talkable one keeps layer 2, the ray's alone
		collision_layer = 2 if talkable else 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.6, 1.3 if pose != "stand" else 1.75, 0.7) * figure_scale
	cs.shape = shape
	cs.position.y = shape.size.y / 2.0
	add_child(cs)
	_t = randf() * 28.0
	_pose_now = pose
	_home = position
	_face = rotation.y
	if not patrol.is_empty():
		# sandals on stone, one per step, for anyone who walks
		_step = AudioStreamPlayer3D.new()
		_step.stream = preload("res://assets/audio/sandals.wav")
		_step.volume_db = -23.0
		_step.unit_size = 1.0
		_step.max_distance = 10.0
		_step.position.y = 0.1
		add_child(_step)
	if talkable:
		marker = TalkMarker.new()
		marker.name = "TalkMarker"
		_marker_y = (1.75 if pose == "stand" else 1.25) * figure_scale + 0.14
		marker.position.y = _marker_y
		add_child(marker)


func can_interact() -> bool:
	return talkable


func get_prompt() -> String:
	return tr("UI_TALK") % tr(name_key)


func interact() -> void:
	Game.dialogue_requested.emit(self)


func _process(delta: float) -> void:
	_t += delta
	var walking := _pace(delta)
	if walking and carrying:
		_pose_now = carry_pose
	# Patrols and their signals continue even beyond the last visible limb.
	var cam := get_viewport().get_camera_3d()
	var distance_sq := global_position.distance_squared_to(cam.global_position) if cam else 0.0
	if distance_sq > (Figure.DRAW_RANGE + 8.0) ** 2:
		_last_tick = -1
		_head_yaw = 0.0
		_head_pitch = 0.0
		if marker:
			marker.visible = false
		return
	var tick := floori(_t * 15.0)
	var looking := cam != null and _pose_now != "sleep" and distance_sq < 25.0
	if not walking and not looking and _head_yaw == 0.0 and _head_pitch == 0.0 and tick == _last_tick and _last_pose == _pose_now:
		if marker:
			_update_marker()
		return
	_last_tick = -1 if walking else tick
	_last_pose = _pose_now
	var extra := Figure.step_motion(_stride) if walking else Figure.motion(_pose_now, _t)
	if walking and carrying:
		extra.erase("l_shoulder")
		extra.erase("r_shoulder")
		extra.erase("l_elbow")
		extra.erase("r_elbow")
		extra.erase("chest")
		extra.erase("pelvis")
		extra.erase("head")
	# Let go before the player crosses behind the neck.
	var want := 0.0
	var pitch := 0.0
	var attention := 0.0
	var gaze := 0.0
	if looking:
		var to := global_basis.inverse() * (cam.global_position - (joints.head as Node3D).global_position)
		var angle := rad_to_deg(atan2(-to.x, -to.z))
		attention = (1.0 - smoothstep(75.0, 116.0, absf(angle))) * (1.0 - smoothstep(12.0, 25.0, distance_sq))
		var limit := 52.0 if _pose_now in ["stand", "walk", "sit"] else 24.0
		want = clampf(angle, -limit, limit) * attention
		pitch = clampf(rad_to_deg(atan2(to.y - figure_scale * 0.15, Vector2(to.x, to.z).length())), -14.0, 14.0) * attention
		gaze = roundf(clampf((angle - _head_yaw * 0.75) * attention / 17.0, -1.0, 1.0))
	var ease := 1.0 - exp(-5.0 * delta)
	_head_yaw = lerpf(_head_yaw, want, ease)
	_head_pitch = lerpf(_head_pitch, pitch, ease)
	if absf(_head_yaw) < 0.01:
		_head_yaw = 0.0
	if absf(_head_pitch) < 0.01:
		_head_pitch = 0.0
	var q := tick / 15.0
	var closed := _pose_now == "sleep" or Figure.blink(q, _face_seed)
	var expression := Vector2(1.0 if closed else 0.0, gaze)
	if expression != _expression:
		_expression = expression
		_eyes.set_shader_parameter("expression", expression)
	var breath := 0.0
	if not walking and not carrying:
		breath = sin(q * (1.28 + posmod(_face_seed, 7) * 0.06))
		if _pose_now == "stand":
			Figure.idle(extra, q, _face_seed, attention)
		var age := q - _gesture_start
		if age >= 0.0 and age < 1.3:
			var beat := Figure.emphasis(age)
			extra["head"] = extra.get("head", Vector3.ZERO) + Vector3(-8 * Figure.emphasis(age * 1.5), 0, 0)
			if _pose_now == "stand":
				extra["chest"] = Vector3(-4 * beat, 0, 0)
				extra[_gesture_side + "_shoulder"] = Vector3(32, 0, 9 if _gesture_side == "l" else -9) * beat
				extra[_gesture_side + "_elbow"] = Vector3(56 * Figure.emphasis(age - 0.09), 0, 0)
	(joints.chest as Node3D).scale = Vector3(1, 1 + breath * 0.009, 1 + breath * 0.018)
	extra["head"] = extra.get("head", Vector3.ZERO) + Vector3(_head_pitch, _head_yaw, 0)
	Figure.apply_pose(joints, _pose_now, extra)
	_update_marker()


## Walk the patrol, unless the player has come up: then stand, face them and let
## the current pose (thinking, declaiming, plain standing) play out. Returns
## true while actually walking, which is when the step motion drives the legs.
func _pace(delta: float) -> bool:
	if patrol.is_empty() or Game.ui_blocking:
		return false
	var player := _player()
	if stops_for_player and player != null and global_position.distance_to(player.global_position) < ATTENTION:
		# Someone sitting down only turns the head: swinging the whole seated
		# body round would put the legs through the seat. Nor does anyone turn
		# their back on the work they are facing at a waypoint.
		var busy := _pause_left > 0.0 and not is_nan(face_at(_waypoint))
		if not seated() and not busy:
			_face_towards(global_position.direction_to(player.global_position), delta)
		# stopped mid-stride: stand, or keep holding the load, never drop into
		# the home pose (a baker would kneel in the middle of the yard)
		if _pose_now == "walk" or (carrying and _pose_now == carry_pose):
			_pose_now = carry_pose if carrying else "stand"
		return false
	if _pause_left > 0.0:
		_pause_left = maxf(0.0, _pause_left - delta)
		var yaw := face_at(_waypoint)
		if not is_nan(yaw):
			_face_towards(Vector3(-sin(yaw), 0, -cos(yaw)), delta)
		if _pause_left == 0.0:
			departed.emit(_waypoint)
			_waypoint = (_waypoint + 1) % patrol.size()
		return false
	var to := _home + patrol[_waypoint] - position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.06:
		_pause_left = pause_at(_waypoint)
		_pose_now = patrol_poses[_waypoint % patrol_poses.size()]
		reached.emit(_waypoint)
		if _pause_left <= 0.0:
			departed.emit(_waypoint)
			_waypoint = (_waypoint + 1) % patrol.size()
		return false
	var step := minf(patrol_speed * delta, dist)
	position += to / dist * step
	if follow_ground:
		global_position.y = Topo.surface(global_position.x, global_position.z)
	var before := _stride
	# a boy's stride is shorter than a man's
	_stride = fposmod(_stride + step / (_stride_length * figure_scale), 1.0)
	# two steps per stride: at the half, and at the wrap
	if _step != null and ((before < 0.5 and _stride >= 0.5) or before > _stride):
		_step.pitch_scale = randf_range(0.9, 1.1)
		_step.play()
		if patrol_speed >= 1.45:
			var foot := global_basis.x * (0.09 if _stride < 0.5 else -0.09)
			get_tree().call_group(&"foot_dust", &"kick_dust", global_position + foot, 0.62)
	_face_towards(to / dist, delta)
	_pose_now = "walk"
	return true


func pause_at(i: int) -> float:
	return patrol_pauses[i] if i < patrol_pauses.size() else patrol_pause


func face_at(i: int) -> float:
	return deg_to_rad(patrol_faces[i]) if i < patrol_faces.size() and not is_nan(patrol_faces[i]) else NAN


func pose_now() -> String:
	return _pose_now


## True in a pose that rests the hips on something (Figure.SEAT well under standing).
func seated() -> bool:
	return float(Figure.SEAT.get(_pose_now, 0.92)) < 0.7


func _face_towards(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	_face = lerp_angle(_face, atan2(-dir.x, -dir.z), 1.0 - exp(-7.0 * delta))
	rotation.y = _face


func _player() -> Node3D:
	return get_tree().get_first_node_in_group(&"player") as Node3D


## The bubble bobs on the 15 fps clock the rest of the city moves on, hides while
## any panel is open, and goes quiet once the player has heard this person out.
func _update_marker() -> void:
	if marker == null:
		return
	# Hang it off the head joint: a baker leaning over the oven and an actor
	# declaiming upright do not have their heads at the same height.
	var head: Node3D = joints.get("head")
	if head != null:
		_marker_y = head.global_position.y - global_position.y + 0.55 * figure_scale
	marker.visible = not Game.ui_blocking
	var step := floorf(_t * 15.0) / 15.0
	marker.position.y = _marker_y + sin(step * 2.2) * 0.03
	var heard: bool = Game.talked.get(npc_id, false)
	marker.modulate = Color(0.62, 0.57, 0.47, 0.85) if heard else Color.WHITE


## A load carried on the head (a hydria, a basket) takes the hat's place.
func _sync_hat() -> void:
	var head: Node3D = joints.get("head")
	if head == null:
		return
	var hat := head.get_node_or_null("Hat")
	if hat != null:
		hat.visible = carry_pose != "head_carry"
