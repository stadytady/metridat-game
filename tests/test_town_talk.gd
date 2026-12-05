extends "res://tests/test_case.gd"
## The town talking among itself (TownTalk): every line and speaker has both
## languages, an exchange is a back-and-forth, it starts only for a hearer
## close by, with the pair together and the town quiet long enough.

const HUD := preload("res://scripts/ui/hud.gd")


func test_every_line_is_translated_and_answered() -> void:
	for pair: String in TownTalk.PAIRS:
		var p: Array = TownTalk.PAIRS[pair]
		check(p[0] != p[1], "%s talks to itself" % pair)
		for lang: String in ["en", "ru"]:
			TranslationServer.set_locale(lang)
			for who: String in [p[2], p[3]]:
				check(tr(who) != who, "%s: speaker %s has no %s name" % [pair, who, lang])
		var exchanges: Array = p[4]
		check(exchanges.size() >= 2, "%s has only %d exchange" % [pair, exchanges.size()])
		for ex: Array in exchanges:
			check(ex.size() >= 2, "%s has a line nobody answers" % pair)
			for i in ex.size():
				var line: Array = ex[i]
				if i > 0:
					check(int(line[0]) != int(ex[i - 1][0]), "%s: one speaker says two lines in a row" % pair)
				for lang: String in ["en", "ru"]:
					TranslationServer.set_locale(lang)
					check(tr(line[1]) != line[1], "%s has no %s text" % [line[1], lang])
	TranslationServer.set_locale("en")


func test_a_pair_talks_only_when_heard() -> void:
	var g := TownTalk.PAIR_GAP + 1.0
	check(TownTalk.due(g, 0.0, 0.0, 3.0, 5.0, false), "a pair close by does not talk")
	check(not TownTalk.due(g, 0.0, 0.0, 3.0, TownTalk.HEAR_R + 0.5, false), "a pair talks for nobody")
	check(not TownTalk.due(g, 0.0, 0.0, TownTalk.PAIR_R + 1.0, 5.0, false), "two people apart talk to each other")
	check(not TownTalk.due(g, 0.0, 0.0, 3.0, 5.0, true), "a pair talks over a panel")
	check(not TownTalk.due(TownTalk.PAIR_GAP - 1.0, 0.0, -INF, 3.0, 5.0, false), "a pair says it again too soon")
	check(not TownTalk.due(g, -INF, g - 1.0, 3.0, 5.0, false), "two exchanges in the town close together")
	check(TownTalk.due(0.0, -INF, -INF, 3.0, 5.0, false), "a pair waits for its first word")


func test_lines_follow_one_another() -> void:
	check(TownTalk.lines_out(0.0, 2) == 1, "the first line waits")
	check(TownTalk.lines_out(TownTalk.LINE_EVERY - 0.01, 2) == 1, "the answer comes at once")
	check(TownTalk.lines_out(TownTalk.LINE_EVERY, 2) == 2, "the answer does not come")
	check(TownTalk.lines_out(TownTalk.LINE_EVERY * 9.0, 2) == 2, "more lines than the exchange has")


func test_the_line_names_who_says_it() -> void:
	TranslationServer.set_locale("en")
	var s := HUD.bark_text("BARK_WHO_SAILOR", "BARK_PIER_1A")
	check(s.begins_with("A sailor: ") and s.ends_with(tr("BARK_PIER_1A")), "the line reads '%s'" % s)
