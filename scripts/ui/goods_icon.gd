extends Control
## Painted in a 100-unit square so the small and large cards share one plate.

const INK := Color("#301e1a")
const CLAY := Color("#c66839")
const SHADE := Color("#81392a")
const GOLD := Color("#eaa34d")
const LIGHT := Color("#ffe4a2")
const GLAZE := Color("#192931")

var item: String


func _init(id: String) -> void:
	item = id
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _oval(x: float, y: float, w: float, h: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 24:
		points.append(Vector2(x, y) + Vector2.from_angle(i * TAU / 24) * Vector2(w, h))
	draw_colored_polygon(points, color)


func _shape(coords: Array, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(Vector2(coords[i], coords[i + 1]))
	draw_colored_polygon(points, color)


func _draw() -> void:
	var k := minf(size.x, size.y) / 100
	var origin := size / 2 - Vector2.ONE * 50 * k
	draw_set_transform(origin, 0, Vector2.ONE * k)
	_oval(50, 84, 34, 4, Color("#0c171a"))
	match item:
		"cup", "wine":
			_cup(item == "wine")
		"libation_cups":
			for p: Vector2 in [Vector2(4, 5), Vector2(32, 29)]:
				draw_set_transform(origin + p * k, 0, Vector2.ONE * k * 0.68)
				_cup(false)
		"bread":
			_loaf(50, 49, 39)
		"bread_basket":
			draw_arc(Vector2(50, 49), 31, PI, TAU, 16, GOLD, 5)
			_loaf(33, 42, 23)
			_loaf(66, 39, 23)
			_shape([9,46, 91,46, 78,82, 22,82], SHADE)
			for i in 5:
				draw_line(Vector2(10 + i * 3, 48 + i * 7), Vector2(90 - i * 3, 48 + i * 7), GOLD, 5)
		"amber":
			_oval(50, 50, 34, 34, SHADE)
			_oval(49, 47, 32, 32, Color("#d55a17"))
			_shape([18,48, 25,27, 47,15, 69,21, 81,41, 67,33, 44,31, 31,53], GOLD)
			_shape([26,63, 45,69, 64,59, 81,43, 74,65, 57,78, 40,76], Color("#ffc34d"))
			_oval(49, 45, 12, 14, GOLD)
			_oval(48, 43, 10, 11, SHADE)
			_oval(50, 45, 8, 8, GLAZE)
			_shape([26,37, 32,26, 47,21, 39,30], LIGHT)
			_oval(65, 63, 4, 3, LIGHT)
		"lamp":
			draw_arc(Vector2(23, 55), 13, 1, 5, 16, GOLD, 6)
			_shape([20,53, 78,42, 91,44, 66,73, 52,80, 31,77], CLAY)
			_oval(45, 54, 28, 14, GOLD)
			_oval(45, 52, 16, 8, SHADE)
			_oval(45, 51, 10, 5, INK)
			_shape([82,46, 73,36, 76,24, 84,9, 85,25, 91,34], GOLD)
			_shape([82,44, 78,35, 83,25, 86,36], LIGHT)
		"fish":
			_shape([65,51, 94,30, 88,52, 94,72], Color("#62988c"))
			_shape([29,39, 49,22, 61,42, 60,68, 40,77], GOLD)
			_shape([6,52, 21,38, 42,32, 76,51, 44,68, 20,63], Color("#98ccc0"))
			_shape([6,52, 21,38, 42,32, 76,51, 39,44], Color("#40757d"))
			_shape([6,52, 40,59, 68,54, 44,68, 20,63], LIGHT)
			_oval(23, 48, 4, 4, INK)
			for i in 3:
				draw_arc(Vector2(30 + i * 9, 50), 7, -1, 1, 6, GLAZE, 2)
		"oil", "wine_jar":
			var oil := item == "oil"
			for x: int in [34, 66]:
				draw_arc(Vector2(x, 40), 13, 0, TAU, 16, GOLD, 5)
			_shape([39,16, 61,16, 61,34, 77,47, 72,66, 59,86, 41,86, 28,66, 23,47, 39,34], GOLD if oil else CLAY)
			_shape([57,18, 61,18, 61,34, 77,47, 72,66, 59,86, 52,86, 65,47, 57,34], SHADE)
			draw_rect(Rect2(34, 13, 32, 6), LIGHT)
			draw_rect(Rect2(29, 49, 42, 13), GLAZE)
			_band(50, 55)
		"wool":
			_oval(50, 50, 35, 31, GOLD)
			for i in 7:
				draw_arc(Vector2(34 + i * 5, 50), 22, -1.6, 1.6, 14, LIGHT, 4)
			draw_line(Vector2(27, 29), Vector2(71, 72), CLAY, 8)
		"":
			_shape([29,13, 50,19, 72,13, 62,33, 83,61, 78,80, 50,87, 22,80, 17,61, 38,33], SHADE)
			_shape([29,13, 49,19, 42,32, 28,65, 32,77, 60,85, 22,80, 17,61, 38,33], CLAY)
			draw_line(Vector2(34,32), Vector2(66,32), GOLD, 5)
			draw_polyline([Vector2(46,32), Vector2(69,43), Vector2(74,61)], LIGHT, 3)
			_band(46, 64)


func _band(x: int, y: int) -> void:
	for i in range(x - 14, x + 15, 14):
		_shape([i-5,y, i,y-4, i+5,y, i,y+4], GOLD)


func _cup(wine: bool) -> void:
	_oval(50, 79, 21, 5, CLAY)
	_shape([44,54, 56,54, 54,71, 64,78, 36,78, 46,71], GOLD)
	for x: int in [17, 83]:
		draw_arc(Vector2(x, 38), 11, 0, TAU, 16, GOLD, 4)
	_shape([15,31, 85,31, 77,51, 63,62, 37,62, 23,51], CLAY)
	_shape([18,39, 82,39, 77,51, 23,51], GLAZE)
	_band(36, 45)
	_band(64, 45)
	_oval(50, 30, 35, 9, LIGHT)
	_oval(50, 30, 32, 7, INK)
	_oval(50, 32, 29, 4, Color("#ae3245") if wine else SHADE)


func _loaf(x: float, y: float, r: float) -> void:
	_oval(x, y + 6, r, r * 0.68, SHADE)
	_oval(x, y, r, r * 0.69, CLAY)
	_oval(x - 1, y - 3, r * 0.95, r * 0.63, GOLD)
	for i in range(-1, 2):
		var p := Vector2(x + i * r * 0.45, y - 4)
		draw_line(p + Vector2(-0.2, 0.33) * r, p + Vector2(0.2, -0.33) * r, LIGHT, 6)
		draw_line(p + Vector2(-0.14, 0.33) * r, p + Vector2(0.26, -0.33) * r, CLAY, 3)
