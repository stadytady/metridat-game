extends "res://tests/test_case.gd"
## Small trade: the purse pays for what it can and no more, wine needs (and
## fills) the player's own cup, a swap needs the thing to swap, a deed is done
## once; every seller, swap and deed has its choice in the right person's talk;
## the things to pick up lie where a player can reach them; and the purse, the
## bag and the deeds come back with a save.

const G := preload("res://scripts/core/goods.gd")
const BARTER := preload("res://scripts/world/barter.gd")
const KURGAN := preload("res://scripts/world/royal_kurgan.gd")
const ALTAR := preload("res://scripts/world/altar.gd")


func test_the_purse_pays_for_what_it_can() -> void:
	check(not G.can_buy("lamp", 2, {}), "a 3-obol lamp for 2 obols")
	var a: Array = G.after_buy("lamp", 5, {})
	check(a[0] == 2 and a[1].get("lamp", 0) == 1, "buying a lamp: %s" % [a])
	var none: Array = G.after_buy("lamp", 2, {})
	check(none[0] == 2 and none[1].is_empty(), "a purchase that cannot be made changes things: %s" % [none])
	check(not G.can_buy("amber", 99, {}), "amber is sold, though it is only found")
	var total := 0
	for id: String in G.LIST:
		total += G.price(id)
	check(total > G.START_OBOLS, "the starting purse buys everything: no choice to make")
	check(G.can_buy("fish", G.START_OBOLS, {}), "the starting purse buys nothing worth giving")


func test_wine_goes_in_your_own_cup() -> void:
	check(not G.can_buy("wine", 5, {}), "wine without a cup")
	var a: Array = G.after_buy("wine", 5, {"cup": 1})
	check(a[1].get("wine", 0) == 1 and not a[1].has("cup"), "the cup is not filled: %s" % [a[1]])


func test_swaps_and_deeds() -> void:
	check(not G.can_swap("amber_oil", {}), "a swap with nothing to swap")
	var b := G.after_swap("amber_oil", {"amber": 1})
	check(b.get("oil", 0) == 1 and not b.has("amber"), "amber for oil: %s" % [b])
	check(G.can_give("fish_supper", {"fish": 1}, {}), "a fish cannot go to Myrto")
	check(not G.can_give("fish_supper", {"fish": 1}, {"fish_supper": true}), "the same deed twice")
	check(not G.can_give("fish_supper", {}, {}), "a deed with nothing to give")
	check(G.after_give("oil_offering", {"oil": 1}).is_empty(), "the oil stays in the bag after the offering")
	for s: String in G.SWAPS:
		check(G.LIST.has(G.SWAPS[s][0]) and G.LIST.has(G.SWAPS[s][1]), "swap %s names an unknown thing" % s)
	for d: String in G.DEEDS:
		check(G.LIST.has(G.DEEDS[d][0]), "deed %s gives an unknown thing" % d)


func _dialogue(npc: String) -> String:
	return FileAccess.get_file_as_string("res://data/dialogues/%s.dialogue" % npc)


## Every thing for sale is in its seller's talk, every swap with its partner,
## every deed given in person with its recipient; none of them is the first
## choice (the walkthrough takes the first) or after the remark on a find.
func test_every_trade_is_in_the_right_talk() -> void:
	for id: String in G.LIST:
		if G.price(id) <= 0:
			continue
		var text := _dialogue(String(G.LIST[id][2]))
		check(text.contains('Game.can_buy("%s")' % id) and text.contains('Game.buy("%s")' % id), "%s is not for sale at %s" % [id, G.LIST[id][2]])
	for s: String in G.SWAPS:
		var text := _dialogue(String(G.SWAPS[s][2]))
		check(text.contains('Game.can_swap("%s")' % s) and text.contains('Game.swap("%s")' % s), "swap %s is missing from %s" % [s, G.SWAPS[s][2]])
	for d: String in G.DEEDS:
		var who := String(G.DEEDS[d][1])
		if who == "sanctuary":
			continue  # set on the ledge, not given in a talk (LedgeSpot)
		var text := _dialogue(who)
		check(text.contains('Game.can_give("%s")' % d) and text.contains('Game.give("%s")' % d), "deed %s is missing from %s" % [d, who])
	for npc: String in ["potter", "fisher", "baker", "wine_seller", "priest", "sailor", "sage"]:
		var lines := _dialogue(npc).split("\n")
		var choices: Array[String] = []
		for l: String in lines:
			if l.begins_with("- "):
				choices.append(l)
		check(not choices.is_empty() and not choices[0].contains("Game.can_"), "%s offers a trade first" % npc)
		var saw := -1
		for i in choices.size():
			if choices[i].contains("_CHOICE_SAW"):
				saw = i
		check(saw == choices.size() - 1, "%s has a choice after the remark on a find" % npc)


func test_every_name_is_translated() -> void:
	for lang: String in ["en", "ru"]:
		TranslationServer.set_locale(lang)
		for id: String in G.LIST:
			check(tr(G.name_key(id)) != G.name_key(id), "%s has no %s name" % [id, lang])
		for d: String in G.DEEDS:
			check(tr("DEED_" + d.to_upper()) != "DEED_" + d.to_upper(), "deed %s has no %s line" % [d, lang])
	TranslationServer.set_locale("en")


func test_things_lie_where_a_player_reaches_them() -> void:
	var amber := BARTER.amber_pos()
	check(amber.y > 0.4, "the amber bead lies in the surf: %.2f" % amber.y)
	var wool := BARTER.wool_pos()
	check(is_equal_approx(wool.y, Topo.KURGAN_H), "the wool is off the kurgan terrace: %.2f" % wool.y)
	check(KURGAN.earth_height(wool.x, wool.z) < 0.1, "the wool lies on the mound")
	var ledge := BARTER.LEDGE
	check(absf(ledge.z - (Topo.SANCT_CENTER.y - 4.2)) > 0.4, "the lamp's place is on a figurine")
	check(ledge.z > Topo.SANCT_CENTER.y - 5.0, "the lamp's place is off the ledge's end")
	var a := ALTAR.SPOT
	var f := BARTER.flask_pos()
	check(absf(f.x - a.x) > ALTAR.SIZE.x / 2.0, "the flask is inside the altar")


func test_the_purse_and_bag_come_back_with_a_save() -> void:
	var was := [Game.obols, Game.bag.duplicate(), Game.deeds.duplicate()]
	Game.obols = 3
	Game.bag = {"bread": 2}
	Game.deeds = {"fish_supper": true}
	var snap := SaveGame.snapshot(Vector3.ZERO, 0.0)
	Game.obols = 0
	Game.bag = {}
	Game.deeds = {}
	SaveGame.apply(snap)
	check(Game.obols == 3 and Game.bag.get("bread", 0) == 2 and Game.deed("fish_supper"), "the save loses the purse, the bag or the deeds")
	# an older save, without them: a new walk's purse
	SaveGame.apply({"version": SaveGame.VERSION, "found": []})
	check(Game.obols == G.START_OBOLS and Game.bag.is_empty() and Game.deeds.is_empty(), "an old save keeps a stale purse")
	Game.obols = was[0]
	Game.bag = was[1]
	Game.deeds = was[2]
