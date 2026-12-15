extends "res://tests/test_case.gd"

const MIX := preload("res://scripts/core/world_audio.gd")
const AMB := preload("res://scripts/world/ambience.gd")


func test_sea_crossfade_follows_the_water() -> void:
	for pair in [[Weather.DAWN_SWELL, Vector3.RIGHT], [1.0, Vector3.UP], [Weather.STORM_SWELL, Vector3.BACK]]:
		check(AMB.shore_gains(Sea.sea_state(pair[0])).is_equal_approx(pair[1]), "wrong surf at %s" % pair[0])
	for direction in [-1, 1]:
		var gains := AMB.shore_gains(direction * 0.5)
		check(is_equal_approx(gains.length(), 1.0) and gains.y > 0.6 and gains.y < 0.8, "gap in surf")
		check(is_zero_approx(gains.x * gains.z), "breakers during calm")


func test_echo_only_below_rock() -> void:
	var chamber := RoyalKurgan.center() + Vector3.UP
	check(MIX.underground(chamber), "dry kurgan")
	check(not MIX.underground(chamber + Vector3.UP * RoyalKurgan.MOUND_H), "echo on mound")
	check(MIX.underground(SageCave.sage_pos() + Vector3.UP), "dry cave")
	var tomb: Vector3 = MIX.DREAM.ORIGIN + MIX.DREAM.chamber_center()
	check(MIX.underground(tomb + Vector3.UP), "dry dream tomb")
	check(not MIX.underground(MIX.DREAM.ORIGIN), "echo on dream path")


func test_new_beds_loop_and_work_sounds_end() -> void:
	for clip: AudioStreamWAV in AMB.SURF + [preload("res://assets/audio/leaves.wav"), preload("res://assets/audio/crickets.wav")]:
		check(clip.loop_mode == AudioStreamWAV.LOOP_FORWARD, "silent after one loop: " + clip.resource_path)
	for clip: AudioStreamWAV in Expedition.PICKS + Expedition.BRUSHES:
		check(clip.loop_mode == AudioStreamWAV.LOOP_DISABLED and clip.get_length() > 0.2, clip.resource_path)
