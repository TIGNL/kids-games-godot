class_name Games
extends RefCounted

## الألعاب السبع — كل دالة تعيد Control يملأ منطقة اللعب.
## on_done: تُنادَى عند إتمام اللعبة.
## on_mistake: عند خطأ لطيف (بدون أي عقوبة).
## القياسات بوحدات ≈ dp (الشاشة 360×640).


static func make(game_id: String, world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable) -> Control:
	match game_id:
		"choose":
			return choose(world_id, element, on_done, on_mistake)
		"drag":
			return drag(world_id, element, on_done, on_mistake)
		"complete":
			return complete(world_id, element, on_done, on_mistake)
		"balloons":
			return tap_all(world_id, element, on_done, on_mistake, "balloon")
		"bubbles":
			return tap_all(world_id, element, on_done, on_mistake, "bubble")
		"memory":
			return memory(world_id, element, on_done, on_mistake)
		"count":
			return count(world_id, element, on_done, on_mistake)
	return Control.new()


# ============ مساعدات ============

static func _column(sep: int = 14) -> VBoxContainer:
	var root := VBoxContainer.new()
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", sep)
	return root


static func _later(node: Node, secs: float, cb: Callable) -> void:
	if node == null or not is_instance_valid(node):
		return
	if not node.is_inside_tree():
		node.tree_entered.connect(func() -> void: _start_timer(node, secs, cb), CONNECT_ONE_SHOT)
		return
	_start_timer(node, secs, cb)


static func _start_timer(node: Node, secs: float, cb: Callable) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		cb.call()
		return
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = secs
	node.add_child(t)
	t.timeout.connect(t.queue_free)
	t.timeout.connect(cb)
	t.start()


static func _center_in(button: Button, content: Control) -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(center)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(content)


static func _style_tile(b: Button, tile_size: float) -> void:
	var r := int(tile_size * 0.22)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(tile_size, tile_size)
	b.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, r, 2, Ui.LINE))
	b.add_theme_stylebox_override("hover", Ui.flat(Color.WHITE, r, 2, Ui.LINE))
	b.add_theme_stylebox_override("pressed", Ui.flat(Color("F6F0E8"), r, 2, Ui.LINE))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func _tile(element: Dictionary, tile_size: float) -> Button:
	var b := Button.new()
	_style_tile(b, tile_size)
	_center_in(b, Ui.element_view(element, tile_size * 0.62))
	return b


static func _tile_number(n: int, tile_size: float) -> Button:
	var b := Button.new()
	_style_tile(b, tile_size)
	var l := Ui.label(str(n), int(tile_size * 0.55), Ui.INK)
	_center_in(b, l)
	return b


static func _mark_correct(b: Button) -> void:
	var r := int(b.custom_minimum_size.x * 0.22)
	b.add_theme_stylebox_override("normal", Ui.flat(Color("E8F7EC"), r, 3, Ui.MINT))
	b.add_theme_stylebox_override("hover", Ui.flat(Color("E8F7EC"), r, 3, Ui.MINT))
	b.add_theme_stylebox_override("pressed", Ui.flat(Color("E8F7EC"), r, 3, Ui.MINT))


static func _mark_wrong_flash(b: Button) -> void:
	b.modulate = Color(1.0, 0.82, 0.82)
	_later(b, 0.35, func() -> void:
		if is_instance_valid(b):
			b.modulate = Color.WHITE
	)


# ============ 1) اختر الصحيح — 4 خيارات (2×2) ============

static func choose(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable) -> Control:
	var root := _column(16)
	root.add_child(Ui.label("أين %s؟" % element["label"], 28))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)
	var answered := [false]
	for o in Content.options(world_id, element, 4, int(element["id"]) * 17 + 9):
		var opt: Dictionary = o
		var b := _tile(opt, 124)
		b.pressed.connect(func() -> void:
			if answered[0]:
				return
			if int(opt["id"]) == int(element["id"]):
				answered[0] = true
				_mark_correct(b)
				Ui.sfx(b, "sparkle")
				Ui.say("أحسنت")
				_later(b, 0.8, on_done)
			else:
				on_mistake.call()
				Ui.say("جرّبي مرة أخرى")
				_mark_wrong_flash(b)
		)
		grid.add_child(b)
	return root


# ============ 2) وضعها في مكانها (سحب) ============

static func drag(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable) -> Control:
	var root := _column(8)
	root.add_child(Ui.label("اسحبي %s إلى الصندوق" % element["label"], 24))

	var arena := Control.new()
	arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(arena)

	var drop := Ui.panel(Color(0.95, 0.93, 0.90, 0.6), 22, 3, Ui.SKY)
	drop.anchor_left = 0.5
	drop.anchor_right = 0.5
	drop.anchor_top = 1.0
	drop.anchor_bottom = 1.0
	drop.offset_left = -80
	drop.offset_right = 80
	drop.offset_top = -160
	drop.offset_bottom = -36
	drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(drop)
	var drop_label := Ui.label("ضعيها هنا", 20, Ui.INK_SOFT)
	drop_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	drop_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop.add_child(drop_label)

	var tile := Panel.new()
	tile.size = Vector2(86, 86)
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.add_theme_stylebox_override("panel", Ui.flat(Color.WHITE, 43, 3, Ui.LINE))
	var view := Ui.element_view(element, 62)
	view.position = Vector2(12, 12)
	view.size = Vector2(62, 62)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(view)
	arena.add_child(tile)

	var home := [Vector2(40, 14)]
	var dragging := [false]
	arena.resized.connect(func() -> void:
		if not dragging[0]:
			home[0] = Vector2(arena.size.x * 0.5 - 43.0, 14.0)
			tile.position = home[0]
	)
	tile.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch:
			if ev.pressed:
				dragging[0] = true
				tile.move_to_front()
			else:
				dragging[0] = false
				if drop.get_global_rect().has_point(tile.get_global_rect().get_center()):
					Ui.sfx(tile, "success")
					Ui.say("أحسنت")
					tile.visible = false
					_later(tile, 0.5, on_done)
				else:
					tile.position = home[0]
		elif ev is InputEventScreenDrag and dragging[0]:
			var dev := ev as InputEventScreenDrag
			tile.position += dev.relative
	)
	return root


# ============ 3) أين اختفى؟ ============

static func complete(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable) -> Control:
	var root := _column(20)
	root.add_child(Ui.label("أين اختفى؟", 28))
	var pair := Content.distractors(world_id, int(element["id"]), 2, int(element["id"]) * 23 + 7)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row)
	row.add_child(Ui.element_view(pair[0], 80))
	var q := Ui.circle(Color("E7E0D6"), 80, "؟")
	row.add_child(q)
	row.add_child(Ui.element_view(pair[1], 80))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)
	var answered := [false]
	for o in Content.options(world_id, element, 3, int(element["id"]) * 29 + 11):
		var opt: Dictionary = o
		var b := _tile(opt, 92)
		b.pressed.connect(func() -> void:
			if answered[0]:
				return
			if int(opt["id"]) == int(element["id"]):
				answered[0] = true
				_mark_correct(b)
				Ui.sfx(b, "sparkle")
				Ui.say("أحسنت")
				_later(b, 0.8, on_done)
			else:
				on_mistake.call()
				Ui.say("جرّبي مرة أخرى")
				_mark_wrong_flash(b)
		)
		grid.add_child(b)
	return root


# ============ 4+5) البالونات / فقاعات الصابون ============

static func tap_all(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable, style: String) -> Control:
	var root := _column(10)
	var what := "البالونات" if style == "balloon" else "فقاعات الصابون"
	root.add_child(Ui.label("انقري كل %s من لون %s" % [what, element["label"]], 24))
	var counter := Ui.label("0 / 3", 22, Ui.INK_SOFT)
	root.add_child(counter)

	var items: Array = [element, element, element]
	items.append_array(Content.distractors(world_id, int(element["id"]), 3, int(element["id"]) * 31 + 3))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(element["id"]) * 41 + 5
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)

	var found := [0]
	for it in items:
		var item: Dictionary = it
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(94, 102)
		for key in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
		_center_in(b, _float_item(item, style))
		b.pressed.connect(func() -> void:
			if int(item["id"]) == int(element["id"]):
				b.visible = false
				found[0] += 1
				counter.text = "%d / 3" % found[0]
				Ui.sfx(b, "pop")
				if found[0] >= 3:
					_later(b, 0.5, on_done)
			else:
				on_mistake.call()
				_mark_wrong_flash(b)
		)
		grid.add_child(b)
	return root


static func _float_item(element: Dictionary, style: String) -> Control:
	var holder := Control.new()
	var col := Color.html(str(element["color"]))
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if style == "balloon":
		holder.custom_minimum_size = Vector2(70, 96)
		var bal := Ui.circle(col, 64)
		bal.position = Vector2(3, 0)
		holder.add_child(bal)
		var string := ColorRect.new()
		string.color = Ui.INK_SOFT
		string.position = Vector2(33, 62)
		string.size = Vector2(2, 26)
		string.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(string)
	else:
		holder.custom_minimum_size = Vector2(74, 74)
		var bub := Panel.new()
		bub.position = Vector2(4, 4)
		bub.size = Vector2(64, 64)
		bub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bub.add_theme_stylebox_override("panel", Ui.flat(Color(col.r, col.g, col.b, 0.5), 32, 2, Color(col.r, col.g, col.b, 0.85)))
		holder.add_child(bub)
		var hi := Ui.circle(Color(1, 1, 1, 0.6), 16)
		hi.position = Vector2(18, 16)
		holder.add_child(hi)
	return holder


# ============ 6) ذاكرة البطاقات ============

static func memory(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable) -> Control:
	var root := _column(16)
	root.add_child(Ui.label("ابحثي عن الأزواج", 28))
	var pair: Dictionary = Content.distractors(world_id, int(element["id"]), 1, int(element["id"]) * 37 + 13)[0]
	var cards: Array = [element, pair, element, pair]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(element["id"]) * 43 + 17
	for i in range(cards.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = cards[i]
		cards[i] = cards[j]
		cards[j] = tmp

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)

	var flipped: Array = []
	var matched: Array = []
	var busy := [true]
	var centers: Array = []
	var faces: Array = []
	var btns: Array = []

	for ci in cards.size():
		var face: Dictionary = cards[ci]
		var b := Button.new()
		_style_tile(b, 124)
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(center)
		_set_face(center, face)
		grid.add_child(b)
		centers.append(center)
		faces.append(face)
		btns.append(b)
		var idx := ci
		b.pressed.connect(func() -> void:
			if busy[0] or idx in flipped or idx in matched:
				return
			flipped.append(idx)
			_set_face(centers[idx], faces[idx])
			Ui.sfx(b, "pop")
			if flipped.size() == 2:
				var a: int = flipped[0]
				var c: int = flipped[1]
				if int(faces[a]["id"]) == int(faces[c]["id"]):
					matched.append(a)
					matched.append(c)
					flipped.clear()
					_mark_correct(btns[a])
					_mark_correct(btns[c])
					if matched.size() >= 4:
						_later(b, 0.6, on_done)
				else:
					on_mistake.call()
					busy[0] = true
					_later(b, 0.9, func() -> void:
						_set_face(centers[a], null)
						_set_face(centers[c], null)
						flipped.clear()
						busy[0] = false
					)
		)

	# معاينة قصيرة: تُظهر كل الأزواج ثم تُقلب
	_later(grid, 1.6, func() -> void:
		for ci in centers.size():
			if not (ci in matched) and not (ci in flipped):
				_set_face(centers[ci], null)
		busy[0] = false
	)
	return root


static func _set_face(center: CenterContainer, element) -> void:
	for c in center.get_children():
		center.remove_child(c)
		c.queue_free()
	if element == null:
		center.add_child(Ui.label("؟", 46, Ui.INK_SOFT))
	else:
		center.add_child(Ui.element_view(element, 86))


# ============ 7) عدّ واختر العدد ============

static func count(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable) -> Control:
	var root := _column(20)
	root.add_child(Ui.label("كم عددها؟", 28))
	var n := (int(element["id"]) - 1) % 3 + 1
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row)
	for i in n:
		row.add_child(Ui.element_view(element, 58))

	var other := n % 3 + 1
	var opts: Array = [n, other]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(element["id"]) * 47 + 19
	if rng.randi_range(0, 1) == 1:
		opts = [other, n]

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)
	var answered := [false]
	for num in opts:
		var value := int(num)
		var b := _tile_number(value, 104)
		b.pressed.connect(func() -> void:
			if answered[0]:
				return
			if value == n:
				answered[0] = true
				_mark_correct(b)
				Ui.sfx(b, "sparkle")
				Ui.say("أحسنت")
				_later(b, 0.8, on_done)
			else:
				on_mistake.call()
				Ui.say("جرّبي مرة أخرى")
				_mark_wrong_flash(b)
		)
		grid.add_child(b)
	return root
