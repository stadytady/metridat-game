class_name GoalsPanel
extends CanvasLayer
## Tab opens the way-book: what is left to do in the city (quests), what has
## already been earned (achievements), the bag: the things in it and the
## deeds done with them (Goods), and the map of the places reached (MapView).
## Four pages, one card, keys in the footer.

const CARD := Vector2(1450, 930)
const PAGES := 4
const Icon := preload("res://scripts/ui/goods_icon.gd")
const GOLD := Color("#ebc487")
const BRONZE := Color("#967547")
const INK := Color("#101e24")

var _purse: PurseBadge
var _mouse_mode: Input.MouseMode

var _card: PanelContainer
var _title: Label
var _body: VBoxContainer
var _scroll: ScrollContainer
var _hints: Label
var _tab_buttons: Array[Button] = []
var _page := 0


func _ready() -> void:
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_card = PanelContainer.new()
	var frame := UiStyle.panel()
	frame.bg_color = INK
	frame.border_color = GOLD
	frame.set_content_margin_all(32)
	_card.add_theme_stylebox_override("panel", frame)
	_card.draw.connect(_frame)
	get_viewport().size_changed.connect(_center)
	_card.custom_minimum_size = CARD
	_card.position = UiStyle.centred(self, CARD)
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_card.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 150
	head.add_child(spacer)
	_title = UiStyle.label(tr("UI_GOALS_TITLE"), 42, GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_title.resized.connect(_card.queue_redraw)
	_purse = PurseBadge.new()
	_purse.custom_minimum_size.x = 150
	head.add_child(_purse)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	col.add_child(tabs)
	for i in PAGES:
		var b := UiStyle.button("")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var active := state.contains("pressed")
			var style := StyleBoxFlat.new()
			style.bg_color = Color("#654628") if active else (Color("#29434a") if state == "hover" else Color("#192e35"))
			style.border_color = GOLD if active else Color("#385158")
			style.border_width_bottom = 3
			style.set_content_margin_all(10)
			b.add_theme_stylebox_override(state, style)
			if state != "normal":
				b.add_theme_color_override("font_" + state + "_color", GOLD if active else UiStyle.TEXT)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_set_page.bind(i))
		tabs.add_child(b)
		_tab_buttons.append(b)
	col.add_child(_rule())
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 12)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)
	col.add_child(_rule())
	_hints = UiStyle.label("", 18, UiStyle.MUTED)
	Keys.bind(_hints, "UI_GOALS_KEYS")
	_hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_hints)
	_refresh()


func _frame() -> void:
	var box := Rect2(Vector2.ZERO, _card.size).grow(-12)
	_card.draw_rect(box, BRONZE, false, 2)
	for i in 4:
		var corner := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
		_card.draw_set_transform(corner[i], i * PI / 2)
		_card.draw_polyline([Vector2(0,42), Vector2(18,42), Vector2(18,18), Vector2(9,18),
				Vector2(9,27), Vector2(0,27), Vector2.ZERO, Vector2(42,0), Vector2(42,9), Vector2(18,9)], GOLD, 3)
	_card.draw_set_transform(Vector2.ZERO)
	for side: int in [-1, 1]:
		var origin := Vector2(_card.size.x / 2, 32 + _title.size.y / 2)
		var d := Vector2(side, 0)
		_card.draw_line(origin + d * 185, origin + d * 450, BRONZE, 2)
		for j in 3:
			var p := origin + d * (150 + j * 14)
			var h := Vector2(0, 8 - 2 * j)
			_card.draw_colored_polygon([p - d * 6, p - h, p + d * 6, p + h], GOLD)


func _rule() -> Control:
	var line := ColorRect.new()
	line.color = Color(0.55, 0.4, 0.2, 0.8)
	line.custom_minimum_size = Vector2(0, 2)
	return line


func open() -> void:
	if Game.expedition:
		return
	_refresh()
	# the window may have changed since it was built (16:10, 21:9, a resize)
	_card.position = UiStyle.centred(self, CARD)
	if not visible:
		_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	Game.ui_blocking = true


func close() -> void:
	if not visible:
		return
	Input.mouse_mode = _mouse_mode
	visible = false
	Game.ui_blocking = false
	Game.mark_ui_closed()


func is_open() -> bool:
	return visible


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"goals"):
		if visible:
			close()
		elif not Game.ui_blocking and not get_tree().paused:
			open()
		get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	if event.is_action_pressed(&"move_left"):
		_set_page(_page - 1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"move_right"):
		_set_page(_page + 1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"move_forward", true) or event.is_action_pressed(&"move_back", true):
		_scroll.scroll_vertical += 100 if event.is_action_pressed(&"move_back", true) else -100
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"back"):
		close()
		get_viewport().set_input_as_handled()


func _set_page(i: int) -> void:
	_page = clampi(i, 0, PAGES - 1)
	_refresh()


func _refresh() -> void:
	_purse.refresh()
	_scroll.scroll_vertical = 0
	_tab_buttons[0].text = tr("UI_GOALS_TAB_QUESTS")
	_tab_buttons[1].text = tr("UI_GOALS_TAB_ACH")
	_tab_buttons[2].text = tr("UI_GOALS_TAB_BAG")
	_tab_buttons[3].text = tr("UI_GOALS_TAB_MAP")
	for i in _tab_buttons.size():
		# The open page is lit like a pressed key; the other stays plain.
		_tab_buttons[i].set_pressed_no_signal(i == _page)
		_tab_buttons[i].add_theme_color_override("font_color",
				UiStyle.BORDER if i == _page else UiStyle.MUTED)
	for row in _body.get_children():
		_body.remove_child(row)
		row.queue_free()
	Keys.bind(_hints, "UI_GOALS_KEYS")
	_title.text = tr("UI_GOALS_TITLE")
	if _page == 0:
		_quests()
	elif _page == 1:
		_achievements()
	elif _page == 2:
		_bag()
	else:
		_map()


## What the slice asks of the player, with a bar for each.
func _quests() -> void:
	_body.alignment = BoxContainer.ALIGNMENT_CENTER
	var voices := Achievements.voices()
	var heard := Achievements.heard()
	var lamps := Game.lamps.size()
	var lit := Game.lamps_lit()
	_quest_row("UI_QUEST_FINDS", Game.found_count(), Game.total())
	_quest_row("UI_QUEST_LAMPS", lit, lamps)
	_quest_row("UI_QUEST_TALKS", heard, voices)
	var done := Game.dreaming or Game.dreamed
	_quest_row("UI_QUEST_SLEEP", 1 if done else 0, 1)
	# errands, once someone has asked: half-way when the thing is found
	var taken := errands()
	if not taken.is_empty():
		_body.add_child(UiStyle.label(tr("UI_GOALS_ERRANDS"), 20, UiStyle.MUTED))
		for id: String in taken:
			var s := Game.quest_state(id)
			_quest_row(String(Quests.LIST[id]["title"]), s - Quests.TAKEN, Quests.DONE - Quests.TAKEN)
	var note := UiStyle.label(tr("UI_QUEST_NOTE"), 18, UiStyle.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = CARD.x - 90.0  # a wrapping label with no width asks a word per line
	_body.add_child(note)


## The errands the player has been asked to run, in the order they are listed.
static func errands() -> Array[String]:
	var out: Array[String] = []
	for id: String in Quests.LIST:
		if Game.quest_state(id) != Quests.NONE:
			out.append(id)
	return out


func _quest_row(key: String, done: int, total: int) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	var head := HBoxContainer.new()
	var name := UiStyle.label(tr(key), 22, UiStyle.TEXT)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name)
	head.add_child(UiStyle.label(progress_text(done, total), 20,
			UiStyle.BORDER if done >= total else UiStyle.MUTED))
	row.add_child(head)
	row.add_child(_bar(done, total))
	_body.add_child(row)


## How full the bar is, clamped: a quest cannot be more than done.
static func bar_fraction(done: int, total: int) -> float:
	if total <= 0:
		return 1.0
	return clampf(float(done) / float(total), 0.0, 1.0)


static func progress_text(done: int, total: int) -> String:
	return "%d / %d" % [mini(done, total), total]


func _bar(done: int, total: int) -> Control:
	var bar := Panel.new()
	bar.custom_minimum_size = Vector2(0, 12)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.09, 0.06, 0.9)
	sb.border_color = Color(0.55, 0.4, 0.2, 1.0)
	sb.set_border_width_all(1)
	sb.anti_aliasing = false
	bar.add_theme_stylebox_override("panel", sb)
	var frac := bar_fraction(done, total)
	if frac > 0.0:
		var fill := ColorRect.new()
		fill.color = UiStyle.BORDER if frac < 1.0 else Color("#e8c98a")
		fill.anchor_left = 0.0
		fill.anchor_top = 0.0
		fill.anchor_right = frac
		fill.anchor_bottom = 1.0
		fill.offset_left = 1.0
		fill.offset_top = 1.0
		fill.offset_right = -1.0
		fill.offset_bottom = -1.0
		bar.add_child(fill)
	return bar


## What has been earned: a cup, the name, and how it is earned.
func _achievements() -> void:
	_body.alignment = BoxContainer.ALIGNMENT_BEGIN
	for id: String in Achievements.LIST:
		_body.add_child(_achievement_row(id))
	var done := UiStyle.label("%s %d / %d" % [tr("UI_GOALS_EARNED"), Achievements.count(),
			Achievements.LIST.size()], 18, UiStyle.MUTED)
	_body.add_child(done)


func _achievement_row(id: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var icon := TextureRect.new()
	icon.texture = AchievementPopup.icon_texture()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(34, 34)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var got := Achievements.is_unlocked(id)
	icon.modulate = Color.WHITE if got else Color(0.45, 0.42, 0.38, 0.7)
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var entry: Array = Achievements.LIST[id]
	col.add_child(UiStyle.label(tr(entry[0]), 22, UiStyle.BORDER if got else UiStyle.TEXT))
	col.add_child(UiStyle.label(tr(entry[1]), 17, UiStyle.MUTED))
	row.add_child(UiStyle.label("✓" if got else "—", 24,
			UiStyle.BORDER if got else Color(0.45, 0.42, 0.38, 0.8)))
	return row


func _bag() -> void:
	_body.alignment = BoxContainer.ALIGNMENT_CENTER
	var count := bag_lines(Game.bag).size()
	if count == 0:
		var sack := Icon.new("")
		sack.custom_minimum_size.y = 210
		_body.add_child(sack)
		var empty := UiStyle.label(tr("UI_BAG_EMPTY"), 26, GOLD)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_body.add_child(empty)
	else:
		var grid := GridContainer.new()
		grid.columns = 4 if count > 6 else mini(3, count)
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 12)
		_body.add_child(grid)
		for id: String in Goods.LIST:
			var amount := int(Game.bag.get(id, 0))
			if amount > 0:
				grid.add_child(_tile(id, amount, count))
	var done := deed_keys(Game.deeds)
	if done.is_empty():
		return
	_body.add_child(_rule())
	_body.add_child(UiStyle.label(tr("UI_BAG_DEEDS"), 23, GOLD))
	var deeds := GridContainer.new()
	deeds.columns = 2 if done.size() > 1 else 1
	_body.add_child(deeds)
	for key: String in done:
		var label := UiStyle.label("✓  " + tr(key), 21, Color("#abd2be"))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		deeds.add_child(label)


func _tile(id: String, amount: int, count: int) -> Control:
	var tile := PanelContainer.new()
	tile.name = id
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := UiStyle.panel()
	style.bg_color = Color("#1b333a")
	style.border_color = BRONZE
	style.set_content_margin_all(10)
	tile.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	tile.add_child(col)
	var icon := Icon.new(id)
	icon.custom_minimum_size.y = 238 if count <= 3 else (133 if count <= 6 else 82)
	col.add_child(icon)
	var name_label := UiStyle.label(tr(Goods.name_key(id)), 26 if count <= 3 else 20)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(name_label)
	var number := UiStyle.label("× %d" % amount, 22, GOLD)
	number.size_flags_horizontal = Control.SIZE_SHRINK_END
	number.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tile.add_child(number)
	return tile


func _map() -> void:
	var m := MapView.new()
	m.name = "Map"
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(m)
	var note := UiStyle.label(tr("UI_MAP_NOTE"), 20, UiStyle.TEXT)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(note)


## The bag as [name key, count] rows, in the catalogue's order.
static func bag_lines(bag: Dictionary) -> Array:
	var out := []
	for id: String in Goods.LIST:
		if int(bag.get(id, 0)) > 0:
			out.append([Goods.name_key(id), int(bag[id])])
	return out


## The deeds done, as their keys (DEED_<ID>), in the catalogue's order.
static func deed_keys(deeds: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: String in Goods.DEEDS:
		if deeds.get(id, false):
			out.append("DEED_" + id.to_upper())
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _body:
		_refresh()


## Keep the card in the middle of the screen whatever its height turned out to be.
func _center() -> void:
	var view := get_viewport().get_visible_rect().size
	_card.position = Vector2((view.x - _card.size.x) / 2.0, (view.y - _card.size.y) / 2.0)
