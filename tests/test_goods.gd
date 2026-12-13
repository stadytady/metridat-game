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
	for j: String in G.JOBS:
		var job: Array = G.JOBS[j]
		var giver := _dialogue(String(job[0]))
		check(giver.contains('Game.can_take_job("%s")' % j) and giver.contains('Game.take_job("%s")' % j), "job %s is not offered by %s" % [j, job[0]])
		var to := _dialogue(String(job[2]))
		check(to.contains('Game.can_deliver("%s")' % j) and to.contains('Game.deliver("%s")' % j), "job %s is not paid for by %s" % [j, job[2]])
	for npc: String in ["potter", "fisher", "baker", "wine_seller", "priest", "sailor", "sage", "measurer"]:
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


## Odd jobs: take the thing, carry it, get paid; a few times a walk, never
## twice at once, and the carried thing is not for sale.
func test_odd_jobs_pay_a_few_times() -> void:
	for j: String in G.JOBS:
		var job: Array = G.JOBS[j]
		var thing := String(job[1])
		check(G.LIST.has(thing) and G.price(thing) == 0, "%s carries %s, which is unnamed or for sale" % [j, thing])
		check(job[0] != job[2], "%s is carried to its own giver" % j)
		var bag := {}
		var jobs := {}
		var obols := 1
		for n in int(job[4]):
			check(G.can_take_job(j, bag, jobs), "%s cannot be taken a %d time" % [j, n + 1])
			bag = G.after_take_job(j, bag)
			check(not G.can_take_job(j, bag, jobs), "%s is taken twice at once" % j)
			check(G.can_deliver(j, bag), "%s cannot be delivered" % j)
			var after: Array = G.after_deliver(j, obols, bag, jobs)
			check(int(after[0]) == obols + int(job[3]), "%s pays %d" % [j, int(after[0]) - obols])
			obols = after[0]
			bag = after[1]
			jobs = after[2]
			check(not bag.has(thing), "%s stays in the bag after it is handed over" % thing)
		check(not G.can_take_job(j, bag, jobs), "%s is offered more than %d times" % [j, job[4]])
		check(not G.can_deliver(j, bag), "%s is paid for with nothing carried" % j)
		var same: Array = G.after_deliver(j, obols, bag, jobs)
		check(int(same[0]) == obols and same[2] == jobs, "delivering nothing pays")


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


func test_bag_cards_follow_stock_when_reopening_the_page() -> void:
	var saved := Game.bag
	Game.bag = {}
	for id: String in Goods.LIST:
		Game.bag[id] = 1
	var book := GoalsPanel.new()
	Engine.get_main_loop().root.add_child(book)
	book._set_page(2)
	var grid := book._body.get_child(0)
	for id: String in Goods.LIST:
		check(grid.has_node(id), "missing item card " + id)
	Game.bag = {}
	book._set_page(3)
	book._set_page(2)
	check(not book._body.get_child(0) is GridContainer, "empty bag still shows goods")
	Game.bag = saved
	book.free()


func test_the_purse_and_bag_come_back_with_a_save() -> void:
	var was := [Game.obols, Game.bag.duplicate(), Game.deeds.duplicate(), Game.jobs.duplicate()]
	Game.obols = 3
	Game.bag = {"bread": 2}
	Game.deeds = {"fish_supper": true}
	Game.jobs = {"wine_round": 1}
	var snap := SaveGame.snapshot(Vector3.ZERO, 0.0)
	Game.obols = 0
	Game.bag = {}
	Game.deeds = {}
	Game.jobs = {}
	SaveGame.apply(snap)
	check(Game.obols == 3 and Game.bag.get("bread", 0) == 2 and Game.deed("fish_supper"), "the save loses the purse, the bag or the deeds")
	check(int(Game.jobs.get("wine_round", 0)) == 1, "the save forgets the jobs done")
	# an older save, without them: a new walk's purse
	SaveGame.apply({"version": SaveGame.VERSION, "found": []})
	check(Game.obols == G.START_OBOLS and Game.bag.is_empty() and Game.deeds.is_empty() and Game.jobs.is_empty(), "an old save keeps a stale purse")
	Game.jobs = was[3]
	Game.obols = was[0]
	Game.bag = was[1]
	Game.deeds = was[2]
