class_name UiStyle
extends RefCounted
## Late-90s console UI: flat dark panels, hard 2 px borders, no rounding,
## aliased text (see gui/theme/default_font_antialiasing in project.godot).

const BG := Color(0.07, 0.055, 0.04, 0.88)
const BORDER := Color("#c9953f")
const TEXT := Color("#e6d6b4")
const MUTED := Color("#a8977a")
const HISTORY := Color("#7aa39b")
const FICTION := Color("#d98b55")
const GOLD := Color("#ebc487")
const BRONZE := Color("#967547")
const INK := Color("#101e24")


static func book_panel() -> StyleBoxFlat:
	var frame := panel()
	frame.bg_color = INK
	frame.border_color = GOLD
	frame.set_content_margin_all(32)
	return frame


static func book_button(b: Button, primary := false) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var active := primary or state.contains("pressed")
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#654628") if active else (Color("#29434a") if state == "hover" else Color("#192e35"))
		if primary and state == "hover":
			style.bg_color = Color("#805932")
		style.border_color = GOLD if active else Color("#385158")
		style.border_width_bottom = 3
		style.set_content_margin_all(10)
		b.add_theme_stylebox_override(state, style)
		if state != "normal":
			b.add_theme_color_override("font_" + state + "_color", GOLD if active else UiStyle.TEXT)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = GOLD
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_color_override("font_focus_color", GOLD)


static func draw_frame(card: Control, title: Label) -> void:
	var box := Rect2(Vector2.ZERO, card.size).grow(-12)
	card.draw_rect(box, BRONZE, false, 2)
	for i in 4:
		var corner := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
		card.draw_set_transform(corner[i], i * PI / 2)
		card.draw_polyline([Vector2(0,42), Vector2(18,42), Vector2(18,18), Vector2(9,18),
				Vector2(9,27), Vector2(0,27), Vector2.ZERO, Vector2(42,0), Vector2(42,9), Vector2(18,9)], GOLD, 3)
	card.draw_set_transform(Vector2.ZERO)
	for side: int in [-1, 1]:
		var origin := Vector2(card.size.x / 2, 32 + title.size.y / 2)
		var gap := maxf(150.0, title.get_minimum_size().x * 0.5 + 32.0)
		var d := Vector2(side, 0)
		card.draw_line(origin + d * (gap + 35), origin + d * 450, BRONZE, 2)
		for j in 3:
			var p := origin + d * (gap + j * 14)
			var h := Vector2(0, 8 - 2 * j)
			card.draw_colored_polygon([p - d * 6, p - h, p + d * 6, p + h], GOLD)


static func rule() -> Control:
	var line := ColorRect.new()
	line.color = Color(0.55, 0.4, 0.2, 0.8)
	line.custom_minimum_size = Vector2(0, 2)
	return line


## The canvas the UI is laid out on. Stretch aspect "expand" keeps it 1080 high
## and 1920 wide at 16:9, makes it taller on 16:10 (Steam Deck: 1920x1200) and
## wider on 21:9 (2560x1080): centre on this, never on a literal 1920x1080.
static func screen(n: Node) -> Vector2:
	if n == null or not n.is_inside_tree():
		return Vector2(1920, 1080)
	return n.get_viewport().get_visible_rect().size


## Where a panel of this size sits centred on the canvas, kept off the edges.
static func centred(n: Node, size: Vector2) -> Vector2:
	return ((screen(n) - size) / 2.0).max(Vector2(40, 40))


## Sets a control's font to `size` times Game.text_scale and remembers the
## base, so rescale() can redraw it when the player changes the text size.
static func font(c: Control, size: int) -> void:
	c.set_meta(&"ui_font", size)
	c.add_theme_font_size_override("font_size", scaled(size))


static func scaled(size: int) -> int:
	return roundi(size * Game.text_scale)


## Every control under `root` that font() sized, at the current text scale.
static func rescale(root: Node) -> void:
	for c: Node in root.find_children("*", "Control", true, false):
		if c.has_meta(&"ui_font"):
			(c as Control).add_theme_font_size_override("font_size", scaled(int(c.get_meta(&"ui_font"))))


static func panel() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG
	sb.border_color = BORDER
	sb.set_border_width_all(2)
	sb.set_content_margin_all(20)
	sb.anti_aliasing = false
	return sb


static func label(text: String, size: int, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	font(l, size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


static func button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	font(b, 26)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := panel()
		sb.set_content_margin_all(10)
		if state == "hover" or state == "focus":
			sb.bg_color = Color(0.25, 0.16, 0.08, 0.95)
		elif state == "pressed":
			# Toggle buttons (language) must show which one is on.
			sb.bg_color = Color("#7a4a16")
			sb.border_color = Color("#f2c48c")
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("pressed"))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	return b
