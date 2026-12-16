extends "res://tests/test_case.gd"
## The screenshot shards: --shard=k/n splits the viewpoints and the UI phases
## between CI jobs, so the slow software renderer does not hold the build. Every
## item has to be rendered by exactly one shard, and no shard left empty.

const Shots := preload("res://scripts/core/shots.gd")


func test_every_item_lands_in_exactly_one_shard() -> void:
	var all: Array = ["hill", "street", "agora", "pier", "dream", "ui", "finds", "end"]
	for n in [2, 3, 4]:
		var seen := {}
		for k in range(1, n + 1):
			var part: PackedStringArray = Shots.shard_pick(all, "%d/%d" % [k, n])
			check(part.size() >= 1, "shard %d/%d is empty" % [k, n])
			for name: String in part:
				check(not seen.has(name), "%s is in two shards at n=%d" % [name, n])
				seen[name] = true
		check(seen.size() == all.size(), "at n=%d only %d of %d items are rendered" % [n, seen.size(), all.size()])


func test_a_bad_shard_gives_nothing() -> void:
	for bad: String in ["", "0/2", "3/2", "a/b", "1/0", "1", "1/2/3"]:
		check(Shots.shard_pick(["a", "b"], bad).is_empty(), "shard '%s' was not rejected" % bad)
