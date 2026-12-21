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
var _fx: Control = null
var _pause_layer: Control = null
var _celebration: Control = null
var _in_level := false


func _ready() -> void:
	_progress.load("user://progress.cfg")
	_show_map()


## أي لمسة جديدة تقطع النطق السابق، وزر الرجوع يفتح الإيقاف بدل الخروج المفاجئ
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		Ui.stop_speech()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		Ui.stop_speech()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			_on_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back()


func _on_back() -> void:
	if _celebration != null and is_instance_valid(_celebration):
		_celebration.queue_free()
		_celebration = null
		_show_map()
		return
	if _pause_layer != null and is_instance_valid(_pause_layer):
		_close_pause()
		return
	if _in_level:
		_show_pause()
		return
	get_tree().quit()


# ============ التقدّم ============

func _stars_for(world_id: int, level_no: int) -> int:
	return int(_progress.get_value("stars", "w%d_l%d" % [world_id, level_no], 0))


func _save_stars(world_id: int, level_no: int, stars: int) -> void:
	var key := "w%d_l%d" % [world_id, level_no]
	if stars > int(_progress.get_value("stars", key, 0)):
		_progress.set_value("stars", key, stars)
		_progress.save("user://progress.cfg")


## يحفظ موضع اللعبة داخل المستوى حتى تُكمل من حيث توقفت
func _save_resume(index: int) -> void:
	_progress.set_value("resume", "w%d_l%d" % [_world, _level + 1], index)
	_progress.set_value("resume", "last", "w%d_l%d" % [_world, _level + 1])
	_progress.save("user://progress.cfg")


func _resume_index(world_id: int, level_no: int) -> int:
	return int(_progress.get_value("resume", "w%d_l%d" % [world_id, level_no], 0))


## أول مستوى لم يكتمل بعد — هدف زر «أكمل من هنا»
func _current_level_index(count: int) -> int:
	for i in count:
		if _stars_for(_world, i + 1) == 0:
			return i
	return -1


# ============ الشاشات ============

func _set_screen(node: Control) -> void:
	if _screen != null:
		remove_child(_screen)
		_screen.queue_free()
	_screen = node
	add_child(node)
	Ui.spring_buttons(node)


func _show_map() -> void:
	_in_level = false
	_close_pause()
	if _celebration != null and is_instance_valid(_celebration):
		_celebration.queue_free()
	_celebration = null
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
	var elements := Content.elements_for(_world)
	var done_count := 0
	for i in elements.size():
		if _stars_for(_world, i + 1) > 0:
			done_count += 1

	# اسم العالم + شريط تقدّم واضح (4 / 10)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	head.add_child(Ui.label(str(world["title"]), 24, world_color))
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(bar)
	var bar_bg := Panel.new()
	bar_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_bg.add_theme_stylebox_override("panel", Ui.flat(Color("EFE8DE"), 5))
	bar.add_child(bar_bg)
	var bar_fill := Panel.new()
	bar_fill.add_theme_stylebox_override("panel", Ui.flat(world_color, 5))
	bar.add_child(bar_fill)
	var ratio := float(done_count) / maxf(1.0, float(elements.size()))
	bar.resized.connect(func() -> void:
		bar_fill.size = Vector2(bar.size.x * ratio, bar.size.y)
	)
	head.add_child(Ui.label("%d / %d" % [done_count, elements.size()], 16, Ui.INK_SOFT))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	col.add_child(scroll)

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
		var done := _stars_for(_world, i + 1) > 0
		var unlocked := i == 0 or _stars_for(_world, i) > 0
		var playable := unlocked and not done
		var b := _map_node(el, unlocked, world_color, done)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map.add_child(b)
		var row: HBoxContainer = null
		if unlocked:
			row = HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 2)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if done:
				row.add_child(DrawnIcon.new("check", Ui.MINT, 18.0))
			else:
				row.add_child(DrawnIcon.new("star", Color("E5DED4"), 15.0))
			map.add_child(row)
		nodes.append({"button": b, "stars": row, "unlocked": playable, "index": i})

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

	# زر سفلي مثبّت: يكمل المستوى الحالي من حيث توقفت
	var current := _current_level_index(elements.size())
	if current >= 0:
		var resume := Ui.button("أكمل من هنا", world_color, Color.WHITE, 22)
		resume.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		resume.offset_left = -105
		resume.offset_right = 105
		resume.offset_top = -66
		resume.offset_bottom = -16
		root.add_child(resume)
		resume.pressed.connect(func() -> void: _start_level(current))

	_set_screen(root)


func _background() -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Ui.CREAM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


func _map_node(element: Dictionary, unlocked: bool, world_color: Color, done: bool = false) -> Button:
	var r := int(NODE_SIZE * 0.5)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(NODE_SIZE, NODE_SIZE)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if done:
		for key in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(key, Ui.flat(Color("F6FBF6"), r, 3, Ui.MINT))
		b.disabled = true
	elif unlocked:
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
		var ev := Ui.element_view(element, NODE_SIZE * 0.62)
		if done:
			ev.modulate = Color(1, 1, 1, 0.45)
		center.add_child(ev)
	else:
		center.add_child(DrawnIcon.new("lock", Color("B3ABA0"), NODE_SIZE * 0.38))
	return b


# ============ المستوى ============

func _start_level(index: int) -> void:
	_level = index
	_mistakes = 0
	_element = Content.elements_for(_world)[index]
	var saved := 0
	if _stars_for(_world, index + 1) == 0:
		saved = _resume_index(_world, index + 1)
	_game_index = clampi(saved, 0, GAME_SEQUENCE.size() - 1)
	_in_level = true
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

	var back := Ui.button("", Color.WHITE, Ui.INK_SOFT, 22)
	back.custom_minimum_size = Vector2(44, 44)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 22))
	back.add_theme_stylebox_override("hover", Ui.flat(Color("F5EFE6"), 22))
	back.add_theme_stylebox_override("pressed", Ui.flat(Color("EFE8DE"), 22))
	top.add_child(back)
	var pause_center := CenterContainer.new()
	pause_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(pause_center)
	pause_center.add_child(DrawnIcon.new("pause", Ui.INK_SOFT, 16.0))
	back.pressed.connect(_show_pause)

	_segments = HBoxContainer.new()
	_segments.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_segments.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_segments.add_theme_constant_override("separation", 4)
	_segments.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_segments)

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
	var game := Games.make(game_id, _world, _element, _on_game_done, _on_mistake, _fx)
	game.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_area.add_child(game)
	Ui.spring_buttons(game)
	Ui.pop_in.call_deferred(game, 0.3, 0.7)
	_refresh_top()


func _on_game_done() -> void:
	Ui.hum(25)
	_game_index += 1
	if _game_index < GAME_SEQUENCE.size():
		_save_resume(_game_index)
	_praise_word()
	_build_game()


## كلمة تشجيع قصيرة تعبر الشاشة بين الألعاب
func _praise_word() -> void:
	if _fx == null or not is_instance_valid(_fx) or not _fx.is_inside_tree():
		return
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(holder)
	var l := Ui.label(Ui.praise(), 34, Content.world_color(Content.world_of(_world)))
	holder.add_child(l)
	Ui.pop_in.call_deferred(l, 0.3, 0.55)
	var tw := l.create_tween()
	tw.tween_interval(0.75)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(holder.queue_free)


func _on_mistake() -> void:
	_mistakes += 1
	Ui.hum(20)


# ============ الاحتفال ============

func _finish_level() -> void:
	_save_stars(_world, _level + 1, 1)
	_progress.erase_section_key("resume", "w%d_l%d" % [_world, _level + 1])
	_progress.save("user://progress.cfg")
	Ui.sfx(self, "fanfare")
	Ui.say(Ui.praise())
	_show_celebration()


func _show_celebration() -> void:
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

	var ev := Ui.element_view(_element, 120)
	Ui.speakable(ev, _element["label"])
	col.add_child(ev)
	col.add_child(Ui.label("أحسنتِ!", 42, world_color))
	col.add_child(DrawnIcon.new("star", Ui.SUN, 64.0))

	var more := Ui.button("متابعة", world_color, Color.WHITE, 26)
	more.custom_minimum_size = Vector2(190, 54)
	more.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(more)
	more.pressed.connect(func() -> void:
		overlay.queue_free()
		_celebration = null
		_show_map()
	)
	add_child(overlay)
	_celebration = overlay
	Ui.spring_buttons(overlay)
	Ui.pop_in.call_deferred(center, 0.4, 0.66)


# ============ الإيقاف ============

## شاشة الإيقاف: متابعة أو خروج — تفتح بزر الإيقاف وزر الرجوع في أندرويد
func _show_pause() -> void:
	if _pause_layer != null and is_instance_valid(_pause_layer):
		return
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.24, 0.22, 0.2, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Ui.flat(Color.WHITE, 28))
	center.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	card.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)
	col.add_child(Ui.element_view(_element, 84))
	col.add_child(Ui.label("استراحة صغيرة", 24))
	var resume := Ui.button("متابعة", Ui.MINT, Color.WHITE, 24)
	resume.custom_minimum_size = Vector2(190, 50)
	col.add_child(resume)
	var exit := Ui.button("خروج", Color("EFE8DE"), Ui.INK_SOFT, 22)
	exit.custom_minimum_size = Vector2(190, 46)
	col.add_child(exit)
	resume.pressed.connect(_close_pause)
	exit.pressed.connect(func() -> void:
		_close_pause()
		_show_map()
	)
	add_child(overlay)
	_pause_layer = overlay
	Ui.spring_buttons(overlay)
	Ui.pop_in.call_deferred(card, 0.3, 0.8)


func _close_pause() -> void:
	if _pause_layer != null and is_instance_valid(_pause_layer):
		_pause_layer.queue_free()
	_pause_layer = null
