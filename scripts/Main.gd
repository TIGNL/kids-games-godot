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
const MAP_BOTTOM := 112.0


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
var _sequence: Array = []
var _map_scroll := 0
var _map_opened := false
var _session_start := 0
var _unlock_count := -1


func _ready() -> void:
	_progress.load("user://progress.cfg")
	Ui.speech_volume = int(_progress.get_value("settings", "speech", 90))
	Ui.sfx_volume = clampf(float(_progress.get_value("settings", "sfx", 100)) / 100.0, 0.0, 1.0)
	_unlock_count = int(_progress.get_value("debug", "unlock_count", -1))
	_session_start = Time.get_ticks_msec()
	_show_map()


## يضيف وقت هذه الجلسة إلى الإحصاءات حتى يراها الوالدان في الملخص
func _bank_time() -> void:
	var now := Time.get_ticks_msec()
	var secs := int((now - _session_start) / 1000)
	_session_start = now
	if secs <= 0:
		return
	var total := int(_progress.get_value("stats", "seconds", 0)) + secs
	_progress.set_value("stats", "seconds", total)
	_progress.save("user://progress.cfg")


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
			if _unlock_count >= 0 and i >= _unlock_count:
				return -1
			return i
	return -1


# ============ تخصيص الألعاب ============

func _game_order() -> Array:
	var out: Array = []
	for id in str(_progress.get_value("games", "order", "")).split(",", false):
		if id != "" and id in GAME_SEQUENCE and not out.has(id):
			out.append(id)
	for id in GAME_SEQUENCE:
		if not out.has(id):
			out.append(id)
	return out


func _disabled_games() -> Array:
	var out: Array = []
	for id in str(_progress.get_value("games", "off", "")).split(",", false):
		if id != "":
			out.append(id)
	return out


func _game_enabled(id: String) -> bool:
	return not _disabled_games().has(id)


func _game_sequence() -> Array:
	var out: Array = []
	for id in _game_order():
		if _game_enabled(id):
			out.append(id)
	if out.is_empty():
		out = GAME_SEQUENCE.duplicate()
	return out


# ============ الشاشات ============

func _set_screen(node: Control) -> void:
	if _screen != null:
		remove_child(_screen)
		_screen.queue_free()
	_screen = node
	node.modulate.a = 0.0
	add_child(node)
	Ui.spring_buttons(node)
	# انتقال هادئ بين الشاشات بدل القفز الفوري
	var tw := node.create_tween()
	tw.tween_property(node, "modulate:a", 1.0, 0.25)


func _show_map() -> void:
	_bank_time()
	Ui.trace("map")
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
	var current := _current_level_index(elements.size())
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

	# زر الإعدادات (للوالدين): ضغطة مطوّلة كي لا تصل إليه الطفلة
	var gear := Ui.button("", Color.WHITE, Ui.INK_SOFT, 20)
	gear.custom_minimum_size = Vector2(40, 40)
	gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gear.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 20))
	gear.add_theme_stylebox_override("hover", Ui.flat(Color("F5EFE6"), 20))
	gear.add_theme_stylebox_override("pressed", Ui.flat(Color("EFE8DE"), 20))
	head.add_child(gear)
	var gear_center := CenterContainer.new()
	gear_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	gear_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear.add_child(gear_center)
	gear_center.add_child(DrawnIcon.new("settings", Ui.INK_SOFT, 18.0))
	var hold := Timer.new()
	hold.one_shot = true
	hold.wait_time = 0.9
	gear.add_child(hold)
	hold.timeout.connect(_show_settings)
	gear.button_down.connect(func() -> void: hold.start())
	gear.button_up.connect(func() -> void: hold.stop())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	col.add_child(scroll)

	# موضع التمرير: يُحفظ عند العودة، ويُقفز للمستوى الحالي عند أول فتح في كل جلسة
	var target_scroll := _map_scroll
	if not _map_opened:
		_map_opened = true
		var cur_level := _current_level_index(elements.size())
		if cur_level >= 0:
			target_scroll = maxi(0, int(MAP_TOP + cur_level * NODE_STEP - 170.0))
	var scrolled := [false]
	scroll.get_v_scroll_bar().value_changed.connect(func(v: float) -> void: _map_scroll = int(v))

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
		if _unlock_count >= 0:
			unlocked = i < _unlock_count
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
			if int(node["index"]) == current and bool(node["unlocked"]):
				_pulse_loop(b)
			pts.append(Vector2(cx + off, py + NODE_SIZE * 0.5))
		path.points = pts
		path.queue_redraw()
		if not scrolled[0]:
			scrolled[0] = true
			scroll.scroll_vertical = target_scroll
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
	# (مرفوع عن حافة الشاشة كي لا يلتقطه شريط التنقل في أندرويد)
	if current >= 0:
		var resume := Ui.button("أكمل من هنا", world_color, Color.WHITE, 22)
		resume.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		resume.offset_left = -110
		resume.offset_right = 110
		resume.offset_top = -96
		resume.offset_bottom = -40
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


## وميض هادئ متكرر على المستوى الحالي فقط
func _pulse_loop(node: Control) -> void:
	if node.has_meta("pulse_loop"):
		return
	node.set_meta("pulse_loop", true)
	node.pivot_offset = node.size * 0.5
	var tw := node.create_tween()
	tw.set_loops()
	tw.tween_property(node, "scale", Vector2(1.06, 1.06), 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ============ المستوى ============

func _start_level(index: int) -> void:
	_level = index
	_mistakes = 0
	_element = Content.elements_for(_world)[index]
	_sequence = _game_sequence()
	var saved := 0
	if _stars_for(_world, index + 1) == 0:
		saved = _resume_index(_world, index + 1)
	_game_index = clampi(saved, 0, _sequence.size() - 1)
	Ui.trace("level %d game %d" % [index + 1, _game_index])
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
	for i in _sequence.size():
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
	if _game_index >= _sequence.size():
		_finish_level()
		return
	var game_id: String = _sequence[_game_index]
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
	Ui.trace("game done -> %d" % _game_index)
	_progress.set_value("stats", "games", int(_progress.get_value("stats", "games", 0)) + 1)
	_progress.save("user://progress.cfg")
	if _game_index < _sequence.size():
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
	_progress.set_value("stats", "mistakes", int(_progress.get_value("stats", "mistakes", 0)) + 1)
	var key := "w%d_e%d" % [_world, int(_element.get("id", 0))]
	_progress.set_value("mixups", key, int(_progress.get_value("mixups", key, 0)) + 1)
	_progress.save("user://progress.cfg")


# ============ الاحتفال ============

func _finish_level() -> void:
	var big := true
	for i in Content.elements_for(_world).size():
		if i != _level and _stars_for(_world, i + 1) == 0:
			big = false
	_save_stars(_world, _level + 1, 1)
	_progress.erase_section_key("resume", "w%d_l%d" % [_world, _level + 1])
	_progress.save("user://progress.cfg")
	Ui.sfx(self, "fanfare")
	Ui.say(Ui.praise())
	_show_celebration(big)


## احتفال قصير عادي، وأكبر عند إكمال العالم كاملًا
func _show_celebration(big: bool = false) -> void:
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
	col.add_theme_constant_override("separation", 16)
	center.add_child(col)

	var ev := Ui.element_view(_element, 120 if not big else 96)
	Ui.speakable(ev, _element["label"])
	col.add_child(ev)
	col.add_child(Ui.label("أحسنتِ!" if not big else "أكملتِ عالم %s!" % world["title"], 42 if not big else 34, world_color))
	col.add_child(DrawnIcon.new("star", Ui.SUN, 64.0 if not big else 76.0))
	if big:
		var strip := HBoxContainer.new()
		strip.alignment = BoxContainer.ALIGNMENT_CENTER
		strip.add_theme_constant_override("separation", 6)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for el in Content.elements_for(_world):
			strip.add_child(Ui.element_view(el, 26))
		col.add_child(strip)

	var more := Ui.button("متابعة", world_color, Color.WHITE, 26)
	more.custom_minimum_size = Vector2(190, 54)
	more.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(more)
	more.pressed.connect(func() -> void:
		overlay.queue_free()
		_celebration = null
		var next := _level + 1
		if next < Content.elements_for(_world).size() and _stars_for(_world, next + 1) == 0:
			_start_level(next)
		else:
			_show_map()
	)
	var fx := Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(fx)
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().create_timer(0.3).timeout.connect(func() -> void: _confetti(fx, Vector2(180.0, 230.0)))
	if big:
		get_tree().create_timer(0.7).timeout.connect(func() -> void: _confetti(fx, Vector2(90.0, 260.0)))
		get_tree().create_timer(1.1).timeout.connect(func() -> void: _confetti(fx, Vector2(270.0, 260.0)))
	add_child(overlay)
	_celebration = overlay
	Ui.spring_buttons(overlay)
	Ui.pop_in.call_deferred(center, 0.4, 0.66)


func _confetti(fx: Control, pos: Vector2) -> void:
	if fx == null or not is_instance_valid(fx):
		return
	var cv := Games.ConfettiView.new()
	fx.add_child(cv)
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.burst(pos, _element)


# ============ الإيقاف ============

## شاشة الإيقاف: متابعة أو خروج — تفتح بزر الإيقاف وزر الرجوع في أندرويد
func _show_pause() -> void:
	if _pause_layer != null and is_instance_valid(_pause_layer):
		return
	Ui.trace("pause")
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
	# إعادة ضبط مستوى واحد فقط — عنوانه بالأزرق
	var reset := Ui.button("إعادة ضبط المستوى: «%s»" % _element["label"], Color.WHITE, Ui.SKY, 15)
	reset.custom_minimum_size = Vector2(190, 36)
	col.add_child(reset)
	reset.pressed.connect(func() -> void:
		_close_pause()
		_reset_level(_level, false)
		_start_level(_level)
	)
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
		Ui.trace("pause closed")
		_pause_layer.queue_free()
	_pause_layer = null


# ============ الإعدادات (للوالدين) ============

func _show_settings() -> void:
	_in_level = false
	_bank_time()
	Ui.trace("settings")
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_background())

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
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
	var title := Ui.label("الإعدادات", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	inner.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(inner)

	# ---- الصوت: النطق والمؤثرات منفصلان ----
	inner.add_child(_section_title("الصوت"))
	inner.add_child(_slider_row("صوت النطق", float(Ui.speech_volume), func(v: float) -> void:
		Ui.speech_volume = int(v)
		_save_setting("speech", int(v))
	))
	inner.add_child(_slider_row("المؤثرات", Ui.sfx_volume * 100.0, func(v: float) -> void:
		Ui.sfx_volume = clampf(v / 100.0, 0.0, 1.0)
		_save_setting("sfx", int(v))
	))
	var try_row := HBoxContainer.new()
	try_row.add_theme_constant_override("separation", 10)
	try_row.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_child(try_row)
	var try_say := Ui.button("جرّبي النطق", Ui.SKY, Color.WHITE, 17)
	try_row.add_child(try_say)
	try_say.pressed.connect(func() -> void: Ui.say("مرحبًا يا بطلة"))
	var try_sfx := Ui.button("جرّبي الصوت", Ui.MINT, Color.WHITE, 17)
	try_row.add_child(try_sfx)
	try_sfx.pressed.connect(func() -> void: Ui.sfx(root, "pop"))

	# ---- الألعاب: تفعيل/تعطيل وترتيب بالسحب ومعاينة ----
	inner.add_child(_section_title("الألعاب"))
	_game_settings(inner)

	# ---- المستويات: فتح مؤقت وإعادة ضبط مستوى واحد ----
	inner.add_child(_section_title("المستويات"))
	_level_settings(inner)

	# ---- ملخص الوالدين والنسخ الاحتياطي ----
	inner.add_child(_section_title("ملخص الوالدين"))
	var summary := Ui.label(_summary_text(), 15, Ui.INK_SOFT)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(summary)
	var copy_row := VBoxContainer.new()
	copy_row.add_theme_constant_override("separation", 8)
	inner.add_child(copy_row)
	var copy_sum := Ui.button("نسخ الملخص", Ui.LILAC, Color.WHITE, 16)
	copy_sum.custom_minimum_size = Vector2(200, 40)
	copy_sum.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	copy_row.add_child(copy_sum)
	copy_sum.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_summary_text())
		Ui.sfx(root, "sparkle")
	)
	var backup := Ui.button("تصدير التقدّم", Ui.SKY, Color.WHITE, 16)
	copy_row.add_child(backup)
	backup.pressed.connect(_export_progress)
	var restore := Ui.button("استيراد التقدّم", Color("EFE8DE"), Ui.INK_SOFT, 16)
	copy_row.add_child(restore)
	restore.pressed.connect(_import_progress)

	# الأزرار داخل القائمة تمرّر السحب إلى التمرير مع بقاء النقر يعمل
	_pass_drags(inner)

	_set_screen(root)


## يجعل كل الأزرار داخل صفحة قابلة للتمرير: النقر يعمل، والسحب يمرّ للتمرير
func _pass_drags(node: Node) -> void:
	if node is BaseButton:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for c in node.get_children():
		_pass_drags(c)


func _section_title(text: String) -> Control:
	var l := Ui.label(text, 20, Ui.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


func _slider_row(title: String, value: float, cb: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var t := Ui.label(title, 16, Ui.INK)
	t.custom_minimum_size = Vector2(88, 0)
	row.add_child(t)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 36)
	row.add_child(s)
	var v := Ui.label("%d" % int(value), 15, Ui.INK_SOFT)
	v.custom_minimum_size = Vector2(30, 0)
	row.add_child(v)
	s.value_changed.connect(func(x: float) -> void:
		v.text = "%d" % int(x)
		cb.call(x)
	)
	return row


func _save_setting(key: String, value: Variant) -> void:
	_progress.set_value("settings", key, value)
	_progress.save("user://progress.cfg")


func _game_settings(box: VBoxContainer) -> void:
	var rows: Array = []
	var order := _game_order()
	for i in order.size():
		var id: String = order[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", Ui.flat(Color.WHITE, 18, 2, Ui.LINE))
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(h)
		var handle := DrawnIcon.new("drag", Ui.INK_SOFT, 20.0)
		handle.custom_minimum_size = Vector2(28, 40)
		handle.mouse_filter = Control.MOUSE_FILTER_STOP
		h.add_child(handle)
		var game_name := Ui.label(GAME_TITLES[id], 17)
		game_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		game_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(game_name)
		var preview := Ui.button("▶", Color("EFE8DE"), Ui.INK_SOFT, 14)
		preview.custom_minimum_size = Vector2(40, 34)
		h.add_child(preview)
		preview.pressed.connect(func() -> void: _preview_game(id))
		var check := Ui.Switch.new()
		check.set_on(_game_enabled(id))
		h.add_child(check)
		check.toggled.connect(func(on: bool) -> void: _set_game_enabled(id, on))
		rows.append({"node": row, "id": id})
		var idx := i
		handle.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventScreenTouch:
				var t := ev as InputEventScreenTouch
				if t.pressed:
					row.z_index = 20
					row.scale = Vector2(1.03, 1.03)
					row.set_meta("drag_on", false)
				else:
					var was: bool = bool(row.get_meta("drag_on", false))
					row.z_index = 0
					row.scale = Vector2.ONE
					if was:
						var y := row.get_global_rect().get_center().y
						var target := 0
						for k in rows.size():
							if k == idx:
								continue
							var other: Control = rows[k]["node"]
							if y > other.get_global_rect().get_center().y:
								target += 1
						_move_game(idx, target)
						_show_settings()
			elif ev is InputEventScreenDrag:
				row.set_meta("drag_on", true)
				row.position.y += (ev as InputEventScreenDrag).relative.y
		)


func _set_game_enabled(id: String, on: bool) -> void:
	var off := _disabled_games()
	if on:
		off.erase(id)
	elif not off.has(id):
		off.append(id)
	var parts := PackedStringArray()
	for x in off:
		parts.append(str(x))
	_progress.set_value("games", "off", ",".join(parts))
	_progress.save("user://progress.cfg")


func _move_game(from: int, to: int) -> void:
	var order := _game_order()
	var id: String = order[from]
	order.remove_at(from)
	order.insert(clampi(to, 0, order.size()), id)
	var parts := PackedStringArray()
	for x in order:
		parts.append(str(x))
	_progress.set_value("games", "order", ",".join(parts))
	_progress.save("user://progress.cfg")


func _level_settings(box: VBoxContainer) -> void:
	var total := Content.elements_for(_world).size()
	var opened := _effective_unlock_count()
	var info := Ui.label("المفتوح: %d من %d" % [opened, total], 16, Ui.INK)
	box.add_child(info)

	# تحكم دقيق: -عالم -5 -1 +1 +5 +عالم
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override("separation", 4)
	steps.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(steps)
	for delta in [-total, -5, -1, 1, 5, total]:
		var d: int = delta
		var text := ("+%d" % d) if d > 0 else str(d)
		if absi(d) == total:
			text = ("+" if d > 0 else "-") + "عالم"
		var step := _mini_button(text)
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		steps.add_child(step)
		step.pressed.connect(func() -> void: _set_unlock_count(opened + d))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	actions.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(actions)
	var open_all := Ui.button("فتح كل المستويات", Ui.SKY, Color.WHITE, 15)
	open_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(open_all)
	open_all.pressed.connect(func() -> void: _set_unlock_count(total))
	var reset_all := Ui.button("إعادة ضبط كل المستويات", Ui.CORAL, Color.WHITE, 15)
	reset_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(reset_all)
	reset_all.pressed.connect(_reset_all_levels)


func _mini_button(text: String) -> Button:
	var b := Ui.button(text, Color("EFE8DE"), Ui.INK_SOFT, 13)
	for key in ["normal", "hover", "pressed"]:
		var sb := Ui.flat(Color("EFE8DE") if key == "normal" else Color("E5DCD0"), 12)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		b.add_theme_stylebox_override(key, sb)
	return b


## عدد المستويات المفتوحة فعليًا (تجاوز الاختبار أو التقدّم الطبيعي)
func _effective_unlock_count() -> int:
	var total := Content.elements_for(_world).size()
	if _unlock_count >= 0:
		return clampi(_unlock_count, 0, total)
	var n := 0
	while n < total and _stars_for(_world, n + 1) > 0:
		n += 1
	return n


func _set_unlock_count(n: int) -> void:
	var total := Content.elements_for(_world).size()
	_unlock_count = clampi(n, 0, total)
	_progress.set_value("debug", "unlock_count", _unlock_count)
	_progress.save("user://progress.cfg")
	_show_settings()


## إعادة ضبط تقدّم المستويات كلها (يبقي الإعدادات والإحصاءات)
func _reset_all_levels() -> void:
	for w in range(1, Content.WORLDS.size() + 1):
		for l in range(1, Content.elements_for(w).size() + 1):
			_progress.set_value("stars", "w%d_l%d" % [w, l], 0)
	_progress.erase_section("resume")
	_unlock_count = -1
	_progress.set_value("debug", "unlock_count", -1)
	_progress.erase_section_key("debug", "unlock_all")
	_progress.save("user://progress.cfg")
	_show_settings()


func _reset_level(index: int, refresh: bool = true) -> void:
	_progress.set_value("stars", "w%d_l%d" % [_world, index + 1], 0)
	_progress.erase_section_key("resume", "w%d_l%d" % [_world, index + 1])
	_progress.save("user://progress.cfg")
	if refresh:
		_show_settings()


# ============ معاينة الألعاب ============

func _preview_game(game_id: String) -> void:
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(_background())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	overlay.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)
	var close := Ui.button("→", Color.WHITE, Ui.INK_SOFT, 20)
	close.custom_minimum_size = Vector2(44, 44)
	close.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 22))
	close.add_theme_stylebox_override("hover", Ui.flat(Color("F5EFE6"), 22))
	close.add_theme_stylebox_override("pressed", Ui.flat(Color("EFE8DE"), 22))
	top.add_child(close)
	close.pressed.connect(overlay.queue_free)
	var t := Ui.label("معاينة: %s" % GAME_TITLES[game_id], 20, Ui.INK_SOFT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var area := Control.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(area)
	var fx := Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(fx)
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	var elements := Content.elements_for(_world)
	var state := {"element": elements[randi() % elements.size()]}
	add_child(overlay)
	Ui.spring_buttons(overlay)
	_preview_build(area, game_id, state, fx)


func _preview_build(area: Control, game_id: String, state: Dictionary, fx: Control) -> void:
	if area == null or not is_instance_valid(area):
		return
	for c in area.get_children():
		area.remove_child(c)
		c.queue_free()
	var elements := Content.elements_for(_world)
	var el: Dictionary = state["element"]
	var on_done := func() -> void:
		Ui.hum(25)
		Ui.say(Ui.praise())
		get_tree().create_timer(0.7).timeout.connect(func() -> void:
			if not is_instance_valid(area):
				return
			state["element"] = elements[randi() % elements.size()]
			_preview_build(area, game_id, state, fx)
		)
	var on_miss := func() -> void:
		Ui.hum(15)
	var game := Games.make(game_id, _world, el, on_done, on_miss, fx)
	game.set_anchors_preset(Control.PRESET_FULL_RECT)
	area.add_child(game)
	Ui.spring_buttons(game)
	Ui.pop_in.call_deferred(game, 0.3, 0.7)


# ============ النسخ الاحتياطي والملخص ============

func _progress_dict() -> Dictionary:
	var out := {}
	for section in _progress.get_sections():
		var d := {}
		for key in _progress.get_section_keys(section):
			d[key] = _progress.get_value(section, key)
		out[section] = d
	return out


func _export_progress() -> void:
	DisplayServer.clipboard_set(JSON.stringify(_progress_dict(), "  "))
	Ui.sfx(self, "sparkle")


func _import_progress() -> void:
	var data = JSON.parse_string(DisplayServer.clipboard_get())
	if typeof(data) != TYPE_DICTIONARY:
		return
	var fresh := ConfigFile.new()
	for section in data:
		var d = data[section]
		if typeof(d) != TYPE_DICTIONARY:
			continue
		for key in d:
			fresh.set_value(str(section), str(key), d[key])
	fresh.save("user://progress.cfg")
	_progress = fresh
	_show_settings()


func _summary_text() -> String:
	var secs := int(_progress.get_value("stats", "seconds", 0))
	var completed := 0
	var total := 0
	for w in range(1, Content.WORLDS.size() + 1):
		var n := Content.elements_for(w).size()
		total += n
		for l in range(1, n + 1):
			if _stars_for(w, l) > 0:
				completed += 1
	var lines: Array = []
	lines.append("وقت اللعب: %d دقيقة" % int(secs / 60))
	lines.append("المستويات المكتملة: %d من %d" % [completed, total])
	lines.append("الألعاب المكتملة: %d" % int(_progress.get_value("stats", "games", 0)))
	lines.append("عدد الأخطاء: %d" % int(_progress.get_value("stats", "mistakes", 0)))
	var top_key := ""
	var top_n := 0
	for key in _progress.get_section_keys("mixups"):
		var v := int(_progress.get_value("mixups", key, 0))
		if v > top_n:
			top_n = v
			top_key = key
	if top_key != "":
		lines.append("أكثر ما تخطئ فيه: %s (%d)" % [_element_title(top_key), top_n])
	lines.append("آخر موضع: %s" % str(_progress.get_value("resume", "last", "البداية")))
	lines.append("")
	lines.append("النطق (تشخيص):")
	lines.append(Ui.diag_report())
	return "\n".join(lines)


func _element_title(key: String) -> String:
	var parts := key.split("_")
	if parts.size() != 2:
		return key
	var w := int(parts[0].substr(1))
	var e := int(parts[1].substr(1))
	var els := Content.elements_for(w)
	if e >= 1 and e <= els.size():
		return "%s (%s)" % [els[e - 1]["label"], Content.world_of(w)["title"]]
	return key
