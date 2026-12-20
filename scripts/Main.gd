extends Control

## الواجهة الكاملة: خريطة المستويات، شاشة المستوى، والاحتفال.

const GAME_SEQUENCE := ["choose", "drag", "complete", "balloons", "bubbles", "memory", "count"]
const GAME_TITLES := {
	"choose": "اختر الصحيح 🎯",
	"drag": "وضعها في مكانها 🖐️",
	"complete": "أين اختفى؟ 🔍",
	"balloons": "البالونات 🎈",
	"bubbles": "فقاعات الصابون 🫧",
	"memory": "ذاكرة البطاقات 🃏",
	"count": "عدّ واختر العدد 🔢",
}
const PROMPTS := {
	"choose": "أين %s؟",
	"drag": "اسحبي %s إلى الصندوق",
	"complete": "أين اختفى؟",
	"balloons": "انقري بالونات %s",
	"bubbles": "انقري فقاعات %s",
	"memory": "ابحثي عن الأزواج",
	"count": "كم عددها؟",
}
const OFFSETS := [0, 70, 100, 70, 0, -70, -100, -70, 0, 70]

var _progress := ConfigFile.new()
var _screen: Control = null

var _world := 1
var _level := 0
var _element: Dictionary = {}
var _mistakes := 0
var _game_index := 0
var _game_area: Control = null
var _title_label: Label = null
var _segments: HBoxContainer = null
var _hearts: HBoxContainer = null


func _ready() -> void:
	_progress.load("user://progress.cfg")
	_show_map()


# ============ التقدّم ============

func _stars_for(world_id: int, level_no: int) -> int:
	return int(_progress.get_value("stars", "w%d_l%d" % [world_id, level_no], 0))


func _save_stars(world_id: int, level_no: int, stars: int) -> void:
	var key := "w%d_l%d" % [world_id, level_no]
	if stars > int(_progress.get_value("stars", key, 0)):
		_progress.set_value("stars", key, stars)
	_progress.save("user://progress.cfg")


# ============ الشاشات ============

func _set_screen(node: Control) -> void:
	if _screen != null:
		remove_child(_screen)
		_screen.queue_free()
	_screen = node
	add_child(node)


func _show_map() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_background())

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 16)
	root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)

	col.add_child(Ui.label("ألعابي التعليمية", 62))
	var world := Content.world_of(_world)
	col.add_child(Ui.label("%s %s" % [world["emoji"], world["title"]], 44, Content.world_color(world)))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 16)
	scroll.add_child(list)

	var elements := Content.elements_for(_world)
	for i in elements.size():
		list.add_child(_level_row(elements[i], i))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	list.add_child(spacer)

	_set_screen(root)


func _background() -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Ui.CREAM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


func _level_row(element: Dictionary, index: int) -> Control:
	var unlocked := index == 0 or _stars_for(_world, index) > 0
	var row := HBoxContainer.new()
	var left := Control.new()
	left.custom_minimum_size = Vector2(maxf(10.0, 110.0 + OFFSETS[index % OFFSETS.size()]), 0)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 132)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", Ui.flat(Color.WHITE, 34))
	row.add_child(card)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 12)
	card.add_child(pad)

	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 18)
	pad.add_child(h)

	var swatch := Ui.element_view(element, 96)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(swatch)

	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(info)

	var name_label := Ui.label(element["label"], 44)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(name_label)

	var stars := _stars_for(_world, index + 1)
	var status := ""
	if not unlocked:
		status = "🔒"
	elif stars > 0:
		status = "⭐".repeat(stars)
	else:
		status = "▶️"
	var status_label := Ui.label(status, 30, Ui.SUN)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(status_label)

	var right := Control.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size = Vector2(30, 0)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right)

	if unlocked:
		card.gui_input.connect(func(ev: InputEvent) -> void:
			var tev := ev as InputEventScreenTouch
			if tev != null and tev.pressed:
				_start_level(index)
		)
	else:
		card.modulate = Color(1, 1, 1, 0.55)
	return row


# ============ المستوى ============

func _start_level(index: int) -> void:
	_level = index
	_mistakes = 0
	_game_index = 0
	_element = Content.elements_for(_world)[index]
	_build_level_screen()
	_build_game()


func _build_level_screen() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_background())

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	col.add_child(top)

	var back := Ui.button("→", Color.WHITE, Ui.INK_SOFT, 40)
	back.custom_minimum_size = Vector2(74, 74)
	back.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 37))
	back.add_theme_stylebox_override("hover", Ui.flat(Color("F5EFE6"), 37))
	back.add_theme_stylebox_override("pressed", Ui.flat(Color("EFE8DE"), 37))
	top.add_child(back)
	back.pressed.connect(_show_map)

	_segments = HBoxContainer.new()
	_segments.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_segments.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_segments.add_theme_constant_override("separation", 6)
	top.add_child(_segments)

	_hearts = HBoxContainer.new()
	_hearts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_hearts)

	_title_label = Ui.label("", 38, Ui.INK_SOFT)
	col.add_child(_title_label)

	_game_area = Control.new()
	_game_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_game_area)

	_refresh_top()
	_set_screen(root)


func _refresh_top() -> void:
	if _segments == null:
		return
	for c in _segments.get_children():
		_segments.remove_child(c)
		c.queue_free()
	var world_color := Content.world_color(Content.world_of(_world))
	for i in GAME_SEQUENCE.size():
		var seg := Panel.new()
		seg.custom_minimum_size = Vector2(0, 16)
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col := Ui.LINE
		if i < _game_index:
			col = world_color
		elif i == _game_index:
			col = world_color.lightened(0.35)
		seg.add_theme_stylebox_override("panel", Ui.flat(col, 8))
		_segments.add_child(seg)
	for c in _hearts.get_children():
		_hearts.remove_child(c)
		c.queue_free()
	var left := maxi(0, 3 - _mistakes)
	for i in 3:
		var heart := Ui.label("❤️" if i < left else "🤍", 30)
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hearts.add_child(heart)


func _build_game() -> void:
	for c in _game_area.get_children():
		_game_area.remove_child(c)
		c.queue_free()
	if _game_index >= GAME_SEQUENCE.size():
		_finish_level()
		return
	var game_id: String = GAME_SEQUENCE[_game_index]
	_title_label.text = GAME_TITLES[game_id]
	var game := Games.make(game_id, _world, _element, _on_game_done, _on_mistake)
	game.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_area.add_child(game)
	Ui.say(_prompt(game_id))
	_refresh_top()


func _prompt(game_id: String) -> String:
	var t: String = PROMPTS[game_id]
	if t.contains("%s"):
		return t % _element["label"]
	return t


func _on_game_done() -> void:
	_game_index += 1
	_build_game()


func _on_mistake() -> void:
	_mistakes += 1
	_refresh_top()


# ============ الاحتفال ============

func _finish_level() -> void:
	var stars := 3 if _mistakes == 0 else (2 if _mistakes <= 2 else 1)
	_save_stars(_world, _level + 1, stars)
	Ui.sfx(self, "fanfare")
	Ui.say("أحسنت يا بطلة")
	_show_celebration(stars)


func _show_celebration(stars: int) -> void:
	var world := Content.world_of(_world)
	var world_color := Content.world_color(world)
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(_background())

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 30)
	center.add_child(col)

	col.add_child(Ui.element_view(_element, 220))
	col.add_child(Ui.label("أحسنتِ!", 84, world_color))
	col.add_child(Ui.label(element_stars(stars), 72, Ui.SUN))

	var more := Ui.button("متابعة", world_color)
	more.custom_minimum_size = Vector2(380, 110)
	more.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(more)
	more.pressed.connect(func() -> void:
		overlay.queue_free()
		_show_map()
	)
	add_child(overlay)


func element_stars(stars: int) -> String:
	return "⭐".repeat(stars)
