extends "res://tests/qa/scenario.gd"
## The town talks: by the potter's wheel Kallias and the boy trade a couple of
## lines over the key strip, each naming its speaker; once the lamps are lit,
## nobody starts another.


func fixture() -> Dictionary:
	return {"hour": 0.3, "at": Vector2(14.6, 5.6), "look": Vector3(13.0, 5.7, 9.4)}


func run() -> void:
	var hud: Node = main().get_node("HUD")
	var heard: Array[String] = []
	# only the wheel's: the walk starts on the hill, where Phaidros and the priest may be at it
	var on_bark := func(who: String, line: String) -> void:
		if line.begins_with("BARK_WHEEL"):
			heard.append(who + "|" + line)
	Game.bark_requested.connect(on_bark)
	step("Kallias and the boy")
	var talk: TownTalk = main().world.get_node("TownTalk")
	# TownTalk keeps game time, and the hill's pair may have taken the town's
	# turn at spawn: forget it, and wait in game seconds, not on the wall clock
	# (a rendered run at --fixed-fps 15 on a slow GPU gets far fewer frames)
	talk._last_any = -INF
	var waited := 0.0
	while heard.size() < 2 and waited < TownTalk.LINE_EVERY * 4.0 + 5.0:
		await seconds(0.25)
		waited += 0.25
	check(heard.size() >= 2, "the wheel was quiet: %s" % [heard])
	if heard.size() >= 2:
		check(heard[0].split("|")[0] in ["NPC_POTTER_NAME", "NPC_BOY_NAME"], "a stranger talked at the wheel: %s" % heard[0])
		check(heard[0].split("|")[0] != heard[1].split("|")[0], "nobody answered: %s" % [heard])
	check(hud.bark_shown().contains(":"), "the HUD shows no line: '%s'" % hud.bark_shown())
	await shot("wheel_talk")
	step("quiet after dusk")
	while not talk._on.is_empty():
		await seconds(0.25)  # an exchange under way is let finish
	Game.time_override = DayCycle.LAMPS_ON + 0.02
	talk._last.clear()
	talk._last_any = -INF
	var n := heard.size()
	await seconds(4.0)
	check(heard.size() == n, "people still talk at night: %s" % [heard.slice(n)])
	Game.time_override = -1.0
	Game.bark_requested.disconnect(on_bark)
