class_name PurseBadge
extends HBoxContainer
## The purse in the corner of the screen: a drawn coin and the number of obols
## beside it. Drawn, not a glyph: the UI font has no coin, and a stamped disc
## reads at any text scale. It bumps when the count changes.

const COIN := 30.0
const GOLD := Color(0.83, 0.66, 0.30)
const RIM := Color(0.52, 0.38, 0.16)
const SHINE := Color(0.96, 0.84, 0.52)

var _coin: Control
var _count: Label
var _bump: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 10)
	_coin = Control.new()
	_coin.name = "Coin"
	_coin.custom_minimum_size = Vector2(COIN, COIN)
	_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_coin.pivot_offset = Vector2(COIN, COIN) / 2.0
	_coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coin.draw.connect(_draw_coin)
	add_child(_coin)
	_count = UiStyle.label("", 26, UiStyle.BORDER)
	_count.name = "Count"
	add_child(_count)
	Game.purse_changed.connect(func(_o: int) -> void: refresh(true))
	Game.state_restored.connect(refresh)
	refresh()


## Shows the purse as it is; `bump` gives the coin a small jump.
func refresh(bump: bool = false) -> void:
	_count.text = str(Game.obols)
	if not bump or not is_inside_tree():
		return
	if _bump:
		_bump.kill()
	_coin.scale = Vector2.ONE * 1.35
	_bump = create_tween()
	_bump.tween_property(_coin, "scale", Vector2.ONE, 0.35)


func count_text() -> String:
	return _count.text


## A struck coin: dark rim, gold face, a pale crescent of light on the upper
## left and a square punch mark in the middle (an incuse, as on early staters).
func _draw_coin() -> void:
	var c := Vector2(COIN, COIN) / 2.0
	var r := COIN / 2.0 - 1.0
	_coin.draw_circle(c + Vector2(2, 2), r, Color(0, 0, 0, 0.75), true, -1.0, false)  # the labels' shadow
	_coin.draw_circle(c, r, RIM, true, -1.0, false)
	_coin.draw_circle(c, r - 3.0, GOLD, true, -1.0, false)
	_coin.draw_arc(c, r - 5.0, PI * 1.05, PI * 1.55, 6, SHINE, 2.0, false)
	var s := r * 0.55
	_coin.draw_rect(Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), RIM, true)
