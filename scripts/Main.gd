extends Control

## الواجهة الكاملة: خريطة متعرّجة للمستويات، شاشة المستوى، والاحتفال.
## القياسات بوحدات ≈ dp (الشاشة 360×640).

const GAME_SEQUENCE := ["choose", "drag", "complete", "balloons", "bubbles", "memory", "count"]
const GAME_TITLES := {
	"choose": "اختر الصحيح",
	"drag": "وضعها في مكانها",
	"complete": "أين اختفى؟",
	"balloons": "البالونات",
	"bubbles": "فقاعات الصابون",
	"memory": "ذاكرة البطاقات",
	"count": "عدّ واختر العدد",
}
const PROMPTS := {}
const MAP_OFFSETS := [0.0, 56.0, 80.0, 56.0, 0.0, -56.0, -80.0, -56.0]
const NODE_SIZE := 90.0
const NODE_STEP := 122.0
const MAP_TOP := 30.0
const MAP_BOTTOM := 80.0


class PathLine extends Control:
	var points: Array = []
	var line_color := Color("E6DCCF")

	func _draw() -> void:
		for i in range(points.size() - 1):
			draw_line(points[i], points[i + 1], line_color, 12.0, true)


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
var _fx: Control = null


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
	Ui.spring_buttons(node)


func _show_map() -> void:
	Ui.bubble_host = null
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_background())

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 0)
	root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	margin.add_child(col)

	col.add_child(Ui.label("ألعابي التعليمية", 34))
	var world := Content.world_of(_world)
	var world_color := Content.world_color(world)
	col.add_child(Ui.label(str(world["title"]), 24, world_color))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	col.add_child(scroll)

	var elements := Content.elements_for(_world)
	var height := MAP_TOP + elements.size() * NODE_STEP + MAP_BOTTOM

	var map := Control.new()
	map.custom_minimum_size = Vector2(0, height)
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(map)

	# ديكور حيّ خلف العناصر: شمس وغيوم وشجرة وزهور قابلة للمس
	var scenery := Scenery.new()
	scenery.set_anchors_preset(Control.PRESET_FULL_RECT)
	scenery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(scenery)

	var path := PathLine.new()
	path.set_anchors_preset(Control.PRESET_FULL_RECT)
	path.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(path)

	var nodes: Array = []
	for i in elements.size():
		var el: Dictionary = elements[i]
		var unlocked := i == 0 or _stars_for(_world, i) > 0
		var stars := _stars_for(_world, i + 1)
		var b := _map_node(el, unlocked, world_color)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map.add_child(b)
		var row: HBoxContainer = null
		if unlocked:
			row = HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 2)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for k in 3:
				row.add_child(DrawnIcon.new("star", Ui.SUN if k < stars else Color("E5DED4"), 15.0))
			map.add_child(row)
		nodes.append({"button": b, "stars": row, "unlocked": unlocked, "index": i})

	var layout := func() -> void:
		var w := map.size.x
		if w <= 0.0:
			w = 332.0
		var cx := w * 0.5
		var pts: Array = []
		for i in nodes.size():
			var node: Dictionary = nodes[i]
			var off: float = MAP_OFFSETS[i % MAP_OFFSETS.size()]
			var px: float = cx + off - NODE_SIZE * 0.5
			var py: float = MAP_TOP + i * NODE_STEP
			var b: Button = node["button"]
			b.position = Vector2(px, py)
			b.size = Vector2(NODE_SIZE, NODE_SIZE)
			var row = node["stars"]
			if row != null:
				row.position = Vector2(px, py + NODE_SIZE + 2.0)
				row.size = Vector2(NODE_SIZE, 18.0)
			pts.append(Vector2(cx + off, py + NODE_SIZE * 0.5))
		path.points = pts
		path.queue_redraw()
	map.resized.connect(layout)
	layout.call_deferred()

	# النقر يبدأ المستوى، والسحب يمرّر الخريطة حتى لو بدأ فوق عنصر
	var press_node := [-1]
	var moved := [0.0]
	var node_at := func(pos: Vector2) -> int:
		for item in nodes:
			var nb: Button = item["button"]
			if Rect2(nb.position, nb.size).has_point(pos):
				return int(item["index"])
		return -1
	map.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch:
			var t := ev as InputEventScreenTouch
			if t.pressed:
				press_node[0] = node_at.call(t.position)
				moved[0] = 0.0
				if press_node[0] >= 0:
					var nb: Button = nodes[press_node[0]]["button"]
					Ui.spring(nb)
				else:
					scenery.react(scenery.hit_test(t.position))
			else:
				var released_on: int = node_at.call(t.position)
				if moved[0] < 12.0 and press_node[0] >= 0 and released_on == press_node[0]:
					if bool(nodes[press_node[0]]["unlocked"]):
						_start_level(press_node[0])
				press_node[0] = -1
		elif ev is InputEventScreenDrag:
			moved[0] += (ev as InputEventScreenDrag).relative.length()
	)

	_set_screen(root)


func _background() -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Ui.CREAM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


func _map_node(element: Dictionary, unlocked: bool, world_color: Color) -> Button:
	var r := int(NODE_SIZE * 0.5)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(NODE_SIZE, NODE_SIZE)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if unlocked:
		b.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, r, 4, world_color))
		b.add_theme_stylebox_override("hover", Ui.flat(Color("FFFBF4"), r, 4, world_color))
		b.add_theme_stylebox_override("pressed", Ui.flat(Color("F5EEE4"), r, 4, world_color))
	else:
		var dim := Ui.flat(Color("F0EAE1"), r, 2, Color("DDD5CA"))
		for key in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(key, dim)
		b.disabled = true

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(center)
	if unlocked:
		center.add_child(Ui.element_view(element, NODE_SIZE * 0.62))
	else:
		center.add_child(DrawnIcon.new("lock", Color("B3ABA0"), NODE_SIZE * 0.38))
	return b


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
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)

	var back := Ui.button("→", Color.WHITE, Ui.INK_SOFT, 22)
	back.custom_minimum_size = Vector2(44, 44)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 22))
	back.add_theme_stylebox_override("hover", Ui.flat(Color("F5EFE6"), 22))
	back.add_theme_stylebox_override("pressed", Ui.flat(Color("EFE8DE"), 22))
	top.add_child(back)
	back.pressed.connect(_show_map)

	_segments = HBoxContainer.new()
	_segments.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_segments.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_segments.add_theme_constant_override("separation", 4)
	_segments.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_segments)

	_hearts = HBoxContainer.new()
	_hearts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hearts.add_theme_constant_override("separation", 2)
	_hearts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_hearts)

	_title_label = Ui.label("", 22, Ui.INK_SOFT)
	col.add_child(_title_label)

	_game_area = Control.new()
	_game_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_game_area)

	# طبقة المؤثرات فوق كل شيء (قصاصات الاحتفال) ولا تعترض اللمس
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fx)
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)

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
		seg.custom_minimum_size = Vector2(0, 8)
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col := Ui.LINE
		if i < _game_index:
			col = world_color
		elif i == _game_index:
			col = world_color.lightened(0.35)
		seg.add_theme_stylebox_override("panel", Ui.flat(col, 4))
		_segments.add_child(seg)
	for c in _hearts.get_children():
		_hearts.remove_child(c)
		c.queue_free()
	var left := maxi(0, 3 - _mistakes)
	for i in 3:
		_hearts.add_child(DrawnIcon.new("heart", Ui.CORAL if i < left else Color("E3DDD4"), 18.0))


func _build_game() -> void:
	for c in _game_area.get_children():
		_game_area.remove_child(c)
		c.queue_free()
	if _game_index >= GAME_SEQUENCE.size():
		_finish_level()
		return
	var game_id: String = GAME_SEQUENCE[_game_index]
	_title_label.text = GAME_TITLES[game_id]
	if _fx != null and not is_instance_valid(_fx):
		_fx = null
	Ui.bubble_host = _fx
	var game := Games.make(game_id, _world, _element, _on_game_done, _on_mistake, _fx)
	game.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_area.add_child(game)
	Ui.spring_buttons(game)
	Ui.pop_in.call_deferred(game, 0.3, 0.7)
	_refresh_top()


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
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	center.add_child(col)

	col.add_child(Ui.element_view(_element, 120))
	col.add_child(Ui.label("أحسنتِ!", 42, world_color))
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 8)
	star_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 3:
		star_row.add_child(DrawnIcon.new("star", Ui.SUN if i < stars else Color("E5DED4"), 44.0))
	col.add_child(star_row)

	var more := Ui.button("متابعة", world_color, Color.WHITE, 26)
	more.custom_minimum_size = Vector2(190, 54)
	more.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(more)
	more.pressed.connect(func() -> void:
		overlay.queue_free()
		_show_map()
	)
	add_child(overlay)
	Ui.spring_buttons(overlay)
	Ui.pop_in.call_deferred(center, 0.4, 0.66)
