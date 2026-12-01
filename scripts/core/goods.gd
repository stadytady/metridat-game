class_name Goods
extends RefCounted
## Small buying and swapping in the town: a purse of obols and a bag of a few
## things, no market and no prices that move. The player buys from the people
## who make or catch things (the potter, the fisherman, the baker, the wine
## seller) in their talk, swaps a thing picked up in the town for something,
## and gives some of what they have to someone, which starts a scene of its own
## (a deed).
##
## Pure rules here; Game holds the purse, the bag and the deeds (all saved) and
## the dialogues call Game.can_buy/buy, can_swap/swap and can_give/give.

## What the walk starts with in the purse.
const START_OBOLS := 6

## id -> [name key, price in obols, seller npc_id]. A price of 0: not for sale,
## only got by swapping or picking up.
const LIST := {
	"lamp": ["GOODS_LAMP", 3, "potter"],
	"cup": ["GOODS_CUP", 2, "potter"],
	"fish": ["GOODS_FISH", 2, "fisher"],
	"bread": ["GOODS_BREAD", 1, "baker"],
	"oil": ["GOODS_OIL", 3, "wine_seller"],
	"wine": ["GOODS_WINE", 1, "wine_seller"],
	"amber": ["GOODS_AMBER", 0, ""],
	"wool": ["GOODS_WOOL", 0, ""],
}

## Swaps: id -> [what the player gives, what they get, with whom].
const SWAPS := {
	"amber_oil": ["amber", "oil", "wine_seller"],
	"wool_bread": ["wool", "bread", "baker"],
}

## Things that need another first, and use it up: wine is poured into the
## player's own cup (the cup becomes the cup of wine).
const NEEDS := {"wine": "cup"}

## Deeds: giving something starts a scene. id -> [what is given, to whom].
## Fish to Myrto: she cooks it on the hearth for the evening. A lamp at the
## sanctuary: it stands on the votive ledge and burns at dusk. Oil to the priest:
## he pours it on the altar fire.
## Wine to Damon: the cup the other skipper owed him; he drinks to the player.
## Oil to the hermit in the cave: his lamp burns full (SageCave).
const DEEDS := {
	"fish_supper": ["fish", "baker"],
	"hecate_lamp": ["lamp", "sanctuary"],
	"oil_offering": ["oil", "priest"],
	"damon_cup": ["wine", "sailor"],
	"sage_oil": ["oil", "sage"],
}


static func price(id: String) -> int:
	return int(LIST[id][1]) if LIST.has(id) else 0


static func name_key(id: String) -> String:
	return String(LIST[id][0]) if LIST.has(id) else id


## Whether the player can buy `id` with `obols` and the bag as it is.
static func can_buy(id: String, obols: int, bag: Dictionary) -> bool:
	if not LIST.has(id) or price(id) <= 0 or obols < price(id):
		return false
	var need := String(NEEDS.get(id, ""))
	return need == "" or int(bag.get(need, 0)) > 0


## The purse and the bag after buying `id` (unchanged if it cannot be bought).
static func after_buy(id: String, obols: int, bag: Dictionary) -> Array:
	var b := bag.duplicate()
	if not can_buy(id, obols, bag):
		return [obols, b]
	var need := String(NEEDS.get(id, ""))
	if need != "":
		b[need] = int(b[need]) - 1
		if int(b[need]) <= 0:
			b.erase(need)
	b[id] = int(b.get(id, 0)) + 1
	return [obols - price(id), b]


static func can_swap(swap: String, bag: Dictionary) -> bool:
	return SWAPS.has(swap) and int(bag.get(String(SWAPS[swap][0]), 0)) > 0


static func after_swap(swap: String, bag: Dictionary) -> Dictionary:
	var b := bag.duplicate()
	if not can_swap(swap, bag):
		return b
	var give := String(SWAPS[swap][0])
	var get_ := String(SWAPS[swap][1])
	b[give] = int(b[give]) - 1
	if int(b[give]) <= 0:
		b.erase(give)
	b[get_] = int(b.get(get_, 0)) + 1
	return b


## Whether a deed can be done: the thing in the bag and not done before.
static func can_give(deed: String, bag: Dictionary, deeds: Dictionary) -> bool:
	return DEEDS.has(deed) and not deeds.get(deed, false) and int(bag.get(String(DEEDS[deed][0]), 0)) > 0


static func after_give(deed: String, bag: Dictionary) -> Dictionary:
	var b := bag.duplicate()
	var thing := String(DEEDS[deed][0])
	b[thing] = int(b.get(thing, 0)) - 1
	if int(b[thing]) <= 0:
		b.erase(thing)
	return b
