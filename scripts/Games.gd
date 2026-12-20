class_name Games
extends RefCounted

## الألعاب السبع — كل دالة تعيد Control يملأ منطقة اللعب.
## on_done: تُنادَى عند إتمام اللعبة.
## on_mistake: عند خطأ لطيف (بدون أي عقوبة).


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

static func _column(sep: int = 30) -> VBoxContainer:
	var root := VBoxContainer.new()
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", sep)
	return root


static func _later(node: Node, secs: float, cb: Callable) -> void:
	if node == null or not node.is_inside_tree():
		cb.call()
		return
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = secs
	node.add_child(t)
	t.timeout.connect(t.queue_free)
	t.timeout.connect(cb)
	t.start()


static func _tile(element: Dictionary, tile_size: float) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(tile_size, tile_size)
	b.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 32, 3, Ui.LINE))
	b.add_theme_stylebox_override("hover", Ui.flat(Color.WHITE, 32, 3, Ui.LINE))
	b.add_theme_stylebox_override("pressed", Ui.flat(Color("F6F0E8"), 32, 3, Ui.LINE))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(center)
	center.add_child(Ui.element_view(element, tile_size * 0.62))
	return b


static func _tile_number(n: int, tile_size: float) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(tile_size, tile_size)
	b.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 32, 3, Ui.LINE))
	b.add_theme_stylebox_override("hover", Ui.flat(Color.WHITE, 32, 3, Ui.LINE))
	b.add_theme_stylebox_override("pressed", Ui.flat(Color("F6F0E8"), 32, 3, Ui.LINE))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var l := Ui.label(str(n), int(tile_size * 0.55), Ui.INK)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	return b


static func _mark_correct(b: Button) -> void:
	b.add_theme_stylebox_override("normal", Ui.flat(Color("E8F7EC"), 32, 4, Ui.MINT))
	b.add_theme_stylebox_override("hover", Ui.flat(Color("E8F7EC"), 32, 4, Ui.MINT))
	b.add_theme_stylebox_override("pressed", Ui.flat(Color("E8F7EC"), 32, 4, Ui.MINT))


static func _mark_wrong_flash(b: Button) -> void:
	b.modulate = Color(1.0, 0.82, 0.82)
	_later(b, 0.35, func() -> void:
		if is_instance_valid(b):
			b.modulate = Color.WHITE
	)


# ============ 1) اختر الصحيح ============

static func choose(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable) -> Control:
	var root := _column(36)
	root.add_child(Ui.label("أين %s؟" % element["label"], 56))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 26)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)
	for o in Content.options(world_id, element, 3, int(element["id"]) * 17 + 9):
		var opt: Dictionary = o
		var b := _tile(opt, 250)
		b.pressed.connect(func() -> void:
			if int(opt["id"]) == int(element["id"]):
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
	var root := _column(18)
	root.add_child(Ui.label("اسحبي %s إلى الصندوق" % element["label"], 52))

	var arena := Control.new()
	arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(arena)

	var drop := Ui.panel(Color(0.95, 0.93, 0.90, 0.6), 30, 4, Ui.SKY)
	drop.anchor_left = 0.5
	drop.anchor_right = 0.5
	drop.anchor_top = 1.0
	drop.anchor_bottom = 1.0
	drop.offset_left = -180
	drop.offset_right = 180
	drop.offset_top = -340
	drop.offset_bottom = -80
	drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(drop)
	var drop_label := Ui.label("ضعيها هنا", 34, Ui.INK_SOFT)
	drop_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	drop_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop.add_child(drop_label)

	var tile := Panel.new()
	tile.size = Vector2(180, 180)
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.add_theme_stylebox_override("panel", Ui.flat(Color.WHITE, 90, 4, Ui.LINE))
	var view := Ui.element_view(element, 130)
	view.position = Vector2(25, 25)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(view)
	arena.add_child(tile)

	var home := [Vector2(100, 24)]
	var dragging := [false]
	arena.resized.connect(func() -> void:
		if not dragging[0]:
			home[0] = Vector2(arena.size.x * 0.5 - 90.0, 24.0)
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
	var root := _column(40)
	root.add_child(Ui.label("أين اختفى؟", 56))
	var pair := Content.distractors(world_id, int(element["id"]), 2, int(element["id"]) * 23 + 7)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	root.add_child(row)
	row.add_child(Ui.element_view(pair[0], 170))
	row.add_child(Ui.circle(Color("E7E0D6"), 170, "؟"))
	row.add_child(Ui.element_view(pair[1], 170))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 20)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)
	for o in Content.options(world_id, element, 3, int(element["id"]) * 29 + 11):
		var opt: Dictionary = o
		var b := _tile(opt, 190)
		b.pressed.connect(func() -> void:
			if int(opt["id"]) == int(element["id"]):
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
	var root := _column(26)
	var what := "البالونات" if style == "balloon" else "فقاعات الصابون"
	root.add_child(Ui.label("انقري كل %s من لون %s" % [what, element["label"]], 44))
	var counter := Ui.label("0 / 3", 40, Ui.INK_SOFT)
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
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 30)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)

	var found := [0]
	for it in items:
		var item: Dictionary = it
		var b := Button.new()
		b.custom_minimum_size = Vector2(170, 190)
		for key in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
		var viz := _float_item(item, style)
		viz.set_anchors_preset(Control.PRESET_FULL_RECT)
		viz.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(viz)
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
	if style == "balloon":
		var bal := Ui.circle(col, 130, "")
		bal.position = Vector2(20, 0)
		holder.add_child(bal)
		var string := ColorRect.new()
		string.color = Ui.INK_SOFT
		string.position = Vector2(83, 130)
		string.size = Vector2(4, 46)
		string.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(string)
	else:
		var bub := Ui.panel(Color(col.r, col.g, col.b, 0.5), 65)
		bub.position = Vector2(20, 20)
		bub.size = Vector2(130, 130)
		bub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(bub)
		var hi := Ui.circle(Color(1, 1, 1, 0.6), 30)
		hi.position = Vector2(42, 40)
		holder.add_child(hi)
	return holder


# ============ 6) ذاكرة البطاقات ============

static func memory(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable) -> Control:
	var root := _column(30)
	root.add_child(Ui.label("ابحثي عن الأزواج", 52))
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
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 22)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)

	var flipped: Array = []
	var matched: Array = []
	var busy := [false]
	var centers: Array = []
	var faces: Array = []

	for ci in cards.size():
		var face: Dictionary = cards[ci]
		var b := Button.new()
		b.custom_minimum_size = Vector2(220, 220)
		b.add_theme_stylebox_override("normal", Ui.flat(Color.WHITE, 30, 4, Ui.LINE))
		b.add_theme_stylebox_override("hover", Ui.flat(Color.WHITE, 30, 4, Ui.LINE))
		b.add_theme_stylebox_override("pressed", Ui.flat(Color("F6F0E8"), 30, 4, Ui.LINE))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(center)
		_set_face(center, null)
		grid.add_child(b)
		centers.append(center)
		faces.append(face)
		var idx := ci
		b.pressed.connect(func() -> void:
			if busy[0] or idx in flipped or idx in matched:
				return
			flipped.append(idx)
			_set_face(centers[idx], faces[idx])
			Ui.sfx(b, "pop")
			if flipped.size() == 2:
				busy[0] = true
				var a: int = flipped[0]
				var c: int = flipped[1]
				if int(faces[a]["id"]) == int(faces[c]["id"]):
					matched.append(a)
					matched.append(c)
					flipped.clear()
					busy[0] = false
					if matched.size() >= 4:
						_later(b, 0.6, on_done)
				else:
					on_mistake.call()
					_later(b, 0.9, func() -> void:
						_set_face(centers[a], null)
						_set_face(centers[c], null)
						flipped.clear()
						busy[0] = false
					)
		)
	return root


static func _set_face(center: CenterContainer, element) -> void:
	for c in center.get_children():
		center.remove_child(c)
		c.queue_free()
	if element == null:
		center.add_child(Ui.label("؟", 90, Ui.INK_SOFT))
	else:
		center.add_child(Ui.element_view(element, 150))


# ============ 7) عدّ واختر العدد ============

static func count(world_id: int, element: Dictionary, on_done: Callable, on_mistake: Callable) -> Control:
	var root := _column(38)
	root.add_child(Ui.label("كم عددها؟", 56))
	var n := (int(element["id"]) - 1) % 3 + 1
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	root.add_child(row)
	for i in n:
		row.add_child(Ui.element_view(element, 120))

	var other := n % 3 + 1
	var opts: Array = [n, other]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(element["id"]) * 47 + 19
	if rng.randi_range(0, 1) == 1:
		opts = [other, n]

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(grid)
	for num in opts:
		var value := int(num)
		var b := _tile_number(value, 190)
		b.pressed.connect(func() -> void:
			if value == n:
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
